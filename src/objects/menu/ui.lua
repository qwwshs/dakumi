local AudioService = require('src.services.audioService')
menuUI = {}
local ChartService = require("src.services.chartService")

menuUI.chartTool = {}

menuUI.chartTool[#menuUI.chartTool + 1] = {type = 'button',text = 'edit'}

menuUI.chartTool[#menuUI.chartTool].func = function()
    if not AudioService:getSource() then return messageBox:add('Not music') end
    local entry = menu.chartInfo.chart_name[menu.selectChartPos]
    if not entry then return messageBox:add('Create a chart first') end
    if not entry.is_true_chart then return messageBox:add('Error chart') end
    AudioService:pause()
    log("load chart:",menu.chartInfo.chart_name[menu.selectChartPos].path)

    menu('toedit')

    if not ChartService:load() then
        messageBox:add('event_group.invalid')
        return
    end --初始化（构建 extra_chart 索引）
    local ok, err = AudioService:prepareEditor()
    if not ok then
        love.window.showMessageBox(i18n:get('Not music'), tostring(err), 'error')
        return
    end
    ChartService:bindPath(entry.path)
    room:to('edit')
    love.window.setTitle(menu:songTitle() .. '  /  ' .. menu:chartTitle() .. '  -  Dakumi')
end

menuUI.chartTool[#menuUI.chartTool + 1] = {type = 'button',text = 'new chart'}

menuUI.chartTool[#menuUI.chartTool].func = function()
    if not menu.chartTab[menu.selectMusicPos] then return messageBox:add('Not music') end
    local name = PATH.usersPath.chart..menu.chartTab[menu.selectMusicPos].."/new_chart"
    while nativefs.getInfo( name..".json" )  do
        name = name .."_new"
    end

    local data = {}
    table.fill(data,meta_chart.__index)
    local path = name .. '.json'
    if not nativefs.write(path,dkjson.encode(data,{indent=true})) then return messageBox:add('save error') end
    menu:select_music(path)
end

local function confirm(key, name)
    return love.window.showMessageBox('Dakumi', i18n:get(key) .. '\n' .. name,
        {i18n:get('cancel'), i18n:get('delete object'), escapebutton=1}) == 2
end

menuUI.chartTool[3] = {type = 'button',text = 'delete chart'}
menuUI.chartTool[3].func = function()
    local row = menu.chartInfo.chart_name[menu.selectChartPos]
    if row and confirm('delete chart?',row.file) then
        if not nativefs.remove(row.path) then return messageBox:add('delete error') end
        menu:select_music()
    end
end

menuUI.fileTool = {}

menuUI.fileTool[#menuUI.fileTool + 1] = {type = 'button',text = '',img = isImage.dakumi}

menuUI.fileTool[#menuUI.fileTool].func = function()
    messageBox:add("dakumi")
    love.system.openURL(PATH.web.dakumi)
end

menuUI.fileTool[#menuUI.fileTool + 1] = {type = 'button',text = '',img = isImage.github}

menuUI.fileTool[#menuUI.fileTool].func = function()
    messageBox:add("github")
    love.system.openURL(PATH.web.github)
end


menuUI.fileTool[3] = {type = 'button',text = 'delete music'}
menuUI.fileTool[3].func = function()
    local dir = menu:directory()
    if not dir or not confirm('delete music?',menu.chartTab[menu.selectMusicPos]) then return end
    AudioService:unload()
    for _, file in ipairs(nativefs.getDirectoryItems(dir)) do nativefs.remove(dir .. file) end
    if not nativefs.remove(dir:sub(1,-2)) then messageBox:add('delete error') end
    menu:flushed()
end

menuUI.fileTool[#menuUI.fileTool + 1] = {type = 'button',text = 'flushed'}

menuUI.fileTool[#menuUI.fileTool].func = function()
    menu:flushed()
end

menuUI.fileTool[#menuUI.fileTool + 1] = {type = 'button',text = 'open directory'}

menuUI.fileTool[#menuUI.fileTool].func = function()
    local path = nativefs.getWorkingDirectory():gsub('\\','/') .. '/' .. PATH.usersPath.chart
    love.system.openURL((path:sub(1,1) == '/' and 'file://' or 'file:///') .. path)
end

return menuUI
