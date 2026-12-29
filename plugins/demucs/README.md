# 分离声部

想跟着鼓点写谱，偏偏副歌一进来就听不清鼓了？试试先把鼓单独放出来，写完再听一遍整首歌。Dakumi 自带的 Demucs 插件可以把音乐分成人声、鼓、贝斯和其他四个声部，任意组合试听。

## 先听鼓，再把贝斯加回来

1. 打开谱面，在右侧「检查器 → 扩展工具」点「分离声部」。进入页面后再点一次「分离声部」，等待后台任务完成。
2. 只勾选「鼓」。在设置中打开波形图和[声纹图](../../readme/spectrogram_manual.md)，分析方式选「鼓点起止」。把顶部「速度」调到 `0.5`，听清楚每一下从哪里开始。
3. 保持「鼓」的勾选，再勾选「贝斯」。等混合完成，就能同时听见两个声部。播放位置、暂停状态、倍速、音量和效果都保留，波形和声纹也会跟着换。
4. **取消全部勾选**，立即恢复原音频。把速度调回 `1`，再听听写好的节奏和整首歌合不合拍。

这只会改变本次试听，原音频文件保持原样。切歌会取消旧任务，卸载插件也会恢复原音频。重新打开后要再选一次想听的声部。

## 第一次用要等多久？

第一次需要联网下载独立环境、模型和依赖，之后可以复用。自动安装支持 64 位 Windows，使用 Python 3.11.9、PyTorch 2.5.1 CPU、Demucs 4.0.1 和 htdemucs。无需系统 Python、管理员权限或 FFmpeg，也不会修改系统 PATH。

整首歌用 CPU 分离可能需要一些时间，具体取决于电脑和歌曲长度。安装、分离和混合都在后台进行。网络中断可以点「分离声部」重试。想中止，在侧栏取消任务。遇到错误时，点「打开任务目录 / 日志」查看 `process.log`。

## 文件放在哪里？

文件保存在 LÖVE 保存目录的 `demucs/` 下。`python-3.11.9/` 和 `models/` 分别是独立运行环境和模型缓存。`jobs/` 里是每次任务的输入快照、声部、混合和日志。任务目录会保留，关闭编辑器后可以清理不需要的任务文件。

分离音频保留原来的采样率、通道数和长度。多声部相加的峰值超过 1 时，混合结果会整体缩放至峰值 0.99，避免削波。

实现边界：`init.lua` 管理界面与任务；`worker.lua` 导出 PCM 并执行后台工作；`process.lua` 用 Windows Job Object 隐藏进程并取消整棵进程树；`bootstrap.ps1` 准备环境；`runner.py` 使用 Demucs 推理及混合。核心音频服务只提供通用可恢复替换 API，不依赖 Demucs 或侧栏。

参考：[Demucs 官方项目](https://github.com/facebookresearch/demucs)、[Windows 安装说明](https://github.com/facebookresearch/demucs/blob/main/docs/windows.md)。

验证：`python scripts/run_tests.py` 覆盖任务隔离、取消、界面多选和音频状态；`--integration --ui --love <love.exe>` 覆盖真实音频与启动链。Python 混合回归使用安装后的 `python.exe tests/demucs_runner.py`；真实模型烟雾测试见该文件的 `--separate` 参数说明。

端到端线程验证：设置 `DAKUMI_DEMUCS_RUNTIME` 为已准备好 `bootstrap.ps1`、`runner.py`、Python 环境的绝对目录后运行 `love tests/demucs_worker_love`。未设置时使用不联网的进程替身，验证线程和中文路径。真实分离验证可设置 `TORCH_HOME` 指向已有模型缓存，再运行 `python.exe tests/demucs_runner.py --separate`。
