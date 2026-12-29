local AudioService = require('src.services.audioService')
local safeInput = require("src.utils.safeInput")
local importer = require 'src.services.importService'
local colors         = require 'config.colors.menu'  --菜单颜色
local ChartService   = require("src.services.chartService") --谱面数据服务
local file_extension = {
    music = { 'mp3', 'ogg', 'wav' },
    chart = { 'json' },
    old_chart = { 'd3' },
    bg = { 'jpg', 'jpeg', 'png' }
}
menu                 = room:new('menu')
menu.color           = colors
importer.onBackground = function(image) menu.chartInfo.bg = image end
room:addRoom(menu, 0)


--选择的歌曲的房间
menu.chartTab = {}                                                          --所有谱面的文件夹
menu.selectMusicPos = 1 -- 选中的歌曲
menu.selectChartPos = 1 -- 选中的谱面
menu.chartInfo = { song_name = nil, bg = nil, chart_name = {} } --谱面的信息
menu.path = ''
menu.bgPath = ''
menu.musicPath = ''

local uiView = require 'src.objects.workspace'
local view = require 'src.objects.menu.view'
local list = require 'src.objects.menu.select_music'
local charts = require 'src.objects.menu.select_chart'
local picker = require 'src.objects.menu.picker'

function menu:songTitle()
    local title = sanitizeUtf8(ChartService:getInfoField('song_name'))
    return title ~= '' and title or self.chartTab[self.selectMusicPos] or i18n:get('untitled')
end

function menu:chartTitle()
    local current = self.chartInfo.chart_name[self.selectChartPos]
    local title = sanitizeUtf8(ChartService:getInfoField('chart_name'))
    return title ~= '' and title or (current and current.file) or i18n:get('chart')
end

function menu:directory()
    local name = self.chartTab[self.selectMusicPos]
    return name and PATH.usersPath.chart .. name .. '/'
end

local function readChart(path)
    local ok, data = pcall(function()
        local source = (nativefs.read(path) or ''):gsub('^\239\187\191', '')
        local value, pos, err = dkjson.decode(source)
        if err or type(value) ~= 'table' or source:sub(pos):find('%S') then return end
        if value.bpm_list and value.bpm_list[1] and type(value.bpm_list[1]) ~= 'table' then return end
        if value.offset ~= nil and type(value.offset) ~= 'number' then return end
        ChartService:fillDefaults(value)
        return value
    end)
    if ok then return data end
end

function menu:check(kind, file)
    if kind == 'music' then
        local ok, source = pcall(love.audio.newSource, file, 'stream')
        if ok then source:release() end
        return ok
    end
    if kind == 'bg' then return pcall(love.graphics.newImage, file) end
    if kind == 'chart' then return type(dkjson.decode(file)) == 'table' end
end

function menu:selectChart(index, data)
    local row = self.chartInfo.chart_name[index]
    self.selectChartPos = row and index or 1
    self.path = row and row.path or ''
    if row then
        data = data or readChart(row.path)
        row.is_true_chart = data ~= nil
    end
    ChartService:setChart(data or {})
    self.chartInfo.song_name = self:songTitle()
    charts:reveal()
end

function menu:select_music(preferred)
    AudioService:unload()
    self.chartInfo = {chart_name = {}}
    self.musicPath, self.bgPath, bg = '', '', nil
    local dir = self:directory()
    local rows = self.chartInfo.chart_name
    local selected, selectedData = 1, nil
    if dir then
        nativefs.mount(PATH.base)
        -- 只保留各难度的摘要和选中谱面，切换难度不重启试听。
        for _, file in ipairs(nativefs.getDirectoryItems(dir)) do
            local ext, path = getFileExtension(file), dir .. file
            if ext == 'json' then
                local data = readChart(path)
                local info = data and data.info or {}
                local title = sanitizeUtf8(info.chart_name)
                rows[#rows+1] = {
                    name = title ~= '' and title or file, file = file, path = path,
                    is_true_chart = data ~= nil, chartor = sanitizeUtf8(info.chartor),
                    bpm = data and data.bpm_list[1].bpm, notes = data and #data.note,
                    events = data and #data.event
                }
                if #rows == 1 or path == preferred then selected, selectedData = #rows, data end
            elseif not bg and table.find(file_extension.bg,ext) then
                local ok, image = self:check('bg',path)
                if ok then bg, self.bgPath = image, path end
            elseif table.find(file_extension.music,ext) then
                self.musicPath = path
            end
        end
    end
    self.chartInfo.bg = bg
    self:selectChart(selected, selectedData)
    if self.musicPath ~= '' then
        local ok, err = AudioService:load(self.musicPath, {preview = true})
        if not ok then log('music file error: ' .. tostring(err)) end
    end
    if dir then nativefs.unmount(PATH.base) end
    self('select_music')
end

function menu:flushed(song, path)
    song = song or self.chartTab[self.selectMusicPos]
    local entries = nativefs.getDirectoryItemsInfo(PATH.usersPath.chart, 'directory')
    self.chartTab = {}
    for i, entry in ipairs(entries) do
        self.chartTab[i] = entry.name
        if song == entry.name then self.selectMusicPos = i end
    end
    self.selectMusicPos = math.max(1, math.min(#self.chartTab, self.selectMusicPos))
    list:filter('')
    self:select_music(path or self.path)
end

function menu:load()
    list.focused = false
    uiView.pointer.pressed, uiView.modal = nil, false
    love.window.setTitle('Dakumi editor')
    self('load')
    self:flushed()
end

function menu:draw()
    view.draw()
    if #self.chartTab > 0 then self('draw') end
    view.status()
    if uiView.modal then uiView.box({0,0,0,0.5},0,0,WINDOW.w,WINDOW.h) end
end

function menu:wheelmoved(x,y)
    if not uiView.modal and y ~= 0 then self('wheelmoved', x,y) end
end

function menu:mousepressed(x,y,button)
    list.focused = false
    uiView.press(button)
end

function menu:mousereleased(x,y,button,touch,presses)
    if not uiView.release(button,presses) then self('mousereleased',x,y,button,touch,presses) end
end

function menu:keypressed(key)
    if uiView.modal then
        if key == 'escape' then uiView.modal = false end
        return
    end
    if list:searchKey(key) then return end
    if key == 'return' then view.open()
    elseif key == 'space' then view.toggle()
    elseif key == 'f5' then self:flushed()
    elseif key == 'f' and iskeyboard.ctrl and #self.chartTab > 0 then list:search()
    elseif key == 'escape' then list:filter('')
    else self('keypressed', key) end
end

function menu:textinput(text)
    if not uiView.modal then self('textinput',text) end
end

function menu:update(dt)
    if uiView.modal then picker:update() end
    local pressed = uiView.pointer.pressed
    if pressed and pressed.drag then pressed.drag(mouse.x, mouse.y) end
    if not mouse.down then uiView.pointer.pressed = nil end
    self('update',dt)
end

-- 内部调用与拖入未知格式共用导入插件；返回三个可选资源的原始结果。
function menu:importFile(input)
    local result,err,request=importer:convert(input,'menu')
    if not result then return nil,err end
    nativefs.mount(PATH.base)
    local folder,reason,paths=importer:saveToMenu(result,request,self.chartTab[self.selectMusicPos])
    nativefs.unmount()
    if not folder then return nil,reason end
    self:flushed(folder, paths.chart)
    local applied,applyError=importer:apply(result,{preview=true})
    if not applied then return nil,applyError end
    if paths.audio then self.musicPath=paths.audio end
    if paths.background then self.bgPath=paths.background end
    return result
end

function menu:filedropped(file) -- 文件拖入
    menu('filedropped', file)
    local request, readError = importer:request(file, 'menu')
    if not request then
        log('import: '..tostring(readError))
        return messageBox:add('import_failed')
    end
    local name, content = request.name, request.data
    local ext = getFileExtension(name)
    -- 先识别 Dakumi 自身结构；不匹配的 JSON 与其他未知格式统一交给插件审核。
    local nativeChart = true
    if ext == 'json' then
        local source = content:gsub('^\239\187\191', '')
        local decoded, position, decodeError = dkjson.decode(source)
        nativeChart = not decodeError and position and source:sub(position):match('^%s*$') ~= nil
            and importer:isDakumiChart(decoded)
    end

    local music = table.find(file_extension.music, ext)
    local background = table.find(file_extension.bg, ext)
    local chart = table.find(file_extension.chart, ext) and nativeChart
    local legacy = table.find(file_extension.old_chart, ext)
    if not (music or background or chart or legacy) then
        local result, reason = self:importFile(request)
        if not result then love.window.showMessageBox(i18n:get('import_failed'), tostring(reason), 'error') end
        return
    end

    local dir = self:directory()
    if not music and not dir then return messageBox:add('import first') end
    local stem = name:gsub('%.[^.]*$', ''):gsub('[ .]+$', '')
    if stem == '' then stem = 'import' end
    local song, selected
    if music then
        -- 音频和默认谱面始终写进新目录，避免重名时覆盖已有歌曲。
        song = stem
        while nativefs.getInfo(PATH.usersPath.chart..song) do song = song..'_' end
        dir = PATH.usersPath.chart..song..'/'
        local data = {}
        ChartService:fillDefaults(data)
        selected = dir..'chart.json'
        if not nativefs.createDirectory(dir) then return messageBox:add('import_failed') end
        if not nativefs.write(dir..name, content) or not nativefs.write(selected, dkjson.encode(data)) then
            nativefs.remove(dir..name)
            nativefs.remove(selected)
            nativefs.remove(dir:gsub('/$', ''))
            return messageBox:add('import_failed')
        end
    else
        if legacy then
            local data, err = safeInput.parseTable(content)
            if not data then
                log('Error chart', err)
                return messageBox:add('Error chart')
            end
            name = stem..'.json'
            ChartService:setChart(data)
            ChartService:update()
            content = ChartService:encodeJson()
        end
        local path = dir..name
        -- 谱面导入为新难度，同名文件按导入插件的规则追加下划线，保留原谱。
        if not background then
            while nativefs.getInfo(path) do
                stem = stem..'_'
                path = dir..stem..'.json'
            end
        end
        if not nativefs.write(path, content) then return messageBox:add('import_failed') end
        if not background then selected = path end
    end
    self:flushed(song, selected)
end

menu:addObject(list, 10)
menu:addObject(charts, 20)
