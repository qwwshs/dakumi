local ui = require 'src.objects.workspace'
local Audio = require 'src.services.audioService'
local charts = object:new('select_chart')
local layoutUI = require "src.ui.layout"
local box = require('config.layouts.menu').chartSelect
local view = require 'src.objects.menu.view'
local actions=layoutUI.row(box.x,box.w,14,{-1,146,200})
local c = ui.colors
local function tr(key) return i18n:get(key) end
charts.first = 1

function charts:reveal()
    local n, index = #menu.chartInfo.chart_name, menu.selectChartPos
    self.first = layoutUI.visible(self.first,n,box.rows,index)
end

function charts:move(step)
    local n = #menu.chartInfo.chart_name
    local index = menu.selectChartPos + step
    if index >= 1 and index <= n then menu:selectChart(index) end
end

function charts:keypressed(key)
    if key == 'left' then self:move(-1) elseif key == 'right' then self:move(1) end
end

function charts:wheelmoved(_,dy)
    if ui.inside(box.x,box.y-100,box.w,box.rows*box.row+180) then self:move(dy < 0 and 1 or -1) end
end

function charts:draw()
    local rows = menu.chartInfo.chart_name
    local x,w = box.x,box.w
    ui.box(c.edge,x,384,w,1)
    ui.text(tr('charts'),x,419,c.text,FONT.title)
    ui.text(#rows,x+100,420,c.dim)
    ui.button(x+w-146,400,146,38,'plus',tr('new chart'),view.newChart)
    ui.box(c.panel,x,448,w,36,12)
    for _, col in ipairs({{64,'chart'}, {410,'chartor'}, {650,'BPM'}, {812,'note'}, {969,'event'}}) do
        ui.text(tr(col[2]),x+col[1],466,c.muted,FONT.normal)
    end
    if #rows == 0 then ui.text(tr('Create a chart first'),x,610,c.muted,FONT.label,w,'center') end
    local last
    self.first,last=layoutUI.visible(self.first,#rows,box.rows)
    for i = self.first,last do
        local y = box.y + (i-self.first)*box.row
        local row = rows[i]
        local selected = i == menu.selectChartPos
        local hot = ui.target(x,y,w,box.row,function(presses)
            menu:selectChart(i)
            if presses == 2 then view.open() end
        end,row.file)
        if hot or selected then
            local fill = selected and (hot and c.selectedHover or c.selected) or c.panel
            ui.box(fill,x,y+1,w,box.row-2,16)
        end
        if selected and c.style ~= 'material' then ui.box(c.accent,x,y+8,3,box.row-16) end
        local color = not row.is_true_chart and c.red or selected and c.onSelected or c.text
        ui.icon('chart',x+32,y+28,color,18)
        ui.text(row.name,x+64,y+28,color,FONT.label,320)
        if row.is_true_chart then
            ui.text(row.chartor ~= '' and row.chartor or '—',x+410,y+28,c.muted,FONT.body,211)
            ui.text(row.bpm,x+650,y+28,c.text,FONT.body,138)
            ui.text(row.notes,x+812,y+28,c.text)
            ui.text(row.events,x+969,y+28,c.text)
        else
            ui.text(tr('Error chart'),x+410,y+28,c.red)
        end
        if selected then ui.icon('check',x+w-28,y+28,c.accent,18) end
    end
    local top,size=layoutUI.scrollbar(box,self.first,#rows)
    if top then ui.box(c.dim,x+w+6,top,4,size,2) end
    local entry = rows[menu.selectChartPos]
    ui.text(entry and entry.file or '',x,808,c.dim,FONT.body,550)
    ui.button(actions[2].x,786,actions[2].w,44,'delete',tr('delete chart'),entry and view.deleteChart,'danger')
    local canOpen = entry and entry.is_true_chart and Audio:getSource()
    ui.button(actions[3].x,786,actions[3].w,44,'edit',tr('edit chart'),canOpen and view.open,'primary','Enter')
end

return charts
