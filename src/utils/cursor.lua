-- 所有控件提交本帧需要的光标，最终样式变化时才调用系统。
local cursor = {current = '', cache = {}}

function cursor:apply(style)
    style = style or ''
    if self.current == style then return end
    if love.mouse.isCursorSupported and not love.mouse.isCursorSupported() then return end
    if style == '' then
        love.mouse.setCursor()
    else
        self.cache[style] = self.cache[style] or love.mouse.getSystemCursor(style)
        love.mouse.setCursor(self.cache[style])
    end
    self.current = style
end

return cursor
