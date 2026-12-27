-- which-key icon registry: prefix names.
-- Row: { modes, lhs, concept, [colour], [desc = "display-only label"] }
--   modes    any of n x o s i c t in one string ("nx"); never v
--   concept  a key of ../concepts.lua, which names the glyph and the default colour
--   colour   overrides the concept's colour: the tint of the capital, End or backward key of a pair
--   desc     shown in place of the keymap's own description; no mapping is touched
-- groups: a groups row needs desc (the group name), hidden while the prefix has no keys.
--   { "nx", "<Leader>g", "git", desc = "Git" },
-- keys: a prefix without a name on master that some plugin window binds as a complete key (the
-- snacks dashboard's g, the Kulala response window's [ and ]). The name shows while the prefix is
-- unmapped; a buffer-local keymap on it keeps its own text, or takes its row in scoped.lua.
-- <Leader>h is here for another reason: a child row in scoped.lua renames it in CodeDiff panes.
-- <Leader>b and <Leader>R are bound that way too (CodeDiff, the dadbod result buffer) but are
-- groups rows: master names them in every window, so the name wins there as well.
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
