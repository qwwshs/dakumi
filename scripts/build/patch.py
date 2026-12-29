"""对锁定的上游源码应用构建补丁。上游实现变化时显式报错。"""
from pathlib import Path
import sys


def replace(path, before, after):
    text = path.read_text(encoding="utf-8")
    if text.count(before) != 1:
        raise RuntimeError(f"unexpected upstream source: {path}: {before}")
    path.write_text(text.replace(before, after), encoding="utf-8")


def nuklear(root):
    source = root / "src/nuklear_love.c"
    replace(source, "#define NK_IMPLEMENTATION",
            "#define NK_INPUT_MAX 4096\n#define NK_IMPLEMENTATION")
    replace(source, """\tnk_utf_decode(text, &rune, strlen(text));
\tnk_input_unicode(ctx, rune);""", """\t/* Dakumi: an IME commit can contain multiple UTF-8 characters. */
\tint remaining = (int)strlen(text);
\twhile (remaining > 0) {
\t\tint n = nk_utf_decode(text, &rune, remaining);
\t\tif (n <= 0) break;
\t\tnk_input_unicode(ctx, rune);
\t\ttext += n;
\t\tremaining -= n;
\t}""")


def sdl(root):
    source = root / "src/video/windows/SDL_windowskeyboard.c"
    replace(source, "SDL_GetHintBoolean(SDL_HINT_IME_SHOW_UI, SDL_FALSE)",
            "SDL_GetHintBoolean(SDL_HINT_IME_SHOW_UI, SDL_TRUE)")
    # 系统绘制候选框，SDL 继续分发编辑和提交事件。
    replace(source, """        case IMN_CHANGECANDIDATE:
            if (videodata->ime_uiless)""", """        case IMN_CHANGECANDIDATE:
            if (WIN_ShouldShowNativeUI() || videodata->ime_uiless)""")
    replace(source, """        case IMN_CLOSECANDIDATE:
            trap = SDL_TRUE;""", """        case IMN_CLOSECANDIDATE:
            if (WIN_ShouldShowNativeUI()) break;
            trap = SDL_TRUE;""")


if __name__ == "__main__":
    {"nuklear": nuklear, "sdl": sdl}[sys.argv[1]](Path(sys.argv[2]))
