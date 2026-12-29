local S=require 'src.ui.surface'
-- 工具栏音符选项共用一个多选下拉框。
local selectBox = require 'src.ui.select'
local noteOptions = object:new('noteOptions')
noteOptions.type = 'custom'
noteOptions.layout = require 'config.layouts.editTool'
noteOptions.controls = {
    require 'src.objects.editTool.noteFake',
    require 'src.objects.editTool.holdNoteHead',
    require 'src.objects.editTool.holdWipeHead',
}

function noteOptions:update(dt)
    for _, control in ipairs(self.controls) do
        control:update(dt)
    end
end

function noteOptions:Nui()
    local ly = self.layout
    local active = {}
    for _, control in ipairs(self.controls) do
        if control.value then active[#active+1] = i18n:get(control.text) end
    end
    local title = #active == 0 and i18n:get('note options') or table.concat(active, '  /  ')
    local items={}
    for i,control in ipairs(self.controls) do items[i]=i18n:get(control.text) end
    S.at(ly.optionsX, ly.y+ly.fieldY, ly.optionW, ly.fieldH)
    self.open=selectBox.field(self,title,items,function(i) return self.controls[i].value end,
        function(i) local control=self.controls[i]; control:to(not control.value) end,true)
end

return noteOptions
