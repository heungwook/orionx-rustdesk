# Pack a signed RustDesk folder plus an edition's custom.txt into one exe (libs/portable),
# like flutter-build.yml "Build self-extracted executable" at tag 1.5.3.
# Usage: pack.ps1 -Signed E:\OrionRustDesk\out\<label>\rustdesk-signed -Edition client -AppName OrionX-Support
# Output: E:\OrionRustDesk\out\<edition>\<AppName>-<Version>.exe (unsigned outer exe). PowerShell 5.1, ASCII only.
param(
  [Parameter(Mandatory = $true)][string]$Signed,
  [Parameter(Mandatory = $true)][ValidateSet('client', 'manager')][string]$Edition,
  [Parameter(Mandatory = $true)][string]$AppName,
  [string]$Version = '1.5.3'
)
$ErrorActionPreference = 'Stop'
. E:\OrionRustDesk\env.ps1
$root = $OrxRoot; $src = "$root\src\rustdesk"
$log = "$root\logs\pack-$Edition.log"
function Log($m) { $line = "{0} {1}" -f (Get-Date -Format s), $m; Add-Content -Path $log -Value $line; Write-Output $line }
if ($AppName -notmatch '^[A-Za-z0-9_-]+$') { throw "AppName may hold only letters, digits, - and _ (validate_install_app_name)" }

$stage = "$root\out\pack-$Edition\payload"
if (Test-Path "$root\out\pack-$Edition") { Remove-Item -Recurse -Force "$root\out\pack-$Edition" }
New-Item -ItemType Directory -Force (Split-Path $stage) | Out-Null
Copy-Item -Recurse $Signed $stage
Copy-Item "$root\editions\$Edition.custom.txt" "$stage\custom.txt"
# The inner exe takes the app name, as RustDesk's custom-client generator does: the packer
# names its extraction folder after it, and an install renames it to <app-name>.exe anyway.
Rename-Item "$stage\rustdesk.exe" "$AppName.exe"
Log "payload ready: $stage"

# CI drops dpiAware from the manifest before building the packer; restore it afterwards.
$manifest = "$src\res\manifest.xml"
$orig = [IO.File]::ReadAllText($manifest)
$lines = $orig -split "`r?`n" | Where-Object { $_ -notmatch 'dpiAware' }
[IO.File]::WriteAllText($manifest, ($lines -join "`n"))
try {
  cmd /c "cd /d `"$src\libs\portable`" && python -m pip install -q -r requirements.txt && python generate.py -f `"$stage`" -o . -e `"$stage\$AppName.exe`" >> `"$root\logs\pack-$Edition-native.log`" 2>&1"
  if ($LASTEXITCODE -ne 0) { Log "FAIL generate.py (exit $LASTEXITCODE)"; throw 'pack failed' }
} finally {
  [IO.File]::WriteAllText($manifest, $orig)
}

$outDir = "$root\out\$Edition"
New-Item -ItemType Directory -Force $outDir | Out-Null
$exe = "$outDir\$AppName-$Version.exe"
Copy-Item "$env:CARGO_TARGET_DIR\release\rustdesk-portable-packer.exe" $exe -Force
Log ("PACKED {0} {1} bytes sha256 {2}" -f $exe, (Get-Item $exe).Length, (Get-FileHash $exe).Hash)
