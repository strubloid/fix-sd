# NEF Recovery with Date Filter

## Overview
The `clean-nef.sh` script now supports filtering recovered NEF files by the date the photo was taken. This is useful when you want to recover only photos from a specific date.

## Usage

### Basic syntax:
```bash
./clean-nef.sh [directory] [mode] --date YYYY-MM-DD
```

### Parameters:
- **directory**: Path to recovery directory (optional)
- **mode**: `check` or `clean` (default: check)
- **--date**: Filter by photo date in format YYYY-MM-DD (e.g., 2025-11-22)

## Examples

### 1. Check files from a specific date (dry run):
```bash
./clean-nef.sh /path/to/recovery/nef check --date 2025-11-22
```
This will scan all NEF files and show only those taken on November 22, 2025.

### 2. Clean files from a specific date:
```bash
./clean-nef.sh /path/to/recovery/nef clean --date 2025-11-22
```
This will:
- Scan all NEF files
- Filter for photos taken on 2025-11-22
- Validate those files
- Move bad files to quarantine
- Keep only good files from that date

### 3. Check all files (no date filter):
```bash
./clean-nef.sh /path/to/recovery/nef check
```
Standard validation without date filtering.

## How it works

1. **Date Extraction**: The script uses `exiftool` to read the DateTimeOriginal EXIF field from each NEF file
2. **Filtering**: Only files with a matching date are validated
3. **Skipped Files**: Files without EXIF dates or with different dates are skipped and counted separately
4. **Results**: The summary shows:
   - ✓ Good files (matching date, valid)
   - ✗ Bad files (matching date, corrupted)
   - ⊘ Skipped (different date or no date)

## Requirements

- `exiftool` must be installed for date filtering to work
  ```bash
  sudo apt-get install libimage-exiftool-perl
  ```

## Output Example

```
═══════════════════════════════════════
✓ Good files:        33
⚠ Questionable files: 0
✗ Bad files:         0
⊘ Skipped (date):    32
═══════════════════════════════════════
```

This shows:
- 33 valid files from the specified date
- 0 bad files from that date
- 32 files skipped (different dates)

## Tips

1. **Find available dates first**: Use exiftool to check what dates are in your recovery:
   ```bash
   exiftool -DateTimeOriginal -d "%Y-%m-%d" -s -s -s /path/to/recovery/*.nef | sort -u
   ```

2. **Process multiple dates**: Run the script multiple times with different dates:
   ```bash
   ./clean-nef.sh /path/to/recovery check --date 2025-11-22
   ./clean-nef.sh /path/to/recovery check --date 2025-11-23
   ```

3. **Combine with clean mode**: After checking, run with clean mode to quarantine bad files:
   ```bash
   # First check
   ./clean-nef.sh /path/to/recovery check --date 2025-11-22
   
   # Then clean if satisfied
   ./clean-nef.sh /path/to/recovery clean --date 2025-11-22
   ```

## Notes

- Files without EXIF dates will be skipped when using date filter
- Corrupted files that can't be read will not have their dates checked
- The date filter only checks the date portion (YYYY-MM-DD), not time
