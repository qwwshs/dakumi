-- 工作区与 Nuklear 共用的语义色。主题切换时就地更新，保留外部引用。
local palettes = {
    dark = {
        base = '#141218', panel = '#1D1B20', bar = '#211F26', field = '#2B2930',
        control = '#36343B', hover = '#45424B', controlDown = '#504D57',
        edge = '#49454F', subtle = '#29272E', text = '#E6E0E9', muted = '#CAC4D0',
        dim = '#A49EAC', accent = '#D0BCFF', bright = '#EADDFF', pressed = '#B69DF8',
        primary = '#D0BCFF', primaryHover = '#C3AFF1', primaryDown = '#B9A4EB', ink = '#381E72',
        selected = '#4A4458', selectedHover = '#575065', selectedDown = '#645C73', onSelected = '#E8DEF8',
        red = '#FFB4AB', danger = '#4C292B', dangerDown = '#663435',
        gold = '#F5C37E', blue = '#A8C7FA', violet = '#D0BCFF', cover = '#272036',
    },
    light = {
        base = '#FEF7FF', panel = '#F7F2FA', bar = '#F3EDF7', field = '#ECE6F0',
        control = '#E8E1ED', hover = '#DED7E6', controlDown = '#D2CADB',
        edge = '#CAC4D0', subtle = '#EDE7F0', text = '#1D1B20', muted = '#49454F',
        dim = '#67616E', accent = '#6750A4', bright = '#8065BC', pressed = '#4F378B',
        primary = '#6750A4', primaryHover = '#735EAB', primaryDown = '#7A66AF', ink = '#FFFFFF',
        selected = '#E8DEF8', selectedHover = '#DBD1EC', selectedDown = '#D0C5E2', onSelected = '#1D192B',
        red = '#B3261E', danger = '#FFE9E6', dangerDown = '#FFDAD6',
        gold = '#885218', blue = '#405F91', violet = '#6750A4', cover = '#EADDFF',
    }
}

local dakumi = require 'config.colors.dakumi'
local styles = {
    dakumi = dakumi.workspace,
    material = palettes,
    github = {
        dark = {
            base='#0D1117', panel='#151B23', bar='#010409', field='#0D1117',
            control='#212830', hover='#2A313C', controlDown='#343C46',
            edge='#3D444D', subtle='#161B22', text='#F0F6FC', muted='#B1BAC4',
            dim='#9198A1', accent='#58A6FF', bright='#79C0FF', pressed='#388BFD',
            primary='#238636', primaryHover='#27893A', primaryDown='#196C2E', ink='#FFFFFF',
            selected='#122D4C', selectedHover='#183E66', selectedDown='#1F4975', onSelected='#79C0FF',
            red='#FF7B72', danger='#B62324', dangerDown='#8E1519',
            gold='#D29922', blue='#4493F8', violet='#BC8CFF', cover='#0D1929',
        },
        light = {
            base='#FFFFFF', panel='#F6F8FA', bar='#F6F8FA', field='#FFFFFF',
            control='#F6F8FA', hover='#EFF2F5', controlDown='#E6EAEE',
            edge='#D1D9E0', subtle='#F6F8FA', text='#1F2328', muted='#47515C',
            dim='#59636E', accent='#0969DA', bright='#218BFF', pressed='#0550AE',
            primary='#1A7F37', primaryHover='#197232', primaryDown='#116329', ink='#FFFFFF',
            selected='#DDF4FF', selectedHover='#C8E8FF', selectedDown='#B6E3FF', onSelected='#0550AE',
            red='#CF222E', danger='#CF222E', dangerDown='#A40E26',
            gold='#9A6700', blue='#0969DA', violet='#8250DF', cover='#EAF5FF',
        },
    },
    brutalist = {
        dark = {
            base='#101010', panel='#1B1B1B', bar='#080808', field='#121212',
            control='#282828', hover='#414141', controlDown='#575757',
            edge='#DADAD4', subtle='#323232', text='#FFFDF4', muted='#D6D6CF',
            dim='#ADADA7', accent='#FFE033', bright='#FFF28A', pressed='#FFAD00',
            primary='#FFE033', primaryHover='#FFEF83', primaryDown='#FFB800', ink='#101010',
            selected='#253F9D', selectedHover='#304DB3', selectedDown='#1F3282', onSelected='#FFFFFF',
            red='#FF8582', danger='#58191D', dangerDown='#421115',
            gold='#FFB800', blue='#5482FF', violet='#FF69B4', cover='#191940',
        },
        light = {
            base='#FFFCED', panel='#F3F0E2', bar='#FFFFFF', field='#FFFFFF',
            control='#FFFFFF', hover='#FFF3A8', controlDown='#FFD955',
            edge='#111111', subtle='#E5E1D4', text='#101010', muted='#343434',
            dim='#5F5D56', accent='#1739B8', bright='#3452D1', pressed='#0B2389',
            primary='#FFE033', primaryHover='#FFEF83', primaryDown='#FFB800', ink='#101010',
            selected='#B9CDFF', selectedHover='#A9BFFF', selectedDown='#94B0FF', onSelected='#101010',
            red='#B60721', danger='#FFD8D4', dangerDown='#FFB9AE',
            gold='#815100', blue='#1739B8', violet='#CB0065', cover='#D5DFFF',
        },
    },
}

local colors = {}
function colors.radius(radius)
    if colors.style == 'brutalist' or colors.style == 'dakumi' then return 0 end
    if colors.style == 'github' then return math.min(6, radius or 0) end
    return radius or 0
end

function colors.widgetStyle()
    local border = colors.style == 'brutalist' and 2 or colors.style == 'github' and 1 or 0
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
    local hex = styles[colors.style][mode]
    for name, value in pairs(hex) do
        colors[name] = {tonumber(value:sub(2,3),16)/255, tonumber(value:sub(4,5),16)/255,
            tonumber(value:sub(6,7),16)/255, 1}
    end
    if colors.style == 'dakumi' then return dakumi.nuklear[mode] end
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
