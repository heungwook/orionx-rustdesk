# OrionX Remote Support — source

This repository is the source of **OrionX Remote Support**, the Windows remote support program that NT Solutions
offers its customers at <https://www.ntsolutions.kr/support/>. It is [RustDesk](https://github.com/rustdesk/rustdesk)
1.5.3, changed by NT Solutions Co., Ltd. Like RustDesk, it is licensed under the
[GNU Affero General Public License v3.0](../LICENCE). RustDesk's copyright notices are kept.

원격 지원 프로그램 OrionX Remote Support의 소스입니다. 오픈 소스 원격 제어 프로그램 RustDesk 1.5.3을
㈜엔티솔루션이 고쳐 만들었으며, RustDesk와 같은 AGPL-3.0 라이선스를 따릅니다.

## What is upstream and what is ours

| | |
| --- | --- |
| Upstream | `rustdesk/rustdesk` tag `1.5.3` (commit `95cca3f`), submodule `libs/hbb_common` at `fae47e0` |
| Our change | the commit on top of the tag. The same change as one file: [`windows/orionx-1.5.3.patch`](windows/orionx-1.5.3.patch), plus the icons below |
| Release tag | `orionx-1.5.3` builds `OrionX-Support-1.5.3.exe` |

The change:

- **Settings file key.** RustDesk reads per-build settings (`custom.txt`, next to the exe) only when they are signed with
  the key in `KEY` (`src/common.rs`). Ours is NT Solutions' public key. Without a `custom.txt` the program behaves like
  stock RustDesk.
- **No server from the file name.** Our editions take the server only from `custom.txt`, never from the exe's file
  name (`src/platform/windows.rs`).
- **Names and icons.** The version information reads NT Solutions Co., Ltd. / OrionX Remote Support, and so does the
  publisher in Apps & features. The icons are the www.ntsolutions.kr mark (`branding/`, written by
  `windows/brand.ps1`).
- **About page** (custom builds only). The Website link opens the support page, there is a link to this source, a
  modification notice is added, and RustDesk's privacy statement link is hidden, because it describes RustDesk's public
  servers, which these builds do not use.

## Editions

One build serves both editions. A signed `custom.txt` decides what each one does:

- [`editions/client.json`](editions/client.json) is the customer program `OrionX-Support`:
  - it accepts connections only,
  - the server is fixed to `www.ntsolutions.kr`,
  - network settings and update checks are off.
- [`editions/manager.json`](editions/manager.json) is the support engineers' program `OrionX-Manager`. It only makes connections. NT Solutions uses it internally.

`mac/make_custom_txt.py` signs an edition into `custom.txt` (libsodium ed25519, RustDesk's format).

## Building

Windows x64, mirroring RustDesk's `flutter-build.yml` at the tag:

- Rust 1.75
- LLVM 15.0.6
- Flutter 3.24.5 with RustDesk's engine
- vcpkg at the pinned commit, `x64-windows-static`

The scripts in `windows/` assume the working root `E:\OrionRustDesk` (`env.ps1`). Change it there.

1. `setup1-tools.ps1`, then `setup2-deps.ps1`: tools, source and dependencies.
2. `git apply windows/orionx-1.5.3.patch` in the source tree, then `brand.ps1` for the icons. This repository already has both applied.
3. `build.ps1 -Label <name>`: `build.py --portable --flutter --skip-portable-pack --hwcodec --vram`, then the virtual display driver.
4. `pack.ps1 -Signed <build folder> -Edition client -AppName OrionX-Support`: build folder plus `custom.txt` into one exe.

To make your own editions, generate an ed25519 key pair and put its public key in `KEY`. Then sign your edition JSON with the private key.

## What is not here

These are secrets and are not needed to build or study the program:

- the private settings-signing key,
- the code-signing certificate,
- the remote support server's key.

Released files are signed with an EV code-signing certificate. To check a downloaded file, open its Properties → Digital Signatures.

## Contact

Support and questions: <https://www.ntsolutions.kr/support/>. Issues about RustDesk itself belong upstream.
