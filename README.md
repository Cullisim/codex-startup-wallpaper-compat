# Codex 开场动画与壁纸 · Windows

给 Microsoft Store 版 Codex 加上自定义开场和应用内壁纸。从同一个桌面快捷方式启动，片头播完后回到聊天界面，壁纸继续显示。

| 功能 | 使用入口 | 支持的素材 |
| --- | --- | --- |
| 替换整段开场 | 在安装目录放入 `startup-intro.mp4` | H.264 MP4，最多 32 MiB。静音播放一次，可按 Esc 跳过 |
| 调整内置开场 | 在窗口内按 Ctrl + Alt + B | PNG、JPG、WebP，可换头像、横图和欢迎语 |
| 更换应用内壁纸 | 桌面 → Codex 壁纸管理器 | PNG、JPG、WebP、GIF 最多 30 MiB，MP4、WebM、M4V 最多 64 MiB |

## 快速开始

1. 确认已安装 Microsoft Store 版 Codex，并保存当前工作、完全退出 Codex。
2. 在 GitHub 点 **Code → Download ZIP**，解压整个项目，双击 `Install.cmd`。
3. 用桌面上的 **Codex 动画壁纸版** 打开应用。需要壁纸时，打开 **Codex 壁纸管理器**，选择文件并保存，然后重新打开动画版。

启动器优先使用 Codex 自带的 Node.js。找不到内置运行时时，可安装 Node.js 22 或更新版本。项目没有 npm 依赖。

## 更换开场视频

在桌面右键 **Codex 动画壁纸版 → 属性**，查看「起始位置」。将自己的视频命名为 `startup-intro.mp4`，放在该目录内，与 `launch.ps1` 同级。推荐 16:9、1080p、8–12 秒。下次从该快捷方式打开即可播放。

想恢复内置片头，将 `startup-intro.mp4` 移走或改名。芙宁娜片头可用本地 MP4 导入，仓库提供来源和操作步骤。 [使用指南](docs/usage.md#导入芙宁娜片头)

## 安装位置与卸载

默认安装在 `%LOCALAPPDATA%\CodexStartupWallpaper`。如果 LocalAppData 开启了 EFS 加密，安装器改用 `%USERPROFILE%\CodexStartupWallpaper`。也可以把启动器安装在其他盘，官方 Codex 可继续留在原安装位置。 [自定义安装和迁移](docs/usage.md#安装到其他盘)

保存好媒体后，双击桌面 **卸载 Codex 动画与壁纸** 可恢复官方桌面入口。自定义安装目录请参照指南运行 `卸载.ps1 -KeepFiles`。

## 项目文档

- [使用指南](docs/usage.md) · 视频、壁纸、其他磁盘安装和故障排查
- [实现说明](docs/architecture.md) · 启动流程、界面层级、关键文件和本地检查
- [来源与素材说明](NOTICE.md) · 上游项目、素材来源及许可范围

这是独立的 Windows 外观扩展。Codex 更新可能改变界面结构或启动时序，导致部分样式需要重新适配。
