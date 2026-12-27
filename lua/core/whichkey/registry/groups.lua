-- Prefix names. Row format: see config.lua.
-- groups: needs desc. Hidden while prefix has no keys.
-- keys: prefix some plugin window binds as a full key. Name shows while unmapped.
-- <Leader>h is a keys row so scoped.lua can rename it in CodeDiff.
-- stylua: ignore
return {
    groups = {
        { "n", "<Bslash>", "toggle", desc = "Toggle Option" },
        { "nxs", "<Space>", "leader", desc = "Leader" },
        { "n", "<Space>D", "docs", desc = "Docs" },
        { "n", "<Space>M", "markdown", desc = "Markdown" },
        { "nxs", "<Space>R", "snippet_run", desc = "Sniprun" },
        { "nx", "<Space>a", "ai", desc = "AI" },
        { "n", "<Space>b", "buffer", desc = "Buffers" },
        { "n", "<Space>d", "debug", desc = "DAP" },
        { "n", "<Space>f", "picker", desc = "Picker" },
        { "nxs", "<Space>g", "git", desc = "Git" },
        { "n", "<Space>gx", "conflict", desc = "Conflict" },
        { "n", "<Space>i", "package", desc = "Installers" },
        { "nxs", "<Space>j", "notebook", desc = "Molten" },
        { "nx", "<Space>l", "lsp", desc = "LSP" },
        { "n", "<Space>n", "notification", desc = "Notifier" },
        { "n", "<Space>q", "quickfix", desc = "Quickfix" },
        { "n", "<Space>r", "task", desc = "Overseer" },
        { "nx", "gr", "lsp", desc = "LSP" },
        { "xos", "[", "seq.prev", desc = "Previous" },
        { "xos", "]", "seq.next", desc = "Next" },
        { "xos", "g", "goto", desc = "Go To" },
        { "xs", "<C-Y>", "html", desc = "Emmet" },
        { "x", "<C-W>", "window", desc = "window" },
        { "x", "z", "fold", desc = "Folds / View" },
        { "n", "<C-W>g", "goto", desc = "Go To" },
    },
    keys = {
        { "n", "<C-W>", "window", desc = "window" },
        { "n", "<C-Y>", "html", desc = "Emmet" },
        { "n", "<Space>h", "http", desc = "Kulala" },
        { "n", "[", "seq.prev", desc = "Previous" },
        { "n", "]", "seq.next", desc = "Next" },
        { "n", "g", "goto", desc = "Go To" },
        { "n", "z", "fold", desc = "Folds / View" },
    },
}
