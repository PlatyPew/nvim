return {
    {
        "romus204/tree-sitter-manager.nvim",
        enabled = vim.fn.executable("tree-sitter") == 1,
        event = { "User FirstPaint", "BufRead" },
        priority = 100,
        opts = { auto_install = true },
        config = function(_, opts)
            require("tree-sitter-manager").setup(opts)
            if not vim.g.first_paint then
                return
            end

            -- colour the first frame
            vim.g._ts_force_sync_parsing = true
            pcall(function()
                local ts, buf = vim.treesitter, vim.api.nvim_get_current_buf()
                local lang = ts.language.get_lang(vim.filetype.match({ buf = buf }))
                ts.highlighter.new(ts.languagetree.new(buf, lang, { injections = { [lang] = "" } }))
                vim.cmd.redraw()
            end)
            vim.g._ts_force_sync_parsing = nil
        end,
    },

    {
        "nvim-treesitter/nvim-treesitter-textobjects",
        event = "BufRead",
        config = function()
            require("nvim-treesitter-textobjects").setup({
                move = { set_jumps = true },
            })

            local move = require("nvim-treesitter-textobjects.move")
            local remap = vim.keymap.set
            local modes = { "n", "x", "o" }

            -- stylua: ignore start
            remap(modes, "]f", function() move.goto_next_start("@function.outer", "textobjects") end)
            remap(modes, "]o", function() move.goto_next_start({ "@conditional.outer", "@loop.outer" }, "textobjects") end)
            remap(modes, "]F", function() move.goto_next_end("@function.outer", "textobjects") end)
            remap(modes, "]O", function() move.goto_next_end({ "@conditional.outer", "@loop.outer" }, "textobjects") end)
            remap(modes, "[f", function() move.goto_previous_start("@function.outer", "textobjects") end)
            remap(modes, "[o", function() move.goto_previous_start({ "@conditional.outer", "@loop.outer" }, "textobjects") end)
            remap(modes, "[F", function() move.goto_previous_end("@function.outer", "textobjects") end)
            remap(modes, "[O", function() move.goto_previous_end({ "@conditional.outer", "@loop.outer" }, "textobjects") end)
            -- stylua: ignore end
        end,
    },

    {
        "nvim-treesitter/nvim-treesitter-context",
        event = { "BufReadPost", "BufNewFile" },
        -- stylua: ignore
        keys = {
            { "g0", function() require("treesitter-context").go_to_context(vim.v.count1) end, "n", },
        },
        opts = {
            enable = true,
            multiwindow = true,
            max_lines = "10%",
        },
    },

    {
        "HiPhish/rainbow-delimiters.nvim",
        event = { "BufReadPost", "BufNewFile" },
        config = function()
            -- lazy.nvim fire FileType twice. Second attach slow, skip it
            local lib = require("rainbow-delimiters.lib")
            local fresh = {}
            vim.g.rainbow_delimiters = {
                condition = function(buf)
                    local cur = lib.buffers[buf]
                    if fresh[buf] and cur and cur.lang == vim.treesitter.language.get_lang(vim.bo[buf].ft) then
                        return false
                    end
                    fresh[buf] = true
                    vim.schedule(function()
                        fresh[buf] = nil
                    end)
                    return true
                end,
            }

            -- plugin get same range many times, big file freeze. Get once, keep.
            -- Use plugin guts: check after plugin update
            local mt = getmetatable(require("rainbow-delimiters.match-tree").assemble({ captures = {} }, {}))
            local function range(tree)
                tree.range = tree.range or { tree.match.container:range() }
                return tree.range
            end
            mt.__lt = function(a, b)
                local r, s = range(a), range(b)
                return (r[1] < s[1] or r[1] == s[1] and r[2] <= s[2])
                    and (r[3] > s[3] or r[3] == s[3] and r[4] >= s[4])
            end
        end,
    },

    {
        "windwp/nvim-ts-autotag",
        ft = { "html", "javascript", "javascriptreact", "typescript", "typescriptreact", "xml" },
        config = true,
    },

    {
        "RRethy/nvim-treesitter-endwise",
        ft = { "lua", "ruby", "vim" },
    },

    {
        "PlatyPew/nvim-treesitter-locals",
        event = { "BufReadPost", "BufNewFile" },
        opts = {
            lsp = true,
            highlight_definitions = true,
            cross_file = true,
            keymaps = {
                smart_rename = "gnr",
                goto_definition = "gnd",
                goto_declaration = "gnD",
                goto_implementation = "gni",
                find_references_xref = "gnx",
                goto_next_usage = "]]",
                goto_previous_usage = "[[",
            },
        },
        config = function(_, opts)
            require("nvim-treesitter-locals").setup(opts)

            -- No highlights with multicursors
            local hl = require("nvim-treesitter-locals.highlight")
            local show = hl.highlight_definitions
            local mc_ns = vim.api.nvim_create_namespace("nvim.multicursor")
            hl.highlight_definitions = function(buf)
                local cursors = vim.api.nvim_buf_get_extmarks(buf, mc_ns, 0, -1, { limit = 1 })
                local run = cursors[1] and hl.clear_highlights or show
                run(buf)
            end
        end,
    },
}
