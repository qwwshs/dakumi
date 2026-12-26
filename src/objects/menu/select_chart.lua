local ui = require 'src.objects.workspace'
local Audio = require 'src.services.audioService'
local charts = object:new('select_chart')
local box = require('config.layouts.menu').chartSelect
local view = require 'src.objects.menu.view'
local c = ui.colors
local function tr(key) return i18n:get(key) end
charts.first = 1

function charts:reveal()
    local n, index = #menu.chartInfo.chart_name, menu.selectChartPos
    self.first = math.max(1,index-box.rows+1,math.min(index,n-box.rows+1,self.first))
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
    ui.button(x+w-304,400,146,38,'import',tr('import chart'),view.importChart)
    ui.button(x+w-146,400,146,38,'plus',tr('new chart'),view.newChart)
    ui.box(c.panel,x,448,w,36,4)
    for _, col in ipairs({{64,'chart'}, {410,'chartor'}, {650,'BPM'}, {812,'note'}, {969,'event'}}) do
        ui.text(tr(col[2]),x+col[1],466,c.muted,FONT.normal)
    end
    if #rows == 0 then ui.text(tr('Create a chart first'),x,610,c.muted,FONT.label,w,'center') end
    for i = self.first,math.min(self.first+box.rows-1,#rows) do
        local y = box.y + (i-self.first)*box.row
        local row = rows[i]
        local selected = i == menu.selectChartPos
        local hot = ui.target(x,y,w,box.row,function(presses)
            menu:selectChart(i)
            if presses == 2 then view.open() end
        end,row.file)
        if hot or selected then ui.box(selected and c.selected or c.panel,x,y,w,box.row,4) end
        if selected then ui.box(c.accent,x,y+8,3,box.row-16,1) end
        local color = not row.is_true_chart and c.red or selected and c.accent or c.text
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
        ui.box(c.subtle,x,y+box.row-1,w,1)
    end
    if #rows > box.rows then
        local k = box.rows*box.row/#rows
        ui.box(c.hover,x+w+6,box.y+(self.first-1)*k,4,k*box.rows,2)
    end
    local entry = rows[menu.selectChartPos]
    ui.text(entry and entry.file or '',x,808,c.dim,FONT.body,550)
    ui.button(1190,786,146,44,'delete',tr('delete chart'),entry and view.deleteChart,'danger')
    local canOpen = entry and entry.is_true_chart and Audio:getSource()
    ui.button(1350,786,200,44,'edit',tr('edit chart'),canOpen and view.open,'primary','Enter')
end

return charts
