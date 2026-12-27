local widgets = require 'src.ui.widgets'
local AudioService = require('src.services.audioService')
--[[
    模块名: tabs
    描述: 标签页管理器，将右侧 edit 区域拆分为多个标签页窗口
    作者: qwwshs
    依赖: object, Nui, play, track, ChartService, demoInEdit, messageBox, i18n

    功能:
    - 标签页窗口位于 editTool 下方（同长度同 x），拖动条窗口位于其下
    - 一个标签页 = 一个 edit 区域（宽度与 edit 区域相同）
    - + 添加标签页、X 关闭标签页、拖动排序（浏览器式）、双击修改标签页代表的轨道
    - 标签页与其 edit 窗口（轨道）的横坐标时刻保持一致（含拖动、换位与标签条滚动）；
      edit 内容和遮罩由 demoInEdit 实例绘制，顶部位置条与底部信息板由 tabs 用 Nuklear 绘制
    - 每个标签页显示其轨道 note/x/w/lpos/rpos 的合并开关（同时控制可编辑与可复制）
    - 标签页本体（背景/标题/关闭按钮/合并开关/轨道号输入框/+按钮）全部由 nuklear 绘制，
      轨道号输入框内嵌在标签页标题行，输入内容清晰可见
    - 轨道 0 代表 track.track（跟随 editTool 选择的轨道）
    - 新建标签页自动分配谱面中未被占用的轨道；每个 edit 窗口顶部显示 x/w/lpos/rpos
    - 标签页数量为 1 时: demo 区域保持原大小，edit 窗口锁定在 track.track
    - 标签页数量不为 1 时: demo 区域扩大到整个区域且不可交互（覆盖 0.5 透明黑遮罩），
      edit 窗口按标签顺序从左到右排列
]]

local tabs = group:new('tabs')
local draw = require 'src.objects.workspace'
local ChartService = require("src.services.chartService")
local ThemeService = require("src.services.themeService")
local SpectrogramRuler = require('src.services.spectrogramRuler')
local demoInEdit = require 'src.objects.play.demoInEdit'
local clipboard = require("src.utils.clipboard") -- 剪贴板数据（核心），不引用 ctrl 插件
local eventBus = require("src.utils.eventBus")
tabs.layout = require 'config.layouts.tab'
local infoFont = love.graphics.newFont('assets/fonts/LXGWNeoXiHei.ttf', 11)
infoFont:setFilter('linear', 'nearest')

-- 标签页窗口有独立的 Nuklear 样式，需在每帧按当前主题取色。
local tabColors = {
    dark = {
        border = '#49454F', tab = '#211F26', activeTab = '#2B2930',
        draggedTab = '#383440', tabBorder = '#49454F',
        close = {'#36343B', '#4C292B', '#663435'},
        laneOn = {'#57447D', '#675391', '#49376C'},
        laneOff = {'#3C3942', '#48444F', '#514C59'},
        plus = {'#36343B', '#45424B', '#504D57'},
        bar = {0.129, 0.122, 0.149}, thumb = {0.65, 0.62, 0.68},
    },
    light = {
        border = '#CAC4D0', tab = '#F3EDF7', activeTab = '#FFFBFF',
        draggedTab = '#EDE7F2', tabBorder = '#CAC4D0',
        close = {'#E8E1ED', '#FFE9E6', '#FFDAD6'},
        laneOn = {'#D7C5FF', '#CAB4F7', '#BFA6EF'},
        laneOff = {'#E9E5ED', '#DED9E4', '#D4CEDC'},
        plus = {'#E8E1ED', '#DED7E6', '#D2CADB'},
        bar = {0.953, 0.929, 0.969}, thumb = {0.52, 0.49, 0.56},
    },
}

local function resolveTabColors()
    local mode = settings.theme == 'light' and 'light' or 'dark'
    local c, hex = draw.colors, draw.hex
    if c.style == 'dakumi' then return ThemeService:tabColors(mode, require('config.colors.dakumi').tabs[mode]) end
    if c.style == 'material' then return ThemeService:tabColors(mode, tabColors[mode]) end
    local controls = {hex(c.control), hex(c.hover), hex(c.controlDown)}
    return ThemeService:tabColors(mode, {
        border=hex(c.edge), tab=hex(c.bar), activeTab=hex(c.panel),
        draggedTab=hex(c.hover), tabBorder=hex(c.edge), bar=c.bar, thumb=c.dim,
        close={hex(c.control), hex(c.danger), hex(c.dangerDown)},
        laneOn={hex(c.selected), hex(c.selectedHover), hex(c.selectedDown)},
        laneOff=controls, plus=controls,
    })
end

-- 每次切换或重载主题时只合并一次用户覆盖。
local cachedTabs, cachedRevision
local function currentTabColors()
    if cachedRevision ~= draw.colors.revision then
        cachedTabs, cachedRevision = resolveTabColors(), draw.colors.revision
    end
    return cachedTabs
end

local function clamp(v, lo, hi)
    return math.max(lo, math.min(hi, v))
end

-- 频率尺默认收起；展开状态跟随各标签页保存。
local rulerExpanded = setmetatable({}, { __mode = 'k' })
local rulerToggleBounds = {}

--- 新建标签页（默认轨道 0 = 跟随 track.track）
local function newTab(trackId)
    local tab = {
        track = trackId or 0,
        edit = {scroll=true,jump=true,track_alpha=true,track_line_alpha=true,rotate=true, note = true, x = true, w = true, lpos = true, rpos = true },  -- 各轨道类型可编辑
        copy = {scroll=true,jump=true,track_alpha=true,track_line_alpha=true,rotate=true, note = true, x = true, w = true, lpos = true, rpos = true },  -- 各轨道类型可复制
        renaming = false,
        renameBuf = { value = '' },
    }
    -- edit 窗口实例：窗口渲染（裁剪/遮罩/标题/内容）由实例自行完成
    tab.editView = demoInEdit:new{ tabbed = true, tab = tab }
    return tab
end

tabs.list = {}
tabs.active = 1          -- 活动标签页
tabs.offset = 0          -- 标签条横向滚动偏移
tabs.maxOffset = 0       -- 最大滚动偏移
tabs.drag = nil          -- 拖拽排序状态 {index, grabX}
tabs.scrollDrag = false  -- 拖动条拖拽状态
tabs._scrollGrab = 0     -- 拖动条按下点相对滑块左缘的偏移
tabs._lastClick = { index = 0, time = 0 } -- 双击检测
tabs._renameRect = nil   -- 重命名输入框位置（标签页标题行）

function tabs:load()
    -- 从 play.layout / WINDOW 推导布局值，避免魔法硬编码
    local ly = self.layout
    local wl = WINDOW or {}
    local pl = play and play.layout
    local w = wl.w or 1600
    local h = wl.h or 900
    local contentW = (pl and (pl.x + pl.w)) or (w - 400 + 20)  -- 1600 - sidebar.w
    local toolLayout = require 'config.layouts.editTool'
    local editToolH = toolLayout.h
    local editToolY = toolLayout.y

    ly.tabBar = { x = 0, y = editToolY + editToolH, w = contentW, h = 70 }
    ly.scroll = { x = 0, y = ly.tabBar.y + ly.tabBar.h, w = contentW, h = 22 }
    local regionTop = (pl and pl.y) or editToolY + editToolH + ly.tabBar.h + ly.scroll.h
    local regionH = h - regionTop
    ly.region = { y = regionTop, h = regionH }
    ly.tabW = (pl and pl.edit and pl.edit.w) or 300
    ly.demoW = (pl and pl.demo and pl.demo.w) or 900
    ly.regionW = (pl and pl.w) or 1200

    self.list = { newTab(0) }
    self.active = 1
    self.offset = 0
    self.maxOffset = 0
    self.drag = nil
    self.scrollDrag = false
    self._scrollGrab = 0
    self._lastClick = { index = 0, time = 0 }
    self._renameRect = nil
    clipboard:convertTabsToPlay()
    self('load')
end

-- ============================================================
-- 查询辅助
-- ============================================================

function tabs:isSingle()
    return ChartService:isEditingEventGroup() ~= nil or #self.list <= 1
end

-- 单标签页只在右侧画标签栏，左侧预览直接衔接工具栏。
function tabs:previewTop()
    if #self.list == 1 and not ChartService:isEditingEventGroup() then return self.layout.tabBar.y end
    return self.layout.region.y
end

--- 解析标签页的实际轨道（0 = 跟随 track.track）
function tabs:getTabTrack(tab,org)
    if tab.track == 0 then
        if org then
            return 0
        end
        return track.track
    end
    return tab.track
end

--- 标签条内容总宽度（含行说明槽与 + 按钮）
function tabs:layoutWidth()
    return self.layout.gutter + #self.list * self.layout.tabW + self.layout.plusW
end

--- 标签页 i 的 edit 窗口 x（与标签条中该标签页的横坐标时刻一致，含行说明槽与滚动偏移；
--  拖拽中的标签页跟随鼠标，编辑区域随标签页一起位移）
function tabs:windowX(i)
    if self:isSingle() then
        return play.layout.edit.x
    end
    if self.drag and i == self.drag.index then
        return mouse.x - self.drag.grabX
    end
    local ly = self.layout
    return ly.tabBar.x + ly.gutter - self.offset + (i - 1) * ly.tabW
end

--- 标签页标题：轨道数，有轨道名则为 名字（第几轨）
function tabs:tabTitle(tab)
    local tr = self:getTabTrack(tab)
    local name = ChartService:getTrackField(tr, 'name')
    if name and name ~= '' then
        return name .. ' (' .. tr .. ')'
    end
    return tostring(tr)
end

--- 解析鼠标所在 edit 窗口的轨道类型（多标签页）
-- @treturn number|nil 标签页下标
-- @treturn string|nil 轨道类型
function tabs:getLane(x, y)
    local region = self.layout.region
    if x < self.layout.gutter or y < region.y or y > region.y + region.h then return nil end
    if self:isSingle() then
        local lane = trackSequence:getType(x)
        if lane then return 1, lane end
        return nil
    end
    for i = 1, #self.list do
        local wx = self:windowX(i)
        if x >= wx and x < wx + self.layout.tabW then
            local k = math.floor((x - wx) / play.layout.edit.interval) + 1
            if k >= 1 and k <= 5 then return i, self.layout.lane[k] end
            return i, nil
        end
    end
    return nil
end

--- 鼠标所在的标签页下标（用于粘贴基准轨道）
function tabs:getTabAtMouse()
    local region = self.layout.region
    if mouse.x < self.layout.gutter or mouse.y < region.y or mouse.y > region.y + region.h then return nil end
    if self:isSingle() then return 1 end
    for i = 1, #self.list do
        local wx = self:windowX(i)
        if mouse.x >= wx and mouse.x < wx + self.layout.tabW then return i end
    end
    return nil
end

-- ============================================================
-- 标签页操作
-- ============================================================

--- 新建标签页并自动分配到当前轨道
function tabs:addTab()
    table.insert(self.list, newTab(0))
    self.active = #self.list
    self.maxOffset = math.max(0, self:layoutWidth()-self.layout.tabBar.w)
    self.offset = self.maxOffset
end

function tabs:closeTab(i)
    if #self.list <= 1 then
        return
    end
    table.remove(self.list, i)
    if self.active == i then
        self.active = math.min(i, #self.list)
    elseif self.active > i then
        self.active = self.active - 1
    end
    if self.active < 1 then self.active = 1 end
    if self.active == 1 then
        self.list[1].track = 0
    end
    if #self.list == 1 then
        clipboard:convertTabsToPlay()
    end
end

-- ============================================================
-- 重命名
-- ============================================================

function tabs:renamingIndex()
    for i, tab in ipairs(self.list) do
        if tab.renaming then return i end
    end
    return nil
end

function tabs:isRenaming()
    return self:renamingIndex() ~= nil
end

function tabs:startRename(i)
    for k, tab in ipairs(self.list) do
        tab.renaming = (k == i)
    end
    local tab = self.list[i]
    tab.renameBuf = {value = tostring(self:getTabTrack(tab, 'org'))}
    tab.focusRename = true
end

--- 提交输入：把该标签页改为输入的轨道号（0 = 跟随 track.track；非整数则保持原轨道）
function tabs:commitRename()
    local ri = self:renamingIndex()
    if not ri then return end
    local tab = self.list[ri]
    local v = (tab.renameBuf and tab.renameBuf.value) or ''
    v = v:gsub('%s+$', '')
    local n = tonumber(v)
    if n and n >= 0 and n == math.floor(n) then
        if self:isSingle() and n > 0 then
            track:to('track', n)
            tab.track = 0
        else
            tab.track = n
        end
    end
    tab.renaming = false
end

function tabs:cancelRename()
    local ri = self:renamingIndex()
    if ri then self.list[ri].renaming = false end
end

-- ============================================================
-- 滚动条
-- ============================================================

function tabs:scrollClick(x)
    if self.maxOffset <= 0 then return end
    local ly = self.layout
    local thumbW = math.max(30, ly.scroll.w * ly.scroll.w / self:layoutWidth())
    local thumbX = ly.scroll.x + (ly.scroll.w - thumbW) * (self.offset / self.maxOffset)
    if x >= thumbX and x <= thumbX + thumbW then
        -- 记录按下点相对滑块左缘的偏移，拖动时滑块跟手
        self.scrollDrag = true
        self._scrollGrab = x - thumbX
    else
        local frac = (x - ly.scroll.x - thumbW / 2) / (ly.scroll.w - thumbW)
        self.offset = clamp(frac * self.maxOffset, 0, self.maxOffset)
    end
end

function tabs:scrollToMouse()
    local ly = self.layout
    local thumbW = math.max(30, ly.scroll.w * ly.scroll.w / self:layoutWidth())
    local thumbX = mouse.x - self._scrollGrab
    local frac = (thumbX - ly.scroll.x) / (ly.scroll.w - thumbW)
    self.offset = clamp(frac * self.maxOffset, 0, self.maxOffset)
end

-- ============================================================
-- nuklear 窗口
-- ============================================================

--- 透明窗口样式（仅边框，区域内容由 love.graphics 绘制）
local function transparentWindow(colors)
    return {
        ['window'] = {
            ['background'] = '#00000000',
            ['fixed background'] = '#00000000',
            ['border color'] = colors.border,
            ['padding'] = { x = 0, y = 0 },
            ['header'] = {
                ['normal'] = '#00000000',
                ['hover'] = '#00000000',
                ['active'] = '#00000000',
            },
        },
    }
end

local function editInfoStyle(padding)
    local colors = currentTabColors()
    return {
        ['window'] = {
            ['background'] = colors.info_background or draw.hex(draw.colors.panel),
            ['fixed background'] = colors.info_background or draw.hex(draw.colors.panel),
            ['border color'] = colors.info_border or draw.hex(draw.colors.edge),
            ['padding'] = padding,
        },
    }
end

-- 顶部显示轨道位置，底部显示其余信息；两块面板都由 Nuklear 绘制。
local function drawEditInfo(tab, index, x, width)
    local trackId = tabs:getTabTrack(tab)
    local nowX, nowW = fEvent:get(trackId, AudioService:getCurrentBeat(), true)
    local leftPos = nowX - nowW / 2
    local rightPos = nowX + nowW / 2
    local trackName = ChartService:getTrackField(trackId, 'name') or ''
    local hidden = ChartService:getTrackField(trackId, 'w0thenShow') == 0

    local topY = tabs:isSingle() and tabs.layout.scroll.y or tabs.layout.region.y
    local topHeight = tabs.layout.scroll.h
    local topName = 'edit_position_' .. index
    local rulerKey = index == 'event_group' and 'event_group' or tab
    local narrow = width < 240
    local showRuler = not narrow and settings.spectrogram == 1 and settings.spectrogram_ruler ~= 0
    local expanded = rulerExpanded[rulerKey] == true
    Nui:stylePush(editInfoStyle({ x = 3, y = 0 }))
    Nui:styleSetFont(infoFont)
    Nui:windowSetBounds(topName, x, topY, width, topHeight)
    if Nui:windowBegin(topName, x, topY, width, topHeight, 'border', 'background') then
        -- 横向滚动到边缘时只显示能完整放下的字段。
        local columns = width < 124 and 1 or narrow and 2 or 4
        Nui:layoutRow('dynamic', 18, showRuler and 5 or columns)
        Nui:label('X ' .. math.roundToPrecision(nowX, 100))
        if columns >= 2 then Nui:label('W ' .. math.roundToPrecision(nowW, 100)) end
        if columns == 4 then
            Nui:label('L ' .. math.roundToPrecision(leftPos, 100))
            Nui:label('R ' .. math.roundToPrecision(rightPos, 100))
        end
        if showRuler then
            widgets.button(expanded and '^' or 'v')
            rulerToggleBounds[rulerKey] = {
                x = x + width * 0.8, y = topY, w = width * 0.2, h = topHeight,
                index = type(index) == 'number' and index or nil,
            }
        end
    end
    Nui:windowEnd()
    Nui:styleSetFont(FONT.normal)
    Nui:stylePop()

    -- 频率控件紧贴位置栏下方；收起时不占编辑区域空间。
    if expanded and showRuler then
        local rulerY = topY + topHeight
        local rulerHeight = 32
        local rulerName = 'edit_spectrogram_ruler_' .. index
        Nui:stylePush(editInfoStyle({ x = 3, y = 0 }))
        Nui:styleSetFont(infoFont)
        Nui:windowSetBounds(rulerName, x, rulerY, width, rulerHeight)
        if Nui:windowBegin(rulerName, x, rulerY, width, rulerHeight, 'border', 'background') then
            SpectrogramRuler:draw(Nui, x, width)
        end
        Nui:windowEnd()
        Nui:styleSetFont(FONT.normal)
        Nui:stylePop()
    end

    -- 两侧读数从同一条底边开始。位置数值在顶端常驻，高度不足时不重复。
    local y = math.max(tabs.layout.region.y+topHeight, settings.judge_line_y + play.layout.footerGap)
    local height = WINDOW.h-y
    if height < 28 then return end
    local name = 'edit_info_' .. index
    local showState = height >= 76 and width >= 124
    local showPosition = height >= 138 and not narrow
    local rowsHeight = showPosition and 106 or showState and 50 or 24
    Nui:stylePush(editInfoStyle({x=12,y=math.max(1,math.floor((height-rowsHeight)/2))}))
    Nui:windowSetBounds(name, x, y, width, height)
    if Nui:windowBegin(name, x, y, width, height, 'border', 'background') then
        local title = i18n:get('track') .. '  ' .. trackId
        if trackName ~= '' then title = title..'    /    '..trackName end
        local compact = height < 76 and not narrow
        Nui:layoutRow('dynamic', 22, compact and {0.56,0.44} or 1)
        Nui:label(draw.fit(FONT.normal, title, (width-36)*(compact and 0.56 or 1)))
        if compact then
            Nui:label('W = 0    '..i18n:get(hidden and 'hide' or 'do_not_hide'), 'right')
        end
        if showState then
            Nui:layoutRow('dynamic', 22, 2)
            Nui:label(narrow and 'W = 0' or i18n:get('zero width'))
            Nui:label(i18n:get(hidden and 'hide' or 'do_not_hide'), 'right')
        end
        if showPosition then
            Nui:layoutRow('dynamic', 22, 2)
            Nui:label('X     ' .. math.roundToPrecision(nowX, 100))
            Nui:label('W     ' .. math.roundToPrecision(nowW, 100))
            Nui:label('L     ' .. math.roundToPrecision(leftPos, 100))
            Nui:label('R     ' .. math.roundToPrecision(rightPos, 100))
        end
    end
    Nui:windowEnd()
    Nui:stylePop()
end

-- ============================================================
-- 生命周期
-- ============================================================

function tabs:update(dt)
    rulerToggleBounds = {}
    local editing = ChartService:isEditingEventGroup()
    if editing then
        local ly = self.layout
        play.layout.demo.w = ly.demoW
        self.drag, self.scrollDrag = nil, false
        local name = 'event_group_edit_mode'
        if Nui:windowBegin(name, ly.tabBar.x, ly.tabBar.y, ly.tabBar.w,
            ly.tabBar.h, 'border', 'background') then
            Nui:layoutRow('dynamic', ly.tabBar.h - 12, 1)
            Nui:label(i18n:get('event_group.editing') .. ': ' .. editing)
        end
        Nui:windowEnd()
        drawEditInfo({track = 0}, 'event_group', play.layout.edit.x, ly.tabW)
        return
    end
    self('update', dt)
    local ly = self.layout
    local colors = currentTabColors()

    -- 拖动条拖拽
    if self.scrollDrag then
        if love.mouse.isDown(1) then
            self:scrollToMouse()
        else
            self.scrollDrag = false
        end
    end

    -- 标签拖拽排序（浏览器式，实时换位；重命名时不响应拖拽）
    if self.drag and not self:isRenaming() then
        if love.mouse.isDown(1) then
            local curX = mouse.x - self.drag.grabX
            local target = clamp(math.floor((curX - (ly.tabBar.x + ly.gutter - self.offset) + ly.tabW / 2) / ly.tabW) + 1, 1, #self.list)
            if target ~= self.drag.index then
                local tab = table.remove(self.list, self.drag.index)
                table.insert(self.list, target, tab)
                if self.active == self.drag.index then
                    self.active = target
                elseif self.drag.index < self.active and target >= self.active then
                    self.active = self.active - 1
                elseif self.drag.index > self.active and target <= self.active then
                    self.active = self.active + 1
                end
                self.drag.index = target
            end
        else
            self.drag = nil
        end
    end

    self.maxOffset = math.max(0, self:layoutWidth() - ly.tabBar.w)
    self.offset = clamp(self.offset, 0, self.maxOffset)

    -- demo 宽度随标签页数量切换
    if self:isSingle() then
        play.layout.demo.w = ly.demoW
    else
        play.layout.demo.w = ly.regionW
    end

    -- 空白边框由 draw 绘制，不能用整块 Nuklear 窗口覆盖原生编辑区域。
    -- 透明窗口也会消费输入，导致谱面进度条和时间滚轮收不到事件。
    for i = 1, #self.list do
        self.list[i].editView.x = self:windowX(i)
    end

    for i, tab in ipairs(self.list) do
        local x = self:windowX(i)
        local left = math.max(ly.gutter, x)
        local width = math.min(x+ly.tabW, ly.tabBar.x+ly.tabBar.w)-left
        if width >= 80 then drawEditInfo(tab, i, left, width) end
    end

    -- 标签页窗口（标签页本体全部由 nuklear 绘制）
    local closeIdx = nil -- 关闭按钮点击延迟到循环后处理，避免遍历中修改列表
    for i = 1, #self.list do
        local tab = self.list[i]
        local name = 'tab' .. i
        local tx = self:windowX(i)
        local width = math.min(ly.tabW, ly.tabBar.x+ly.tabBar.w-tx)
        if width < 80 or tx+width <= 0 then goto continue end
        local bg = colors.tab
        if i == self.active then bg = colors.activeTab end
        if self.drag and i == self.drag.index then bg = colors.draggedTab end
        Nui:stylePush({
            ['window'] = {
                ['background'] = bg,
                ['fixed background'] = bg,
                ['border color'] = colors.tabBorder,
                ['padding'] = { x = 2, y = 2 },
            },
        })
        Nui:windowSetBounds(name, tx + 1, ly.tabBar.y + 1, width - 2, ly.tabBar.h - 2)
        if Nui:windowBegin(name, tx + 1, ly.tabBar.y + 1, width - 2, ly.tabBar.h - 2, 'border') then
            widgets.begin(name,{x=math.max(tx,ly.tabBar.x),y=ly.tabBar.y,w=math.min(width,tx+width-ly.tabBar.x),h=ly.tabBar.h})
            if tab.renaming then
                -- 轨道号输入框（内嵌标题行，标签页背景不透明，内容清晰可见）
                Nui:layoutRow('dynamic', ly.titleH - 6, {0.7,0.3})
                if tab.focusRename then
                    Nui:editFocus()
                    Nui:editSetSelection(0, #tab.renameBuf.value)
                    tab.focusRename = false
                end
                ui:edit('simple', tab.renameBuf)
                if widgets.button(i18n:get('cancel')) then self:cancelRename() end
            else
                -- 标题 + 关闭按钮
                Nui:layoutRow('dynamic', ly.titleH - 6, { (width - ly.closeW) / width, ly.closeW / width })
                local str = ''
                if tab.track == 0 then
                    str = '    /    '..i18n:get('now_track')
                end
                Nui:label(i18n:get('track')..'  '..self:tabTitle(tab)..str)
                if Nui:widgetIsHovered() then Nui:tooltip(i18n:get('track title hint')) end
                Nui:stylePush({
                    ['button'] = {
                        ['normal'] = colors.close[1],
                        ['hover'] = colors.close[2],
                        ['active'] = colors.close[3],
                    },
                })
                if widgets.button('x') then
                    closeIdx = i
                end
                Nui:stylePop()
            end
            -- 标题行与合并开关行之间的空隙
            Nui:layoutRow('dynamic', ly.gapH, 1)
            Nui:label('')
            -- 合并开关行（编/复合并：同一开关同时控制可编辑与可复制）
            Nui:layoutRow('dynamic', ly.rowH, 5)
            for k = 1, 5 do
                local lane = ly.lane[k]
                local on = tab.edit[lane]
                Nui:stylePush({
                    ['button'] = {
                        ['normal'] = on and colors.laneOn[1] or colors.laneOff[1],
                        ['hover'] = on and colors.laneOn[2] or colors.laneOff[2],
                        ['active'] = on and colors.laneOn[3] or colors.laneOff[3],
                    },
                })
                local label = ChartService:isEditingEffect() and i18n:get('lane.'..lane) or lane
                if widgets.button(label,lane) then
                    tab.edit[lane] = not on
                    tab.copy[lane] = tab.edit[lane]
                end
                if Nui:widgetIsHovered() and (lane == 'track_alpha' or lane == 'track_line_alpha') then
                    Nui:tooltip(i18n:get(lane))
                end
                Nui:stylePop()
            end
            widgets.finish()
        end
        Nui:windowEnd()
        Nui:stylePop()
        ::continue::
    end
    if closeIdx then
        self:closeTab(closeIdx)
    end

    -- + 按钮窗口（始终创建，避免 windowBegin 返回 false 导致按钮失效）
    local contentX = ly.tabBar.x + ly.gutter - self.offset
    local px = self:isSingle() and play.layout.edit.x - ly.plusW or contentX + #self.list * ly.tabW
    local plusVisible = px+ly.plusW <= ly.tabBar.x+ly.tabBar.w
    local bx = plusVisible and (px + (self:isSingle() and ly.buttonPad*2 or ly.hitPad)) or -200
    local bp = ly.buttonPad
    Nui:windowSetBounds('tabs_plus', bx, ly.tabBar.y + bp, ly.plusW - bp * 2, ly.tabBar.h - bp * 2)
    Nui:stylePush(transparentWindow(colors))
    if Nui:windowBegin('tabs_plus', bx, ly.tabBar.y + bp, ly.plusW - bp * 2, ly.tabBar.h - bp * 2) then
        Nui:layoutRow('dynamic', ly.tabBar.h - bp * 2 - 2, 1)
        Nui:stylePush({
            ['button'] = {
                ['normal'] = colors.plus[1],
                ['hover'] = colors.plus[2],
                ['active'] = colors.plus[3],
            },
        })
        widgets.begin('tabs.add',ly.tabBar)
        if widgets.button('+') then
            self:addTab()
        end
        widgets.finish()
        if Nui:widgetIsHovered() then Nui:tooltip(i18n:get('add tab')) end
        Nui:stylePop()
    end
    Nui:windowEnd()
    Nui:stylePop()

    -- 拖拽中的标签页与重命名中的标签页保持在最上层
    if self.drag then
        Nui:windowSetFocus('tab' .. self.drag.index)
    end
    local ri = self:renamingIndex()
    if ri then
        local tx = self:windowX(ri)
        self._renameRect = { x = tx, y = ly.tabBar.y, w = ly.tabW, h = ly.titleH }
        Nui:windowSetFocus('tab' .. ri)
    else
        self._renameRect = nil
    end

end

-- 展开按钮由主鼠标事件优先处理，避免点击被编辑区当作放置操作。
function tabs:handleRulerToggleClick(x, y, button)
    if button ~= 1 then return false end
    for key, r in pairs(rulerToggleBounds) do
        if x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h then
            rulerExpanded[key] = not rulerExpanded[key]
            if r.index then self.active = r.index end
            return true
        end
    end
    return false
end

function tabs:draw()
    if ChartService:isEditingEventGroup() then return end
    --限制绘制范围，避免超过范围到sidebar区域
    local ly = self.layout
    local colors = currentTabColors()

    -- 单页时标签下方直接显示位置读数，多页时才需要横向滚动条。
    local left = self:isSingle() and play.layout.edit.x or ly.tabBar.x
    draw.box(colors.bar, left, ly.tabBar.y, ly.tabBar.x+ly.tabBar.w-left, ly.tabBar.h)
    if not self:isSingle() then
        draw.box(colors.bar, ly.scroll.x, ly.scroll.y, ly.scroll.w, ly.scroll.h)
        if self.maxOffset > 0 then
            local thumbW = math.max(30, ly.scroll.w * ly.scroll.w / self:layoutWidth())
            local thumbX = ly.scroll.x + (ly.scroll.w - thumbW) * (self.offset / self.maxOffset)
            draw.box(colors.thumb, thumbX, ly.scroll.y + 3, thumbW, ly.scroll.h - 6)
        end
    end

    -- 多标签页：demo 全屏时覆盖 0.5 透明黑遮罩
    if not self:isSingle() then
        love.graphics.setColor(0, 0, 0, 0.5)
        love.graphics.rectangle('fill', play.layout.demo.x, ly.region.y, play.layout.demo.w, ly.region.h)
    end

    -- 多标签页：绘制每个标签页的 edit 区域（拖拽中的最后绘制，保持最上层）
    if not self:isSingle() then
        local order = {}
        for i = 1, #self.list do
            if not (self.drag and i == self.drag.index) then
                order[#order + 1] = i
            end
        end
        if self.drag then order[#order + 1] = self.drag.index end
        for _, i in ipairs(order) do
            -- 窗口内容与遮罩由 editView 实例绘制；顶部位置条由 Nuklear 处理。
            -- 左缘再同步一次：+ 按钮新建标签页发生在 update 同步循环之后，当帧即需绘制
            local v = self.list[i]
            v.editView.x = self:windowX(i)
            v.editView:draw()
        end
    end
    self('draw')
    -- 保留区域边框的主题配色，不创建会消费输入的 UI 壳窗口。
    love.graphics.push('all')
    draw.clip(play.layout.x, ly.tabBar.y, play.layout.w, WINDOW.h - ly.tabBar.y)
    love.graphics.setLineWidth(1)
    love.graphics.setColor(ThemeService:color(colors.border))
    local function border(x, y, w, h)
        love.graphics.rectangle('line', x + 0.5, y + 0.5, w - 1, h - 1)
    end
    if not self:isSingle() then border(ly.scroll.x, ly.scroll.y, ly.scroll.w, ly.scroll.h) end
    local top = self:previewTop()
    border(play.layout.demo.x, top, self:isSingle() and ly.demoW or ly.regionW, WINDOW.h-top)
    for i = 1, #self.list do border(self:windowX(i), ly.region.y, ly.tabW, ly.region.h) end
    love.graphics.pop()
    -- edit 窗口绘制完成：广播给叠加层（ctrl 插件在此画框选标记与粘贴预览）
    eventBus:emit('tabs:edit_content_drawn')
end

function tabs:mousepressed(x, y, button, istouch, presses)
    if ChartService:isEditingEventGroup() then return end
    self('mousepressed', x, y, button, istouch, presses)
    if button ~= 1 then return end
    local ly = self.layout

    if x >= ly.tabBar.x+ly.tabBar.w then return end
    -- 拖动条
    if y >= ly.scroll.y and y <= ly.scroll.y + ly.scroll.h then
        self:scrollClick(x)
        return
    end

    if y < ly.tabBar.y or y > ly.tabBar.y + ly.tabBar.h then
        -- 点击 edit 窗口使其标签页成为活动
        if not self:isSingle() and y >= ly.region.y and y <= ly.region.y + ly.region.h then
            for i = 1, #self.list do
                local wx = self:windowX(i)
                if x >= wx and x < wx + ly.tabW then
                    self.active = i
                    return
                end
            end
        end
    end
end

-- 标题行属于场景手势，先于 Nuklear 窗口命中；关闭按钮和输入框仍沿用原生控件。
function tabs:handleTitleClick(x, y, button)
    if button ~= 1 or ChartService:isEditingEventGroup() then return false end
    if self:isRenaming() then
        local r = self._renameRect
        if r and x >= r.x and x < r.x+r.w and y >= r.y and y < r.y+r.h then return false end
        self:commitRename()
    end
    local ly = self.layout
    if y < ly.tabBar.y or y >= ly.tabBar.y+ly.titleH or x < ly.tabBar.x or x >= ly.tabBar.x+ly.tabBar.w then
        return false
    end
    for i in ipairs(self.list) do
        local tx = self:windowX(i)
        local width = math.min(ly.tabW, ly.tabBar.x+ly.tabBar.w-tx)
        if width >= 80 and x >= tx and x < tx+width-ly.closeHitW then
            self.active = i
            local now = love.timer.getTime()
            if self._lastClick.index == i and now-self._lastClick.time < 0.4 then
                self._lastClick = {index=0,time=0}
                self.drag = nil
                self:startRename(i)
            else
                self._lastClick = {index=i,time=now}
                if not self:isSingle() then self.drag = {index=i,grabX=x-tx} end
            end
            return true
        end
    end
    return false
end

function tabs:wheelmoved(x, y)
    if ChartService:isEditingEventGroup() then return end
    self('wheelmoved', x, y)
    if self.maxOffset <= 0 then return end
    local ly = self.layout
    if mouse.y < ly.tabBar.y or mouse.y > ly.scroll.y + ly.scroll.h then return end
    self.offset = clamp(self.offset - y * 40, 0, self.maxOffset)
end

function tabs:keypressed(key)
    if ChartService:isEditingEventGroup() then return end
    self('keypressed', key)
    if not self:isRenaming() then return end
    if key == 'return' or key == 'kpenter' then
        self:commitRename()
    elseif key == 'escape' then
        self:cancelRename()
    end
end

return tabs
