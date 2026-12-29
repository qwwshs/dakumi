"""桌面后台渲染回归。使用静音和单个音符，独立临时编辑器目录。"""
import os
import sys
import wave
import zipfile
import json
import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
HARNESS = """
if not os.getenv('DAKUMI_VIDEO_JOB') then
    function love.run()
        return function()
            local ok,err=xpcall(function()
                if os.getenv('DAKUMI_IME_TEST') then
                    local model={value=''}
                    for n=1,3 do
                        if n==3 then Nui:textinput('中文输入法测试') end
                        Nui:frameBegin()
                        if Nui:windowBegin('ime',0,0,300,150) then
                            Nui:layoutRow('dynamic',30,1)
                            if n==2 then Nui:editFocus() end
                            Nui:edit('field',model)
                        end
                        Nui:windowEnd()
                        Nui:frameEnd()
                        Nui:draw()
                    end
                    assert(model.value=='中文输入法测试','IME commit: '..model.value)
                end
                assert(i18n:get_languages_number()>0, '缺少语言包')
                assert(next(fEvent.bezier), '缺少贝塞尔预设')
                if love.filesystem.isFused() then assert(nativefs.mount(PATH.base)) end
                local export=require 'src.video.export'
                local panel=require 'src.video.panel'
                panel.show()
                assert(panel.open)
                Nui:frameBegin()
                surface.reset()
                controls:begin('edit')
                require('src.objects.editTool.toolbar').update(editTool)
                panel.update()
                controls:finish()
                Nui:frameEnd()
                surface.render()
                assert(edit:inputBeforeUI('keypressed','escape') and not panel.open)
                ChartService:setChart({offset=100,track={['1']={start_x=50,start_w=20}},
                    note={{type='note',track=1,beat={1,0,1},fake=0}}})
                assert(ChartService:load())
                assert(AudioService:load('silent.wav',{decode=false}))
                settings.hit_volume=80
                export.start(321,180,30,'libx264',true)
                assert(not export.running())
                export.start(320,180,30,'libx264',false)
                assert(export.running(),export.status)
                export.cancel()
                while export.running() do
                    love.timer.sleep(.1)
                    export.update(.1)
                end
                assert(export.status=='已取消')
                export.start(320,180,30,'libx264',true)
                assert(export.running(),export.status)
                ChartService:setChart({})
                while export.running() do
                    love.timer.sleep(.1)
                    export.update(.1)
                end
                assert(export.status:find('video.mp4'),export.status..' '..export.directory)
                local file=assert(io.open('result.txt','w'))
                file:write(export.directory)
                file:close()
            end,debug.traceback)
            if not ok then
                local f=io.open('fail.txt','w')
                f:write(tostring(err))
                f:close()
            end
            return ok and 0 or 1
        end
    end
end
"""
with tempfile.TemporaryDirectory(prefix='dakumi video ') as tmp:
    app = Path(tmp)/'editor'
    staged = os.getenv('DAKUMI_STAGE')
    fused = staged and sys.platform == 'win32'
    if staged:
        shutil.copytree(staged, app, symlinks=True)
    else:
        for name in ['src', 'assets', 'config', 'i18n']:
            shutil.copytree(ROOT / name, app / name)
        module = 'nuklear.dll' if sys.platform=='win32' else 'nuklear.so'
        for name in ['main.lua', 'conf.lua', 'isRequire.lua', module, 'defaultBezier.txt']:
            shutil.copy(ROOT / name, app)
    (app / 'users/log').mkdir(parents=True)
    (app / 'users/export').mkdir()
    if fused:
        with zipfile.ZipFile(app/'Dakumi.exe') as z:
            z.extract('main.lua', app)
    editor=(app/'main.lua').read_text('utf8')
    (app/'main.lua').write_text('''
local function report(msg)
    local f=io.open('fail.txt','w')
    if f then f:write(debug.traceback(tostring(msg))); f:close() end
    return function() return 1 end
end
love.errorhandler=report
''' + editor + '''
love.errorhandler=report
''' + HARNESS, encoding='utf8')
    with wave.open(str(app/'silent.wav'), 'wb') as wav:
        wav.setparams((2, 2, 44100, 0, 'NONE', ''))
        wav.writeframes(bytes(2 * 44100 * 4))
    # 只在临时副本注入测试入口，发行包保留原始代码。从其他工作目录验证启动路径。
    if fused:
        runtime = Path(os.environ['LOVE_BIN']).parent
        for dll in runtime.glob('*.dll'):
            if not (app/dll.name).exists():
                shutil.copy(dll, app)
        binary = app/'Dakumi.exe'
        binary.rename(app/'original.exe')
        shutil.copy(runtime/'love.exe', binary)
        with zipfile.ZipFile(app/'original.exe') as src, zipfile.ZipFile(binary, 'a') as dst:
            for item in src.infolist():
                data = (app/'main.lua').read_bytes() if item.filename=='main.lua' else src.read(item)
                dst.writestr(item, data)
        (app/'main.lua').unlink()
        command = [binary]
    elif staged:
        command = [app/('Dakumi.command' if sys.platform=='darwin' else 'Dakumi')]
    else:
        command = [os.environ.get('LOVE_BIN','love'), '.']
    result = subprocess.run(command, cwd=tmp if staged else app, timeout=120)
    if result.returncode:
        for path in (app/'users/export/video').rglob('error.txt'):
            print(path.read_text('utf8'), flush=True)
    if (app / 'fail.txt').exists():
        raise RuntimeError((app / 'fail.txt').read_text('utf8'))
    result.check_returncode()
    video = Path((app / 'result.txt').read_text('utf8')) / 'video.mp4'
    assert video.resolve().parents[1] == app.resolve()/'users/export/video'
    if sys.platform == 'darwin':
        # Intel 和 Apple 芯片测试机使用相同的解码库，避免依赖 Homebrew。
        import av
        with av.open(str(video)) as media:
            assert [st.codec_context.name for st in media.streams] == ['h264', 'aac']
            assert media.streams.video[0].frames == 63
            mono = av.AudioResampler(format='s16', layout='mono', rate=8000)
            samples = b''.join(bytes(f.planes[0])[:f.samples*2]
                               for frame in media.decode(audio=0) for f in mono.resample(frame))
    else:
        streams = json.loads(subprocess.check_output(['ffprobe', '-v', 'error', '-show_streams',
                                                     '-of', 'json', video]))['streams']
        assert [s['codec_name'] for s in streams] == ['h264', 'aac']
        assert int(streams[0]['nb_frames']) == 63
        samples = subprocess.check_output(['ffmpeg', '-v', 'error', '-i', video, '-ac', '1',
                                          '-ar', '8000', '-f', 's16le', '-'])
    import array
    pcm = array.array('h', samples)
    assert max(map(abs, pcm[:3400])) < 50
    assert max(map(abs, pcm[4000:4800])) > 500
    print('PASS', video)
