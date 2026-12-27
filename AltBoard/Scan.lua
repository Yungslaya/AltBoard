-- Saves the character you are playing: level, gold, rested XP, raids and crafting cooldowns.
local _, AB = ...
local ask, num, read = AB.Ask, AB.Num, AB.Read

-- Recipes with a long cooldown (Wowhead, WoW Forever). Transmutes share one cooldown, so they are one line.
AB.RECIPES = { [18560] = 18560 }
for _, id in ipairs({ 11479, 11480, 17187, 17559, 17560, 17561, 17562, 17563, 17564, 17565, 17566, 25146,
    1317279, 1331340, 1331357 }) do AB.RECIPES[id] = "transmute" end
local ALCHEMY, TAILORING = 171, 197
AB.SHAKER = 15846                  -- Salt Shaker: an item with its own cooldown
local LONG = 600                   -- shorter cooldowns aren't worth a line
local WRAP = 2 ^ 32 / 1000         -- the game's clock can roll over on long cooldowns

function AB.LoadChar()
    local key, name = ask(UnitGUID, "player"), ask(UnitName, "player")
    if type(key) ~= "string" or type(name) ~= "string" then return nil end
    local c = AB.db.chars[key]
    if not c then
        c = { raids = {}, dungeons = {}, cds = {}, known = {}, opened = {} }
        AB.db.chars[key] = c
    end
    c.key, c.name = key, name
    c.realm = ask(GetRealmName) or c.realm
    local _, class = ask(UnitClass, "player")
    c.class = class or c.class
    AB.key, AB.char = key, c
    AB.ScanBasics()
    return c
end

function AB.ScanBasics()
    local c = AB.char
    if not c then return end
    c.seen = time()
    c.level = num(ask(UnitLevel, "player")) or c.level
    c.money = num(ask(GetMoney)) or c.money
    local inn = ask(IsResting)
    if inn ~= nil then c.inn = inn == true end
    local max = num(ask(UnitXPMax, "player"))
    local rest, sure = read(GetXPExhaustion)         -- nil means no rested XP
    if sure and max and max > 0 then c.rested = (num(rest) or 0) / max * 100 end
end

function AB.ScanRaids()
    local c = AB.char
    if not c then return end
    local n = num(ask(GetNumSavedInstances))
    if not n then c.raidsAt, c.dungeonsPart = nil, true return end
    local now, found, all, byName = time(), {}, true, {}
    local dungeons, sure = {}, true                  -- dungeons with a lock (Hardcore has them below 60)
    for _, r in ipairs(AB.RaidList()) do byName[r.name] = r.map end
    for i = 1, n do
        local name, _, reset, _, locked, extended, _, isRaid, _, _, total, kills, _, map = ask(GetSavedInstanceInfo, i)
        map, reset = num(map) or (name and byName[name]), num(reset)
        if isRaid == false and (locked or extended) and type(name) == "string" and reset then
            dungeons[name] = math.max(dungeons[name] or 0, now + reset)
        elseif not (isRaid or locked == false and extended == false) then
            sure = false
        end
        if isRaid == false or (locked == false and extended == false) or (reset and reset <= 0) then
            -- a dungeon, or an old save: nothing to show
        elseif isRaid and (locked or extended) and map and reset then
            local old = found[map]
            if not old or (num(kills) or 0) > (old.kills or 0) then
                found[map] = { ends = now + reset, kills = num(kills), total = num(total) }
            end
            if type(name) == "string" then AB.db.raids[map] = name end
        else
            all = false
        end
    end
    if sure then c.dungeons = dungeons
    else                                             -- part of the list was hidden: keep the locks we had
        for name, ends in pairs(dungeons) do c.dungeons[name] = math.max(num(c.dungeons[name]) or 0, ends) end
    end
    c.dungeonsPart = not sure or nil
    if all then c.raids, c.raidsAt = found, now
    else                                             -- part of the list was hidden: never call the rest open
        for map, r in pairs(found) do c.raids[map] = r end
        c.raidsAt = nil
    end
end

local function left(start, duration)
    start, duration = num(start), num(duration)
    if not (start and duration) then return nil end  -- hidden: not known
    if duration < LONG or start <= 0 then return 0 end
    local now = GetTime()
    if start > now + 1 then start = start - WRAP end
    local s = start + duration - now
    return (s > 0 and s <= duration) and s or 0
end

-- Your own profession window, not a linked or guild one
local function ownWindow()
    local ui = C_TradeSkillUI
    if not ui or ask(ui.IsTradeSkillReady) ~= true then return false end
    for _, f in ipairs({ "IsTradeSkillLinked", "IsTradeSkillGuild", "IsTradeSkillGuildMember", "IsNPCCrafting" }) do
        local other, ok = read(ui[f])
        if other or not ok then return false end
    end
    return true
end

-- secs: time left (0 = ready, nil = not known). fresh: may add a new READY line. sure: may end a running timer.
local function put(c, key, name, secs, fresh, sure)
    if not secs then return end
    local e = c.cds[key]
    local now = time()
    if secs > 0 then
        -- a few seconds of drift is the same cooldown, not a new one
        if not e or e.ready <= now or math.abs(e.ready - (now + secs)) > 60 then
            c.cds[key] = { name = name, ready = now + secs }
        end
    elseif not e and fresh then
        c.cds[key] = { name = name, ready = 0, told = true }
    elseif e and sure and e.ready > now then
        e.ready = now
    end
end

-- Which professions you have now. Nothing is dropped while the game's list is empty: it may not be ready yet.
local function checkProfessions(c)
    local have, main = {}, false
    for slot = 1, 8 do                               -- the first two are the main ones, then cooking and such
        local i, ok = read(function() return (select(slot, GetProfessions())) end)
        if not ok then return end
        if i then
            local line = num(select(7, ask(GetProfessionInfo, i)))
            if not line then return end
            have[line] = true
            main = main or slot <= 2
        end
    end
    if not main then return end
    for id, key in pairs(AB.RECIPES) do
        if c.known[id] and not have[key == 18560 and TAILORING or ALCHEMY] then
            c.known[id], c.cds[key] = nil, nil
        end
    end
    for key, e in pairs(c.cds) do if num(e.prof) and not have[e.prof] then c.cds[key] = nil end end
    c.unopened = (have[ALCHEMY] and not c.opened[ALCHEMY] or have[TAILORING] and not c.opened[TAILORING]) and true or nil
end

local function spellName(id)
    local name = C_Spell and ask(C_Spell.GetSpellName, id)
    return type(name) == "string" and name ~= "" and name or nil
end

function AB.ScanCooldowns()
    local c = AB.char
    if not c then return end
    local ui, own = C_TradeSkillUI, ownWindow()
    local listed, prof = {}, nil
    if own then
        local info = ask(ui.GetBaseProfessionInfo)
        prof = type(info) == "table" and num(ask(function() return info.professionID end)) or nil
        local ids = ask(ui.GetAllRecipeIDs)
        for _, id in ipairs(type(ids) == "table" and ids or {}) do listed[id] = true end
        if prof and next(listed) then c.opened[prof] = true end
    end
    local best = {}
    for id, key in pairs(AB.RECIPES) do
        if listed[id] then
            local info = ask(ui.GetRecipeInfo, id)
            local learned, ok = read(function() return info.learned end)
            if ok then c.known[id] = learned == true or nil end
        elseif C_SpellBook and ask(C_SpellBook.IsSpellKnown, id) == true then
            c.known[id] = true
        end
        if c.known[id] then
            local secs, sure
            local cd = C_Spell and ask(C_Spell.GetSpellCooldown, id)
            if type(cd) == "table" then secs = left(ask(function() return cd.startTime end), ask(function() return cd.duration end)) end
            if listed[id] then
                local v, ok = read(ui.GetRecipeCooldown, id)      -- nil means none
                if ok then secs, sure = math.max(secs or 0, num(v) or 0), true end
            end
            local b = best[key] or { id = id }
            if secs then b.secs = math.max(b.secs or 0, secs) end
            b.sure = b.sure or sure
            best[key] = b
        end
    end
    for key, b in pairs(best) do
        local name = key == "transmute" and "Transmute" or spellName(b.id)
        if name then put(c, key, name, b.secs, b.sure, b.sure) end
    end
    if own then
        for key in pairs(c.cds) do                       -- forgot the profession or the recipe
            local mine
            for id, k in pairs(AB.RECIPES) do if k == key then mine = mine or listed[id] end end
            if mine and not best[key] then c.cds[key] = nil end
        end
        for id in pairs(listed) do                       -- any other recipe the game says has a long cooldown
            local secs, ok = read(ui.GetRecipeCooldown, id)
            secs = num(secs) or 0
            local name = ok and not AB.RECIPES[id] and (secs >= LONG or c.cds[id]) and spellName(id)
            if name then put(c, id, name, secs, true, true); c.cds[id].prof = prof end
        end
    end
    local have = C_Item and num(ask(C_Item.GetItemCount, AB.SHAKER, true))
    if have and have > 0 then
        local start, duration = ask(C_Item.GetItemCooldown, AB.SHAKER)
        local name = ask(C_Item.GetItemNameByID, AB.SHAKER)
        put(c, "shaker", type(name) == "string" and name or "Salt Shaker", left(start, duration), true)
    elseif have then
        c.cds.shaker = nil                           -- sold or thrown away (if not, the next look finds its timer again)
    end
    checkProfessions(c)
end

-- One chat line at login for cooldowns that came back on your other characters
function AB.TellReady()
    if AB.db.set.quiet then return end
    local now, lines = time(), {}
    for _, c in ipairs((AB.CharList())) do
        for _, e in pairs(c.cds) do
            if type(e) == "table" and num(e.ready) and e.ready <= now and not e.told then
                e.told = true
                if c.key ~= AB.key then lines[#lines + 1] = AB.L("%s on %s", AB.L(e.name), c.name) end
            end
        end
    end
    table.sort(lines)
    if #lines > 0 then AB.Say(AB.L("Ready: %s.", table.concat(lines, ", "))) end
end

-- Many events come in bursts: do each job once, a moment later
local waiting = {}
local function soon(what, sec, f)
    if waiting[what] then return end
    waiting[what] = true
    C_Timer.After(sec, function()
        waiting[what] = nil
        f()
        if AB.Refresh then AB.Refresh() end
    end)
end
AB.Soon = soon
local function basics() soon("basics", 0.5, AB.ScanBasics) end
local function cooldowns() soon("cds", 1.5, AB.ScanCooldowns) end
local function raids() soon("ask", 3, function() ask(RequestRaidInfo) end) end

for _, e in ipairs({ "PLAYER_MONEY", "PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "PLAYER_UPDATE_RESTING", "PLAYER_LEVEL_UP" }) do AB.On(e, basics) end
AB.On("PLAYER_ENTERING_WORLD", function()
    if not AB.char then AB.LoadChar() end
    basics(); cooldowns(); raids()
end)
AB.On("PLAYER_LOGIN", function() C_Timer.After(8, AB.TellReady) end)
AB.On("PLAYER_LOGOUT", function() if AB.char then AB.char.seen = time() end end)
AB.On("UPDATE_INSTANCE_INFO", function() soon("raids", 0.2, AB.ScanRaids) end)
AB.On("ENCOUNTER_END", raids)
AB.On("BOSS_KILL", raids)
AB.On("TRADE_SKILL_LIST_UPDATE", cooldowns)
AB.On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spell)
    unit, spell = ask(function() return unit end), num(ask(function() return spell end))
    if unit == "player" and spell and (AB.RECIPES[spell] or spell == 19566) then cooldowns() end
end)
