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
    love.graphics.rectangle('fill', x, y, w, h, c.radius(r))
end

function ui.outline(color, x, y, w, h, r)
    love.graphics.setColor(color)
    love.graphics.rectangle('line', x + 0.5, y + 0.5, w - 1, h - 1, c.radius(r))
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
    ui.control(x, y, w, h, icon, label, style, hot, hot and ui.pressed and ui.pressed.x == x and ui.pressed.y == y, not action)
end

function ui.control(x, y, w, h, icon, label, style, hot, down, disabled)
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
    if c.style == 'github' and style ~= 'ghost' then
        if style == 'danger' and not disabled then
            if hot or down then fg = c.ink else bg = c.control end
        end
        local border = hot and c.dim or c.edge
        if style == 'primary' and not disabled then border = c.primaryHover end
        ui.box(border,x,y,w,h,6)
        ui.box(bg,x+1,y+1,w-2,h-2,5)
    elseif c.style == 'brutalist' and style ~= 'ghost' then
        local offset = down and 2 or 0
        if not down and not disabled then ui.box(c.text,x+3,y+3,w-3,h-3) end
        x,y,w,h = x+offset,y+offset,w-3,h-3
        ui.box(disabled and c.dim or style == 'danger' and c.red or c.text,x,y,w,h)
        ui.box(bg or c.control,x+2,y+2,w-4,h-4)
    elseif bg then
        ui.box(bg, x, y, w, h, math.min(w, h) / 2)
    end
    local center = x + w / 2
    if icon then
        ui.icon(icon, center - (label and (FONT.body:getWidth(label) + 8) / 2 or 0), y + h / 2, fg, 18)
        center = center + 13
    end
    if label then ui.text(label, center - (w - 8) / 2, y + h / 2, fg, FONT.body, w - 8, 'center') end
end

return ui
