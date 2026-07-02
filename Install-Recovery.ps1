#Requires -Version 5.1
# =============================================================================
#  Custom Recovery Installer  -  by Mahamudul Hasan (@onyxcentral)
#  Compatible with Windows PowerShell 5.1 and PowerShell 7+
# =============================================================================

$Host.UI.RawUI.WindowTitle = "OnyxCentral Recovery Installer"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding            = [System.Text.Encoding]::UTF8
Set-Location -Path $PSScriptRoot

# Enable ANSI virtual terminal processing (Windows 10+)
try {
    $sig = @'
[DllImport("kernel32.dll")] public static extern bool SetConsoleMode(IntPtr h, uint m);
[DllImport("kernel32.dll")] public static extern bool GetConsoleMode(IntPtr h, out uint m);
[DllImport("kernel32.dll")] public static extern IntPtr GetStdHandle(int n);
'@
    $k32    = Add-Type -PassThru -Name K32 -Namespace Win32 -MemberDefinition $sig
    $handle = $k32::GetStdHandle(-11)
    $mode   = 0u
    $null   = $k32::GetConsoleMode($handle, [ref]$mode)
    $null   = $k32::SetConsoleMode($handle, $mode -bor 4)
} catch {}

# ── Bar characters (plain strings — work on PS 5.1) ───────────────────────────
$BAR_FULL  = "#"   # fallback; overwritten below if console supports Unicode
$BAR_EMPTY = "-"

# Try to use Unicode block characters; if the console can't handle them the
# assignment simply fails silently and we keep the ASCII fallback above.
try {
    $t = [System.Text.Encoding]::UTF8.GetString([byte[]](0xE2,0x96,0x88))  # U+2588 FULL BLOCK
    $e = [System.Text.Encoding]::UTF8.GetString([byte[]](0xE2,0x96,0x91))  # U+2591 LIGHT SHADE
    if ($t -and $e) { $BAR_FULL = $t; $BAR_EMPTY = $e }
} catch {}

# ── Colour helpers ────────────────────────────────────────────────────────────
function Write-Centered {
    param([string]$Text, [ConsoleColor]$Color = [ConsoleColor]::White)
    $w   = try { $Host.UI.RawUI.WindowSize.Width } catch { 80 }
    if ($w -lt 40) { $w = 80 }
    $pad = [Math]::Max(0, [Math]::Floor(($w - $Text.Length) / 2))
    Write-Host (" " * $pad + $Text) -ForegroundColor $Color
}

function Write-Rule {
    param([string]$Char = "=", [ConsoleColor]$Color = [ConsoleColor]::DarkBlue)
    $w = try { $Host.UI.RawUI.WindowSize.Width } catch { 80 }
    if ($w -lt 40) { $w = 80 }
    Write-Host ($Char * $w) -ForegroundColor $Color
}

function Write-Status {
    param(
        [string]$Icon,
        [string]$Label,
        [string]$Message,
        [ConsoleColor]$MsgColor = [ConsoleColor]::White
    )
    Write-Host "  $Icon  " -NoNewline -ForegroundColor Cyan
    Write-Host ($Label.PadRight(22)) -NoNewline -ForegroundColor DarkGray
    Write-Host $Message -ForegroundColor $MsgColor
}

function Write-TableRow {
    param([string]$Key, [string]$Value, [ConsoleColor]$ValueColor = [ConsoleColor]::Cyan)
    Write-Host "  " -NoNewline
    Write-Host ($Key.PadRight(24)) -NoNewline -ForegroundColor DarkGray
    Write-Host $Value -ForegroundColor $ValueColor
}

# ── Progress bar (one-shot, static) ──────────────────────────────────────────
function Show-ProgressBar {
    param([int]$Percent, [string]$Label = "", [int]$Width = 40)
    $filled = [Math]::Round($Width * $Percent / 100)
    $empty  = $Width - $filled
    $bar    = ($BAR_FULL  * $filled) + ($BAR_EMPTY * $empty)
    Write-Host "  " -NoNewline
    Write-Host $bar -NoNewline -ForegroundColor Cyan
    Write-Host (" $($Percent.ToString().PadLeft(3))%  ") -NoNewline -ForegroundColor Yellow
    Write-Host $Label -ForegroundColor DarkGray
}

# ── Animated progress bar (overwrites current line) ──────────────────────────
function Show-AnimatedProgress {
    param([string]$Label = "Processing", [int]$DurationMs = 1000, [int]$Width = 40)
    $steps = 25
    $delay = [Math]::Max(1, [int]($DurationMs / $steps))
    for ($s = 0; $s -le $steps; $s++) {
        $pct    = [int]($s * 100 / $steps)
        $filled = [Math]::Round($Width * $pct / 100)
        $empty  = $Width - $filled
        $bar    = ($BAR_FULL  * $filled) + ($BAR_EMPTY * $empty)
        $pctStr = "$pct%".PadLeft(4)
        $line   = "  $bar $pctStr  $($Label.PadRight(32))"
        try { [Console]::SetCursorPosition(0, [Console]::CursorTop) } catch {}
        Write-Host $line -NoNewline -ForegroundColor Cyan
        Start-Sleep -Milliseconds $delay
    }
    Write-Host ""
}

# ── Spinner frames ────────────────────────────────────────────────────────────
$script:SpinFrames = @("|", "/", "-", "\")
$script:SpinIdx    = 0
function Get-SpinFrame {
    $f = $script:SpinFrames[$script:SpinIdx % 4]
    $script:SpinIdx++
    return $f
}

# ── Fatal error ───────────────────────────────────────────────────────────────
function Exit-WithError {
    param([string]$Message)
    Write-Host ""
    Write-Rule "-" Red
    Write-Centered "  [ERROR]  SOMETHING WENT WRONG" Red
    Write-Rule "-" Red
    Write-Host ""
    Write-Host "  $Message" -ForegroundColor Red
    Write-Host ""
    Write-Host "  Press any key to exit..." -ForegroundColor DarkGray
    try { $null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown") } catch { Read-Host }
    exit 1
}

# =============================================================================
#  BANNER
# =============================================================================
Clear-Host
Write-Host ""
Write-Rule "=" DarkCyan
Write-Host ""
Write-Centered "~~  CUSTOM RECOVERY INSTALLER  ~~" Cyan
Write-Host ""
Write-Centered "Crafted by  Mahamudul Hasan" Magenta
Write-Centered "t.me/onyxcentral  |  t.me/onyxcentraldiscussions" DarkGray
Write-Host ""
Write-Rule "=" DarkCyan
Write-Host ""

# =============================================================================
#  PRE-FLIGHT CHECKS
# =============================================================================
Write-Centered "[ PRE-FLIGHT CHECKS ]" Yellow
Write-Host ""

$fastboot = Join-Path $PSScriptRoot "bin\win\fastboot.exe"
$recovery = Join-Path $PSScriptRoot "recovery.img"

Show-AnimatedProgress "Locating fastboot binary" 500
if (-not (Test-Path $fastboot)) {
    Exit-WithError "fastboot.exe not found at:`n  $fastboot`n`nPlace the binary inside the bin\win\ folder."
}
Write-Status "[OK]" "fastboot.exe" "Found" Green

Show-AnimatedProgress "Locating recovery image" 500
if (-not (Test-Path $recovery)) {
    Exit-WithError "recovery.img not found.`nPlace the recovery image in the same folder as this script."
}
$imgMB = [Math]::Round((Get-Item $recovery).Length / 1MB, 2)
Write-Status "[OK]" "recovery.img" "Found  ($imgMB MB)" Green

Write-Host ""
Write-Rule "-" DarkBlue
Write-Host ""

# =============================================================================
#  WAIT FOR DEVICE
# =============================================================================
Write-Centered "[ WAITING FOR DEVICE IN FASTBOOT MODE ]" Yellow
Write-Host ""
Write-Host "  Boot your device into Fastboot / Bootloader mode," -ForegroundColor DarkGray
Write-Host "  connect via USB, then wait up to 60 seconds." -ForegroundColor DarkGray
Write-Host ""

$timeout = 60
$found   = $false
$device  = ""

for ($i = 1; $i -le $timeout; $i++) {
    # Check for device
    $raw        = & $fastboot devices 2>&1
    $deviceLine = $raw | Where-Object { $_ -match "\tfastboot" } | Select-Object -First 1

    if ($deviceLine) {
        $device = ($deviceLine -split "\t")[0].Trim()
        $found  = $true
        $fullBar = ($BAR_FULL * 40)
        try { [Console]::SetCursorPosition(0, [Console]::CursorTop) } catch {}
        Write-Host "  $fullBar  Device found!            " -ForegroundColor Green
        Write-Host ""
        break
    }

    $pct    = [int]($i * 100 / $timeout)
    $filled = [Math]::Round(40 * $pct / 100)
    $empty  = 40 - $filled
    $bar    = ($BAR_FULL * $filled) + ($BAR_EMPTY * $empty)
    $spin   = Get-SpinFrame
    $line   = "  $bar  $spin  $i / ${timeout}s  Scanning...   "
    try { [Console]::SetCursorPosition(0, [Console]::CursorTop) } catch {}
    Write-Host $line -NoNewline -ForegroundColor DarkCyan
    Start-Sleep -Seconds 1
}

if (-not $found) {
    Write-Host ""
    Exit-WithError "No device detected after $timeout seconds.`nEnsure your device is connected and in fastboot / bootloader mode."
}

# =============================================================================
#  DEVICE INFO TABLE
# =============================================================================
Write-Rule "-" DarkBlue
Write-Host ""
Write-Centered "[ DEVICE INFORMATION ]" Yellow
Write-Host ""

function Get-FastbootVar {
    param([string]$Var)
    $out  = & $fastboot getvar $Var 2>&1
    $line = $out | Where-Object { $_ -match "^$Var\s*:" } | Select-Object -First 1
    if ($line) { return ($line -split ":\s*", 2)[1].Trim() }
    return "Unknown"
}

$product    = Get-FastbootVar "product"
$variant    = Get-FastbootVar "variant"
$serialno   = Get-FastbootVar "serialno"
$bootloader = Get-FastbootVar "version-bootloader"
$battery    = Get-FastbootVar "battery-voltage"

Write-TableRow "Product"           $product
Write-TableRow "Variant / SKU"     $variant
Write-TableRow "Serial Number"     $serialno
Write-TableRow "Bootloader"        $bootloader
Write-TableRow "Battery Voltage"   $battery
Write-TableRow "Recovery Image"    "$imgMB MB"

Write-Host ""
Write-Rule "-" DarkBlue
Write-Host ""

# =============================================================================
#  WARNING
# =============================================================================
Write-Centered "[!] IMPORTANT WARNING [!]" Yellow
Write-Host ""
Write-Host "  Flashing a custom recovery can potentially brick your device." -ForegroundColor Yellow
Write-Host "  Make sure recovery.img is compatible with: " -NoNewline -ForegroundColor Yellow
Write-Host $product -ForegroundColor White
Write-Host ""
Write-Host "  Steps that will be performed:" -ForegroundColor DarkGray
Write-Host "    1.  Flash recovery.img  to the recovery partition" -ForegroundColor DarkGray
Write-Host "    2.  Reboot the device directly into the new recovery" -ForegroundColor DarkGray
Write-Host ""

# =============================================================================
#  USER PROMPT
# =============================================================================
Write-Rule "-" DarkBlue
Write-Host ""

$choice = ""
do {
    Write-Host "  Install custom recovery? " -NoNewline -ForegroundColor White
    Write-Host "[Y] Yes" -NoNewline -ForegroundColor Green
    Write-Host "   [N] No, just reboot   >> " -NoNewline -ForegroundColor Red
    $choice = (Read-Host).Trim().ToLower()
    if ($choice -notin @("y","n")) {
        Write-Host "  Invalid input - please enter Y or N." -ForegroundColor Red
    }
} while ($choice -notin @("y","n"))

Write-Host ""

# =============================================================================
#  REBOOT ONLY PATH
# =============================================================================
if ($choice -eq "n") {
    Write-Rule "-" DarkBlue
    Write-Host ""
    Write-Centered "Rebooting device without flashing..." Yellow
    Write-Host ""
    Show-AnimatedProgress "Sending reboot command" 800

    $out = & $fastboot reboot 2>&1
    if ($LASTEXITCODE -ne 0) {
        Exit-WithError "Reboot failed (exit $LASTEXITCODE):`n  $out"
    }

    Write-Status "[OK]" "Reboot" "Command sent successfully" Green
    Write-Host ""
    Write-Rule "=" DarkCyan
    Write-Centered "See you next time!" DarkGray
    Write-Rule "=" DarkCyan
    Write-Host ""
    Read-Host "  Press Enter to close"
    exit 0
}

# =============================================================================
#  FLASH RECOVERY
# =============================================================================
Write-Rule "-" DarkBlue
Write-Host ""
Write-Centered "[ FLASHING RECOVERY IMAGE ]" Cyan
Write-Host ""

Write-Host "  Step 1 of 2  -  Writing recovery partition..." -ForegroundColor DarkGray
Write-Host ""
Show-AnimatedProgress "Preparing flash sequence" 600

$flashOutput = & $fastboot flash recovery $recovery 2>&1
$flashExit   = $LASTEXITCODE

Write-Host ""
if ($flashExit -ne 0) {
    Exit-WithError "Flash failed (exit $flashExit):`n`n  $flashOutput`n`nCheck that recovery.img is compatible with: $product"
}

Show-ProgressBar -Percent 100 -Label "Recovery partition written successfully"
Write-Host ""
Write-Status "[OK]" "Flash" "Recovery image written" Green
Write-Host ""

# Step 2: Reboot into recovery
Write-Host "  Step 2 of 2  -  Rebooting into recovery..." -ForegroundColor DarkGray
Write-Host ""
Show-AnimatedProgress "Sending reboot-to-recovery command" 800

$rebootOutput = & $fastboot reboot recovery 2>&1
$rebootExit   = $LASTEXITCODE

if ($rebootExit -ne 0) {
    Exit-WithError "Reboot to recovery failed (exit $rebootExit):`n  $rebootOutput"
}

Write-Status "[OK]" "Reboot" "Device rebooting into recovery now" Green

# =============================================================================
#  SUCCESS SCREEN
# =============================================================================
Write-Host ""
Write-Rule "=" Green
Write-Host ""
Write-Centered "  ALL DONE  -  RECOVERY INSTALLED SUCCESSFULLY!" Green
Write-Host ""
Write-Centered "Thank you for using the OnyxCentral Recovery Installer" DarkGray
Write-Centered "Follow us on Telegram: t.me/onyxcentraldiscussions" DarkGray
Write-Host ""
Write-Rule "=" Green
Write-Host ""
Read-Host "  Press Enter to close"
exit 0
