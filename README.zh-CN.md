[English](README.md) · [上游 ElectronWMD](https://github.com/asivery/ElectronWMD)

# ElectronWMD · macOS arm64 · Hi-MD PCM & 35ELK

## untimex.6 · macOS Net MD 通用连接修复

[下载 Apple Silicon 版](https://github.com/untimex/ElectronWMD/releases/latest) · [补丁源码](apply-netmd.cjs) · [模拟测试](test-netmd.cjs)

- 修复 macOS 识别了 Net MD 设备但尚未启用 USB 配置时出现的 `Connection Failed`。EWMD 会根据 netmd-js 的支持列表，在枚举接口前按需启用配置 1。已配置的设备沿用原流程。
- 热插拔和点击连接同时触发时，共用同一次初始化。对与 Hi-MD 或 Network Walkman 共用编号的设备，先检查接口类型。保留 untimex.5 的 35ELK、PCM、转码及录制时间功能。
- 实机验证了 macOS 27.3.1 上 Sony CMT-M333NT 的连接和 4 首 SP 曲目的读取。未测试写盘。47 组 Net MD 编号均做了模拟测试。新机型仍需底层库支持。

### 从 untimex.5 重建

退出 EWMD，用 [untimex.5](https://github.com/untimex/ElectronWMD/releases/tag/v0.5.3-1.6.1-untimex.5) 解压出的应用副本执行以下命令。补丁会核验 USB 模块修改前后的 SHA-256。发布版采用本地临时签名，未经 Apple 公证。

```sh
APP="./EWMD-35ELK-PCM-JIS2.app"
node apply-netmd.cjs "$APP"
codesign --force --sign - "$APP"
codesign --verify --deep --strict "$APP"
ELECTRON_RUN_AS_NODE=1 "$APP/Contents/MacOS/electronwmd" test-netmd.cjs "$APP"
```

## untimex.5

- PCM 写入时最多预备下一首，分块传输到 Mac 辅助进程，减少重复复制。其他格式保留最多四路转码。
- 结束时显示碟片保存状态。进度日志保存在 `~/Library/Logs/EWMD-PCM.log`。
- 勾选 Shift-JIS 转换后，普通 MD 全角标题及 Hi-MD 标签按 35ELK 表替换缺字。将包括 `‧`（U+2027）在内的 11 种符号（`· ‧ • ∙ ⋅ ・ ･ · ⦁ ⸱ ⸳`）统一转为 `・`（Shift-JIS 81 45）。未勾选时沿用原编码。
- MZ-RH1 和 1GB Hi-MD 实测连续写入三首 PCM 成功。九首队列及中点回读仅做了模拟测试。

可从 [Releases](https://github.com/untimex/ElectronWMD/releases/tag/v0.5.3-1.6.1-untimex.5) 下载 **Apple Silicon** 成品 App，解压即可。此版本使用临时签名，未经 Apple 公证。

如需重建，将 [untimex.3](https://github.com/untimex/ElectronWMD/releases/tag/v0.5.3-1.6.1-untimex.3) 的全新副本命名为 electronwmd.app，用 Node.js 运行 [补丁](apply-pcm-jis.cjs)。

```sh
node apply-pcm-jis.cjs ./electronwmd.app
codesign --force --sign - ./electronwmd.app
codesign --verify --deep --strict ./electronwmd.app
```

## untimex.3 · 旧版功能与安装脚本（不含 PCM 和 35ELK 更新）

- **四路并发转码**。非 PCM 批量导入时最多同时准备四首歌，写盘仍按队列原有顺序进行。实际提速取决于所选编码器能否同时处理多个请求。
- **写入 Hi-MD 录制日期和时间**。用 **HiMD (Full)** 模式连接设备，在上传设置中可看到 **Write recording date and time**，默认勾选。日期时间留空时，使用上传时 Mac 的本地时间。也可手动填写，取消勾选后会记住这个选择。

- **修复 macOS 连接 Sony LAM-Z05。** 当设备（`054c:0101`）尚未配置时，在 WebUSB 枚举接口前启用 USB 配置 1。见[上游 issue #75](https://github.com/asivery/ElectronWMD/issues/75)。

- **修复 macOS 上 Sony MZ-RH1 的 Hi-MD 完整模式。** 修正 USB 存储复位恢复流程，并按端点包长对齐接收缓冲区。已在 macOS 27.2.1 上实测列出曲目、写入及 RH1 播放。

下方安装脚本包含 RH1 修复，可应用于兼容的 0.5.3-1.6.1 版，包括此 fork 早先发布的版本。

1. 从[上游 0.5.3-1.6.1 发布页](https://github.com/asivery/ElectronWMD/releases/tag/v0.5.3-1.6.1)下载并解压 **mac_arm64** 版。
2. 退出 ElectronWMD，下载 [Install-EWMD-HiMD-Extras.command](Install-EWMD-HiMD-Extras.command)，在下载目录打开终端执行：

   ```sh
   /bin/zsh ./Install-EWMD-HiMD-Extras.command "/你的路径/electronwmd.app"
   ```

   不传路径时，默认使用 `/Applications/electronwmd.app`。脚本需要 Python 3 和应用所在目录的写入权限。可以先给自己目录里的副本打补丁，再用 Finder 移入「应用程序」。
3. 打开修改后的应用，以 **HiMD (Full)** 模式连接设备，即可在上传设置中查看时间选项。

脚本先检查版本及代码，再对临时副本修改、检查 JavaScript 语法并做本地临时签名。原应用会备份到应用同级的 `EWMD-Backups` 目录。需要回退时，退出应用，将备份恢复为 `electronwmd.app`。

安装脚本内含四项修改的补丁源码，针对该版本的渲染程序、Hi-MD 写盘模块及 USB 驱动。录制时间功能也曾单独提交给上游，见 [Web MiniDisc Pro PR #112](https://github.com/asivery/webminidisc/pull/112)。

项目介绍和构建方法见[上游 README](https://github.com/asivery/ElectronWMD#readme)。沿用上游许可证。
