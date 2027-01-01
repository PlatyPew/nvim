return {
    {
        "mason-org/mason-lspconfig.nvim",
        event = "BufReadPre",
        dependencies = { "mason-org/mason.nvim" },
        lazy = true,
        config = function()
            if require("jit").os == "Linux" and require("jit").arch == "arm64" then
                -- Mason ships no clangd build here, so enable the system one
                vim.lsp.enable("clangd")
            end

            vim.lsp.config("basedpyright", {
                settings = {
                    basedpyright = {
                        typeCheckingMode = "basic",
                        diagnosticSeverityOverrides = {
                            reportUnknownMemberType = "none",
                            reportUnknownVariableType = "none",
                            reportUnknownArgumentType = "none",
                        },
                    },
                },
            })

            -- Ensure the servers above are installed
            require("mason-lspconfig").setup({ automatic_enable = true })
        end,
    },

    {
        "mason-org/mason.nvim",
        dependencies = { "neovim/nvim-lspconfig" },
        lazy = true,
        cmd = "Mason",
        config = function(_, opts)
            -- mason plugins probe ~45 modules that not exist, each miss search every plugin.
            table.insert(package.loaders, 3, function(mod)
                if mod:find("^null%-ls%.builtins%.") or mod:find("^mason%-lspconfig%.lsp%.") then
                    error("module '" .. mod .. "' not found", 0)
                end
            end)

            require("mason").setup(opts)
        end,
    },

    {
        "neovim/nvim-lspconfig",
        ft = "markdown", -- Fix for jupytext
        -- stylua: ignore
        keys = {
            { "<Leader>lI", function() Snacks.toggle.get("lsp_inlay_hints"):toggle() end, desc = "Toggle Inlay Hints" },

            { "ga", function() vim.lsp.buf.code_action() end, desc = "Code Action" },
            { "gh", function() vim.lsp.buf.hover({ border = "rounded" }) end, desc = "Hover Documentation" },
            { "K", function() vim.lsp.buf.hover({ border = "rounded" }) end, desc = "Hover Documentation" },
            { "gp", function() Snacks.picker.lsp_definitions() end, desc = "Goto Definition" },
            { "gx", function() Snacks.picker.lsp_references() end, desc = "Find References" },

            { "[d", function() vim.diagnostic.jump({ count = -1, float = { border = "rounded", max_width = 80 } }) end, desc = "Previous Diagnostic" },
            { "]d", function() vim.diagnostic.jump({ count = 1, float = { border = "rounded", max_width = 80 } }) end, desc = "Next Diagnostic" },

            { "<Leader>lO", function() Snacks.picker.lsp_symbols() end, desc = "Outline" },
            { "<Leader>lc", function() vim.lsp.buf.code_action() end, desc = "Code Action" },
            { "<Leader>lh", function() vim.lsp.buf.hover({ border = "rounded" }) end, desc = "Hover Documentation" },
            { "<Leader>li", function() Snacks.picker.lsp_incoming_calls() end, desc = "Incoming Calls" },
            { "<Leader>lo", function() Snacks.picker.lsp_outgoing_calls() end, desc = "Outgoing Calls" },
            { "<Leader>lp", function() Snacks.picker.lsp_definitions() end, desc = "Goto Definition" },
            { "<Leader>lx", function() Snacks.picker.lsp_references() end, desc = "Find References" },

            { "<Leader>ls", function() Snacks.picker.lsp_workspace_symbols() end, desc = "Workspace Symbols" },
            { "<Leader>lt", function() vim.lsp.buf.typehierarchy("supertypes") end, desc = "Supertypes" },
            { "<Leader>lT", function() vim.lsp.buf.typehierarchy("subtypes") end, desc = "Subtypes" },
            { "<Leader>ll", function() Snacks.toggle.get("lsp_code_lens"):toggle() end, desc = "Toggle Code Lens" },
            { "<Leader>lL", function() vim.lsp.codelens.run() end, desc = "Run Code Lens" },

            { "<Leader>lR", function() vim.lsp.buf.code_action({ context = { only = { "refactor" } } }) end, desc = "Refactor", mode = { "n", "x" } },
            { "<Leader>le", function() vim.lsp.buf.code_action({ context = { only = { "refactor.extract" } } }) end, desc = "Extract", mode = { "n", "x" } },
            { "<Leader>lq", function() vim.lsp.buf.code_action({ context = { only = { "quickfix" } } }) end, desc = "Quick Fix", mode = { "n", "x" } },
        },
        init = function()
            vim.diagnostic.config({
                signs = {
                    text = {
                        [vim.diagnostic.severity.ERROR] = " ",
                        [vim.diagnostic.severity.WARN] = " ",
                        [vim.diagnostic.severity.INFO] = " ",
                        [vim.diagnostic.severity.HINT] = "󰌶 ",
                    },
                },
                float = {
                    border = "rounded",
                    source = true,
                    header = "",
                    prefix = function(_)
                        return "  ", ""
                    end,
                    suffix = function(_)
                        return "  ", ""
                    end,
                    max_width = 80,
                    focusable = false,
                },
                severity_sort = true,
            })
        end,
    },

    {
        "folke/lazydev.nvim",
        ft = "lua",
        config = true,
    },

    {
        "nvim-java/nvim-java",
        ft = "java",
        config = function()
            local runtimes
            if vim.fn.has("macunix") == 1 then
                runtimes = {
                    {
                        name = "JavaSE-11",
                        path = "/Library/Java/JavaVirtualMachines/openjdk-11.jdk/Contents/Home",
                    },
                    {
                        name = "JavaSE-17",
                        path = "/Library/Java/JavaVirtualMachines/openjdk-17.jdk/Contents/Home",
                    },
                    {
                        name = "JavaSE-21",
                        path = "/Library/Java/JavaVirtualMachines/openjdk-21.jdk/Contents/Home",
                        default = true,
                    },
                }
                -- config = vim.fn.stdpath("data") .. "/mason/packages/jdtls/config_macos"
            else
                runtimes = {
                    {
                        name = "JavaSE-11",
                        path = "/usr/lib/jvm/java-11-openjdk",
                    },
                    {
                        name = "JavaSE-17",
                        path = "/usr/lib/jvm/java-17-openjdk",
                    },
                    {
                        name = "JavaSE-21",
                        path = "/usr/lib/jvm/java-21-openjdk",
                        default = true,
                    },
                }
                -- config = vim.fn.stdpath("data") .. "/mason/packages/jdtls/config_linux"
            end

            require("java").setup({
                jdk = { auto_install = false },
                spring_boot_tools = { enable = false },
                jdtls = { version = "1.52.0" },
            })

            vim.lsp.config("jdtls", {
                settings = {
                    java = {
                        configuration = { runtimes = runtimes },
                    },
                },
            })

            vim.lsp.enable("jdtls")
        end,
    },

    {
        "folke/snacks.nvim",
        priority = 1000,
        lazy = false,
        opts = { rename = { enabled = true } },
    },
}
