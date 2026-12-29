# 导出谱面视频

在 Windows、macOS 或 Linux 编辑器的左上角选择「文件 → 渲染」。输入宽度、高度和帧率，点击编码器名称切换，按需勾选「混入打击音」，然后点击「开始渲染」。

- 默认输出 1920 × 1080、60 FPS 的 H.264 / AAC MP4。宽高分别支持 64 到 8192 的偶数，帧率支持 1 到 240，包括 29.97 等小数。画面等比居中，空白区域补黑。实际可用尺寸受显卡和编码器限制。
- x264 使用 CPU。Windows 支持 NVIDIA NVENC、AMD AMF 和 Intel QSV，Linux 支持 NVIDIA NVENC，macOS 支持 VideoToolbox。硬件编码需要对应的设备和驱动。硬件编码初始化失败时可切换到 x264，具体原因见任务目录的 error.txt。
- 开始时记录谱面快照，包含未保存的修改。可以继续编辑或切换谱面。准备期间请保留原音乐和背景文件。使用原曲和谱面偏移，打击音使用内置音效及设置中的打击音量。
- 同一编辑器一次运行一项任务。关闭弹窗不会中断渲染。再次选择「文件 → 渲染」可查看进度、取消任务，或打开视频与日志目录。关闭编辑器会取消未完成的任务。
- 成片与 Takana 导出共用编辑器工作目录下的 users/export/，视频路径为 users/export/video/任务编号/video.mp4。源码运行时无需向 LÖVE 安装目录写入文件。

编辑器直接启动独立的 LÖVE 进程。LÖVE 绘制画布并解码原曲，独立编码线程通过 LuaJIT FFI 调用 C 模块混音、转换像素格式和编码。两个线程共享图像数据，最多同时保留两帧。渲染和下载全程无需命令行、PowerShell 或 ffmpeg.exe。

Windows 首次使用优先查找缓存和 PATH 中兼容的 FFmpeg 共享库（avcodec 63、avformat 63、avutil 61、swscale 10、swresample 7）。若没有，则通过 Windows 网络接口从 GyanD 的 GitHub 发布页下载 FFmpeg 9.1 Windows x64 共享版，校验 SHA-256 后由 LÖVE 解压所需的五个 DLL 至保存目录的 video/ffmpeg-9.1。只有 ffmpeg.exe 的安装也需要补齐共享库。

## GitHub Actions 桌面包

推送到 `main` 或 `future` 时，最后一条提交消息决定是否构建桌面包。标记不区分大小写。

- `[release] 修复视频导出` 构建三个平台并在全部通过后发布 [GitHub 发行版](https://github.com/qwwshs/dakumi/releases)。`main` 发布正式版并标记为最新版，`future` 发布预发布版。标签为分支名加连字符和提交哈希前 12 位。说明包含版本描述、提交消息、`build/CHANGELOG.md` 和运行说明。重复运行不会覆盖已发布版本。
- `[build] 测试视频导出` 只生成 Actions 产物。普通提交只运行检查与回归。面向这两个分支 的拉取请求和手动构建不发布。

从 Releases 下载平台压缩包，或在 Actions → Dakumi desktop 选择对应提交，从 Artifacts 下载平台包，解压到可写目录。Windows x64 运行 Dakumi.exe，Linux x64 运行 Dakumi，Intel Mac 和 Apple 芯片 Mac 均下载 Dakumi-macos-universal，解压后打开 Dakumi.command。请保留整个文件夹。macOS 包未经开发者 ID 签名和公证。

macOS 和 Linux 随包提供静态链接 FFmpeg 和 x264 的编码模块，无需安装系统 FFmpeg。media-source 目录包含对应的上游源码、许可证及构建脚本，桥接代码在 src/video/encoder.c。Windows 从 SDL 2.0.20 源码构建启用系统输入法候选窗的 SDL2.dll。各平台均从 qwwshs/love-nuklear 的锁定提交和子模块构建，支持一次提交多个中文字符。

构建配置在 .github/workflows/desktop.yml，依赖版本和补丁见 scripts/build/。macOS 使用 Intel 构建机编译并合并 x86_64 和 arm64 模块。自动化检查压缩包内两种架构，在 Intel 上运行渲染测试。Apple 芯片原生运行、中文候选窗位置及硬件编码仍需在相应设备上验证。
