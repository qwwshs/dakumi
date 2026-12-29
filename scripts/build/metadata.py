from datetime import datetime, timezone
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
from PIL import Image


def prepare(root, data, target):
    source = Path("build")
    out = root / "build"
    out.mkdir()
    info = json.loads((source / "info.json").read_text("utf-8"))
    version = info["version"]
    if not re.fullmatch(r"[0-9]+(?:[.][0-9]+){1,3}[a-zA-Z0-9.+-]*", version):
        raise ValueError("请检查 build/info.json 中的版本号")
    main = data / "main.lua"
    text, count = re.subn(r'(_VERSION\s*=\s*)"[^"]+"', rf'\g<1>"{version}"', main.read_text("utf-8"))
    if count != 1:
        raise ValueError("无法定位编辑器版本")
    main.write_text(text, encoding="utf-8")

    sha = os.environ.get("GITHUB_SHA", "local")
    repo = os.getenv("GITHUB_SERVER_URL", "https://github.com") + "/" + os.getenv("GITHUB_REPOSITORY", "qwwshs/dakumi")
    run = os.getenv("GITHUB_RUN_ID")
    url = f"{repo}/actions/runs/{run}" if run else ""
    now = datetime.now(timezone.utc).isoformat(timespec="seconds")
    info.update(target=target, commit=sha, built_at=now, workflow=url)
    (out / "info.json").write_text(json.dumps(info, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    shutil.copy(source / "CHANGELOG.md", out)
    changes = (out / "CHANGELOG.md").read_text("utf-8").strip()
    message = re.sub(r"\[(release|build)\]", "", os.getenv("BUILD_MESSAGE", ""), flags=re.I).strip()
    notes = [info["description"], message, "## 更新日志", changes, info["instructions"]]
    if url:
        notes.append(f"[提交 {sha[:12]}]({repo}/commit/{sha}) · [构建日志]({url})")
    (out / "release.md").write_text("\n\n".join(filter(None, notes)) + "\n", encoding="utf-8")

    icon = source / "icon.ico"
    shutil.copy(icon, out)
    with Image.open(icon, formats=["ICO"]) as image:
        image.convert("RGBA").save(data / "assets/img/icon.png")
    log = [f"{now} Dakumi {version} {target}", f"Git {sha}", message, "已写入版本、更新日志和窗口图标"]
    if target.startswith("windows"):
        exe = root / "Dakumi.exe"
        subprocess.run(["deps/icons/node_modules/rcedit/bin/rcedit-x64.exe", exe, "--set-icon", icon], check=True)
        log.append("已嵌入 Windows EXE 图标")
    if url:
        log.append(url)
    (out / "build.log").write_text("\n".join(log) + "\n", encoding="utf-8")
