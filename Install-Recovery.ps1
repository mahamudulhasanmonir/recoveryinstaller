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

# ── Bar characters ────────────────────────────────────────────────────────────
$BAR_FULL  = "#"
$BAR_EMPTY = "-"
try {
    $t = [System.Text.Encoding]::UTF8.GetString([byte[]](0xE2,0x96,0x88))
    $e = [System.Text.Encoding]::UTF8.GetString([byte[]](0xE2,0x96,0x91))
    if ($t -and $e) { $BAR_FULL = $t; $BAR_EMPTY = $e }
} catch {}

# ── Helpers ───────────────────────────────────────────────────────────────────
function Write-Centered {
    param([string]$Text, [ConsoleColor]$Color = [ConsoleColor]::White)
    $w = try { $Host.UI.RawUI.WindowSize.Width } catch { 80 }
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

function Show-ProgressBar {
    param([int]$Percent, [string]$Label = "", [int]$Width = 40)
    $filled = [Math]::Round($Width * $Percent / 100)
    $empty  = $Width - $filled
    $bar    = ($BAR_FULL * $filled) + ($BAR_EMPTY * $empty)
    Write-Host "  " -NoNewline
    Write-Host $bar -NoNewline -ForegroundColor Cyan
    Write-Host (" $($Percent.ToString().PadLeft(3))%  ") -NoNewline -ForegroundColor Yellow
    Write-Host $Label -ForegroundColor DarkGray
}

function Show-AnimatedProgress {
    param([string]$Label = "Processing", [int]$DurationMs = 1000, [int]$Width = 40)
    $steps = 25
    $delay = [Math]::Max(1, [int]($DurationMs / $steps))
    for ($s = 0; $s -le $steps; $s++) {
        $pct    = [int]($s * 100 / $steps)
        $filled = [Math]::Round($Width * $pct / 100)
        $empty  = $Width - $filled
        $bar    = ($BAR_FULL * $filled) + ($BAR_EMPTY * $empty)
        $pctStr = "$($pct)%".PadLeft(4)
        $line   = "  $bar $pctStr  $($Label.PadRight(32))"
        try { [Console]::SetCursorPosition(0, [Console]::CursorTop) } catch {}
        Write-Host $line -NoNewline -ForegroundColor Cyan
        Start-Sleep -Milliseconds $delay
    }
    Write-Host ""
}

$script:SpinFrames = @("|", "/", "-", "\")
$script:SpinIdx    = 0
function Get-SpinFrame {
    $f = $script:SpinFrames[$script:SpinIdx % 4]
    $script:SpinIdx++
    return $f
}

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

Show-AnimatedProgress "Locating fastboot binary" 500
if (-not (Test-Path $fastboot)) {
    Exit-WithError ("fastboot.exe not found at:`n  " + $fastboot + "`n`nPlace the binary inside the bin\win\ folder.")
}
Write-Status "[OK]" "fastboot.exe" "Found" Green

# Scan for *.img files in the script root
Show-AnimatedProgress "Scanning for recovery images" 500
$imgFiles = Get-ChildItem -Path $PSScriptRoot -Filter "*.img" -File | Sort-Object Name

if ($imgFiles.Count -eq 0) {
    Exit-WithError "No .img files found in the script folder.`nPlace at least one recovery image (e.g. orangefox.img, twrp.img) alongside this script."
}

Write-Host ""
foreach ($f in $imgFiles) {
    $mb = [Math]::Round($f.Length / 1MB, 2)
    Write-Status "[OK]" $f.Name ("Found  (" + $mb + " MB)") Green
}

Write-Host ""
Write-Rule "-" DarkBlue
Write-Host ""

# =============================================================================
#  RECOVERY SELECTOR
# =============================================================================
Write-Centered "[ SELECT RECOVERY TO INSTALL ]" Yellow
Write-Host ""
Write-Host "  Available recovery images detected:" -ForegroundColor DarkGray
Write-Host ""

for ($idx = 0; $idx -lt $imgFiles.Count; $idx++) {
    $f         = $imgFiles[$idx]
    $mb        = [Math]::Round($f.Length / 1MB, 2)
    $num       = "[" + ($idx + 1) + "]"
    $name      = $f.BaseName.ToUpper()

    $nameColor = switch -Wildcard ($f.BaseName.ToLower()) {
        "*orangefox*" { [ConsoleColor]::DarkYellow }
        "*twrp*"      { [ConsoleColor]::Blue       }
        "*shrp*"      { [ConsoleColor]::Magenta    }
        "*pbrp*"      { [ConsoleColor]::Cyan       }
        default       { [ConsoleColor]::White      }
    }

    Write-Host ("    " + $num + " ") -NoNewline -ForegroundColor Yellow
    Write-Host ($name.PadRight(20))  -NoNewline -ForegroundColor $nameColor
    Write-Host ($mb.ToString() + " MB") -ForegroundColor DarkGray
}

Write-Host ""

$selectedImg = $null
do {
    $maxN = $imgFiles.Count
    Write-Host "  Enter number to select (1" -NoNewline -ForegroundColor White
    if ($maxN -gt 1) { Write-Host ("-" + $maxN) -NoNewline -ForegroundColor Yellow }
    Write-Host ")   >> " -NoNewline -ForegroundColor Yellow
    $raw = (Read-Host).Trim()

    if ($raw -match '^\d+$') {
        $n = [int]$raw
        if ($n -ge 1 -and $n -le $maxN) {
            $selectedImg = $imgFiles[$n - 1]
        }
    }
    if (-not $selectedImg) {
        Write-Host ("  Invalid choice - enter a number between 1 and " + $maxN + ".") -ForegroundColor Red
    }
} while (-not $selectedImg)

$recovery = $selectedImg.FullName
$imgMB    = [Math]::Round($selectedImg.Length / 1MB, 2)
$imgLabel = $selectedImg.BaseName.ToUpper()

Write-Host ""
Write-Status "[>>]" "Selected" ($imgLabel + "  (" + $imgMB + " MB)") Cyan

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
    $raw        = & $fastboot devices 2>&1
    $deviceLine = $raw | Where-Object { $_ -match "\tfastboot" } | Select-Object -First 1

    if ($deviceLine) {
        $device  = ($deviceLine -split "\t")[0].Trim()
        $found   = $true
        $fullBar = ($BAR_FULL * 40)
        try { [Console]::SetCursorPosition(0, [Console]::CursorTop) } catch {}
        Write-Host ("  " + $fullBar + "  Device found!            ") -ForegroundColor Green
        Write-Host ""
        break
    }

    $pct    = [int]($i * 100 / $timeout)
    $filled = [Math]::Round(40 * $pct / 100)
    $empty  = 40 - $filled
    $bar    = ($BAR_FULL * $filled) + ($BAR_EMPTY * $empty)
    $spin   = Get-SpinFrame
    $line   = "  " + $bar + "  " + $spin + "  " + $i + " / " + $timeout + "s  Scanning...   "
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
Write-TableRow "Selected Recovery" ($imgLabel + "  (" + $imgMB + " MB)")

Write-Host ""
Write-Rule "-" DarkBlue
Write-Host ""

# =============================================================================
#  WARNING
# =============================================================================
Write-Centered "[!] IMPORTANT WARNING [!]" Yellow
Write-Host ""
Write-Host "  Flashing a custom recovery can potentially brick your device." -ForegroundColor Yellow
Write-Host "  Make sure " -NoNewline -ForegroundColor Yellow
Write-Host $imgLabel -NoNewline -ForegroundColor Cyan
Write-Host " is compatible with: " -NoNewline -ForegroundColor Yellow
Write-Host $product -ForegroundColor White
Write-Host ""
Write-Host "  Steps that will be performed:" -ForegroundColor DarkGray
Write-Host ("    1.  Flash " + $imgLabel + " to the recovery partition") -ForegroundColor DarkGray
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
        Exit-WithError ("Reboot failed (exit " + $LASTEXITCODE + "):`n  " + $out)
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
Write-Centered ("[ FLASHING " + $imgLabel + " ]") Cyan
Write-Host ""

Write-Host "  Step 1 of 2  -  Writing recovery partition..." -ForegroundColor DarkGray
Write-Host ""
Show-AnimatedProgress ("Flashing " + $imgLabel) 600

$flashOutput = & $fastboot flash recovery $recovery 2>&1
$flashExit   = $LASTEXITCODE

Write-Host ""
if ($flashExit -ne 0) {
    Exit-WithError ("Flash failed (exit " + $flashExit + "):`n`n  " + ($flashOutput -join "`n  ") + "`n`nCheck that " + $imgLabel + " is compatible with: " + $product)
}

Show-ProgressBar -Percent 100 -Label ($imgLabel + " written successfully")
Write-Host ""
Write-Status "[OK]" "Flash" ($imgLabel + " written to recovery partition") Green
Write-Host ""

# Step 2: Reboot into recovery
Write-Host "  Step 2 of 2  -  Rebooting into recovery..." -ForegroundColor DarkGray
Write-Host ""
Show-AnimatedProgress "Sending reboot-to-recovery command" 800

$rebootOutput = & $fastboot reboot recovery 2>&1
$rebootExit   = $LASTEXITCODE

if ($rebootExit -ne 0) {
    Exit-WithError ("Reboot to recovery failed (exit " + $rebootExit + "):`n  " + $rebootOutput)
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
