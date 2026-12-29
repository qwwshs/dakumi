-- 真实插件界面逻辑使用内存线程，覆盖多选、恢复原音频与异步任务隔离。
require('src.utils.room')
local bus=require('src.utils.eventBus')
local id,original,override=1,{},nil
local audio={getResourceId=function() return id end,getOriginalSoundData=function() return original end,
    setPlaybackOverride=function(_,data,token) assert(token==id); override=data; return true end}
package.loaded['src.services.audioService']=audio
Nui=setmetatable({},{__index=function() error('不能读取全局 UI') end})
local jobs={}
love={system={getOS=function() return 'Windows' end},timer={getTime=function() return 1 end},
    filesystem={getSaveDirectory=function() return 'memory' end,createDirectory=function() return true end,
        write=function() return true end},thread={}}
nativefs={read=function(path) if path:match('status.txt$') then return nil end; return '-- mock worker\n' end}
function love.thread.newChannel()
    return {push=function(self,value) self.value=value end,pop=function(self) local v=self.value; self.value=nil; return v end}
end
function love.thread.newThread()
    local t={running=true}
    function t:start(request,data,output,stop) self.request,self.data,self.output,self.stop=request,data,output,stop end
    function t:isRunning() return self.running end
    function t:getError() return nil end
    jobs[#jobs+1]=t; return t
end
local host=room:new('sidebar'); local home=group:new('nil'); host:addGroup(home)
local clicked,toggled
local ui={layoutRow=function() end,label=function() end,
    button=function(_,label) if label==clicked then clicked=nil; return true end; return false end,
    checkbox=function(_,label,state) if label==toggled then toggled=nil; state.value=not state.value; return true end; return false end}
local plugin=require('plugins.demucs.init');plugin.path='plugin'
plugin.init({ui=ui,i18n={get=function(_,v) return v end},root={findContainer=function() return host end}})
local page=assert(host:getGroup('声部分离'))
local function draw(button,checkbox) clicked,toggled=button,checkbox;page:Nui() end
local function complete(result)
    local j=jobs[#jobs]; j.output:push(result); j.running=false;plugin.update(nil,0.1)
end
-- 分离完成前不替换原音频。
draw('分离声部');assert(#jobs==1 and jobs[1].data==original)
complete({ready=true});assert(override==nil)
draw(nil,'人声');assert(#jobs==2 and jobs[2].request.selected[1]=='vocals')
-- 推理期间快速追加声部，旧混合完成后只应用最新选择。
draw(nil,'鼓');complete({data='old'});assert(override==nil and #jobs==3)
assert(#jobs[3].request.selected==2);complete({data='combined'});assert(override=='combined')
draw(nil,'人声');draw(nil,'鼓');assert(override==nil and jobs[4].stop.value==true)
-- 取消后又选中，后台旧任务结束后继续最新混合。
draw(nil,'贝斯');complete({error='cancelled'});assert(#jobs==5)
complete({data='bass'});assert(override=='bass')
-- 换歌后旧任务不会覆盖新歌曲。
draw(nil,'其他');id=2;override=nil;bus:emit('audio:loaded',{})
complete({data='obsolete'});assert(override==nil)
plugin.destroy();assert(not host:getGroup('声部分离'))
print('PASS: Demucs 多选、原音频恢复、快速切换、换歌隔离与侧栏卸载')
