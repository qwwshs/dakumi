-- 工作区绘图工具。曲库与全屏预览共用按钮，编辑工具栏沿用 Nuklear。
local button = require 'src.ui.button'
local pointer = require('src.ui.context').new()
local ui = {pointer=pointer}
local input = require 'src.utils.input'
local Theme = require 'src.services.themeService'
local c = require 'config.colors.theme'
ui.colors = c

function ui.hex(color)
    return string.format('#%02X%02X%02X', math.floor(color[1]*255+0.5),
        math.floor(color[2]*255+0.5), math.floor(color[3]*255+0.5))
end

function ui.clip(x, y, w, h)
    local sx, sy = love.graphics.transformPoint(x, y)
    love.graphics.intersectScissor(sx, sy, w * WINDOW.scale, h * WINDOW.scale)
end

function ui.box(color, x, y, w, h, r)
    love.graphics.setColor(color)
    love.graphics.rectangle('fill', x, y, w, h, c.radius(r))
end

function ui.outline(color, x, y, w, h, r)
    love.graphics.setColor(color)
    love.graphics.rectangle('line', x + 0.5, y + 0.5, w - 1, h - 1, c.radius(r))
end

-- 按 UTF-8 码点截断过长的曲名。
local function truncate(font, str, w)
    if font:getWidth(str) <= w then return str end
    local low, high = 0, utf8.len(str)
    while low < high do
        local m = math.ceil((low + high) / 2)
        if font:getWidth(str:sub(1, utf8.offset(str, m + 1) - 1) .. '…') <= w then
            low = m
        else
            high = m - 1
        end
    end
    return str:sub(1, utf8.offset(str, low + 1) - 1) .. '…'
end

-- 按字体缓存最近的截断结果。限制条数，避免播放时间与动态数值持续占用内存。
local fitted=setmetatable({}, {__mode='k'})
function ui.fit(font,str,w)
    local cache=fitted[font]
    if not cache or cache.count>=256 then
        cache={count=0,entries={}}
        fitted[font]=cache
    end
    local entry=cache.entries[str]
    if entry and entry.width==w then return entry.text end
    local text=truncate(font,str,w)
    if not entry then cache.count=cache.count+1 end
    cache.entries[str]={width=w,text=text}
    return text
end

-- 单行文本以 y 为垂直中心。
function ui.text(str, x, y, color, font, w, align)
    font = font or FONT.body
    str = tostring(str):gsub('[\r\n\t]', ' ')
    if w then
        str = ui.fit(font, str, w)
        if align == 'right' then x = x + w - font:getWidth(str)
        elseif align == 'center' then x = x + (w - font:getWidth(str)) / 2 end
    end
    love.graphics.setColor(color or c.text)
    love.graphics.print(str, font, math.floor(x + 0.5), math.floor(y - font:getHeight() / 2 + 0.5))
end

function ui.time(seconds, precise)
    local ms = math.floor(math.max(0, seconds) * 1000)
    local s = string.format('%02d:%02d', math.floor(ms / 60000), math.floor(ms / 1000) % 60)
    return precise and s .. string.format('.%03d', ms % 1000) or s
end

function ui.key(name)
    return table.concat(input:getBinding(name) or {}, '+'):upper()
end

function ui.inside(x, y, w, h)
    return mouse.x >= x and mouse.x < x + w and mouse.y >= y and mouse.y < y + h
end

function ui.icon(name, x, y, color, size)
    local icons = require 'src.objects.icons'
    if name == 'play' or name == 'pause' or name == 'save' or name == 'github' or name == 'close' then
        color = Theme:iconColor(settings.theme, name) or color
    end
    love.graphics.push('all')
    love.graphics.translate(x, y)
    love.graphics.scale((size or 20) / 20)
    love.graphics.setColor(color)
    love.graphics.setLineWidth(1.7)
    love.graphics.setLineJoin('bevel')
    icons[name](size or 20)
    love.graphics.pop()
end

function ui.brand(x, y)
    ui.icon('logo', x + 16, y, c.accent, 32)
    ui.text('Dakumi', x + 40, y, c.text, FONT.brand)
end

function ui.begin()
    pointer:begin()
    ui.hint = nil
end

-- 只登记当前帧的控件。按绘制顺序从上到下命中，松开时仅触发按下的控件。
function ui.target(x, y, w, h, action, hint, drag)
    if not action and not drag then return false end
    pointer:add(x..':'..y..':'..(hint or ''),x,y,w,h,nil,action,drag)
    if ui.inside(x, y, w, h) and not ui.modal then
        ui.hint = hint
        mouse.cursor = drag and 'sizewe' or 'hand'
        return true
    end
    return false
end

function ui.press(button)
    if ui.modal then pointer:cancel(); return true end
    return button == 1 and pointer:press(mouse.x,mouse.y)
end

function ui.release(button, presses)
    if ui.modal then pointer:cancel(); return true end
    return button == 1 and pointer:release(mouse.x,mouse.y,presses)
end

function ui.button(x, y, w, h, icon, label, action, style, hint)
    local hot = ui.target(x, y, w, h, action, hint)
    ui.control(x, y, w, h, icon, label, style, hot, hot and pointer.pressed and pointer.pressed.x == x and pointer.pressed.y == y, not action)
end

function ui.control(x, y, w, h, icon, label, style, hot, down, disabled)
    local fg
    x,y,w,h,fg = button(ui,x,y,w,h,style,hot,down,disabled)
    local center = x + w / 2
    if icon then
        ui.icon(icon, center - (label and (FONT.body:getWidth(label) + 8) / 2 or 0), y + h / 2, fg, 18)
        center = center + 13
    end
    if label then ui.text(label, center - (w - 8) / 2, y + h / 2, fg, FONT.body, w - 8, 'center') end
end

return ui
