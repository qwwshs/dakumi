"""Dakumi Editor 补充检查。仅在可信的 aifix 源码上运行。
需要 Windows、Git、Python 3 和带有 lovec.exe 的 LÖVE 11.4。
用 --root 指定工程目录。退出码 0 为通过，1 为发现问题，2 为检查环境异常。
"""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


# 复用 tests/editor_input_love 的启动和文件模拟。只在临时副本中组装测试入口。
def run(root, love):
    listed = subprocess.check_output(["git", "ls-files", "-z"], cwd=root).decode("utf-8")
    base = Path(tempfile.gettempdir()).resolve()
    with tempfile.TemporaryDirectory(prefix="dakumi-review-", dir=base) as tmp:
        folder = Path(tmp).resolve()
        if folder.parent != base:
            raise RuntimeError("临时目录异常")
        for path in listed.split("\0"):
            if not path or path.startswith((".", "users/", "readme/")):
                continue
            src = (root / path).resolve()
            dest = (folder / path).resolve()
            if root not in src.parents or folder not in dest.parents or not src.is_file():
                continue
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(src, dest)
        (folder / ".zcode").mkdir()
        case = folder / "tests" / "editor_input_love"
        entry = case / "main.lua"
        start, marker, _ = entry.read_text(encoding="utf-8").partition("local function point(x, y)")
        if not marker or "love.run = run" not in start or "nativefs.write = function" not in start:
            raise RuntimeError("项目测试入口已变化，请核对 tests/editor_input_love/main.lua")
        start = start.replace("love.run = run", "love.run = run\nlocal appError=love.errorhandler", 1)
        entry.write_text(start + "\n" + CHECKS, encoding="utf-8")
        result = subprocess.run([str(love), str(case)], cwd=folder, timeout=45,
                                env=dict(os.environ, ALSOFT_DRIVERS="null"), stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, text=True, encoding="utf-8", errors="replace")
        if result.returncode:
            raise RuntimeError(f"LÖVE exit {result.returncode:#x}\n{result.stdout[-3000:]}")
        rows = {}
        for line in result.stdout.splitlines():
            if line.startswith("REVIEW "):
                name, *data = line[7:].split("\t")
                rows[name] = data
        return rows


CHECKS = r"""
-- 从项目的独立 UI 测试入口加载，所有用户目录访问均替换为内存模拟。
local appQuit = love.quit
love.quit=function() end
local C, A=ChartService, AudioService
local Coord = require 'src.services.coordinateService'
local Wave = require 'src.objects.play.demoInEdit'
local function b(v) return {v,0,1} end
local function reset(chart)
    sidebar:to('nil')
    C:setChart(chart or {})
    assert(C:load())
    A:seek(0,{pause=true})
    denom.scale=1
    denom.denom=4
end
local function inspect()
    reset({note={{type='note',track=1,beat=b(2)},{type='note',track=2,beat=b(4)}}})
    sidebar:to('note',2)
    mouse.x,mouse.y=play.layout.edit.x+10,Coord:toY(1)
    love.keypressed('lalt','lalt',false)
    love.keypressed('z','z',false)
    love.keyreleased('z','z')
    love.keyreleased('lalt','lalt')
    print('REVIEW AltZ',C:getNote(1):getTrack(),C:getNote(1):getBeatValue(),C:getNote(2):getTrack(),C:getNote(2):getBeatValue(),#redo.revoke)
    reset({note={{type='hold',track=2,beat=b(1),beat2=b(2)}}})
    sidebar:to('note',1)
    mouse.y=Coord:toY(3)
    input:runAction('dragHead',function() edit:keypressed('z') end)
    print('REVIEW Hold',C:getNote(1):getBeatValue(),C:getNote(1):getBeat2Value())
    reset({event={{type='x',track=1,beat=b(1),beat2=b(5),from=10,to=10},{type='x',track=1,beat=b(2),beat2=b(4),from=20,to=20}}})
    sidebar:to('event',1)
    track:to('track',1)
    local direct = require 'src.objects.play.directEventEditing'
    local held=love.mouse.isDown
    direct.open=true
    mouse.x,mouse.y=fTrack:to_play_track_x(10),Coord:toY(1)
    direct:mousepressed(mouse.x,mouse.y,1)
    assert(direct.catch_point=='head',tostring(direct.catch_point))
    mouse.y=Coord:toY(3)
    love.mouse.isDown=function(i) return i==1 end
    direct:update()
    love.mouse.isDown=held
    direct:mousereleased(mouse.x,mouse.y,1)
    direct.open=false
    sidebar:to('nil')
    print('REVIEW Direct',C:getTrackEvent(1,'x',1):getBeatValue(),C:getTrackEvent(1,'x',2):getBeatValue(),fEvent:get(1,3.5))
    C:sortEvents()
    print('REVIEW AfterSort',C:getTrackEvent(1,'x',1):getBeatValue(),C:getTrackEvent(1,'x',2):getBeatValue(),fEvent:get(1,3.5))
    reset()
    sidebar:to('chart info')
    local profile=sidebar:getGroup('chart info')
    profile.bpmList={}
    profile:save()
    local waveOk,waveErr=pcall(Wave.drawSample,Wave,100,1)
    print('REVIEW EmptyBPM',C:getBpmCount(),settings.wavfrom,waveOk,waveErr)
    reset()
    -- 用合成脉冲比较波形绘制的行号。
    local oldRect=love.graphics.rectangle
    local oldData=A:getSoundData()
    local function audio(mono)
        local data=love.sound.newSoundData(24000,8000,16,mono and 1 or 2)
        for i=2000,2080 do data:setSample(i,mono and 1 or 2,0.75) end
        A:setSoundData(data)
    end
    local function drawRows()
        local rows={}
        love.graphics.rectangle=function(_,x,y,w,h) rows[#rows+1]=y end
        Wave:drawSample(100,1)
        love.graphics.rectangle=oldRect
        return #rows,rows[1],rows[#rows]
    end
    audio(false)
    print('REVIEW RightChannel',drawRows())
    audio(true)
    print('REVIEW BPM120',drawRows())
    C:setBpmList({{bpm=240,beat=b(0)}})
    print('REVIEW BPM240',drawRows())
    audio(true)
    print('REVIEW BPM240Reload',drawRows())
    A:setSoundData(oldData)
    reset()
    local recorder=require 'src.utils.chartRecorder'
    reset({event={{type='x',track=1,beat=b(1),beat2=b(2),from=10,to=10}}})
    sidebar:to('event',1)
    mouse.x,mouse.y=play.layout.edit.x+10,Coord:toY(3)
    love.keypressed('q','q',false)
    love.keyreleased('q','q')
    print('REVIEW EventQ',sidebar.displayed_content,C:getNoteCount(),recorder.hasTxn(),#redo.revoke,redo:undo(),C:getNoteCount())
    reset({note={{track=1,beat=b(2),type='note'}}})
    local noteCopy=C:getNote(1):toTable()
    noteCopy.beat[1]=7
    assert(C:getNote(1):getBeatValue()==2)
    C:setOffset(25)
    local I=require 'src.services.importService'
    local new={event={{track=1,beat=b(0),beat2=b(2),type='unknown'}},note={},bpm_list={{bpm=120,beat=b(0)}}}
    local valid=I:isDakumiChart(new)
    local ok,reason=I:apply({chart=new})
    print('REVIEW BadImport',valid,ok,C:getOffset(),C:getNoteCount(),#redo.revoke,reason)
    reset()
    local groupOK=pcall(function()
        C:change('batch',function()
            C:setOffset(55)
            assert(C:putEventGroup('group',{event={}}))
            error('simulated')
        end)
    end)
    print('REVIEW FailedGroup',groupOK,C:getOffset(),C:getEventGroup('group')~=nil,#redo.revoke)
    reset({event={{type='x',track=1,beat=b(1),beat2=b(2),from=10,to=10}}})
    local e=C:getEvent(1)
    e:setTrack(2)
    print('REVIEW Track',e:getTrack(),C:getTrackEventCount(1,'x'),C:getTrackEventCount(2,'x'))
    e:setType('w')
    assert(C:getTrackEventCount(2,'x')==0 and C:getTrackEventCount(2,'w')==1)
    C:delete(e)
    assert(C:getTrackEventCount(2,'w')==0)
    print('REVIEW TrackDeleted',C:getEventCount(),C:getTrackEventCount(1,'x'))
    reset({event={{type='x',track=1,beat=b(1),beat2=b(2),from=10,to=10}}})
    local snap=C:getEvent(1):toTable()
    snap.beat[1]=7
    snap.trans.type='custom'
    print('REVIEW Alias',C:getEvent(1):getBeatValue(),C:getEvent(1):getTransType(),#redo.revoke)
    reset()
    local Note=require 'src.models.Note'
    C:change('temporary note',function()
        local n=Note.new({type='note',track=1,beat=b(1)})
        C:add(n)
        n:setFake(1)
        C:delete(n)
    end)
    print('REVIEW Noop',C:getNoteCount(),#redo.revoke,redo:undo(),C:getNoteCount())
    local function pos(i,bpm) return {beat=b(i),bpm=bpm,linear_ramp=0} end
    local source={bpm_list={pos(0,60)},note={{type='note',track=1,beat=b(1),time_offset=600},{type='note',track=2,beat=b(2)}}}
    reset(source)
    pcall(function() C:change('rollback',function() C:setBpmList({pos(0,180)}); error('simulated') end) end)
    print('REVIEW BpmRollback',C:getBpm(1).bpm,C:getNote(1):getBeatValue(),C:getNote(2):getBeatValue())
    reset(source)
    C:change('order',function()
        C:setBpmList({pos(0,60),pos(6,180),pos(1,180)})
        C:sortBpmList()
    end)
    print('REVIEW BpmOrder',C:getNote(1):getBeatValue(),C:getNote(2):getBeatValue())
    reset()
    local presets=fEvent.bezier
    fEvent.bezier={}
    local placeOk,placeErr=pcall(fEvent.place,fEvent,'x',Coord:toY(1),1)
    fEvent.bezier=presets
    fEvent:cleanUp()
    print('REVIEW NoPresets',placeOk,placeErr)
    local saveButton = editTool:getObject('save')
    local saved=C.save
    local messages={}
    local origMessage=messageBox.add
    messageBox.add=function(_,m) messages[#messages+1]=m end
    C.save=function() return true end
    demo.open=false
    settings.auto_save=1
    saveButton.time=elapsed_time-61
    saveButton:update(0)
    print('REVIEW AutoSave',#messages,table.concat(messages,','))
    C.save=saved
    messageBox.add=origMessage
    -- 模拟读写失败，仅记录目标路径和内容。
    local writes={}
    local originalRead=nativefs.read
    nativefs.read=function(path,...)
        if path=='old.json' then return '{"preference":{"motion_mode":"malody"}}' end
        if path=='unreadable.json' then return nil,'read failed' end
        return originalRead(path,...)
    end
    nativefs.write=function(path,data) writes[#writes+1]={path=path,data=data};return true end
    room:load('menu')
    menu.chartInfo.chart_name={{path='old.json',file='old.json'}}
    menu:selectChart(1)
    print('REVIEW Malody',C:getPreferenceField('motion_mode'),C:getPreferenceField('jump_unit'))
    C:setChart({preference={motion_mode='malody'}})
    print('REVIEW MalodyDirect',C:getPreferenceField('jump_unit'))
    C:setChart({preference={motion_mode='malody',jump_unit='beat'}})
    assert(C:getPreferenceField('jump_unit')=='beat')
    menu.chartInfo.chart_name={{path='unreadable.json',file='unreadable.json'}}
    menu:selectChart(1)
    local original=love.system.openURL
    love.system.openURL=function() return true end
    local oldGraphics=love.graphics
    love.graphics=nil
    local handleOk,why=pcall(appError,'simulated')
    love.graphics=oldGraphics
    love.system.openURL=original
    local matched, recovered = 0, nil
    for _, item in ipairs(writes) do
        if item.path == 'unreadable.json' then
            matched = matched + 1
            recovered = dkjson.decode(item.data)
        end
    end
    print('REVIEW OnError',room.__type,menu.chartInfo.chart_name[1].is_true_chart,matched,#writes,recovered and #recovered.note,handleOk,why)
    room:load('edit')
    C:bindPath('active.json')
    local attempts=0
    nativefs.write=function(path) assert(path=='active.json'); attempts=attempts+1;return false,'disk error' end
    love.window.showMessageBox=function() return 2 end
    local cancel=appQuit()
    print('REVIEW Quit',attempts,cancel,A:getSource())
end
function love.update()
    local ok,reason=xpcall(inspect,debug.traceback)
    if not ok then print('REVIEW ERROR',reason) end
    love.event.quit(ok and 0 or 1)
    love.update=function() end
end
function love.draw() end

"""


def evaluate(r):
    # 检查完整行为并保留原始输出，方便定位修复后的差异。
    a, z = r["AltZ"], r["EventQ"]
    first, second = r["BpmOrder"], r["BpmRollback"]
    drag, ordered = r["Direct"], r["AfterSort"]
    return [
        ("A01", "读取失败后异常处理应保护原文件", r["OnError"][2:4] == ["0","0"] and r["OnError"][5] == "true", "OnError"),
        ("A02", "跨音符向前移动应保留未选音符", a[:4] == ["2", "1", "1", "2"], "AltZ"),
        ("A03", "事件页放置音符后可直接撤销", z[1:] == ["1","false","1","true","0"], "EventQ"),
        ("A04", "拒绝空 BPM 或补默认值，波形仍能绘制", int(r["EmptyBPM"][0]) > 0 and r["EmptyBPM"][2] == "true", "EmptyBPM"),
        ("A05", "无效事件导入失败后保留原谱和历史", r["BadImport"][:5] == ["false","false","25","1","1"], "BadImport"),
        ("A06", "选择保存后失败应取消退出并保留音源", r["Quit"][0] == "1" and r["Quit"][1] == "true" and r["Quit"][2] != "nil", "Quit"),
        ("A07", "Hold 起点必须早于尾部", float(r["Hold"][0]) < float(r["Hold"][1]), "Hold"),
        ("A08", "拖动后轨道顺序与取值正确", drag == ordered and drag[:2] == ["2","3"], "Direct AfterSort"),
        ("A09", "换轨和删除后两条轨道索引同步", r["Track"] == ["2","0","1"] and r["TrackDeleted"] == ["0","0"], "Track TrackDeleted"),
        ("A10", "旧 Malody 谱从曲库打开仍使用毫秒", r["Malody"][1] == r["MalodyDirect"][0] == "ms", "Malody MalodyDirect"),
        ("A11", "外层事务失败时回滚组定义和历史", r["FailedGroup"] == ["false","0","false","0"], "FailedGroup"),
        ("A12", "同一事务内新增修改再删除不留历史", r["Noop"] == ["0","0","false","0"], "Noop"),
        ("A13", "BPM 变更失败后恢复按实际拍排序", second[0] == "60" and float(second[1]) <= float(second[2]), "BpmRollback"),
        ("A14", "BPM 行顺序变更时先排序再计算偏移", float(first[0]) <= float(first[1]), "BpmOrder"),
        ("A15", "修改导出表不影响原事件", r["Alias"] == ["1","bezier","0"], "Alias"),
        ("A16", "BPM 数目不变时也更新波形", r["BPM240"] == r["BPM240Reload"] != r["BPM120"], "BPM120 BPM240 BPM240Reload"),
        ("A17", "仅右声道有信号时也能画波形", int(r["RightChannel"][0]) > 0, "RightChannel"),
        ("A18", "缺少预设时可放置事件", r["NoPresets"][0] == "true", "NoPresets"),
        ("A19", "自动保存成功仅提示一次", r["AutoSave"] == ["1","auto_save"], "AutoSave"),
    ]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path.cwd())
    parser.add_argument("--love", type=Path, default=Path("C:/Program Files/LOVE/lovec.exe"))
    args = parser.parse_args()
    root = args.root.resolve()
    if not (root / "tests/editor_input_love/main.lua").is_file():
        parser.error("--root 应指向 Dakumi Editor 的 aifix 工程根目录")
    try:
        data = run(root, args.love.resolve())
        results = evaluate(data)
    except (OSError, subprocess.SubprocessError, RuntimeError, KeyError, IndexError, ValueError) as exc:
        print("测试入口异常", exc, file=sys.stderr)
        return 2
    failed = 0
    for label, title, ok, keys in results:
        failed += int(not ok)
        print(label, "PASS" if ok else "FAIL", title)
        for k in keys.split():
            print("   ", k, *data[k])
    print(f"共 {len(results)} 项，{failed} 项未达到预期")
    return int(failed > 0)


if __name__ == "__main__":
    sys.exit(main())
