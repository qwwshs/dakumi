-- 工具按钮只选择动作，落点、历史和多标签页规则由原编辑命令处理。
local draw = require 'src.objects.workspace'
local skin = require 'src.services.noteSkin'
local input = require 'src.utils.input'
local state = require 'src.utils.editState'
local chart = require 'src.services.chartService'
local palette = {active='select'}
local items = {
    {'placeNote','Note','note'}, {'placeWipe','Wipe','wipe'}, {'placeHold','Hold','hold'},
    {'placeEvent','Event'}, {'delete'}, {'select'},
}
local left, width, height = 406, 96, require('config.layouts.editTool').y
local c = draw.colors

function palette:choose(action)
    if self.active ~= action or action == 'select' then
        fNote:holdCleanUp()
        fEvent:cleanUp()
        hold_place = false
    end
    self.active = action
end

function palette:press(x,y)
    if y < 0 or y >= height then return false end
    local item = items[math.floor((x-left)/width)+1]
    if not item then return false end
    self:choose(item[1])
    return true
end

function palette:use(x,y)
    if self.active == 'select' or not play:mouseInPlay() or y > settings.judge_line_y
        or play.pan or tabs:isRenaming() then return false end
    local index, lane = tabs:getLane(x,y)
    if not lane and tabs:isSingle() and play:mouseInDemo() and not state.demoCaptured then
        lane = 'note'
    end
    if not lane then return false end
    if not tabs:isSingle() and not tabs.list[index].edit[lane] then return true end
    if lane == 'note' and (chart:isEditingEffect() or chart:isEditingEventGroup()) then return false end
    local matches = self.active == 'placeEvent' and lane ~= 'note'
        or self.active ~= 'placeEvent' and lane == 'note'
    if self.active == 'delete' or matches then
        input:runAction(self.active, edit.keypressed, edit, '')
    end
    return true
end

local function picture(item,x,y,color)
    local g = love.graphics
    g.setColor(1,1,1,1)
    if item[3] == 'hold' then
        skin.draw('hold_body',isImage.hold_body,x,y-6,24,12)
        skin.draw('hold_tail',isImage.hold_tail,x,y-9,24,4)
        skin.draw('hold_head',isImage.hold_head,x,y+5,24,4)
    elseif item[3] then
        skin.draw(item[3],isImage[item[3]],x,y-4,24,8)
    elseif item[1] == 'delete' then
        draw.icon('delete',x+12,y,color,17)
    elseif item[1] == 'placeEvent' then
        g.setColor(c.accent)
        g.setLineWidth(2)
        g.line(x+4,y+6,x+20,y-6)
        g.circle('fill',x+4,y+6,3)
        g.circle('fill',x+20,y-6,3)
    else
        for d=0,12,6 do
            for _,side in ipairs({0,16}) do
                draw.box(color,x+4+d,y-8+side,4,1)
                draw.box(color,x+4+side,y-8+d,1,4)
            end
        end
    end
end

function palette:draw()
    love.graphics.push('all')
    draw.box(c.edge,left-8,6,1,height-12)
    for i,item in ipairs(items) do
        local x = left+(i-1)*width
        local hot = draw.inside(x,0,width,height)
        local active = self.active == item[1]
        local color = active and c.onSelected or c.text
        if hot then mouse.cursor = 'hand' end
        if active or hot then
            local fill = active and (hot and c.selectedHover or c.selected) or c.hover
            draw.box(fill,x+1,2,width-3,height-4,(height-4)/2)
        end
        if active and c.style ~= 'material' then draw.box(c.accent,x+2,height-3,width-5,3) end
        picture(item,x+9,height/2,color)
        local label = item[2] or i18n:get(item[1]=='select' and 'box tool' or 'keybind.action.delete')
        draw.text(label,x+40,height/2,color,FONT.normal,width-42)
    end
    love.graphics.pop()
end

local types = {'note','wipe','hold','event','event_group'}
local labels = {note='Note',wipe='Wipe',hold='Hold',event='Event'}
local filter = require('src.utils.clipboard').boxTypes

function palette:filterMenu()
    local selected = {}
    for _, kind in ipairs(types) do
        if filter[kind] then selected[#selected+1] = labels[kind] or i18n:get('event groups') end
    end
    local count = #selected
    local title = count == #types and i18n:get('box all') or count == 0 and i18n:get('box none')
        or count <= 2 and table.concat(selected,' + ') or i18n:get('box types')..'  '..count..' / '..#types
    local x = left + width * #items + 6
    local w = 212
    local panel = draw.hex(c.panel)
    Nui:stylePush({
        window={background=panel,['fixed background']=panel,padding={x=10,y=6},spacing={x=0,y=0}},
        checkbox={border=1,['border color']=draw.hex(c.muted)},
    })
    Nui:layoutSpacePush(x,2,w,height-4)
    self.filterOpen = Nui:comboboxBegin(title,nil,w,30*(#types+1)+20)
    if self.filterOpen then
        Nui:layoutRow('dynamic',30,1)
        local all = Nui:checkbox(i18n:get('box all'),count == #types)
        if all ~= (count == #types) then
            for _, kind in ipairs(types) do filter[kind] = all end
        end
        for _, kind in ipairs(types) do
            filter[kind] = Nui:checkbox(labels[kind] or i18n:get('event groups'),filter[kind])
        end
        Nui:comboboxEnd()
    end
    Nui:stylePop()
end

return palette
