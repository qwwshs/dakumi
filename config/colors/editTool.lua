local palette = require 'config.colors.theme'
local colors = {}

function colors.setTheme()
    colors.sliderLine = {unpack(palette.edge)}
    colors.slider = {unpack(palette.field)}
    colors.progress = {unpack(palette.accent)}
end

colors.setTheme()
return colors
