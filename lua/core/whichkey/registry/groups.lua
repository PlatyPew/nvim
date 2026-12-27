-- which-key icon registry: prefix names.
-- Row: { modes, lhs, concept, [colour], [desc = "display-only label"] }
--   modes    any of n x o s i c t in one string ("nx"); never v
--   concept  a key of ../concepts.lua, which names the glyph and the default colour
--   colour   overrides the concept's colour: the tint of the capital, End or backward key of a pair
--   desc     shown in place of the keymap's own description; no mapping is touched
-- A groups row needs desc (the group name). which-key hides it while the prefix has no keys.
--   { "nx", "<Leader>g", "git", desc = "Git" },
-- stylua: ignore
return {
    groups = {},
}
