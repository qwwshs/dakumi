"""只打包应用文件和本次编译的原生模块，不收录本机用户数据和测试工具。"""
import os
from pathlib import Path
import shutil
import zipfile
from metadata import prepare

target = os.environ['TARGET']
win = target.startswith('windows')
mac = target.startswith('macos')
root = Path('stage') / ('Dakumi-' + target)
root.mkdir(parents=True)
data = root / 'game' if win else root
data.mkdir(exist_ok=True)
# 翻译和贝塞尔预设由 nativefs 和 io.open 直接读取。
shutil.copytree('i18n', root/'i18n')
shutil.copy('defaultBezier.txt', root)
for folder in ('assets', 'config', 'plugins', 'src'):
    shutil.copytree(folder, data/folder, ignore=shutil.ignore_patterns('*.dll', '*.so', '*.dylib', '__pycache__'))
for f in ['main.lua', 'isRequire.lua', 'conf.lua', 'hit.ogg']:
    shutil.copy(f, data)
ext = 'dll' if win else 'dylib' if mac else 'so'
bridge = f'src/video/dakumi_video.{ext}'
shutil.copy(bridge, data/bridge)
shutil.copy('nuklear.dll' if win else 'nuklear.so', root)
shutil.copy('LICENSE', root)
shutil.copy('readme/video_export.md', root)
shutil.copy('deps/ui/LICENSE', root/'love-nuklear-LICENSE')
if win:
    runtime = Path('deps/love-11.4-win64')
    for f in runtime.glob('*.dll'):
        shutil.copy(f, root)
    shutil.copy(runtime/'license.txt', root)
    shutil.copy('deps/SDL/LICENSE.txt', root/'SDL-LICENSE.txt')
    shutil.copy(runtime/'love.exe', root/'Dakumi.exe')
    prepare(root, data, target)
    with zipfile.ZipFile(root/'Dakumi.exe', 'a', compression=zipfile.ZIP_DEFLATED) as z:
        for path in data.rglob('*'):
            if path.is_file():
                z.write(path, path.relative_to(data))
    shutil.rmtree(data)
else:
    prepare(root, data, target)
    shutil.copytree('deps/media/source', root/'media-source')
    shutil.copy('scripts/build/media.sh', root/'media-source')
    if mac:
        shutil.copytree('deps/love.app', root/'love.app', symlinks=True)
        binary = './love.app/Contents/MacOS/love'
    else:
        shutil.copytree('deps/squashfs-root', root/'runtime', symlinks=True)
        binary = './runtime/AppRun'
    entry = root / ('Dakumi.command' if mac else 'Dakumi')
    entry.write_text('#!/bin/sh\ncd "$(dirname "$0")" || exit 1\nexec '+binary+' .\n', encoding='utf8')
    entry.chmod(0o755)
Path('dist').mkdir(exist_ok=True)
shutil.make_archive('dist/'+root.name, 'zip' if win else 'gztar', root.parent, root.name)
