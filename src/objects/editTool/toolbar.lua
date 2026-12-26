-- 两行工具栏。时间与谱面信息由服务即时提供，自绘按钮由场景输入路由命中，输入框由 Nuklear 处理。
local Audio = require 'src.services.audioService'
local Chart = require 'src.services.chartService'
local clipboard = require 'src.utils.clipboard'
local draw = require 'src.objects.workspace'
local c = draw.colors
local ly = require 'config.layouts.editTool'
local toolbar = {}
local controls = require 'src.ui.controls'
local palette = require 'src.objects.editTool.palette'
local fields = {'denom', 'scale', 'track', 'fence', 'speed'}
local hidden = '#00000000'
local transparent = {
    window = {background=hidden, ['fixed background']=hidden,
        padding={x=0,y=0}, spacing={x=0,y=0}},
}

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
    preview = function()
        -- 工具栏的 Nuklear 控件已提交，下一帧开始前再切换活动场景。
        timer.after(0, function()
            if room.__type == 'edit' then demo:toggle(true) end
        end)
    end,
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
    local scrolling = draw.inside(x+ly.stepW+1,ly.y+ly.fieldY,ly.valueW,ly.fieldH)
        or (state == 'active' and iskeyboard.ctrl)
    if scrolling then mouse.cursor = 'sizens' end
    Nui:layoutSpacePush(x + ly.stepW + ly.valueW + 2, ly.fieldY, ly.stepW, ly.fieldH)
    if Nui:button('+') then adjust(step) end
    return scrolling
end

local input = require 'src.utils.input'
local editState = require 'src.utils.editState'
local targeted = {paste=true, flipPaste=true, pasteAll=true, flipPasteAll=true}
local commands = {undo=true, redoing=true, directEventEditing=true, copy=true, cut=true,
    deleteSelect=true, deleteAllSelect=true}
local function hasSelection()
    return #clipboard.tab.note + #clipboard.tab.event > 0
end
local menus = {
    {'menu.file', 'save', 'library'},
    {'menu.edit', 'undo', 'redoing', 'directEventEditing', 'settings',
        'copy','cut','paste','flipPaste','deleteSelect','clearSelection','pasteAll','flipPasteAll','deleteAllSelect'},
    {'menu.chart', 'chart info', 'track', 'event groups'},
    {'menu.play', 'play pause', 'restart', 'preview', 'fastScroll'},
    {'menu.help', 'docs', 'GitHub'},
}

local menuWidth, popupWidth, itemHeight = 78, 286, 34

-- 点击和高亮使用相同的游戏坐标和弹窗遮挡规则。
local function actionAt(tool, x, y)
    if y < ly.y + ly.buttonY or y >= ly.y + ly.buttonY + ly.buttonH then return end
    if tool.menuOpen or palette.filterOpen or tool:getObject('noteOptions').open then return end
    for _, action in ipairs(ly.actions) do
        if x >= action[2] and x < action[2] + action[3] then return action end
    end
end

-- 标题栏优先接收点击，切换标题时直接替换同一个弹窗的内容。
function toolbar.menuInput(tool, method, x, y, button)
    if tool.pendingPaste and method == 'keypressed' and x ~= 'escape' then tool.pendingPaste = nil end
    if tool.pendingPaste then
        if method == 'keypressed' and x == 'escape' then tool.pendingPaste = nil; return true end
        if method == 'mousepressed' then
            local action = tool.pendingPaste
            tool.pendingPaste = nil
            if button == 1 and play:mouseInPlay() and x >= play.layout.slider.w and y <= settings.judge_line_y then
                if hasSelection() then input:runAction(action, edit.keypressed, edit, '') end
                return true
            end
            if button ~= 1 then return true end
        end
    end
    if method == 'keypressed' and tool.menuOpen and x == 'escape' then
        tool.menuOpen = nil
        return true
    end
    if method ~= 'mousepressed' then return false end
    if button == 1 and palette:press(x,y) then
        tool.menuOpen = nil
        return true
    end
    if button == 1 and y >= 0 and y < ly.y and x >= 0 and x < #menus*menuWidth then
        local index = math.floor(x/menuWidth)+1
        if tool.menuOpen == index then tool.menuOpen = nil else tool.menuOpen = index end
        return true
    end
    if tool.menuOpen then
        if button == 1 and draw.inside((tool.menuOpen-1)*menuWidth,ly.y,popupWidth,(#menus[tool.menuOpen]-1)*itemHeight+8) then
            return false
        end
        tool.menuOpen = nil
        return true
    end
end

local function menuBar(tool)
    Nui:menubarBegin()
    Nui:layoutSpaceBegin('static',ly.y,#menus+1)
    for i, group in ipairs(menus) do
        local x = (i-1)*menuWidth
        local hot = draw.inside(x,0,menuWidth,ly.y)
        local active = tool.menuOpen == i
        if hot then mouse.cursor = 'hand' end
        if hot or active then
            local color = draw.hex(active and c.selected or c.hover)
            Nui:rectMultiColor(x,0,menuWidth,ly.y,color,color,color,color)
        end
        Nui:layoutSpacePush(x,0,menuWidth,ly.y)
        Nui:label(i18n:get(group[1]),'centered',draw.hex(active and c.accent or c.text))
    end
    palette:filterMenu()
    Nui:layoutSpaceEnd()
    Nui:menubarEnd()
    -- 外部点击和 Esc 也要在帧内结束弹窗，释放宿主窗口的输入。
    local index = tool.menuOpen or tool.popupIndex
    local group = menus[index]
    tool.popupIndex = tool.menuOpen
    if not group then return end
    local chosen
    local panel = draw.hex(c.panel)
    Nui:stylePush({window={background=panel,['fixed background']=panel,padding={x=8,y=0},spacing={x=0,y=0}}})
    if Nui:popupBegin('static','toolbar-menu',(index-1)*menuWidth,0,popupWidth,(#group-1)*itemHeight+8,'border') then
        Nui:layoutRow('dynamic',itemHeight,1)
        for i=2,#group do
            local id = group[i]
            local label = id == 'GitHub' and id or i18n:get((commands[id] or targeted[id]) and 'keybind.action.'..id or id)
            if id == 'fastScroll' then
                label = (editState.fastScroll and '[x]  ' or '[ ]  ') .. label
            elseif id == 'directEventEditing' then
                label = (editState.demoCaptured and '[x]  ' or '[ ]  ') .. label .. '    ' .. draw.key(id)
            end
            local x,y,w,h = Nui:widgetBounds()
            if draw.inside(x,y,w,h) then
                mouse.cursor = 'hand'
                local hover = draw.hex(c.hover)
                Nui:rectMultiColor(x,y,w,h,hover,hover,hover,hover)
            end
            local needsSelection = targeted[id] or id=='copy' or id=='cut' or id=='deleteSelect' or id=='deleteAllSelect' or id=='clearSelection'
            if needsSelection and not hasSelection() then
                Nui:label(label,'left',draw.hex(c.dim))
            elseif Nui:menuItem(label) then chosen = id end
        end
        if chosen or not tool.menuOpen then
            Nui:popupClose()
            tool.popupIndex = nil
        end
        Nui:popupEnd()
    end
    Nui:stylePop()
    if not chosen then return end
    tool.menuOpen = nil
    if actions[chosen] then actions[chosen](tool)
    elseif chosen == 'docs' then love.system.openURL(PATH.web.dakumi)
    elseif chosen == 'GitHub' then love.system.openURL(PATH.web.github)
    elseif chosen == 'fastScroll' then editState.fastScroll = not editState.fastScroll
    elseif chosen == 'clearSelection' then
        clipboard:clearSelection()
        if sidebar.displayed_content == 'events' then sidebar:to('nil') end
    elseif targeted[chosen] then tool.pendingPaste = chosen
    elseif commands[chosen] then
        input:runAction(chosen, edit.keypressed, edit, '')
        play:updateTracks()
    else sidebar:to(chosen) end
end

function toolbar.update(tool)
    Nui:stylePush(transparent)
    local opened = Nui:windowBegin('editTool', ly.x, 0, ly.w, ly.y+ly.h)
    if opened then
        menuBar(tool)
        if not tool.menuOpen and not palette.filterOpen and not tool:getObject('noteOptions').open then
            for _, action in ipairs(ly.actions) do
                local id,x,w=unpack(action)
                controls:add(id,x,ly.y+ly.buttonY,w,ly.buttonH,controls.layer.toolbar,function() actions[id](tool) end)
            end
        end
        if actionAt(tool, mouse.x, mouse.y) then mouse.cursor = 'hand' end
        Nui:layoutSpaceBegin('static', ly.h, #fields * 3 + 2)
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
    draw.box(c.panel,0,0,WINDOW.w,ly.y)
    palette:draw()
    if editTool.pendingPaste then
        draw.text(i18n:get('pasteTarget'),1216,ly.y/2,c.accent,FONT.normal)
    end
    love.graphics.translate(0, ly.y)
    draw.box(c.bar, ly.x, 0, ly.w, ly.transportH)
    draw.box(c.panel, ly.x, ly.transportH, ly.w, ly.h - ly.transportH)
    draw.box(c.edge, ly.x, ly.h-1, ly.w, 1)
    draw.brand(16, 28)
    draw.text(menu:songTitle(), 258, 18, c.text, FONT.body, 170)
    draw.text(menu:chartTitle(), 258, 38, c.muted, FONT.normal, 170)
    local hovered = actionAt(editTool, mouse.x, mouse.y)
    for _, action in ipairs(ly.actions) do
        local id, x, w, icon, label, style = unpack(action)
        if id == 'play pause' and Audio:isPlaying() then icon = 'pause' end
        local hot = action == hovered
        draw.control(x, ly.buttonY, w, ly.buttonH, icon, label and i18n:get(label),
            style, hot, hot and controls.pressed and controls.pressed.id==id)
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
