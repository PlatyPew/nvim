return {
    {
        "nvimtools/none-ls.nvim",
        event = { "BufReadPost", "BufNewFile" },
        dependencies = {
            "mason-org/mason.nvim",
            { "jay-babu/mason-null-ls.nvim", lazy = true },
            "nvimtools/none-ls-extras.nvim",
        },
        config = function()
            local null_ls = require("null-ls")

            local handlers = {}
            for name, args in pairs({
                clang_format = {
                    "--style",
                    "{IndentWidth: 4, PointerAlignment: Left, ColumnLimit: 100, AllowShortFunctionsOnASingleLine: Empty}",
                },
                prettier = { "--print-width=100" },
                stylua = { "--column-width=100", "--indent-type=Spaces" },
                yapf = { "--style", "{column_limit:100}" },
            }) do
                handlers[name] = function()
                    null_ls.register(null_ls.builtins.formatting[name].with({ extra_args = args }))
                end
            end

            require("mason-null-ls").setup({
                automatic_installation = true,
                automatic_setup = true,
                methods = { completion = false, hover = false },
                handlers = handlers,
            })

            null_ls.setup({
                sources = {
                    require("none-ls.formatting.rustfmt"),
                },
            })
        end,
    },
}
