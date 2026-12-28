local room = require('src.utils.room').room
local demo = room:new('demo')
local ThemeService = require('src.services.themeService')
demo.layout = require 'config.layouts.demo'
demo.colors = require 'config.colors.demo'
demo.open = false              -- 供共用的轨道和音符渲染器选择预览效果
demo.showUntil = 0
local Audio = require 'src.services.audioService'
local draw = require 'src.objects.workspace'

function demo:load(fromToolbar)
    draw.pointer:cancel()
    draw.begin()
    self.open = true
    self.showUntil = fromToolbar and elapsed_time+2 or 0
    self('opened')
end

-- 预览与编辑共用同一份谱面。返回时只切换活动场景，保留标签页和编辑选项。
function demo:toggle(fromToolbar)
    if room.__type ~= self.__name then return room:to(self.__name, fromToolbar) end
    self.open = false
    draw.pointer:cancel()
    room:load('edit')
end

function demo:keypressed(key)
    if input('demo') then return self:toggle() end
    if input('play') then musicPlay:click() end
    self('keypressed', key)
end

function demo:mousepressed(x, y, button, ...)
    if not draw.press(button) then self('mousepressed', x, y, button, ...) end
end

function demo:mousereleased(x, y, button, touch, presses)
    if not draw.release(button, presses) then self('mousereleased', x, y, button, touch, presses) end
end

local function back()
    demo:toggle()
end

function demo:drawScene()
    draw.begin()
    local demoColor = ThemeService:editorColor(settings.theme, 'demo_background')
    if demoColor or settings.theme == 'light' then
        love.graphics.setColor(demoColor or {0, 0, 0, 1})
        love.graphics.rectangle('fill', self.layout.x, self.layout.y, self.layout.w, self.layout.h)
    end
    love.graphics.setColor(1, 1, 1, settings.bg_alpha / 100)

    if bg then -- 背景存在就显示

        local bg_width, bg_height = bg:getDimensions() -- 得到宽高
        local bg_scale_h = WINDOW.h / bg_height
        local bg_scale_w = bg_scale_h * self.layout.w / WINDOW.w

        love.graphics.draw(bg, self.layout.x + self.layout.w / 2 - (bg_width * bg_scale_w) / 2, 0, 0, bg_scale_w, bg_scale_h) --居中显示
    end
    self('draw')
end

function demo:draw()
    self:drawScene()

    -- 复用工作区的按钮登记、层序命中和按下/松开配对。
    local r = self.layout.backButton
    if elapsed_time < self.showUntil or draw.inside(0,0,r.x+r.w+228,r.y+r.h+12) then
        love.graphics.push('all')
        draw.button(r.x, r.y, r.w, r.h, 'back', i18n:get('return editor')..'     '..draw.key('demo'), back)
        local x = r.x+r.w+8
        draw.button(x,r.y,48,r.h,'start',nil,function() Audio:seek(0,{pause=true}) end)
        draw.button(x+56,r.y,150,r.h,Audio:isPlaying() and 'pause' or 'play',i18n:get('play pause'),
            function() musicPlay:click() end,'primary')
        love.graphics.pop()
    end
end

function demo:update(dt)
    play:updateTracks()
    self('update', dt)
end

function demo:quit()
    -- 从预览直接关窗也走编辑器的保存确认。
    edit:quit()
end

demo:addObject(require 'src.objects.demo.demoPlay')
demo:addObject(require 'src.objects.demo.hit')
demo:addObject(require 'src.objects.demo.comboAndScore')

return demo
