-- 文本按钮与图标按钮共用的主题状态和背景绘制。
return function(ui,x,y,w,h,style,hot,down,disabled)
    local c=ui.colors
    local bg = down and c.controlDown or hot and c.hover or c.control
    local fg = c.text
    if disabled then
        bg, fg = c.subtle, c.dim
    elseif style == 'primary' then
        bg = down and c.primaryDown or hot and c.primaryHover or c.primary
        fg = c.ink
    elseif style == 'danger' then
        bg, fg = down and c.dangerDown or hot and c.danger or nil, c.red
    elseif style == 'ghost' then
        if not hot and not down then bg = nil end
        fg = c.accent
    elseif style == 'selected' then
        bg = down and c.selectedDown or hot and c.selectedHover or c.selected
        fg = c.onSelected
    end
    if c.metrics.border == 1 and style ~= 'ghost' then
        if style == 'danger' and not disabled then
            if hot or down then fg = c.ink else bg = c.control end
        end
        local border = hot and c.dim or c.edge
        if style == 'primary' and not disabled then border = c.primaryHover end
        ui.box(border,x,y,w,h,6)
        ui.box(bg,x+1,y+1,w-2,h-2,5)
    elseif c.metrics.shadow > 0 and style ~= 'ghost' then
        local offset = down and c.metrics.border or 0
        local d = c.metrics.shadow
        if not down and not disabled then ui.box(c.text,x+d,y+d,w-d,h-d) end
        x,y,w,h = x+offset,y+offset,w-d,h-d
        ui.box(disabled and c.dim or style == 'danger' and c.red or c.text,x,y,w,h)
        ui.box(bg or c.control,x+2,y+2,w-4,h-4)
    elseif bg then
        ui.box(bg, x, y, w, h, math.min(w, h) / 2)
    end
    return x,y,w,h,fg
end
