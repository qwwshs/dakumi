-- 真正的解码资源、内部应用、WAV/PNG 写出与 menu 未匹配入口。
return function()
    local Import=require('src.services.importService')
    local manager=require('src.utils.plugin')
    local Chart=require('src.services.chartService')
    local Audio=require('src.services.audioService')
    local sound=love.sound.newSoundData(4410,44100,16,1)
    sound:setSample(1,0.5)
    local pixels=love.image.newImageData(3,2)
    pixels:setPixel(1,1,0.5,0.25,0.75,0.5)
    local payload
    assert(manager:register({name='_test_import',type='import',layer=-100,
        review=function(ctx,r) assert(ctx.importer==Import); return r.extension=='testpkg' end,
        import=function(ctx,r) assert(r.data=='bytes'); return payload end}))
    for mask=1,7 do
        local oldChart,oldSource,oldBg=Chart:getInfoField('chart_name'),Audio:getSource(),bg
        payload={}
        if mask%2==1 then payload.chart={info={chart_name='import '..mask}} end
        if math.floor(mask/2)%2==1 then payload.audio=sound end
        if math.floor(mask/4)%2==1 then payload.background=pixels end
        local result,err=Import:import({name='file.testpkg',data='bytes'})
        assert(result==payload,err)
        if payload.chart then assert(Chart:getInfoField('chart_name')=='import '..mask)
        else assert(Chart:getInfoField('chart_name')==oldChart) end
        if payload.audio then assert(Audio:getSoundData()==sound and Audio:getSource():typeOf('Source'))
        else assert(Audio:getSource()==oldSource) end
        if payload.background then assert(bg:getWidth()==3 and bg:getHeight()==2)
        else assert(bg==oldBg) end
    end
    local oldWrite,oldInfo,oldCreate=nativefs.write,nativefs.getInfo,nativefs.createDirectory
    local files={}
    nativefs.write=function(path,data) files[path]=data; return true end
    nativefs.getInfo=function(path) return files[path] end
    nativefs.createDirectory=function(path) files[path]={directory=true}; return true end
    payload={chart={},audio=sound,background=love.graphics.newImage(pixels)}
    local folder,err,paths=Import:saveToMenu(payload,{name='file.testpkg'})
    assert(folder,err)
    local decoded=love.sound.newSoundData(love.filesystem.newFileData(files[paths.audio],'import.wav'))
    assert(decoded:getSampleRate()==44100 and decoded:getSampleCount()==4410)
    assert(math.abs(decoded:getSample(1)-0.5)<0.001)
    local image=love.image.newImageData(love.filesystem.newFileData(files[paths.background],'import.png'))
    local r,g,b,a=image:getPixel(1,1)
    assert(math.abs(r-0.5)<0.01 and math.abs(a-0.5)<0.01,'Image export changed colors or transparency: '..tostring(r)..','..tostring(a))
    nativefs.write,nativefs.getInfo,nativefs.createDirectory=oldWrite,oldInfo,oldCreate
    local oldImport,oldTabs,oldFlushed=menu.importFile,menu.chartTab,menu.flushed
    local forwarded,closed=false,false
    menu.chartTab={}
    menu.importFile=function(self,request)
        assert(request.name=='file.testpkg' and request.data=='bytes')
        local result,reason=Import:convert(request,'menu')
        assert(result==payload,reason)
        forwarded=true
        return result
    end
    menu.flushed=function() error('plugin import must not be refreshed a second time') end
    menu:filedropped({open=function() return true end,read=function() return 'bytes' end,
        close=function() closed=true end,getFilename=function() return 'C:/test/file.testpkg' end})
    assert(forwarded and closed)
    -- Takana JSON 必须分流到插件，不能被 .json 原样复制分支截获。
    local takanaJson='{"version":3,"components":[]}'
    local converted,convertError=Import:convert({name='normal.json',data=takanaJson},'menu')
    assert(converted and converted.chart and converted.chart.bpm_list[1].bpm==120,convertError)
    forwarded=false
    menu.importFile=function(self,request)
        assert(request.name=='normal.json' and request.data==takanaJson)
        forwarded=true
        return converted
    end
    menu:filedropped({open=function() return true end,read=function() return takanaJson end,
        close=function() end,getFilename=function() return 'C:/test/normal.json' end})
    assert(forwarded,'Takana JSON did not reach the import plugin')
    -- 外部格式由插件自行识别；核心不依赖 components 或某个插件的名称。
    forwarded=false
    local foreignJson='{"other_format":true}'
    menu.importFile=function(_,request)
        assert(request.data==foreignJson)
        forwarded=true
        return converted
    end
    menu:filedropped({open=function() return true end,read=function() return foreignJson end,
        close=function() end,getFilename=function() return 'C:/test/foreign.json' end})
    assert(forwarded,'Unknown JSON did not reach the generic plugin entry')
    local nativeJson='{"note":[],"event":[],"bpm_list":[{"beat":[0,0,1],"bpm":120}],"components":[]}'
    menu.importFile=function() error('Dakumi JSON must take priority over plugins') end
    local dialog = require('src.utils.audioDialog')
    local picker = require('src.objects.menu.picker')
    local oldOpen, oldNew, oldSong = dialog.open, nativefs.newFile, menu.selectMusicPos
    menu.chartTab, menu.selectMusicPos = {'test'}, 1
    local dir = menu:directory()
    local saved = {[dir..'native.json']='keep'}
    local selected
    dialog.open = function() return true, 'C:/test/native.json' end
    nativefs.newFile = function(path)
        return {open=function() return true end,read=function() return nativeJson end,
            close=function() end,getFilename=function() return path end}
    end
    nativefs.getInfo = function(path) return saved[path] end
    nativefs.write = function(path,data) saved[path]=data; return true end
    menu.flushed = function(_,_,path) selected = path end
    picker:open()
    assert(picker.formats.mp3 and picker.formats.ogg and picker.formats.wav and picker.formats.d3)
    assert(picker.formats.t3pkg and picker.formats.t3proj and picker.formats.mc and picker.formats.mcz)
    assert(saved[dir..'native.json']=='keep' and saved[dir..'native_.json']==nativeJson)
    assert(selected==dir..'native_.json', '未选中新导入的谱面')
    dialog.open, nativefs.newFile, menu.selectMusicPos = oldOpen, oldNew, oldSong
    nativefs.getInfo, nativefs.write = oldInfo, oldWrite
    menu.importFile,menu.chartTab,menu.flushed=oldImport,oldTabs,oldFlushed
    manager:unregister('_test_import')
    print('PASS: seven real import combinations, decoded audio/background, WAV/PNG roundtrip and Takana JSON menu routing')
end
