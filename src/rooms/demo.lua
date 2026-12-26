local demo = group:new('demo') --演示界面
local ThemeService = require('src.services.themeService')
demo.layout = require 'config.layouts.demo'
demo.colors = require 'config.colors.demo'
demo.open = false              --演示界面开关
local draw = require 'src.objects.workspace'

function demo:toggle(fromToolbar)
    self.open = not self.open
    self.showUntil = fromToolbar and elapsed_time+2 or 0
    if self.open then self('opened') end
end

function demo:keypressed(key)
    if input('demo') then self:toggle() end
    --特别的
    if input('play') and demo.open then
        musicPlay:click()
    end
    self('keypressed', key)
end

function demo:draw()
    if not self.open then
        return
    end
    local demoColor = ThemeService:editorColor(settings.theme, 'demo_background')
    if demoColor or settings.theme == 'light' then
        love.graphics.setColor(demoColor or {0, 0, 0, 1})
        love.graphics.rectangle('fill', self.layout.x, self.layout.y, self.layout.w, self.layout.h)
    end
    love.graphics.setColor(1, 1, 1, settings.bg_alpha / 100)

    if bg then -- 背景存在就显示

        local bg_width, bg_height = bg:getDimensions() -- 得到宽高
        local bg_scale_h = 1 / bg_height * WINDOW.h
        local bg_scale_w = 1 / bg_height * WINDOW.h
        if demo.open then
            bg_scale_h = 1 / bg_height * WINDOW.h
            bg_scale_w = 1 / bg_height * WINDOW.h / (1 / (self.layout.w / WINDOW.w))
        end

        love.graphics.draw(bg, self.layout.x + self.layout.w / 2 - (bg_width * bg_scale_w) / 2, 0, 0, bg_scale_w, bg_scale_h) --居中显示
    end
    self('draw')
end

function demo:update(dt)
    if not self.open then
        return
    end
    self('update', dt)
    -- 鼠标打开预览时短暂提示入口，移回左上角可再次显示。
    local rect = self.layout.backButton
    if elapsed_time < (self.showUntil or 0) or draw.inside(0,0,rect.x+rect.w+12,rect.y+rect.h+12) then
        Nui:stylePush({window={padding={x=0,y=0},['fixed background']='#00000000'}})
        local opened = Nui:windowBegin('demo-back',rect.x,rect.y,rect.w,rect.h)
        if opened then
            Nui:layoutRow('dynamic',rect.h-1,1)
            if Nui:button('<  '..i18n:get('return editor')..'     '..draw.key('demo')) then self:toggle() end
        end
        Nui:windowEnd()
        Nui:stylePop()
    end
end

function demo:opened()
    
end


function demo:resize(w, h)
    self('resize', w, h)
end

demo:addObject(require 'src.objects.demo.demoPlay')
demo:addObject(require 'src.objects.demo.hit')
demo:addObject(require 'src.objects.demo.comboAndScore')

return demo
