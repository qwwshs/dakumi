-- 曲库页面只负责显示与交互，谱面操作统一走原有入口。
local ui = require 'src.objects.workspace'
local Audio = require 'src.services.audioService'
local Chart = require 'src.services.chartService'
local actions = require 'src.objects.menu.ui'
local view = {
    open = actions.chartTool[1].func,
    newChart = actions.chartTool[2].func,
    deleteChart = actions.chartTool[3].func,
}
local c = ui.colors
local layout = require 'config.layouts.menu'
local g = love.graphics
local function tr(key) return i18n:get(key) end

function view.toggle()
    if Audio:getSource() then Audio:toggle() end
end

local function import()
    require('src.objects.menu.picker'):open()
end

function view.importChart()
    require('src.objects.menu.picker'):open('chart')
end

local function header()
    ui.box(c.bar, 0, 0, WINDOW.w, layout.header)
    ui.brand(25, 36)
    ui.box(c.edge, 170, 19, 1, 34)
    ui.icon('grid', 206, 36, c.accent, 18)
    ui.text(tr('library'), 228, 36, c.text, FONT.label)
    local shift = #menu.chartTab == 0 and 170 or 0
    ui.button(984+shift, 16, 117, 40, 'book', tr('docs'), function() love.system.openURL(PATH.web.dakumi) end, 'ghost')
    ui.button(1106+shift, 16, 111, 40, 'github', 'GitHub', function() love.system.openURL(PATH.web.github) end, 'ghost')
    ui.box(c.edge, 1234+shift, 22, 1, 28)
    ui.button(1254+shift, 16, 150, 40, 'folder', tr('open library'), actions.fileTool[5].func)
    if #menu.chartTab > 0 then
        ui.button(1416, 16, 158, 40, 'import', tr('import audio'), import, 'primary')
    end
    ui.box(c.edge, 0, layout.header-1, WINDOW.w, 1)
end

-- 无封面时使用静态等高线，只生成一次画布。
local landscape, contourTheme
local function contours(x, y, w, h)
    if not landscape or contourTheme ~= settings.theme then
        contourTheme = settings.theme
        landscape = g.newCanvas(1200,420)
        g.push('all')
        g.setCanvas(landscape)
        g.origin()
        g.setScissor()
        g.clear(0,0,0,0)
        g.setLineWidth(1.45)
        for j = 0, 40 do
            local t = j / 40
            local path = {}
            for i = 0, 240 do
                local u = i / 240
                local fade = math.sin(u*math.pi)^0.8
                local v = 218 + fade * ((t-0.5)*169 + math.sin(u*10.6 + t*2.4)*71
                    + math.cos(u*17 - t*4)*39 + math.sin(u*5.5-0.6)*47)
                path[#path+1], path[#path+2] = u*1200, v
            end
            local a, b = c.blue, c.violet
            g.setColor(a[1]+(b[1]-a[1])*t, a[2]+(b[2]-a[2])*t, a[3]+(b[3]-a[3])*t, 0.94-0.5*t)
            g.line(path)
        end
        g.pop()
    end
    g.push('all')
    g.setColor(1,1,1)
    g.setBlendMode('alpha','premultiplied')
    g.draw(landscape,x,y,0,w/1200,h/420)
    g.pop()
end

local function empty()
    contours(162, 125, 1276, 341)
    ui.icon('logo',800,255,c.accent,90)
    ui.text(tr('first chart'),0,496,c.text,FONT.heading,WINDOW.w,'center')
    ui.text(tr('drop here'),0,549,c.muted,FONT.label,WINDOW.w,'center')
    ui.button(578,600,214,52,'import',tr('import audio'),import,'primary')
    ui.button(808,600,214,52,'chart',tr('import chart'),view.importChart)
    ui.text(tr('empty import hint'),0,690,c.dim,FONT.normal,WINDOW.w,'center')
end

local function cover()
    local b = layout.cover
    if bg then
        local w,h = bg:getDimensions()
        local scale = math.min(b.w/w,b.h/h)
        ui.box(c.field,b.x,b.y,b.w,b.h)
        g.setColor(1,1,1)
        g.draw(bg,b.x+(b.w-w*scale)/2,b.y+(b.h-h*scale)/2,0,scale,scale)
    else
        ui.box(c.cover,b.x,b.y,b.w,b.h,8)
        g.push('all')
        ui.clip(b.x+1,b.y+1,b.w-2,b.h-2)
        contours(b.x-100,b.y-5,b.w+180,b.h+55)
        g.pop()
        ui.icon('logo',b.x+42,b.y+36,c.accent,32)
    end
end

local function seek(x)
    local box = layout.spectrum
    local t = math.max(0,math.min(0.99999,(x-box.x)/box.w))
    Audio:seek(t * Audio:getRawDuration() + Chart:getOffset()/1000)
end

local function details()
    cover()
    local music = Audio:getSource()
    local x = 912
    ui.icon('music',x+9,136,c.accent,18)
    ui.text(music and getFileExtension(menu.musicPath):upper() or tr('Not music'),x+30,136,music and c.accent or c.red)
    ui.button(1424,117,134,38,'delete',tr('delete music'),actions.fileTool[3].func,'danger')
    ui.text(menu:songTitle(),x,187,c.text,FONT.heading,640)
    local artist = sanitizeUtf8(Chart:getInfoField('artist'))
    ui.text(artist ~= '' and artist or tr('unknown artist'),x,231,c.muted,FONT.label,635)
    if music then
        local box = layout.spectrum
        ui.button(x,270,50,50,Audio:isPlaying() and 'pause' or 'play',nil,view.toggle,'selected',tr('play pause') .. '    SPACE')
        local t, total = Audio:getAudioTime(), math.max(0.001,Audio:getRawDuration())
        local hot = ui.target(box.x,box.y,box.w,box.h+12,nil,tr('scrub'),seek)
        local y = box.y + box.h + 4
        ui.box(c.edge,box.x,y,box.w,3,1)
        ui.box(c.accent,box.x,y,box.w*t/total,3,1)
        g.circle('fill',box.x+box.w*t/total,y+1,hot and 6 or 4)
        ui.text(ui.time(t),box.x,y+23,c.muted,FONT.normal)
        ui.text(ui.time(total),box.x,y+23,c.muted,FONT.normal,box.w,'right')
    end
end

function view.draw()
    ui.begin()
    ui.box(c.base,0,0,WINDOW.w,WINDOW.h)
    header()
    if #menu.chartTab == 0 then empty() else details() end
end

function view.status()
    local y = layout.status
    ui.box(c.bar,0,y,WINDOW.w,WINDOW.h-y)
    ui.box(c.edge,0,y,WINDOW.w,1)
    ui.icon('folder',34,y+21,c.muted,17)
    ui.text(PATH.usersPath.chart,54,y+21,c.muted,FONT.normal)
    ui.text(ui.hint or (#menu.chartTab > 0 and tr('drop chart') or ''),layout.rail+50,y+21,c.muted,FONT.normal,900)
    ui.text('Dakumi   v' .. DAKUMI._VERSION,1340,y+21,c.dim,FONT.normal,230,'right')
end

return view
