local fs=love and love.filesystem
local json=require 'src.utils.dkjson'
local Audio=require 'src.services.audioService'
local Chart=require 'src.services.chartService'
local M={status=love.system.getOS()=='Windows' and '缺少 FFmpeg 时会自动下载并校验。'
    or '发行包已内置 FFmpeg 编码库。'}
local job,elapsed
function M.running() return job~=nil end
function M.cancel(wait)
    if not job or not job.thread:isRunning() then return end
    job.stop:push(true)
    job.cancelled=true
    if wait then job.thread:wait(); M.update(1) end
end
local function executable()
    local ffi=require 'ffi'
    ffi.cdef[[
    unsigned long GetModuleFileNameW(void*,wchar_t*,unsigned long);
    int WideCharToMultiByte(unsigned int,unsigned long,const wchar_t*,int,char*,int,const char*,int*);
    ]]
    local wide=ffi.new('wchar_t[32768]')
    local n=ffi.C.GetModuleFileNameW(nil,wide,32768)
    local buffer=ffi.new('char[131072]')
    local size=ffi.C.WideCharToMultiByte(65001,0,wide,n,buffer,131072,nil,nil)
    assert(size>0,'无法定位编辑器')
    return ffi.string(buffer,size)
end
local function start(w,h,fps,encoder,hits)
    local osName=love.system.getOS()
    assert(osName=='Windows' or osName=='Linux' or osName=='OS X','仅支持桌面平台')
    for _,v in ipairs({w or 0,h or 0}) do
        assert(v>=64 and v<=8192 and v%2==0,'宽高须为 64 至 8192 的偶数')
    end
    assert(fps and fps>=1 and fps<=240,'帧率范围为 1 至 240')
    local music=Audio:getPath()
    assert(music and Audio:getRawDuration()>0,'请先加载音乐')
    local id='video/'..os.time()..'-'..love.math.random(100000,999999)
    -- 与 Takana 共用编辑器工作目录，love.exe 仅用于启动渲染进程。
    local relative=PATH.usersPath.export..id
    local ok,err=nativefs.createDirectory(relative)
    if not ok then
        log('渲染目录创建失败',relative,err)
        error('无法创建导出目录：'..relative,0)
    end
    local directory=nativefs.getWorkingDirectory():gsub('\\','/')..'/'..relative
    assert(fs.createDirectory(id))
    local exe=osName=='Windows' and executable() or false
    M.directory=directory
    local config={width=w,height=h,fps=fps,encoder=encoder,hits=hits,scale=denom.scale,
        music=music,background=menu.bgPath,settings=settings,offset=Chart:getOffset(),
        id=id,directory=directory}
    assert(fs.write(id..'/chart.json',(assert(Chart:encodeJson(),'无法生成谱面快照'))))
    assert(fs.write(id..'/job.json',json.encode(config)))
    local thread=love.thread.newThread([[
        require 'love.filesystem'
        local exe,source,task,stop,result=...
        if not exe then
            local ok,err=pcall(require('src.video.posix'),source,task,stop)
            result:push(ok and 'ok' or tostring(err))
            return
        end
        local launch='"'..exe..'" '
        if source then launch=launch..'"'..source..'" ' end
        local env='DAKUMI_VIDEO_JOB='..task..'\0SDL_VIDEO_WINDOW_POS=-32000,-32000'
        local ok,err=pcall(require('src.utils.windowsProcess'),launch,stop,exe,env)
        result:push(ok and 'ok' or tostring(err))
    ]])
    local stop,result=love.thread.newChannel(),love.thread.newChannel()
    thread:start(exe,not fs.isFused() and fs.getSource(),id,stop,result)
    job={id=id,thread=thread,stop=stop,result=result}
    elapsed=0
    M.status='正在检测 FFmpeg…'
end
function M.start(...)
    if job then return end
    local ok,err=pcall(start,...)
    if not ok then M.status=tostring(err):gsub('^.-:%d+: ','') end
end
function M.update(dt)
    if not job then return end
    elapsed=elapsed+dt
    if elapsed<0.3 then return end
    elapsed=0
    local status=fs.read(job.id..'/status.txt')
    if job.cancelled then M.status='正在取消…'
    elseif status and #status>0 then M.status=status end
    if job.thread:isRunning() then return end
    local result=job.result:pop()
    if job.cancelled then M.status='已取消'
    elseif result=='ok' and nativefs.getInfo(M.directory..'/video.mp4') then M.status='已完成 · video.mp4'
    else
        M.status=fs.read(job.id..'/failure.txt') or '导出失败，请查看任务目录日志'
        if not fs.getInfo(job.id..'/error.txt') then
            fs.write(job.id..'/error.txt',tostring(result or job.thread:getError()))
        end
    end
    local err=fs.read(job.id..'/error.txt')
    if err then nativefs.write(M.directory..'/error.txt',err) end
    if job.cancelled or result~='ok' then nativefs.remove(M.directory..'/partial.mp4') end
    for _,file in ipairs({'ffmpeg.zip','dakumi_video.dll','chart.json','job.json','status.txt','failure.txt','error.txt'}) do
        fs.remove(job.id..'/'..file)
    end
    fs.remove(job.id)
    job=nil
end
return M
