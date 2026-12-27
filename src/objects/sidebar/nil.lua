local S=require 'src.ui.surface'
local widgets = require 'src.ui.widgets'
--nil界面
local Gnil = group:new('nil')
Gnil.type = "nil"
local draw = require 'src.objects.workspace'
local pages = {'track','settings','event groups','custom transitions'}
local pageTitles = {['event groups']='event_group.title',['custom transitions']='custom_trans.title'}
local function heading(name)
    S.row(36, 1)
    if FONT then S.current.font=FONT.body end
    S.label(i18n:get(name), 'left', draw.hex(draw.colors.accent))
    if FONT then S.current.font=FONT.normal end
end

function Gnil:Nui()
    heading('project')
    S.row(sidebar.layout.uiH, 1)
    if widgets.button(i18n:get('chart info')) then sidebar:to('chart info') end
    S.row(sidebar.layout.uiH, 2)
    for _, name in ipairs(pages) do
        if widgets.button(i18n:get(pageTitles[name] or name)) then sidebar:to(name) end
    end

    heading('tools')
    S.row(sidebar.layout.uiH, 2)
    -- 让扩展自行提供入口，按插件层号排列。
    local p=S.current
    local r={x=p.x,y=p.y,w=p.w,h=S.remaining()}
    S.current=nil
    require('src.ui.native').plugin('sidebar-tools',r,2,function() self('Nui') end)
    S.current=p
end

-- 独立小窗口固定在侧边栏右下角，不受上方列表滚动位置影响。
function Gnil:NuiNext()
    if sidebar.displayed_content ~= 'nil' then return end
    local layout = sidebar.layout
    local links = layout.links
    local width = links.button * 2 + links.gap + links.padding * 2
    local height = links.button + links.padding * 2
    local x = layout.x + layout.w - width - links.margin
    local y = layout.y + layout.h - height - links.margin

    S.begin('sidebar-quick-links',{x=x,y=y,w=width,h=height},{px=links.padding,py=links.padding,dx=links.gap})
    S.row(links.button,2)
    if ui:imageButton(isImage.dakumi) then
        messageBox:add('dakumi')
        love.system.openURL(PATH.web.dakumi)
    end
    if ui:imageButton(isImage.github) then
        messageBox:add('github')
        love.system.openURL(PATH.web.github)
    end
    S.finish()
end

return Gnil
