-- 在 LÖVE 渲染进程内加载共享库。系统只有 ffmpeg.exe 时也需要共享版。
local ffi=require 'ffi'
local fs=love.filesystem
local windows=ffi.os=='Windows'
local net=windows and ffi.load('wininet')
ffi.cdef[[
void *InternetOpenA(const char*,unsigned long,const char*,const char*,unsigned long);
void *InternetOpenUrlA(void*,const char*,const char*,unsigned long,unsigned long,uintptr_t);
int InternetReadFile(void*,void*,unsigned long,unsigned long*);
int InternetCloseHandle(void*);
int MultiByteToWideChar(unsigned int,unsigned long,const char*,int,wchar_t*,int);
void *LoadLibraryExW(const wchar_t*,void*,unsigned long);
int MoveFileW(const wchar_t*,const wchar_t*);
void *dk_new(void);
void dk_free(void*);
void dk_error(int,char*,int);
int dk_open(void*,const char*,const char*,int,int,double);
int dk_frame(void*,const void*,int);
typedef struct {
    const void *music;
    const float *hits;
    int count,channels,bits,rate,hit_rate,hit_count;
    double offset;
} AudioInput;
int dk_audio(void*,const AudioInput*,int64_t,int64_t);
int dk_finish(void*);
]]
local function wide(text)
    local buf=ffi.new('wchar_t[?]',#text+1)
    assert(ffi.C.MultiByteToWideChar(65001,0,text,#text,buf,#text)>0)
    return buf
end
local cache='video/ffmpeg-9.1'
local dlls={'avutil-61.dll','swresample-7.dll','swscale-10.dll','avcodec-63.dll','avformat-63.dll'}
local url='https://github.com/GyanD/codexffmpeg/releases/download/9.1/ffmpeg-9.1-full_build-shared.zip'
local digest='d010a19b78d5eae62dca8d4c7f195acd56dae8ed6fb85f72821edd9437da2898'
local function download(task)
    local session=net.InternetOpenA('Dakumi Editor',0,nil,nil,0)
    assert(session~=nil,'无法初始化下载')
    ffi.gc(session,net.InternetCloseHandle)
    local request=net.InternetOpenUrlA(session,url,nil,0,0x84000000,0)
    assert(request~=nil,'无法连接 FFmpeg 下载站')
    ffi.gc(request,net.InternetCloseHandle)
    local bytes=love.data.newByteData(104990867)
    local ptr=ffi.cast('uint8_t*',bytes:getFFIPointer())
    local read=ffi.new('unsigned long[1]')
    local pos,last=0,-1
    while pos<bytes:getSize() do
        local ok=net.InternetReadFile(request,ptr+pos,math.min(262144,bytes:getSize()-pos),read)
        assert(ok~=0 and read[0]>0,'FFmpeg 下载中断')
        pos=pos+read[0]
        local percent=math.floor(pos*100/bytes:getSize())
        if percent~=last then
            fs.write(task..'/status.txt','下载 FFmpeg 共享库 '..percent..'%')
            last=percent
        end
    end
    net.InternetCloseHandle(ffi.gc(request,nil))
    net.InternetCloseHandle(ffi.gc(session,nil))
    assert(love.data.encode('string','hex',love.data.hash('sha256',bytes))==digest,'FFmpeg 校验失败')
    local archive=task..'/ffmpeg.zip'
    assert(fs.write(archive,bytes))
    bytes:release()
    assert(fs.mount(archive,'video-deps'))
    assert(fs.createDirectory(cache))
    for _,name in ipairs(dlls) do
        local file='video-deps/ffmpeg-9.1-full_build-shared/bin/'..name
        assert(fs.write(cache..'/'..name,(assert(fs.read('data',file)))))
    end
    fs.unmount(archive)
    fs.remove(archive)
end

local function load(path)
    -- 只在指定 DLL 的目录和系统目录中解析依赖。
    return ffi.C.LoadLibraryExW(wide(path),nil,0x900)~=nil
end
local function libraries(dir)
    if not dir or not nativefs.getInfo(dir..'/avcodec-63.dll') then return false end
    for _,name in ipairs(dlls) do
        if not load(dir..'/'..name) then return false end
    end
    return true
end
local M={}
function M.library()
    if windows then return ffi.load('dakumi_video') end
    local suffix=ffi.os=='OSX' and '.dylib' or '.so'
    return ffi.load(fs.getSource()..'/src/video/dakumi_video'..suffix)
end
function M.open(task)
    if not windows then return M.library() end
    local base=fs.getSaveDirectory()..'/'
    local found=libraries(base..cache)
    if not found then
        for dir in (os.getenv('PATH') or ''):gmatch('[^;]+') do
            if libraries(dir:gsub('"','')) then found=true; break end
        end
    end
    if not found then
        fs.write(task..'/status.txt','正在下载 FFmpeg 共享库…')
        local ok,err
        for i=1,3 do
            ok,err=pcall(download,task)
            if ok then break end
        end
        assert(ok,err)
        assert(libraries(base..cache),'无法加载 FFmpeg 共享库')
    end
    local bridge=task..'/dakumi_video.dll'
    assert(fs.write(bridge,(assert(fs.read('data','src/video/dakumi_video.dll')))))
    assert(load(base..bridge),'无法加载视频编码模块')
    return ffi.load('dakumi_video')
end
function M.publish(directory)
    local path=directory..'/'
    if not windows then
        assert(os.rename(path..'partial.mp4',path..'video.mp4'))
        return
    end
    assert(ffi.C.MoveFileW(wide(path..'partial.mp4'),wide(path..'video.mp4'))~=0,'保存视频失败')
end
return M
