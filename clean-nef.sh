#!/bin/bash

################################################################################
# NEF File Validator and Cleaner
# Purpose: Validate recovered .nef files and remove corrupted/unreadable ones
# Safety: Creates backup and detailed logs before removing any files
################################################################################

set -u  # Exit on undefined variable

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Configuration
RECOVERY_BASE="/home/strubloid/recovery"
QUARANTINE_DIR="${RECOVERY_BASE}/corrupted-files-$(date +%Y%m%d-%H%M%S)"
LOG_FILE="${QUARANTINE_DIR}/validation.log"
FILTER_DATE=""  # Optional date filter (format: YYYY-MM-DD)

################################################################################
# Functions
################################################################################

print_header() {
    echo -e "${BLUE}========================================${NC}"
    echo -e "${BLUE}  NEF File Validator & Cleaner${NC}"
    echo -e "${BLUE}========================================${NC}"
    echo ""
}

log_message() {
    local message="$1"
    echo -e "${GREEN}[$(date '+%Y-%m-%d %H:%M:%S')]${NC} $message"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $message" >> "$LOG_FILE" 2>/dev/null || true
}

log_error() {
    local message="$1"
    echo -e "${RED}[ERROR]${NC} $message"
    echo "[ERROR] $message" >> "$LOG_FILE" 2>/dev/null || true
}

log_warning() {
    local message="$1"
    echo -e "${YELLOW}[WARNING]${NC} $message"
    echo "[WARNING] $message" >> "$LOG_FILE" 2>/dev/null || true
}

log_good() {
    local message="$1"
    echo -e "${GREEN}[GOOD]${NC} $message"
    echo "[GOOD] $message" >> "$LOG_FILE" 2>/dev/null || true
}

log_bad() {
    local message="$1"
    echo -e "${RED}[BAD]${NC} $message"
    echo "[BAD] $message" >> "$LOG_FILE" 2>/dev/null || true
}

check_dependencies() {
    log_message "Checking dependencies..."
    
    local missing_deps=()
    local optional_missing=()
    
    # Check for file command (usually pre-installed)
    if ! command -v file &> /dev/null; then
        missing_deps+=("file")
    fi
    
    # Check for exiftool (highly recommended)
    if ! command -v exiftool &> /dev/null; then
        optional_missing+=("exiftool (libimage-exiftool-perl)")
    fi
    
    # Check for identify (ImageMagick)
    if ! command -v identify &> /dev/null; then
        optional_missing+=("imagemagick")
    fi
    
    if [ ${#missing_deps[@]} -ne 0 ]; then
        log_error "Missing required packages: ${missing_deps[*]}"
        echo ""
        echo "Please install missing packages:"
        echo "  Ubuntu/Debian: sudo apt-get install ${missing_deps[*]}"
        exit 1
    fi
    
    if [ ${#optional_missing[@]} -ne 0 ]; then
        log_warning "Missing optional packages: ${optional_missing[*]}"
        echo ""
        echo "For best validation, install:"
        echo "  Ubuntu/Debian: sudo apt-get install libimage-exiftool-perl imagemagick"
        echo ""
        read -p "Continue without optional tools? (yes/no): " continue_anyway
        if [[ "$continue_anyway" != "yes" ]]; then
            exit 0
        fi
    fi
    
    log_message "Dependencies check completed"
}

find_recovery_directories() {
    local dirs=()
    
    if [[ ! -d "$RECOVERY_BASE" ]]; then
        log_error "Recovery base directory not found: $RECOVERY_BASE"
        exit 1
    fi
    
    # Find all directories with nef files
    while IFS= read -r dir; do
        dirs+=("$dir")
    done < <(find "$RECOVERY_BASE" -type d -name "*recovery*" 2>/dev/null | sort)
    
    if [ ${#dirs[@]} -eq 0 ]; then
        log_error "No recovery directories found in $RECOVERY_BASE"
        exit 1
    fi
    
    echo "${dirs[@]}"
}

validate_nef_file() {
    local file="$1"
    local issues=()
    
    # Test 1: File exists and is readable
    if [[ ! -r "$file" ]]; then
        echo "BAD:0:File not readable"
        return 1
    fi
    
    # Test 2: File size check (NEF files should be at least 1MB)
    local size=$(stat -c "%s" "$file" 2>/dev/null || stat -f "%z" "$file" 2>/dev/null)
    if [[ $size -lt 1048576 ]]; then
        echo "BAD:0:File too small ($(numfmt --to=iec $size 2>/dev/null || echo ${size})B)"
        return 1
    fi
    
    # CRITICAL TEST: Try to actually DECODE the image with dcraw
    # This is the REAL test - can we actually open and read the RAW data?
    if command -v dcraw &> /dev/null; then
        # Use dcraw -i to identify the file (doesn't decode, just reads header)
        local dcraw_output=$(timeout 5s dcraw -i "$file" 2>&1)
        local dcraw_exit=$?
        
        if [[ $dcraw_exit -eq 124 ]]; then
            # Timeout - file is problematic
            echo "BAD:20:File processing timed out (corrupted)"
            return 1
        elif [[ $dcraw_exit -ne 0 ]]; then
            # dcraw CANNOT read this file - it's NOT a valid RAW file
            # This is THE definitive test - if dcraw can't read it, nothing can
            echo "BAD:10:Cannot decode RAW image (dcraw failed with non-zero exit)"
            return 1
        fi
        
        # CRITICAL: Check for error messages in output
        # dcraw -i sometimes returns exit code 0 even when it fails
        if echo "$dcraw_output" | grep -qi "cannot decode\|not found\|unable to"; then
            echo "BAD:10:Cannot decode RAW image (dcraw error)"
            return 1
        fi
        
        # Additional check: verify it's recognized as a valid camera file
        if ! echo "$dcraw_output" | grep -qi "NIKON\|Canon\|Sony\|Pentax\|Olympus\|is a"; then
            # dcraw didn't fail but also didn't recognize the camera
            echo "BAD:30:Unrecognized camera format"
            return 1
        fi
    else
        # Fallback to ImageMagick if dcraw not available
        if command -v identify &> /dev/null; then
            local identify_output=$(timeout 5s identify "$file" 2>&1)
            local identify_exit=$?
            
            if [[ $identify_exit -eq 124 ]]; then
                echo "BAD:20:File validation timed out (corrupted)"
                return 1
            elif [[ $identify_exit -ne 0 ]]; then
                # Check for specific error messages
                if echo "$identify_output" | grep -qi "Unsupported file format\|not RAW file\|no decode delegate"; then
                    echo "BAD:10:Not a valid RAW/NEF file - cannot decode"
                    return 1
                else
                    echo "BAD:15:Cannot read image data"
                    return 1
                fi
            fi
        else
            # No decoder tools available - can only do basic checks
            log_warning "No image decoder (dcraw/ImageMagick) available - validation limited"
        fi
    fi
    
    # If we got here, the file passed all critical tests
    return 0
}

get_photo_date() {
    local file="$1"
    
    # Try to extract date using exiftool (most reliable)
    if command -v exiftool &> /dev/null; then
        local photo_date=$(exiftool -DateTimeOriginal -d "%Y-%m-%d" -s -s -s "$file" 2>/dev/null)
        if [[ -n "$photo_date" ]] && [[ "$photo_date" != "-" ]]; then
            echo "$photo_date"
            return 0
        fi
    fi
    
    # Fallback to dcraw for EXIF data
    if command -v dcraw &> /dev/null; then
        local dcraw_info=$(dcraw -i -v "$file" 2>&1)
        # Try to extract timestamp from dcraw output
        local timestamp=$(echo "$dcraw_info" | grep -i "timestamp" | head -1 | awk '{print $3}')
        if [[ -n "$timestamp" ]]; then
            # Convert timestamp to date (assuming Unix timestamp)
            local photo_date=$(date -d "@$timestamp" "+%Y-%m-%d" 2>/dev/null)
            if [[ -n "$photo_date" ]]; then
                echo "$photo_date"
                return 0
            fi
        fi
    fi
    
    # If all methods fail, return empty
    echo ""
    return 1
}

matches_date_filter() {
    local file="$1"
    local filter_date="$2"
    
    # If no filter is set, all files match
    if [[ -z "$filter_date" ]]; then
        return 0
    fi
    
    # Get the photo date
    local photo_date=$(get_photo_date "$file")
    
    # If we couldn't get the date, exclude the file
    if [[ -z "$photo_date" ]]; then
        return 1
    fi
    
    # Check if dates match
    if [[ "$photo_date" == "$filter_date" ]]; then
        return 0
    else
        return 1
    fi
}

process_directory() {
    local target_dir="$1"
    local mode="$2"  # "check" or "clean"
    
    log_message "Processing directory: $target_dir"
    
    if [[ -n "$FILTER_DATE" ]]; then
        log_message "Date filter active: Only processing photos from $FILTER_DATE"
    fi
    
    # Find all NEF files
    local nef_files=()
    while IFS= read -r file; do
        nef_files+=("$file")
    done < <(find "$target_dir" -type f \( -iname "*.nef" -o -iname "*.tif" \) 2>/dev/null | sort)
    
    if [ ${#nef_files[@]} -eq 0 ]; then
        log_warning "No .nef files found in $target_dir"
        return
    fi
    
    log_message "Found ${#nef_files[@]} NEF/TIFF files to scan"
    echo ""
    
    local good_count=0
    local bad_count=0
    local questionable_count=0
    local skipped_count=0
    local good_files=()
    local bad_files=()
    local questionable_files=()
    
    # Validate each file
    local current=0
    local last_report=0
    for file in "${nef_files[@]}"; do
        current=$((current + 1))
        local filename=$(basename "$file")
        
        # Show progress every 10 files or at milestones
        if [[ $((current % 10)) -eq 0 ]] || [[ $current -eq 1 ]] || [[ $current -eq ${#nef_files[@]} ]]; then
            printf "\rProcessing: [%4d/%4d] %s%-40s" "$current" "${#nef_files[@]}" "$filename" ""
            last_report=$current
        fi
        
        # Apply date filter first (if set)
        if [[ -n "$FILTER_DATE" ]]; then
            if ! matches_date_filter "$file" "$FILTER_DATE"; then
                skipped_count=$((skipped_count + 1))
                continue
            fi
        fi
        
        # Call validation and capture both output and exit code
        # We must capture exit code immediately after the command substitution
        local result
        result=$(validate_nef_file "$file" 2>&1; exit $?)
        local exit_code=$?
        
        if [[ $exit_code -eq 0 ]]; then
            # Good file
            good_count=$((good_count + 1))
            good_files+=("$file")
        elif [[ $exit_code -eq 2 ]]; then
            # Questionable file
            questionable_count=$((questionable_count + 1))
            questionable_files+=("$file|$result")
        else
            # Bad file
            bad_count=$((bad_count + 1))
            bad_files+=("$file|$result")
        fi
    done
    
    echo ""
    echo ""
    
    # Display results
    log_message "Validation completed!"
    echo ""
    echo -e "${CYAN}═══════════════════════════════════════${NC}"
    echo -e "${GREEN}✓ Good files:        $good_count${NC}"
    echo -e "${YELLOW}⚠ Questionable files: $questionable_count${NC}"
    echo -e "${RED}✗ Bad files:         $bad_count${NC}"
    if [[ -n "$FILTER_DATE" ]]; then
        echo -e "${BLUE}⊘ Skipped (date):    $skipped_count${NC}"
    fi
    echo -e "${CYAN}═══════════════════════════════════════${NC}"
    echo ""
    
    # Show bad files details
    if [[ $bad_count -gt 0 ]]; then
        echo -e "${RED}Bad files (cannot be opened):${NC}"
        for entry in "${bad_files[@]}"; do
            IFS='|' read -r file info <<< "$entry"
            echo "  ✗ $(basename "$file")"
            if [[ -n "$info" ]]; then
                IFS=':' read -r status score issues <<< "$info"
                echo "    Score: ${score}% | Issues: $issues"
            fi
        done
        echo ""
    fi
    
    # Show questionable files details
    if [[ $questionable_count -gt 0 ]]; then
        echo -e "${YELLOW}Questionable files (might have issues):${NC}"
        for entry in "${questionable_files[@]}"; do
            IFS='|' read -r file info <<< "$entry"
            echo "  ⚠ $(basename "$file")"
            if [[ -n "$info" ]]; then
                IFS=':' read -r status score issues <<< "$info"
                echo "    Score: ${score}% | Issues: $issues"
            fi
        done
        echo ""
    fi
    
    # Clean mode: move bad files to quarantine
    if [[ "$mode" == "clean" ]]; then
        if [[ $bad_count -gt 0 ]] || [[ $questionable_count -gt 0 ]]; then
            echo ""
            echo -e "${YELLOW}Cleaning mode: Bad files will be moved to quarantine${NC}"
            echo -e "${YELLOW}Quarantine location: $QUARANTINE_DIR${NC}"
            echo ""
            
            # Ask what to do with questionable files
            local move_questionable="no"
            if [[ $questionable_count -gt 0 ]]; then
                read -p "Also move questionable files? (yes/no): " move_questionable
            fi
            
            read -p "Continue with cleanup? (yes/no): " confirm_clean
            if [[ "$confirm_clean" == "yes" ]]; then
                mkdir -p "$QUARANTINE_DIR"
                
                # Move bad files
                for entry in "${bad_files[@]}"; do
                    IFS='|' read -r file info <<< "$entry"
                    local dest="$QUARANTINE_DIR/bad/$(basename "$file")"
                    mkdir -p "$(dirname "$dest")"
                    mv "$file" "$dest"
                    log_bad "Moved: $(basename "$file")"
                done
                
                # Move questionable files if requested
                if [[ "$move_questionable" == "yes" ]]; then
                    for entry in "${questionable_files[@]}"; do
                        IFS='|' read -r file info <<< "$entry"
                        local dest="$QUARANTINE_DIR/questionable/$(basename "$file")"
                        mkdir -p "$(dirname "$dest")"
                        mv "$file" "$dest"
                        log_warning "Moved questionable: $(basename "$file")"
                    done
                fi
                
                echo ""
                log_message "Cleanup completed!"
                log_message "Bad files moved to: $QUARANTINE_DIR/bad/"
                if [[ "$move_questionable" == "yes" ]]; then
                    log_message "Questionable files moved to: $QUARANTINE_DIR/questionable/"
                fi
                log_message "Good files remain in: $target_dir"
            else
                log_message "Cleanup cancelled"
            fi
        else
            echo ""
            log_message "No files to clean - all files are good! ✓"
        fi
    fi
    
    # Generate report
    {
        echo "NEF File Validation Report"
        echo "=========================="
        echo "Date: $(date)"
        echo "Directory: $target_dir"
        echo ""
        echo "Summary:"
        echo "  Total files:        ${#nef_files[@]}"
        echo "  Good files:         $good_count"
        echo "  Questionable files: $questionable_count"
        echo "  Bad files:          $bad_count"
        echo ""
        echo "Good files:"
        for file in "${good_files[@]}"; do
            echo "  ✓ $(basename "$file") ($(du -h "$file" | cut -f1))"
        done
        echo ""
        if [[ $questionable_count -gt 0 ]]; then
            echo "Questionable files:"
            for entry in "${questionable_files[@]}"; do
                IFS='|' read -r file info <<< "$entry"
                echo "  ⚠ $(basename "$file") - $info"
            done
            echo ""
        fi
        if [[ $bad_count -gt 0 ]]; then
            echo "Bad files:"
            for entry in "${bad_files[@]}"; do
                IFS='|' read -r file info <<< "$entry"
                echo "  ✗ $(basename "$file") - $info"
            done
        fi
    } > "${QUARANTINE_DIR}/validation-report.txt"
    
    log_message "Report saved to: ${QUARANTINE_DIR}/validation-report.txt"
}

show_usage() {
    echo "Usage: $0 [directory] [mode] [--date YYYY-MM-DD]"
    echo ""
    echo "Arguments:"
    echo "  directory   Path to recovery directory (optional)"
    echo "              If not provided, will search for recovery directories"
    echo "  mode        'check' or 'clean' (default: check)"
    echo "  --date      Filter by photo date (format: YYYY-MM-DD)"
    echo "              Only process photos taken on this date"
    echo ""
    echo "Modes:"
    echo "  check       Only validate files, don't remove anything"
    echo "  clean       Validate and move bad files to quarantine"
    echo ""
    echo "Examples:"
    echo "  $0"
    echo "  $0 /home/strubloid/recovery/recovery-20231123-165940 check"
    echo "  $0 /home/strubloid/recovery/recovery-20231123-165940 clean"
    echo "  $0 /path/to/recovery check --date 2025-11-22"
    echo "  $0 /path/to/recovery clean --date 2025-11-22"
    echo ""
}

################################################################################
# Main Script
################################################################################

main() {
    print_header
    
    local target_dir=""
    local mode="check"
    
    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case "$1" in
            -h|--help)
                show_usage
                exit 0
                ;;
            --date)
                if [[ -n "$2" ]] && [[ "$2" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]; then
                    FILTER_DATE="$2"
                    shift 2
                else
                    log_error "Invalid date format. Use YYYY-MM-DD (e.g., 2025-11-22)"
                    exit 1
                fi
                ;;
            check|clean)
                mode="$1"
                shift
                ;;
            *)
                if [[ -z "$target_dir" ]]; then
                    target_dir="$1"
                    shift
                else
                    log_error "Unknown argument: $1"
                    show_usage
                    exit 1
                fi
                ;;
        esac
    done
    
    # Validate mode
    if [[ "$mode" != "check" ]] && [[ "$mode" != "clean" ]]; then
        log_error "Invalid mode: $mode (must be 'check' or 'clean')"
        echo ""
        show_usage
        exit 1
    fi
    
    # Check dependencies
    check_dependencies
    
    # Create quarantine directory for logs
    mkdir -p "$QUARANTINE_DIR"
    
    # Find target directory if not provided
    if [[ -z "$target_dir" ]]; then
        log_message "Searching for recovery directories..."
        local dirs=($(find_recovery_directories))
        
        if [ ${#dirs[@]} -eq 0 ]; then
            log_error "No recovery directories found"
            exit 1
        fi
        
        echo ""
        echo "Found recovery directories:"
        local i=1
        for dir in "${dirs[@]}"; do
            local count=$(find "$dir" -type f \( -iname "*.nef" -o -iname "*.tif" \) 2>/dev/null | wc -l)
            echo "  [$i] $dir ($count files)"
            i=$((i + 1))
        done
        echo ""
        
        if [ ${#dirs[@]} -eq 1 ]; then
            target_dir="${dirs[0]}"
            log_message "Auto-selected: $target_dir"
        else
            read -p "Select directory (1-${#dirs[@]}): " selection
            if [[ "$selection" =~ ^[0-9]+$ ]] && [[ $selection -ge 1 ]] && [[ $selection -le ${#dirs[@]} ]]; then
                target_dir="${dirs[$((selection - 1))]}"
            else
                log_error "Invalid selection"
                exit 1
            fi
        fi
    fi
    
    # Validate target directory
    if [[ ! -d "$target_dir" ]]; then
        log_error "Directory not found: $target_dir"
        exit 1
    fi
    
    echo ""
    log_message "Mode: $mode"
    echo ""
    
    # Process directory
    process_directory "$target_dir" "$mode"
    
    echo ""
    log_message "All operations completed!"
    echo ""
    echo -e "${CYAN}═══════════════════════════════════════${NC}"
    echo -e "${GREEN}Log file: $LOG_FILE${NC}"
    echo -e "${GREEN}Report:   ${QUARANTINE_DIR}/validation-report.txt${NC}"
    echo -e "${CYAN}═══════════════════════════════════════${NC}"
}

# Run main function
main "$@"
