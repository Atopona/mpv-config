# MPV Config (Windows)

[![Release](https://img.shields.io/github/v/release/Atopona/mpv-config?style=flat-square&label=Release)](https://github.com/Atopona/mpv-config/releases)
[![Build & Release](https://img.shields.io/github/actions/workflow/status/Atopona/mpv-config/release.yml?style=flat-square&label=Build%20%26%20Release)](https://github.com/Atopona/mpv-config/actions/workflows/release.yml)
[![Platform](https://img.shields.io/badge/Platform-Windows%20x64-0078D6?style=flat-square&logo=windows)](https://github.com/Atopona/mpv-config/releases)
[![License](https://img.shields.io/github/license/Atopona/mpv-config?style=flat-square)](LICENSE.MD)

基于 [dyphire/mpv-config](https://github.com/dyphire/mpv-config) 深度修复与调优的 Windows [mpv](https://github.com/mpv-player/mpv) 播放器配置方案。  
以**还原最原始的观影体验**为默认原则，修复了杜比视界缩略图发绿/卡顿及多项脚本与配置缺陷，并内置 GitHub Actions 一键构建开箱即用的 Windows 整合包。

---

## 快速开始

### 方式一：下载整合包（推荐，解压即用）

前往 [**Releases**](https://github.com/Atopona/mpv-config/releases) 下载最新 `.7z` 整合包并解压到任意目录，直接双击 `mpv.exe`（或使用 `umpv.exe` 单实例打开）即可播放：

| 整合包版本 | 适用设备 | 说明 |
| :--- | :--- | :--- |
| `mpv_config-x86_64-v3-*.7z` | **绝大多数现代 64 位电脑（推荐）** | 针对支持 AVX2 的 CPU 优化（Intel 4 代酷睿+ / AMD Ryzen 全系） |
| `mpv_config-x86_64-*.7z` | 老旧 64 位 CPU 兼容版 | 通用 `x86_64` 指令集 |

整合包已自动集成：`mpv.exe`（含 LuaSocket 与中文字幕补丁）、`umpv.exe`（单实例）、`alass.exe`（字幕同步）、`ziggy-windows.exe`（uosc 辅助工具）、`display-info.dll`（Windows 显示器信息/HDR 切换）以及 Google 官方 Noto CJK 字体。

> **升级提示**：更新大版本时请全新解压，不要直接覆盖旧目录；如需保留个人记录，仅迁移旧的 `portable_config/files/` 与 `portable_config/cache/` 即可。

### 方式二：仅使用配置文件

将本仓库内容放入 `mpv.exe` 同级的 `portable_config/` 目录（便携模式，优先加载），或全局目录 `%APPDATA%\mpv\`。

> **提示**：
> - 自行编辑 `.conf` 文件时，请保持 **UTF-8 编码 + Unix (LF) 换行符**。
> - 为保持 Git 仓库轻量（~9 MiB），45 MiB 的 `NotoSansCJK-Bold.ttc` / `NotoSerifCJK-Bold.ttc` 不保存在 Git 中，仅在 Releases 打包时从 Google 官方 [notofonts/noto-cjk](https://github.com/notofonts/noto-cjk) 自动拉取；直接 `git clone` 时 Windows 会自动回退到系统字体，亦可自行下载放入 `fonts/`。

---

## 核心优化与修复（相对上游）

### 1. 回归原始观影体验 & 稳定解码
- **默认关闭运动估计补帧**：注释 `profile=Tscale-motion`，默认不开启 `interpolation` 补帧，保持默认的 `video-sync=audio` 同步与源片原生帧率，保留电影感并保证最佳音频兼容性；如需插帧可按需在 `mpv.conf` 取消注释对应配置组。
- **稳定优先的 `hwdec=auto-copy-safe`**：在 Windows + `gpu-next` + `d3d11` 组合下保持 `auto-copy-safe`（`d3d11va-copy`），规避零拷贝 `d3d11va` 在部分 N 卡驱动/Win11 下偶发的画面冻屏死锁（mpv #12154），同时开箱兼容 `C` 自动去黑边等 CPU 视频滤镜。
- **更准确、低侵入的色彩与条件配置组**：
  - `[HDR]` 移除会清空用户滤镜的 `vf=""`，恢复符合 BT.2408 标准的默认 `203 nits` 参考白，避免高光过曝（随时可按 `Ctrl+T` 在 100/203 间切换）。
  - `[Deband]` 修正条件为 8-bit SDR（`average-bpp <= 12` 且 `max-luma <= 203`），不再误触 10-bit / HDR 源并与 `[HDR]` 互相覆盖状态。
  - `[SDR-target]` / `[SDR-gamut]` 覆盖 `bt.1886` / `srgb` / `gamma2.2` 等全部 SDR 源。
  - `[SD]` **默认关闭**（不自动劫持 ≤720p 视频覆盖主着色器；手动取消注释启用时已排除超宽幅 1080p 与专辑封面）；`[video-sync]` 仅监测 `audio_speed_correction`，不再因手动倍速误触发；`[motion-sp]` 覆盖 2.39:1 2K 片源且仅在手动开启 `motion` 时生效。

### 2. GLSL 着色器升级与瘦身
- **引入新一代 `CfL_Prediction.glsl` 色度升频**：集成于全部主流着色器预设（替代旧的 `KrigBilateral`），利用亮度平面精准重建 4:2:0 色度边缘，画质更干净、开销更低且完美兼容 D3D11 / Vulkan（`Ctrl+1` 可随时开关）。
- **默认预设升级为 `NNEDI3+` 并新增 `ArtCNN`**：
  - 默认启用 `profile=NNEDI3+`（`CfL_Prediction` + `nnedi3-nns64-win8x4` + `SSimDownscaler`），边缘导向插值自然忠实、无 AI 涂抹与幻觉，兼顾真人影视与动画。
  - 新增 `[ArtCNN]`（`ArtCNN_C4F16`，兼容 D3D11/Vulkan，`Alt+3` 快速切换）与 `[ArtCNN+]`（`ArtCNN_C4F32`，推荐 Vulkan）预设，并将旧 `[ravu-zoom]` 替换为轻量的 `[ravu-lite]`。
- **修正 `SSimDownscaler` 前端缩小核**：按 `SSimDownscaler` 作者推荐将 `[HQ]` 中的 `dscale` 从带振铃的 `lanczos`（`dscale-antiring=0.5`）改为无振铃的 `mitchell`（`dscale-antiring=0`），避免 4K→2K 缩小时先引入振铃再叠加对比度锐化，画面更自然干净且略微省算力。
- **着色器目录清理瘦身**：移除 57 个未引用或体积臃肿的旧变体与文档（如 `ravu-zoom` 8 MiB、`win8x6` 及未使用的 `Anime4K` 变体），`shaders/` 由 101 个文件（17.5 MiB）精简至 47 个文件（4.7 MiB）。

### 3. 彻底修复杜比视界与去黑边缩略图异常
- **杜比视界分流处理（[thumbfast.lua](scripts/thumbfast.lua) & [thumbz.lua](osc-style/ModernGlass/thumbz.lua)）**：
  - **DoVi Profile 7 / 8.1**（`colormatrix == "dolbyvision"` + `colorlevels == "limited"`，带标准 HDR10 基层）：走 GPU 硬解 + `scale` + `overlay-add video_colorspace=true` 快速通道，实时顺滑且色彩准确。
  - **DoVi Profile 5**（IPTPQc2，`colorlevels == "full"`）：自动走 `hwdec=auto-copy` + FFmpeg 轻量 `libplacebo` 滤镜（`apply_dolbyvision=true:tonemapping=hable:upscaler=bilinear:downscaler=bilinear:dithering=none:deband=false:peak_detect=false`）并采用关键帧预览，彻底消除荧光绿/发紫与整 GOP 卡顿；若环境不支持 Vulkan/`libplacebo` 则自动平滑禁用 DoVi P5 缩略图。
- **修复开启去黑边（`C` / `video-crop`）后缩略图黑框无法显示（[thumbfast.lua](scripts/thumbfast.lua)）**：
  - 修复 2.39:1 裁切算出奇数高度（如 `200×83`）时在 4:2:0 格式下 `pad` 位于 `format=bgra` 前导致 FFmpeg `-22` 滤镜崩溃的问题（缩略图尺寸强制偶对齐并将 `format=bgra` 前移至 `pad` 之前）。
  - 修复裁切重建子进程时 Windows 命名管道/临时文件抢占与旧进程退出回调覆盖状态的问题（引入递增世代号隔离）。
  - 同步转发 `video-crop` 到缩略图 `crop` 滤镜，去黑边后缩略图同样精准无黑边。

### 4. 脚本稳定性、安全与启动优化

| 模块 | 修复与优化内容 |
| :--- | :--- |
| **安全与默认项** | [webui.conf](script-opts/webui.conf) 默认 `disable=yes`，避免无鉴权监听 `0.0.0.0:8060` 暴露局域网控制接口；[history_bookmark.conf](script-opts/history_bookmark.conf) 默认关闭避免重复记录与弹窗抢键，并将路径修正为便携的 `~~/files/`；[uosc_danmaku.conf](script-opts/uosc_danmaku.conf) 统一将搜索历史写入 `~~/files/` |
| **轨道选择** | 修复 [trackselect.lua](scripts/trackselect.lua) 命中 `smart_keep` / `watch_later` 后永久清空全局筛选规则以及 `and`/`or` 优先级错误 |
| **广告跳过** | 重写 [sponsorblock_minimal.lua](scripts/sponsorblock_minimal.lua)：移除误匹配本地文件名的宽泛正则、改为带超时的异步 `curl` 防止卡死播放器、修复覆盖原有章节与静音恢复反转 |
| **系统 HDR** | 修复 [hdr-mode.lua](scripts/hdr-mode.lua) 的 `target-contrast` 拼写错误、退出全屏切回 SDR 误等 10 秒超时以及 `time-pos` 空值报错 |
| **文件/剪辑/字幕工具** | 修复 [delete-current-file.lua](scripts/delete-current-file.lua) 中文路径静默删除失败与文件句柄占用；移除 [slicing_copy.lua](scripts/slicing_copy.lua) 在 FFmpeg 7+ 已废弃的 `-async 1` 并异步化+清理临时文件；[sub_export.lua](scripts/sub_export.lua) 与 [mpv-animated.lua](scripts/mpv-animated.lua) 改为直接异步传递参数数组（消除 PowerShell 引号崩溃与界面卡死） |
| **其他脚本与菜单** | 修复 [persist_properties.lua](scripts/persist_properties.lua)、[pip.lua](scripts/pip.lua)、[auto-save-state.lua](scripts/auto-save-state.lua)、[fix-avsync.lua](scripts/fix-avsync.lua)、[sub-assrt.lua](scripts/sub-assrt.lua)、[mpv-torrserver.lua](scripts/mpv-torrserver.lua)、[blacklist-extensions.lua](scripts/blacklist-extensions.lua)、[sub-fonts-dir-auto.lua](scripts/sub-fonts-dir-auto.lua)、[manager.lua](scripts/manager.lua)/[manager.json](manager.json) 以及 [input.conf](input.conf) 多处 `#@state=` 勾选状态与重复键位；替换多处启动期同步 `powershell mkdir` 为轻量创建以加速首次启动 |

---

## 常用快捷键速查

<details>
<summary>点击展开完整常用快捷键表（以 <code>input.conf</code> 与 <code>inputevent_key.conf</code> 为准）</summary>

| 分类 | 快捷键 | 功能 |
| :--- | :--- | :--- |
| **播放与倍速** | `Space` / `鼠标左键` | 单击播放/暂停（空闲时按 `Space` 恢复上次文件）；长按 `Space` 3 倍速，松手恢复；双击左键全屏 |
| | `→` / `←` / `↑` / `↓` | 前进/后退 5 秒 / 60 秒（长按 `→` 渐进加速 `evafast`）；配合 `Shift` 为精确 1 秒 / 80 秒 |
| | `,` / `.` | 上一帧 / 下一帧 |
| | `[` / `]` / `{` / `}` / `BS` | 速度 -0.1 / +0.1 / 半速 / 倍速 / 重置为 1.0 |
| | `PgDn` / `PgUp` | 上一/下一章节（首尾章节或长按切换上/下个文件）；`<` / `>` 直接切换上下个文件 |
| **窗口与界面** | `Enter` / `Esc` | 切换全屏 / 退出全屏与最大化 |
| | `Alt+b` / `Alt+t` / `p` / `b` | 最大化 / 置顶 / 画中画 / 最小化 |
| | `鼠标右键` / `中键` / `Menu` | 原生 GUI 菜单 / OSD 菜单 / uosc 菜单 |
| | `o` / `Ctrl+o` / `Tab` | uosc 文件浏览器 / 原生打开对话框 / OSD 浏览器（长按 `Tab` 开关 UI） |
| | `` ` `` / `N` / `Ctrl+n` | 历史记录菜单 / 书签菜单 / 添加进度书签 |
| | `i` / `I` / `~` | 临时显示统计 / 常驻显示统计 / 打开控制台 |
| **音轨与字幕** | `y` / `m` / `9` / `0` / 滚轮 | 切换音轨 / 静音 / 调节音量 |
| | `j` / `k` / `v` / `Alt+V` | 切换主字幕 / 切换次字幕 / 主字幕显隐 / 次字幕显隐 |
| | `Ctrl+f` / `Ctrl+m` / `Alt+m` / `Alt+f` | 在线下载字幕 / 字幕时间轴同步 / 导出内封字幕 / AI 生成字幕 |
| | `Ctrl+d` / `Ctrl+D` | 开/关弹幕显示 / 打开弹幕综合菜单 |
| **画质与 HDR** | `h` / `Alt+h` / `Ctrl+h` / `Ctrl+T` | 切换 HDR 映射曲线 / 动态峰值 / HDR 直通 / 参考白（100/203 nits） |
| | `D` / `C` / `Alt+i` | 开/关去色带 / 自动去黑边 / 切换帧插值（`no` / `yes` / `motion`） |
| | `Alt+1` ~ `Alt+8` / `Ctrl+1` / `Ctrl+0` | 切换着色器预设（FSRCNNX / ArtCNN / AnimeJaNai / Ani4K / Anime4K / NNEDI3） / 开关 `CfL_Prediction` / 清空着色器 |
| **截屏与导出** | `s` / `S` / `Ctrl+s` / `Ctrl+S` | 同源含字幕截屏 / 同源纯画面截屏 / 窗口实际截屏 / 框选裁切截屏 |
| | `c` / `a` / `Ctrl+C` | 标记剪辑起止并导出片段 / 开关音频 / 清除标记 |
| | `w` / `W` / `Ctrl+w` / `Ctrl+W` | 标记动图开始/结束时间 / 导出动图（含/不含字幕） |

</details>

---

## GitHub Actions 自动构建与发布

仓库内置 [.github/workflows/release.yml](.github/workflows/release.yml)，支持以下两种触发方式：

1. **网页端手动一键打包**：进入仓库 **Actions → Build & Release MPV Bundle → Run workflow**
   - `mpv_source`：`dyphire`（默认，带 LuaSocket 与中文字幕补丁）或 `shinchiro`（上游原版）
   - `arch`：`both`（同时生成 `x86_64` 与 `x86_64-v3`）、`x86_64-v3` 或 `x86_64`
   - `include_ffmpeg`：是否将 `ffmpeg.exe` 一并打入整合包（默认不勾选，勾选约增加 30 MB）
   - `tag_name`：留空自动生成 `mpv_config-YYYY.MM.DD`（同日重跑会自动覆盖更新附件）
2. **推送 Tag 自动发布**：推送 `v*` 或 `mpv_config-*` 标签时自动完成 `luajit` 全量脚本语法检查、依赖拉取、`.7z` 打包、SHA256 生成并发布到 Releases。

---

## 可选外部依赖与进阶调优

### 可选外部工具
如需使用以下扩展功能，请将对应工具加入系统 `PATH` 或直接放入 `mpv.exe` 同目录：
- **视频剪辑 / 动图导出 / 内封字幕导出**：[FFmpeg](https://github.com/BtbN/FFmpeg-Builds/releases)（亦可在手动触发 Actions 时勾选 `include_ffmpeg`）
- **在线视频解析**：[yt-dlp](https://github.com/yt-dlp/yt-dlp/releases)
- **AI 语音生成字幕**：[faster-whisper](https://github.com/Purfview/whisper-standalone-win/releases)
- **磁力链播放**：[TorrServer](https://github.com/YouROK/TorrServer/releases)

### 常见进阶微调
- **画面偶发冻屏排查**：若使用 `d3d11` 仍遇到偶发画面定格（多见于 Win11 DWM / N 卡驱动 / 游戏覆盖层冲突），可尝试在右键菜单关闭 `flip 模式`（或 `mpv.conf` 启用 `d3d11-flip=no`），或切换 `gpu-api=vulkan` + `hwdec=nvdec`，并关闭 NVIDIA App / RTSS 等覆盖层。
- **按需启用 WebUI**：将 `script-opts/webui.conf` 改为 `disable=no`，建议同时配置 `htpasswd_path` 开启访问鉴权。
- **Windows 音频免重采样**：影视音轨多为 48 kHz，建议在 Windows 播放设备属性中将默认格式设为 **24 位 48000 Hz**。
- **N 卡防低载降频**：在 NVIDIA 控制面板「程序设置」中为 `mpv.exe` 单独配置「电源管理模式 = 最高性能优先 / 自适应」，可避免 24fps 低载时显卡频繁降频造成帧耗时抖动。

---

## 致谢与参考

- 上游项目：[dyphire/mpv-config](https://github.com/dyphire/mpv-config)
- 播放器与构建：[mpv](https://github.com/mpv-player/mpv) · [dyphire/mpv-winbuild](https://github.com/dyphire/mpv-winbuild) · [shinchiro/mpv-winbuild-cmake](https://github.com/shinchiro/mpv-winbuild-cmake)
- 核心 UI 与组件：[uosc](https://github.com/tomasklaen/uosc) · [thumbfast](https://github.com/po5/thumbfast) · [uosc_danmaku](https://github.com/Tony15246/uosc_danmaku) · [umpv-go](https://github.com/zhongfly/umpv-go) · [alass](https://github.com/kaegi/alass)
- 配置文档参考：[mpv 官方手册](https://mpv.io/manual/master/) · [hooke007 mpv-lazy 手册](https://hooke007.github.io/mpv-lazy/mpv.html)
