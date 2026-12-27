-- which-key icon registry: keymaps plugins create by default (also the ones that appear late).
-- Row: { modes, lhs, concept, [colour], [desc = "display-only label"] }
--   modes    any of n x o s i c t in one string ("nx"); never v
--   concept  a key of ../concepts.lua, which names the glyph and the default colour
--   colour   overrides the concept's colour: the tint of the capital, End or backward key of a pair
--   desc     shown in place of the keymap's own description; no mapping is touched
--   { "n", "<C-W>d", "diagnostic", "cyan" },
--   { "x", "a%", "matchpair", "purple", desc = "Select Matching Group" },
--   when = "<desc>"  a second row for an lhs with two global bindings: used while the live
--                    keymap has exactly that description ("" for none)
-- Nothing shows until the keymap exists.
-- stylua: ignore
return {
    keys = {},
}
