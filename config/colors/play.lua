--[[
    模块名: colors/play
    描述: 编辑/游玩区域的颜色配置，从 base 基色派生
    denom 系列颜色保持独立定义（不从 base 派生）
]]

local c = require('config.colors.base')
local rgba = c.rgba
local base = c.base

return {
    -- 通用白色系
    white      = rgba(base.white, 1),      -- 纯白: trackNum, judge, beat, ProgressBar, demoTrackline2
    white_half = rgba(base.white, 0.5),    -- 半透白: fence, cutAndPaste, selectingNote, selectingEvent, demoTrackline, mouseBeat
    white_dim  = rgba(base.white, 0.2),    -- 淡白: selectingTrack

    -- 青色系（选择/复制/高亮）
    cyan        = rgba(base.cyan, 1),      -- 亮青: selectingTrackNum, copySelectLine
    cyan_half   = rgba(base.cyan, 0.5),    -- 半透明青: copyAndPaste
    cyan_fade   = rgba(base.cyan, 0.4),    -- 淡青: copySelectFill
    cyan_bright = rgba(base.cyan, 0.7),    -- 亮青: nearFence
    dcyan       = rgba(base.dcyan, 1),     -- 暗青: judgeLine

    -- 黑色系（背景/遮挡）
    black       = rgba(base.black, 1),     -- 纯黑: Shield
    black_half  = rgba(base.black, 0.5),   -- 半透明黑: editInJudgheLineDownBg
    black_fade  = rgba(base.black, 0.4),   -- 淡黑: demoInJudgheLineDownBg

    -- 特殊色
    red = rgba(base.red, 1),               -- 红色: isFakeNote

    -- 事件颜色（嵌套结构，消费者用动态 key 访问）
    eventInDemo = {
        x = {0.49, 0.71, 1, 1}, w = {0.70, 0.61, 1, 1},
        lpos = {0.96, 0.83, 0.48, 1}, rpos = {1, 0.57, 0.60, 1},
        scroll = {0.49, 0.71, 1, 1}, jump = {0.70, 0.61, 1, 1},
        track_alpha = {0.37, 0.85, 0.73, 1}, track_line_alpha = {0.96, 0.83, 0.48, 1},
        rotate = {1, 0.57, 0.60, 1},
    },
    labelStrip = {0.045, 0.052, 0.072, 0.86},
    fence = {0.71, 0.78, 0.92, 0.16},
    judge = {0.57, 0.70, 1, 1},
    hold = {0.51, 0.72, 1, 1},

    -- 约分后的分母决定颜色。保留旧主题字段的映射。
    beat       = {0.90, 0.93, 1.00, 0.62}, -- 整拍
    denomMid   = {1.00, 0.56, 0.37, 0.88}, -- 1/2
    denom3and4 = {0.35, 0.92, 0.73, 0.80}, -- 1/3
    denom2     = {0.34, 0.65, 1.00, 0.76}, -- 1/4
    denom6     = {1.00, 0.79, 0.34, 0.72}, -- 1/6
    denom8     = {0.79, 0.58, 1.00, 0.68}, -- 1/8
    denom      = {0.97, 0.55, 0.79, 0.52}, -- 其它细分
}
