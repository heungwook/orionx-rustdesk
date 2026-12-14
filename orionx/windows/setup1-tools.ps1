# Stage 1: source + toolchains for building RustDesk 1.5.3 (Windows x64), mirroring
# rustdesk/.github/workflows/flutter-build.yml. Idempotent: re-run skips finished steps.
# Windows PowerShell 5.1, ASCII only.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
. E:\OrionRustDesk\env.ps1
$root = $OrxRoot; $tools = "$root\tools"; $dl = "$root\downloads"; $src = "$root\src"
New-Item -ItemType Directory -Force $tools, $dl, $src, $env:VCPKG_DEFAULT_BINARY_CACHE, "$root\logs" | Out-Null
$log = "$root\logs\setup1.log"
function Log($m) { $line = "{0} {1}" -f (Get-Date -Format s), $m; Add-Content -Path $log -Value $line; Write-Output $line }
function Native($what, $cmdline) {
  Log "RUN $what"
  cmd /c "$cmdline >> `"$root\logs\setup1-native.log`" 2>&1"
  if ($LASTEXITCODE -ne 0) { Log "FAIL $what (exit $LASTEXITCODE)"; throw "$what failed" }
  Log "OK  $what"
}
function Fetch($url, $file) {
  if (-not (Test-Path $file)) { Log "GET $url"; Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile "$file.part"; Move-Item "$file.part" $file }
}

# Versions from flutter-build.yml / bridge.yml at tag 1.5.3
$RustVer = '1.75'
$LlvmVer = '15.0.6'
$FlutterVer = '3.24.5'
$VcpkgCommit = '9e593bb18ea69cc5095e012465dcd675a822ed0d'

# 0. Developer Mode (Flutter plugins need symlinks)
$k = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock'
$v = (Get-ItemProperty -Path $k -Name AllowDevelopmentWithoutDevLicense -ErrorAction SilentlyContinue).AllowDevelopmentWithoutDevLicense
if ($v -ne 1) { New-Item -Path $k -Force | Out-Null; Set-ItemProperty -Path $k -Name AllowDevelopmentWithoutDevLicense -Value 1 -Type DWord; Log "Developer Mode enabled" } else { Log "Developer Mode already on" }

# 1. Source
if (-not (Test-Path "$src\rustdesk\.git")) {
  Native 'clone rustdesk 1.5.3' "git clone --branch 1.5.3 --depth 1 --recurse-submodules --shallow-submodules https://github.com/rustdesk/rustdesk.git `"$src\rustdesk`""
} else { Log "source present" }

# 2. Rust
if (-not (Test-Path "$env:CARGO_HOME\bin\cargo.exe")) {
  Fetch 'https://static.rust-lang.org/rustup/dist/x86_64-pc-windows-msvc/rustup-init.exe' "$dl\rustup-init.exe"
  Native 'rustup-init' "`"$dl\rustup-init.exe`" -y --no-modify-path --profile minimal --default-toolchain $RustVer -c rustfmt"
} else { Log "rust present" }
Native 'rustc version' "rustc --version"

# 3. LLVM / libclang
if (-not (Test-Path "$tools\LLVM\bin\libclang.dll")) {
  Fetch "https://github.com/llvm/llvm-project/releases/download/llvmorg-$LlvmVer/LLVM-$LlvmVer-win64.exe" "$dl\LLVM-$LlvmVer-win64.exe"
  Log "install LLVM"
  $p = Start-Process -FilePath "$dl\LLVM-$LlvmVer-win64.exe" -ArgumentList '/S', "/D=$tools\LLVM" -Wait -PassThru
  if (-not (Test-Path "$tools\LLVM\bin\libclang.dll")) { throw "LLVM install failed (exit $($p.ExitCode))" }
  Log "OK  LLVM"
} else { Log "LLVM present" }

# 4. Flutter + RustDesk engine + dropdown patch
if (-not (Test-Path "$tools\flutter\bin\flutter.bat")) {
  Fetch "https://storage.googleapis.com/flutter_infra_release/releases/stable/windows/flutter_windows_$FlutterVer-stable.zip" "$dl\flutter_windows_$FlutterVer-stable.zip"
  Native 'unpack flutter' "tar -xf `"$dl\flutter_windows_$FlutterVer-stable.zip`" -C `"$tools`""
} else { Log "flutter present" }
Native 'flutter config' "flutter config --no-analytics"
Native 'flutter precache' "flutter precache --windows"
$engineDst = "$tools\flutter\bin\cache\artifacts\engine\windows-x64-release"
if (-not (Test-Path "$root\logs\engine-replaced.txt")) {
  Fetch 'https://github.com/rustdesk/engine/releases/download/main/windows-x64-release.zip' "$dl\rustdesk-engine-windows-x64-release.zip"
  if (Test-Path "$dl\engine") { Remove-Item -Recurse -Force "$dl\engine" }
  Expand-Archive -Path "$dl\rustdesk-engine-windows-x64-release.zip" -DestinationPath "$dl\engine"
  Copy-Item -Path "$dl\engine\*" -Destination $engineDst -Recurse -Force
  (Get-FileHash "$dl\rustdesk-engine-windows-x64-release.zip").Hash | Set-Content "$root\logs\engine-replaced.txt"
  Log "OK  engine replaced"
} else { Log "engine already replaced" }
if (-not (Test-Path "$root\logs\flutter-patched.txt")) {
  Copy-Item "$src\rustdesk\.github\patches\flutter_3.24.4_dropdown_menu_enableFilter.diff" "$tools\flutter\"
  Native 'patch flutter' "cd /d `"$tools\flutter`" && git apply flutter_3.24.4_dropdown_menu_enableFilter.diff"
  Set-Content "$root\logs\flutter-patched.txt" 'ok'
} else { Log "flutter already patched" }
# Flutter 3.24.5 maps every VS except 2022 to the "Visual Studio 16 2019" CMake generator.
# vswhere -latest picks VS 2026 (major 18) on the build VM, so CMake fails. Build with VS 2022,
# as RustDesk CI does (windows-2022), and rebuild the flutter tool.
$vsd = "$tools\flutter\packages\flutter_tools\lib\src\windows\visual_studio.dart"
$vst = [IO.File]::ReadAllText($vsd)
if ($vst.Contains("      17 => 'Visual Studio 17 2022',")) {
  [IO.File]::WriteAllText($vsd, $vst.Replace("      17 => 'Visual Studio 17 2022',", "      17 || 18 => 'Visual Studio 17 2022',"))
  Remove-Item -Force "$tools\flutter\bin\cache\flutter_tools.snapshot", "$tools\flutter\bin\cache\flutter_tools.stamp" -ErrorAction SilentlyContinue
  Log "OK  flutter tool: VS 2026 -> VS 2022 generator"
} else { Log "flutter tool generator patch present" }
Native 'flutter version' "flutter --version"

# 5. vcpkg at the pinned commit
if (-not (Test-Path "$env:VCPKG_ROOT\.git")) {
  Native 'clone vcpkg' "git clone https://github.com/microsoft/vcpkg `"$env:VCPKG_ROOT`""
}
Native 'checkout vcpkg' "cd /d `"$env:VCPKG_ROOT`" && git checkout -q $VcpkgCommit"
if (-not (Test-Path "$env:VCPKG_ROOT\vcpkg.exe")) { Native 'bootstrap vcpkg' "`"$env:VCPKG_ROOT\bootstrap-vcpkg.bat`" -disableMetrics" }

Log "STAGE1 DONE"
