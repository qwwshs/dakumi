local ui = require 'src.objects.workspace'
local Audio = require 'src.services.audioService'
local list = object:new('select_music')
local layout = require 'config.layouts.menu'
local layoutUI = require "src.ui.layout"
local box = layout.musicSelect
local c = ui.colors
local view = require 'src.objects.menu.view'
list.query, list.matches, list.first = '', {}, 1

function list:reveal()
    for i, index in ipairs(self.matches) do
        if index == menu.selectMusicPos then
            self.first = layoutUI.visible(self.first,#self.matches,box.rows,i)
            return
        end
    end
    self.first = 1
end

function list:filter(query)
    self.query, self.matches, self.first = query, {}, 1
    for i, name in ipairs(menu.chartTab) do
        if name:lower():find(query:lower(),1,true) then table.insert(self.matches,i) end
    end
    self:reveal()
end

function list:search()
    self.focused = true
    love.keyboard.setTextInput(true)
end

function list:textinput(text)
    if self.focused then self:filter(sanitizeUtf8(self.query .. text,128)) end
end

function list:searchKey(key)
    if not self.focused then return false end
    if key == 'return' or key == 'kpenter' then
        self:select(self.matches[1])
        self.focused = false
    elseif key == 'escape' then
        self:filter('')
        self.focused = false
    elseif key == 'backspace' then
        local at = utf8.offset(self.query,-1)
        if at then self:filter(self.query:sub(1,at-1)) end
    elseif key == 'v' and iskeyboard.ctrl then
        self:textinput(love.system.getClipboardText() or '')
    end
    return true
end

function list:select(index)
    if not index or index == menu.selectMusicPos then return end
    menu.selectMusicPos, menu.selectChartPos = index, 1
    menu:select_music()
    self:reveal()
end

function list:move(delta)
    local target = 1
    for i, idx in ipairs(self.matches) do
        if idx == menu.selectMusicPos then target = i + delta break end
    end
    self:select(self.matches[math.min(#self.matches,math.max(1,target))])
end

function list:wheelmoved(_,y)
    if ui.inside(0,layout.header,layout.rail,layout.status-layout.header) then self:move(y < 0 and 1 or -1) end
end

function list:keypressed(key)
    if key == 'up' then self:move(-1) elseif key == 'down' then self:move(1) end
end

function list:draw()
    local search=layout.search
    local sx,sy,sw,sh=search.x,search.y,search.w,search.h
    local cy=sy+sh/2
    ui.box(c.panel,0,layout.header,layout.rail,layout.status-layout.header)
    ui.box(c.edge,layout.rail-1,layout.header,1,layout.status-layout.header)
    ui.text(i18n:get('songs'),sx+2,sy-33,c.text,FONT.title)
    ui.text(#self.matches,sx+82,sy-32,c.dim,FONT.body)
    ui.button(sx+sw-39,sy-51,38,36,'refresh',nil,function() menu:flushed() end,'ghost',i18n:get('flushed') .. '   F5')
    local active = self.focused
    local hot = ui.target(sx,sy,sw,sh,function() self:search() end)
    ui.box(c.field,sx,sy,sw,sh,20)
    if active or hot then ui.outline(active and c.accent or c.dim,sx,sy,sw,sh,20) end
    ui.icon('search',sx+21,cy,active and c.accent or c.dim,17)
    if not active and self.query == '' then
        ui.text(i18n:get('search'),sx+40,cy,c.dim)
        ui.text('Ctrl F',sx+sw-68,cy,c.dim,FONT.normal,54,'right')
    else
        local query = self.query
        if active and elapsed_time%1 < 0.5 then query = query .. '|' end
        ui.text(query,sx+40,cy,c.text,FONT.body,sw-90)
        ui.button(sx+sw-37,sy+4,32,32,'close',nil,function() self:filter('') end,'ghost')
    end
    if #self.matches == 0 then ui.text(i18n:get('no results'),sx,box.y+42,c.dim) end
    local last
    self.first,last=layoutUI.visible(self.first,#self.matches,box.rows)
    for i = self.first,last do
        local index = self.matches[i]
        local name = menu.chartTab[index]
        local x,y = box.x, box.y+(i-self.first)*box.row
        local selected = menu.selectMusicPos == index
        local hovered = ui.target(x,y,box.w,box.row-3,function(presses)
            self:select(index)
            if presses == 2 then view.open() end
        end, name)
        if selected or hovered then
            ui.box(selected and (hovered and c.selectedHover or c.selected) or c.field,x,y,box.w,box.row-3,(box.row-3)/2)
        end
        if selected then
            if c.style ~= 'material' then ui.box(c.accent,x,y+9,3,32) end
            ui.icon(Audio:isPlaying() and 'equalizer' or 'music',x+27,y+25,c.accent,17)
        else
            ui.text(string.format('%02d', index),x+6,y+25,c.dim,FONT.normal,42,'center')
        end
        ui.text(name,x+55,y+25,selected and c.onSelected or c.text,FONT.body,box.w-96)
        if selected then ui.icon('right',x+box.w-20,y+25,c.accent,16) end
    end
    local top,size=layoutUI.scrollbar(box,self.first,#self.matches)
    if top then ui.box(c.dim,layout.rail-9,top,3,size,2) end
end

return list
