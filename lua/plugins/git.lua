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
        event = "VeryLazy",
        cmd = "Gitsigns",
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

            -- Outside the merge view these open it; inside it codediff's own
            -- buffer-local <Leader>gx maps (below) take the side.
            remap("n", "<Leader>gxb", conflict_merge_view, { desc = "Conflict Take Both" })
            remap("n", "<Leader>gxm", conflict_merge_view, { desc = "Conflict Merge View" })
            remap("n", "<Leader>gxn", conflict_merge_view, { desc = "Conflict Take Base" })
            remap("n", "<Leader>gxo", conflict_merge_view, { desc = "Conflict Take Ours" })
            remap("n", "<Leader>gxt", conflict_merge_view, { desc = "Conflict Take Theirs" })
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
