-- show the first file, then load plugins between key presses

-- one bad autocmd must not stop the rest
local function try(cmd)
    local ok, err = pcall(vim.cmd, cmd)
    if not ok then
        vim.notify(err, vim.log.levels.ERROR)
    end
end

local function read_file()
    -- clear filetype so a missed FileType always fires
    local ft = vim.bo.filetype
    vim.cmd("noautocmd setlocal filetype=")
    if vim.bo.buftype == "" then
        try("doautocmd BufReadPost")
    end
    if ft ~= "" and ft ~= vim.bo.filetype then
        try("setlocal filetype=" .. ft)
    end
end

local function replay()
    vim.defer_fn(function()
        vim.api.nvim_exec_autocmds("UIEnter", {})
    end, 1)
    vim.g.first_paint = nil
    vim.o.eventignore = ""
    for _, buf in ipairs(vim.api.nvim_list_bufs()) do
        local wins = vim.fn.win_findbuf(buf)
        for _, win in ipairs(wins) do
            vim.api.nvim_win_call(win, read_file)
        end
        if #wins == 0 and vim.api.nvim_buf_is_loaded(buf) then
            vim.api.nvim_buf_call(buf, read_file)
        end
    end
end

-- one plugin per step, then replay
local function load_next(plugins)
    vim.defer_fn(function()
        local plugin = table.remove(plugins, 1)
        if not plugin then
            return replay()
        end
        load_next(plugins)
        require("lazy").load({ plugins = { plugin.name } })
    end, 1)
end

local function first_paint()
    vim.cmd.redraw()
    vim.g.first_paint = true
    -- plugins using the FirstPaint event, highest priority first
    local plugins = vim.tbl_filter(function(plugin)
        return vim.list_contains(vim.iter({ plugin.event }):flatten():totable(), "User FirstPaint")
    end, require("lazy").plugins())
    table.sort(plugins, function(a, b)
        return (a.priority or 50) > (b.priority or 50)
    end)
    load_next(plugins)
end

vim.api.nvim_create_autocmd("BufReadPre", {
    once = true,
    callback = function()
        if vim.v.vim_did_enter == 0 and #vim.api.nvim_list_uis() > 0 then
            vim.o.eventignore = "BufReadPost,BufNewFile,FileType,UIEnter"
            vim.api.nvim_create_autocmd("VimEnter", { once = true, callback = first_paint })
        end
    end,
})
