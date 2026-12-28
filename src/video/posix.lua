-- 用原生进程 API 启动同一份 LÖVE。单独复制环境，不改编辑器全局变量。
local ffi=require 'ffi'
local mac=ffi.os=='OSX'
ffi.cdef[[
int _NSGetExecutablePath(char*,uint32_t*);
char ***_NSGetEnviron(void);
extern char **environ;
long readlink(const char*,char*,size_t);
int posix_spawn(int*,const char*,const void*,const void*,char *const[],char *const[]);
int waitpid(int,int*,int);
int kill(int,int);
]]
local function executable()
    local path=ffi.new('char[4096]')
    if mac then
        assert(ffi.C._NSGetExecutablePath(path,ffi.new('uint32_t[1]',4096))==0)
        return ffi.string(path)
    end
    local n=ffi.C.readlink('/proc/self/exe',path,4096)
    assert(n>0 and n<4096,'无法定位 LÖVE')
    return ffi.string(path,n)
end

return function(source,task,stop)
    require 'love.timer'
    local exe=executable()
    local argv=ffi.new('const char*[3]',exe,source or nil,nil)
    local inherited=mac and ffi.C._NSGetEnviron()[0] or ffi.C.environ
    local count=0
    while inherited[count]~=nil do count=count+1 end
    local env=ffi.new('const char*[?]',count+2)
    local entry='DAKUMI_VIDEO_JOB='..task
    env[0]=entry
    ffi.copy(env+1,inherited,count*ffi.sizeof('char*'))
    local pid,status=ffi.new('int[1]'),ffi.new('int[1]')
    local rc=ffi.C.posix_spawn(pid,exe,nil,nil,ffi.cast('char**',argv),ffi.cast('char**',env))
    assert(rc==0,'无法启动渲染进程 '..rc..' '..entry)
    local cancelled=false
    while true do
        local result=ffi.C.waitpid(pid[0],status,1)
        if result==pid[0] then break end
        if result<0 and ffi.errno()~=4 then error('等待渲染进程失败') end
        if not cancelled and stop:pop() then
            cancelled=true
            ffi.C.kill(pid[0],9)
        end
        love.timer.sleep(0.05)
    end
    assert(not cancelled,'已取消')
    assert(status[0]==0,'渲染进程退出状态 '..status[0])
end
