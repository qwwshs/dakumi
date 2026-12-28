local S=require 'src.ui.surface'
local widgets=require 'src.ui.widgets'
local controls=require 'src.ui.controls'
local draw=require 'src.objects.workspace'
local export=require 'src.video.export'
local panel={open=false}
local width,height,fps={value='1920'},{value='1080'},{value='60'}
local hits,selected=true,1
local codecs={{'CPU · x264','libx264'},{'NVIDIA · NVENC','h264_nvenc'},
    {'AMD · AMF','h264_amf'},{'Intel · QSV','h264_qsv'}}
if love.system.getOS()=='OS X' then
    codecs={codecs[1],{'Apple · VideoToolbox','h264_videotoolbox'}}
elseif love.system.getOS()=='Linux' then
    codecs={codecs[1],codecs[2]}
end
local function bounds()
    return {x=(WINDOW.w-520)/2,y=(WINDOW.h-426)/2,w=520,h=426}
end
function panel.show()
    controls:cancel()
    panel.open=true
end
function panel.close()
    controls:cancel()
    panel.open=false
end
function panel.input(method,x,y,button)
    if method=='keypressed' then
        if x=='escape' then panel.close() end
        return true
    end
    if method=='mousepressed' then
        local r=bounds()
        if x<r.x or x>=r.x+r.w or y<r.y or y>=r.y+r.h then
            if button==1 then panel.close() end
            return true
        end
    end
end
function panel.update()
    local c=draw.colors
    S.fill(0,0,WINDOW.w,WINDOW.h,{0,0,0,0.53})
    local p=S.begin('render-video',bounds(),{px=24,py=20,gap=10,dx=12,layer=controls.layer.modal,
        fill=c.panel,border=c.edge})
    S.row(36,{0.78,0.22})
    p.font=FONT.title
    S.label('渲染视频')
    p.font=FONT.normal
    local close=widgets.button('关闭')
    S.row(22,1)
    S.label('MP4   /   H.264 + AAC',nil,c.muted)
    if not export.running() then
        S.row(22,3)
        S.label('宽度（像素）'); S.label('高度（像素）'); S.label('帧率（FPS）')
        S.row(36,3)
        ui:edit('field',width); ui:edit('field',height); ui:edit('field',fps)
        S.row(22,1)
        S.label('视频编码器')
        S.row(34,2)
        for i,codec in ipairs(codecs) do
            if widgets.button(codec[1],i,i==selected and 'primary' or nil) then selected=i end
        end
        S.row(28,1)
        hits=widgets.checkbox('混入打击音',hits,'hits')
    else
        S.row(48,1)
        p.font=FONT.body
        S.label('可关闭窗口继续编辑，任务将在后台运行。')
        p.font=FONT.normal
        local r=p.clip
        local percent=tonumber(export.status:match('(%d+)%%')) or 0
        S.fill(r.x+24,r.y+166,p.w,6,c.edge)
        S.fill(r.x+24,r.y+166,p.w*percent/100,6,c.accent)
    end
    S.at(24,326,p.w,26)
    S.label(export.status,nil,c.accent)
    S.at(24,364,222,38)
    if export.directory then
        if widgets.button('打开导出目录') then love.system.openURL((export.directory:sub(1,1)=='/' and 'file://' or 'file:///')..export.directory) end
    else S.label(PATH.usersPath.export..'video/',nil,c.muted) end
    S.at(258,364,238,38)
    if export.running() then
        if widgets.button('取消渲染') then export.cancel() end
    elseif widgets.button('开始渲染','start','primary') then
        export.start(tonumber(width.value),tonumber(height.value),tonumber(fps.value),codecs[selected][2],hits)
    end
    S.finish()
    if close then panel.close() end
end
return panel
