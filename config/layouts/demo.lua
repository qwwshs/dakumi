local viewport=require 'config.layouts.viewport'
return {
    x = 0,
    y = 0,
    w = viewport.w,
    h = viewport.h,
    backButton = {x=16, y=10, w=206, h=38},
    score = {
        x = viewport.w/2, --y都为相对坐标，相对于判定线的
        y = -100,
        h = 100,
        size = 50,
        combo = {
            x = viewport.w/2,
            y = -200,
        }
    },
}