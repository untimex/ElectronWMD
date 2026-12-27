[简体中文](README.zh-CN.md) · [Upstream ElectronWMD](https://github.com/asivery/ElectronWMD)

# ElectronWMD · macOS arm64 · Hi-MD PCM & 35ELK

## untimex.6 · macOS Net MD connection fix

[Download for Apple Silicon](https://github.com/untimex/ElectronWMD/releases/latest) · [Patch source](apply-netmd.cjs) · [Mock tests](test-netmd.cjs)

- Fixes `Connection Failed` when macOS detects a Net MD recorder but leaves it unconfigured. EWMD now checks the netmd-js device list and selects configuration 1 before interface discovery when needed. Already configured devices follow the normal path.
- Concurrent hotplug and connection requests share one initialization. For IDs shared with Hi-MD or Network Walkman, the patch checks the interface class first. All untimex.5 changes are retained.
- Verified connection and listing four SP tracks on a Sony CMT-M333NT with macOS 27.3.1. Writing was not tested. Mock tests cover 47 Net MD IDs. New devices still require support in the underlying library.

### Rebuild from untimex.5

Quit EWMD and use a fresh copy of the [untimex.5](https://github.com/untimex/ElectronWMD/releases/tag/v0.5.3-1.6.1-untimex.5) app. The patch checks the USB module's SHA-256 before and after the change. The release is ad-hoc signed and has no Apple notarization.

```sh
APP="./EWMD-35ELK-PCM-JIS2.app"
node apply-netmd.cjs "$APP"
codesign --force --sign - "$APP"
codesign --verify --deep --strict "$APP"
ELECTRON_RUN_AS_NODE=1 "$APP/Contents/MacOS/electronwmd" test-netmd.cjs "$APP"
```

## untimex.5

- PCM prepares at most one track ahead. Framed transfers to the Mac helper avoid repeated buffer copies. Other formats retain up to four parallel conversions.
- Shows disc finalization status and logs progress to `~/Library/Logs/EWMD-PCM.log`.
- Optional 35ELK Shift-JIS substitution covers NetMD full-width titles and Hi-MD metadata. It normalizes 11 variants (`· ‧ • ∙ ⋅ ・ ･ · ⦁ ⸱ ⸳`) to `・` (Shift-JIS 81 45), including U+2027. Leave it off for the existing encoding behavior.
- Three PCM tracks were written in one batch on an MZ-RH1 with 1 GB Hi-MD. The nine-track queue and middle-dot round trip were tested in simulation only.

Download the prebuilt **Apple Silicon** app from [Releases](https://github.com/untimex/ElectronWMD/releases/tag/v0.5.3-1.6.1-untimex.5), then unzip it. The app is ad-hoc signed and is not notarized.

To reproduce the app resources, use a fresh [untimex.3](https://github.com/untimex/ElectronWMD/releases/tag/v0.5.3-1.6.1-untimex.3) copy named electronwmd.app and run the [patch](apply-pcm-jis.cjs) with Node.js.

```sh
node apply-pcm-jis.cjs ./electronwmd.app
codesign --force --sign - ./electronwmd.app
codesign --verify --deep --strict ./electronwmd.app
```

## untimex.3 · Legacy features and installer (excludes PCM and 35ELK updates)

- **Non-PCM four-way encoding.** Batch uploads can prepare up to four tracks concurrently. Tracks are passed to the device in the original queue order. Actual encoding throughput depends on the selected encoder and its ability to handle overlapping requests.
- **Hi-MD recording date and time.** With **HiMD (Full)** connected, **Upload Settings → Write recording date and time** is enabled by default. Leave the date blank to use the Mac's local time during transfer, or enter a custom date and time. Unchecking the option saves that preference.

- **Sony LAM-Z05 on macOS.** Selects USB configuration 1 before WebUSB enumerates interfaces when the device (`054c:0101`) is unconfigured. See [upstream issue #75](https://github.com/asivery/ElectronWMD/issues/75).

- **Sony MZ-RH1 in Hi-MD (Full) on macOS.** Fixes USB mass-storage reset recovery and aligns bulk-read buffers to the endpoint packet size. Verified on macOS 27.2.1 by listing tracks, writing a track, and playing it back on the RH1.

The RH1 fix is included in the installer below. Apply it to an existing compatible 0.5.3-1.6.1 app, including a build from this fork that predates the RH1 fix:

1. Download and extract the **mac_arm64** build from the [upstream 0.5.3-1.6.1 release](https://github.com/asivery/ElectronWMD/releases/tag/v0.5.3-1.6.1).
2. Close ElectronWMD and download [Install-EWMD-HiMD-Extras.command](Install-EWMD-HiMD-Extras.command). Open Terminal in the download folder and run:

   ```sh
   /bin/zsh ./Install-EWMD-HiMD-Extras.command "/path/to/electronwmd.app"
   ```

   The default path, if omitted, is `/Applications/electronwmd.app`. The script requires Python 3 and write access to the app's parent folder. You can patch a copy in your own folder, then move it to Applications using Finder.
3. Open the patched app and connect in **HiMD (Full)** mode. Look for **Write recording date and time** in the upload settings.

The script checks the version and expected code before modifying a staged copy, validates the JavaScript, and applies a local ad-hoc signature. The original bundle is saved in an `EWMD-Backups` folder alongside the app. To roll back, quit ElectronWMD and restore that backup as `electronwmd.app`.

The installer contains the patch source for all four changes. It targets the renderer bundle, Hi-MD writers, and USB drivers in this specific release. The timestamp feature was also proposed upstream in [Web MiniDisc Pro PR #112](https://github.com/asivery/webminidisc/pull/112).

Project and build documentation are available in the [upstream README](https://github.com/asivery/ElectronWMD#readme). The upstream license applies.
