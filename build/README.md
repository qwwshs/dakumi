# 发布资料

推送到 `main` 或 `future` 前，在此目录修改发布资料。最后一次提交包含 `[release]` 时，GitHub Actions 构建三个平台。`main` 发布正式版并标记为最新版，`future` 发布预发布版。`[build]` 只打包。

- `info.json` 中的 version 决定发行包内的编辑器版本和发布标题，description 和 instructions 会写入说明。
- `CHANGELOG.md` 填写本次更新，支持 Markdown。发布时会同时保留去掉触发标记的提交消息。
- `icon.ico` 用于 Windows EXE 和三个平台的窗口。建议包含 256 × 256 的图像。

包内的 `build/info.json` 会补充平台、UTC 时间、提交和工作流链接。`build/build.log` 记录打包步骤，完整编译和测试日志通过工作流链接查看。自动生成的字段只写入发行包，避免机器人向源码分支提交。
