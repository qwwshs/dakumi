local widgets = require 'src.ui.widgets'
local sidebar = group:new('sidebar')
local draw = require 'src.objects.workspace'
local ChartService = require('src.services.chartService')
local KeyCapture = require('src.services.keyCapture')
sidebar.layout = require 'config.layouts.sidebar'

sidebar.displayed_content = "nil" --现在所在的界面
sidebar.incoming = {}             --传入的参数


function sidebar:to(ty, ...)      -- 更变房间
    if ty == 'preference' then ty = 'chart info' end -- 旧插件入口也打开合并后的页面
    if ty == 'nil' and ChartService:isEditingEventGroup() then
        ty = 'event groups'
    end
    local g_l = self:getGroup(self.displayed_content)
    
    if g_l and type(g_l.leave) == 'function' then
        g_l:leave()
    end
    self.incoming = { ... }
    self.displayed_content = ty
    log("Sidebar to " .. ty)
    local g = self:getGroup(self.displayed_content)
    if not g then
        log("Sidebar group " .. ty .. " not found!")
        self.displayed_content = "nil"
        return
    end
    if type(g.to) == 'function' then
        g:to(...)
    elseif type(g.load) == 'function' then
        -- 没有 to 的页面（谱面信息 / 偏好等）在进入时用 load 从数据整体刷新：
        -- 否则撤销、重做或其它入口改动数据后，页面会一直显示进入前残留的旧值
        g:load()
    end
end

function sidebar:room_type(type) -- 房间状态判定
    return type == sidebar.displayed_content
end

function sidebar:load()
    self('load')
end

function sidebar:update(dt)
    self('update', dt)
    local layout = self.layout
    local g = self:getGroup(self.displayed_content)
    local home = self.displayed_content == 'nil'
    local height = layout.h - layout.headerH
    if home then height = height - layout.links.button - 2*(layout.links.padding+layout.links.margin) end
    Nui:stylePush({window={padding={x=14, y=10}, spacing={x=8,y=layout.rowGap}}})
    local flags = g and g.NuiList and {'background'} or {'scrollbar','background'}
    local opened = Nui:windowBegin('inspector-'..self.displayed_content,
        layout.x+1, layout.y+layout.headerH, layout.w-1, height, unpack(flags))
    if opened then
        widgets.begin(self.displayed_content,{x=layout.x,y=layout.y+layout.headerH,w=layout.w,h=height})
        if not home then
            local hasAction = g and g.headerAction
            Nui:layoutRow('dynamic', 30, hasAction and {0.30,0.36,0.34} or {0.30,0.70})
            local back = widgets.button('<  '..i18n:get('break'))
            if hasAction then
                Nui:label('')
                g:headerAction()
            else
                Nui:label('Esc', 'right')
            end
            if back or (not KeyCapture:isActive() and Nui:windowIsHovered()
                and require('src.utils.input'):getUIKeyboard()['escape']) then
                if not g.nowBreak or g:nowBreak() ~= false then
                    self:to(g.breakroom or 'nil')
                    g = self:getGroup(self.displayed_content)
                end
            end
        end
        if g and g.Nui then
            g:Nui()
            if g.NuiList and self:getGroup(self.displayed_content) == g then
                -- 让列表占满固定表单下方的剩余空间，折叠筛选或切换条件时自动重算。
                local _, top, _, h = Nui:windowGetContentRegion()
                local _, nextY = Nui:widgetBounds()
                Nui:layoutRow('dynamic', math.max(1, top+h-nextY-layout.rowGap), 1)
                local x, y, w, listH = Nui:widgetBounds()
                g.listBounds = {x=x,y=y,w=w,h=listH}
                if Nui:groupBegin(g.listName, 'scrollbar', 'border') then
                    widgets.begin(self.displayed_content..'.list',g.listBounds)
                    g:NuiList()
                    Nui:groupEnd()
                end
                if g.applyPendingWheel then g:applyPendingWheel() end
            end
        end
    end
    widgets.finish()
    Nui:windowEnd()
    Nui:stylePop()

    if opened and g and g.NuiNext and self:getGroup(self.displayed_content) == g then
        g:NuiNext()
    end
end

function sidebar:draw()
    local c, ly = draw.colors, self.layout
    local home = self.displayed_content == 'nil'
    local title = home and 'inspector' or self.displayed_content
    love.graphics.push('all')
    draw.box(c.panel, ly.x, ly.y, ly.w, ly.h)
    draw.box(c.bar, ly.x, ly.y, ly.w, ly.headerH)
    draw.box(c.edge, ly.x, ly.y, 1, ly.h)
    draw.box(c.edge, ly.x, ly.y+ly.headerH-1, ly.w, 1)
    draw.icon('layers', ly.x+26, ly.y+ly.headerH/2, c.accent, 22)
    draw.text(i18n:get(title), ly.x+48, ly.y+ly.headerH/2, c.text, FONT.label, ly.w-152)
    draw.text(love.timer.getFPS()..' FPS', ly.x+ly.w-104, ly.y+ly.headerH/2, c.muted, FONT.normal, 84, 'right')
    if home then
        draw.box(c.edge, ly.x+16, ly.y+ly.h-67, ly.w-32, 1)
        draw.text('Dakumi   v'..DAKUMI._VERSION, ly.x+18, ly.y+ly.h-34, c.dim, FONT.normal)
    end
    love.graphics.pop()
    self('draw')
end

function sidebar:keypressed(key)
    self('keypressed', key)
end

function sidebar:wheelmoved(x, y)
    if mouse.x < self.layout.x then --限制范围
        return
    end
    self('wheelmoved', x, y)
end

function sidebar:mousepressed(x, y, button, istouch, presses)
    self('mousepressed', x, y, button, istouch, presses)
end

function sidebar:mousereleased(x, y, button, istouch, presses)
    self('mousereleased', x, y, button, istouch, presses)
end

sidebar:addGroup(require 'src.objects.sidebar.nil')
sidebar:addGroup(require 'src.objects.sidebar.track')
sidebar:addGroup(require 'src.objects.sidebar.track_edit')
sidebar:addGroup(require 'src.objects.sidebar.settings')
sidebar:addGroup(require 'src.objects.sidebar.preference')
sidebar:addGroup(require 'src.objects.sidebar.chart_info')
sidebar:addGroup(require 'src.objects.sidebar.event')
sidebar:addGroup(require 'src.objects.sidebar.note')
sidebar:addGroup(require 'src.objects.sidebar.events')
sidebar:addGroup(require 'src.objects.sidebar.event_groups')
sidebar:addGroup(require 'src.objects.sidebar.custom_trans')
require('src.objects.sidebar.chart_notifications')(sidebar, ChartService, require('src.utils.eventBus'))
return sidebar
