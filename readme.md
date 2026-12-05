# Acode — Android ARM64 + Arch Linux ARM

<p align="center">
  <img src="res/logo_1.png" width="180" alt="Acode logo">
</p>

<p align="center">
  Acode is a powerful code editor for Android and iOS. This fork focuses on a self-contained Android terminal powered by the official Arch Linux ARM AArch64 root filesystem.
</p>

[![Arch Linux ARM Android APK](https://github.com/AftPepper311389/Acode/actions/workflows/arch-linux-arm64-apk.yml/badge.svg)](https://github.com/AftPepper311389/Acode/actions/workflows/arch-linux-arm64-apk.yml)

---

## Overview

Acode is a mobile code editor with a WebView-based application UI and native platform services. This repository retains the upstream Acode editor and plugin architecture while carrying Android-specific changes.

The main Android target of this fork is a **single APK with an embedded Arch Linux ARM environment**. The Linux environment runs on ARM64 Android through PRoot; it does not require root access and does not use QEMU CPU emulation.

## Android terminal

| Component | Implementation |
| --- | --- |
| Distribution | Official Arch Linux ARM |
| Architecture | AArch64 / ARM64 |
| Runtime | Native ARM64 userspace through PRoot |
| Root access | Not required |
| Packaging | Root filesystem bundled inside the Android APK |
| Package manager | pacman |
| First launch | Extracts and prepares the bundled root filesystem |

### First launch and package setup

The initial setup extracts the bundled root filesystem and prepares the terminal environment. It intentionally does **not** automatically initialize pacman keys, refresh package databases, upgrade the system, or install additional packages.

After opening the terminal, configure your preferred Arch Linux ARM mirror and initialize/update pacman yourself. For example, once networking and repository configuration are ready:

```sh
pacman-key --init
pacman-key --populate archlinuxarm
pacman -Syu
```

Package availability and repository configuration are controlled by Arch Linux ARM and the mirror you choose.

### Terminal appearance

The Android terminal includes configurable font sizing and terminal background media options:

- Adjust terminal font size over a wide range.
- Choose an image or animated GIF as the terminal background.
- Choose a video background where supported by the Android WebView.
- Adjust background opacity and blur.
- Clear the selected background and return to the normal terminal theme.

Media playback and rendering can depend on Android version, WebView implementation, file-provider permissions, and device capabilities.

## Download

Download the **individual APK** from the repository's [Releases](https://github.com/AftPepper311389/Acode/releases) page. Look for the asset named:

`app-release-signed.apk`

The workflow also publishes separate SHA-256 checksum files. Verify the downloaded APK with the corresponding `apk-signed.sha256` asset when desired.

Builds are published as prereleases by the Arch Linux ARM Android APK workflow. The latest successful release is not necessarily the latest commit; check the workflow run and release commit before installing.

## Build with GitHub Actions

This project builds the Android APK on GitHub-hosted runners. No local Android build environment is required when using the published workflow.

1. Open [Actions → Arch Linux ARM Android APK](https://github.com/AftPepper311389/Acode/actions/workflows/arch-linux-arm64-apk.yml).
2. Select **Run workflow** to build the current `main` branch, or push a commit to a configured branch.
3. Wait for the rootfs verification, tests, type checks, Android build, APK verification, and signing steps to finish.
4. Open the generated prerelease on the [Releases page](https://github.com/AftPepper311389/Acode/releases).
5. Download `app-release-signed.apk` directly.

The workflow downloads the official Arch Linux ARM AArch64 rootfs, verifies its upstream signature, normalizes the archive for Android extraction, embeds it in the APK, and checks the packaged rootfs before publishing.

### Signing

The workflow supports repository Actions secrets for a custom release keystore:

- `ANDROID_KEYSTORE_BASE64`
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`

Configure all four secrets together. If none are configured, the workflow generates a temporary default signing key for that build. A default-generated key changes between builds, so APKs signed that way cannot be used as seamless in-place updates over one another; uninstalling the previous build may be necessary.

## Core Acode features

- Code editing for HTML, CSS, JavaScript, Python, and many other languages.
- File and project management.
- Built-in JavaScript console and browser preview.
- Syntax highlighting and multi-language support.
- Plugin support and extensible editor APIs.
- Terminal integration and Android Arch Linux ARM environment.

## Repository layout

```text
Acode/
├── .github/workflows/       GitHub Actions workflows
├── src/                     Shared editor UI, settings, languages and plugins
├── platforms/android/       Android app, native services and bundled assets
├── platforms/ios/            iOS app and native services
├── tests/                   Unit tests
├── docs/                    Platform documentation
└── dev/                     Build and development scripts
```

The Android Arch Linux ARM rootfs is staged under:

`platforms/android/app/src/store/assets/alpine_assets/arm64/`

The legacy directory name is retained for compatibility with the existing asset-loading code; the Android payload is Arch Linux ARM, not Alpine Linux.

## Development

Install the JavaScript dependencies:

```sh
npm ci
```

Run the unit tests and TypeScript checks:

```sh
npx vitest run
npm run typecheck
```

For detailed upstream development guidance, see [CONTRIBUTING.md](CONTRIBUTING.md).

## iOS

The iOS application remains part of the upstream Acode codebase. The Arch Linux ARM PRoot environment described above is an **Android-only** customization; it does not replace the iOS terminal runtime.

## Credits and license

Acode is based on the open-source [Acode-Foundation/Acode](https://github.com/Acode-Foundation/Acode) project and retains its upstream license and notices. This fork's Android-specific changes are maintained in this repository.

See [license.txt](license.txt) for the license text. Please retain upstream attribution and comply with the licenses of all bundled components.


## Terminal PTY architecture

The Android AXS server is started in the Android app process, outside PRoot. It allocates the interactive PTY using Android's native pseudo-terminal devices, then launches a small wrapper as the PTY child to enter the Arch root filesystem through PRoot. This preserves the controlling terminal for Bash readline, cursor-key history, and pacman's interactive transfer progress display.
