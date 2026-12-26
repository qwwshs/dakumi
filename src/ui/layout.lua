-- 弹层使用根窗口逻辑坐标，先选择展开方向，再限制滚动视口。
local layout = {}
function layout.popup(anchor, width, height, screenW, screenH)
    local w = math.min(width, screenW)
    local below = screenH-anchor.y-anchor.h
    local above = anchor.y
    local up = below < height and above > below
    local h = math.min(height, math.max(0,up and above or below))
    return {x=math.max(0, math.min(anchor.x,screenW-w)),
        y=up and anchor.y-h or anchor.y+anchor.h, w=w,h=h,up=up}
end

-- 固定宽度项与弹性留白，负值表示按权重分配余量。
function layout.row(x,width,gap,sizes)
    local free,weights = width-gap*(#sizes-1),0
    for _,v in ipairs(sizes) do
        if v<0 then weights=weights-v else free=free-v end
    end
    local cells={}
    for i,v in ipairs(sizes) do
        local w=v<0 and math.max(0,free)*(-v)/weights or v
        cells[i]={x=x,w=w}
        x=x+w+gap
    end
    return cells
end
return layout
