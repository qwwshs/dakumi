local S=require 'src.ui.surface'
-- 工具按钮只选择动作，落点、历史和多标签页规则由原编辑命令处理。
local draw = require 'src.objects.workspace'
local skin = require 'src.services.noteSkin'
local input = require 'src.utils.input'
local state = require 'src.utils.editState'
local chart = require 'src.services.chartService'
local palette = {active='select'}
local left, height = 406, require('config.layouts.editTool').y
local filterX = 1040
local effectTypes = chart:getEffectLanes()
local function effectLabelKey(kind)
    return (kind=='track_alpha' or kind=='track_line_alpha') and kind or 'lane.'..kind
end

local function tools(effects)
    local list = {}
    if effects then
        local widths = {scroll=74, jump=70, track_alpha=117, track_line_alpha=142, rotate=71}
        for _,kind in ipairs(effectTypes) do
            list[#list+1] = {kind,event=true,labelKey=effectLabelKey(kind),width=widths[kind]}
        end
    else
        list = {
            {'placeNote','Note','note'}, {'placeWipe','Wipe','wipe'}, {'placeHold','Hold','hold'},
        }
        for _, kind in ipairs(event_property_type) do
            list[#list+1] = {kind,kind:upper(),event=true}
        end
    end
    list[#list+1] = {'delete'}
    list[#list+1] = {'select'}
    local x = left
    for _, item in ipairs(list) do
        item.x, item.width = x, item.width or item.event and 54 or item[3] and 84 or 80
        x = x + item.width
    end
    return list
end
local normalTools, effectTools = tools(false), tools(true)
local function toolsInView()
    return chart:isEditingEffect() and effectTools or normalTools
end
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
    for _, item in ipairs(toolsInView()) do
        if x >= item.x and x < item.x + item.width then
            self:choose(item[1])
            return true
        end
    end
    return false
end

function palette:use(x,y)
    if self.active == 'select' or not play:mouseInPlay() or play.pan or tabs:isRenaming() then return false end
    local index, lane = tabs:getLane(x,y)
    if lane and not tabs:isSingle() and not tabs.list[index].edit[lane] then return true end
    -- 直观编辑先处理控制点，再由 play 选择曲线或切换轨道。
    if not lane and state.demoCaptured then return self.active == 'delete' end
    if self.active ~= 'delete' and play:editAt(x, y, index, lane, true) then return true end
    if y > settings.judge_line_y then return self.active == 'delete' end
    local effects = chart:isEditingEffect()
    if (effects and chart:isEffectType(self.active)) or (not effects and table.find(event_property_type, self.active)) then
        local single = tabs:isSingle()
        if not lane and not (single and play:mouseInDemo()) then return false end
        if lane == 'note' then return true end
        if not single and not tabs.list[index].edit[self.active] then return true end
        if sidebar.displayed_content == 'event' then sidebar:to('nil') end
        -- 效果沿用所在拍的效果值，只有普通事件使用栅栏坐标。
        local value = not effects and not lane and math.roundToPrecision(fTrack:track_get_near_fence_x(), 1000) or nil
        fEvent:place(self.active, y, single and track.track or tabs:getTabTrack(tabs.list[index]), value)
        return true
    end
    if not lane and tabs:isSingle() and play:mouseInDemo() then
        lane = 'note'
    end
    if not lane then return false end
    if lane == 'note' and (chart:isEditingEffect() or chart:isEditingEventGroup()) then return false end
    if self.active == 'delete' or lane == 'note' then
        if sidebar.displayed_content == 'event' then sidebar:to('nil') end
        input:runAction(self.active, edit.keypressed, edit, '')
    end
    return true
end

local function picture(item,x,y,color)
    local g = love.graphics
    -- 浅色主题下为音符皮肤保留深色衬底，避免白色轮廓消失。
    if item[3] and c.base[1]>0.5 then
        draw.box({0.12,0.13,0.16,1},x-2,y-10,28,20,4)
    end
    g.setColor(1,1,1,1)
    if item[3] == 'hold' then
        skin.draw('hold_body',isImage.hold_body,x,y-6,24,12)
        skin.draw('hold_tail',isImage.hold_tail,x,y-9,24,4)
        skin.draw('hold_head',isImage.hold_head,x,y+5,24,4)
    elseif item[3] then
        skin.draw(item[3],isImage[item[3]],x,y-4,24,8)
    elseif item[1] == 'delete' then
        draw.icon('delete',x+12,y,color,17)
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
    for _,item in ipairs(toolsInView()) do
        local x, width = item.x, item.width
        local hot = draw.inside(x,0,width,height)
        local active = self.active == item[1]
        local color = active and c.onSelected or c.text
        if hot then mouse.cursor = 'hand' end
        if active or hot then
            local fill = active and (hot and c.selectedHover or c.selected) or c.hover
            draw.box(fill,x+1,2,width-3,height-4,(height-4)/2)
        end
        if active and c.style ~= 'material' then draw.box(c.accent,x+2,height-3,width-5,3) end
        if item.event then
            local tint = play.colors.eventInDemo[item[1]]
            draw.box(tint,x+5,height/2-7,3,14,1)
            draw.text(item.labelKey and i18n:get(item.labelKey) or item[2],x+9,height/2,color,FONT.normal,width-10,'center')
        else
            picture(item,x+5,height/2,color)
            local label = item[2] or i18n:get(item[1]=='select' and 'box tool' or 'keybind.action.delete')
            draw.text(label,x+34,height/2,color,FONT.normal,width-35)
        end
    end
    love.graphics.pop()
end

local normalTypes = {'note','wipe','hold','event','event_group'}
local labels = {note='Note',wipe='Wipe',hold='Hold',event='Event'}
local filter = require('src.utils.clipboard').boxTypes

function palette:filterMenu()
    local effects = chart:isEditingEffect()
    local types = effects and effectTypes or normalTypes
    local options, selected = {i18n:get('box all')}, {}
    for _,kind in ipairs(types) do
        local label = effects and i18n:get(effectLabelKey(kind)) or labels[kind] or i18n:get('event groups')
        options[#options+1] = label
        if filter[kind] then selected[#selected+1] = label end
    end
    local x, w = filterX, 1200-filterX
    local count = #selected
    local title = count == #types and options[1] or count == 0 and i18n:get('box none')
        or count <= 2 and table.concat(selected,' + ')
    if not title or FONT.normal:getWidth(title) > w-36 then
        title = i18n:get('box types')..'  '..count..' / '..#types
    end
    S.at(x,2,w,height-4)
    self.filterOpen=require('src.ui.select').field(self,title,options,function(i)
        if i==1 then return count==#types end
        return filter[types[i-1]]
    end,function(i)
        if i==1 then
            for _,kind in ipairs(types) do filter[kind]=count~=#types end
        else
            local kind=types[i-1]
            filter[kind]=not filter[kind]
        end
    end,true,effects and 184 or nil)
end

return palette
