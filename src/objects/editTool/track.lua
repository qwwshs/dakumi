local track          = object:new('track')
local ChartService = require('src.services.chartService')
track.fence          = 10
track.track          = 4
track.type           = 'custom'
track.text           = 'track'
track.text2          = 'fence'
track.layout         = require 'config.layouts.editTool'
track.useToTrack     = { value = "4" }
track.useToFence     = { value = "10" }
track.usemouse_track = false
track.usemouse_fence = false
function track:keypressed(key)
    if input('trackUp') then
        self:to('track', self.track + 1)
    elseif input('trackDown') then
        self:to('track', math.max(self.track - 1, 1))
    end
end

function track:wheelmovedInEditTool(x, y)
    if self.usemouse_track then
        if y > 0 then
            self:to('track', self.track + 1)
        elseif y < 0 then
            self:to('track', math.max(self.track - 1, 1))
        end
    end
    if self.usemouse_fence then
        if y > 0 then
            self:to('fence', self.fence + 1)
        elseif y < 0 then
            self:to('fence', math.max(self.fence - 1, 0))
        end
    end
end

function track:Nui(field)
    self.usemouse_track = field(3, self, 'track', self.useToTrack, 1, 1)
    self.usemouse_fence = field(4, self, 'fence', self.useToFence, 1, 0)
end

function track:update(dt)
    if tonumber(self.useToTrack.value) then
        local wanted = math.max(math.floor(tonumber(self.useToTrack.value)), 1)
        if wanted ~= self.track then self:to('track', wanted) end
    end
    if tonumber(self.useToFence.value) then
        self.fence = math.max(math.floor(tonumber(self.useToFence.value)), 0)
    end
end

function track:to(ty, v)
    if ty == 'track' then
        if v ~= self.track and ChartService:isEditingEventGroup() then
            local groups = sidebar and sidebar:getGroup('event groups')
            if not groups or not groups:exitGroup(false) then
                self.useToTrack.value = tostring(self.track)
                return false
            end
        end
        self.track = v
        self.useToTrack.value = tostring(v)
    elseif ty == 'fence' then
        self.fence = v
        self.useToFence.value = tostring(v)
    end
end

return track
