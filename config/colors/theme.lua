-- 工作区与 Nuklear 共用的语义色。主题切换时就地更新，保留外部引用。
local palettes = {
    dark = {
        base = '#101217', panel = '#1B1D24', bar = '#22252E', control = '#2B2F3B',
        hover = '#393F50', edge = '#383E4E', subtle = '#272B36', field = '#14161E',
        text = '#F3F4F9', muted = '#B4BACE', dim = '#959DB4', ink = '#0B1533',
        accent = '#91B2FF', bright = '#B5CEFF', selected = '#293D68', pressed = '#7298EF',
        gold = '#FFBD87', red = '#FF969D', blue = '#77D8DB', violet = '#C2A3FA',
        danger = '#462930', cover = '#151C34',
    },
    light = {
        base = '#F1F3F8', panel = '#FFFFFF', bar = '#E9EDF6', control = '#E6EAF3',
        hover = '#D9E0EF', edge = '#CCD2E2', subtle = '#EAEDF5', field = '#F6F7FC',
        text = '#1B2234', muted = '#4B566E', dim = '#606D84', ink = '#FFFFFF',
        accent = '#315ACA', bright = '#4068D8', selected = '#DAE5FF', pressed = '#2347AA',
        gold = '#A94D18', red = '#B63850', blue = '#046F7A', violet = '#7450B5',
        danger = '#FCE2E5', cover = '#DDE6FC',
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
