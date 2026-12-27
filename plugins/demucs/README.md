# Demucs 声部分离

进入编辑器，在侧栏首页点击「分离声部」，进入页面后点击「分离声部」开始。首次使用自动下载独立 Python 3.11.9、PyTorch 2.5.1 CPU、Demucs 4.0.1 和 htdemucs 模型。当前自动环境支持 Windows 64 位，不需要系统 Python、管理员权限或 FFmpeg，不修改系统 PATH。

分离完成后，可多选人声、鼓、贝斯、其他。勾选后后台合成播放；取消全部勾选立即恢复原音频。播放位置、暂停状态、倍速、音量和效果保留，波形/声纹跟随当前播放数据。混合峰值超过 1 时整体缩放至 0.99，避免削波。分离音频保持原始采样率、通道数和长度。

分离、混合和首次安装都在后台运行。侧栏可取消任务、打开任务目录查看 `process.log`。网络失败可重新点击分离重试。切换歌曲会取消旧任务，旧结果不会替换新歌。插件卸载恢复原音频。结果仅用于当前会话试听，不修改谱面的音频文件，也不保存勾选状态。

文件位于 LÖVE 保存目录的 `demucs/`：`python-3.11.9/` 为独立环境，`models/` 为模型缓存，`jobs/` 为输入快照、声部、混合及日志。环境与模型可复用；任务目录会保留，可通过「打开任务目录 / 日志」访问，关闭编辑器后可删除不需要的任务文件。首次下载和安装需要网络及磁盘空间；CPU 分离整曲可能耗时较长。

实现边界：`init.lua` 管理界面与任务；`worker.lua` 导出 PCM 并执行后台工作；`process.lua` 用 Windows Job Object 隐藏进程并取消整棵进程树；`bootstrap.ps1` 准备环境；`runner.py` 使用 Demucs 推理及混合。核心音频服务只提供通用可恢复替换 API，不依赖 Demucs 或侧栏。

参考：[Demucs 官方项目](https://github.com/facebookresearch/demucs)、[Windows 安装说明](https://github.com/facebookresearch/demucs/blob/main/docs/windows.md)。

验证：`python scripts/run_tests.py` 覆盖任务隔离、取消、界面多选和音频状态；`--integration --ui --love <love.exe>` 覆盖真实音频与启动链。Python 混合回归使用安装后的 `python.exe tests/demucs_runner.py`；真实模型烟雾测试见该文件的 `--separate` 参数说明。

端到端线程验证：设置 `DAKUMI_DEMUCS_RUNTIME` 为已准备好 `bootstrap.ps1`、`runner.py`、Python 环境的绝对目录后运行 `love tests/demucs_worker_love`。未设置时使用不联网的进程替身，验证线程和中文路径。真实分离验证可设置 `TORCH_HOME` 指向已有模型缓存，再运行 `python.exe tests/demucs_runner.py --separate`。
