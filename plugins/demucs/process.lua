-- Windows 后台进程：隐藏窗口，Job Object 保证取消时连同安装子进程一起结束。
local ffi = require('ffi')
ffi.cdef[[
typedef void* DK_HANDLE;
typedef struct {unsigned long cb; wchar_t *reserved,*desktop,*title; unsigned long x,y,xs,ys,xc,yc,fill,flags; unsigned short show,reserved2; unsigned char *reserved3; DK_HANDLE input,output,error;} DK_STARTUP;
typedef struct {DK_HANDLE process,thread; unsigned long pid,tid;} DK_PROCESS;
typedef struct {int64_t processTime,jobTime; unsigned long flags; size_t minWorking,maxWorking; unsigned long active; size_t affinity; unsigned long priority,scheduling;} DK_LIMITS;
typedef struct {uint64_t readOps,writeOps,otherOps,readBytes,writeBytes,otherBytes;} DK_IO;
typedef struct {DK_LIMITS basic; DK_IO io; size_t processMemory,jobMemory,peakProcess,peakJob;} DK_EXTENDED;
int MultiByteToWideChar(unsigned int,unsigned long,const char*,int,wchar_t*,int);
int CreateProcessW(const wchar_t*,wchar_t*,void*,void*,int,unsigned long,void*,const wchar_t*,DK_STARTUP*,DK_PROCESS*);
DK_HANDLE CreateJobObjectW(void*,const wchar_t*);
int SetInformationJobObject(DK_HANDLE,int,void*,unsigned long);
int AssignProcessToJobObject(DK_HANDLE,DK_HANDLE);
unsigned long ResumeThread(DK_HANDLE);
unsigned long WaitForSingleObject(DK_HANDLE,unsigned long);
int GetExitCodeProcess(DK_HANDLE,unsigned long*);
int TerminateProcess(DK_HANDLE,unsigned int);
int CloseHandle(DK_HANDLE);
]]
local kernel=ffi.load('kernel32')
local function wide(text)
    local n=kernel.MultiByteToWideChar(65001,0,text,#text,nil,0)
    assert(n>0,'UTF-8 conversion failed')
    local buffer=ffi.new('wchar_t[?]',n+1)
    kernel.MultiByteToWideChar(65001,0,text,#text,buffer,n)
    return buffer
end
return function(command,cancel)
    local startup,process=ffi.new('DK_STARTUP'),ffi.new('DK_PROCESS')
    startup.cb=ffi.sizeof(startup)
    local job=kernel.CreateJobObjectW(nil,nil)
    assert(job~=nil,'Cannot create process job')
    local limits=ffi.new('DK_EXTENDED'); limits.basic.flags=0x2000 -- KILL_ON_JOB_CLOSE
    if kernel.SetInformationJobObject(job,9,limits,ffi.sizeof(limits))==0 then
        kernel.CloseHandle(job); error('Cannot configure process job')
    end
    if kernel.CreateProcessW(nil,wide(command),nil,nil,0,0x08000004,nil,nil,startup,process)==0 then
        kernel.CloseHandle(job); error('Cannot launch PowerShell')
    end
    if kernel.AssignProcessToJobObject(job,process.process)==0 then
        kernel.TerminateProcess(process.process,1)
        kernel.CloseHandle(process.thread); kernel.CloseHandle(process.process); kernel.CloseHandle(job)
        error('Cannot attach background process')
    end
    kernel.ResumeThread(process.thread); kernel.CloseHandle(process.thread)
    local cancelled=false
    while kernel.WaitForSingleObject(process.process,100)==258 do
        if cancel:pop() then cancelled=true; break end
    end
    local code=ffi.new('unsigned long[1]')
    kernel.GetExitCodeProcess(process.process,code)
    kernel.CloseHandle(job); kernel.CloseHandle(process.process)
    if cancelled then error('已取消') end
    assert(code[0]==0,'后台进程失败，请查看任务日志')
end
