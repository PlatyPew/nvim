local opt = vim.o
local glo = vim.g
local fn = vim.fn

-- Optimisation
opt.ruler = false

-- Colouring
opt.termguicolors = true

-- Configurations
opt.cursorline = true
opt.encoding = "utf-8"
opt.expandtab = true
opt.list = true
opt.listchars = "tab:»·,trail:·,nbsp:·"
opt.mouse = "nvi"
opt.number = true
opt.relativenumber = true
opt.shiftwidth = 4
opt.showmode = false
opt.softtabstop = 4
opt.spelllang = "en_gb"
opt.splitbelow = true
opt.splitright = true
opt.tabstop = 4
opt.cmdheight = 0 -- before foldexpr to prevent early vim.treesitter load
opt.updatetime = 50
opt.whichwrap = "b,s,<,>,h,l"
opt.wrap = true
opt.showcmdloc = "statusline"
opt.showtabline = 2 -- hold row for lualine, text no jump down
opt.tabline = " " -- blank till lualine come
opt.signcolumn = "yes" -- hold gutter, text no jump right
opt.undodir = fn.stdpath("cache") .. "/undotree"
opt.undofile = true
opt.foldenable = false
-- Load last as option evaluates foldexpr that loads vim.treesitter
opt.foldmethod = "expr"
opt.foldexpr = "v:lua.vim.treesitter.foldexpr()"

-- Python packages
if fn.isdirectory(fn.stdpath("data") .. "/venv") == 0 then
    if fn.executable("virtualenv") == 1 then
        fn.system("virtualenv " .. fn.stdpath("data") .. "/venv")
    end
end

glo.python3_host_prog = fn.stdpath("data") .. "/venv/bin/python"

-- Clipboard
glo.clipboard = "osc52"

-- Better quickfix UI
function _G.qftf(info)
    local items
    local ret = {}
    if info.quickfix == 1 then
        items = fn.getqflist({ id = info.id, items = 0 }).items
    else
        items = fn.getloclist(info.winid, { id = info.id, items = 0 }).items
    end
    local limit = 31
    local fnameFmt1, fnameFmt2 = "%-" .. limit .. "s", "…%." .. (limit - 1) .. "s"
    local validFmt = "%s │%5d:%-3d│%s %s"
    for i = info.start_idx, info.end_idx do
        local e = items[i]
        local fname = ""
        local str
        if e.valid == 1 then
            if e.bufnr > 0 then
                fname = fn.bufname(e.bufnr)
                if fname == "" then
                    fname = "[No Name]"
                else
                    fname = fname:gsub("^" .. vim.env.HOME, "~")
                end
                -- char in fname may occur more than 1 width, ignore this issue in order to keep performance
                if #fname <= limit then
                    fname = fnameFmt1:format(fname)
                else
                    fname = fnameFmt2:format(fname:sub(1 - limit))
                end
            end
            local lnum = e.lnum > 99999 and -1 or e.lnum
            local col = e.col > 999 and -1 or e.col
            local qtype = e.type == "" and "" or " " .. e.type:sub(1, 1):upper()
            str = validFmt:format(fname, lnum, col, qtype, e.text)
        else
            str = e.text
        end
        table.insert(ret, str)
    end
    return ret
end

opt.qftf = "{info -> v:lua._G.qftf(info)}"

vim.api.nvim_create_autocmd("BufReadPost", {
    once = true,
    callback = function(ev)
        if vim.v.vim_did_enter == 1 then
            return
        end
        -- go to last spot first, like last_loc
        local mark = vim.api.nvim_buf_get_mark(ev.buf, '"')
        if
            mark[1] > 0
            and mark[1] <= vim.api.nvim_buf_line_count(ev.buf)
            and vim.filetype.match({ buf = ev.buf }) ~= "gitcommit"
        then
            pcall(vim.api.nvim_win_set_cursor, 0, mark)
        end
        vim.cmd.redraw()
        -- first parse quit at 3 ms, colour come late. Let it finish, one frame only
        vim.g._ts_force_sync_parsing = true
        local ns = vim.api.nvim_create_namespace("first_ts_frame")
        vim.api.nvim_set_decoration_provider(ns, {
            on_end = function()
                vim.g._ts_force_sync_parsing = nil
                vim.api.nvim_set_decoration_provider(ns, {})
            end,
        })
    end,
})
