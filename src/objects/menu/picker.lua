-- 曲库音频选择器。只读浏览，选择文件后与拖入音频共用一个导入流程。
local uiView = require 'src.objects.workspace'
local box = require('config.layouts.menu').picker
local picker = {}
local formats = {mp3=true, ogg=true, wav=true}

local function join(path, name)
    return path:gsub('/$','') .. '/' .. name
end

function picker:open(path)
    self.path = (path or self.path or nativefs.getWorkingDirectory()):gsub('\\','/')
    self.input = {value = self.path}
    self.entries = {}
    self.drives = nativefs.getDriveList()
    for _, item in ipairs(nativefs.getDirectoryItemsInfo(self.path)) do
        if item.type == 'directory' or formats[getFileExtension(item.name)] then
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
    if Nui:windowBegin('audio_picker',box.x,box.y,box.w,box.h,'border') then
        Nui:layoutRow('dynamic',38,{0.82,0.18})
        Nui:label(i18n:get('import audio') .. '    /    MP3   OGG   WAV')
        if Nui:button(i18n:get('cancel')) then uiView.modal = false end
        Nui:layoutRow('dynamic',36,{0.15,0.69,0.16})
        if Nui:button(i18n:get('parent folder')) then
            nextDir = self.path:match('^(.+)/[^/]+$') or self.path:sub(1,1) == '/' and '/' or self.path
            if nextDir:match('^%a:$') then nextDir = nextDir .. '/' end
        end
        ui:edit('field',self.input)
        if Nui:button(i18n:get('go')) then nextDir = self.input.value end
        Nui:layoutRow('dynamic',28,math.max(1,#self.drives))
        for _, drive in ipairs(self.drives) do
            if Nui:button(drive) then nextDir = drive end
        end
        Nui:layoutRow('dynamic',box.h-140,1)
        if Nui:groupBegin('files','scrollbar','border') then
            Nui:layoutRow('dynamic',31,1)
            if #self.entries == 0 then Nui:label(i18n:get('no results')) end
            for _, item in ipairs(self.entries) do
                local folder = item.type == 'directory'
                if Nui:button(item.name .. (folder and ' /' or '')) then
                    if folder then nextDir = join(self.path,item.name)
                    else file = join(self.path,item.name) end
                end
            end
            Nui:groupEnd()
        end
    end
    Nui:windowEnd()
    if nextDir and nextDir ~= '' then self:open(nextDir) end
    if file then
        uiView.modal = false
        menu:filedropped(nativefs.newFile(file))
    end
end

return picker
