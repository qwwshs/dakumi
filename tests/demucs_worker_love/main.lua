-- 验证真实后台线程、中文路径、PCM 导出和混合解码；不下载环境或运行模型。
local root=love.filesystem.getWorkingDirectory()
package.path=root..'/?.lua;'..root..'/?/init.lua;'..package.path
local fs=require('src.utils.nativefs')
local thread,output
local started
function love.load()
    if love.system.getOS()~='Windows' then love.event.quit(0); return end
    local ok,err=pcall(function()
        local relative="中文 音频's"
        assert(love.filesystem.createDirectory(relative))
        local directory=love.filesystem.getSaveDirectory()..'/'..relative
        assert(love.filesystem.write(relative..'/bootstrap.ps1','exit 0'))
        local pcm=string.rep('\0\0',44100)
        local function u16(n) return string.char(n%256,math.floor(n/256)%256) end
        local function u32(n) return u16(n%65536)..u16(math.floor(n/65536)) end
        local wav='RIFF'..u32(36+#pcm)..'WAVEfmt '..u32(16)..u16(1)..u16(1)
            ..u32(44100)..u32(88200)..u16(2)..u16(16)..'data'..u32(#pcm)..pcm
        assert(love.filesystem.write(relative..'/mix.wav',wav))
        assert(love.filesystem.write(relative..'/vocals.wav',wav))
        local source=assert(fs.read(root..'/plugins/demucs/worker.lua'))
        source='package.path='..string.format('%q',package.path)..'\n'..source
        thread=love.thread.newThread(source)
        output=love.thread.newChannel()
        local data=love.sound.newSoundData(love.filesystem.newFileData(wav,'input.wav'))
        thread:start({root=os.getenv('DAKUMI_DEMUCS_RUNTIME') or directory,directory=directory,operation='mix',selected={'vocals'}},data,output,love.thread.newChannel())
        started=love.timer.getTime()
    end)
    if not ok then print(err);love.event.quit(1) end
end
function love.update()
    if not thread then return end
    if thread:isRunning() and love.timer.getTime()-started<15 then return end
    local result=output:pop()
    local ok=result and result.data and math.abs(result.data:getDuration()-1)<.001
    if not ok then print(result and result.error or thread:getError() or 'worker timeout') end
    thread=nil
    love.event.quit(ok and 0 or 1)
end
function love.errorhandler(err) print(err);return function() return 1 end end
