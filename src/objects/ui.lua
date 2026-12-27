local S=require 'src.ui.surface'
local widgets = require 'src.ui.widgets'
--Nui的封装
local ui = object:new('ui')

-- 图片按钮保留完整点击区域，图标按原始比例居中绘制。
function ui:imageButton(img, padding)
    if S.current then return widgets.image(img,padding) end
    local x, y, w, h = Nui:widgetBounds()
    local pressed = widgets.button('')
    local imageW, imageH = img:getDimensions()
    local inset = padding or 6
    local fitW = math.max(0, w - inset * 2)
    local fitH = math.max(0, h - inset * 2)
    local scale = math.min(fitW / imageW, fitH / imageH)
    if scale > 0 then
        local drawW, drawH = imageW * scale, imageH * scale
        local r, g, b, a = love.graphics.getColor()
        love.graphics.setColor(1, 1, 1, 1)
        Nui:image(img, x + (w - drawW) / 2, y + (h - drawH) / 2, drawW, drawH)
        love.graphics.setColor(r, g, b, a)
    end
    return pressed
end

function ui:tip(...)
    if S.current then return widgets.button((...),nil,'primary') end
    local draw = require 'src.objects.workspace'
    local c, hex = draw.colors, draw.hex
    local text = hex(c.ink)
    Nui:stylePush({button = {
        normal = hex(c.primary), hover = hex(c.primaryHover), active = hex(c.primaryDown),
        ['text normal'] = text,
        ['text hover'] = text, ['text active'] = text,
    }})
    local res = widgets.button((...))
    Nui:stylePop()
    return res
end

function ui:transOrgin()
    Nui:translate((WINDOW.nowW - WINDOW.w * WINDOW.scale) / 2, (WINDOW.nowH - WINDOW.h * WINDOW.scale) / 2)
    Nui:scale(WINDOW.scale, WINDOW.scale)
end

-- 兼容已有插件的 ui:edit 接口。
function ui:edit(kind,state)
    if S.current then
        local x,y,w,h=S.next()
        return require('src.ui.native').field(S.current,x,y,w,h,kind,state)
    end
    return require('src.ui.textField').edit(kind,state)
end

return ui
