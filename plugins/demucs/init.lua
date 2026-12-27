-- 声部分离插件：界面与任务状态属于插件，播放替换由公共音频 API 负责。
local Audio=require('src.services.audioService')
local bus=require('src.utils.eventBus')
local plugin={name='demucs',version='1.0.0',description='Demucs 声部分离',target='main'}
local ctx, panel, home, navigation, page, unsubscribe
local job, directory, root, ready, resource, elapsed
local status='点击分离声部；首次使用将下载独立环境和模型。'
local stems={{'vocals','人声'},{'drums','鼓'},{'bass','贝斯'},{'other','其他'}}
local selected, wanted={},0
local serial=0
local function text(value) return ctx.i18n:get(value) end
local function selection()
    local values={}
    for _,stem in ipairs(stems) do
        if selected[stem[1]] and selected[stem[1]].value then values[#values+1]=stem[1] end
    end
    return values
end
local function cancel()
    if job then job.cancel:push(true); job.abandoned=true end
end
local function reset()
    cancel(); ready=false; resource=nil; directory=nil; selected={}; wanted=wanted+1
    status='点击分离声部；首次使用将下载独立环境和模型。'
end
local function prepareFiles()
    assert(love.system.getOS()=='Windows','目前自动环境仅支持 Windows 64 位')
    root=love.filesystem.getSaveDirectory()..'/demucs'
    assert(love.filesystem.createDirectory('demucs'))
    for _,name in ipairs({'bootstrap.ps1','runner.py'}) do
        local content=nativefs.read(plugin.path..'/'..name) or love.filesystem.read('plugins/demucs/'..name)
        assert(content,'Missing plugin file: '..name)
        assert(love.filesystem.write('demucs/'..name,content))
    end
end
local function startJob(operation,data)
    local output,stop=love.thread.newChannel(),love.thread.newChannel()
    local source=nativefs.read(plugin.path..'/worker.lua') or love.filesystem.read('plugins/demucs/worker.lua')
    -- 外部插件和打包资源均可运行：线程使用同一插件内的进程管理器。
    local process=nativefs.read(plugin.path..'/process.lua') or love.filesystem.read('plugins/demucs/process.lua')
    local prefix="package.preload['plugins.demucs.process']=function()\n"..assert(process).."\nend\n"
    local thread=love.thread.newThread(prefix..assert(source))
    local request={operation=operation,root=root,directory=directory,selected=selection()}
    thread:start(request,data,output,stop)
    job={thread=thread,output=output,cancel=stop,operation=operation,resource=resource,
        directory=directory,wanted=wanted}
    elapsed=0
    status=operation=='mix' and '正在混合所选声部…' or '正在准备分离任务…'
end
local function start(operation,data)
    local ok,err=pcall(startJob,operation,data)
    if not ok then status=tostring(err) end
    return ok
end
local function separate()
    if job then return end
    local data=Audio:getOriginalSoundData()
    if not data then status='音频尚未解码，请先加载音频并进入编辑器。'; return end
    local ok,err=pcall(function()
        prepareFiles()
        serial=serial+1
        local relative='demucs/jobs/'..os.time()..'-'..serial..'-'..math.floor(love.timer.getTime()*1000)
        assert(love.filesystem.createDirectory(relative))
        directory=love.filesystem.getSaveDirectory()..'/'..relative
        resource=Audio:getResourceId(); ready=false; selected={}; wanted=wanted+1
        assert(Audio:setPlaybackOverride(nil,resource))
        start('separate',data)
    end)
    if not ok then status=tostring(err) end
end
local function changeSelection()
    wanted=wanted+1
    if #selection()==0 then
        if job then cancel() end
        local ok,err=Audio:setPlaybackOverride(nil,resource)
        status=ok and '播放原音频' or tostring(err)
    elseif not job then start('mix') end
end
function plugin.init(context)
    ctx=context
    panel=ctx.root:findContainer('edit/sidebar'); home=panel:getGroup('nil')
    page=group:new('声部分离')
    function page:Nui()
        ctx.ui:layoutRow('dynamic',24,1)
        ctx.ui:label(text('Demucs 声部分离（CPU）'))
        ctx.ui:label(text('首次下载环境和模型可能需要数分钟。'))
        ctx.ui:label(text('不勾选声部时播放原音频。'))
        if not job then
            if ctx.ui:button(text(ready and '重新分离声部' or '分离声部')) then separate() end
        elseif ctx.ui:button(text('取消当前任务')) then
            cancel(); status='正在取消…'
        end
        ctx.ui:label(text(status))
        if ready then
            for _,stem in ipairs(stems) do
                selected[stem[1]]=selected[stem[1]] or {value=false}
                if ctx.ui:checkbox(text(stem[2]),selected[stem[1]]) then changeSelection() end
            end
        end
        if directory and ctx.ui:button(text('打开任务目录 / 日志')) then
            love.system.openURL('file:///'..directory)
        end
    end
    navigation=object:new('demucs navigation')
    function navigation:Nui()
        if ctx.ui:button(text('分离声部')) then panel:to('声部分离') end
    end
    panel:addGroup(page); home:addObject(navigation,21)
    unsubscribe=bus:on('audio:loaded',reset)
end
function plugin.update(_,dt)
    if not job then return end
    elapsed=(elapsed or 0)+dt
    if elapsed>=0.5 and not job.abandoned then
        elapsed=0
        status=nativefs.read(job.directory..'/status.txt') or status
    end
    if job.thread:isRunning() then return end
    local finished=job; job=nil
    local result=finished.output:pop() or {error=finished.thread:getError() or '任务未返回结果'}
    if finished.resource~=Audio:getResourceId() then return end
    if finished.abandoned then
        if ready and finished.wanted~=wanted and #selection()>0 then start('mix')
        elseif status=='正在取消…' then status='已取消，可重新尝试。' end
        return
    end
    if result.error then status=result.error; return end
    if finished.operation=='separate' then
        ready=true; status='分离完成，请勾选要播放的声部。'
    elseif finished.wanted==wanted then
        local ok,err=Audio:setPlaybackOverride(result.data,finished.resource)
        status=ok and '正在使用所选声部' or tostring(err)
    elseif #selection()>0 then start('mix') end
end
function plugin.quit() cancel() end
function plugin.destroy()
    cancel()
    if resource and resource==Audio:getResourceId() then Audio:setPlaybackOverride(nil,resource) end
    if unsubscribe then unsubscribe(); unsubscribe=nil end
    if home and navigation then home:deleteObject(navigation) end
    if panel then
        if panel.displayed_content=='声部分离' then panel:to('nil') end
        panel:deleteGroup(page)
    end
    ctx=nil
end
return plugin
