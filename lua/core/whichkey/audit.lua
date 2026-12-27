-- Audit of the which-key icon registry: the `:checkhealth core` section, :WkAudit and :WkIcons.
-- The audit builds which-key's tree for a buffer itself, so it never creates a which-key mode
-- object or a trigger keymap, and it resolves rows inside nvim_buf_call so that maparg and the
-- filetype are those of the audited buffer, not of the report.
local M = {}

local MODES = { "n", "x", "o", "s", "i", "c", "t" }
local OWN = { wkaudit = true, wkicons = true, checkhealth = true }
local SNAPSHOT = vim.fn.stdpath("state") .. "/whichkey-audit.json"
local LISTS = {
    { "shadowed", "registered keys shadowed by a buffer-local keymap that has no scoped row" },
    { "variant", "keys with `when` rows whose live description matches none of them" },
    { "group_keymap", "group names hiding a described keymap on the prefix" },
    { "inline", "`inline = true` rows on a key no which-key spec owns: the key shows no icon" },
    { "relabelled", "display labels shown in place of a keymap's own description" },
    { "changed", "descriptions changed since the last :WkAudit! (does the icon still fit?)" },
    { "leaf", "unregistered keys inheriting the icon of a key, not of a group" },
    { "collisions", "siblings shown with the same glyph and colour but different labels" },
    { "unused_when", "`when` rows that matched nothing in the audited buffers" },
    { "stale", "rows never seen in the audited buffers (stale, or their plugin is not loaded)" },
    { "drift", "presets.lua differs from which-key's live presets (run :WkSync)" },
}

local function registry()
    local ok, reg = pcall(require, "core.whichkey")
    if ok and type(reg) == "table" then
        return reg
    end
    return nil, tostring(reg)
end

--- The descriptions saved by :WkAudit!. A file that is missing, cannot be parsed or holds
--- anything but a table of tables counts as empty, entry by entry.
local function snapshot()
    local old = {}
    pcall(function()
        local data = vim.json.decode(table.concat(vim.fn.readfile(SNAPSHOT), "\n"))
        for key, entry in pairs(type(data) == "table" and data or {}) do
            if type(key) == "string" and type(entry) == "table" then
                old[key] = entry
            end
        end
    end)
    return old
end

--- Is every plugin loaded? Until then a row that was never seen may only be waiting for its plugin.
local function all_loaded()
    local ok, all = pcall(function()
        for _, plugin in pairs(require("lazy.core.config").plugins) do
            if not plugin._.loaded then
                return false
            end
        end
        return true
    end)
    return ok and all
end

--- which-key's tree for (buf, mode), built the way which-key.buf does it.
local function build(buf, mode)
    local Config = require("which-key.config")
    local Tree = require("which-key.tree")
    local Util = require("which-key.util")
    local saved = Tree.dups
    Tree.dups = {} -- Tree.add records duplicates in a table that :checkhealth which-key reads
    local tree = Tree.new()
    local ok, err = pcall(function()
        local maps = vim.api.nvim_get_keymap(mode)
        vim.list_extend(maps, vim.api.nvim_buf_get_keymap(buf, mode))
        for _, m in ipairs(maps) do
            if m.desc and m.desc:find("which-key-trigger", 1, true) then
                -- which-key's own trigger
            elseif Util.is_nop(m.rhs) then
                tree:add(m, true)
            elseif m.lhs:sub(1, 6) ~= "<Plug>" and m.lhs:sub(1, 5) ~= "<SNR>" then
                tree:add(m)
            end
        end
        for _, m in ipairs(Config.mappings) do
            local is = m.mode == mode or (m.mode == "v" and (mode == "x" or mode == "s"))
            if is and (not m.buffer or m.buffer == buf) then
                tree:add(m, true)
            end
        end
        tree:fix()
    end)
    Tree.dups = saved
    assert(ok, err)
    return tree
end

M.tree = build -- for checks that compare it with which-key's own tree

--- One buffer per (filetype, buftype): the current one, the other windows, the listed buffers.
local function buffers()
    local out, seen = {}, {}
    local function add(buf)
        local ft = vim.bo[buf].filetype
        local kind = ft .. "/" .. vim.bo[buf].buftype
        -- :checkhealth runs its checks before its buffer has a filetype
        local own = OWN[ft] or vim.api.nvim_buf_get_name(buf):find("^health://")
        if vim.api.nvim_buf_is_loaded(buf) and not own and not seen[kind] then
            seen[kind] = true
            out[#out + 1] = { buf = buf, kind = kind, ft = ft }
        end
    end
    add(vim.api.nvim_get_current_buf())
    for _, win in ipairs(vim.api.nvim_list_wins()) do
        -- floats that are not being used are notifications and the like
        if vim.api.nvim_win_get_config(win).relative == "" then
            add(vim.api.nvim_win_get_buf(win))
        end
    end
    for _, buf in ipairs(vim.api.nvim_list_bufs()) do
        if vim.bo[buf].buflisted then
            add(buf)
        end
    end
    return out
end

local function real(path)
    path = path and vim.fs.normalize(path)
    return path and (vim.uv.fs_realpath(path) or path)
end

--- Which registry file a global keymap belongs in. A guess: it is only printed as a hint.
local function origin(mode, km)
    local lazy_keys
    pcall(function()
        lazy_keys = require("lazy.core.handler").handlers.keys:have(km.lhs, mode)
    end)
    if lazy_keys then
        return "config"
    end
    local src
    if km.callback then
        src = debug.getinfo(km.callback, "S").source:sub(2)
    elseif (km.sid or 0) > 0 then
        local script = vim.fn.getscriptinfo({ sid = km.sid })[1]
        src = script and script.name
    end
    src = real(src)
    if not src then
        return "config" -- a string rhs set from Lua: most are in core/mappings.lua
    elseif vim.startswith(src, real(vim.fn.stdpath("config"))) then
        return "config"
    elseif vim.startswith(src, real(vim.env.VIMRUNTIME)) then
        return "builtin"
    end
    return "plugins"
end

--- "<Space>gs" -> "<Leader>gs", the way the config writes it. Not in the modes where <Space>
--- is typed text.
local function pretty(keys, mode)
    local typed = mode == "i" or mode == "c" or mode == "t"
    if not typed and vim.g.mapleader == " " and keys:sub(1, 7) == "<Space>" then
        return "<Leader>" .. keys:sub(8)
    end
    return keys
end

--- Printable ASCII only, which is all a registry file may hold: the rest becomes escapes.
local function ascii(s)
    s = s:gsub("[\128-\255]+", function(run)
        local cps, out = vim.fn.str2list(run, true), {}
        if vim.fn.list2str(cps, true) == run then
            for _, cp in ipairs(cps) do
                out[#out + 1] = ("\\u{%X}"):format(cp)
            end
        else -- not UTF-8: byte by byte
            for i = 1, #run do
                out[#out + 1] = ("\\x%02X"):format(run:byte(i))
            end
        end
        return table.concat(out)
    end)
    return (s:gsub("%c", function(c)
        return ("\\x%02X"):format(c:byte())
    end))
end

--- A Lua string on one line, ready to paste into a registry file.
local function quote(s)
    return ascii((("%q"):format(s):gsub("\\\n", "\\n")))
end

--- The row to paste for a key that has none: where it goes, its fields and a comment.
local function suggest(node, mode, is_preset)
    local km = node.keymap
    local s = { file = "config", section = "keys", extra = "", lhs = pretty(node.keys, mode) }
    local undescribed = km
        and not km.desc
        and ("no description: " .. tostring(km.rhs or "a function"):sub(1, 60))
    if km and km.buffer and km.buffer ~= 0 then
        -- the scope (ft or when) is chosen once every buffer has been seen
        s.file, s.section, s.scoped, s.note = "scoped", "scoped", km.desc or "", undescribed
    elseif node.mapping and node.mapping.rhs then
        s.extra, s.note = ", inline = true", "a which-key spec in plugins/utils.lua owns this key"
    elseif is_preset and not (km and km.desc) then
        -- a which-key preset label also covers a keymap that has no description
        s.file, s.section, s.note = "builtin", "labels", undescribed
        s.extra = (", desc = %s"):format(quote(tostring(node.desc or "?")))
    elseif km then
        s.file, s.note = origin(mode, km), km.desc or undescribed
        if is_preset then
            s.note = s.note .. "; a which-key preset: it needs a labels row in builtin.lua too"
        end
    elseif node:is_group() then
        s.file, s.section = "groups", "groups"
        s.extra = (", desc = %s"):format(quote(tostring(node.desc or "?")))
    else
        s.note = "a which-key label without a keymap"
    end
    s.note = s.note and s.note:gsub("%s+", " ") or nil
    return s
end

--- Do which-key's two undocumented behaviours that the registry relies on still hold?
local function pins(out)
    local Tree = require("which-key.tree")
    local saved = Tree.dups
    Tree.dups = {}
    local ok, held = pcall(function()
        local tree = Tree.new()
        tree:add({ lhs = "<F36>a", mode = "n", group = true, desc = "pin" }, true)
        tree:add({ lhs = "<F36>b", mode = "n", group = true, desc = "pin" }, true)
        tree:add({ lhs = "<F36>b", mode = "n", rhs = "x", desc = "pin" })
        tree:fix()
        return tree:find("<F36>a") == nil and tree:find("<F36>b") ~= nil
    end)
    Tree.dups = saved
    if not (ok and held) then
        out[#out + 1] = "which-key no longer prunes a `group = true` spec that has no keymap: "
            .. "keys rows may now create empty nodes (which-key/tree.lua, Tree:keep)"
    end
    local _, t = next(require("which-key.triggers")._triggers)
    local desc
    if t then
        pcall(vim.api.nvim_buf_call, t.buf, function()
            desc = vim.fn.maparg(t.keys, t.mode, false, true).desc
        end)
    end
    if desc and not desc:find("which-key-trigger", 1, true) then
        out[#out + 1] = "which-key's trigger keymaps are no longer marked `which-key-trigger`: "
            .. "the resolver would read them as real keymaps (which-key/triggers.lua)"
    end
end

--- Run the audit over the open buffers.
---@return table findings
function M.run()
    local reg, why = registry()
    local F = {
        problems = reg and vim.deepcopy(reg.problems) or { "registry not loaded: " .. why },
        unregistered = {},
        pins = {},
        kinds = {},
        nodes = 0,
        rows = 0,
        snapshot = {},
    }
    for _, list in ipairs(LISTS) do
        F[list[1]] = {}
    end
    local Config = package.loaded["which-key.config"]
    if not (reg and Config and rawget(Config, "loaded")) then
        F.skipped = reg and "which-key has not finished loading" or "the registry did not load"
        return F
    end
    local View = require("which-key.view")
    local set = {} -- deduplicated findings: list name -> text -> true
    local function add(list, ...)
        set[list] = set[list] or {}
        set[list][string.format(...)] = true
    end
    local used, seen_ft, todo = {}, {}, {}
    local old = snapshot()

    local function visit(buf, mode, node)
        local key = reg.id(mode, node.keys)
        local km = node.keymap
        if node.parent and node.parent.plugin then
            return -- marks, registers and spelling entries get no icon from specs
        end
        F.nodes = F.nodes + 1
        local at = ("%s %s"):format(mode, pretty(node.keys, mode))
        local own = node.mapping and node.mapping.icon ~= nil
        local group, row = reg.groups[key], reg.resolve(mode, node.keys)
        local is_local = km and km.buffer and km.buffer ~= 0
        if group then
            used[group] = true
            if km and km.desc and km.desc ~= "" then
                local own, name = quote(km.desc), quote(group.desc)
                add("group_keymap", "%s: %s is hidden by the group name %s", at, own, name)
            end
        elseif row then
            used[row] = true
            if row.inline and not (node.mapping and node.mapping.rhs) then
                add("inline", "%s", at) -- specs() emits nothing for an inline row
            end
            if km and km.desc and km.desc ~= "" and row.desc and row.desc ~= km.desc then
                add("relabelled", "%s: %s is shown as %s", at, quote(km.desc), quote(row.desc))
            end
            if not is_local then
                local desc = km and km.desc or ""
                F.snapshot[key] = { desc = desc, concept = row.concept }
                if old[key] and old[key].desc ~= desc then
                    local was = quote(tostring(old[key].desc))
                    add("changed", "%s (%s): %s is now %s", at, row.concept, was, quote(desc))
                end
            end
        elseif reg.order[key] and is_local then
            add("shadowed", "%s in %s: %s", at, vim.bo[buf].filetype, quote(tostring(km.desc)))
        elseif reg.order[key] and km and reg.variants[key] then
            add("variant", "%s: live description %s", at, quote(tostring(km.desc)))
        elseif not own then
            -- no row applies: the key keeps its own text and inherits an icon, if any
            local s = suggest(node, mode, reg.presets[key])
            local id = table.concat({ s.file, s.section, s.lhs, s.extra, s.scoped or "\0" }, "\1")
            todo[id] = todo[id] or s
            local ft = s.scoped and vim.bo[buf].filetype or ""
            todo[id].fts = todo[id].fts or {}
            todo[id].fts[ft] = todo[id].fts[ft] or {}
            todo[id].fts[ft][mode] = true
            local up = node.parent
            while up and not (up.mapping and up.mapping.icon) do
                up = up.parent
            end
            if up and up.keymap then
                add("leaf", "%s inherits from %s", at, pretty(up.keys, mode))
            end
        end
    end

    for _, b in ipairs(buffers()) do
        seen_ft[b.ft] = true
        F.kinds[#F.kinds + 1] = b.kind
        local ok, err = pcall(vim.api.nvim_buf_call, b.buf, function()
            for _, mode in ipairs(MODES) do
                local popups = {}
                build(b.buf, mode):walk(function(node)
                    visit(b.buf, mode, node)
                    if node.mapping and node.mapping.icon and node.parent then
                        local row = reg.groups[reg.id(mode, node.keys)]
                            or reg.resolve(mode, node.keys)
                        local concept = row and reg.concepts[row.concept]
                        local icon, hl = View.icon(node)
                        if icon and not (type(concept) == "table" and concept.siblings) then
                            local id = table.concat({ node.parent.keys, icon, hl or "" }, "\1")
                            popups[id] = popups[id] or { keys = {}, labels = {} }
                            table.insert(popups[id].keys, node.key)
                            popups[id].labels[View.item(node).desc] = true
                        end
                    end
                end)
                for id, p in pairs(popups) do
                    if vim.tbl_count(p.labels) > 1 then
                        table.sort(p.keys)
                        local parent = pretty(id:match("^[^\1]*"), mode)
                        add("collisions", "%s %s: %s", mode, parent, table.concat(p.keys, " "))
                    end
                end
            end
        end)
        if not ok then
            F.problems[#F.problems + 1] = ("the audit of %s failed: %s"):format(
                b.kind,
                tostring(err)
            )
        end
    end

    -- rows that were never the live one
    local function unused(row, list)
        F.rows = F.rows + 1
        if not used[row] and (row.ft == nil or seen_ft[row.ft]) then
            local scope = row.ft and (" ft=" .. row.ft) or ""
            scope = scope .. (row.child and (" child=" .. quote(row.child)) or "")
            scope = scope .. (row.when and (" when=" .. quote(row.when)) or "")
            add(list, "%s %s (%s%s)", row.mode, row.lhs, row.section, scope)
        end
    end
    for _, name in ipairs({ "groups", "keys", "labels" }) do
        for _, row in pairs(reg[name]) do
            unused(row, "stale")
        end
    end
    for _, rows in pairs(reg.variants) do
        for _, row in pairs(rows) do
            unused(row, "unused_when")
        end
    end
    for _, rows in pairs(reg.scoped) do
        for _, row in ipairs(rows) do
            unused(row, "stale")
        end
    end

    -- presets.lua against what which-key holds right now
    local live = {}
    for _, m in ipairs(Config.mappings) do
        if m.plugin or (m.preset and not m.group) then
            for mode in (m.mode == "v" and "xs" or m.mode):gmatch(".") do
                live[reg.id(mode, m.lhs)] = true
            end
        end
    end
    for key in pairs(live) do
        if not reg.presets[key] then
            add("drift", "%s is a which-key preset, missing from presets.lua", key)
        end
    end
    for key in pairs(reg.presets) do
        if not live[key] then
            add("drift", "%s is in presets.lua, not a which-key preset", key)
        end
    end
    local pinned, why_not = pcall(pins, F.pins)
    if not pinned then
        F.pins[#F.pins + 1] = "pin check could not run: " .. tostring(why_not)
    end

    for list, texts in pairs(set) do
        F[list] = vim.tbl_keys(texts)
        table.sort(F[list])
    end
    -- paste-ready rows, one per lhs with its modes merged, grouped by registry file
    local function paste(t, modes, extra, note)
        local list = ""
        for _, mode in ipairs(MODES) do
            list = list .. (modes[mode] and mode or "")
        end
        local row = ('{ "%s", %s, "?"%s },'):format(list, quote(t.lhs), extra)
        note = note and ascii((note:gsub("%s+", " "))) -- a description can be several lines
        F.unregistered[#F.unregistered + 1] = {
            where = ("registry/%s.lua, %s"):format(t.file, t.section),
            row = note and note ~= "" and (row .. " -- " .. note) or row,
        }
    end
    for _, t in pairs(todo) do
        local fts = vim.tbl_keys(t.fts)
        table.sort(fts)
        if not t.scoped then
            paste(t, t.fts[""], t.extra, t.note)
        elseif t.scoped ~= "" and (#fts > 1 or fts[1] == "") then
            -- the same described keymap in several filetypes: a plugin's, not an ftplugin's
            local modes = {}
            for _, ft in ipairs(fts) do
                modes = vim.tbl_extend("force", modes, t.fts[ft])
            end
            paste(t, modes, (", when = %s"):format(quote(t.scoped)), table.concat(fts, " "))
        else
            for _, ft in ipairs(fts) do
                local scope = ft == "" and ', when = ""' or (", ft = %s"):format(quote(ft))
                paste(t, t.fts[ft], scope, t.note or t.scoped)
            end
        end
    end
    table.sort(F.unregistered, function(a, b)
        return (a.where .. a.row) < (b.where .. b.row)
    end)
    return F
end

--- The findings as report lines.
local function report(F)
    local out = {
        ("which-key icon registry audit: %d rows, %d nodes in %d buffer kind(s): %s"):format(
            F.rows,
            F.nodes,
            #F.kinds,
            table.concat(F.kinds, " ")
        ),
        "Covers loaded plugins and the buffers open now. Rows marked ? need a concept (:WkIcons).",
    }
    local function section(title, lines)
        if #lines > 0 then
            out[#out + 1] = ""
            out[#out + 1] = ("%s (%d)"):format(title, #lines)
            for _, line in ipairs(lines) do
                out[#out + 1] = "    " .. line
            end
        end
    end
    if F.skipped then
        out[#out + 1] = "Not audited: " .. F.skipped
    end
    section("registry problems", F.problems)
    section("which-key behaviours the registry relies on", F.pins)
    local where
    local rows = {}
    for _, u in ipairs(F.unregistered) do
        if u.where ~= where then
            where = u.where
            rows[#rows + 1] = "-- " .. where
        end
        rows[#rows + 1] = u.row
    end
    if #rows > 0 then
        out[#out + 1] = ""
        out[#out + 1] = ("keys without a row, as rows to paste (%d)"):format(#F.unregistered)
        for _, line in ipairs(rows) do
            out[#out + 1] = "    " .. line
        end
    end
    for _, list in ipairs(LISTS) do
        section(list[2], F[list[1]])
    end
    return out
end

local function scratch(filetype, lines)
    local buf
    for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
        if vim.bo[vim.api.nvim_win_get_buf(win)].filetype == filetype then
            buf = vim.api.nvim_win_get_buf(win)
            vim.api.nvim_set_current_win(win)
        end
    end
    if not buf then
        vim.cmd("tabnew")
        buf = vim.api.nvim_get_current_buf()
        vim.bo[buf].buftype = "nofile"
        vim.bo[buf].bufhidden = "wipe"
        vim.bo[buf].swapfile = false
        vim.bo[buf].filetype = filetype
        for name, value in pairs({ wrap = false, list = false, number = false, spell = false }) do
            vim.api.nvim_set_option_value(name, value, { scope = "local", win = 0 })
        end
        -- the only keymaps these commands create, all local to the report
        vim.keymap.set("n", "q", function()
            if not pcall(vim.cmd.close) then
                vim.cmd.bwipeout()
            end
        end, { buffer = buf, nowait = true, desc = "Close" })
    end
    -- nvim_buf_set_lines rejects a line that holds a newline (require's error text has several)
    local flat = {}
    for _, line in ipairs(lines) do
        flat[#flat + 1] = (line:gsub("\n", "\\n"))
    end
    vim.bo[buf].modifiable = true
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, flat)
    vim.bo[buf].modifiable = false
    return buf
end

--- :WkAudit, and :WkAudit! which also saves (key, description, concept) for the next comparison
function M.command(cmd)
    local F = M.run()
    local lines = report(F)
    if cmd and cmd.bang and not F.skipped then
        -- keys of plugins that are not loaded now keep their last entry
        local merged = vim.tbl_extend("force", snapshot(), F.snapshot)
        vim.fn.writefile({ vim.json.encode(merged) }, SNAPSHOT)
        table.insert(
            lines,
            3,
            ("Saved %d descriptions to %s"):format(vim.tbl_count(merged), SNAPSHOT)
        )
    end
    scratch("wkaudit", lines)
end

--- The `:checkhealth core` section.
function M.health()
    local h = vim.health
    h.start("which-key icon registry")
    local ok, err = pcall(function()
        -- while plugins are unloaded, their rows and their keymaps' labels are only not seen yet
        local waiting = not all_loaded() and { stale = true, unused_when = true } or {}
        local held = false -- was a finding shown as info for that reason?
        local errors, warnings = require("core.whichkey.sync").check()
        for _, e in ipairs(errors) do
            h.error("lint: " .. e)
        end
        for _, w in ipairs(warnings) do
            local unknown = next(waiting) and w:find("labels not known here", 1, true)
            held = held or unknown ~= nil
            local say = unknown and h.info or h.warn
            say("lint: " .. w)
        end
        if #errors == 0 then
            h.ok("the static lint passes (:WkSync check)")
        end
        local F = M.run()
        for _, p in ipairs(F.problems) do
            h.error(p)
        end
        for _, p in ipairs(F.pins) do
            h.error(p)
        end
        if F.skipped then
            return h.warn("not audited: " .. F.skipped)
        end
        local function capped(lines)
            local shown = vim.list_slice(lines, 1, 20)
            if #lines > #shown then
                shown[#shown + 1] = ("... and %d more (:WkAudit)"):format(#lines - #shown)
            end
            return table.concat(shown, "\n")
        end
        h.info(
            ("%d rows; %d nodes audited in: %s"):format(F.rows, F.nodes, table.concat(F.kinds, " "))
        )
        if F.rows == 0 then
            h.info(
                ("the registry has no rows yet: %d rows would cover the keys shown here"):format(
                    #F.unregistered
                )
                    .. " (:WkAudit lists them as rows to paste, :WkIcons shows the concepts)"
            )
        elseif #F.unregistered > 0 then
            local rows = vim.tbl_map(function(u)
                return u.row .. "  -- " .. u.where
            end, F.unregistered)
            h.warn(("keys without a row, as rows to paste (%d):\n%s"):format(#rows, capped(rows)))
        else
            h.ok("every which-key item shown in these buffers has a row")
        end
        for _, list in ipairs(LISTS) do
            local name, lines = list[1], F[list[1]]
            if #lines > 0 then
                held = held or waiting[name] ~= nil
                local quiet = name == "relabelled" or name == "leaf" or waiting[name]
                local say = quiet and h.info or h.warn
                say(("%d %s:\n%s"):format(#lines, list[2], capped(lines)))
            end
        end
        if held then
            h.info("not every plugin is loaded: what may only be waiting for one is shown as info")
        end
    end)
    if not ok then
        h.error("the audit failed: " .. tostring(err))
    end
end

-- stylua: ignore
local COLOURS = {
    { "blue", "navigate" }, { "green", "run or create" }, { "red", "destructive" },
    { "yellow", "toggle" }, { "orange", "modify" }, { "cyan", "inspect" },
    { "purple", "pick or select" }, { "azure", "layout" }, { "grey", "typing" },
}
-- the second colour of a paired key: the capital ([B), the End member, the backward one
-- stylua: ignore
local TINT = {
    blue = "cyan", purple = "azure", azure = "purple", yellow = "orange",
    orange = "yellow", red = "orange", green = "yellow",
}

--- :WkIcons [colour|name] [directory]: every concept with its glyph in its which-key colour, and
--- in every other colour a row gives it. Reads concepts.lua and the rows from disk, so an edit
--- shows after reopening (or pressing r). With a directory, the rows are read from the registry
--- files in it and not from registry/: that shows rows which are not applied yet.
function M.icons(cmd, dir)
    local by = cmd
    if type(cmd) == "table" then
        by = nil
        for _, arg in ipairs(cmd.fargs) do
            if arg == "name" or arg == "colour" then
                by = arg
            else
                dir = vim.fn.fnamemodify(vim.fn.expand(arg), ":p"):gsub("/$", "")
            end
        end
    end
    by = by == "name" and "name" or "colour"
    local sync = require("core.whichkey.sync")
    local concepts, why = sync.read("concepts")
    local glyphs = sync.read("glyphs") or {}
    local source -- the full Nerd Fonts table, loaded only for a name glyphs.lua does not have yet
    local uses, widest = {}, 0
    local rows, unread = sync.rows(dir)
    for _, row in ipairs(rows) do
        local u = uses[row.concept] or { n = 0, tints = {}, others = {} }
        uses[row.concept] = u
        u.n = u.n + 1
        local c = type(concepts) == "table" and concepts[row.concept]
        local default = type(c) == "table" and c[2]
        if row.colour and row.colour ~= default then
            if not u.tints[row.colour] and row.colour ~= TINT[default] then
                -- neither the default nor the pair tint: it gets a glyph cell of its own
                u.others[#u.others + 1] = row.colour
                widest = math.max(widest, #u.others)
            end
            u.tints[row.colour] = (u.tints[row.colour] or 0) + 1
        end
    end

    local names = vim.tbl_keys(concepts or {})
    table.sort(names)
    local groups, order = {}, {}
    if by == "name" then
        order = { "all" }
        groups.all = names
    else
        for _, c in ipairs(COLOURS) do
            order[#order + 1] = c[1]
            groups[c[1]] = {}
        end
        for _, name in ipairs(names) do
            local c = concepts[name]
            local colour = type(c) == "table" and sync.COLOURS[c[2]] and c[2] or "invalid colour"
            if not groups[colour] then
                order[#order + 1] = colour
                groups[colour] = {}
            end
            table.insert(groups[colour], name)
        end
    end

    local lines = {
        ("which-key icon concepts: %d, by %s  (%s/concepts.lua)"):format(#names, by, sync.dir),
        -- the column names, in the order of the cells of a row
        ("icon, pair tint, %sconcept, Nerd Font name, code point, keys, meaning"):format(
            widest > 0 and "other colours, " or ""
        ),
        "The pair tint is the colour of the capital, End or backward key of a pair ([b and [B).",
        "q close   r reload   s group by " .. (by == "name" and "colour" or "name"),
    }
    if not concepts then
        lines[#lines + 1] = "concepts.lua did not load: " .. tostring(why)
    end
    if dir then
        lines[#lines + 1] = ("Rows read from %s (%d)"):format(dir, #rows)
    end
    if unread[1] then
        lines[#lines + 1] = ("%d problem(s) reading the rows, first: %s"):format(#unread, unread[1])
    end
    if widest > 0 then
        lines[#lines + 1] = "Other colours: the glyph in every other colour a row gives it "
            .. "(the keys column names them)."
    end
    local marks, index = {}, {}
    local function hl(colour)
        return "WhichKeyIcon" .. colour:sub(1, 1):upper() .. colour:sub(2)
    end
    for _, group in ipairs(order) do
        if #groups[group] > 0 then
            lines[#lines + 1] = ""
            local meaning = ""
            for _, c in ipairs(COLOURS) do
                meaning = c[1] == group and ("  " .. c[2]) or meaning
            end
            lines[#lines + 1] = ("%s%s  (%d)"):format(group, meaning, #groups[group])
            if sync.COLOURS[group] then
                marks[#marks + 1] = { #lines - 1, 0, #lines[#lines], hl(group) }
            end
        end
        for _, name in ipairs(groups[group]) do
            local c = type(concepts[name]) == "table" and concepts[name] or {}
            local glyph_name, colour = tostring(c[1]), tostring(c[2])
            local glyph, note = glyphs[glyph_name], ""
            if type(glyph) ~= "string" then
                source = source or sync.source() or {}
                glyph = source[glyph_name] and vim.fn.nr2char(source[glyph_name])
                note = glyph and "  [not in glyphs.lua yet: run :WkSync]"
                    or "  [UNKNOWN GLYPH NAME]"
            end
            local cp = glyph and ("U+%X"):format(vim.fn.char2nr(glyph)) or "-"
            glyph = glyph or "?"
            local tint = TINT[colour]
            local u = uses[name] or { n = 0, tints = {}, others = {} }
            local count = tostring(u.n)
            for _, t in ipairs(vim.fn.sort(vim.tbl_keys(u.tints))) do
                count = ("%s %s:%d"):format(count, t, u.tints[t])
            end
            local row = "  " .. glyph .. "  " .. (tint and glyph or " ") .. "  "
            local others = {} -- { column, colour } of each further glyph cell
            table.sort(u.others)
            for _, other in ipairs(u.others) do
                others[#others + 1] = { #row, other }
                row = row .. glyph .. " "
            end
            row = row .. ("  "):rep(widest - #others) .. (widest > 0 and " " or "")
            local text = ("%-20s %-32s %-8s %-4s %s%s"):format(
                name,
                glyph_name,
                cp,
                count,
                tostring(c[3] or ""),
                note
            )
            lines[#lines + 1] = row .. text
            local l = #lines - 1
            if sync.COLOURS[colour] then
                marks[#marks + 1] = { l, 2, 2 + #glyph, hl(colour) }
            end
            if tint then
                marks[#marks + 1] = { l, 4 + #glyph, 4 + 2 * #glyph, hl(tint) }
            end
            for _, o in ipairs(others) do
                if sync.COLOURS[o[2]] then
                    marks[#marks + 1] = { l, o[1], o[1] + #glyph, hl(o[2]) }
                end
            end
            index[#index + 1] = { line = #lines, concept = name, col = 2, len = #glyph }
        end
    end

    if vim.fn.hlexists("WhichKeyIconBlue") == 0 then
        pcall(function()
            require("which-key.colors").setup()
        end)
    end
    local buf = scratch("wkicons", lines)
    local ns = vim.api.nvim_create_namespace("core.whichkey.icons")
    vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
    for _, m in ipairs(marks) do
        vim.api.nvim_buf_set_extmark(buf, ns, m[1], m[2], { end_col = m[3], hl_group = m[4] })
    end
    vim.b[buf].wkicons = index
    vim.keymap.set("n", "r", function()
        M.icons(by, dir)
    end, { buffer = buf, nowait = true, desc = "Reload" })
    vim.keymap.set("n", "s", function()
        M.icons(by == "name" and "colour" or "name", dir)
    end, { buffer = buf, nowait = true, desc = "Switch Grouping" })
end

return M
