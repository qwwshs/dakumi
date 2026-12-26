local ui = require 'src.objects.workspace'
messageBox = object:new('messageBox')
messageBox.message = {}

function messageBox:draw()
    local g = love.graphics
    for i = #self.message, 1, -1 do
        local item = self.message[i]
        local age = elapsed_time - item.st
        if age >= 2.5 then
            table.remove(self.message, i)
        else
            local y = 731 - (#self.message-i) * 44
            local alpha = math.min(1, (2.5-age)*3)
            local width = FONT.body:getWidth(item.text)+40
            g.setColor(0.14,0.18,0.23,0.97*alpha)
            g.rectangle('fill', 62, y, width, 36, 5)
            g.setColor(0.40,0.90,0.81,alpha)
            g.rectangle('fill', 62,y+5,3,26,2)
            ui.text(item.text,82,y+18,{0.94,0.96,1,alpha})
        end
    end
end

function messageBox:add(mess)
    local text = ui.fit(FONT.body, sanitizeUtf8(i18n:get(tostring(mess))), 570)
    if #self.message == 4 then table.remove(self.message, 1) end
    table.insert(self.message, {text=text, st=elapsed_time})
end
