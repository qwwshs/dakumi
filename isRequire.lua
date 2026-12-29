--[[
    模块名: isRequire
    描述: 集中加载所有依赖模块和源码模块
    作者: qwwshs

    加载顺序说明:
    1. 平台/语言内置模块 (utf8, socket, ffi)
    2. GUI 框架 (nuklear)
    3. 序列化/工具库 (serpent, yaml, timer, moonshine, cursor)
    4. 核心系统模块 (file, pass, eventBus, room, window, meta)
    5. 业务逻辑模块 (beat, event, note, clipboard, editState, log, string, table, save)
    6. 数据处理库 (nativefs, dkjson, easings, bezier, math, track, input)，随后装配模型/服务接口
    7. UI 和对象模块 (messageBox, i18n, allImage, ui)
    8. 场景模块 (edit, menu, start)
    9. 插件管理器上下文初始化 (main.lua)
    10. 内置插件注册
]]

-- ============================================================
-- 第1层: 平台/语言内置模块
-- ============================================================
utf8 = require("utf8")        -- UTF-8 字符串处理（LuaJIT/LOVE2D 内置）
socket = require("socket")    -- 网络通信（LuaSocket）
ffi = require("ffi")          -- LuaJIT FFI，用于调用 C 语言库

-- ============================================================
-- 第2层: GUI 框架
-- ============================================================
-- 从快捷方式等位置启动合并版时，用户目录及外部语言包均以 EXE 所在目录为准。
if love.system.getOS()=='Windows' and love.filesystem.isFused() then
    assert(require('src.utils.nativefs').setWorkingDirectory(love.filesystem.getSourceBaseDirectory()))
elseif love.system.getOS()~='Windows' then
    package.cpath=love.filesystem.getSource()..'/?.so;'..package.cpath
end
nuklear = require 'nuklear'                        -- Nuklear 即时模式 GUI（通过 DLL 加载）

-- ============================================================
-- 第3层: 序列化/工具库（第三方库，不可修改）
-- ============================================================
serpent = require("src.utils.serpent")    -- Lua 表序列化库
yaml = require("src.utils.yaml")         -- YAML 解析库
timer = require("src.utils.timer")       -- 定时器库（基于 hump.timer）
moonshine = require("src.utils.moonshine") -- 后处理特效库
cursor = require 'src.utils.cursor'      -- 鼠标光标样式管理

-- ============================================================
-- 第4层: 核心系统模块
-- ============================================================
require('src.utils.file')    -- 文件工具函数（getFileExtension）
require('src.utils.pass')    -- 空函数占位符
eventBus = require('src.utils.eventBus')  -- 事件总栈（全局发布/订阅，模块间解耦）

local sceneSystem = require("src.utils.room") -- 返回显式场景接口，旧模块使用兼容别名
require("src.utils.window")  -- 窗口坐标变换管理
require('src/objects/meta')  -- 元数据定义（meta_chart, meta_event, meta_note, meta_bpm, meta_track 等）

-- ============================================================
-- 第5层: 业务逻辑模块
-- ============================================================
require("src.utils.beat")    -- 节拍/时间计算模块
fEvent = require("src.utils.event")  -- 事件处理模块
fNote = require("src.utils.note")    -- 音符处理模块

require("src.utils.log")     -- 日志系统
require("src.utils.string")  -- 字符串工具函数
require("src.utils.table")   -- 表工具函数（eq, copy, find, fill）
clipboard = require("src.utils.clipboard")  -- 选区/剪贴板数据与纯变换（ctrl 插件承担交互；依赖 table.copy，必须在 table 之后）
editState = require("src.utils.editState")  -- 编辑器与扩展共享的交互状态
require("src.utils.save")    -- 谱面保存功能

-- ============================================================
-- 第6层: 数据处理库
-- ============================================================
nativefs = require("src.utils.nativefs")  -- 原生文件系统（绕过 LOVE2D 沙箱）
dkjson = require("src.utils.dkjson")      -- JSON 解析/序列化库
easings = require('src.utils.easings')    -- 缓动函数库

require("src.utils.bezier")  -- 贝塞尔曲线计算
require("src.utils.math")    -- 数学工具函数（分数运算、区间判断等）

fTrack = require("src.utils.track")  -- 轨道管理模块
input = require("src.utils.input")   -- 快捷键输入管理
local uiKeyboard = {}
input:init({fs = nativefs, json = dkjson, keyboard = iskeyboard, uiKeyboard = uiKeyboard,
    defaults = meta_key.__index, path = PATH.usersPath.key .. 'key.json', log = log})

-- 启动入口负责装配具体实现；utils 工具自身不向上 require 服务和对象。
local chartAccess = require('src.services.chartService')
local coordinates = require('src.services.coordinateService')
local audio = require('src.services.audioService')
audio:init({chart = chartAccess, events = eventBus, report = log, backend = {
    newSource = love.audio.newSource, newSoundData = love.sound.newSoundData,
    newThread = love.thread.newThread, newChannel = love.thread.newChannel,
    setEffect = love.audio.setEffect,
    readAudio = function(path)
        -- 在线程启动前取得文件快照，不依赖菜单稍后解除的目录挂载。
        local data = nativefs.newFileData(PATH.base .. '/' .. path)
        if data then return data end
        return love.filesystem.newFileData(path)
    end,
}})
coordinates.trackPositions = function() return play.now_all_track_pos end
fEvent:init({openPage = function(...) sidebar:to(...) end, chart = chartAccess, event = require('src.models.Event'), coordinates = coordinates})
fNote:init({chart = chartAccess, note = require('src.models.Note'), coordinates = coordinates})
fTrack:init({chart = chartAccess, demoWidth = function() return play.layout.demo.w end})

-- ============================================================
-- 第7层: UI 和对象模块
-- ============================================================
require('src.objects.messageBox')  -- 消息提示框组件
require('src/objects.i18n')        -- 国际化模块
require('src.objects.allImage')    -- 图片资源加载
ui = require("src.objects.ui")     -- UI 工具函数封装

-- ============================================================
-- 第8层: 场景模块
-- ============================================================
require("src.rooms.edit")   -- 编辑场景（包含 play, sidebar, editTool, demo 子场景）
require("src.rooms.menu")   -- 菜单场景
require("src.rooms.start")  -- 启动场景

-- ============================================================
-- 第9层: 插件系统（在 main.lua 中初始化）
-- ============================================================
-- 服务已在工具装配阶段加载；main.lua 初始化 PluginManager 并提供这些服务。
-- 插件统一在 love.load 中由 plugins/init.lua 自动发现、注册并按层挂载

-- 新入口使用显式上下文；旧场景的全局别名暂时保留，便于分批迁移。
return {root = sceneSystem.room, input = input, eventBus = eventBus, keyboard = iskeyboard, uiKeyboard = uiKeyboard,
    mouse = mouse, window = WINDOW, paths = PATH, uiFactory = nuklear, audio = audio}
