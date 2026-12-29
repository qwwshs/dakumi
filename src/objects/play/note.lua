local noteEdit = object:new('noteEdit') --避免重名
local ChartService = require('src.services.chartService')
noteEdit.layout = require 'config.layouts.play'
function noteEdit:keypressed(key)
    if ChartService:isEditingEventGroup() or ChartService:isEditingEffect() then return end
    if not play:mouseInPlay() or mouse.x < self.layout.slider.w then
        return
    end
    local istrack = track.track
    if tabs and not tabs:isSingle() then
        local ti, lane = tabs:getLane(mouse.x, mouse.y)
        if lane ~= 'note' then return end
        local tab = tabs.list[ti]
        if not tab.edit.note then return end
        istrack = tabs:getTabTrack(tab)
    else
        if not (trackSequence:getType(mouse.x) == 'note' or
            math.intersect(mouse.x, mouse.x, self.layout.demo.x, self.layout.demo.x + self.layout.demo.w)) then
            return
        end
    end
    if input('placeNote') or input('placeWipe') or input('placeHold') or input('delete') then
        sidebar:to('nil')
    end
    if input('placeNote') then -- note
        fNote:place("note", mouse.y, istrack)
        messageBox:add("note place")
    elseif input('placeWipe') then --wipe
        fNote:place("wipe", mouse.y, istrack)
        messageBox:add("wipe place")
    elseif input('placeHold') then --hold
        fNote:place("hold", mouse.y, istrack)
        messageBox:add("hold place")
    elseif input('delete') then --delete
        fNote:delete(mouse.y, istrack)
        messageBox:add("note delete")
    end
end

return noteEdit
