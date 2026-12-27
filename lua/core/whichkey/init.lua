-- which-key icon registry: one display-only spec per (mode, lhs).
-- Rows live in registry/*.lua and name a concept; concepts.lua names its glyph and colour.
-- Invariants: no spec carries an rhs; the always-present label form is kept only for an lhs that
-- which-key itself presets in this session (asked of which-key, not of presets.lua); nothing here
-- may throw into which-key.
local M = {}

local FILES = { "groups", "config", "plugins", "builtin", "scoped" }
local MODES = { n = true, x = true, o = true, s = true, i = true, c = true, t = true }
local SECTIONS = { groups = true, keys = true, labels = true, scoped = true }

M.groups, M.keys, M.labels, M.variants, M.scoped = {}, {}, {}, {}, {}
M.order, M.problems = {}, {}
local failed = {}

local function problem(...)
    M.problems[#M.problems + 1] = string.format(...)
end

local function load_table(name)
    local ok, t = pcall(require, "core.whichkey." .. name)
    if ok and type(t) == "table" then
        return t
    end
    problem("%s: %s", name, tostring(t))
    return {}
end

local concepts = load_table("concepts")
local glyphs = load_table("glyphs")

--- "<leader>gs" and "<Leader>gs" are the same key
local function id(mode, lhs)
    return mode .. " " .. vim.fn.keytrans(vim.keycode(lhs))
end

--- GENERATED list of every lhs which-key always shows (preset leaves), per mode. For the lint and
--- the audit only: what is applied depends on which-key's live presets (is_preset).
local presets = {}
for mode, list in pairs(load_table("presets")) do
    if type(mode) == "string" and type(list) == "table" then
        for _, lhs in ipairs(list) do
            if type(lhs) == "string" then
                presets[id(mode, lhs)] = true
            end
        end
    end
end

--- Never an empty or blank icon: a missing concept or glyph gives nil, so the item inherits.
function M.icon(concept, colour)
    local c = concepts[concept]
    local glyph = type(c) == "table" and glyphs[c[1]]
    if type(glyph) == "string" and vim.trim(glyph) ~= "" then
        colour = colour or c[2]
        if type(colour) ~= "string" then
            -- which-key indexes the colour as a string when it draws the icon
            problem("colour of concept %s is not a string", tostring(concept))
            colour = nil
        end
        return { icon = glyph, color = colour }
    end
    problem("no glyph for concept %s", tostring(concept))
end

--- Does a scoped row or variant apply to the live keymap's desc?
local function matches(row, desc)
    desc = desc or ""
    if row.when ~= nil then
        return desc == row.when
    elseif row.when_prefix ~= nil then
        return desc:sub(1, #row.when_prefix) == row.when_prefix
    end
    return true
end

--- The keymap on lhs in the current buffer; {} when there is none.
local function keymap(mode, lhs)
    local km = vim.fn.maparg(lhs, mode, false, true)
    if km.desc and km.desc:find("which-key-trigger", 1, true) then
        return {} -- which-key's own trigger keymap is not a mapping
    end
    return km
end

--- Which row describes (mode, lhs) in the current buffer, right now?
local function pick(mode, lhs, key)
    local km = keymap(mode, lhs)
    local ft = vim.bo.filetype
    if not next(km) then
        -- a prefix: a `child` row names it while that key under it is buffer-local here
        for _, r in ipairs(M.scoped[key] or {}) do
            if r.child and r.child ~= "" and (r.ft == nil or r.ft == ft) then
                local c = keymap(mode, lhs .. r.child)
                if c.buffer == 1 and matches(r, c.desc) then
                    return r
                end
            end
        end
        return M.labels[key] or M.keys[key] -- nothing mapped here: the builtin meaning
    end
    local row
    if km.buffer == 1 then
        for _, r in ipairs(M.scoped[key] or {}) do
            if not r.child and (r.ft == nil or r.ft == ft) and matches(r, km.desc) then
                row = r
                break
            end
        end
    else
        local v = M.variants[key]
        row = (v and v[km.desc or ""]) or M.keys[key]
    end
    if not row and km.desc == nil then
        row = M.labels[key] -- a builtin label survives a desc-less keymap, as in which-key itself
    end
    return row -- nil: the keymap keeps its own desc and the item inherits its parent's icon
end

local function add_row(name, section, r)
    if
        type(r) ~= "table"
        or type(r[1]) ~= "string"
        or type(r[2]) ~= "string"
        or type(r[3]) ~= "string"
    then
        return problem("registry.%s: malformed row in %s", name, section)
    end
    for _, field in ipairs({ "desc", "when", "when_prefix", "ft", "child" }) do
        if r[field] ~= nil and type(r[field]) ~= "string" then
            return problem("registry.%s: %s must be a string on %s", name, field, r[2])
        end
    end
    if section == "scoped" and r.ft == nil and r.when == nil and r.when_prefix == nil then
        return problem("registry.%s: scoped row %s needs ft, when or when_prefix", name, r[2])
    end
    if (section == "groups" or section == "labels") and r.desc == nil then
        return problem("registry.%s: %s row %s needs desc", name, section, r[2])
    end
    for mode in r[1]:gmatch(".") do
        if not MODES[mode] then
            problem("registry.%s: mode %q on %s", name, mode, r[2])
        else
            local key = id(mode, r[2])
            local row = {
                mode = mode,
                lhs = r[2],
                concept = r[3],
                icon = M.icon(r[3], r[4]),
                desc = r.desc,
                inline = r.inline,
                preset = r.preset,
                ft = r.ft,
                when = r.when,
                when_prefix = r.when_prefix,
                child = section == "scoped" and r.child or nil,
                section = section,
            }
            local dup = false
            if section == "groups" then
                dup, M.groups[key] = M.groups[key] ~= nil, row
            elseif section == "labels" then
                dup, M.labels[key] = M.labels[key] ~= nil, row
            elseif section == "scoped" then
                local list = M.scoped[key] or {}
                M.scoped[key] = list
                -- filetype rows are tried before any-filetype rows, each kind in file order
                local at = #list + 1
                if r.ft then
                    at = 1
                    while list[at] and list[at].ft do
                        at = at + 1
                    end
                end
                table.insert(list, at, row)
            elseif r.when then
                M.variants[key] = M.variants[key] or {}
                dup, M.variants[key][r.when] = M.variants[key][r.when] ~= nil, row
            else
                dup, M.keys[key] = M.keys[key] ~= nil, row
            end
            if dup then
                problem("registry.%s: duplicate %s row for %s", name, section, key)
            end
            if not M.order[key] then
                M.order[key] = row
                M.order[#M.order + 1] = key
            end
        end
    end
end

local function load()
    for _, name in ipairs(FILES) do
        local file = load_table("registry." .. name)
        for section, rows in pairs(file) do
            if not SECTIONS[section] or type(rows) ~= "table" then
                problem("registry.%s: unknown section %s", name, tostring(section))
            else
                for _, r in ipairs(rows) do
                    -- one bad row must not drop the rows after it
                    local ok, err = pcall(add_row, name, section, r)
                    if not ok then
                        problem("registry.%s: %s", name, tostring(err))
                    end
                end
            end
        end
    end
end

--- A getter that can never throw into which-key's key-reading loop.
local function getter(mode, lhs, key, field)
    return function()
        local ok, row = pcall(pick, mode, lhs, key)
        if not ok then
            if not failed[key] then
                failed[key] = true
                problem("resolver failed on %s: %s", key, tostring(row))
                M.warn()
            end
            return nil
        end
        return row and row[field] or nil
    end
end

local live -- nil: not read yet; false: could not be read
--- Does which-key itself always show (mode, lhs) in this session? Its preset labels and the entry
--- nodes of its marks, registers and spelling plugins, as which-key holds them now. nil: unknown.
local function is_preset(key)
    if live == nil then
        live = false
        local ok, err = pcall(function()
            local set = {}
            for _, m in ipairs(rawget(package.loaded["which-key.config"], "mappings")) do
                if m.plugin or (m.preset and not m.group) then
                    for mode in (m.mode == "v" and "xs" or m.mode):gmatch(".") do
                        set[id(mode, m.lhs)] = true
                    end
                end
            end
            live = set
        end)
        if not ok then
            problem("which-key's presets could not be read, no label applied: %s", tostring(err))
            M.warn()
        end
    end
    if live then
        return live[key] == true
    end
end

--- The `cond` of a spec. which-key calls it when it parses the spec, which is after it has loaded
--- its own presets, and drops the spec on false. `want`: does the spec's form need a preset on
--- this lhs? The label form does: anywhere else it would add a node, and the node's prefix could
--- become a trigger. Never throws.
local function cond(key, want, why)
    return function()
        local ok, keep = pcall(function()
            local is = is_preset(key)
            if is == nil then
                return not want -- unknown: only the forms that cannot add a node
            elseif is ~= want then
                problem(why, key)
                M.warn()
            end
            return is == want
        end)
        return ok and keep
    end
end

--- The specs handed to which-key. No spec ever has a second positional element (an rhs).
function M.specs()
    live = nil
    local specs = {}
    for _, key in ipairs(M.order) do
        local first = M.order[key]
        local mode, lhs = first.mode, first.lhs
        local group, label = M.groups[key], M.labels[key]
        local inline = M.keys[key] and M.keys[key].inline
        local icon, desc = getter(mode, lhs, key, "icon"), getter(mode, lhs, key, "desc")
        local spec
        if group then
            -- prefix: pruned by which-key when it has neither children nor a keymap. On a preset
            -- it would take the place of which-key's label and the item would leave the popup.
            spec = { lhs, mode = mode, group = group.desc, icon = group.icon }
            spec.cond = cond(key, false, "%s is a which-key preset: a groups row hides it; no spec")
        elseif inline then
            -- the icon sits on the which-key spec that owns this lhs (see M.inline)
        elseif label then
            -- which-key always shows this lhs: only the always-present label form keeps its node
            spec = { lhs, mode = mode, desc = desc, icon = icon, preset = label.preset }
            spec.cond =
                cond(key, true, "%s has a labels row but which-key has no preset there; no spec")
        else
            -- a real keymap: `group = true` keeps the node only where a keymap or children exist
            spec = { lhs, mode = mode, group = true, desc = desc, icon = icon }
            spec.cond = cond(key, false, "%s is a which-key preset and needs a labels row; no spec")
        end
        specs[#specs + 1] = spec
    end
    return specs
end

--- Static icon for a which-key spec that carries its own rhs.
function M.inline(mode, lhs)
    local row = M.keys[id(mode, lhs)]
    return row and row.icon or nil
end

local warned = false
--- One notification per session when the registry has problems.
function M.warn()
    if warned or #M.problems == 0 then
        return
    end
    warned = true
    vim.schedule(function()
        local msg = ("which-key registry: %d problem(s), first: %s (:checkhealth core)"):format(
            #M.problems,
            M.problems[1]
        )
        vim.notify(msg, vim.log.levels.WARN)
    end)
end

function M.apply()
    if vim.env.WK_REGISTRY == "off" then
        return -- lets a check take a before/after snapshot in one process
    end
    local ok, err = pcall(function()
        require("which-key").add(M.specs())
    end)
    if not ok then
        problem("apply: %s", tostring(err))
    end
    M.warn()
end

-- for audit.lua
M.id, M.presets, M.concepts = id, presets, concepts

--- The row shown for (mode, lhs) in the current buffer, or nil. Never throws.
function M.resolve(mode, lhs)
    local ok, row = pcall(function()
        return pick(mode, lhs, id(mode, lhs))
    end)
    return ok and row or nil
end

--- :WkAudit, :WkIcons and :WkSync load their module on first use.
local function commands()
    local function run(module, fn)
        return function(cmd)
            require("core.whichkey." .. module)[fn](cmd)
        end
    end
    local function complete(words, then_file)
        return function(lead, line, pos)
            -- past the first argument of :WkSync comes a path
            local typed = line:sub(1, pos):match("Wk%a+!?%s+(.*)$") or ""
            if then_file and typed:find("%S%s") then
                return vim.fn.getcompletion(lead, "file")
            end
            return vim.tbl_filter(function(word)
                return word:sub(1, #lead) == lead
            end, words)
        end
    end
    local command = vim.api.nvim_create_user_command
    command("WkAudit", run("audit", "command"), {
        bang = true,
        desc = "Audit the which-key icon registry (! also saves a description snapshot)",
    })
    command("WkIcons", run("audit", "icons"), {
        nargs = "*",
        complete = complete({ "colour", "name" }),
        desc = "Show every which-key icon concept in its colours (a directory: rows to read)",
    })
    command("WkSync", run("sync", "command"), {
        nargs = "*",
        complete = complete({ "all", "glyphs", "presets", "check" }, true),
        desc = "Regenerate and lint the which-key icon registry",
    })
end

for what, fn in pairs({ load = load, commands = commands }) do
    local ok, err = pcall(fn)
    if not ok then
        problem("%s: %s", what, tostring(err))
    end
end

return M
