-- 重构前的 Dakumi 控件和轨道标签配色，沿用 b96c89a。
local nuklear = {
  dark = {
    ['text'] = '#FFFFFF',
    ['window'] = '#000000',
    ['header'] = '#202020',
    ['border'] = '#000000',
    ['button'] = '#000000',
    ['button hover'] = '#3D3D3D',
    ['button active'] = '#7C7D80',
    ['toggle'] = '#2D2D2D',
    ['toggle hover'] = '#3D3D3D',
    ['toggle cursor'] = '#1E6F9F',
    ['select'] = '#2d2d2d',
    ['select hover'] = '#3D3D3D',
    ['select active'] = '#232323',
    ['slider'] = '#2D2D2D',
    ['slider cursor'] = '#1E6F9F',
    ['slider cursor hover'] = '#2596D1',
    ['slider cursor active'] = '#1A5A7A',
    ['property'] = '#202020',
    ['edit'] = '#2D2D2D',
    ['edit cursor'] = '#F0F0F0',
    ['combo'] = '#2D2D2D',
    ['chart'] = '#3D3D3D',
    ['chart color'] = '#1E6F9F',
    ['chart color highlight'] = '#FF5555',
    ['scrollbar'] = '#202020',
    ['scrollbar cursor'] = '#404040',
    ['scrollbar cursor hover'] = '#505050',
    ['scrollbar cursor active'] = '#1E6F9F',
    ['tab header'] = '#202020'
  },
  light = {
    ['text'] = '#25282C', ['window'] = '#F1F2F4', ['header'] = '#D9DDE2',
    ['border'] = '#B8BEC6', ['button'] = '#E4E7EB', ['button hover'] = '#D1D7DE',
    ['button active'] = '#B7C6D8', ['toggle'] = '#D9DDE2', ['toggle hover'] = '#CBD2DA',
    ['toggle cursor'] = '#4387C5', ['select'] = '#E4E7EB', ['select hover'] = '#D1D7DE',
    ['select active'] = '#C7D2DF', ['slider'] = '#D9DDE2', ['slider cursor'] = '#4387C5',
    ['slider cursor hover'] = '#3478B6', ['slider cursor active'] = '#28649A',
    ['property'] = '#E4E7EB', ['edit'] = '#FFFFFF', ['edit cursor'] = '#25282C',
    ['combo'] = '#FFFFFF', ['chart'] = '#E4E7EB', ['chart color'] = '#4387C5',
    ['chart color highlight'] = '#D94A4A', ['scrollbar'] = '#D9DDE2',
    ['scrollbar cursor'] = '#AEB6C0', ['scrollbar cursor hover'] = '#929DAA',
    ['scrollbar cursor active'] = '#4387C5', ['tab header'] = '#D9DDE2'
  }
}

local tabs = {
    dark = {
        border = '#4A4A4A', tab = '#26262B', activeTab = '#45454D',
        draggedTab = '#3D3D47', tabBorder = '#73737A',
        close = {'#4A4A52', '#8C8C8C', '#A0A0A5'},
        laneOn = {'#388CD9', '#2A6FB5', '#1E6F9F'},
        laneOff = {'#525257', '#5E5E63', '#46464B'},
        plus = {'#333338', '#3D3D47', '#45454D'},
        bar = {0.09, 0.09, 0.10}, thumb = {0.35, 0.35, 0.38},
    },
    light = {
        border = '#AAB4C0', tab = '#D9DEE5', activeTab = '#F2F4F7',
        draggedTab = '#C9D4E0', tabBorder = '#9CA8B5',
        close = {'#DDE3EA', '#C8D3DF', '#B6C5D3'},
        laneOn = {'#A6CDEA', '#8FBCDF', '#75AAD2'},
        laneOff = {'#CDD6DF', '#BFCBD6', '#ACBBC9'},
        plus = {'#DDE3EA', '#C8D3DF', '#B6C5D3'},
        bar = {0.82, 0.85, 0.89}, thumb = {0.58, 0.64, 0.71},
    },
}

-- 新工作区沿用原版控件色，补充列表选中、危险操作和文字对比色。
local workspace = {}
for mode, p in pairs(nuklear) do
    local dark = mode == 'dark'
    workspace[mode] = {
        base=dark and '#000000' or '#EDF0F5', panel=dark and '#161616' or p.window,
        bar=p.header, field=p.edit, control=p.button, hover=p['button hover'],
        controlDown=p['button active'], edge=tabs[mode].border, subtle=p.header,
        text=p.text, muted=dark and '#CCCCCC' or '#48505A', dim=dark and '#999999' or '#606873',
        accent=dark and '#67B9F3' or '#235D90', bright=p['slider cursor hover'],
        pressed=p['slider cursor active'], primary='#1E6F9F', primaryHover='#237BAB',
        primaryDown='#1A5A7A', ink='#FFFFFF', selected=dark and '#303D49' or '#C7DCEE',
        selectedHover=dark and '#394C5D' or '#BAD2E8', selectedDown=dark and '#244462' or '#A6CDEA',
        onSelected=p.text, red=dark and '#FF8585' or '#AD2525',
        danger=dark and '#552525' or '#FFDADA', dangerDown=dark and '#441919' or '#FFC4C4',
        gold=dark and '#F3C676' or '#865400', blue=p['slider cursor'], violet=p['slider cursor hover'],
        cover=dark and '#202020' or '#D9DDE2',
    }
end
return {radius=0, border=0, shadow=0, workspace=workspace, nuklear=nuklear, tabs=tabs}
