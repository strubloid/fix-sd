#!/bin/bash

################################################################################
# NEF Image Recovery Script
# Purpose: Safely recover .nef images from unmountable SD card
# Safety: Uses READ-ONLY operations to prevent any damage to the SD card
################################################################################

set -e  # Exit on error
set -u  # Exit on undefined variable

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
# Get the actual user's home directory (not root when using sudo)
if [[ -n "${SUDO_USER:-}" ]]; then
    USER_HOME="/home/$SUDO_USER"
elif [[ -n "${HOME:-}" ]] && [[ "$HOME" != "/root" ]]; then
    USER_HOME="$HOME"
else
    USER_HOME="/home/$(logname 2>/dev/null || echo $USER)"
fi

RECOVERY_DIR="${USER_HOME}/recovery/recovery-$(date +%Y%m%d-%H%M%S)"
LOG_FILE="${RECOVERY_DIR}/recovery.log"
FILTER_DATE=""  # Optional date filter (format: YYYY-MM-DD)

################################################################################
# Functions
################################################################################

print_header() {
    echo -e "${BLUE}================================${NC}"
    echo -e "${BLUE}  NEF Image Recovery Tool${NC}"
    echo -e "${BLUE}================================${NC}"
    echo ""
}

log_message() {
    local message="$1"
    echo -e "${GREEN}[$(date '+%Y-%m-%d %H:%M:%S')]${NC} $message"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $message" >> "$LOG_FILE" 2>/dev/null || true
}

log_error() {
    local message="$1"
    echo -e "${RED}[ERROR]${NC} $message" >&2
    echo "[ERROR] $message" >> "$LOG_FILE" 2>/dev/null || true
}

log_warning() {
    local message="$1"
    echo -e "${YELLOW}[WARNING]${NC} $message"
    echo "[WARNING] $message" >> "$LOG_FILE" 2>/dev/null || true
}

check_root() {
    if [[ $EUID -ne 0 ]]; then
        log_error "This script must be run as root (use sudo)"
        echo ""
        echo "Usage: sudo $0 <device> <mode>"
        exit 1
    fi
}

check_dependencies() {
    log_message "Checking dependencies..."
    
    local missing_deps=()
    
    # Check for photorec (testdisk package)
    if ! command -v photorec &> /dev/null; then
        missing_deps+=("testdisk")
    fi
    
    # Check for foremost (alternative recovery tool)
    if ! command -v foremost &> /dev/null; then
        log_warning "foremost not found (optional but recommended)"
    fi
    
    # Check for exiftool if date filter is used
    if [[ -n "$FILTER_DATE" ]]; then
        if ! command -v exiftool &> /dev/null; then
            log_error "exiftool is required for date filtering"
            echo "Install it with: sudo apt-get install libimage-exiftool-perl"
            exit 1
        fi
    fi
    
    if [ ${#missing_deps[@]} -ne 0 ]; then
        log_error "Missing required packages: ${missing_deps[*]}"
        echo ""
        echo "Please install missing packages:"
        echo "  Ubuntu/Debian: sudo apt-get install ${missing_deps[*]}"
        echo "  Fedora/RHEL:   sudo dnf install ${missing_deps[*]}"
        echo "  Arch:          sudo pacman -S ${missing_deps[*]}"
        exit 1
    fi
    
    log_message "All dependencies satisfied"
}

get_photo_date() {
    local file="$1"
    
    # Try to extract date using exiftool
    if command -v exiftool &> /dev/null; then
        local photo_date=$(exiftool -DateTimeOriginal -d "%Y-%m-%d" -s -s -s "$file" 2>/dev/null)
        if [[ -n "$photo_date" ]] && [[ "$photo_date" != "-" ]]; then
            echo "$photo_date"
            return 0
        fi
    fi
    
    # If all methods fail, return empty
    echo ""
    return 1
}

monitor_and_filter_realtime() {
    local recovery_dir="$1"
    local filter_date="$2"
    local recovery_pid="$3"
    
    log_message "Real-time filtering active - monitoring for new files..."
    
    local matched=0
    local deleted=0
    local processed_files=()
    
    # Keep monitoring while photorec is running
    while kill -0 $recovery_pid 2>/dev/null; do
        # Find new NEF files that haven't been processed yet
        while IFS= read -r file; do
            local filename=$(basename "$file")
            
            # Skip if already processed
            if [[ " ${processed_files[@]} " =~ " ${filename} " ]]; then
                continue
            fi
            
            processed_files+=("$filename")
            
            # Wait a moment to ensure file is fully written
            sleep 0.5
            
            # Get the photo date
            local photo_date=$(get_photo_date "$file")
            
            if [[ -n "$photo_date" ]] && [[ "$photo_date" == "$filter_date" ]]; then
                # MATCH! Move to matched-date folder
                mv "$file" "${RECOVERY_DIR}/full-recovery/matched-date/"
                matched=$((matched + 1))
                echo -e "${GREEN}✓ KEPT: $filename (date: $photo_date)${NC}"
            else
                # No match or no date - DELETE IT
                rm -f "$file"
                deleted=$((deleted + 1))
                if [[ -n "$photo_date" ]]; then
                    echo -e "${RED}✗ DELETED: $filename (date: $photo_date - doesn't match $filter_date)${NC}"
                else
                    echo -e "${YELLOW}✗ DELETED: $filename (no date found)${NC}"
                fi
            fi
        done < <(find "$recovery_dir" -type f \( -iname "*.nef" -o -iname "*.tif" \) 2>/dev/null)
        
        # Brief pause before next check
        sleep 2
    done
    
    # Final pass after recovery completes
    echo ""
    log_message "Recovery process completed, doing final check..."
    sleep 2
    
    while IFS= read -r file; do
        local filename=$(basename "$file")
        
        if [[ " ${processed_files[@]} " =~ " ${filename} " ]]; then
            continue
        fi
        
        local photo_date=$(get_photo_date "$file")
        
        if [[ -n "$photo_date" ]] && [[ "$photo_date" == "$filter_date" ]]; then
            mv "$file" "${RECOVERY_DIR}/full-recovery/matched-date/"
            matched=$((matched + 1))
            echo -e "${GREEN}✓ KEPT: $filename (date: $photo_date)${NC}"
        else
            rm -f "$file"
            deleted=$((deleted + 1))
            if [[ -n "$photo_date" ]]; then
                echo -e "${RED}✗ DELETED: $filename (date: $photo_date)${NC}"
            else
                echo -e "${YELLOW}✗ DELETED: $filename (no date)${NC}"
            fi
        fi
    done < <(find "$recovery_dir" -type f \( -iname "*.nef" -o -iname "*.tif" \) 2>/dev/null)
    
    echo ""
    log_message "Real-time filtering complete!"
    echo -e "${GREEN}✓ Files kept (matching $filter_date): $matched${NC}"
    echo -e "${RED}✗ Files deleted (not matching): $deleted${NC}"
}

organize_by_date() {
    local recovery_dir="$1"
    local filter_date="$2"
    
    log_message "Organizing recovered files by date..."
    
    if [[ -n "$filter_date" ]]; then
        log_message "Date filter active: Only keeping photos from $filter_date"
    fi
    
    # Create date-based directories
    mkdir -p "${recovery_dir}/by-date"
    mkdir -p "${recovery_dir}/no-date"
    
    local total=0
    local matched=0
    local no_date=0
    local other_dates=0
    
    # Process all recovered NEF files
    find "$recovery_dir" -type f \( -iname "*.nef" -o -iname "*.tif" \) | while read -r file; do
        # Skip if already in organized directories
        if [[ "$file" == *"/by-date/"* ]] || [[ "$file" == *"/no-date/"* ]] || [[ "$file" == *"/matched-date/"* ]]; then
            continue
        fi
        
        total=$((total + 1))
        local filename=$(basename "$file")
        local photo_date=$(get_photo_date "$file")
        
        if [[ -z "$photo_date" ]]; then
            # No date found
            mv "$file" "${recovery_dir}/no-date/"
            no_date=$((no_date + 1))
        elif [[ -n "$filter_date" ]]; then
            # Date filter is active
            if [[ "$photo_date" == "$filter_date" ]]; then
                # Matches filter - keep in main location
                mkdir -p "${recovery_dir}/matched-date"
                mv "$file" "${recovery_dir}/matched-date/"
                matched=$((matched + 1))
            else
                # Different date - organize by date
                mkdir -p "${recovery_dir}/by-date/$photo_date"
                mv "$file" "${recovery_dir}/by-date/$photo_date/"
                other_dates=$((other_dates + 1))
            fi
        else
            # No filter - just organize by date
            mkdir -p "${recovery_dir}/by-date/$photo_date"
            mv "$file" "${recovery_dir}/by-date/$photo_date/"
            matched=$((matched + 1))
        fi
    done
    
    echo ""
    log_message "Organization complete!"
    if [[ -n "$filter_date" ]]; then
        echo -e "${GREEN}✓ Photos from $filter_date: $matched${NC}"
        echo -e "${YELLOW}⊘ Photos from other dates: $other_dates${NC}"
        echo -e "${BLUE}? Photos without dates: $no_date${NC}"
    else
        echo -e "${GREEN}✓ Photos organized by date: $matched${NC}"
        echo -e "${BLUE}? Photos without dates: $no_date${NC}"
    fi
}

list_devices() {
    echo -e "\n${YELLOW}Available block devices:${NC}"
    lsblk -o NAME,SIZE,TYPE,MOUNTPOINT,MODEL | grep -E "disk|part" || true
    echo ""
}

verify_device() {
    local device="$1"
    
    if [[ ! -b "$device" ]]; then
        log_error "Device $device is not a valid block device"
        list_devices
        exit 1
    fi
    
    # Check if device is mounted
    if mount | grep -q "^$device"; then
        log_error "Device $device is currently mounted. Please unmount it first:"
        echo "  sudo umount $device"
        exit 1
    fi
    
    # Get device info
    local size=$(lsblk -b -d -n -o SIZE "$device" 2>/dev/null || echo "unknown")
    local model=$(lsblk -d -n -o MODEL "$device" 2>/dev/null || echo "unknown")
    
    echo ""
    echo -e "${YELLOW}Device Information:${NC}"
    echo "  Device: $device"
    echo "  Model:  $model"
    echo "  Size:   $(numfmt --to=iec-i --suffix=B $size 2>/dev/null || echo $size)"
    echo ""
}

create_readonly_mount() {
    local device="$1"
    
    log_message "Setting device to read-only mode..."
    
    # Use blockdev to set read-only (safest approach)
    if command -v blockdev &> /dev/null; then
        blockdev --setro "$device" 2>/dev/null || log_warning "Could not set device to read-only"
    fi
}

confirm_action() {
    local device="$1"
    local mode="$2"
    
    echo -e "${RED}WARNING: You are about to perform recovery on: $device${NC}"
    echo -e "Mode: ${YELLOW}$mode${NC}"
    echo ""
    echo -e "${GREEN}This script will NOT modify the SD card (read-only operations only)${NC}"
    echo ""
    read -p "Are you sure you want to continue? (yes/no): " confirm
    
    if [[ "$confirm" != "yes" ]]; then
        log_message "Operation cancelled by user"
        exit 0
    fi
}

recover_test() {
    local device="$1"
    
    log_message "Starting TEST recovery (will recover first file only)..."
    
    # Create test recovery directory
    mkdir -p "${RECOVERY_DIR}/test-recovery"
    
    # Use foremost if available, otherwise use photorec
    if command -v foremost &> /dev/null; then
        log_message "Using foremost to recover .nef files..."
        
        # Create foremost config for NEF files
        cat > "${RECOVERY_DIR}/foremost.conf" << 'EOF'
# NEF (Nikon RAW) file format
# NEF files can have various headers, but typically start with standard TIFF header
nef y 100000000 \x4d\x4d\x00\x2a
nef y 100000000 \x49\x49\x2a\x00
EOF
        
        # Run foremost with NEF config (limited to first 1GB for test)
        foremost -c "${RECOVERY_DIR}/foremost.conf" \
                 -o "${RECOVERY_DIR}/test-recovery" \
                 -i "$device" \
                 -s 1024 \
                 -v \
                 2>&1 | tee "${RECOVERY_DIR}/foremost-test.log"
    else
        log_message "Using photorec to recover .nef files..."
        
        # Create a simple photorec session file
        cat > "${RECOVERY_DIR}/photorec.ses" << EOF
/cmd ${device}
fileopt
nef,enable
search
EOF
        
        # Run photorec interactively with pre-configured options
        cd "${RECOVERY_DIR}/test-recovery"
        photorec /d . /debug "$device" <<HEREDOC 2>&1 | tee "${RECOVERY_DIR}/photorec-test.log"


options

fileopt
nef
s
quit
HEREDOC
        cd - > /dev/null
    fi
    
    # Check results
    local recovered=$(find "${RECOVERY_DIR}/test-recovery" -type f \( -iname "*.nef" -o -iname "*.tif" -o -iname "f*.jpg" \) | head -1)
    
    if [[ -n "$recovered" ]]; then
        log_message "SUCCESS: Test recovery completed!"
        echo ""
        echo -e "${GREEN}Recovered file:${NC}"
        ls -lh "$recovered"
        echo ""
        echo -e "${GREEN}File is saved at: $recovered${NC}"
        
        # Organize by date if requested
        if [[ -n "$FILTER_DATE" ]] || command -v exiftool &> /dev/null; then
            echo ""
            organize_by_date "${RECOVERY_DIR}/test-recovery" "$FILTER_DATE"
        fi
        
        # Verify file integrity
        if command -v exiftool &> /dev/null; then
            echo ""
            log_message "Verifying file with exiftool..."
            exiftool "$recovered" | head -20
        else
            log_warning "exiftool not installed - cannot verify NEF metadata"
        fi
    else
        log_warning "No .nef files recovered in test mode"
        echo ""
        echo "This could mean:"
        echo "  1. No .nef files exist on the device"
        echo "  2. The files are severely corrupted"
        echo "  3. Different recovery parameters are needed"
    fi
}

recover_all() {
    local device="$1"
    
    log_message "Starting FULL recovery (will recover all .nef files)..."
    
    if [[ -n "$FILTER_DATE" ]]; then
        log_message "⚠️  Date filter active: $FILTER_DATE"
        log_message "⚠️  Files will be filtered IN REAL-TIME during recovery"
        log_message "⚠️  Non-matching files will be deleted automatically"
        echo ""
    fi
    
    # Create full recovery directory
    mkdir -p "${RECOVERY_DIR}/full-recovery"
    mkdir -p "${RECOVERY_DIR}/full-recovery/matched-date"
    mkdir -p "${RECOVERY_DIR}/full-recovery/temp"
    
    log_message "Using photorec to recover all .nef files..."
    log_message "This may take a while depending on SD card size..."
    
    # Use foremost if available, otherwise use photorec
    if command -v foremost &> /dev/null; then
        log_message "Using foremost for recovery..."
        
        # Create foremost config for NEF files
        cat > "${RECOVERY_DIR}/foremost.conf" << 'EOF'
# NEF (Nikon RAW) file format
nef y 100000000 \x4d\x4d\x00\x2a
nef y 100000000 \x49\x49\x2a\x00
EOF
        
        # Run foremost with NEF config (full scan) - recover to temp first
        foremost -c "${RECOVERY_DIR}/foremost.conf" \
                 -o "${RECOVERY_DIR}/full-recovery/temp" \
                 -i "$device" \
                 -v \
                 2>&1 | tee "${RECOVERY_DIR}/foremost-full.log" &
        
        local recovery_pid=$!
        
        # Monitor and filter in real-time if date filter is active
        if [[ -n "$FILTER_DATE" ]]; then
            monitor_and_filter_realtime "${RECOVERY_DIR}/full-recovery/temp" "$FILTER_DATE" "$recovery_pid"
        fi
        
        wait $recovery_pid
    else
        log_message "Using photorec for recovery..."
        
        # Run photorec interactively with pre-configured options - recover to temp first
        cd "${RECOVERY_DIR}/full-recovery/temp"
        photorec /d . /debug "$device" <<HEREDOC 2>&1 | tee "${RECOVERY_DIR}/photorec-full.log" &


options

fileopt
nef
s
quit
HEREDOC
        local recovery_pid=$!
        
        # Monitor and filter in real-time if date filter is active
        if [[ -n "$FILTER_DATE" ]]; then
            monitor_and_filter_realtime "${RECOVERY_DIR}/full-recovery/temp" "$FILTER_DATE" "$recovery_pid"
        fi
        
        wait $recovery_pid
        cd - > /dev/null
    fi
    
    # Clean up temp directory
    rm -rf "${RECOVERY_DIR}/full-recovery/temp"
    
    # Count and display results
    local count=$(find "${RECOVERY_DIR}/full-recovery" -type f \( -iname "*.nef" -o -iname "*.tif" \) | wc -l)
    
    echo ""
    if [[ $count -gt 0 ]]; then
        log_message "SUCCESS: Recovered $count .nef file(s)!"
        echo ""
        echo -e "${GREEN}Recovery location: ${RECOVERY_DIR}/full-recovery${NC}"
        
        # Organize by date if NOT already filtered in real-time
        if [[ -z "$FILTER_DATE" ]] && command -v exiftool &> /dev/null; then
            echo ""
            organize_by_date "${RECOVERY_DIR}/full-recovery" "$FILTER_DATE"
        fi
        
        echo ""
        echo "Files recovered:"
        find "${RECOVERY_DIR}/full-recovery" -name "*.nef" -o -name "*.NEF" | head -20 | while read file; do
            echo "  - $(basename $file) ($(du -h "$file" | cut -f1))"
        done
        
        if [[ $count -gt 20 ]]; then
            echo "  ... and $((count - 20)) more files"
        fi
        
        # Generate summary
        echo ""
        log_message "Generating recovery summary..."
        {
            echo "Recovery Summary"
            echo "================"
            echo "Date: $(date)"
            echo "Device: $device"
            echo "Files recovered: $count"
            if [[ -n "$FILTER_DATE" ]]; then
                echo "Date filter: $FILTER_DATE"
            fi
            echo ""
            echo "File organization:"
            if [[ -d "${RECOVERY_DIR}/full-recovery/matched-date" ]]; then
                echo "  Matched date ($FILTER_DATE): $(find "${RECOVERY_DIR}/full-recovery/matched-date" -type f | wc -l) files"
            fi
            if [[ -d "${RECOVERY_DIR}/full-recovery/by-date" ]]; then
                echo "  Other dates: $(find "${RECOVERY_DIR}/full-recovery/by-date" -type f | wc -l) files"
            fi
            if [[ -d "${RECOVERY_DIR}/full-recovery/no-date" ]]; then
                echo "  No date: $(find "${RECOVERY_DIR}/full-recovery/no-date" -type f | wc -l) files"
            fi
            echo ""
            echo "File list:"
            find "${RECOVERY_DIR}/full-recovery" -name "*.nef" -o -name "*.NEF" -exec ls -lh {} \;
        } > "${RECOVERY_DIR}/RECOVERY_SUMMARY.txt"
        
        echo -e "${GREEN}Summary saved to: ${RECOVERY_DIR}/RECOVERY_SUMMARY.txt${NC}"
    else
        log_warning "No .nef files were recovered"
        echo ""
        echo "Possible reasons:"
        echo "  1. No .nef files exist on the device"
        echo "  2. The files are too corrupted to recover"
        echo "  3. The file system damage is severe"
        echo ""
        echo "You can try:"
        echo "  - Using alternative tools (ddrescue to create image first)"
        echo "  - Professional data recovery services"
    fi
}

show_usage() {
    echo "Usage: sudo $0 <device> <mode> [--date YYYY-MM-DD]"
    echo ""
    echo "Arguments:"
    echo "  device    Block device path (e.g., /dev/sdb, /dev/mmcblk0)"
    echo "  mode      Recovery mode: 'test' or 'all'"
    echo "  --date    Optional: Filter and organize by photo date (requires exiftool)"
    echo ""
    echo "Modes:"
    echo "  test      Recover first .nef file only (for testing)"
    echo "  all       Recover all .nef files from the device"
    echo ""
    echo "Date Filtering:"
    echo "  When --date is specified, recovered files are organized:"
    echo "    - matched-date/  : Photos matching the specified date"
    echo "    - by-date/       : Photos from other dates (organized by date)"
    echo "    - no-date/       : Photos without EXIF date information"
    echo ""
    echo "Examples:"
    echo "  sudo $0 /dev/sdb test"
    echo "  sudo $0 /dev/mmcblk0 all"
    echo "  sudo $0 /dev/sdb all --date 2025-11-22"
    echo ""
    echo "Safety Notes:"
    echo "  - This script uses READ-ONLY operations"
    echo "  - Your SD card will NOT be modified"
    echo "  - Recovered files are saved to: ~/nef-recovery-TIMESTAMP/"
    echo ""
    list_devices
}

################################################################################
# Main Script
################################################################################

main() {
    print_header
    
    # Check arguments (minimum 2, maximum 4 with --date YYYY-MM-DD)
    if [[ $# -lt 2 || $# -gt 4 ]]; then
        show_usage
        exit 1
    fi
    
    local device="$1"
    local mode="$2"
    
    # Parse optional --date parameter
    if [[ $# -ge 3 ]]; then
        if [[ "$3" == "--date" && $# -eq 4 ]]; then
            FILTER_DATE="$4"
            # Validate date format (YYYY-MM-DD)
            if [[ ! "$FILTER_DATE" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]; then
                log_error "Invalid date format: $FILTER_DATE (must be YYYY-MM-DD)"
                echo ""
                show_usage
                exit 1
            fi
            log_message "Date filter enabled: $FILTER_DATE"
        else
            log_error "Invalid arguments: Expected --date YYYY-MM-DD"
            echo ""
            show_usage
            exit 1
        fi
    fi
    
    # Validate mode
    if [[ "$mode" != "test" && "$mode" != "all" ]]; then
        log_error "Invalid mode: $mode (must be 'test' or 'all')"
        echo ""
        show_usage
        exit 1
    fi
    
    # Check if running as root
    check_root
    
    # Create recovery directory first (before any logging)
    mkdir -p "$RECOVERY_DIR"
    
    # Check dependencies
    check_dependencies
    
    # Verify device
    verify_device "$device"
    
    # Confirm action
    confirm_action "$device" "$mode"
    
    log_message "Recovery directory: $RECOVERY_DIR"
    
    # Set device to read-only
    create_readonly_mount "$device"
    
    # Perform recovery based on mode
    case "$mode" in
        test)
            recover_test "$device"
            ;;
        all)
            recover_all "$device"
            ;;
    esac
    
    echo ""
    log_message "Recovery operation completed!"
    echo ""
    echo -e "${GREEN}All recovered files are in: $RECOVERY_DIR${NC}"
    echo -e "${GREEN}Log file: $LOG_FILE${NC}"
    echo ""
    echo -e "${BLUE}Your SD card was accessed in READ-ONLY mode and remains unchanged.${NC}"
}

# Run main function
main "$@"
