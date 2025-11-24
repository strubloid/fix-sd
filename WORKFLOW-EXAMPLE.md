# NEF Recovery Workflow with Date Filter

## Complete Example: Recovering Photos from November 22, 2025

### Step 1: Find Available Dates
First, scan your recovery directory to see what dates are available:

```bash
./find-dates.sh /home/strubloid/recovery/nef
```

**Example output:**
```
=== Available Photo Dates ===

  2025-11-22 :   33 photos
  2025-11-21 :   15 photos
  2025-11-20 :   42 photos

=== Summary ===
  Total files:           150
  Files with dates:      90
  Files without dates:   60
  Unique dates found:    3
```

### Step 2: Check Files from Specific Date
Validate files from a specific date without removing anything:

```bash
./clean-nef.sh /home/strubloid/recovery/nef check --date 2025-11-22
```

**Example output:**
```
[2025-11-24 11:33:10] Date filter active: Only processing photos from 2025-11-22
[2025-11-24 11:33:10] Found 150 NEF/TIFF files to scan

Processing: [ 150/ 150] 01910016.nef

═══════════════════════════════════════
✓ Good files:        28
⚠ Questionable files: 0
✗ Bad files:         5
⊘ Skipped (date):    117
═══════════════════════════════════════
```

This shows:
- 28 valid photos from Nov 22
- 5 corrupted photos from Nov 22
- 117 files skipped (other dates or no date)

### Step 3: Review Bad Files
Check which files from that date are corrupted:

```bash
cat /home/strubloid/recovery/corrupted-files-*/validation-report.txt
```

### Step 4: Clean Up (Remove Bad Files)
If satisfied with the results, run in clean mode:

```bash
./clean-nef.sh /home/strubloid/recovery/nef clean --date 2025-11-22
```

This will:
1. Scan all files
2. Filter for photos from 2025-11-22
3. Move the 5 bad files to quarantine
4. Keep the 28 good files

**Final result:**
- 28 valid photos from Nov 22 ready to use
- 5 corrupted photos from Nov 22 quarantined
- All other photos untouched

### Step 5: Process Other Dates
Repeat for other dates:

```bash
# Process Nov 21 photos
./clean-nef.sh /home/strubloid/recovery/nef clean --date 2025-11-21

# Process Nov 20 photos
./clean-nef.sh /home/strubloid/recovery/nef clean --date 2025-11-20
```

### Step 6: Process Files Without Dates
Finally, process remaining files (those without EXIF dates):

```bash
./clean-nef.sh /home/strubloid/recovery/nef clean
```

## Quick Reference

| Command | Purpose |
|---------|---------|
| `./find-dates.sh <dir>` | List all available dates |
| `./clean-nef.sh <dir> check --date YYYY-MM-DD` | Validate specific date (dry run) |
| `./clean-nef.sh <dir> clean --date YYYY-MM-DD` | Clean specific date |
| `./clean-nef.sh <dir> check` | Validate all files |
| `./clean-nef.sh <dir> clean` | Clean all files |

## Tips

1. **Always check before cleaning**: Run with `check` mode first to see what will happen
2. **Process one date at a time**: Easier to manage and review
3. **Keep quarantine directory**: Don't delete it until you're sure all good files are recovered
4. **Files without dates**: These might be corrupted or partially recovered - process separately

## Real-World Scenario

You had a memory card failure on November 22. You want to recover only photos from that day:

```bash
# 1. Find what dates are available
./find-dates.sh /home/strubloid/recovery/nef

# 2. Check files from Nov 22
./clean-nef.sh /home/strubloid/recovery/nef check --date 2025-11-22

# 3. Review the results and list of good files

# 4. Clean if satisfied
./clean-nef.sh /home/strubloid/recovery/nef clean --date 2025-11-22

# 5. Your good photos from Nov 22 are now in the recovery directory
#    Bad photos are in: /home/strubloid/recovery/corrupted-files-*/bad/
```

Done! You now have all recoverable photos from November 22, 2025.
