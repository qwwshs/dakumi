local room = require("src.utils.room").room
local edit = room:new("edit")
_G.edit = edit
local SpectrogramRuler = require('src.services.spectrogramRuler')

local play = require 'src.rooms.play'
local palette = require 'src.objects.editTool.palette'
local toolbar = require 'src.objects.editTool.toolbar'
local renderPanel=require 'src.video.panel'
local slider = require 'src.objects.play.slider'
local shortcuts = require 'src.objects.play.shortcuts'
_G.play = play
local sidebar = require 'src.rooms.sidebar'
_G.sidebar = sidebar
local editTool = require 'src.rooms.editTool'
_G.editTool = editTool
local demo = require 'src.rooms.demo'
_G.demo = demo
local tabs = require 'src.rooms.tabs'
_G.tabs = tabs

transIndex = {
    bezier = 1, --默认贝塞尔索引
    easings = 1 --默认缓动索引
}
function edit:load()
    editTool.menuOpen, editTool.pendingPaste = nil, nil
    play.pan, play.rightPress = nil, nil
    palette:choose('select')
    shortcuts:close()
    self('load')
    demo('load')
end

function edit:update(dt)
    if self.returnToLibrary then
        self.returnToLibrary = false
        room:to('menu')
        return
    end
    if renderPanel.open then
        play:updateTracks()
        toolbar.update(editTool)
        renderPanel.update()
        return
    end
    self('update',dt)
    shortcuts:update()
end

function edit:draw()
    self('draw')
    slider:drawBar()
end

function edit:keypressed(key)
    if shortcuts.open then return end
    if input('demo') then return demo:toggle() end
    self('keypressed',key)
end

-- 特殊控件的优先命中属于场景，输入路由不依赖 tabs。
function edit:inputBeforeUI(method, x, y, button)
    if renderPanel.open then return renderPanel.input(method,x,y,button) end
    if shortcuts.open then return shortcuts:inputBeforeUI(method, x, y, button) end
    if toolbar.menuInput(editTool, method, x, y, button) then return true end
    if method == 'mousepressed' then
        -- 下拉框覆盖标签条时先让 Nuklear 处理选项及外部点击。
        if editTool.menuOpen or palette.filterOpen or editTool:getObject('noteOptions').open then return false end
        return tabs:handleTitleClick(x,y,button)
    end
    if method == 'keypressed' and tabs:isRenaming() then
        tabs:keypressed(x)
        return true
    end
end

-- UI 消费滚轮后，只通知工具栏和侧栏，避免同时滚动谱面。
function edit:uiWheelmoved(x, y)
    if renderPanel.open then return end
    if shortcuts.open or editTool.menuOpen or play.pan then return end
    if SpectrogramRuler:wheelmoved(x,y) then return end
    if mouse.y < editTool.layout.y + editTool.layout.h then editTool:wheelmoved(x, y) end
    sidebar:wheelmoved(x, y)
end

function edit:mousepressed( x, y, button, istouch, presses )
    if renderPanel.open then return end
    if shortcuts.open or editTool.menuOpen then return end
    if slider:contains(x,y) then return slider:mousepressed(x,y,button) end
    if SpectrogramRuler:contains(x, y) then return end
    if button == 1 and palette:use(x,y) then return end
    self('mousepressed',x, y, button)
end

function edit:wheelmoved(x,y)
    if renderPanel.open then return end
    if shortcuts.open or editTool.menuOpen or play.pan then return end
    if SpectrogramRuler:wheelmoved(x,y) then return end
    self('wheelmoved',x,y)
end

function edit:settings()
    self('settings')
    demo('settings')
end

function edit:resize(w, h)
    self('resize',w,h)
    demo('resize',w,h)
end

function edit:quit()
    self('quit')
    demo('quit')
end


edit:addGroup(play, 10)
-- 保留插件的 edit/demo 挂载路径，只有根场景选中 demo 时才分发。
edit:addRoom(demo, 20)
edit:addGroup(editTool, 30)
edit:addGroup(tabs, 40)
edit:addGroup(sidebar, 50)

room:addRoom(edit, 0)
room:addRoom(demo, 0)

return edit
