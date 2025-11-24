# NEF Image Recovery Tool

Safe recovery tool for .nef (Nikon RAW) images from unmountable SD cards.

## Features

✅ **100% Safe** - Uses READ-ONLY operations, will never damage your SD card  
✅ **Two Modes** - Test mode (single file) and Full recovery (all files)  
✅ **Professional Tools** - Uses PhotoRec for reliable file recovery  
✅ **Detailed Logging** - Complete recovery logs for troubleshooting  
✅ **File Verification** - Optional metadata verification with exiftool  

## Prerequisites

Install required dependencies:

### Ubuntu/Debian
```bash
sudo apt-get update
sudo apt-get install testdisk
```

### Fedora/RHEL
```bash
sudo dnf install testdisk
```

### Arch Linux
```bash
sudo pacman -S testdisk
```

### Optional (for verification)
```bash
# Ubuntu/Debian
sudo apt-get install exiftool

# Fedora/RHEL
sudo dnf install perl-Image-ExifTool

# Arch
sudo pacman -S perl-image-exiftool
```

## Usage

### Step 1: Find Your SD Card Device

First, identify your SD card device:

```bash
lsblk
```

Look for your SD card (usually `/dev/sdb`, `/dev/sdc`, or `/dev/mmcblk0`).

**Important:** Make sure the device is NOT mounted!

If mounted, unmount it:
```bash
sudo umount /dev/sdX  # Replace X with your device letter
```

### Step 2: Run Recovery

#### Test Mode (Recommended First)
Recovers only the first .nef file to verify everything works:

```bash
sudo ./recover-nef.sh /dev/sdX test
```

#### Full Recovery
Recovers all .nef files from the SD card:

```bash
sudo ./recover-nef.sh /dev/sdX all
```

Replace `/dev/sdX` with your actual SD card device (e.g., `/dev/sdb`).

## Examples

```bash
# Test recovery on /dev/sdb
sudo ./recover-nef.sh /dev/sdb test

# Full recovery on /dev/mmcblk0
sudo ./recover-nef.sh /dev/mmcblk0 all
```

## What Happens During Recovery

1. **Safety Checks**
   - Verifies device exists
   - Ensures device is not mounted
   - Sets device to read-only mode

2. **Recovery Process**
   - Creates timestamped recovery directory in your home folder
   - Uses PhotoRec to scan for .nef files
   - Recovers files to safe location
   - Generates detailed logs

3. **Results**
   - Recovered files: `~/nef-recovery-TIMESTAMP/`
   - Recovery log: `~/nef-recovery-TIMESTAMP/recovery.log`
   - Summary: `~/nef-recovery-TIMESTAMP/RECOVERY_SUMMARY.txt`

## Safety Features

- ✅ Device is set to **read-only mode** before any operation
- ✅ Only **reads** data, never writes to the SD card
- ✅ Requires explicit user confirmation
- ✅ Creates backup logs of all operations
- ✅ Validates device before proceeding

## Troubleshooting

### "Device is mounted"
Your SD card is currently mounted. Unmount it first:
```bash
sudo umount /dev/sdX
```

### "Must be run as root"
The script needs root privileges to access raw devices:
```bash
sudo ./recover-nef.sh /dev/sdX test
```

### No files recovered
Possible reasons:
- No .nef files exist on the card
- Files are severely corrupted
- Wrong device selected

Try:
1. Verify the correct device with `lsblk`
2. Check if you can see any data with: `sudo hexdump -C /dev/sdX | head -100`
3. Consider creating a disk image first for multiple recovery attempts

### Create Disk Image First (Advanced)

For severely damaged cards, create an image first:

```bash
# Create disk image (this is safe, read-only)
sudo ddrescue -n /dev/sdX sd-card-image.img sd-card.log

# Then run recovery on the image
sudo ./recover-nef.sh sd-card-image.img test
```

## Output Directory Structure

```
~/nef-recovery-YYYY-MM-DD-HHMMSS/
├── recovery.log              # Detailed recovery log
├── RECOVERY_SUMMARY.txt      # Summary of recovered files
├── photorec.cfg             # PhotoRec configuration
├── photorec-test.log        # PhotoRec detailed log (test mode)
├── photorec-full.log        # PhotoRec detailed log (full mode)
├── test-recovery/           # Test mode recovered files
│   └── *.nef
└── full-recovery/           # Full mode recovered files
    ├── recup_dir.1/
    │   └── *.nef
    └── recup_dir.2/
        └── *.nef
```

## Tips

1. **Always start with test mode** to verify the recovery works
2. **Don't interrupt** the full recovery process - it may take hours for large cards
3. **Keep the SD card** until you verify all recovered files are good
4. **Backup recovered files** immediately after recovery

## Technical Details

- Uses **PhotoRec** (part of TestDisk package) - industry-standard file recovery tool
- Operates at the **block level** - doesn't require a working filesystem
- Recognizes **file signatures** - can recover even from formatted cards
- **Carving technique** - reconstructs files from raw data blocks

## License

This script is provided as-is for personal use. No warranty provided.

## Support

If you encounter issues:
1. Check the recovery log: `~/nef-recovery-TIMESTAMP/recovery.log`
2. Verify dependencies are installed: `photorec --version`
3. Ensure you're using the correct device: `lsblk`

---

**Remember:** This script is completely safe - it only reads from your SD card and never modifies it!
