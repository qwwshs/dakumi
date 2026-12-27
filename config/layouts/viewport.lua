-- 逻辑画布只在这里定尺寸，物理窗口缩放由 CoordinateService 处理。
local layout=require 'src.ui.layout'
local w,h=1600,900
local columns=layout.row(0,w,0,{-1,20,380})
return {w=w,h=h,content=columns[1],sidebar=columns[3],tabH=70,scrollH=22}
