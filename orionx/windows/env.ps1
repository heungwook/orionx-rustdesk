# OrionX RustDesk build environment (dot-source this: . E:\OrionRustDesk\env.ps1)
# Everything lives under E:\OrionRustDesk; nothing is added to the user or system PATH.
$OrxRoot = 'E:\OrionRustDesk'
$env:RUSTUP_HOME = "$OrxRoot\tools\rustup"
$env:CARGO_HOME = "$OrxRoot\tools\cargo"
$env:VCPKG_ROOT = "$OrxRoot\tools\vcpkg"
$env:VCPKG_DEFAULT_BINARY_CACHE = "$OrxRoot\tools\vcpkg-cache"
$env:VCPKG_DEFAULT_HOST_TRIPLET = 'x64-windows-static'
$env:VCPKG_DISABLE_METRICS = '1'
$env:LIBCLANG_PATH = "$OrxRoot\tools\LLVM\bin"
$env:PUB_CACHE = "$OrxRoot\tools\pub-cache"
$env:FLUTTER_SUPPRESS_ANALYTICS = 'true'
$env:CARGO_TARGET_DIR = "$OrxRoot\src\rustdesk\target"
$env:Path = "$OrxRoot\tools\cargo\bin;$OrxRoot\tools\flutter\bin;$OrxRoot\tools\LLVM\bin;$OrxRoot\tools\vcpkg;C:\Python312;C:\Python312\Scripts;$env:Path"
