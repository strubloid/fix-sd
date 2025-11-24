# NEF File Validator & Cleaner

This script validates recovered .nef files and removes corrupted/unreadable ones, keeping only the good working files.

## Features

✅ **Multi-level validation** - Tests files using 6 different methods  
✅ **Safe operation** - Moves bad files to quarantine instead of deleting  
✅ **Detailed reports** - Complete logs and validation reports  
✅ **Smart detection** - Identifies good, questionable, and bad files  
✅ **No data loss** - Everything is moved to quarantine, nothing is permanently deleted  

## How It Works

The script validates each .nef file using multiple tests:

1. **File readability** - Can the file be opened?
2. **File size** - Is it large enough to be a real NEF file? (min 1MB)
3. **File type** - Does the system recognize it as a TIFF/image?
4. **TIFF header** - Does it have a valid TIFF header?
5. **EXIF metadata** - Can exiftool read camera data? (if installed)
6. **Image validation** - Can ImageMagick identify it? (if installed)

Each file gets a **validation score**:
- **80-100%**: ✓ Good file (kept)
- **50-79%**: ⚠ Questionable (might have minor issues)
- **0-49%**: ✗ Bad file (moved to quarantine)

## Installation

### Required Tools

```bash
# Already installed
sudo apt-get install file
```

### Optional (Highly Recommended)

```bash
# For best validation results
sudo apt-get install libimage-exiftool-perl imagemagick
```

## Usage

### Check Mode (Safe - No Changes)

Validates files and shows results without moving anything:

```bash
./clean-nef.sh
```

or specify a directory:

```bash
./clean-nef.sh /home/strubloid/recovery/recovery-20251123-165940 check
```

### Clean Mode (Moves Bad Files)

Validates and moves bad/corrupted files to quarantine:

```bash
./clean-nef.sh /home/strubloid/recovery/recovery-20251123-165940 clean
```

## Examples

### Example 1: Auto-detect and Check

```bash
cd /home/strubloid/Apps/fix-sd
./clean-nef.sh
```

The script will:
1. Find all recovery directories
2. Let you select which one to process
3. Validate all files
4. Show you the results (no files moved)

### Example 2: Clean Specific Directory

```bash
./clean-nef.sh /home/strubloid/recovery/recovery-20251123-165940 clean
```

The script will:
1. Validate all .nef files
2. Show you bad and questionable files
3. Ask if you want to move questionable files too
4. Move bad files to quarantine
5. Keep good files in place

## Output

### Validation Results

```
═══════════════════════════════════════
✓ Good files:        45
⚠ Questionable files: 5
✗ Bad files:         15
═══════════════════════════════════════
```

### Bad Files Details

For each bad file, you'll see:
- File name
- Validation score percentage
- Specific issues found

Example:
```
✗ 00066048.nef
  Score: 33% | Issues: File too small: 512KB Invalid TIFF header
```

## File Organization

After cleaning:

```
/home/strubloid/recovery/
├── recovery-20251123-165940/         # Original recovery
│   └── nef/                         # Only GOOD files remain here
│       ├── 00119552.nef             # ✓ Good
│       ├── 00176384.nef             # ✓ Good
│       └── ...
│
└── corrupted-files-20251123-180000/  # Quarantine
    ├── bad/                         # Bad files (< 50% score)
    │   ├── 00066048.nef
    │   └── ...
    ├── questionable/                # Questionable files (if moved)
    │   ├── 00342784.nef
    │   └── ...
    ├── validation.log               # Detailed log
    └── validation-report.txt        # Complete report
```

## Reports Generated

### validation.log
Complete timestamped log of all operations:
```
[2025-11-23 17:00:00] Processing directory: ...
[GOOD] File validated: 00119552.nef
[BAD] Moved: 00066048.nef
```

### validation-report.txt
Structured summary with all file details:
```
NEF File Validation Report
==========================
Date: Sun Nov 23 17:00:00 2025
Directory: /home/strubloid/recovery/recovery-20251123-165940

Summary:
  Total files:        65
  Good files:         45
  Questionable files: 5
  Bad files:          15

Good files:
  ✓ 00119552.nef (41M)
  ✓ 00176384.nef (13M)
  ...

Bad files:
  ✗ 00066048.nef - BAD:33:File too small: 512KB Invalid TIFF header
  ...
```

## Safety Features

✅ **No permanent deletion** - Files are moved, not deleted  
✅ **Complete logs** - Every action is recorded  
✅ **Confirmation required** - Asks before moving files  
✅ **Quarantine directory** - Bad files are safely stored  
✅ **Detailed reports** - Know exactly what happened  

## Recovery Options

If you accidentally move files:

1. **Check quarantine directory:**
   ```bash
   ls -lh /home/strubloid/recovery/corrupted-files-*/
   ```

2. **Move files back if needed:**
   ```bash
   mv /home/strubloid/recovery/corrupted-files-*/bad/* /home/strubloid/recovery/recovery-*/nef/
   ```

3. **Review validation report:**
   ```bash
   cat /home/strubloid/recovery/corrupted-files-*/validation-report.txt
   ```

## Common Scenarios

### All files are good
```
✓ Good files:        65
⚠ Questionable files: 0
✗ Bad files:         0

No files to clean - all files are good! ✓
```

### Some files are corrupted
```
✓ Good files:        45
⚠ Questionable files: 5
✗ Bad files:         15

Cleaning mode: Bad files will be moved to quarantine
Also move questionable files? (yes/no): no
Continue with cleanup? (yes/no): yes

[BAD] Moved: 00066048.nef
[BAD] Moved: 00066054.nef
...
Cleanup completed!
```

## Tips

1. **Always run in check mode first** to see what will happen
2. **Keep questionable files** initially - review them manually
3. **Check the validation report** to understand why files failed
4. **Keep quarantine directory** until you're sure everything is good
5. **Install exiftool and imagemagick** for best validation accuracy

## Troubleshooting

### "No recovery directories found"
Make sure you have recovery directories in `/home/strubloid/recovery/`

### "Missing optional packages"
Install for better validation:
```bash
sudo apt-get install libimage-exiftool-perl imagemagick
```

### Files marked as bad but look fine
- Check the validation report for specific issues
- Questionable files (50-79%) might still be usable
- Some partially recovered files might have metadata issues but still be viewable

### Want to restore quarantined files
```bash
# List quarantined files
ls -lh /home/strubloid/recovery/corrupted-files-*/bad/

# Move specific file back
mv /home/strubloid/recovery/corrupted-files-*/bad/FILENAME.nef \
   /home/strubloid/recovery/recovery-*/nef/
```

---

**Remember:** The script NEVER permanently deletes files - everything goes to quarantine where you can review and recover if needed! 🎯
