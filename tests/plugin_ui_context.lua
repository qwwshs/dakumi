-- 移除全局 UI 后，插件的侧栏仍可通过注入上下文绘制。
require('src.utils.room')
local function block() error('不得读取全局 UI 或翻译器') end
Nui = setmetatable({}, {__index = block})
i18n = setmetatable({}, {__index = block})
love = {mouse = {isDown = function() return false end}}
package.loaded['src.services.audioService'] = {}
local calls = {}
local ui
ui = setmetatable({}, {__index = function(_, method)
    return function(self, ...)
        assert(self == ui, 'UI 接收者必须是注入对象')
        calls[method] = (calls[method] or 0) + 1
        if method == 'slider' then local _, value = ...; return type(value) == 'number' and value or false end
        return method == 'windowBegin' or method == 'contextualBegin'
    end
end})
local context = {ui = ui, i18n = {get = function(_, key) return key end}}
local home = group:new('nil')
local host = room:new('sidebar')
host:addGroup(home)
context.root = {findContainer = function() return host end}
for _, name in ipairs({'equalizer', 'takana'}) do
    local plugin = require('plugins.' .. name .. '.init')
    plugin.init(context)
    local pane = host:getGroup(name)
    assert(pane, name .. ' 侧栏注册失败')
    pane:Nui()
    assert(calls.label and calls.slider)
    plugin.destroy(context)
    assert(not host:getGroup(name), name .. ' 侧栏卸载失败')
end
print('PASS: 插件独立 UI 上下文与侧栏卸载')
