-- 编辑器与扩展共享的交互状态。
return {
    demoCaptured = false,  -- 直观编辑开启时，游玩区按节拍点选轨道并暂停框选
    draggingEvent = false, -- 拖拽刷新侧栏时保留当前事件的编辑事务
    fastScroll = false,
}
