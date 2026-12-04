# AGENTS.md — K380 Fn

Instructions for humans and coding agents working in this repository.

## What this is

A **native macOS menu-bar accessory app** (`K380Fn` / display name **K380 Fn**). Its only job is to keep a Logitech K380 Bluetooth keyboard in the user’s chosen top-row mode by writing a short HID++ output report.

The keyboard **does not persist** that firmware flag. Reconnect, Easy-Switch, sleep/wake, and Bluetooth stack glitches revert to media-primary. The app must **apply and re-apply**, not send once at launch.

User-facing build, TCC, and HID notes: `README.md`.

## Non-negotiables

- **Apple frameworks only.** IOKit HID + AppKit + ServiceManagement + UserNotifications. No hidapi, no Homebrew bottles, no pip, no node-hid, no wrapping GitHub CLIs, no Logitech Options / Options+ / OpenLogi / Karabiner.
- **Do not remap keys in macOS** (`hidutil`, `CGEvent`, Karabiner). That is a different feature and is not a substitute.
- **No network:** no analytics, update checks, accounts, or telemetry.
- **No App Sandbox.** Input Monitoring + `IOHIDDeviceOpen` will not work sandboxed.
- **Ad-hoc codesign** the `.app` so TCC binds to the bundle, not Terminal.
- **No Dock icon:** `LSUIElement` / `NSApplication.ActivationPolicy.accessory`.
- Keep the codebase small. HID stays in `HIDService` / `HIDReport`; the status item stays in `StatusItemController`.

## Protocol (do not invent another)

| | |
| --- | --- |
| VID | `0x046D` (Logitech) |
| PID | `0xB342` (K380), `0xB362` (K380 for Mac); product name containing `K380` |
| Report type | **Output** (not Feature) |
| Report ID | `0x10` (byte 0 of the 7-byte buffer) |
| F-keys primary | `10 FF 0B 1E 00 00 00` |
| Media primary | `10 FF 0B 1E 01 00 00` |

Write path (must stay this order):

1. Match Logitech (`046D`) HID collections that are K380 (`B342` / `B362` / name).
2. `IOHIDDeviceSetReport(output, reportID=0x10, buffer **with** leading `0x10`, length 7)`.
3. If that fails: same call, buffer **without** leading `0x10`, length 6.
4. Success = **any** interface returns `kIOReturnSuccess`.

After attach/wake the device is often not writable yet. Retry with backoff **0.4s, 1s, 2s, 4s**. Periodic re-apply ~**15s** while the app is running. Always send the report that matches `Preferences` (UserDefaults, default = F-keys primary).

Bluetooth timing and permission failures must **surface in the menu**. Do not fail silently.

Permissions: call `IOHIDRequestAccess` so the app appears in Input Monitoring. Do **not** treat `IOHIDCheckAccess` as a hard gate (it false-negatives on ad-hoc builds). Classify `.permissionRequired` from `IOHIDDeviceOpen` / `SetReport` returning `kIOReturnNotPermitted` / `kIOReturnNotPrivileged`. `NSInputMonitoringUsageDescription` in `Resources/Info.plist`.

## Layout

```
Sources/K380Fn/              Swift sources (AppKit, no SwiftUI)
Resources/en.lproj/             Default strings (en-US copy)
Resources/zh-Hans.lproj/        Simplified Chinese
Resources/Info.plist
scripts/build.sh                tests → swiftc → .app → codesign → reset TCC
scripts/reset-permissions.sh    quit app + tccutil reset ListenEvent
scripts/make-icon.sh            AppIcon-bg.jpg + Fn → AppIcon.icns
scripts/test.sh                 swiftc test runner (not XCTest)
Tests/K380FnTests/main.swift
README.md
```

Do not commit `.build/` or `dist/`.

## Build

```bash
./scripts/build.sh
open dist/K380Fn.app
```

`scripts/build.sh` compiles with **`swiftc`**, not `swift build`. Some Command Line Tools installs fail to link SwiftPM `Package.swift`. Keep `Package.swift` for Xcode.

User-visible copy goes through `L("key")` and `Resources/<id>.lproj/Localizable.strings`. `Language.resolve` uses the first supported system language, with **en** as the fallback and **zh-Hans** for Simplified Chinese. Settings can override the choice (`system` | `en` | `zh-Hans`). Live switch via `Language.didChange`.

**Add a language:** copy `Resources/en.lproj` to `Resources/<BCP-47>.lproj`, translate values, add `LanguageCode` / `LanguagePreference` cases and a Settings popup row. `scripts/test.sh` fails if en and that file’s keys diverge.

`AppConstants.githubURL` is `https://github.com/cobalto/k380fn`.

After changing HID or TCC-related code, rebuild the **.app** and re-grant Input Monitoring if the signature/bundle identity changed.

Run `./scripts/test.sh` for payload, locale, notify-debounce, and strings-key tests.

## Verify (manual — there is no HID simulator in-repo)

1. K380 on Bluetooth, Input Monitoring granted, **F-keys primary** → F1–F12 without Fn; media needs Fn.
2. Power-cycle keyboard or Easy-Switch away/back → mode restores without reinstall.
3. Mac sleep/wake → same.
4. **Media keys primary** restores factory-like behaviour.
5. Bundle contains no third-party executables (`otool -L` = system frameworks).
6. No Dock icon; control is menu bar only.

Log prefix: `K380Fn:` (`NSLog`). `SetReport` should log variant, length, `IOReturn`.

## Style

- Swift, macOS 13+ (Apple silicon and Intel via native `uname -m` target in `build.sh`).
- Main-queue HID callbacks; do not seize the device unless a proven need appears.
- Menu copy should describe **state**, not just the icon (applied / waiting / permission / retrying).
- No drive-by refactors, no extra product surface (battery, Easy-Switch UI, lighting, HID++ extras).

## Out of scope unless the human explicitly asks

Developer ID / notarization, auto-updates, key remapping, Options+ parity, non-K380 Logitech devices.
