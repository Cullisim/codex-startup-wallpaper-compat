# 实现说明

## 一次启动如何完成

1. `launch.ps1` 通过 Windows 命名互斥量避免启动脚本并发，定位官方 Microsoft Store 应用和 Node.js。
2. `run-windows.mjs` 通过 `native-info.ps1` 激活应用或复用已有会话。启动器使用本机回环调试端口，校验监听端口的进程身份，并筛选真正的主窗口。
3. `extension/payload.mjs` 读取开场和壁纸。启动时优先选用 `startup-intro.mp4`，其次使用匹配当前主题的内置缓存，最后可以用内置实时动画播放。
4. `extension/renderer.mjs` 管理最上层的临时开场 iframe。下方是 Codex 界面和 `extension/wallpaper.mjs` 建立的壁纸层。片头结束或跳过后移除 iframe，壁纸层继续工作。

## 关键文件

| 文件 | 作用 |
| --- | --- |
| `安装.ps1` / `卸载.ps1` | 安装到指定目录、创建快捷方式以及恢复官方桌面入口 |
| `launch.ps1` / `run-windows.mjs` | 启动、单实例保护、接入重试和日志 |
| `movie-player.js` | 播放自定义视频或预渲染的主题动画 |
| `wallpaper-manager.ps1` / `wallpaper.css` | 导入壁纸、保存显示参数以及适配透明界面 |
| `extension/wallpaper.mjs` | 在页面内以 Blob URL 挂载图片或视频，清理资源 |
| `tools/check.mjs` | 检查启动脚本、媒体缓存及图像与视频导入 |

## 本机数据与调试

壁纸管理器把文件复制到 `wallpaper-media/`，并在 `wallpaper-settings.json` 中记录相对路径、大小和 SHA-256。导入的图片、片头视频和日志由本地安装副本持有。内置动画的头像和文字设置使用应用页面的本地 IndexedDB。

调试端口绑定至 `127.0.0.1`，随 Codex 进程关闭。辅助进程确认接入后即可退出。请勿转发或暴露该端口。项目通过官方安装包启动 Codex，外观层在运行时应用。

## 开发检查

安装 Node.js 22 或更新版本后，在项目根目录运行 `npm run check`。检查覆盖 JS/PowerShell 语法、内置动画缓存指纹、静态图片与动态视频导入及媒体校验。在 Windows 上，从桌面快捷方式启动并按 Esc 可验证实际窗口的片头和壁纸切换。
