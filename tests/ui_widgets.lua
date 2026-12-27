local ctx=require 'src.ui.controls'
local widgets=require 'src.ui.widgets'
local S=require 'src.ui.surface'
mouse={x=40,y=55}
FONT={normal={}}
local flag={value=false}
local volume={value=50}
local function frame()
    ctx:begin('edit')
    S.reset()
    S.begin('settings',{x=20,y=40,w=100,h=100})
    S.at(0,-30,100,30)
    widgets.button('hidden')
    S.at(0,10,100,30)
    local clicked=widgets.button('save')
    S.at(0,40,100,30)
    widgets.checkbox('toggle',flag)
    S.at(0,70,100,30)
    widgets.slider(0,volume,100,1)
    S.finish()
    return clicked
end
frame()
assert(not ctx:hit(30,25))
ctx:press(30,55)
ctx:release(30,55)
assert(frame() and not frame())
ctx:press(30,85)
ctx:release(30,85)
frame()
assert(flag.value)
ctx:press(70,115)
frame()
ctx:release(500,500)
frame()
assert(volume.value==100)
local widths=0
local font={getWidth=function(_,s) widths=widths+1; return #s end}
local workspace=require 'src.objects.workspace'
for i=1,1000 do assert(workspace.fit(font,'count',100)=='count') end
assert(widths==1)
print('PASS: clipped buttons, release queue, checkbox and slider capture')
