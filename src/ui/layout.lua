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
function layout.column(y,height,gap,sizes)
    local cells=layout.row(y,height,gap,sizes)
    for _,cell in ipairs(cells) do
        cell.y,cell.h=cell.x,cell.w
        cell.x,cell.w=nil,nil
    end
    return cells
end

-- 固定行高的滚动列表。筛选、更换曲目后也限制首行，避免尾部留空。
function layout.visible(first,count,rows,selected)
    if selected then first=math.min(selected,math.max(first,selected-rows+1)) end
    first=math.max(1,math.min(count-rows+1,first))
    return first,math.min(count,first+rows-1)
end

function layout.scrollbar(box,first,count)
    if count<=box.rows then return end
    local k=box.rows*box.row/count
    return box.y+(first-1)*k,k*box.rows
end

return layout
