local viewport=require 'config.layouts.viewport'
local play=require 'config.layouts.play'
local tool=require 'config.layouts.editTool'
local top=tool.y+tool.h
return {
    tabBar={x=0,y=top,w=play.w,h=viewport.tabH},
    scroll={x=0,y=top+viewport.tabH,w=play.w,h=viewport.scrollH},
    region={y=play.y,h=play.h},
    tabW=play.edit.w,
    plusW = 46,
    titleH = 24,
    gutter = play.slider.w, -- 多标签页左侧为全曲波形保留位置
    lane = { 'note', 'x', 'w', 'lpos', 'rpos' },
    demoW = play.demo.w,
    regionW = play.w,

    -- 标签页内部间距常量
    closeW = 34,       -- 关闭按钮列宽
    closeHitW = 37,    -- 关闭按钮点击检测宽（按钮实际左缘 = tab 右缘 - 窗口边距1 - 内边距2 - closeW）
    gapH = 8,          -- 标题行与开关行之间的间隙
    buttonPad = 4,     -- + 按钮相对 tabBar 的内缩
    hitPad = 2,        -- 鼠标点击检测的额外容差
}
