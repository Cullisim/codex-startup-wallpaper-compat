# 使用指南

## 设置应用内壁纸

1. 打开桌面 **Codex 壁纸管理器**。
2. 导入一张图片、GIF 或一段视频。可调节填充方式、画面位置、暗色遮罩和模糊，视频还可调速。
3. 只保存时，下次通过动画壁纸入口打开才会加载新设置。使用「保存并重启 Codex」前，请先保存正在做的工作。

GIF 可以使用图片入口导入，并保留 GIF 自带的动画。MP4、WebM、M4V 通过视频入口导入，播放时保持静音和循环。选择「关闭壁纸」后，下次启动会恢复应用原有背景。

## 导入芙宁娜片头

1. 从素材页获得一段本人可使用的芙宁娜视频，或使用自己的本地文件。 [芙宁娜素材来源](https://livewallpaper.giantapp.cn/en/wallpapers/info/3a12ed1c67a64825024c5d414efc6aff)
2. 将视频命名为 `startup-intro.mp4`，放到 `launch.ps1` 所在的实际安装目录。
3. 双击 **Codex 动画壁纸版**。片头播完自动退出，也可以按 Esc 提前退出。

已验证的本机样例采用 1080p H.264，约 11 秒。自定义视频有 32 MiB 的文件上限，推荐 8–12 秒。建议用独立的 `startup-intro.mp4` 文件更换片头。`assets/startup-movie.mp4` 是内置动画的预渲染缓存，会随主题生成。

## 安装到其他盘

在已解压的项目目录运行 Windows PowerShell 命令：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\安装.ps1" -InstallRoot "D:\Apps\CodexStartupWallpaper"
```

从已有的安装迁移时，先退出 Codex，再把原安装目录里的 `startup-intro.mp4`、`wallpaper-settings.json` 和整个 `wallpaper-media` 目录复制到新目录。随后用 `-InstallRoot` 指向新目录运行安装脚本，重建桌面快捷方式。验证新入口和壁纸、片头都能用后，再处理旧副本。

自定义目录只恢复桌面入口时，在该安装目录运行以下命令：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\卸载.ps1" -KeepFiles
```

## 常见问题

| 现象 | 检查方法 |
| --- | --- |
| 直接打开 Codex 时无片头 | 使用桌面的 **Codex 动画壁纸版**。Windows 开始菜单上的官方入口独立于本启动器 |
| 更换片头后仍播内置动画 | 查快捷方式的「起始位置」，确认文件确实叫 `startup-intro.mp4`。再检查大小与编码 |
| 更新 Codex 后首次启动较慢或报接入超时 | 查看安装目录的 `launcher-events.jsonl` 和 `startup-events.jsonl`。现有启动器给接入阶段约 180 秒的重试预算 |
| 顶部或左栏能看到壁纸，聊天区仍是纯色 | 可能是新版 Codex 的主界面背景层样式变了。记录 Codex 版本，提供遮住聊天和账户信息的截图 |
| 想临时使用官方外观 | 完全退出 Codex，用 Windows 开始菜单的官方入口打开 |

反馈时可附上错误文本、Codex 版本和相关日志行。请先遮住账户、项目路径和聊天内容。
