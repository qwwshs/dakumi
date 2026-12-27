local widgets = require 'src.ui.widgets'
--nil界面
local Gnil = group:new('nil')
Gnil.type = "nil"
local draw = require 'src.objects.workspace'
local pages = {'track','settings','event groups','custom transitions'}
local pageTitles = {['event groups']='event_group.title',['custom transitions']='custom_trans.title'}
local function heading(name)
    Nui:layoutRow('dynamic', 36, 1)
    if FONT then Nui:styleSetFont(FONT.body) end
    Nui:label(i18n:get(name), 'left', draw.hex(draw.colors.accent))
    if FONT then Nui:styleSetFont(FONT.normal) end
end

function Gnil:Nui()
    heading('project')
    Nui:layoutRow('dynamic', sidebar.layout.uiH, 1)
    if widgets.button(i18n:get('chart info')) then sidebar:to('chart info') end
    Nui:layoutRow('dynamic', sidebar.layout.uiH, 2)
    for _, name in ipairs(pages) do
        if widgets.button(i18n:get(pageTitles[name] or name)) then sidebar:to(name) end
    end

    heading('tools')
    Nui:layoutRow('dynamic', sidebar.layout.uiH, 2)
    -- 让扩展自行提供入口，按插件层号排列。
    self('Nui')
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

    Nui:stylePush({['window'] = {
        ['background'] = '#00000000',
        ['fixed background'] = '#00000000',
        ['border color'] = '#00000000',
        ['padding'] = {x = links.padding, y = links.padding},
    }})
    local opened = Nui:windowBegin('sidebar-quick-links', x, y, width, height)
    if opened then
        Nui:layoutRow('dynamic', links.button, 2)
        if ui:imageButton(isImage.dakumi) then
            messageBox:add('dakumi')
            love.system.openURL(PATH.web.dakumi)
        end
        if Nui:widgetIsHovered() then Nui:tooltip(i18n:get('dakumi')) end
        if ui:imageButton(isImage.github) then
            messageBox:add('github')
            love.system.openURL(PATH.web.github)
        end
        if Nui:widgetIsHovered() then Nui:tooltip(i18n:get('github')) end
    end
    Nui:windowEnd()
    Nui:stylePop()
end

return Gnil
