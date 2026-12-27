--[[ Alt Board

  One page with a card for each of your characters: raids done or open this week, crafting cooldowns,
  rested XP and gold. Each character saves its own card when you play it.

  It only reads and shows. It never casts, crafts, moves gold or sends anything.
]]
local _, AB = ...
_G.AltBoard = AB
local L = AB.L

local secret = issecretvalue or function() return false end
local function plain(v) if secret(v) then return nil end return v end

-- Ask the game something. A hidden or failed answer comes back as nil ("not known").
function AB.Ask(f, ...)
    if type(f) ~= "function" then return nil end
    local r = { pcall(f, ...) }
    if not r[1] then return nil end
    return plain(r[2]), plain(r[3]), plain(r[4]), plain(r[5]), plain(r[6]), plain(r[7]), plain(r[8]),
        plain(r[9]), plain(r[10]), plain(r[11]), plain(r[12]), plain(r[13]), plain(r[14]), plain(r[15])
end
local ask = AB.Ask

-- One answer, and whether it can be trusted: hidden or failed is not the same as "none"
function AB.Read(f, ...)
    if type(f) ~= "function" then return nil, false end
    local ok, v = pcall(f, ...)
    if not ok or secret(v) then return nil, false end
    return v, true
end

function AB.Num(v) return type(v) == "number" and v == v and v or nil end
local num = AB.Num

AB.RAID_LEVEL = 60
-- Instance map ids. The game gives the name in the player's own language.
AB.RAIDS = { { 3052, "Barrow Deeps" }, { 2981, "Hyjal Summit" }, { 249, "Onyxia's Lair" } }

function AB.LoadDB()
    if type(AltBoardDB) ~= "table" then AltBoardDB = {} end
    local db = AltBoardDB
    for _, k in ipairs({ "chars", "raids", "set" }) do
        if type(db[k]) ~= "table" then db[k] = {} end
    end
    for k, c in pairs(db.chars) do
        if type(c) ~= "table" or type(c.name) ~= "string" then db.chars[k] = nil
        else
            if type(c.raids) ~= "table" then c.raids = {} end
            if type(c.dungeons) ~= "table" then c.dungeons = {} end
            if type(c.cds) ~= "table" then c.cds = {} end
            if type(c.known) ~= "table" then c.known = {} end
            if type(c.opened) ~= "table" then c.opened = {} end
        end
    end
    local s = num(db.set.scale) or 1
    db.set.scale = math.max(0.7, math.min(1.3, s))
    AB.db = db
    return db
end

function AB.Say(text)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff6db3ffAlt Board:|r " .. text) end
end

-- "2 days", "47 hours", "20 min"
function AB.TimeLeft(s)
    s = math.max(0, s)
    if s >= 172800 then return L("%d days", math.floor(s / 86400 + 0.5)) end
    if s > 3600 then return L("%d hours", math.ceil(s / 3600)) end
    if s > 3540 then return L("1 hour") end
    return L("%d min", math.max(1, math.ceil(s / 60)))
end

function AB.Ago(s)
    if s < 3600 then return L("just now") end
    if s < 172800 then local h = math.floor(s / 3600); return h == 1 and L("1 hour ago") or L("%d hours ago", h) end
    return L("%d days ago", math.floor(s / 86400))
end

function AB.Commas(n)
    local t = tostring(math.floor(n))
    while true do
        local new, hits = t:gsub("^(%d+)(%d%d%d)", "%1,%2")
        if hits == 0 then return t end
        t = new
    end
end

-- One character's state for one raid: "open", "part" (kills, total), "done", "saved" (the game didn't say
-- how far), or nil when not known
function AB.RaidState(c, map, now)
    local r = c.raids[map]
    if type(r) == "table" and num(r.ends) and r.ends > now then
        local total, kills = num(r.total), num(r.kills)
        if not total or not kills or total < 1 then return "saved" end
        if kills < total then return "part", kills, total end
        return "done"
    end
    return c.raidsAt and "open" or nil
end

-- Rested XP grows while a character is logged out: 5% of a level per 8 hours at an inn or in a city,
-- a quarter of that elsewhere, up to 150%. The Well Rested talent can make it grow a little more.
function AB.RestedNow(c, now)
    local r = num(c.rested)
    if not r then return nil end
    if c.key == AB.key or r >= 150 then return r end
    local hours = math.max(0, now - (num(c.seen) or now)) / 3600
    return math.min(150, r + hours * (c.inn and 5 or 1.25) / 8)
end

-- Raids to show: the three we know, plus the newest others your characters were ever saved to
function AB.RaidList(all)
    local list, have = {}, {}
    for _, r in ipairs(AB.RAIDS) do
        local name = ask(GetRealZoneText, r[1])
        list[#list + 1] = { map = r[1], name = (type(name) == "string" and name ~= "") and name or r[2] }
        have[r[1]] = true
    end
    local extra = {}
    for map, name in pairs(AB.db.raids) do
        if num(map) and not have[map] and type(name) == "string" then extra[#extra + 1] = { map = map, name = name } end
    end
    table.sort(extra, function(a, b) return a.map > b.map end)
    for i = 1, all and #extra or math.min(2, #extra) do list[#list + 1] = extra[i] end
    return list
end

-- Dungeons a character is locked to, the soonest to open first. Only locks the game told us about.
function AB.DungeonList(c, now)
    local list = {}
    for name, ends in pairs(c.dungeons or {}) do
        if type(name) == "string" and num(ends) and ends > now then list[#list + 1] = { name = name, left = ends - now } end
    end
    table.sort(list, function(a, b)
        if a.left ~= b.left then return a.left < b.left end
        return a.name < b.name
    end)
    return list
end

-- Crafting cooldowns, ready ones first, then the soonest
function AB.CooldownList(c, now)
    local list = {}
    for _, e in pairs(c.cds) do
        if type(e) == "table" and type(e.name) == "string" and num(e.ready) then
            list[#list + 1] = { name = e.name, left = math.max(0, e.ready - now) }
        end
    end
    table.sort(list, function(a, b)
        if a.left ~= b.left then return a.left < b.left end
        return a.name < b.name
    end)
    return list
end

-- Highest level first, then the most gold. Hidden characters are left out.
function AB.CharList()
    local list, hidden = {}, 0
    for key, c in pairs(AB.db.chars) do
        if c.hidden then hidden = hidden + 1 else c.key = key; list[#list + 1] = c end
    end
    table.sort(list, function(a, b)
        local x, y = num(a.level) or 0, num(b.level) or 0
        if x ~= y then return x > y end
        x, y = num(a.money) or 0, num(b.money) or 0
        if x ~= y then return x > y end
        return a.key < b.key
    end)
    return list, hidden
end

local bus = CreateFrame("Frame")
local handlers = {}
function AB.On(event, f)
    if not handlers[event] then
        handlers[event] = {}
        pcall(bus.RegisterEvent, bus, event)
    end
    table.insert(handlers[event], f)
end
bus:SetScript("OnEvent", function(_, event, ...)
    if event ~= "PLAYER_LOGIN" and not AB.db then return end
    for _, f in ipairs(handlers[event]) do f(...) end
end)

AB.On("PLAYER_LOGIN", function()
    AB.LoadDB()
    AB.LoadChar()
    if not AB.db.welcomed then
        AB.db.welcomed = true
        C_Timer.After(5, function() AB.Say(L("Type /altboard to see your characters. Each one is added when you log in on it.")) end)
    end
end)

SLASH_ALTBOARD1, SLASH_ALTBOARD2 = "/altboard", "/aboard"
SlashCmdList.ALTBOARD = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    if not AB.db then return end
    if msg == "quiet" then
        AB.db.set.quiet = not AB.db.set.quiet
        AB.Say(AB.db.set.quiet and L("Login reminders are off.") or L("Login reminders are on."))
    elseif msg == "reset" then
        AB.db.set.scale, AB.db.set.spot = 1, nil
        AB.PlaceBoard()
    else
        AB.Toggle()
    end
end
function AltBoard_OnCompartment() if AB.db then AB.Toggle() end end
