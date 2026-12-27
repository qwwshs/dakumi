-- 工作区与 Nuklear 共用的语义色。主题切换时就地更新，保留外部引用。
local styles = {
    material = require 'config.colors.material',
    github = require 'config.colors.github',
    brutalist = require 'config.colors.brutalist',
    dakumi = require 'config.colors.dakumi',
}
local colors = {revision=0}
function colors.radius(radius)
    return math.min(colors.metrics.radius, radius or 0)
end

function colors.widgetStyle()
    local border = colors.metrics.border
    return {
        window = {rounding = 0},
        button = {rounding = colors.radius(16), border = border,
            ['text alignment'] = 'centered', ['image padding'] = {x=0,y=0}},
        edit = {rounding = colors.radius(8)}, combo = {rounding = colors.radius(8)},
        slider = {rounding = colors.radius(4)},
        scrollv = {rounding = colors.radius(3), ['rounding cursor'] = colors.radius(3)},
    }
end

function colors.setTheme(mode, style)
    colors.style = styles[style] and style or 'material'
    local preset = styles[colors.style]
    colors.metrics = preset
    colors.revision = colors.revision+1
    -- 曲线在深色和浅色卡片上分别使用亮青与深青，可由 workspace.curve 覆盖。
    colors.curve = mode=='light' and {0.02,0.43,0.49,1} or {0.4,0.85,0.9,1}
    local hex = preset.workspace[mode]
    for name, value in pairs(hex) do
        colors[name] = {tonumber(value:sub(2,3),16)/255, tonumber(value:sub(4,5),16)/255,
            tonumber(value:sub(6,7),16)/255, 1}
    end
    if preset.nuklear then return preset.nuklear[mode] end
    return {
        text = hex.text, window = hex.panel, header = hex.bar, border = hex.edge,
        button = hex.control, ['button hover'] = hex.hover, ['button active'] = hex.controlDown,
        toggle = hex.field, ['toggle hover'] = hex.hover, ['toggle cursor'] = hex.accent,
        select = hex.control, ['select hover'] = hex.hover, ['select active'] = hex.selected,
        slider = hex.control, ['slider cursor'] = hex.accent,
        ['slider cursor hover'] = hex.bright, ['slider cursor active'] = hex.pressed,
        property = hex.control, edit = hex.field, ['edit cursor'] = hex.accent,
        combo = hex.field, chart = hex.field, ['chart color'] = hex.accent,
        ['chart color highlight'] = hex.gold, scrollbar = hex.panel,
        ['scrollbar cursor'] = hex.edge, ['scrollbar cursor hover'] = hex.dim,
        ['scrollbar cursor active'] = hex.accent, ['tab header'] = hex.bar
    }
end
colors.setTheme('dark')
return colors
