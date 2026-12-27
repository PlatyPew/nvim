---Replace the conflict block under the cursor with one side.
---Refuses, without editing, when the markers are ambiguous or have no base section.
---@param side "ours"|"theirs"|"both"|"base"
local function conflict_take(side)
    local row = vim.api.nvim_win_get_cursor(0)[1]
    local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
    local first, last

    for i = row, 1, -1 do
        if lines[i]:find("^<<<<<<<") then
            first = i
            break
        elseif i < row and lines[i]:find("^>>>>>>>") then
            break
        end
    end
    for i = (first or #lines) + 1, #lines do
        if lines[i]:find("^<<<<<<<") then
            break
        elseif lines[i]:find("^>>>>>>>") then
            last = i
            break
        end
    end
    if not (first and last and row <= last) then
        vim.notify("No conflict under cursor", vim.log.levels.WARN)
        return
    end

    -- A "=======" line can also be file content (e.g. a Markdown heading underline).
    -- With a base section the separator is the one after it; anything else is ambiguous.
    local base, bases, seps = nil, 0, {}
    for i = first + 1, last - 1 do
        if lines[i]:find("^|||||||") then
            base, bases, seps = base or i, bases + 1, {}
        elseif lines[i] == "=======" then
            seps[#seps + 1] = i
        end
    end
    if #seps == 0 then
        vim.notify("No conflict under cursor", vim.log.levels.WARN)
        return
    elseif #seps > 1 or bases > 1 then
        vim.notify("Ambiguous conflict markers, use the merge view", vim.log.levels.WARN)
        return
    elseif side == "base" and not base then
        vim.notify("No base section in these markers, use the merge view", vim.log.levels.WARN)
        return
    end

    local mid = seps[1]
    local ours = vim.list_slice(lines, first + 1, (base or mid) - 1)
    local theirs = vim.list_slice(lines, mid + 1, last - 1)
    local picked = {
        ours = ours,
        theirs = theirs,
        both = vim.list_extend(vim.deepcopy(ours), theirs),
        base = base and vim.list_slice(lines, base + 1, mid - 1) or {},
    }
    vim.api.nvim_buf_set_lines(0, first - 1, last, false, picked[side])
end

---Open the three-way merge view, only when the current file is unmerged.
---CodeDiff replaces the buffer contents, so never run it on a clean file.
local function conflict_merge_view()
    local path = vim.api.nvim_buf_get_name(0)
    local dir = vim.fs.dirname(path)
    local unmerged = false
    if vim.bo.buftype == "" and dir and vim.fn.isdirectory(dir) == 1 then
        local ok, res = pcall(function()
            local cmd = { "git", "ls-files", "--unmerged", "--", path }
            return vim.system(cmd, { cwd = dir, text = true }):wait()
        end)
        unmerged = ok and res.code == 0 and res.stdout ~= ""
    end
    if not unmerged then
        vim.notify("No unmerged conflict in this file", vim.log.levels.WARN)
        return
    end
    vim.cmd.CodeDiff({ "merge", path })
end

return {
    {
        "lewis6991/gitsigns.nvim",
        event = { "BufReadPost", "BufNewFile" },
        opts = {
            signs = {
                add = { text = "│" },
                change = { text = "│" },
                delete = { text = "│" },
                topdelete = { text = "║" },
                changedelete = { text = "║" },
                untracked = { text = "┆" },
            },
            signs_staged = {
                add = { text = "│" },
                change = { text = "│" },
                delete = { text = "│" },
                topdelete = { text = "║" },
                changedelete = { text = "║" },
                untracked = { text = "┆" },
            },
            numhl = true,
            preview_config = {
                border = "rounded",
            },
        },
        config = function(_, opts)
            require("gitsigns").setup(opts)

            -- stylua: ignore start
            local remap = vim.keymap.set
            remap("n", "[g", "<Cmd>Gitsigns nav_hunk prev<CR>", { desc = "Previous Hunk" })
            remap("n", "]g",  "<Cmd>Gitsigns nav_hunk next<CR>", { desc = "Next Hunk" })

            remap("n", "<Leader>g[", "<Cmd>Gitsigns nav_hunk prev<CR>", { desc = "Previous Hunk" })
            remap("n", "<Leader>g]", "<Cmd>Gitsigns nav_hunk next<CR>", { desc = "Next Hunk" })
            remap("n", "<Leader>gB", "<Cmd>Gitsigns blame<CR>", { desc = "Blame Buffer" })
            remap("n", "<Leader>gR", "<Cmd>Gitsigns reset_buffer<CR>", { desc = "Reset Buffer" })
            remap("n", "<Leader>gS", "<Cmd>Gitsigns stage_buffer<CR>", { desc = "Stage Buffer" })
            remap("n", "<Leader>gU", "<Cmd>Gitsigns reset_buffer_index<CR>", { desc = "Reset Buffer Index" })
            remap("n", "<Leader>gb", "<Cmd>Gitsigns blame_line<CR>", { desc = "Blame Line" })
            remap("n", "<Leader>gd", "<Cmd>CodeDiff<CR>", { desc = "Show Diff" })
            remap("n", "<Leader>gh", "<Cmd>CodeDiff history<CR>", { desc = "Open History" })
            remap("n", "<Leader>gp", "<Cmd>Gitsigns preview_hunk<CR>", { desc = "Preview Hunk" })
            remap("n", "<Leader>gr", "<Cmd>Gitsigns reset_hunk<CR>", { desc = "Reset Hunk" })
            remap("n", "<Leader>gs", "<Cmd>Gitsigns stage_hunk<CR>", { desc = "Stage Hunk" })
            Snacks.toggle.new({
                name = "Word Diff",
                get = function() return require("gitsigns.config").config.word_diff end,
                set = function(state) require("gitsigns").toggle_word_diff(state) end,
            }):map("<Leader>gt", { desc = "Toggle Word Diff" })
            remap("n", "<Leader>gu", "<Cmd>Gitsigns undo_stage_hunk<CR>", { desc = "Undo Stage Hunk" })
            remap("v", "<Leader>gs", "<Cmd>Gitsigns stage_hunk<CR>", { desc = "Stage Hunk" })
            remap("v", "<Leader>gu", "<Cmd>Gitsigns undo_stage_hunk<CR>", { desc = "Undo Stage Hunk" })

            remap("n", "<Leader>gxb", function() conflict_take("both") end, { desc = "Conflict Take Both" })
            remap("n", "<Leader>gxm", conflict_merge_view, { desc = "Conflict Merge View" })
            remap("n", "<Leader>gxn", function() conflict_take("base") end, { desc = "Conflict Take Base" })
            remap("n", "<Leader>gxo", function() conflict_take("ours") end, { desc = "Conflict Take Ours" })
            remap("n", "<Leader>gxt", function() conflict_take("theirs") end, { desc = "Conflict Take Theirs" })
            -- stylua: ignore end
        end,
    },

    {
        "NeogitOrg/neogit",
        cmd = "Neogit",
        keys = {
            { "<Leader>gg", "<Cmd>Neogit<CR>", desc = "Open Neogit" },
        },
        opts = {
            kind = "auto",
        },
    },

    {
        "esmuellert/codediff.nvim",
        cmd = "CodeDiff",
        opts = {
            explorer = { initial_focus = "modified" },
            keymaps = {
                -- Lists keep codediff's defaults and add the <Leader>gx keys
                conflict = {
                    accept_current = { "<leader>co", "<Leader>gxo" },
                    accept_incoming = { "<leader>ct", "<Leader>gxt" },
                    accept_both = { "<leader>cb", "<Leader>gxb" },
                    discard = { "<leader>cx", "<Leader>gxn" },
                    accept_all_current = { "<leader>cO", "<Leader>gxO" },
                    accept_all_incoming = { "<leader>cT", "<Leader>gxT" },
                    accept_all_both = { "<leader>cB", "<Leader>gxB" },
                    discard_all = { "<leader>cX", "<Leader>gxN" },
                },
            },
        },
    },
}
