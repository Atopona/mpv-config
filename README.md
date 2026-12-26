## MPV Config (Windows)

本项目基于 [dyphire/mpv-config](https://github.com/dyphire/mpv-config) 进行深度修复与体验优化，适用于 Windows 下的 [mpv](https://github.com/mpv-player/mpv) 播放器。

配置文件应放入 `mpv.exe` 所在目录的 `portable_config` 文件夹内，或放入全局路径 `%APPDATA%/mpv/`（`portable_config` 优先级更高）。

**整合包自动构建下载**：[Releases](https://github.com/Atopona/mpv-config/releases)

> 编辑配置文件时请保持 **UTF-8 编码 + LF（Unix）换行符**。

### 主要优化与修复

1. **回归原始观影体验**
   - 默认关闭 `Tscale-motion` 运动估计补帧（`interpolation=motion`）与默认插帧，保留源片原生帧率与观感，同时显著降低 GPU 占用；如需开启可随时在 `mpv.conf` 取消注释对应配置组。
   - `[HDR]` 移除 `vf=""` 避免清空用户手动滤镜，恢复默认 BT.2408 `203 nits` 参考白，避免高光过曝。
   - 修复 `[Deband]`（仅针对 8-bit SDR，避免与 `[HDR]` 互相覆盖）、`[SDR-target]`/`[SDR-gamut]`（涵盖 `srgb`/`gamma2.2`）、`[SD]`（排除 1920×720 超宽屏与专辑封面）、`[video-sync]`（不因手动倍速误触发）与 `[motion-sp]` 条件边界。
2. **修复杜比视界 Profile 5 缩略图发绿**
   - `thumbfast.lua` 与 `osc-style/ModernGlass/thumbz.lua` 检测到 `colormatrix == "dolbyvision"` 时改用 FFmpeg `libplacebo` 滤镜执行 RPU 重塑与色调映射（`apply_dolbyvision=true`），若当前环境不支持 Vulkan/`libplacebo` 则自动平滑禁用 DoVi P5 缩略图，不再显示荧光绿预览图。
3. **修复脚本 Bug、安全隐患与卡顿**
   - `webui.conf` 默认关闭（`disable=yes`），防止无鉴权监听 `0.0.0.0:8060` 暴露局域网控制接口，也避免原生 mpv 缺少 `luasocket` 报错。
   - 修复 `trackselect.lua` 触发一次 `smart_keep`/`watch_later` 后永久清空全局筛选规则的 Bug。
   - 修复 `sponsorblock_minimal.lua` 误匹配本地文件名触发无超时同步 `curl` 卡死播放器、覆盖原有章节以及静音恢复逻辑反转问题，并改为异步请求。
   - 修复 `hdr-mode.lua` 的 `target-contrast` 拼写错误、退出全屏切回 SDR 时错误等待 10 秒超时及 `time-pos` 空值报错。
   - 修复 `delete-current-file.lua` 在 Windows 下对中文/日文路径静默删除失败及文件句柄占用竞争问题。
   - 修复 `slicing_copy.lua`（移除 FFmpeg 7+ 已废弃的 `-async 1`、清理临时文件并异步执行）、`sub_export.lua` 与 `mpv-animated.lua`（直接异步调用 `ffmpeg` 参数数组，消除 PowerShell 引号崩溃/注入与界面卡死）、`persist_properties.lua`、`pip.lua`、`auto-save-state.lua`、`fix-avsync.lua`、`sub-assrt.lua`、`mpv-torrserver.lua`、`blacklist-extensions.lua`、`sub-fonts-dir-auto.lua`、`manager.lua`/`manager.json`。
   - 修复 `input.conf` 多处 `#@state=` 勾选状态错误（`panscan` 与枚举选项）、重复 `_` 键位、死项 `webtorrent` 与提示文案错误。
   - 将多处启动期同步 `powershell mkdir` 替换为轻量目录创建，默认关闭冗余的 `history-bookmark` 并统一路径到 `~~/files/`。

### 自动构建与发布（GitHub Actions）

仓库内置 [.github/workflows/release.yml](.github/workflows/release.yml)，支持：
- **手动触发**：进入 GitHub 仓库的 **Actions → Build & Release MPV Bundle → Run workflow**，可选 `mpv` 来源（`dyphire` / `shinchiro`）、架构（`both` / `x86_64-v3` / `x86_64`）及是否内置 `ffmpeg.exe`。
- **Tag 自动发布**：推送 `v*` 或 `mpv_config-*` 标签时自动完成 Lua/JSON 语法检查、拉取最新 `mpv` / `uosc ziggy` / `umpv` / `alass` / `display-info.dll` 与 Google 官方 `Noto CJK` 字体打包为 `.7z` 并发布到 Releases。

> **仓库瘦身说明**：为加速 Git 克隆与推送，45 MiB 的 `NotoSansCJK-Bold.ttc` / `NotoSerifCJK-Bold.ttc` 未提交到 Git，而是在 Releases 打包时自动拉取；如果直接 `git clone` 使用，Windows 会自动回退到系统字体，也可按需放入 `fonts/` 目录。

### 外部可选依赖

整合包默认已内置 `mpv.exe`、`umpv.exe`、`alass.exe`、`ziggy-windows.exe` 和 `display-info.dll`。如需使用以下扩展功能，请自行将对应工具加入系统 `PATH` 或放入 `mpv.exe` 同目录：
- **片段剪辑 / 动图导出 / 内封字幕导出**：[FFmpeg](https://github.com/BtbN/FFmpeg-Builds/releases)（亦可在 Actions 手动构建时勾选 `include_ffmpeg`）
- **在线视频解析**：[yt-dlp](https://github.com/yt-dlp/yt-dlp/releases)
- **AI 语音生成字幕**：[faster-whisper](https://github.com/Purfview/whisper-standalone-win/releases)
- **磁力链播放**：[TorrServer](https://github.com/YouROK/TorrServer/releases)

### 致谢与参考

- 上游项目：[dyphire/mpv-config](https://github.com/dyphire/mpv-config)
- [mpv 官方手册](https://mpv.io/manual/master/)
- [hooke007 mpv-lazy 配置手册](https://hooke007.github.io/mpv-lazy/mpv.html)
