-- 只调整工作区的内置音符。演示模式、替换过的贴图和九宫格沿用素材本身。
local NoteSkin = require 'src.services.noteSkin'
local draw = require 'src.objects.workspace'
local base, skin = {}, {}

function skin.capture(images)
    for _, kind in ipairs({'note','wipe','hold_head','hold_body','hold_tail'}) do
        base[images[kind]], base[images[kind..'2']] = true, true
    end
end

local function note(kind, x, y, w, h)
    if w < 0 then x, w = x+w, -w end
    if w < 1 or h <= 0 then return end
    local color = play.colors[kind] or play.colors.hold
    local pad = math.min(4, w*0.08)
    x, w = x+pad, w-pad*2
    local g = love.graphics
    if kind == 'hold_body' then
        g.setColor(color[1],color[2],color[3],0.28)
        g.rectangle('fill',x,y,w,h)
        g.setColor(color[1],color[2],color[3],0.64)
        g.rectangle('fill',x,y,2,h)
        g.rectangle('fill',x+w-2,y,2,h)
        return
    end
    local cap = math.min(h, math.max(6, math.floor(h*0.23)))
    local top = kind == 'hold_tail' and y or y+h-cap
    if kind == 'hold_tail' or kind == 'hold_head' then
        g.setColor(color[1],color[2],color[3],0.28)
        g.rectangle('fill', x,y,w,h)
    end
    draw.box(color, x, top, w, cap, math.min(3,w/2))
    g.setColor(1,1,1,0.5)
    g.rectangle('fill', x+pad, top+1, w-pad*2, 1)
    if kind == 'wipe' and w > 16 then
        local cx, cy = x+w/2, top+cap/2
        g.setColor(0.27,0.18,0,0.75)
        local oldWidth = g.getLineWidth()
        g.setLineWidth(2)
        g.line(cx-5,cy+2, cx,cy-2, cx+5,cy+2)
        g.setLineWidth(oldWidth)
    end
end

function skin.draw(kind, image, x, y, w, h, angle)
    local renderer = not demo.open and base[image] and note or nil
    if not renderer then return NoteSkin.draw(kind, image, x, y, w, h, angle) end
    local r,g,b,a = love.graphics.getColor()
    NoteSkin.draw(kind, image, x, y, w, h, angle, renderer)
    love.graphics.setColor(r,g,b,a)
end

local function eventPart(kind, x, y, w, h, color)
    if h <= 0 then return end
    love.graphics.setColor(color[1],color[2],color[3],0.20)
    love.graphics.rectangle('fill', x+3, y, w-6, h)
end

-- 以曲线和端点颜色区分事件，限制数字宽度，短事件只显示起点。
function skin.event(view, e, x, w, y, y2, offset, scale)
    local color = play.colors.eventInDemo[e:getType()] or play.colors.hold
    local g, h = love.graphics, y-y2
    local start, finish = e:getFrom(), e:getTo()
    g.push('all')
    -- 端点锚在谱面实际起止位置。短事件裁掉相交部分，不挪动自定义贴图。
    local cap = settings.note_height
    local function part(kind, image, top, height)
        if height <= 0 then return end
        g.setColor(1,1,1,1)
        if h < 2*cap then
            g.push('all')
            draw.clip(x, kind == 'hold_head' and y-h/2 or y2, w, math.max(0,h/2))
        end
        NoteSkin.draw(kind, image, x, top, w, height, nil, base[image] and eventPart, color)
        if h < 2*cap then g.pop() end
    end
    part('hold_head', view.ui_hold, y-cap, cap)
    part('hold_body', view.ui_hold_body, y2+cap, h-2*cap)
    part('hold_tail', view.ui_hold_tail, y2, cap)
    if h > 1 and scale ~= 0 then
        local points, steps = {}, math.max(1,math.min(64,math.ceil(h/5)))
        for k=0,steps do
            local t = k/steps
            local v = start + fEvent:getTrans(e, t)*(finish-start)
            points[#points+1] = x+5 + math.max(0, math.min(1,(v+offset)/scale))*(w-10)
            points[#points+1] = y-h*t
        end
        g.setColor(color)
        g.setLineWidth(2)
        g.setLineJoin('bevel')
        g.line(points)
    end
    local function label(value, top)
        draw.box(color,x+3,top,w-6,19,3)
        local number = tostring(math.roundToPrecision(value, 100))
        if FONT.normal:getWidth(number) > w-9 then number = string.format('%.3g', value) end
        draw.text(number,x+4,top+9,{0.05,0.09,0.15,1},FONT.normal,w-8,'center')
    end
    if h >= 42 then label(finish,y2) end
    if h >= 19 then label(start,y-19) else draw.box(color,x+3,y-3,w-6,3,1) end
    g.pop()
end
return skin
