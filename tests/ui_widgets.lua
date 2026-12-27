local ctx=require 'src.ui.controls'
local widgets=require 'src.ui.widgets'
local y=50
mouse={x=40,y=55}
Nui={widgetBounds=function() return 20,y,100,30 end,button=function() return false end,
     checkbox=function() end,slider=function() end}
local flag={value=false}
local volume={value=50}
local function frame()
    ctx:begin('edit')
    widgets.begin('settings',{x=20,y=40,w=100,h=100})
    y=10
    widgets.button('hidden')
    y=50
    local clicked=widgets.button('save')
    y=80
    widgets.checkbox('toggle',flag)
    y=110
    widgets.slider(0,volume,100,1)
    widgets.finish()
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
