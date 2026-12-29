local layout = require 'src.ui.layout'
local width = require('config.layouts.viewport').sidebar.x
local fields=layout.row(16,width-34,12,{728,-1,120})
-- 歌名占据剩余空间，按钮命中与绘制共用逻辑坐标。
local row=layout.row(0,width,0,{154,90,14,-1,12,42,8,54,18,135,78,21,96,84,100,10,116,18})
local bands=layout.column(0,100,0,{56,-1})
return {
    x = 0, y = 32, w = width, h = 100,
    title=row[4], time=row[10], duration=row[11], beat=row[13], bpm=row[14],
    transportH = bands[1].h, buttonY = 10, buttonH = 36,
    actions = {
        {'library', row[2].x, row[2].w, 'back', 'library'},
        {'restart', row[6].x, row[6].w, 'start'},
        {'play pause', row[8].x, row[8].w, 'play', nil, 'primary'},
        {'save', row[15].x, row[15].w, 'save', 'save'},
        {'preview', row[17].x, row[17].w, 'screen', 'preview'},
    },
    fieldY = bands[2].y+5, fieldH = 32, fieldW = 148, labelW = 43, stepW = 24, valueW = 46,
    optionsX = fields[2].x, optionW = fields[2].w, effectX = fields[3].x, effectW = fields[3].w,
}
