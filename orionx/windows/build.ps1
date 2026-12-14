# Build RustDesk (Windows x64, Flutter) like flutter-build.yml "Build rustdesk" at tag 1.5.3.
# Output: E:\OrionRustDesk\out\<label>\rustdesk (unsigned). PowerShell 5.1, ASCII only.
# -Printer adds RustDesk's remote-printer driver and printer_driver_adapter.dll. Off by default:
# in our 1.5.3 build that DLL calls ExitProcess(3) from its own thread as soon as the server
# starts (cdb stack, 2026-12-12), so a Client that can be controlled dies before it registers.
param([string]$Label = 'unmodified-1.5.3', [switch]$Printer)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
. E:\OrionRustDesk\env.ps1
$root = $OrxRoot; $src = "$root\src\rustdesk"; $dl = "$root\downloads"
$out = "$root\out\$Label"
$log = "$root\logs\build-$Label.log"
function Log($m) { $line = "{0} {1}" -f (Get-Date -Format s), $m; Add-Content -Path $log -Value $line; Write-Output $line }
function Fetch($url, $file) {
  if (-not (Test-Path $file)) { Log "GET $url"; Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile "$file.part"; Move-Item "$file.part" $file }
}

Log "RUN build.py"
cmd /c "cd /d `"$src`" && python build.py --portable --flutter --skip-portable-pack --hwcodec --vram >> `"$root\logs\build-$Label-native.log`" 2>&1"
if ($LASTEXITCODE -ne 0) { Log "FAIL build.py (exit $LASTEXITCODE)"; throw 'build failed' }
Log "OK  build.py"

if (Test-Path $out) { Remove-Item -Recurse -Force $out }
New-Item -ItemType Directory -Force $out | Out-Null
Copy-Item -Recurse "$src\flutter\build\windows\x64\runner\Release" "$out\rustdesk"

# usbmmidd_v2 (virtual display), as in CI
Fetch 'https://github.com/rustdesk-org/rdev/releases/download/usbmmidd_v2/usbmmidd_v2.zip' "$dl\usbmmidd_v2.zip"
if (Test-Path "$dl\usbmmidd") { Remove-Item -Recurse -Force "$dl\usbmmidd" }
Expand-Archive "$dl\usbmmidd_v2.zip" -DestinationPath "$dl\usbmmidd"
Remove-Item -Recurse "$dl\usbmmidd\usbmmidd_v2\Win32"
Remove-Item "$dl\usbmmidd\usbmmidd_v2\deviceinstaller64.exe", "$dl\usbmmidd\usbmmidd_v2\deviceinstaller.exe", "$dl\usbmmidd\usbmmidd_v2\usbmmidd.bat"
Copy-Item -Recurse "$dl\usbmmidd\usbmmidd_v2" "$out\rustdesk\usbmmidd_v2"

# Printer driver + adapter, checksum-verified as in CI
if (-not $Printer) {
  Log "SKIP printer driver (default; pass -Printer to add it)"
} else {
Fetch 'https://github.com/rustdesk/hbb_common/releases/download/driver/rustdesk_printer_driver_v4-1.4.zip' "$dl\rustdesk_printer_driver_v4-1.4.zip"
Fetch 'https://github.com/rustdesk/hbb_common/releases/download/driver/printer_driver_adapter.zip' "$dl\printer_driver_adapter.zip"
Fetch 'https://github.com/rustdesk/hbb_common/releases/download/driver/sha256sums' "$dl\printer_sha256sums"
$sums = Get-Content "$dl\printer_sha256sums"
$okDriver = ($sums -match [regex]::Escape((Get-FileHash "$dl\rustdesk_printer_driver_v4-1.4.zip").Hash.ToLower()))
$okAdapter = ($sums -match [regex]::Escape((Get-FileHash "$dl\printer_driver_adapter.zip").Hash.ToLower()))
if ($okDriver -and $okAdapter) {
  if (Test-Path "$dl\printer") { Remove-Item -Recurse -Force "$dl\printer" }
  Expand-Archive "$dl\rustdesk_printer_driver_v4-1.4.zip" -DestinationPath "$dl\printer"
  Expand-Archive "$dl\printer_driver_adapter.zip" -DestinationPath "$dl\printer"
  New-Item -ItemType Directory -Force "$out\rustdesk\drivers" | Out-Null
  Copy-Item -Recurse "$dl\printer\rustdesk_printer_driver_v4-1.4" "$out\rustdesk\drivers\RustDeskPrinterDriver"
  Copy-Item "$dl\printer\printer_driver_adapter.dll" "$out\rustdesk\"
  Log "OK  printer driver"
} else { Log "SKIP printer driver (checksum mismatch)" }
}

# Runner.res for the portable packer's version info, as in CI
$res = Get-ChildItem -Recurse -Filter Runner.res "$src\flutter\build" | Select-Object -First 1
if ($res) { Copy-Item $res.FullName "$src\libs\portable\Runner.res" -Force; Log "OK  Runner.res" }

$ver = (& "$out\rustdesk\rustdesk.exe" --version | Out-String).Trim()
Log "rustdesk.exe --version: $ver"
Get-ChildItem -Recurse "$out\rustdesk" -Include *.exe, *.dll | ForEach-Object { '{0}  {1}' -f (Get-AuthenticodeSignature $_.FullName).Status, $_.FullName.Substring($out.Length + 1) } | Set-Content "$out\signatures-before.txt"
Log "BUILD DONE $out"
