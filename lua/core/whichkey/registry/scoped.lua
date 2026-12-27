-- which-key icon registry: buffer-local keymaps (ftplugins, plugin windows, attach-time maps).
-- Row: { modes, lhs, concept, [colour], [desc = "display-only label"] }
--   modes    any of n x o s i c t in one string ("nx"); never v
--   concept  a key of ../concepts.lua, which names the glyph and the default colour
--   colour   overrides the concept's colour: the tint of the capital, End or backward key of a pair
--   desc     shown in place of the keymap's own description; no mapping is touched
-- A scoped row is used only while the lhs is buffer-local, and needs one of:
--   ft = "python"               the buffer's filetype (tried before rows without ft)
--   when = "Go to definition"   the keymap's exact description
--   when_prefix = "blink.cmp:"  the start of the keymap's description
--   { "xo", "[m", "method", desc = "Previous Method Start", ft = "python" },
--   { "n", "gnd", "definition", when = "Go to definition" },
-- A row with child names a prefix that has no keymap of its own. It is used while the key
-- lhs .. child is buffer-local; when and when_prefix are then matched against that key's
-- description. It needs desc (the name). In every other buffer the prefix shows its other row.
--   { "n", "<Leader>h", "diff", desc = "Hunk", child = "s", when = "Stage hunk under cursor" },
-- stylua: ignore
return {
    scoped = {},
}
