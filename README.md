[简体中文](README.zh-CN.md) · [Upstream ElectronWMD](https://github.com/asivery/ElectronWMD)

# ElectronWMD for macOS · Parallel encoding and Hi-MD timestamps

This fork publishes the two modifications used in the macOS arm64 build of ElectronWMD **0.5.3-1.6.1**, the desktop edition of Web MiniDisc Pro.

- **Four-way encoding.** Batch uploads can prepare up to four tracks concurrently. Tracks are passed to the device in the original queue order. Actual encoding throughput depends on the selected encoder and its ability to handle overlapping requests.
- **Hi-MD recording date and time.** With **HiMD (Full)** connected, **Upload Settings → Write recording date and time** is enabled by default. Leave the date blank to use the Mac's local time during transfer, or enter a custom date and time. Unchecking the option saves that preference.

## Install

1. Download and extract the **mac_arm64** build from the [upstream 0.5.3-1.6.1 release](https://github.com/asivery/ElectronWMD/releases/tag/v0.5.3-1.6.1).
2. Close ElectronWMD and download [Install-EWMD-HiMD-Extras.command](Install-EWMD-HiMD-Extras.command). Open Terminal in the download folder and run:

   ```sh
   /bin/zsh ./Install-EWMD-HiMD-Extras.command "/path/to/electronwmd.app"
   ```

   The default path, if omitted, is `/Applications/electronwmd.app`. The script requires Python 3 and write access to the app's parent folder. You can patch a copy in your own folder, then move it to Applications using Finder.
3. Open the patched app and connect in **HiMD (Full)** mode. Look for **Write recording date and time** in the upload settings.

The script checks the version and expected code before modifying a staged copy, validates the JavaScript, and applies a local ad-hoc signature. The original bundle is saved in an `EWMD-Backups` folder alongside the app. To roll back, quit ElectronWMD and restore that backup as `electronwmd.app`.

The installer contains the patch source for both changes. It targets the renderer bundle and the bundled Hi-MD writers in this specific release. The timestamp feature was also proposed upstream in [Web MiniDisc Pro PR #112](https://github.com/asivery/webminidisc/pull/112).

Project and build documentation are available in the [upstream README](https://github.com/asivery/ElectronWMD#readme). The upstream license applies.
