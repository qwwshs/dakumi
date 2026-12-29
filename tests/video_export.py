"""Windows 后台渲染回归。使用静音和单个音符，独立临时编辑器目录。"""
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
    app = Path(tmp)
    (app / 'users/log').mkdir(parents=True)
    (app / 'users/export').mkdir()
    for name in ['src', 'assets', 'config', 'i18n']:
        shutil.copytree(ROOT / name, app / name)
    for name in ['main.lua', 'conf.lua', 'isRequire.lua', 'nuklear.dll', 'defaultBezier.txt']:
        shutil.copy(ROOT / name, app)
    with (app / 'main.lua').open('a', encoding='utf8') as main:
        main.write('\n' + HARNESS)
    subprocess.run(['ffmpeg', '-v', 'error', '-f', 'lavfi', '-i', 'anullsrc', '-t', '2', 'silent.wav'],
                   cwd=app, check=True)
    # 使用系统 LÖVE，验证输出与 users/chart 同根，不依赖运行库安装目录的写权限。
    result = subprocess.run(['love', '.'], cwd=app, timeout=45)
    if (app / 'fail.txt').exists():
        raise RuntimeError((app / 'fail.txt').read_text('utf8'))
    result.check_returncode()
    video = Path((app / 'result.txt').read_text('utf8')) / 'video.mp4'
    assert video.parents[1] == app/'users/export/video'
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
