local S=require 'src.ui.surface'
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
    local page=self.displayed_content
    local area={x=layout.x+1,y=layout.y+layout.headerH,w=layout.w-1,h=height}
    local scroll=g and g.builtin and not g.NuiList and not home
    local headerH=30+layout.rowGap+10
    if not home then
        S.begin('inspector-nav-'..page,{x=area.x,y=area.y,w=area.w,h=headerH},{px=14,py=10})
        local hasAction=g and g.headerAction
        S.row(30,hasAction and {0.30,0.36,0.34} or {0.30,0.70})
        local back=widgets.button('<  '..i18n:get('break'))
        if hasAction then S.label(''); g:headerAction() else S.label('Esc','right') end
        if back or (not KeyCapture:isActive() and draw.inside(area.x,area.y,area.w,area.h)
            and require('src.utils.input'):getUIKeyboard()['escape']) then
            if not g.nowBreak or g:nowBreak()~=false then self:to(g.breakroom or 'nil') end
        end
        S.finish()
        area.y,area.h=area.y+headerH,area.h-headerH
    end
    local panel=S.begin('inspector-'..page,area,{px=14,py=home and 10 or 0,gap=layout.rowGap,scroll=scroll})
    if g and g.Nui and self.displayed_content==page then
        if g.builtin then
            g:Nui()
        else
            local region={x=panel.x,y=panel.y,w=panel.w,h=S.remaining()}
            S.finish()
            require('src.ui.native').plugin('plugin-'..page,region,1,function() g:Nui() end)
            if g.NuiNext then g:NuiNext() end
            return
        end
        if g.NuiList and self.displayed_content==page then
            g.listBounds={x=panel.x,y=panel.y,w=panel.w,h=S.remaining()}
            S.begin(g.listName,g.listBounds,{scroll=true,step=g.layout.uiH or 32,
                px=4,py=4,gap=layout.rowGap,dx=4,border=draw.colors.edge})
            g:NuiList()
            S.finish()
        end
    end
    S.finish()
    if g and g.NuiNext and self.displayed_content==page then g:NuiNext() end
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
-- 内置面板使用自研布局。此后由插件注册的页面使用兼容宿主。
for _,name in ipairs({'nil','track','track edit','settings','preference','chart info','event',
    'note','events','event groups','custom transitions'}) do
    local page=sidebar:getGroup(name)
    if page then page.builtin=true end
end
require('src.objects.sidebar.chart_notifications')(sidebar, ChartService, require('src.utils.eventBus'))
return sidebar
