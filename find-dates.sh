#!/bin/bash

################################################################################
# Find Available Photo Dates
# Purpose: Scan NEF files and list all unique photo dates
################################################################################

if [[ $# -lt 1 ]]; then
    echo "Usage: $0 <directory>"
    echo ""
    echo "Example:"
    echo "  $0 /home/strubloid/recovery/nef"
    exit 1
fi

RECOVERY_DIR="$1"

if [[ ! -d "$RECOVERY_DIR" ]]; then
    echo "Error: Directory not found: $RECOVERY_DIR"
    exit 1
fi

echo "Scanning NEF files for photo dates..."
echo "Directory: $RECOVERY_DIR"
echo ""

if ! command -v exiftool &> /dev/null; then
    echo "Error: exiftool is not installed"
    echo "Install it with: sudo apt-get install libimage-exiftool-perl"
    exit 1
fi

echo "Finding all NEF files..."
NEF_FILES=$(find "$RECOVERY_DIR" -type f -iname "*.nef" | wc -l)
echo "Found $NEF_FILES NEF files"
echo ""

echo "Extracting dates (this may take a while)..."
echo ""

# Extract dates and show progress
dates_file=$(mktemp)
count=0
total=$NEF_FILES

find "$RECOVERY_DIR" -type f -iname "*.nef" | while read -r file; do
    count=$((count + 1))
    if [[ $((count % 100)) -eq 0 ]] || [[ $count -eq $total ]]; then
        printf "\rProgress: %d/%d files processed..." "$count" "$total"
    fi
    
    photo_date=$(exiftool -DateTimeOriginal -d "%Y-%m-%d" -s -s -s "$file" 2>/dev/null)
    if [[ -n "$photo_date" ]] && [[ "$photo_date" != "-" ]]; then
        echo "$photo_date" >> "$dates_file"
    fi
done

echo ""
echo ""
echo "=== Available Photo Dates ==="
echo ""

if [[ -s "$dates_file" ]]; then
    # Count and display unique dates
    sort "$dates_file" | uniq -c | sort -rn | while read -r count date; do
        printf "  %s : %4d photos\n" "$date" "$count"
    done
    
    echo ""
    echo "=== Summary ==="
    total_with_dates=$(wc -l < "$dates_file")
    unique_dates=$(sort "$dates_file" | uniq | wc -l)
    no_dates=$((NEF_FILES - total_with_dates))
    
    echo "  Total files:           $NEF_FILES"
    echo "  Files with dates:      $total_with_dates"
    echo "  Files without dates:   $no_dates"
    echo "  Unique dates found:    $unique_dates"
else
    echo "  No dates found in NEF files"
fi

rm -f "$dates_file"
echo ""
