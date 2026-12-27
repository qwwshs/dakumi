-- 导出、安装、推理和混合均在后台线程执行；主线程只接收完整结果。
require('love.sound')
require('love.filesystem')
local json=require('src.utils.dkjson')
local run=require('plugins.demucs.process')
local fs=require('src.utils.nativefs')
local request, data, output, cancel = ...
local function write(path,content)
    assert(fs.write(path,content))
end
local function u16(n) return string.char(n%256,math.floor(n/256)%256) end
local function u32(n) return u16(n%65536)..u16(math.floor(n/65536)) end
local ok,err=pcall(function()
    if data then
        local channels,rate,bits=data:getChannelCount(),data:getSampleRate(),data:getBitDepth()
        local pcm=data:getString()
        assert(bits==8 or bits==16,'Unsupported PCM format')
        assert(#pcm<4294967259,'Audio is too large')
        write(request.directory..'/input.wav','RIFF'..u32(36+#pcm)..'WAVEfmt '..u32(16)..u16(1)
            ..u16(channels)..u32(rate)..u32(rate*channels*bits/8)..u16(channels*bits/8)
            ..u16(bits)..'data'..u32(#pcm)..pcm)
    end
    write(request.directory..'/request.json',assert(json.encode(request)))
    -- 参数以 Base64 UTF-16 编码传给 PowerShell；文件名不经过 shell 插值。
    local script="& '"..request.root:gsub("'","''").."/bootstrap.ps1' -Request '"
        ..request.directory:gsub("'","''").."/request.json'"
    local ffi=require('ffi')
    local kernel=ffi.load('kernel32')
    local n=kernel.MultiByteToWideChar(65001,0,script,#script,nil,0)
    local wide=ffi.new('wchar_t[?]',n)
    kernel.MultiByteToWideChar(65001,0,script,#script,wide,n)
    require('love.data')
    local encoded=love.data.encode('string','base64',ffi.string(wide,n*2))
    run('powershell.exe -NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -EncodedCommand '..encoded,cancel)
    if request.operation=='mix' then
        local bytes=assert(fs.read(request.directory..'/mix.wav'))
        output:push({data=love.sound.newSoundData(love.filesystem.newFileData(bytes,'mix.wav'))})
    else output:push({ready=true}) end
end)
if not ok then output:push({error=tostring(err)}) end
