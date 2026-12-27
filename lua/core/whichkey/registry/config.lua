-- which-key icon registry: keymaps this config defines (core/mappings.lua, lazy `keys`).
-- Row: { modes, lhs, concept, [colour], [desc = "display-only label"] }
--   modes    any of n x o s i c t in one string ("nx"); never v
--   concept  a key of ../concepts.lua, which names the glyph and the default colour
--   colour   overrides the concept's colour: the tint of the capital, End or backward key of a pair
--   desc     shown in place of the keymap's own description; no mapping is touched
--   { "nxs", "<Leader>gs", "stage" },
--   { "n", "[b", "buffer" }, { "n", "[B", "buffer", "cyan" },
--   when = "<desc>"  a second row for an lhs with two global bindings: used while the live
--                    keymap has exactly that description ("" for none)
--   inline = true    the lhs belongs to a which-key spec in plugins/utils.lua that sets its icon
-- stylua: ignore
return {
    keys = {},
}
