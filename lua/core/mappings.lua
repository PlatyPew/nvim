local remap = vim.keymap.set

-- Built-in multicursor (0.13): cursors are extmarks in this namespace
local mc_ns = vim.api.nvim_create_namespace("nvim.multicursor")
local function has_cursors()
    return #vim.api.nvim_buf_get_extmarks(0, mc_ns, 0, -1, { limit = 1 }) > 0
end

require("core.multiplexer").setup()
require("core.commenter").setup()

-- Vanilla
-- Rebinds arrow keys to increase/decrease size of pane while in normal/visual mode
-- Increase horizontal split
remap({ "n", "x" }, "<Up>", "<Cmd>resize +2<CR>")

-- Decrease horizontal split
remap({ "n", "x" }, "<Down>", "<Cmd>resize -2<CR>")

-- Decrease vertical split
remap({ "n", "x" }, "<Left>", "<Cmd>vertical resize -2<CR>")

-- Increase vertical split
remap({ "n", "x" }, "<Right>", "<Cmd>vertical resize +2<CR>")

-- Splits
remap("n", "<leader>-", "<C-W>s", { remap = true, desc = "Split Horizontally" })
remap("n", "<leader>|", "<C-W>v", { remap = true, desc = "Split Vertically" })

-- Remap semicolon to colon
remap({ "n", "x" }, ";", ":")

-- Cycling buffers
remap("n", "<Leader>bo", "<Cmd>enew<CR>", { desc = "Open New Buffer" })

-- Quickfix lists
Snacks.toggle
    .new({
        name = "Quickfix List",
        get = function()
            for _, win in ipairs(vim.fn.getwininfo()) do
                if win.quickfix == 1 then
                    return true
                end
            end
            return false
        end,
        set = function(state)
            vim.cmd(state and "copen" or "cclose")
        end,
    })
    :map("<Leader>qo", { desc = "Toggle Quickfix List" })

-- :Transparency is defined by the catppuccin spec (lua/plugins/colours.lua)
if vim.fn.exists(":Transparency") == 2 then
    Snacks.toggle
        .new({
            name = "Transparent Background",
            get = function()
                return require("catppuccin").options.transparent_background
            end,
            set = function()
                vim.cmd.Transparency() -- flips from the same state `get` reads
            end,
        })
        :map("<Leader>T", { desc = "Toggle Transparent Background" })
end

-- LSP toggles. lazy.nvim owns these keys (lua/plugins/lsp.lua), so `map` is a
-- no-op here and :map() only registers the which-key label.
local function lazy_owned() end
Snacks.toggle
    .new({
        id = "lsp_inlay_hints",
        name = "Inlay Hints",
        map = lazy_owned,
        get = function()
            return vim.lsp.inlay_hint.is_enabled()
        end,
        set = function(state)
            vim.lsp.inlay_hint.enable(state)
        end,
    })
    :map("<Leader>lI")
Snacks.toggle
    .new({
        id = "lsp_code_lens",
        name = "Code Lens",
        map = lazy_owned,
        get = function()
            return vim.lsp.codelens.is_enabled()
        end,
        set = function(state)
            vim.lsp.codelens.enable(state)
        end,
    })
    :map("<Leader>ll")
remap("n", "<Leader>qh", "<Cmd>cfirst<CR>", { desc = "First Quickfix Item" })
remap("n", "<Leader>qj", "<Cmd>cnext<CR>", { desc = "Next Quickfix Item" })
remap("n", "<Leader>qk", "<Cmd>cprevious<CR>", { desc = "Previous Quickfix Item" })
remap("n", "<Leader>ql", "<Cmd>clast<CR>", { desc = "Last Quickfix Item" })

-- Stops cursor from flying everywhere
remap("n", "n", "nzzzv")
remap("n", "N", "Nzzzv")
remap("n", "<C-d>", "<C-d>zz")
remap("n", "<C-u>", "<C-u>zz")

-- Easier copy to clipboard
remap({ "n", "x" }, "<Leader>y", '"+y', { desc = "Yank To Clipboard" })
remap("n", "<Leader>Y", '"+y$', { desc = "Yank Line To Clipboard" })

-- Prevents pasted over text from replacing register
-- (with multicursors pgvy drops the other cursors, P gives the same result)
remap("x", "p", function()
    return has_cursors() and "P" or "pgvy"
end, { expr = true })

-- Better undo breakpoints
remap("i", ",", ",<C-g>u")
remap("i", ".", ".<C-g>u")

-- Indent when going into insert mode
-- (not with multicursors: "_cc would be replayed at every cursor and wipe their lines)
remap("n", "i", function()
    return (not has_cursors() and #vim.fn.getline(".") == 0) and [["_cc]] or "i"
end, { expr = true })

-- Better escape for terminal
remap("t", "<Esc>", "<C-\\><C-n>")
remap("t", "<C-Esc>", "<C-\\><C-n>")

-- Clear search on escape
remap({ "i", "n", "s" }, "<esc>", function()
    vim.cmd("noh")
    vim.snippet.stop()
    return "<esc>"
end, { expr = true })

-- Saner n and N
remap("n", "n", "'Nn'[v:searchforward].'zv'", { expr = true })
remap("x", "n", "'Nn'[v:searchforward]", { expr = true })
remap("o", "n", "'Nn'[v:searchforward]", { expr = true })
remap("n", "N", "'nN'[v:searchforward].'zv'", { expr = true })
remap("x", "N", "'nN'[v:searchforward]", { expr = true })
remap("o", "N", "'nN'[v:searchforward]", { expr = true })

-- Better indenting
remap("v", "<", "<gv")
remap("v", ">", ">gv")

-- Terminal mappings
remap("t", "<C-/>", "<Cmd>close<CR>")

-- Smart Formatting
remap("n", "g=", function()
    local ft = vim.bo.filetype
    vim.lsp.buf.format({
        async = true,
        filter = function(client)
            if ft == "java" then
                return client.name == "jdtls"
            else
                return client.name == "null-ls"
            end
        end,
    })
end, { desc = "Format Buffer" })

-- Multicursor (built-in since 0.13, see :help multicursor)
-- Same keys as multicursor.nvim had. Every mapping sets 1q= so that motions move
-- all cursors ('follow'). The match mappings search, so they end with :nohlsearch
-- to not light up every occurrence; instead the match under each cursor is
-- highlighted for as long as the cursors stay on their matches.
local mc_noh = "<Cmd>nohlsearch<CR>"
local mc_match_ns = vim.api.nvim_create_namespace("multicursor_match")
local mc_matching = false
local mc_loaded = false

local function mc_highlight_matches()
    vim.api.nvim_buf_clear_namespace(0, mc_match_ns, 0, -1)
    if not mc_matching then
        return
    end
    if not has_cursors() then
        mc_matching = false
        return
    end

    local pattern = vim.fn.getreg("/")
    if vim.o.ignorecase and not (vim.o.smartcase and pattern:find("%u")) then
        pattern = [[\c]] .. pattern
    end
    local ok, regex = pcall(vim.regex, pattern)
    if not ok then
        return
    end

    local cursor = vim.api.nvim_win_get_cursor(0)
    local positions = { { cursor[1] - 1, cursor[2] } }
    for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(0, mc_ns, 0, -1, {})) do
        table.insert(positions, { mark[2], mark[3] })
    end

    for _, pos in ipairs(positions) do
        local from, to = regex:match_line(0, pos[1], pos[2])
        if from == 0 and to > 0 then
            vim.api.nvim_buf_set_extmark(0, mc_match_ns, pos[1], pos[2], {
                end_col = pos[2] + to,
                hl_group = "MCursorVisual",
                priority = 100,
            })
        end
    end
end

vim.api.nvim_create_autocmd("CmdAtom", {
    group = vim.api.nvim_create_augroup("multicursor_match", {}),
    callback = function()
        if mc_matching then
            mc_highlight_matches()
        end
    end,
})

-- Is the primary cursor at the start of a match of the current search pattern?
local function on_match()
    local pattern = vim.fn.getreg("/")
    local pos = pattern ~= "" and vim.fn.searchpos(pattern, "cnW") or { 0, 0 }
    return pos[1] == vim.fn.line(".") and pos[2] == vim.fn.col(".")
end

-- The rest of the keys only exist after the first use of <A-Up>, <A-Down> or
-- <C-n>, exactly like when multicursor.nvim was lazy-loaded on those keys
local function mc_setup()
    if mc_loaded then
        return
    end
    mc_loaded = true

    -- stylua: ignore start
    local function visual(keys) return function() return "<Esc>" .. keys() end end
    local skip_up = function() return "2q=k1q=" end
    local skip_down = function() return "2q=j1q=" end
    local prev_cursor = function() return has_cursors() and "1Q[C2Q1q=" or "" end
    local next_cursor = function() return has_cursors() and "1Q]C2Q1q=" or "" end
    local delete_cursor = function() return has_cursors() and "2q=]C2Q1q=" or "" end
    local skip_match = function()
        mc_matching = true
        return (on_match() and "2q=n1q=" or "2q=*1q=") .. mc_noh
    end

    for lhs, keys in pairs({
        ["<A-S-Up>"] = skip_up, ["<A-S-Down>"] = skip_down,
        ["<A-Left>"] = prev_cursor, ["<A-Right>"] = next_cursor,
        ["<C-q>"] = skip_match, ["<Leader>x"] = delete_cursor,
    }) do
        remap("n", lhs, keys, { expr = true })
        remap("v", lhs, visual(keys), { expr = true })
    end
    -- stylua: ignore end

    remap("n", "<esc>", function()
        if has_cursors() then
            vim.api.nvim_buf_clear_namespace(0, mc_ns, 0, -1)
            vim.api.nvim_buf_clear_namespace(0, mc_match_ns, 0, -1)
            vim.bo.follow = false
        end
    end)

    remap("x", "I", "<Esc>`<i")

    -- Cursors at every match of a pattern inside the selection
    remap("v", "M", function()
        mc_matching = true
        vim.api.nvim_create_autocmd("CmdlineLeave", {
            once = true,
            callback = function()
                vim.schedule(function()
                    vim.cmd("nohlsearch")
                end)
            end,
        })
        return "1q=zq/"
    end, { expr = true })
end

-- Add a cursor on the line above or below
remap("n", "<A-Up>", function()
    mc_setup()
    return "1Qk1q="
end, { expr = true })
remap("n", "<A-Down>", function()
    mc_setup()
    return "1Qj1q="
end, { expr = true })
remap("x", "<A-Up>", function()
    mc_setup()
    return "<Esc>1Qk1q="
end, { expr = true })
remap("x", "<A-Down>", function()
    mc_setup()
    return "<Esc>1Qj1q="
end, { expr = true })

-- Add a cursor at the next match of the word under the cursor. While cursors exist
-- and the primary sits on a match, keep the pattern (it may come from a selection).
remap("n", "<C-N>", function()
    mc_setup()
    mc_matching = true
    if has_cursors() and on_match() then
        return "2q=1Qn1q=" .. mc_noh
    end
    return "2q=*N1Qn1q=" .. mc_noh
end, { expr = true })

-- Add a cursor at the next match of the visual selection
remap("x", "<C-N>", function()
    mc_setup()
    mc_matching = true
    local text =
        vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."), { type = vim.fn.mode() })
    text = vim.tbl_map(function(line)
        return vim.fn.escape(line, [[\/]])
    end, text)
    vim.fn.setreg("/", [[\V]] .. table.concat(text, [[\n]]))
    vim.v.searchforward = 1
    return "<Esc>`<2q=1Qn1q=" .. mc_noh
end, { expr = true })
