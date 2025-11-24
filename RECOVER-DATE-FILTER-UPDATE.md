# recover-nef.sh - Date Filter Feature Update

## Overview
Added date filtering and automatic file organization to `recover-nef.sh`, allowing you to recover files from your SD card and automatically organize them by date in a single operation.

## What's New

### New Feature: Date Filtering During Recovery
You can now specify a date filter when recovering files:
```bash
sudo ./recover-nef.sh /dev/sdb all --date 2025-11-22
```

### Automatic File Organization
When files are recovered, they are automatically organized into subdirectories:

- **matched-date/** - Photos matching your specified date (when using --date)
- **by-date/YYYY-MM-DD/** - Photos from other dates, organized by capture date
- **no-date/** - Photos without EXIF date information

## Usage

### Basic Recovery (No Date Filter)
```bash
# Test mode - recover first file only
sudo ./recover-nef.sh /dev/sdb test

# Full recovery - all files
sudo ./recover-nef.sh /dev/sdb all
```

### Recovery with Date Filter
```bash
# Recover all files and organize by date, highlighting photos from 2025-11-22
sudo ./recover-nef.sh /dev/sdb all --date 2025-11-22

# Test mode with date filter
sudo ./recover-nef.sh /dev/sdb test --date 2025-11-22
```

## How It Works

1. **Recovery Phase**: Uses photorec/foremost to recover all NEF files from the SD card
2. **Organization Phase**: After recovery completes:
   - Extracts DateTimeOriginal from each file's EXIF data
   - Creates organized directory structure
   - Moves files to appropriate date-based folders
   - Generates detailed summary report

## Output Structure

### Without Date Filter
```
~/nef-recovery-TIMESTAMP/
├── full-recovery/
│   ├── by-date/
│   │   ├── 2025-11-21/
│   │   ├── 2025-11-22/
│   │   └── 2025-11-23/
│   └── no-date/
└── RECOVERY_SUMMARY.txt
```

### With Date Filter (--date 2025-11-22)
```
~/nef-recovery-TIMESTAMP/
├── full-recovery/
│   ├── matched-date/          ← Your target photos!
│   ├── by-date/
│   │   ├── 2025-11-21/
│   │   └── 2025-11-23/
│   └── no-date/
└── RECOVERY_SUMMARY.txt
```

## Requirements

### Basic Recovery
- **photorec** (from testdisk package) or **foremost**
- Root/sudo access

### Date Filtering
- **exiftool** (libimage-exiftool-perl package)
- Root/sudo access

### Installing exiftool
```bash
sudo apt install libimage-exiftool-perl
```

## Examples

### Example 1: Find Your Wedding Photos
```bash
# Your wedding was on 2024-06-15
sudo ./recover-nef.sh /dev/sdb all --date 2024-06-15
# Result: Wedding photos in matched-date/, others organized by date
```

### Example 2: Recover Vacation Photos
```bash
# Find all photos from your vacation day
sudo ./recover-nef.sh /dev/mmcblk0 all --date 2025-07-10
```

### Example 3: Test First, Then Full Recovery
```bash
# Step 1: Test to verify device works
sudo ./recover-nef.sh /dev/sdb test --date 2025-11-22

# Step 2: If successful, do full recovery
sudo ./recover-nef.sh /dev/sdb all --date 2025-11-22
```

## Summary Report

After recovery, check `RECOVERY_SUMMARY.txt` for:
- Total files recovered
- Files per date category
- Complete file list with sizes
- Recovery timestamp

## Code Changes

### New Functions Added
1. **get_photo_date()** - Extracts DateTimeOriginal from EXIF data
2. **organize_by_date()** - Organizes recovered files into date-based directories

### Modified Functions
1. **check_dependencies()** - Now checks for exiftool when date filter is used
2. **recover_all()** - Calls organize_by_date() after recovery
3. **recover_test()** - Calls organize_by_date() after recovery
4. **show_usage()** - Updated to document --date parameter
5. **main()** - Added argument parsing for --date parameter with validation

### New Configuration Variable
- **FILTER_DATE** - Stores the date filter value (YYYY-MM-DD format)

## Safety Features

- **READ-ONLY Operations**: Your SD card is never modified
- **Date Validation**: Ensures date format is YYYY-MM-DD
- **Dependency Checking**: Verifies exiftool is available when using date filter
- **Error Handling**: Gracefully handles files without EXIF dates
- **Detailed Logging**: All operations logged to photorec.log

## Workflow Integration

This feature works seamlessly with the existing workflow:

1. **Recover** → Use `recover-nef.sh --date YYYY-MM-DD`
2. **Validate** → Use `clean-nef.sh --date YYYY-MM-DD` (if needed)
3. **Find Dates** → Use `find-dates.sh` to discover available dates

## Tips

1. **Use Test Mode First**: Always test with `test` mode before doing full recovery
2. **Check Summary**: Review RECOVERY_SUMMARY.txt to see file counts per date
3. **Combine with clean-nef.sh**: After recovery, validate files with clean-nef.sh
4. **Find Available Dates**: If unsure what dates exist, recover first, then use find-dates.sh

## Troubleshooting

### "exiftool not found" error with --date
```bash
sudo apt install libimage-exiftool-perl
```

### Files in no-date/ folder
- Some files may have corrupted or missing EXIF data
- These can still be valid photos, just without capture date
- Use dcraw or a photo viewer to check them manually

### Date format error
- Must use YYYY-MM-DD format
- Examples: 2025-11-22, 2024-06-15, 2023-01-01
- Wrong: 11/22/2025, 22-11-2025, 2025/11/22

## Related Tools

- **clean-nef.sh** - Validate recovered files, with date filtering support
- **find-dates.sh** - Scan directory and list all available photo dates
- See DATE-FILTER-README.md for complete date filtering documentation

## Support

For questions or issues:
1. Check the usage message: `./recover-nef.sh`
2. Review DATE-FILTER-README.md for date filtering details
3. Check logs in RECOVERY_SUMMARY.txt and photorec.log
