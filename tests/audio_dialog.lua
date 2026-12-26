-- 只模拟文件选择结果，既不启动外部程序，也不访问用户目录。
local dialog = require 'src.utils.audioDialog'
local picker = require 'src.objects.menu.picker'
local view = require 'src.objects.workspace'
require 'src.utils.file'

local platform, desktop = 'Linux', 'KDE'
local results, commands, imported = {}, {}, {}
love = {system={getOS=function() return platform end}}
os.getenv = function(key) if key == 'XDG_CURRENT_DESKTOP' then return desktop end end
io.popen = function(command)
    commands[#commands+1] = command
    local result = assert(table.remove(results, 1), 'unexpected dialog')
    return {read=function() return result end, close=function() end}
end
i18n = {get=function(_, name) return name end}
nativefs = {newFile=function(name) return name end}
menu = {filedropped=function(_, file) imported[#imported+1] = file end}
local fallback, browse = 0, picker.browse
picker.browse = function() fallback = fallback + 1 end

-- KDE 取消不能转到第二个选框，桌面工具缺失才使用替代方案。
results = {'\n1'}
picker:open()
assert(commands[1]:match('^kdialog') and #commands == 1 and not view.modal)
assert(#imported == 0 and fallback == 0)
desktop = 'GNOME'
results = {'\n127',"/home/user/测试 'B' (2).WAV\n\n0"}
picker:open()
assert(commands[2]:match('^zenity') and commands[3]:match('^kdialog'))
assert(imported[1] == "/home/user/测试 'B' (2).WAV" and not view.modal)
results = {'\n127','\n127'}
picker:open()
assert(fallback == 1 and #imported == 1)

platform = 'OS X'
results = {'\n\n0', '/tmp/夏日.ogg\n\n0'}
picker:open()
assert(fallback == 1 and #imported == 1)
picker:open()
assert(commands[#commands]:find('choose file',1,true) and imported[2]=='/tmp/夏日.ogg')

-- 两种桌面都使用谱面专用文件过滤器，取消后直接返回。
results = {'\n\n0','\n1'}
picker:open('chart')
assert(commands[#commands]:find('choose file of type {"json", "d3"}',1,true))
platform = 'Linux'
picker:open('chart')
assert(commands[#commands]:find('*.json *.d3 *.JSON *.D3',1,true))
assert(#imported == 2 and fallback == 1)
assert(not pcall(dialog.open, 'title', {'json', 'bad;name'}))

platform = 'Windows'
dialog.open = function() return true, nil end
picker:open()
assert(#imported == 2 and fallback == 1)
dialog.open = function() return true, 'C:/Music/测试.mp3' end
picker:open()
assert(imported[3]=='C:/Music/测试.mp3')
dialog.open = function() error('unavailable') end
log = function() end
picker:open()
assert(fallback == 2)
-- 谱面选择器按已注册的导入格式过滤。键名、命令和路径必须相互独立。
local manager = require 'src.utils.plugin'
local chartTitle, list
manager:register({name='picker-test',type='import',review=function() end,import=function() end,
    extensions={'T3PKG','json','t3proj','bad;name'}})
dialog.open = function(title, extensions)
    chartTitle, list = title, table.concat(extensions,',')
    return true, 'C:/Charts/星光.T3PKG'
end
picker:open('chart')
assert(chartTitle == 'import chart' and list == 'json,d3,t3pkg,t3proj')
assert(imported[4] == 'C:/Charts/星光.T3PKG' and picker.formats.d3 and not picker.formats.mp3)
dialog.open = function() return true, nil end
picker:open('chart')
assert(#imported == 4 and fallback == 2)
picker:open()
assert(picker.formats.ogg and not picker.formats.json)
-- 系统选择器不可用时，内置浏览器也应切换相同的文件类型。
dialog.open = function() return false end
picker.browse = browse
nativefs.getWorkingDirectory = function() return '/fixtures' end
nativefs.getDriveList = function() return {} end
nativefs.getDirectoryItemsInfo = function()
    return {{name='demo.wav',type='file'}, {name='folder',type='directory'},
        {name='chart.JSON',type='file'}, {name='bundle.T3PKG',type='file'}}
end
picker:open('chart')
assert(view.modal and #picker.entries == 3 and picker.entries[1].type == 'directory')
assert(picker.entries[2].name == 'bundle.T3PKG' and picker.entries[3].name == 'chart.JSON')
view.modal = false
picker:open()
assert(view.modal and #picker.entries == 2 and picker.entries[2].name == 'demo.wav')
manager:unregister('picker-test')
print('PASS: native chart and audio dialogs, plugin filters, cancellation, fallback, Unicode')
