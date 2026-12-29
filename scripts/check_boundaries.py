"""静态边界检查：插件 UI 上下文与下层模块的依赖方向。"""
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
failures = []
for path in (ROOT / "plugins").rglob("*.lua"):
    source = path.read_text(encoding="utf-8")
    for line, text in enumerate(source.splitlines(), 1):
        if not text.lstrip().startswith("--") and re.search(r"(?<![\w.])Nui\s*:", text):
            failures.append(f"{path.relative_to(ROOT)}:{line}: 插件必须通过 ctx.ui 调用 UI")

def violates_layer(layer, line):
    code = line.split("--", 1)[0]
    dependency = re.search(r"""(?<![\w.])require\s*\(?\s*['"]src[./](\w+)[./]""", code)
    if dependency:
        target = dependency.group(1)
        if target in {"objects", "rooms"} or (target == "services" and layer != "services"):
            return True
        if layer == "models" and target == "core":
            return True
    return bool(re.search(r"(?<![\w.])(?:sidebar|menu|play)\s*[.:\[]", code))


# 两种模块路径及常见的界面全局访问都必须被拦截。
for sample in ("require 'src/objects/menu'", 'require("src.rooms.sidebar")',
               "menu.chartInfo", "sidebar:to(page)", "play['layout']"):
    assert violates_layer("services", sample), sample
assert violates_layer("utils", "require 'src/services/chartService'")
assert not violates_layer("services", "local x = ctx.menu.data -- play.layout")

for layer in ("models", "utils", "services"):
    for path in (ROOT / "src" / layer).rglob("*.lua"):
        if "moonshine" in path.parts or path.stem in {"bezier", "complex", "dkjson", "easings", "lovefft", "luafft", "nativefs", "serpent", "timer", "yaml"}:
            continue
        for line, text in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            if violates_layer(layer, text):
                failures.append(f"{path.relative_to(ROOT)}:{line}: 下层模块直接依赖上层或界面状态")
for failure in failures:
    print(failure)
print(f"静态边界检查：{len(failures)} 个问题")
sys.exit(bool(failures))
