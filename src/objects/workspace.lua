-- 工作区绘图工具。曲库与全屏预览共用按钮，编辑工具栏沿用 Nuklear。
local ui = {buttons = {}}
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
    love.graphics.rectangle('fill', x, y, w, h, r or 0)
end

function ui.outline(color, x, y, w, h, r)
    love.graphics.setColor(color)
    love.graphics.rectangle('line', x + 0.5, y + 0.5, w - 1, h - 1, r or 0)
end

-- 按 UTF-8 码点截断过长的曲名。
function ui.fit(font, str, w)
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
    ui.buttons, ui.hint = {}, nil
end

-- 只登记当前帧的控件。按绘制顺序从上到下命中，松开时仅触发按下的控件。
function ui.target(x, y, w, h, action, hint, drag)
    if not action and not drag then return false end
    local item = {x=x, y=y, w=w, h=h, action=action, drag=drag}
    table.insert(ui.buttons, item)
    if ui.inside(x, y, w, h) and not ui.modal then
        ui.hint = hint
        mouse.cursor = drag and 'sizewe' or 'hand'
        return true
    end
    return false
end

local function hovered()
    for i = #ui.buttons, 1, -1 do
        local b = ui.buttons[i]
        if ui.inside(b.x, b.y, b.w, b.h) then return b end
    end
end

function ui.press(button)
    if ui.modal then return true end
    if button ~= 1 then return false end
    ui.pressed = hovered()
    if ui.pressed and ui.pressed.drag then ui.pressed.drag(mouse.x, mouse.y) end
    return ui.pressed ~= nil
end

function ui.release(button, presses)
    if ui.modal then return true end
    if button ~= 1 or not ui.pressed then return false end
    local b = ui.pressed
    ui.pressed = nil
    if b.drag then b.drag(mouse.x, mouse.y)
    elseif ui.inside(b.x, b.y, b.w, b.h) then b.action(presses) end
    return true
end

function ui.button(x, y, w, h, icon, label, action, style, hint)
    local hot = ui.target(x, y, w, h, action, hint)
    ui.control(x, y, w, h, icon, label, style, hot, hot and ui.pressed, not action)
end

function ui.control(x, y, w, h, icon, label, style, hot, down, disabled)
    local bg, fg = c.control, c.text
    if style == 'primary' then
        bg, fg = hot and c.bright or c.accent, c.ink
    elseif style == 'danger' then
        bg, fg = hot and c.danger or nil, hot and c.red or c.muted
    elseif style == 'ghost' then
        bg, fg = hot and c.hover or nil, hot and c.text or c.muted
    elseif style == 'selected' then
        bg, fg = c.selected, c.accent
    elseif hot then
        bg = c.hover
    end
    if disabled then bg, fg = c.subtle, c.dim end
    if down then bg = style == 'primary' and c.pressed or c.edge end
    if bg then ui.box(bg, x, y, w, h, 6) end
    local center = x + w / 2
    if icon then
        ui.icon(icon, center - (label and (FONT.body:getWidth(label) + 8) / 2 or 0), y + h / 2, fg, 18)
        center = center + 13
    end
    if label then ui.text(label, center - (w - 8) / 2, y + h / 2, fg, FONT.body, w - 8, 'center') end
end

return ui
