--[[
    模块名: main
    描述: dakumi editor 主入口文件，定义全局变量、UI 初始化、事件循环、错误处理
    作者: qwwshs
    版本: 0.5.0c
    框架: LOVE2D 11.4

    全局变量说明:
    - DAKUMI: 版本信息
    - beat: 节拍计算工具（播放状态由 AudioService 私有持有）
    - mouse/iskeyboard: 输入状态
    - WINDOW: 窗口尺寸和缩放信息
    - PATH: 资源和用户数据路径配置
    - FONT: 字体资源
    - bg: 当前背景图片
    - Nui: Nuklear UI 实例
]]

DAKUMI           = { _VERSION = "0.6.0" }      -- 版本信息
beat             = beat                         -- 节拍计算模块（在 isRequire.lua 中初始化）
-- chart/extra_chart 已由 ChartService 私有持有，不再定义全局变量
bg               = nil                          -- 当前背景图片

--- 鼠标状态
mouse            = { x = 0, y = 0, down = false, cursor = '' }
elapsed_time     = 0 -- 应用已运行时间（秒）

--- 字体资源
local function font(size)
    return love.graphics.newFont("assets/fonts/LXGWNeoXiHei.ttf", size)
end
FONT = {
    normal = font(14), body = font(16), label = font(18), title = font(22),
    plus = font(26), heading = font(36), brand = love.graphics.newFont(23)
}

--- 键盘按下状态
iskeyboard       = {}
iskeyboard.alt   = false -- Alt 键是否按下
iskeyboard.ctrl  = false -- Ctrl 键是否按下
iskeyboard.shift = false -- Shift 键是否按下

--- 窗口信息
-- w/h: 设计分辨率, scale: 缩放比例, nowW/nowH: 实际窗口尺寸, fullscreen: 是否全屏
local viewport = require 'config.layouts.viewport'
WINDOW           = { w = viewport.w, h = viewport.h, scale = 1, nowW = viewport.w, nowH = viewport.h, fullscreen = false }

--- 路径配置
PATH             = {
    i18n = 'i18n/',                                    -- 国际化文件目录
    users = 'users/',                                  -- 用户数据根目录
    usersPath = {
        settings = 'users/',                           -- 设置文件
        hit = 'users/',                                -- 打击音效
        chart = 'users/chart/',                        -- 谱面文件
        log = 'users/log/',                            -- 日志文件
        export = 'users/export/',                      -- 导出文件
        auto_save = 'users/auto_save/',                -- 自动保存
        ui = 'users/ui/',                              -- UI 配置
        key = 'users/',                                -- 快捷键配置
    },
    plugins = 'plugins/',                              -- 插件目录（外部可访问）
    defaultBezier = '',                                -- 默认贝塞尔曲线文件路径（运行时设置）
    base = love.filesystem.getSourceBaseDirectory(),   -- 应用基础目录
    web = {
        github = "https://github.com/qwwshs/daikumi/", -- GitHub 仓库
        dakumi = "https://dakumi.qwwshs.top"           -- 官方网站
    }
}

-- 将插件目录添加到 Lua 搜索路径
package.path     = PATH.plugins .. "?.lua;" .. PATH.plugins .. "?/init.lua;" .. package.path

love.keyboard.setKeyRepeat(true) -- 启用键重复（长按时连续触发）
love.graphics.setFont(FONT.normal)
FONT.normal:setFilter("linear", "nearest")
FONT.plus:setFilter("linear", "nearest")

-- 加载所有模块和依赖
local app = require 'isRequire'
local room, input, eventBus = app.root, app.input, app.eventBus

-- 初始化插件管理器和服务层
PluginManager = require("src.utils.plugin")
local ChartService = require("src.services.chartService")
local KeyCapture = require('src.services.keyCapture')
local BpmMeasureService = require('src.services.bpmMeasureService')
local CoordinateService = require("src.services.coordinateService")
local AudioService = require("src.services.audioService")
local appliedMusicVolume = settings.music_volume
AudioService:setVolume(appliedMusicVolume / 100)
local ThemeService = require("src.services.themeService")
ThemeService:load(PATH.usersPath.ui .. 'theme.yml')

--- 插件上下文：提供给插件的服务访问接口
PluginManager:init({
    root = room,              -- 根场景，可按路径定位任意 room/group
    input = input,            -- 快捷键查询
    chart = ChartService,      -- 谱面数据服务
    eventBus = eventBus,       -- 谱面变更等全局事件
    coord = CoordinateService, -- 坐标转换服务
    audio = AudioService,      -- 音频服务
    importer = require('src.services.importService'), -- 插件审核与统一导入
    beat = beat,               -- 节拍计算模块
    settings = settings,       -- 用户设置（场景模块已完成加载）
    i18n = i18n,               -- 国际化
    WINDOW = WINDOW,           -- 窗口信息
    PATH = PATH,               -- 路径配置
})

Nui = nuklear.newUI()
local workspaceColors = require 'config.colors.theme'

function setUiTheme(theme)
    theme = theme == 'light' and 'light' or 'dark'
    settings.theme = theme
    local palette = workspaceColors.setTheme(theme, settings.ui_style)
    -- 老主题的曲库底色与文字先作为默认值，workspace 中的显式颜色优先。
    local menuColors = ThemeService:section('menu', theme)
    for key, target in pairs({dgray='base',white='text',white_half='muted',lred='red'}) do
        local override = ThemeService:color(menuColors[key])
        if override then workspaceColors[target] = override end
    end
    ThemeService:overrideColorTable(workspaceColors, 'workspace', theme)
    Nui:styleLoadColors(ThemeService:nuklearColors(theme, palette))
    if isImage and isImage.setTheme then isImage:setTheme(theme) end
    for _, name in ipairs({'play', 'demo', 'menu', 'editTool'}) do
        local ok, colors = pcall(require, 'config.colors.' .. name)
        if ok then
            ThemeService:restoreColors(colors, name)
            if colors.setTheme then colors.setTheme(theme) end
            ThemeService:overrideColorTable(colors, name == 'editTool' and 'edit_tool' or name, theme)
        end
    end
    local background = ThemeService:backgroundColor(theme)
    if background then
        love.graphics.setBackgroundColor(unpack(background))
    else
        love.graphics.setBackgroundColor(unpack(workspaceColors.base))
    end
end

setUiTheme(settings.theme)

local controls = require 'src.ui.controls'
local overlay = require 'src.ui.overlay'
local surface = require 'src.ui.surface'
local appliedStyle
room:load("start")

function love.load(arg)
    math.randomseed(os.time()) --随机数种子
    setUiTheme(settings.theme)

    --文件夹创建与检查
    nativefs.mount(PATH.base)
    nativefs.createDirectory(PATH.users)
    for k, v in pairs(PATH.usersPath) do
        nativefs.createDirectory(v)
    end

    nativefs.unmount(PATH.base)

    -- 插件目录统一负责发现和注册；此时日志目录、场景和 Nui 均已就绪。
    PluginManager.ctx.ui = Nui
    PluginManager.loadResult = require('plugins.init')(PluginManager)
    room("load")
end

function love.update(dt)
    require('src.video.export').update(dt)
    -- 在窗口布局前替换全局样式，避免弹出侧栏正在使用的局部样式。
    if appliedStyle ~= workspaceColors.style then
        if appliedStyle then Nui:stylePop() end
        Nui:stylePush(workspaceColors.widgetStyle())
        appliedStyle = workspaceColors.style
    end
    mouse.cursor = ''
    timer.update(dt)
    elapsed_time = elapsed_time + dt

    if love.window.getFullscreen() and not WINDOW.fullscreen then --全屏
        local w, h = love.graphics.getDesktopDimensions()
        WINDOW.nowW = w
        WINDOW.nowH = h
        WINDOW.scale = math.min(w / WINDOW.w, h / WINDOW.h)
        WINDOW.fullscreen = true
        love.resize(w, h)
    elseif not love.window.getFullscreen() and WINDOW.fullscreen then
        WINDOW.fullscreen = false
        WINDOW.nowW = WINDOW.w
        WINDOW.nowH = WINDOW.h
        WINDOW.scale = 1
        love.resize(WINDOW.w, WINDOW.h)
    end

    ui:transOrgin()
    Nui:styleSetFont(FONT.normal)
    local original_x, original_y = love.mouse.getPosition() --对缩放进行处理
    mouse.x, mouse.y = CoordinateService:screenToGame(original_x, original_y)

    if appliedMusicVolume ~= settings.music_volume then
        appliedMusicVolume = settings.music_volume
        AudioService:setVolume(appliedMusicVolume / 100)
    end
    AudioService:update(dt)
    BpmMeasureService:update()
    surface.reset()
    controls:begin(room.__type)
    if controls.popup then controls.popup.seen=false end
    room("update", dt)
    controls:finish()
    if controls.popup and (not controls.popup.seen or room.__type~=controls.scope) then controls:close() end
end

function love.draw()
    room("draw")
    surface.render()
    messageBox:draw()
    Nui:draw()
    surface.render(true)
    overlay.draw()
    cursor:apply(mouse.cursor)
end

-- 原生输入统一经过路由，主入口不再判断具体编辑控件。
local InputRouter = require('src.services.inputRouter')
local inputRouter = InputRouter.new({surface=surface, overlay = overlay, controls = controls, ui = Nui, root = app.root, capture = KeyCapture,
    keyboard = app.keyboard, uiKeyboard = app.uiKeyboard, mouse = app.mouse, window = app.window, report = log})
for _, method in ipairs({'keypressed', 'keyreleased', 'wheelmoved', 'mousepressed',
    'mousereleased', 'mousemoved', 'textinput', 'focus'}) do
    local event = method
    love[event] = function(...)
        if event=='focus' and not (...) then require('src.objects.workspace').pointer:cancel() end
        return inputRouter:dispatch(event, ...)
    end
end

function love.quit()
    if room.__type == 'edit' or room.__type == 'demo' then
        if not editTool:getObject('save'):confirmQuit() then return true end
    end
    require('src.video.export').cancel(true)
    room("quit")
    AudioService:unload()
end

function love.resize(w, h)
    WINDOW.nowW = w
    WINDOW.nowH = h
    WINDOW.scale = math.min(w / WINDOW.w, h / WINDOW.h)
    room("resize", w, h)
end

function love.directorydropped(path) --文件夹拖入
    room("directorydropped", path)
end

function love.filedropped(file) --文件拖入
    room("filedropped", file)
end

function love.run()
    local task=os.getenv('DAKUMI_VIDEO_JOB')
    if task and task:match('^video/%d+%-%d+$') then
        return function()
            local ok,err=xpcall(function() require('src.video.render')(task) end,debug.traceback)
            if not ok then love.filesystem.write(task..'/error.txt',tostring(err)) end
            return ok and 0 or 1
        end
    end
    love.load(love.arg.parseGameArguments(arg), arg)

    -- 首帧计时排除加载耗时。
    love.timer.step()

    local dt = 0

    -- 主循环
    return function()
        -- 处理事件
        love.event.pump()
        for name, a, b, c, d, e, f in love.event.poll() do
            if name == "quit" then
                if not love.quit or not love.quit() then
                    return a or 0
                end
            end
            love.handlers[name](a, b, c, d, e, f)
        end

        -- 计算帧间隔
        dt = love.timer.step()

        -- 更新和绘制
        Nui:frameBegin()
        love.update(dt) -- 未启用计时器时传入零
        Nui:frameEnd()
        if love.graphics.isActive() then
            -- 清屏前重置裁剪和变换，避免缩放时黑边残留上一帧。
            love.graphics.origin()
            love.graphics.setScissor()
            love.graphics.clear(love.graphics.getBackgroundColor())

            local viewportX = (WINDOW.nowW - WINDOW.w * WINDOW.scale) / 2
            local viewportY = (WINDOW.nowH - WINDOW.h * WINDOW.scale) / 2
            love.graphics.setScissor(viewportX, viewportY, WINDOW.w * WINDOW.scale, WINDOW.h * WINDOW.scale)
            love.graphics.translate(viewportX, viewportY)
            love.graphics.scale(WINDOW.scale, WINDOW.scale)
            love.draw()

            love.graphics.origin()
            love.graphics.setScissor()
            love.graphics.present()
        end
        love.timer.sleep(1 / 120) --避免100%占用CPU
    end
end

-- 错误处理

local function error_printer(msg, layer)
    print((debug.traceback("Error: " .. tostring(msg), 1 + (layer or 1)):gsub("\n[^\n]+$", "")))
end

function love.errorhandler(msg)
    local backedUp = false
    if room and (room.__type == 'edit' or room.__type == 'demo') and ChartService then
        local ok, saved = pcall(function()
            return ChartService:getPath() and ChartService:save('chart.json.auto')
        end)
        backedUp = ok and saved
    end
    msg = tostring(msg)
    if type(log) == 'function' then log("error:" .. msg) end
    error_printer(msg, 2)

    if not love.window or not love.graphics or not love.event then
        return
    end

    if not love.graphics.isCreated() or not love.window.isOpen() then
        local success, status = pcall(love.window.setMode, WINDOW.h, 600)
        if not success or not status then
            return
        end
    end

    -- 重置状态
    if love.mouse then
        love.mouse.setVisible(true)
        love.mouse.setGrabbed(false)
        love.mouse.setRelativeMode(false)
        if love.mouse.isCursorSupported() then
            love.mouse.setCursor()
        end
    end
    if love.joystick then
        -- 停止手柄振动
        for i, v in ipairs(love.joystick.getJoysticks()) do
            v:setVibration()
        end
    end
    if love.audio then love.audio.stop() end

    love.graphics.reset()
    love.graphics.setNewFont(14)

    love.graphics.setColor(1, 1, 1)

    local trace = debug.traceback()

    love.graphics.origin()

    local sanitizedmsg = {}
    for char in msg:gmatch(utf8.charpattern) do
        table.insert(sanitizedmsg, char)
    end
    sanitizedmsg = table.concat(sanitizedmsg)

    local err = {}

    table.insert(err, "Error\n")
    table.insert(err, sanitizedmsg)

    if #sanitizedmsg ~= #msg then
        table.insert(err, "Invalid UTF-8 string in error message.")
    end

    table.insert(err, "\n")

    for l in trace:gmatch("(.-)\n") do
        if not l:match("boot.lua") then
            l = l:gsub("stack traceback:", "Traceback\n")
            table.insert(err, l)
        end
    end

    local p = table.concat(err, "\n")

    p = p:gsub("\t", "")
    p = p:gsub("%[string \"(.-)\"%]", "%1")
    local function draw()
        if not love.graphics.isActive() then return end
        local pos = 70
        love.graphics.clear(89 / 255, 89 / 255, 89 / 255)
        love.graphics.printf(p, pos, pos, love.graphics.getWidth() - pos)
        love.graphics.present()
    end

    local fullErrorText = p
    local function copyToClipboard()
        if not love.system then return end
        love.system.setClipboardText(fullErrorText)
        p = p .. "\nCopied to clipboard!"
    end

    if love.system then
        p = p .. "\n\nPress Ctrl+C or tap to copy this error"
        if backedUp then p = p .. "\n\n" .. i18n:get('auto_save') end
        p = p .. "\n\nPlease provide error feedback to the software developer as mush as possible"
        p = p .. "\n\nPress Ctrl+g go to github"
    end

    return function()
        love.event.pump()

        for e, a, b, c in love.event.poll() do
            if e == "quit" then
                return 1
            elseif e == "keypressed" and a == "escape" then
                return 1
            elseif e == "keypressed" and a == "c" and love.keyboard.isDown("lctrl", "rctrl") then
                copyToClipboard()
            elseif e == "keypressed" and a == "g" and love.keyboard.isDown("lctrl", "rctrl") then --前往github
                if love.system then
                    love.system.openURL(PATH.web.github)
                end
            elseif e == "touchpressed" then
                local name = love.window.getTitle()
                if #name == 0 or name == "Untitled" then name = "Game" end
                local buttons = { "OK", "Cancel" }
                if love.system then
                    buttons[3] = "Copy to clipboard"
                end
                local pressed = love.window.showMessageBox("Quit " .. name .. "?", "", buttons)
                if pressed == 1 then
                    return 1
                elseif pressed == 3 then
                    copyToClipboard()
                end
            end
        end

        draw()

        if love.timer then
            love.timer.sleep(0.1)
        end
    end
end
