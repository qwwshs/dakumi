-- 通过真实输入路由点击事件页的过渡下拉框，检查绘制、写回和撤销。
local Chart = require 'src.services.chartService'
local Picker = require 'src.objects.sidebar.transPicker'
local ctx = require 'src.ui.controls'
local overlay = require 'src.ui.overlay'

return function(step,point,tapKey)
    local page = sidebar:getGroup('event')
    local event = Chart:getEvent(1)
    local popup = ctx.popup
    local function click(x,y)
        point(x,y)
        love.mousepressed(mouse.x,mouse.y,1,false,1)
        love.mousereleased(mouse.x,mouse.y,1,false,1)
    end
    local function open(id)
        for _,item in ipairs(ctx.items) do
            if item.id:find('inspector-event:'..tostring(id)..':',1,true) then
                click(item.x+item.w/2,item.y+item.h/2)
                return
            end
        end
        error('找不到过渡下拉框')
    end
    local function pick(i)
        assert(popup==ctx.popup and popup.id==Picker)
        local x,y,w,h = overlay.cell(popup,i)
        assert(y+h<=WINDOW.h and x+w<=WINDOW.w)
        click(x+w/2,y+h/2)
    end
    local function changeType(index)
        assert(popup.id==page.transType)
        click(popup.bounds.x+20,popup.bounds.y+popup.row*(index-0.5)+6)
    end
    if step==1 then
        ctx:close()
        sidebar:to('nil')
        local custom = {['波浪']='return t+math.sin(t*6.28)*0.1'}
        for i=1,18 do custom['curve'..i]='return t*t' end
        Chart:setChart({custom_trans=custom,event={{track=1,type='x',beat={1,0,1},beat2={3,0,1},
            from=25,to=75,trans={type='easings',easings=3}}}})
        Chart:load()
        sidebar:to('event',1)
    elseif step==2 then
        open(Picker)
    elseif step==3 then
        assert(popup.selected==6 and popup.direction==3)
        local seen = {[1]=true}
        for i,prefix in ipairs({'in_', 'out_', 'in_out_'}) do
            pick(i+1)
            for index=5,#popup.items do
                local item = popup.items[index]
                assert(easings[item.value]==easings[prefix..item.label:lower()])
                seen[item.value]=true
            end
        end
        for i=1,#easings do assert(seen[i],'缓动缺少编号 '..i) end
    elseif step==4 then
        assert(event:getEasings()==3,'预览方向提前修改了事件')
        tapKey('escape')
        assert(not ctx.popup and sidebar.displayed_content=='event')
        open(Picker)
    elseif step==5 then
        pick(4)
        pick(5)
    elseif step==6 then
        assert(not popup and event:getEasings()==16 and transIndex.easings==16)
        open(Picker)
    elseif step==7 then
        pick(1)
    elseif step==8 then
        assert(event:getEasings()==1)
        open(page.transType)
    elseif step==9 then
        changeType(1)
    elseif step==10 then
        assert(event:getTransType()=='bezier' and table.eq(event:getTransData(),{0,0,1,1}))
        open(Picker)
    elseif step==11 then
        assert(#popup.items==#fEvent.bezier)
        local _,_,w = overlay.cell(popup,1)
        for i,item in ipairs(popup.items) do
            assert(table.eq(item.value,fEvent.bezier[i]))
            assert(FONT.normal:getWidth(item.label)<=w-6 and FONT.normal:getWidth(item.second)<=w-6,
                '贝塞尔预设坐标未完整显示 '..i)
        end
        pick(#popup.items)
    elseif step==12 then
        assert(transIndex.bezier==#fEvent.bezier and table.eq(event:getTransData(),fEvent.bezier[transIndex.bezier]))
        page.transv.value='0.4,0,0.6,1'
    elseif step==13 then
        assert(table.eq(event:getTransData(),{0.4,0,0.6,1}))
        open(page.transType)
    elseif step==14 then
        changeType(3)
    elseif step==15 then
        assert(event:getTransType()=='custom')
        open(Picker)
    elseif step==16 then
        assert(popup.items[1].value=='' and popup.items[20].label=='波浪')
        for i=1,10 do love.wheelmoved(0,-1) end
        assert(popup.first>1 and popup.first+popup.visible-1>=20)
    elseif step==17 then
        pick(20)
    elseif step==18 then
        assert(not popup and event:getCustomTrans()=='波浪' and page.customName.value=='波浪')
        local trans=dkjson.decode(Chart:encodeJson()).event[1].trans
        assert(trans.type=='custom' and trans.custom=='波浪')
        sidebar:to('nil')
        assert(redo:undo() and Chart:getEvent(1):getEasings()==3 and Chart:getEvent(1):getTransType()=='easings')
        assert(redo:redoOne() and Chart:getEvent(1):getCustomTrans()=='波浪')
        sidebar:to('event',1)
    elseif step==19 then
        open(Picker)
    elseif step==20 then
        assert(popup.selected==20 and popup.first>1)
        click(500,500)
        assert(not ctx.popup and sidebar.displayed_content=='event')
        print('PASS: 事件过渡网格、方向与编号、贝塞尔坐标、自定义名称、滚动及撤销')
        return true
    end
end
