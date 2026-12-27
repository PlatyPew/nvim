-- which-key icon registry: Neovim's own keys.
-- Row: { modes, lhs, concept, [colour], [desc = "display-only label"] }
--   modes    any of n x o s i c t in one string ("nx"); never v
--   concept  a key of ../concepts.lua, which names the glyph and the default colour
--   colour   overrides the concept's colour: the tint of the capital, End or backward key of a pair
--   desc     shown in place of the keymap's own description; no mapping is touched
-- keys: default mappings Neovim creates.
--   { "n", "Y", "copy", "azure", desc = "Yank To Line End" },
-- labels: which-key's preset labels. Only an lhs listed in ../presets.lua may have one, it needs
-- desc (restate which-key's label), and every preset lhs with any row needs one.
--   { "n", "zm", "fold.more", desc = "Fold more" },
--   preset = true  keeps the row behind a described keymap, as which-key does for its own
-- stylua: ignore
return {
    keys = {},
    labels = {},
}
