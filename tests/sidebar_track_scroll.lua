-- 侧边栏轨道入口与滚轮回归；只用内存 UI，不读写用户数据。
require('src.utils.room')

local labels = {}
FONT={normal={getWidth=function() return 1 end}}
local S=require 'src.ui.surface'
local ctx=require 'src.ui.controls'
local widgets=require 'src.ui.widgets'
local button=widgets.button
widgets.button=function(text,...)
    labels[#labels+1]=text
    return button(text,...)
end
package.loaded['src.ui.native']={plugin=function(_,_,_,fn) fn() end}
ui={edit=function() S.next() end}
track = {track = 1}
i18n = {get = function(_, key) return key end}
sidebar = {
    displayed_content = 'track',
    layout = {x = 1220, y = 0, w = 380, h = 900, uiH=38},
}
demo = {open = false}
mouse = {x = 1450, y = 400}
fTrack = {track_get_all_track = function() return {} end}
play = {get_all_track_pos = function() return {} end}

local home = require('src.objects.sidebar.nil')
for i, name in ipairs({'operation history', 'equalizer', 'takana'}) do
    home:addObject({Nui = function() labels[#labels + 1] = name end}, i * 10)
end
S.begin('home',sidebar.layout)
home:Nui()
S.finish()
assert(table.concat(labels, ',') ==
    'chart info,track,settings,event_group.title,custom_trans.title,operation history,equalizer,takana',
    'track should be above settings and plugin entries')

package.loaded['src.services.chartService']={getTrackField=function() end}
local trackPage = require('src.objects.sidebar.track')
local ids={}
for i=1,180 do ids[i]=i end
fTrack.track_get_all_track=function() return ids end
local function frame()
    S.reset()
    ctx:begin('edit')
    local p=S.begin('track',sidebar.layout,{px=14,py=10})
    trackPage:Nui()
    local list={x=p.x,y=p.y,w=p.w,h=S.remaining()}
    trackPage.listBounds=list
    S.begin(trackPage.listName,list,{scroll=true,step=trackPage.layout.uiH})
    trackPage:NuiList()
    S.finish()
    S.finish()
    return list
end
local list=frame()
assert(not S.wheel(1400,list.y-10,-1),'filter header scrolled the list')
assert(S.wheel(1400,list.y+10,-1))
assert(S.scroll[trackPage.listName]==trackPage.layout.uiH)
assert(frame().y==list.y,'filter header moved')
assert(#ctx.items<60,'offscreen tracks registered controls')
assert(S.wheel(1400,list.y+10,1) and S.scroll[trackPage.listName]==0)
S.wheel(1400,list.y+10,-1000)
local limit=S.panels[2].limit
assert(limit>0 and S.scroll[trackPage.listName]==limit)
trackPage.filterExpanded=false
assert(frame().y<list.y,'collapsed filters did not resize the viewport')
ids={}
frame()
assert(ctx:hit(1450,list.y+50)==nil)
assert(S.scroll[trackPage.listName]==0)
local empty=false
for i=1,S.count do
    if S.commands[i][1]=='track_filter.empty' then empty=true end
end
assert(empty,'empty track list needs a visible explanation')
print('PASS: sidebar order, plugin slots, independent scrolling and list clipping')
