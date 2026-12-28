-- LÖVE 线程与画布线程共享 DLL，编码器、音频时钟、封装器仅由本线程访问。
require 'love.filesystem'
require 'love.sound'
require 'love.image'
require 'love.data'
local fs=love.filesystem
local ffi=require 'ffi'
require 'src.video.runtime'
local lib=ffi.load('dakumi_video')
local config,duration,music,hits,rate,queue,done=...
local task=config.id
local function encode()
    local writer=lib.dk_new()
    assert(writer~=nil,'编码器内存分配失败')
    ffi.gc(writer,lib.dk_free)
    local function check(code)
        if code>=0 then return end
        local buf=ffi.new('char[256]')
        lib.dk_error(code,buf,256)
        error(config.encoder..': '..ffi.string(buf))
    end
    local path=config.directory..'/partial.mp4'
    local result=lib.dk_open(writer,path,config.encoder,config.width,config.height,config.fps)
    if result<0 and config.encoder~='libx264' then
        fs.write(task..'/failure.txt','硬件编码不可用，请切换编码器')
    end
    check(result)
    fs.write(task..'/status.txt','正在准备音频…')
    local input=ffi.new('AudioInput')
    input.music=music:getFFIPointer()
    input.channels,input.count=music:getChannelCount(),music:getSampleCount()
    input.bits,input.rate=music:getBitDepth(),music:getSampleRate()
    input.offset=config.offset/1000
    if hits then
        input.hits=ffi.cast('float*',hits:getFFIPointer())
        input.hit_count,input.hit_rate=hits:getSize()/4,rate
    end
    local total=math.ceil(duration*48000)
    local index=0
    while true do
        local data=queue:demand()
        if not data then break end
        check(lib.dk_frame(writer,data:getFFIPointer(),index))
        data:release()
        index=index+1
        check(lib.dk_audio(writer,input,math.ceil(index*48000/config.fps),total))
        done:push(true)
    end
    check(lib.dk_finish(writer))
    lib.dk_free(ffi.gc(writer,nil))
end
encode()
