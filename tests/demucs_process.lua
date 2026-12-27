-- 隐藏后台进程的退出码和整树取消；不安装环境、不访问用户数据。
local ffi=require('ffi')
if ffi.os~='Windows' then print('SKIP: Windows Demucs process'); return end
local run=require('plugins.demucs.process')
local channel={pop=function() return false end}
run('powershell.exe -NoProfile -NonInteractive -Command "exit 0"',channel)
assert(not pcall(run,'powershell.exe -NoProfile -NonInteractive -Command "exit 7"',channel))
assert(not pcall(run,'powershell.exe -NoProfile -NonInteractive -Command "Start-Sleep -Seconds 20"',
    {pop=function() return true end}))
print('PASS: Demucs 隐藏进程、退出码与取消')
