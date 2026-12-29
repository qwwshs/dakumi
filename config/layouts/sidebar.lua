local viewport=require 'config.layouts.viewport'
local top = require('config.layouts.editTool').y
return {
    x = viewport.sidebar.x,
    y = top,
    w = viewport.sidebar.w,
    h = viewport.h - top,
    headerH = 56,
    rowGap = 6,
    cols = 1,
    uiH = 38,
    links = {button = 36, gap = 8, padding = 6, margin = 10},
    custom_trans = {code_height = 240},
    track = {
        range = {
            uiH = 26,
        },
        cols = 2,
        uiH = 38,
    },
    track_edit = {
        start_uiH = 25,
        cols = 2,
        uiH = 38,
    },
    settings = {
        cols = 2,
        uiH = 24,
    },
    preference = {
        cols = 2,
        uiH = 24,
    },
    chartInfo = {
        cols = 2,
        uiH = 24,
        bpmList = {
            cols = {0.09,0.23,0.16,0.15,0.15,0.22},
            uiH = 26,
        }
    },
    event = {
        cols = 3,
        uiH = 24,
        trans = {
            cols = 2, field = {0.23, 0.77},
            popupWidth = viewport.sidebar.w, gap = 6, row = 80, pointRow = 84,
            columns = 4, nameColumns = 2, graphPadding = 12,
        },

    },
    note = {
        cols = 2,
        uiH = 24,
    },
    events = {
        cols = 2,
        uiH = 24,

    },
    event_groups = {uiH = 24},
}
