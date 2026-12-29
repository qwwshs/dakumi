local viewport=require 'config.layouts.viewport'
local layout=require 'src.ui.layout'
local function fit(w,h)
    local rows=layout.column(0,h,0,{72,-1,42})
    local body=rows[2]
    local cols=layout.row(0,w,0,{400,50,-1,50})
    local rail,main=cols[1].w,cols[3]
    local left=layout.column(body.y,body.h,0,{72,40,18,-1,20})
    local right=layout.column(body.y,body.h,0,{46,234,32,64,36,-1,22,44,28})
    local media=layout.row(main.x,main.w,46,{416,-1})
    local info=media[2]
    info.y=right[2].y
    local charts=right[6]
    return {
        headerColumns={-1,117,5,111,17,1,19,150,12,158,26},buttonY=16,buttonH=40,
        header=rows[1].h,status=rows[3].y,rail=rail,
        search={x=24,y=left[2].y,w=rail-48,h=left[2].h},
        musicSelect={x=16,y=left[4].y,w=rail-32,row=53,rows=math.max(1,math.floor(left[4].h/53))},
        chartSelect={x=main.x,y=charts.y,w=main.w,row=56,rows=math.max(1,math.floor(charts.h/56)),
            actionsY=right[8].y,columns=layout.row(main.x,main.w,0,{64,-346,-240,-162,-157,-131})},
        cover={x=main.x,y=info.y,w=media[1].w,h=right[2].h},info=info,
        picker={x=(w-880)/2,y=(h-680)/2,w=880,h=680},
        spectrum={x=info.x+72,y=info.y+145,w=info.w-72,h=44},
        fit=fit
    }
end
return fit(viewport.w,viewport.h)
