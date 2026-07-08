# OnyxCentral Custom Recovery Installer

> **Crafted by Mahamudul Hasan**
> [@onyxcentral](https://t.me/onyxcentral) · [t.me/onyxcentraldiscussions](https://t.me/onyxcentraldiscussions)

A modern, automated recovery flashing tool for Android devices using Fastboot.
Ships as both a legacy `.bat` script and a fully redesigned PowerShell edition with
animated progress bars, colored output, live device info tables, and clean error handling.

---

## Features

- Animated progress bars with percentage counter
- Live device info table (product, variant, serial, bootloader, battery)
- Colored status messages — green for success, red for errors, yellow for warnings
- Spinner animation while scanning for device
- Centered banners and section headers
- Pre-flight checks for `fastboot.exe` and `recovery.img` before doing anything
- Graceful error handling with clear failure messages
- Prompts user to confirm before flashing
- Option to reboot without flashing
- Compatible with **Windows PowerShell 5.1** and **PowerShell 7+**
- ASCII fallback bar characters if the console doesn't support Unicode block glyphs

---

## File Structure

```
recoveryinstaller/
├── bin/
│   └── win/
│       └── fastboot.exe          # Fastboot binary (must be present)
├── Install-Recovery.ps1          # Modern PowerShell installer (main script)
├── Launch-Installer.bat          # Double-click launcher — runs the PS1 script
├── installer recovery.bat        # Original legacy batch script (kept for reference)
├── orangefox.img                 # OrangeFox recovery image (optional)
├── twrp.img                      # TWRP recovery image (optional)
├── [any].img                     # Drop any extra .img files here — auto-detected
└── README.md
```

---

## Requirements

| Requirement | Details |
|---|---|
| OS | Windows 10 or later (recommended) |
| PowerShell | 5.1 minimum (ships with Windows 10) |
| fastboot.exe | Place in `bin\win\fastboot.exe` |
| recovery images | Place one or more `.img` files in the root folder (e.g. `orangefox.img`, `twrp.img`) |
| USB Debugging | Device must be booted into **Fastboot / Bootloader mode** |
| USB Driver | Correct ADB / Fastboot driver must be installed on your PC |

---

## How to Use

1. Place `fastboot.exe` inside the `bin\win\` folder
2. Place one or more recovery images in the root folder — name them anything (e.g. `orangefox.img`, `twrp.img`, `shrp.img`)
3. Boot your Android device into **Fastboot mode** (usually `Volume Down + Power`)
4. Connect the device to your PC via USB
5. Double-click **`Launch-Installer.bat`**
6. The script will:
   - Verify `fastboot.exe` exists
   - Scan for all `.img` files and list them with sizes
   - Let you pick which recovery to flash by number
   - Wait up to 60 seconds for the device to be detected
   - Display a device info table
   - Ask you to confirm before flashing
7. Press **Y** to flash and reboot into recovery, or **N** to reboot without flashing

---

## Script Breakdown

### `Launch-Installer.bat`
A thin wrapper that calls the PowerShell script with `-ExecutionPolicy Bypass`
so users don't need to configure anything. Shows an error with pause if the
PowerShell script fails to launch.

### `Install-Recovery.ps1`
The main script. Divided into clear sections:

| Section | What it does |
|---|---|
| Pre-flight checks | Verifies `fastboot.exe` exists, then scans root folder for all `.img` files |
| Recovery selector | Numbered menu listing every detected `.img` with size — user picks one |
| Wait for device | Polls `fastboot devices` every second for up to 60s |
| Device info table | Reads product, variant, serial, bootloader, battery via `getvar` |
| Warning | Reminds user of the risk and shows selected recovery name before flashing |
| User prompt | Y/N confirmation before any destructive action |
| Flash | Runs `fastboot flash recovery <selected>.img` |
| Reboot | Runs `fastboot reboot recovery` |

### `installer recovery.bat` *(legacy)*
The original batch script kept for reference. Functional but plain — no colors,
no animations, no device table. Superseded by the PowerShell edition.

---

## Error Handling

Every step that can fail has an explicit check:

- `fastboot.exe` missing → exits with instructions
- `recovery.img` missing → exits with instructions
- No device found after 60s → exits with troubleshooting message
- Flash command fails → exits showing the fastboot error output
- Reboot command fails → exits showing the fastboot error output

All fatal errors display a red bordered panel and wait for a keypress before closing,
so the window never disappears before you can read the message.

---

## Compatibility Notes

- The script forces **UTF-8 encoding** on the console at startup
- Progress bar characters (`█` / `░`) are loaded by decoding raw UTF-8 bytes;
  if the console doesn't support them, plain `#` / `-` characters are used instead
- ANSI virtual terminal processing is enabled via a kernel32 call — silently skipped
  on hosts that don't support it
- All colors use `-ForegroundColor` which works on every PowerShell version

---

## Changelog

### v2.1.0
- Added recovery image selector — auto-detects all `.img` files in the script folder
- Numbered menu lets user choose between OrangeFox, TWRP, or any other `.img`
- Color-coded recovery names (OrangeFox = orange, TWRP = blue, others = white)
- Selected recovery name now shown in device info table, warning, and flash header
- No longer requires a hardcoded `recovery.img` filename — any `.img` name works
- Pre-flight check now reports all detected images with individual file sizes

### v2.0.0
- Complete rewrite in PowerShell
- Added animated progress bars
- Added live device info table using `fastboot getvar`
- Added colored output with `-ForegroundColor`
- Added spinner animation during device scan
- Added pre-flight checks with animated status
- Added `Launch-Installer.bat` double-click launcher
- Full error handling with descriptive exit messages
- ASCII fallback for terminals without Unicode block support

### v1.0.0
- Initial release as `installer recovery.bat`
- Basic fastboot flash and reboot functionality
- 60-second device wait with dot animation

---

## Planned / Future Updates

Things that will likely be added in future versions:

- [ ] **Multi-device support** — detect and list all connected fastboot devices, let user pick one
- [x] **Image selector** — browse and select any `.img` file instead of hardcoded `recovery.img`
- [ ] **Partition selector** — support flashing to `boot`, `vendor_boot`, `dtbo`, and other partitions
- [ ] **Device compatibility check** — compare `fastboot getvar product` against a known-compatible device list bundled with the image
- [ ] **Backup before flash** — dump the current recovery partition to a `.img` file before overwriting
- [ ] **Anti-brick warning** — detect if bootloader is locked and warn before attempting to flash
- [ ] **Linux / macOS support** — auto-detect OS and use the correct fastboot binary path
- [ ] **Fastboot binary auto-download** — fetch the latest platform-tools from Google if `fastboot.exe` is missing
- [ ] **Checksum verification** — verify `recovery.img` SHA256 against a bundled hash file before flashing
- [ ] **GUI wrapper** — optional simple WinForms or WPF front-end for non-technical users
- [ ] **Log file output** — write a timestamped log of each session to `logs\install-YYYY-MM-DD.log`
- [ ] **A/B slot support** — detect A/B devices and flash to the correct slot automatically

---

## Contributing

Pull requests and suggestions are welcome.
Open a discussion on [t.me/onyxcentraldiscussions](https://t.me/onyxcentraldiscussions).

---

## Credits

| Role | Name |
|---|---|
| Tool Design & Development | Mahamudul Hasan |
| Community & Distribution | OnyxCentral |

---

## Disclaimer

Flashing a custom recovery modifies your device's software. This can void your warranty
and, if done incorrectly, may brick your device. Always verify that `recovery.img` is
compatible with your specific device model and firmware version before proceeding.
The authors take no responsibility for damaged or bricked devices.
