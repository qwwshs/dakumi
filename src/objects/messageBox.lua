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
            local c = ui.colors
            g.setColor(c.bar[1],c.bar[2],c.bar[3],0.98*alpha)
            g.rectangle('fill', 62, y, width, 36, 5)
            g.setColor(c.accent[1],c.accent[2],c.accent[3],alpha)
            g.rectangle('fill', 62,y+5,3,26,2)
            ui.text(item.text,82,y+18,{c.text[1],c.text[2],c.text[3],alpha})
        end
    end
end

function messageBox:add(mess)
    local text = ui.fit(FONT.body, sanitizeUtf8(i18n:get(tostring(mess))), 570)
    if #self.message == 4 then table.remove(self.message, 1) end
    table.insert(self.message, {text=text, st=elapsed_time})
end
