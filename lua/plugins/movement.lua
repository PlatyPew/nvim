return {
    {
        "folke/flash.nvim",
        -- stylua: ignore
        keys = {
            { "<CR>", function() require("flash").jump() end, mode = { "n", "x" } },
            { "f", "F", "t", "T", mode = { "n", "x" } },
        },
        init = function()
            -- Flash reads the target character of f/F/t/T itself, which cannot be
            -- replayed at every built-in multicursor. While the current buffer has
            -- cursors the built-in motions are used; flash is put back afterwards.
            local mc_ns = vim.api.nvim_create_namespace("nvim.multicursor")
            local saved

            local function swap_out()
                saved = {}
                for _, key in ipairs({ "f", "F", "t", "T", "," }) do
                    for _, mode in ipairs({ "n", "x", "o" }) do
                        local map = vim.fn.maparg(key, mode, false, true)
                        if map.callback then
                            table.insert(saved, map)
                            vim.keymap.del(mode, key)
                        end
                    end
                end
            end

            local group = vim.api.nvim_create_augroup("flash_multicursor", {})
            vim.api.nvim_create_autocmd({ "CmdAtom", "BufEnter" }, {
                group = group,
                callback = function()
                    local active = #vim.api.nvim_buf_get_extmarks(0, mc_ns, 0, -1, { limit = 1 }) > 0
                    if active == (saved ~= nil) then
                        return
                    end

                    if active then
                        swap_out()
                    else
                        for _, map in ipairs(saved) do
                            vim.fn.mapset(map)
                        end
                        saved = nil
                    end
                end,
            })

            -- Flash got loaded while cursors exist: its fresh maps replace the saved ones
            vim.api.nvim_create_autocmd("User", {
                group = group,
                pattern = "LazyLoad",
                callback = function(event)
                    if saved and event.data == "flash.nvim" then
                        swap_out()
                    end
                end,
            })
        end,
        config = true,
    },

    {
        "chrisgrieser/nvim-spider",
        lazy = true,
        init = function()
            -- Same motions as before, but as <Cmd> strings set up front: Lua-function
            -- maps and lazy key stubs are not replayed at the built-in multicursors
            local function spider(motion)
                return "<Cmd>lua require('spider').motion('" .. motion .. "')<CR>"
            end

            for _, motion in ipairs({ "w", "e", "b", "ge" }) do
                vim.keymap.set({ "n", "o", "x" }, motion, spider(motion))
            end

            -- cw at several cursors on one line loses cursors with spider, so the
            -- built-in w is used for it while cursors exist
            local mc_ns = vim.api.nvim_create_namespace("nvim.multicursor")
            vim.keymap.set("o", "w", function()
                local cursors = #vim.api.nvim_buf_get_extmarks(0, mc_ns, 0, -1, { limit = 1 }) > 0
                return (cursors and vim.v.operator == "c") and "w" or spider("w")
            end, { expr = true })
        end,
    },

    {
        "nvim-mini/mini.move",
        -- stylua: ignore
        keys = {
            { "H", function() MiniMove.move_selection("left") end, desc = "Move Left", mode = "x" },
            { "J", function() MiniMove.move_selection("down") end, desc = "Move Down", mode = "x" },
            { "K", function() MiniMove.move_selection("up") end, desc = "Move Up", mode = "x" },
            { "L", function() MiniMove.move_selection("right") end, desc = "Move Right", mode = "x" },
        },
        opts = {
            mappings = {
                left = "H",
                down = "J",
                up = "K",
                right = "L",
            },
        },
    },

    {
        "nvim-mini/mini.bracketed",
        keys = { "[", "]" },
        opts = {
            diagnostic = { suffix = "" },
            file = { suffix = "" },
            indent = { suffix = "" },
            jump = { suffix = "" },
            location = { suffix = "" },
            undo = { suffix = "" },
            yank = { suffix = "" },
        },
    },

    {
        "nvim-mini/mini.ai",
        event = { "BufReadPost", "BufNewFile" },
        dependencies = "nvim-treesitter/nvim-treesitter-textobjects",
        config = function()
            local ai = require("mini.ai")
            local ts = ai.gen_spec.treesitter
            local fc = ai.gen_spec.function_call
            local pr = ai.gen_spec.pair

            ai.setup({
                n_lines = 500,
                custom_textobjects = {
                    a = ts({
                        a = { "@attribute.outer", "@parameter.outer" },
                        i = { "@attribute.inner", "@parameter.inner" },
                    }),
                    c = ts({ a = "@class.outer", i = "@class.inner" }), -- class
                    f = ts({ a = "@function.outer", i = "@function.inner" }), -- function
                    o = ts({ -- code block
                        a = { "@block.outer", "@conditional.outer", "@loop.outer" },
                        i = { "@block.inner", "@conditional.inner", "@loop.inner" },
                    }),
                    t = { "<([%p%w]-)%f[^<%w][^<>]->.-</%1>", "^<.->().*()</[^/]->$" }, -- tags
                    d = { "%f[%d]%d+" }, -- digits
                    e = { -- words with case
                        {
                            "%u[%l%d]+%f[^%l%d]",
                            "%f[%S][%l%d]+%f[^%l%d]",
                            "%f[%P][%l%d]+%f[^%l%d]",
                            "^[%l%d]+%f[^%l%d]",
                        },
                        "^().*()$",
                    },
                    u = fc(),
                    U = fc({ name_pattern = "[%w_]" }),
                    ["`"] = {
                        {
                            "```%w*\n().-\n()```",
                            "`()[^`\n]+()`",
                        },
                    },
                    ["*"] = pr("*", "*", { type = "greedy" }),
                    ["_"] = pr("_", "_", { type = "greedy" }),
                },
            })
        end,
    },

}
