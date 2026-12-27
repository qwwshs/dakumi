local tool = require 'config.layouts.editTool'
local viewport=require 'config.layouts.viewport'
local columns=require('src.ui.layout').row(0,viewport.content.w,0,{-1,300})
local top = tool.y + tool.h + viewport.tabH + viewport.scrollH
return {
    x = 0,
    y = top,
    w = viewport.content.w,
    h = viewport.h - top,
    right_boundary = viewport.content.w,
    left_boundary = 0,
    footerGap = 42, -- 判定线与底栏之间留给轨道编号的空间
    demo = {
        x = 0,
        y = 0,
        w = columns[1].w,
        h = viewport.h,
        hitSzie = 300,
    },
    edit = {
        x = columns[2].x,
        y = top,
        r = 0,
        w = columns[2].w,
        h = viewport.h - top,
        oneTrackW = 45,
        interval = 60,
        noteW = 60,
    },
    slider = {
        x = 0, y = top, r = 0, w = 38, h = viewport.h - top
    }
}
