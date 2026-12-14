# Stage 2: vcpkg packages, flutter_rust_bridge tools, Dart packages, bridge code.
# Mirrors flutter-build.yml / bridge.yml at tag 1.5.3. Idempotent. PowerShell 5.1, ASCII only.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
. E:\OrionRustDesk\env.ps1
$root = $OrxRoot; $src = "$root\src\rustdesk"
$log = "$root\logs\setup2.log"
function Log($m) { $line = "{0} {1}" -f (Get-Date -Format s), $m; Add-Content -Path $log -Value $line; Write-Output $line }
function Native($what, $cmdline, $logname) {
  Log "RUN $what"
  cmd /c "$cmdline >> `"$root\logs\$logname`" 2>&1"
  if ($LASTEXITCODE -ne 0) { Log "FAIL $what (exit $LASTEXITCODE, see logs\$logname)"; throw "$what failed" }
  Log "OK  $what"
}

# 1. vcpkg packages (manifest mode, from the repo's vcpkg.json)
if (-not (Test-Path "$env:VCPKG_ROOT\installed\x64-windows-static\lib\vpx.lib")) {
  Native 'vcpkg install' "cd /d `"$src`" && vcpkg install --triplet x64-windows-static --x-install-root=`"$env:VCPKG_ROOT\installed`"" 'vcpkg.log'
} else { Log "vcpkg packages present" }

# 2. bridge tools
if (-not (Test-Path "$env:CARGO_HOME\bin\cargo-expand.exe")) {
  Native 'cargo install cargo-expand' "cargo install cargo-expand --version 1.0.95 --locked" 'cargo-install.log'
}
if (-not (Test-Path "$env:CARGO_HOME\bin\flutter_rust_bridge_codegen.exe")) {
  Native 'cargo install frb codegen' "cargo install flutter_rust_bridge_codegen --version 1.80.1 --features uuid --locked" 'cargo-install.log'
}

# 3. Dart packages and bridge code
Native 'flutter pub get' "cd /d `"$src\flutter`" && flutter pub get" 'bridge.log'
Native 'frb codegen' "cd /d `"$src`" && flutter_rust_bridge_codegen --rust-input ./src/flutter_ffi.rs --dart-output ./flutter/lib/generated_bridge.dart --c-output ./flutter/macos/Runner/bridge_generated.h --llvm-path `"$OrxRoot\tools\LLVM`"" 'bridge.log'
Copy-Item "$src\flutter\macos\Runner\bridge_generated.h" "$src\flutter\ios\Runner\bridge_generated.h" -Force
Log "STAGE2 DONE"
