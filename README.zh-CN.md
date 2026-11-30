[English](README.md) · [上游 ElectronWMD](https://github.com/asivery/ElectronWMD)

# ElectronWMD macOS 版 · 并发转码与 Hi-MD 录制时间

这个 fork 发布了在 macOS arm64 版 ElectronWMD **0.5.3-1.6.1** 上使用的两项修改。ElectronWMD 是 Web MiniDisc Pro 的桌面版。

- **四路并发转码**。批量导入时最多同时准备四首歌，写盘仍按队列原有顺序进行。实际提速取决于所选编码器能否同时处理多个请求。
- **写入 Hi-MD 录制日期和时间**。用 **HiMD (Full)** 模式连接设备，在上传设置中可看到 **Write recording date and time**，默认勾选。日期时间留空时，使用上传时 Mac 的本地时间。也可手动填写，取消勾选后会记住这个选择。

## 安装

1. 从[上游 0.5.3-1.6.1 发布页](https://github.com/asivery/ElectronWMD/releases/tag/v0.5.3-1.6.1)下载并解压 **mac_arm64** 版。
2. 退出 ElectronWMD，下载 [Install-EWMD-HiMD-Extras.command](Install-EWMD-HiMD-Extras.command)，在下载目录打开终端执行：

   ```sh
   /bin/zsh ./Install-EWMD-HiMD-Extras.command "/你的路径/electronwmd.app"
   ```

   不传路径时，默认使用 `/Applications/electronwmd.app`。脚本需要 Python 3 和应用所在目录的写入权限。可以先给自己目录里的副本打补丁，再用 Finder 移入「应用程序」。
3. 打开修改后的应用，以 **HiMD (Full)** 模式连接设备，即可在上传设置中查看时间选项。

脚本先检查版本及代码，再对临时副本修改、检查 JavaScript 语法并做本地临时签名。原应用会备份到应用同级的 `EWMD-Backups` 目录。需要回退时，退出应用，将备份恢复为 `electronwmd.app`。

安装脚本内含两项修改的补丁源码，针对该版本的渲染程序和随包提供的 Hi-MD 写盘模块。录制时间功能也曾单独提交给上游，见 [Web MiniDisc Pro PR #112](https://github.com/asivery/webminidisc/pull/112)。

项目介绍和构建方法见[上游 README](https://github.com/asivery/ElectronWMD#readme)。沿用上游许可证。
