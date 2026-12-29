local top = require('config.layouts.editTool').y
return {
    x = 1220,
    y = top,
    w = 400-20,
    h = 900 - top,
    headerH = 56,
    rowGap = 6,
    cols = 1,
    uiH = 38,
    links = {button = 36, gap = 8, padding = 6, margin = 10},
    custom_trans = {code_height = 240},
    track = {
        x = 1250,
        y = 0,
        w = 150,
        h = 100,
        range = {
            uiH = 26,
        },
        cols = 2,
        uiH = 38,
    },
    track_edit = {
        start_uiH = 25,
        x = 1250,
        y = 0,
        w = 150,
        h = 100,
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
        trans = {cols = 2,uiH = 24},
        transFunc = {
            x = 1220,
            y = 800- 400+20 - 40,
            w = 400-20-30,
            h = 400-20,
        }
    },
    note = {
        cols = 2,
        uiH = 24,
    },
    events = {
        cols = 2,
        uiH = 24,
        bezier = {
            x = 1220,
            y = 800- 400+20 - 40,
            w = 400-20-30,
            h = 400-20,
        }
    },
    event_groups = {uiH = 24},
}
