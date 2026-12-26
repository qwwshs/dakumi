-- 音符图像统一绘制入口；未配置九宫格时保持原来的整图缩放。
local ThemeService = require('src.services.themeService')
local NineSlice = require('src.utils.nineSlice')

local NoteSkin = {}

-- 编辑区事件可传入曲线底色绘制函数，外部皮肤的九宫格配置优先。
function NoteSkin.draw(kind, image, x, y, width, height, angle, render, style)
    local slice = ThemeService:slice(kind)
    if render and not slice then return render(kind, x, y, width, height, style) end
    NineSlice.draw(image, x, y, width, height, slice, angle)
end

return NoteSkin
