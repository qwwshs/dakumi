local fs=love.filesystem
local ffi=require 'ffi'
local chart=require 'src.services.chartService'
local audio=require 'src.services.audioService'

-- 按采样点叠加音效，不把打击时刻量化到视频帧。
local function mix(duration)
    local hit=love.sound.newSoundData('assets/sound/hit.ogg')
    local rate,count=hit:getSampleRate(),hit:getSampleCount()
    local size=math.ceil(rate*duration)
    local buffer=love.data.newByteData(size*4)
    local pcm=ffi.cast('float*',buffer:getFFIPointer())
    ffi.fill(pcm,size*4)
    local gain=settings.hit_volume/100
    local times={}
    for i=1,chart:getNoteCount() do
        local note=chart:getNote(i)
        local beat=note:getBeatValue()
        local _,width=fEvent:get(note:getTrack(),beat)
        local sample=math.floor(chart:toTime(beat)*rate+0.5)
        if not note:isFakeNote() and width~=0 and sample>=0 and sample<size then
            times[sample]=math.min(5,(times[sample] or 0)+1)
        end
    end
    local sound=ffi.new('float[?]',count)
    for i=0,count-1 do sound[i]=hit:getSample(i,1)*gain end
    for start,n in pairs(times) do
        for j=0,math.min(count,size-start)-1 do
            pcm[start+j]=pcm[start+j]+sound[j]*n
        end
    end
    return buffer,rate
end

ffi.cdef[[
void* SDL_GetWindowFromID(unsigned int);
void SDL_HideWindow(void*);
]]

return function(task)
    pcall(function()
        local sdl=ffi.os=='Windows' and ffi.load('SDL2') or ffi.C
        local window=sdl.SDL_GetWindowFromID(1)
        if window~=nil then sdl.SDL_HideWindow(window) end
    end)
    local config=dkjson.decode(assert((fs.read(task..'/job.json'))))
    for k,v in pairs(config.settings) do settings[k]=v end
    settings.hit_sound=0
    denom.scale=config.scale
    chart:setChart(dkjson.decode(assert((fs.read(task..'/chart.json')))))
    assert(chart:load())
    nativefs.mount(PATH.base)
    assert(audio:load(config.music,{decode=false}))

    if config.background and config.background~='' then bg=love.graphics.newImage(config.background) end
    local duration=audio:getDuration()
    assert(duration>0,'无可渲染时长')
    local runtime=require 'src.video.runtime'
    runtime.open(task)
    local w,h=config.width,config.height
    local scale=math.min(w/WINDOW.w,h/WINDOW.h)
    WINDOW.scale,WINDOW.nowW,WINDOW.nowH=scale,w,h
    local g=love.graphics
    local canvas=g.newCanvas(w,h,{format='rgba8',dpiscale=1})
    demo('resize',w,h)
    demo('settings')
    demo:load(false)
    local frames=math.ceil(duration*config.fps)
    local hits,rate
    if config.hits then hits,rate=mix(duration) end
    local music=love.sound.newSoundData(config.music)
    -- 传递 ImageData 引用，编码线程用完后释放。限制待编码帧数，避免显存回读堆积。
    local queue,done=love.thread.newChannel(),love.thread.newChannel()
    local worker=love.thread.newThread('src/video/encode.lua')
    worker:start(config,duration,music,hits or false,rate or 0,queue,done)
    local function waitFrame()
        while not done:demand(0.05) do
            if not worker:isRunning() then error(worker:getError() or '编码线程提前退出') end
        end
    end
    local function drawFrames()
        local last=-1
        for i=0,frames-1 do
            if i>=2 then waitFrame() end
            love.event.pump()
            for _ in love.event.poll() do end
            elapsed_time=i/config.fps
            audio:setRenderTime(elapsed_time,audio:getRawDuration())
            demo:update(1/config.fps)
            g.push('all')
            g.setCanvas({canvas,stencil=true})
            g.clear(0,0,0,1)
            local x,y=(w-WINDOW.w*scale)/2,(h-WINDOW.h*scale)/2
            g.setScissor(x,y,WINDOW.w*scale,WINDOW.h*scale)
            g.translate(x,y)
            g.scale(scale)
            demo:drawScene()
            g.pop()
            queue:push(canvas:newImageData())
            local percent=math.floor((i+1)*100/frames)
            if percent~=last then
                fs.write(task..'/status.txt','正在渲染 '..percent..'%')
                last=percent
            end
        end
    end
    local ok,err=xpcall(drawFrames,debug.traceback)
    queue:push(false)
    worker:wait()
    assert(ok,err)
    assert(not worker:getError(),worker:getError())
    runtime.publish(config.directory)
end
