-- 两行工具栏。时间与谱面信息由服务即时提供，按钮与输入框统一交给 Nuklear 命中。
local Audio = require 'src.services.audioService'
local Chart = require 'src.services.chartService'
local clipboard = require 'src.utils.clipboard'
local draw = require 'src.objects.workspace'
local c = draw.colors
local ly = require 'config.layouts.editTool'
local toolbar = {}
local fields = {'denom', 'scale', 'track', 'fence', 'speed'}
local hidden = '#00000000'
local transparent = {
    window = {background=hidden, ['fixed background']=hidden,
        padding={x=0,y=0}, spacing={x=0,y=0}},
}
local overlay = {button = {normal=hidden, hover=hidden, active=hidden, border=0}}

local function save(tool)
    if tool:getObject('save'):click() == false then
        messageBox:add('save error')
        return false
    end
    return true
end

local function leave(tool)
    local choice = love.window.showMessageBox(i18n:get('library'), i18n:get('leave editor'),
        {i18n:get('save and return'), i18n:get('discard'), i18n:get('cancel'), escapebutton=3})
    if choice ~= 1 and choice ~= 2 then return end
    sidebar:to('nil')
    if Chart:isEditingEventGroup() and not sidebar:getGroup('event groups'):exitGroup(true) then return end
    if sidebar.displayed_content ~= 'nil' then sidebar:to('nil') end
    if Chart:isEditingEffect() then tool:getObject('effectMode'):toggle() end
    if choice == 1 and not save(tool) then return end
    tool:saveData()
    tool.dataPath = nil
    Audio:pause()
    fNote:holdCleanUp()
    fEvent:cleanUp()
    clipboard.tab = table.copy(clipboard.meta)
    clipboard.mouse_start_pos.down = false
    -- 等本帧的窗口全部结束，再加载曲库，避免刷新中的数据被编辑区读取。
    edit.returnToLibrary = true
end

local actions = {
    library = leave, save = save,
    restart = function() Audio:seek(0, {pause=true}) end,
    ['play pause'] = function() musicPlay:click() end,
    preview = function() demo:toggle(true) end,
}

local function field(index, obj, key, value, step, minimum)
    local x = 14 + (index-1) * ly.fieldW + ly.labelW
    local function adjust(delta)
        local number = math.max(minimum, obj[key] + delta)
        if key == 'speed' then obj:to(number) else obj:to(key, number) end
    end
    Nui:layoutSpacePush(x, ly.fieldY, ly.stepW, ly.fieldH)
    if Nui:button('-') then adjust(-step) end
    Nui:layoutSpacePush(x + ly.stepW + 1, ly.fieldY, ly.valueW, ly.fieldH)
    local state = ui:edit('field', value)
    local scrolling = state == 'active' and iskeyboard.ctrl
    if scrolling then mouse.cursor = 'sizens' end
    Nui:layoutSpacePush(x + ly.stepW + ly.valueW + 2, ly.fieldY, ly.stepW, ly.fieldH)
    if Nui:button('+') then adjust(step) end
    return scrolling
end

function toolbar.update(tool)
    Nui:stylePush(transparent)
    local opened = Nui:windowBegin('editTool', ly.x, ly.y, ly.w, ly.h)
    if opened then
        Nui:layoutSpaceBegin('static', ly.h, #ly.actions + #fields * 3 + 4)
        Nui:stylePush(overlay)
        for _, action in ipairs(ly.actions) do
            local id, x, w = unpack(action)
            Nui:layoutSpacePush(x, ly.buttonY, w, ly.buttonH)
            if Nui:button('') then actions[id](tool) end
            if Nui:widgetIsHovered() then
                mouse.cursor = 'hand'
                if not action[5] then Nui:tooltip(i18n:get(id)) end
            end
        end
        Nui:stylePop()
        denom:Nui(field)
        track:Nui(field)
        musicSpeed:Nui(field)
        tool:getObject('noteOptions'):Nui()
        Nui:layoutSpacePush(ly.effectX, ly.fieldY, ly.effectW, ly.fieldH)
        tool:getObject('effectMode'):Nui()
        Nui:layoutSpaceEnd()
    end
    Nui:windowEnd()
    Nui:stylePop()
end

-- 找到当前 BPM 段，变速段按节拍位置线性插值。
local function bpmAt(position)
    local lo, hi = 1, Chart:getBpmCount()
    while lo < hi do
        local mid = math.ceil((lo + hi) / 2)
        if beat:get(Chart:getBpm(mid).beat) <= position then lo = mid else hi = mid - 1 end
    end
    local current = Chart:getBpm(lo)
    if not current then return '-' end
    local value = current.bpm
    local nextBpm = current.linear_ramp == 1 and Chart:getBpm(lo + 1)
    if nextBpm then
        local start = beat:get(current.beat)
        local span = beat:get(nextBpm.beat) - start
        if span > 0 then value = value + (nextBpm.bpm-value)*math.max(position-start,0)/span end
    end
    return math.floor(value*100+0.5)/100
end

function toolbar.draw()
    love.graphics.push('all')
    draw.box(c.bar, ly.x, ly.y, ly.w, ly.transportH)
    draw.box(c.panel, ly.x, ly.transportH, ly.w, ly.h - ly.transportH)
    draw.box(c.edge, ly.x, ly.h-1, ly.w, 1)
    draw.brand(16, 28)
    draw.text(menu:songTitle(), 258, 18, c.text, FONT.body, 170)
    draw.text(menu:chartTitle(), 258, 38, c.muted, FONT.normal, 170)
    for _, action in ipairs(ly.actions) do
        local id, x, w, icon, label, style = unpack(action)
        if id == 'play pause' and Audio:isPlaying() then icon = 'pause' end
        local hot = draw.inside(x, ly.buttonY, w, ly.buttonH)
        draw.control(x, ly.buttonY, w, ly.buttonH, icon, label and i18n:get(label),
            style, hot, hot and mouse.down)
    end
    local position = Audio:getCurrentBeat()
    draw.text(draw.time(Audio:getCurrentTime(), true), 562, 28, c.accent, FONT.title, 132)
    draw.text('/  ' .. draw.time(Audio:getDuration()), 697, 30, c.muted, FONT.normal, 70)
    draw.box(c.edge, 775, 12, 1, 32)
    draw.text(i18n:get('beat'), 796, 16, c.muted, FONT.normal)
    draw.text(string.format('%.3f', position), 796, 37, c.text, FONT.body, 90)
    draw.text('BPM', 892, 16, c.muted, FONT.normal)
    draw.text(bpmAt(position), 892, 37, c.text, FONT.body, 76)
    for i, key in ipairs(fields) do
        draw.text(i18n:get('short '..key), 14+(i-1)*ly.fieldW, ly.fieldY+ly.fieldH/2,
            c.muted, FONT.normal, ly.labelW-2)
    end
    love.graphics.pop()
end

return toolbar
