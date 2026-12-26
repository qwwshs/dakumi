local layout=require 'src.ui.layout'
local ctx=require 'src.ui.controls'
local overlay=require 'src.ui.overlay'
WINDOW={w=300,h=240}
local cells=layout.row(10,400,10,{100,-1,80})
assert(cells[2].w==200 and cells[3].x==330)
assert(layout.column(0,90,0,{30,-1})[2].h==60)
assert(layout.visible(42,7,12)==1 and layout.visible(1,99,12,25)==14)
local top=layout.popup({x=260,y=10,h=32},150,120,300,240)
assert(top.y==42 and top.x==150 and not top.up)
local bottom=layout.popup({x=40,y=200,h=32},150,120,300,240)
assert(bottom.up and bottom.y==80)
local value=0
local function show()
    overlay.show({anchor={x=0,y=100,w=120,h=20},items={1,2,3,4,5,6,7},
        choose=function(i) value=i end})
end
show()
assert(ctx.popup.visible==3)
overlay.wheel(-1)
assert(ctx.popup.first==4)
overlay.press(10,135,1)
overlay.release(240,135)
assert(value==0 and ctx.popup)
overlay.press(10,135,1)
overlay.release(10,135)
assert(value==4 and not ctx.popup)
show()
assert(overlay.press(280,15,1) and not ctx.popup)
show()
overlay.key('down')
overlay.key('return')
assert(value==1 and not ctx.popup)
show()
assert(overlay.key('escape') and not ctx.popup)
print('PASS: popup placement, scrolling, keyboard, release cancellation, dismissal')
