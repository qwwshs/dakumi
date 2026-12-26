local tool = require 'config.layouts.editTool'
local top = tool.y + tool.h + 70 + 22
return {
    x = 0,
    y = top,
    w = 1200,
    h = 900 - top,
    right_boundary = 1200,
    left_boundary = 0,
    footerGap = 42, -- 判定线与底栏之间留给轨道编号的空间
    demo = {
        x = 0,
        y = 0,
        w = 900,
        h = 900,
        hitSzie = 300,
    },
    edit = {
        x = 900,
        y = top,
        r = 0,
        w = 300,
        h = 900 - top,
        oneTrackW = 45,
        interval = 60,
        noteW = 60,
    },
    slider = {
        x = 0, y = top, r = 0, w = 38, h = 900 - top
    }
}
