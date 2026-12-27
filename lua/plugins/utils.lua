return {
    {
        "nvim-mini/mini.basics",
        event = "VeryLazy",
        opts = {
            mappings = { windows = true },
        },
    },

    {
        "folke/snacks.nvim",
        priority = 1000,
        lazy = false,
        opts = {
            bufdelete = { enabled = true },
            quickfile = { enabled = true },
            scope = { enabled = true },
            terminal = { enabled = true },
            bigfile = {
                enabled = true,
                notify = true,
                size = 0.5 * 1024 * 1024,
                setup = function(ctx)
                    if vim.fn.exists(":NoMatchParen") ~= 0 then
                        vim.cmd("NoMatchParen")
                    end
                    Snacks.util.wo(0, {
                        foldmethod = "manual",
                        statuscolumn = "",
                        conceallevel = 0,
                        spell = false,
                        list = false,
                        cursorline = false,
                        cursorcolumn = false,
                        wrap = false,
                    })
                    vim.opt_local.swapfile = false
                    vim.opt_local.undolevels = -1
                    vim.opt_local.undoreload = 0
                    vim.b.completion = false
                    vim.b.minianimate_disable = true
                    vim.b.minihipatterns_disable = true
                    pcall(vim.cmd, "RainbowDelimitersDisable")
                    pcall(vim.cmd, "IBLDisable")
                    pcall(vim.cmd, "IlluminatePauseBuf")
                    pcall(vim.treesitter.stop, ctx.buf)
                    for _, c in ipairs(vim.lsp.get_clients({ bufnr = ctx.buf })) do
                        vim.lsp.buf_detach_client(ctx.buf, c.id)
                    end
                    vim.schedule(function()
                        if not vim.api.nvim_buf_is_valid(ctx.buf) then
                            return
                        end
                        vim.api.nvim_buf_call(ctx.buf, function()
                            vim.cmd("syntax clear")
                        end)
                        vim.bo[ctx.buf].syntax = "off"
                        vim.bo[ctx.buf].filetype = ""
                    end)
                end,
            },
        },
        -- stylua: ignore
        keys = {
            { "<leader>bq", function() Snacks.bufdelete() end, desc = "Delete Buffer" },
            { "<leader>bQ", function() Snacks.bufdelete.other() end, desc = "Delete All Other Buffers" },
            { "<Leader>t", function() Snacks.terminal() end, desc = "Toggle Terminal" },
        },
    },

    {
        "MagicDuck/grug-far.nvim",
        cmd = "GrugFar",
        -- stylua: ignore
        keys = {
            { "<D-f>", "<Cmd>GrugFar<CR>", desc = "Replace in Files" },
            { "<Leader>s", "<Cmd>GrugFar<CR>", desc = "Replace in Files" },
        },
        opts = {
            windowCreationCommand = "noswapfile vsplit",
            keymaps = {
                close = { n = "q" },
            },
            engines = {
                ripgrep = {
                    placeholders = {
                        enabled = false,
                    },
                },
            },
        },
    },

    {
        "lambdalisue/vim-suda",
        cmd = { "SudaWrite", "SudaRead" },
        keys = {
            { "<Leader>W", "<Cmd>SudaWrite<CR>", desc = "Sudo Write" },
        },
        init = function()
            vim.api.nvim_create_user_command("W", "SudaWrite", {})
        end,
    },

    {
        "kevinhwang91/nvim-bqf",
        ft = "qf",
        opts = {
            preview = {
                winblend = 0,
            },
        },
    },

{
        "folke/which-key.nvim",
        event = "VeryLazy",
        opts = {
            preset = "modern",
            notify = false,
            icons = {
                rules = false, -- every icon comes from lua/core/whichkey
            },
        },
        config = function(_, opts)
            local wk = require("which-key")
            wk.setup(opts)

            -- icons and display labels come from lua/core/whichkey/registry/*.lua
            local ok, reg = pcall(require, "core.whichkey")
            local err = not ok and reg or nil
            -- must never throw: three of the specs below create keymaps
            local function icon(lhs)
                local found, value = pcall(function()
                    return ok and reg.inline("n", lhs) or nil
                end)
                err = err or (not found and value) or nil
                return found and value or nil
            end

            -- group names live in lua/core/whichkey/registry/groups.lua
            -- stylua: ignore
            wk.add({
                { "<Leader>il", "<Cmd>Lazy<CR>", desc = "Plugin Manager", icon = icon("<Leader>il") },
                { "<Leader>im", "<Cmd>Mason<CR>", desc = "LSP Installer", icon = icon("<Leader>im") },
                { "<Leader>lr", vim.lsp.buf.rename, desc = "Rename", icon = icon("<Leader>lr") },
            })

            if ok then
                local applied, apply_err = pcall(function()
                    reg.apply()
                end)
                err = err or (not applied and apply_err) or nil
            end
            if err then
                vim.schedule(function()
                    vim.notify("which-key registry: " .. tostring(err), vim.log.levels.WARN)
                end)
            end
        end,
    },

    {
        "mistweaverco/snap.nvim",
        cmd = "Snap",
        keys = {
            { "<Leader>c", "<Cmd>Snap<CR>", desc = "Capture Screen", mode = { "n", "v" } },
        },
        opts = {
            output_dir = vim.fn.expand("~") .. "/Desktop",
            filename_pattern = "neovim_%t",
            font_settings = {
                size = 15,
                fonts = {
                    default = { name = "Iosevka Nerd Font Mono" },
                    bold = { name = "Iosevka Nerd Font Mono" },
                    italic = { name = "Iosevka Nerd Font Mono" },
                    bold_italic = { name = "Iosevka Nerd Font Mono" },
                },
            },
        },
    },
}
