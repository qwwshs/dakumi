-- 返回 (已处理, 文件路径)。用户取消时返回 true, nil，只有不可用才回退到内置选择器。
local dialog = {}
local win

local function windows(title, filterText)
    local ffi = require 'ffi'
    if not win then
        ffi.cdef[[
            typedef struct {
                uint32_t lStructSize;
                void *hwndOwner, *hInstance;
                const wchar_t *lpstrFilter;
                wchar_t *lpstrCustomFilter;
                uint32_t nMaxCustFilter, nFilterIndex;
                wchar_t *lpstrFile;
                uint32_t nMaxFile;
                wchar_t *lpstrFileTitle;
                uint32_t nMaxFileTitle;
                const wchar_t *lpstrInitialDir, *lpstrTitle;
                uint32_t Flags;
                uint16_t nFileOffset, nFileExtension;
                const wchar_t *lpstrDefExt;
                intptr_t lCustData;
                void *lpfnHook;
                const wchar_t *lpTemplateName;
                void *pvReserved;
                uint32_t dwReserved, FlagsEx;
            } DakumiOpenFileW;
            int __stdcall GetOpenFileNameW(DakumiOpenFileW *);
            uint32_t __stdcall CommDlgExtendedError(void);
            void *__stdcall GetActiveWindow(void);
            int __stdcall MultiByteToWideChar(unsigned, uint32_t, const char *, int, wchar_t *, int);
            int __stdcall WideCharToMultiByte(unsigned, uint32_t, const wchar_t *, int, char *, int, const char *, int *);
        ]]
        win = {dlg = ffi.load('comdlg32'), user = ffi.load('user32')}
    end

    local function wide(text)
        -- 按长度转换，保留过滤器里的 NUL 分隔符，末尾由零初始化补齐。
        local value = ffi.new('wchar_t[?]', #text+1)
        assert(ffi.C.MultiByteToWideChar(65001,0,text,#text,value,#text) > 0)
        return value
    end
    local filter = wide(filterText)
    local caption, path = wide(title), ffi.new('wchar_t[32768]')
    local ofn = ffi.new('DakumiOpenFileW')
    ofn.lStructSize, ofn.hwndOwner = ffi.sizeof(ofn), win.user.GetActiveWindow()
    ofn.lpstrTitle, ofn.lpstrFilter, ofn.nFilterIndex = caption, filter, 1
    ofn.lpstrFile, ofn.nMaxFile = path, 32768
    -- 资源管理器样式、文件和路径必须存在、不切换编辑器工作目录、隐藏只读框。
    ofn.Flags = 0x80000 + 0x1000 + 0x800 + 0x8 + 0x4
    if win.dlg.GetOpenFileNameW(ofn) == 0 then
        return win.dlg.CommDlgExtendedError() == 0
    end
    local n = ffi.C.WideCharToMultiByte(65001,0,path,-1,nil,0,nil,nil)
    if n < 2 then return false end
    local bytes = ffi.new('char[?]', n)
    if ffi.C.WideCharToMultiByte(65001,0,path,-1,bytes,n,nil,nil) == 0 then return false end
    return true, (ffi.string(bytes):gsub('\\','/'))
end

local function run(command, cancelCode)
    -- LuaJIT 的 pipe:close() 在不同系统上不一定能返回子进程退出码。
    local pipe = io.popen(command .. [[ 2>/dev/null; printf '\n%d' "$?"]], 'r')
    if not pipe then return false end
    local output = pipe:read('*a')
    pipe:close()
    local path, code = output:match('^(.*)\n(%d+)$')
    if not code then return false end
    if tonumber(code) == cancelCode then return true end
    if code ~= '0' then return false end
    path = path:gsub('\n$', '')
    return true, path ~= '' and path or nil
end

-- 只允许字母和数字组成的扩展名进入系统过滤器，标题和用户路径不参与命令拼接。
function dialog.open(title, extensions)
    extensions = extensions or {'mp3', 'ogg', 'wav'}
    local patterns = {}
    for _, ext in ipairs(extensions) do
        assert(type(ext) == 'string' and ext:match('^[a-z0-9]+$'), 'invalid file extension')
        patterns[#patterns+1] = '*.'..ext
    end
    local label = table.concat(extensions, ', '):upper()
    local osName = love.system.getOS()
    if osName == 'Windows' then
        return windows(title, label..'\0'..table.concat(patterns, ';')..'\0')
    end
    if osName == 'OS X' or osName == 'macOS' then
        local types = table.concat(extensions, '", "')
        return run([[/usr/bin/osascript -e 'try' -e 'POSIX path of (choose file of type {"]]..types..
            [["})' -e 'on error number -128' -e 'return ""' -e 'end try']])
    end
    if osName == 'Linux' then
        local mask = table.concat(patterns, ' ')
        mask = mask..' '..mask:upper()
        local kde = [[kdialog --getopenfilename "$HOME" ']]..label..' ('..mask..")'"
        local gtk = "zenity --file-selection --file-filter='"..label.." | "..mask.."'"
        local preferKde = (os.getenv('XDG_CURRENT_DESKTOP') or ''):lower():find('kde', 1, true)
        local handled, path = run(preferKde and kde or gtk, 1)
        if handled then return true, path end
        return run(preferKde and gtk or kde, 1)
    end
    return false
end

return dialog
