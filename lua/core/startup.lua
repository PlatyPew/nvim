-- show the first file, then load plugins between key presses
local autocmd = vim.api.nvim_create_autocmd

-- plugins using the FirstPaint event, highest priority first
local function early_plugins()
    local found = vim.tbl_filter(function(plugin)
        local events = type(plugin.event) == "table" and plugin.event or { plugin.event }
        return vim.list_contains(events, "User FirstPaint")
    end, require("lazy").plugins())
    table.sort(found, function(a, b)
        return (a.priority or 50) > (b.priority or 50)
    end)
    return found
end

local function read_file()
    local ft = vim.bo.filetype
    vim.cmd("doautocmd BufReadPost")
    if ft ~= "" and ft ~= vim.bo.filetype then
        vim.bo.filetype = ft
    end
end

local function replay()
    vim.o.eventignore = ""
    for _, buf in ipairs(vim.api.nvim_list_bufs()) do
        if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].buftype == "" then
            local wins = vim.fn.win_findbuf(buf)
            for _, win in ipairs(wins) do
                vim.api.nvim_win_call(win, read_file)
            end
            if #wins == 0 then
                vim.api.nvim_buf_call(buf, read_file)
            end
        end
    end
end

local function next_step(steps)
    local step = table.remove(steps, 1)
    if step then
        vim.defer_fn(function()
            next_step(steps)
            step()
        end, 1)
    end
end

autocmd("BufReadPre", {
    once = true,
    callback = function()
        if vim.v.vim_did_enter == 1 or #vim.api.nvim_list_uis() == 0 then
            return
        end
        vim.o.eventignore = "BufReadPost,BufNewFile,FileType,UIEnter"
        autocmd("VimEnter", {
            once = true,
            callback = function()
                vim.cmd.redraw()
                local steps = vim.tbl_map(function(plugin)
                    return function()
                        vim.g.first_paint = true
                        require("lazy").load({ plugins = { plugin.name } })
                        vim.g.first_paint = nil
                    end
                end, early_plugins())
                table.insert(steps, replay)
                table.insert(steps, function()
                    vim.api.nvim_exec_autocmds("UIEnter", {})
                end)
                next_step(steps)
            end,
        })
    end,
})
