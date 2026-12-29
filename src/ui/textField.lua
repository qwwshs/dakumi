-- 输入法、剪贴板、选区和多行编辑仍交给 Nuklear。
local controls=require 'src.ui.controls'
local input=require 'src.utils.input'
local field={}

function field.edit(kind,model)
    local keys=input:getUIKeyboard()
    if controls.text==model and keys.ctrl and keys.a then
        Nui:editSetSelection(0,utf8.len(model.value))
    end
    local state,changed=Nui:edit(kind,model)
    local active=state=='active' or state=='activated' or state=='commited'
    if active and (controls.blurTarget==model or (kind~='box' and (keys['return'] or keys.kpenter))) then
        Nui:editUnfocus()
        active=false
    end
    if active then
        controls.text=model
        controls.textSeen=true
    elseif controls.text==model then
        controls.text=nil
    end
    return state,changed
end
return field
