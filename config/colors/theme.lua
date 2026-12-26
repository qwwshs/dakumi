-- 工作区与 Nuklear 共用的语义色。主题切换时就地更新，保留外部引用。
local palettes = {
    dark = {
        base = '#101218', panel = '#191C24', bar = '#1E222C', control = '#272D39',
        hover = '#333B4A', edge = '#343A49', subtle = '#252A35', field = '#11141B',
        text = '#F0F3FA', muted = '#A8B1C4', dim = '#8995AB', ink = '#0B2728',
        accent = '#65E4CF', bright = '#93F5DE', selected = '#1D393D', pressed = '#41BFAF',
        gold = '#F5D37A', red = '#FF9099', blue = '#7FB6FF', violet = '#B29BFF',
        danger = '#402530', cover = '#13212E',
    },
    light = {
        base = '#F3F5F9', panel = '#FFFFFF', bar = '#E9EDF4', control = '#E4EAF2',
        hover = '#D4DDEB', edge = '#C9D2DF', subtle = '#E6EAF0', field = '#F5F7FB',
        text = '#1C2636', muted = '#4B586F', dim = '#606D80', ink = '#FFFFFF',
        accent = '#087866', bright = '#0B8976', selected = '#D4F2EB', pressed = '#096455',
        gold = '#A3630B', red = '#B4384E', blue = '#266ABA', violet = '#7252BC',
        danger = '#FBE0E5', cover = '#13212E',
    }
}

local colors = {}
function colors.setTheme(mode)
    local hex = palettes[mode]
    for name, value in pairs(hex) do
        colors[name] = {tonumber(value:sub(2,3),16)/255, tonumber(value:sub(4,5),16)/255,
            tonumber(value:sub(6,7),16)/255, 1}
    end
    return {
        text = hex.text, window = hex.panel, header = hex.bar, border = hex.edge,
        button = hex.control, ['button hover'] = hex.hover, ['button active'] = hex.selected,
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
