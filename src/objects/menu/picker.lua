-- 曲库音频与谱面共用系统选择器，选中文件后走原有拖入流程。
local uiView = require 'src.objects.workspace'
local box = require('config.layouts.menu').picker
local dialog = require 'src.utils.audioDialog'
local S=require 'src.ui.surface'
local widgets=require 'src.ui.widgets'
local picker = {}
local plugins = require 'src.utils.plugin'

-- 导入插件可声明扩展名供选择器过滤，实际读取仍由导入服务审核。
local function extensions()
    local list = {'mp3','ogg','wav','json','d3'}
    local seen = {}
    for _, ext in ipairs(list) do seen[ext] = true end
    for _, name in ipairs(plugins:getPluginNames()) do
        local plugin = plugins:getPlugin(name)
        if plugin.type == 'import' and type(plugin.extensions) == 'table' then
            for _, ext in ipairs(plugin.extensions) do
                if type(ext) == 'string' and ext:match('^[a-zA-Z0-9]+$') and not seen[ext:lower()] then
                    seen[ext:lower()] = true
                    list[#list+1] = ext:lower()
                end
            end
        end
    end
    return list
end

local function join(path, name)
    return path:gsub('/$','') .. '/' .. name
end

function picker:import(file)
    if not self.formats[getFileExtension(file)] then return messageBox:add('import_failed') end
    menu:filedropped(nativefs.newFile(file))
end

function picker:open()
    local list = extensions()
    self.title = i18n:get('import')
    self.formats = {}
    for _, ext in ipairs(list) do self.formats[ext] = true end
    self.caption = self.title .. '    /    ' .. table.concat(list,'   '):upper()
    local ok, handled, path = pcall(dialog.open, self.title, list)
    if ok and handled then
        if path then self:import(path) end
        return
    end
    if not ok then log('file dialog: '..tostring(handled)) end
    self:browse()
end

function picker:browse(path)
    S.scroll.files=0
    self.path = (path or self.path or nativefs.getWorkingDirectory()):gsub('\\','/')
    self.input = {value = self.path}
    self.entries = {}
    self.drives = nativefs.getDriveList()
    for _, item in ipairs(nativefs.getDirectoryItemsInfo(self.path)) do
        if item.type == 'directory' or self.formats[getFileExtension(item.name)] then
            self.entries[#self.entries+1] = item
        end
    end
    table.sort(self.entries,function(a,b)
        if a.type ~= b.type then return a.type == 'directory' end
        return a.name:lower() < b.name:lower()
    end)
    uiView.modal = true
end

function picker:update()
    local nextDir, file
    local ctx=require 'src.ui.controls'
    local w,h=math.min(box.w,WINDOW.w-48),math.min(box.h,WINDOW.h-48)
    local area={x=(WINDOW.w-w)/2,y=(WINDOW.h-h)/2,w=w,h=h}
    S.begin('audio-picker',area,{layer=ctx.layer.modal,px=12,py=12,fill=uiView.colors.panel,border=uiView.colors.edge})
    S.row(38,{0.82,0.18})
    S.label(self.caption)
    if widgets.button(i18n:get('cancel')) then uiView.modal=false end
    S.row(36,{0.15,0.69,0.16})
    if widgets.button(i18n:get('parent folder')) then
        nextDir=self.path:match('^(.+)/[^/]+$') or self.path:sub(1,1)=='/' and '/' or self.path
        if nextDir:match('^%a:$') then nextDir=nextDir..'/' end
    end
    ui:edit('field',self.input)
    if widgets.button(i18n:get('go')) then nextDir=self.input.value end
    if #self.drives>0 then
        S.row(28,#self.drives)
        for _,drive in ipairs(self.drives) do if widgets.button(drive) then nextDir=drive end end
    end
    local p=S.current
    local list={x=p.x,y=p.y,w=p.w,h=S.remaining()}
    S.begin('files',list,{layer=ctx.layer.modal,scroll=true,px=4,py=4,step=37,border=uiView.colors.edge})
    S.row(31,1)
    if #self.entries==0 then S.label(i18n:get('no results')) end
    for _,item in ipairs(self.entries) do
        local folder=item.type=='directory'
        if widgets.button(item.name..(folder and ' /' or '')) then
            if folder then nextDir=join(self.path,item.name) else file=join(self.path,item.name) end
        end
    end
    S.finish()
    S.finish()
    if nextDir and nextDir ~= '' then self:browse(nextDir) end
    if file then
        uiView.modal = false
        self:import(file)
    end
end

return picker
