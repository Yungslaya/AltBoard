-- The window: one card per character, five to a page.
local _, AB = ...
local L = AB.L
local MEDIA = "Interface\\AddOns\\AltBoard\\Media\\"
local BOLD, TEXT = MEDIA .. "Inter-SemiBold.ttf", MEDIA .. "Inter-Regular.ttf"
local CARD_W, CARD_H, GAP, PAD, TOP, PER = 196, 462, 13, 28, 76, 5
local HEAD_H, RAID_H, CD_H = 166, 136, 68

local C = {
    window = { 0.055, 0.07, 0.11 }, glow = { 0.2, 0.27, 0.42 }, card = { 0.088, 0.114, 0.173 }, none = { 0.07, 0.09, 0.137 }, line = { 0.14, 0.18, 0.26 },
    white = { 1, 1, 1 }, soft = { 0.72, 0.78, 0.89 }, dim = { 0.5, 0.57, 0.68 }, blue = { 0.43, 0.7, 1 }, gold = { 1, 0.8, 0.24 },
    chip = { 0.165, 0.2, 0.28 }, chipText = { 0.6, 0.67, 0.79 }, green = { 0.18, 0.82, 0.48 }, greenText = { 0.01, 0.14, 0.06 },
    yellowText = { 0.16, 0.1, 0 }, track = { 0.045, 0.06, 0.095 }, bar = { 0.25, 0.55, 1 }, partText = { 0.62, 0.82, 1 },
}
AB.COLORS = C
local LATIN = ({ enUS = true, enGB = true, deDE = true, frFR = true, esES = true, esMX = true, itIT = true, ptBR = true, ptPT = true, ruRU = true })

local function fontFor(font, text)
    -- Our fonts have no Chinese or Korean letters: use the game's own there
    if not LATIN[GetLocale and GetLocale() or "enUS"] then return STANDARD_TEXT_FONT end
    if text and text:find("[\227-\244]") then return STANDARD_TEXT_FONT end
    return font
end

local function setFont(f, font, size)
    if f:SetFont(font, size, "") == false then f:SetFont(STANDARD_TEXT_FONT, size, "") end
end

local function label(parent, font, size, color, justify)
    local f = parent:CreateFontString(nil, "OVERLAY")
    setFont(f, fontFor(font), size)
    f:SetTextColor(color[1], color[2], color[3])
    f:SetJustifyH(justify or "LEFT")
    f:SetWordWrap(false)
    f.font, f.size = font, size
    return f
end
local function say(f, text)
    setFont(f, fontFor(f.font, text), f.size)
    f:SetText(text)
end

-- A rounded box of any size, made from one circle
local function round(parent, radius, color, layer, sub)
    local box, t = { parts = {} }, {}
    local function part(x1, x2, y1, y2)
        local p = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
        p:SetTexture(MEDIA .. "circle"); p:SetTexCoord(x1, x2, y1, y2)
        p:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
        p:SetSnapToPixelGrid(false); p:SetTexelSnappingBias(0)      -- no hairlines between the parts
        box.parts[#box.parts + 1] = p
        return p
    end
    t.tl, t.tr, t.bl, t.br = part(0, .5, 0, .5), part(.5, 1, 0, .5), part(0, .5, .5, 1), part(.5, 1, .5, 1)
    for k, p in pairs({ TOPLEFT = t.tl, TOPRIGHT = t.tr, BOTTOMLEFT = t.bl, BOTTOMRIGHT = t.br }) do
        p:SetSize(radius, radius); p:SetPoint(k)
    end
    local mid, l, r = part(.45, .55, .45, .55), part(.45, .55, .45, .55), part(.45, .55, .45, .55)
    mid:SetPoint("TOPLEFT", radius - 0.5, 0); mid:SetPoint("BOTTOMRIGHT", 0.5 - radius, 0)
    l:SetPoint("TOPLEFT", 0, 0.5 - radius); l:SetPoint("BOTTOMLEFT", 0, radius - 0.5); l:SetWidth(radius)
    r:SetPoint("TOPRIGHT", 0, 0.5 - radius); r:SetPoint("BOTTOMRIGHT", 0, radius - 0.5); r:SetWidth(radius)
    function box.Color(c) for _, p in ipairs(box.parts) do p:SetVertexColor(c[1], c[2], c[3], c[4] or 1) end end
    return box
end

local function line(parent, y)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetColorTexture(C.line[1], C.line[2], C.line[3], 1)
    t:SetPoint("TOPLEFT", 0, y); t:SetPoint("TOPRIGHT", 0, y); t:SetHeight(1.5)
    return t
end

local function hideTip(owner) if GameTooltip:IsOwned(owner) then GameTooltip:Hide() end end

local function button(parent, w, icon, text, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, 30)
    b.box = round(b, 8, C.chip)
    if icon then
        b.icon = b:CreateTexture(nil, "OVERLAY")
        b.icon:SetTexture(MEDIA .. icon); b.icon:SetSize(24, 24); b.icon:SetPoint("CENTER")
        b.icon:SetVertexColor(C.soft[1], C.soft[2], C.soft[3])
    else
        b.text = label(b, BOLD, 15, C.soft, "CENTER"); b.text:SetPoint("CENTER"); say(b.text, text)
    end
    b:SetScript("OnEnter", function() b.box.Color(C.line); if b.tip then GameTooltip:SetOwner(b, "ANCHOR_BOTTOM"); GameTooltip:AddLine(b.tip); GameTooltip:Show() end end)
    b:SetScript("OnLeave", function() b.box.Color(C.chip); hideTip(b) end)
    b:SetScript("OnClick", onClick)
    return b
end

-- A row: a name on the left and a coloured chip on the right
local function row(card)
    local r = CreateFrame("Frame", nil, card)
    r.chip = CreateFrame("Frame", nil, r)
    r.chip:SetPoint("RIGHT", -12, 0); r.chip:SetHeight(26)
    r.box = round(r.chip, 6, C.chip)
    r.value = label(r.chip, BOLD, 13, C.chipText, "CENTER"); r.value:SetPoint("CENTER")
    r.name = label(r, BOLD, 14, C.white)
    r.name:SetPoint("LEFT", 13, 0); r.name:SetPoint("RIGHT", r.chip, "LEFT", -6, 0)
    function r.Set(name, value, back, color)
        say(r.name, name); say(r.value, value)
        r.value:SetTextColor(color[1], color[2], color[3]); r.box.Color(back)
        r.chip:SetWidth(r.value:GetStringWidth() + 16)
        r:Show()
    end
    return r
end

local function gold(copper) return AB.Commas(copper / 10000) end

local function classColor(class)
    local c = RAID_CLASS_COLORS and class and RAID_CLASS_COLORS[class]
    if c then return { c.r, c.g, c.b } end
    return C.soft
end

local function showTip(card)
    local c = card.char
    if not c then return end
    local now = time()
    GameTooltip:SetOwner(card, "ANCHOR_RIGHT")
    GameTooltip:AddLine(c.name, 1, 1, 1)
    if c.realm then GameTooltip:AddLine(c.realm, 0.7, 0.75, 0.85) end
    GameTooltip:AddLine(c.key == AB.key and L("Playing now") or L("Last played %s", AB.Ago(math.max(0, now - (c.seen or now)))), 0.7, 0.75, 0.85)
    if (c.level or 0) >= AB.RAID_LEVEL then
        for _, r in ipairs(AB.RaidList(true)) do
            local s, kills, total = AB.RaidState(c, r.map, now)
            GameTooltip:AddDoubleLine(r.name, s == "open" and L("Open") or s == "done" and L("Done") or s == "saved" and L("Saved") or s == "part" and L("%d of %d bosses", kills, total) or L("Not known"), 1, 1, 1, 0.6, 0.8, 1)
        end
    end
    for _, d in ipairs(AB.DungeonList(c, now)) do GameTooltip:AddDoubleLine(d.name, L("%s left", AB.TimeLeft(d.left)), 1, 1, 1, 0.6, 0.8, 1) end
    if c.dungeonsPart then GameTooltip:AddLine(L("Some dungeon locks aren't known"), 0.5, 0.57, 0.68) end
    for _, e in ipairs(AB.CooldownList(c, now)) do
        GameTooltip:AddDoubleLine(L(e.name), e.left <= 0 and L("Ready") or AB.TimeLeft(e.left), 1, 1, 1, 1, 0.8, 0.24)
    end
    local m = c.money
    if m then GameTooltip:AddDoubleLine(L("Gold"), ("%sg %ds %dc"):format(gold(m), math.floor(m / 100) % 100, m % 100), 1, 1, 1, 1, 0.8, 0.24) end
    if c.key ~= AB.key then GameTooltip:AddLine(L("Right-click to hide this card"), 0.5, 0.57, 0.68) end
    GameTooltip:Show()
end

local function buildCard(board)
    local k = CreateFrame("Button", nil, board)
    k:SetSize(CARD_W, CARD_H)
    k:RegisterForClicks("RightButtonUp")
    k.box = round(k, 12, C.card)
    k.head = k:CreateTexture(nil, "BORDER")
    k.head:SetTexture(MEDIA .. "head"); k.head:SetSize(CARD_W, HEAD_H); k.head:SetPoint("TOP")
    k.icon = k:CreateTexture(nil, "ARTWORK"); k.icon:SetSize(70, 70); k.icon:SetPoint("TOP", 0, -21)
    local mask = k:CreateMaskTexture()
    mask:SetTexture(MEDIA .. "circle", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE"); mask:SetAllPoints(k.icon)
    k.icon:AddMaskTexture(mask); k.mask = mask
    k.ring = k:CreateTexture(nil, "OVERLAY"); k.ring:SetTexture(MEDIA .. "ring"); k.ring:SetSize(76, 76); k.ring:SetPoint("CENTER", k.icon)
    k.name = label(k, BOLD, 21, C.white, "CENTER"); k.name:SetPoint("TOP", 0, -104); k.name:SetWidth(CARD_W - 16)
    k.level = label(k, TEXT, 14, C.soft, "CENTER"); k.level:SetPoint("TOP", 0, -133); k.level:SetWidth(CARD_W - 16)
    line(k, -HEAD_H); line(k, -HEAD_H - RAID_H); line(k, -HEAD_H - RAID_H - CD_H)
    k.raids, k.cds = {}, {}
    for i = 1, 5 do k.raids[i] = row(k) end
    for i = 1, 2 do k.cds[i] = row(k) end
    k.noCds = label(k, TEXT, 14, C.dim); k.noCds:SetWordWrap(true)
    k.noCds:SetPoint("LEFT", k, "TOPLEFT", 13, -HEAD_H - RAID_H - CD_H / 2); k.noCds:SetWidth(CARD_W - 26)
    k.rest = CreateFrame("Frame", nil, k)
    k.rest:SetPoint("TOPLEFT", 0, -HEAD_H); k.rest:SetSize(CARD_W, RAID_H)
    k.pct = label(k.rest, BOLD, 40, C.blue, "CENTER"); k.pct:SetPoint("TOP", 0, -18)
    k.restText = label(k.rest, TEXT, 14, C.soft, "CENTER"); k.restText:SetPoint("TOP", 0, -68); say(k.restText, L("rested XP"))
    k.track = CreateFrame("Frame", nil, k.rest); k.track:SetSize(CARD_W - 32, 10); k.track:SetPoint("TOP", 0, -98); round(k.track, 5, C.track)
    k.fill = CreateFrame("Frame", nil, k.track); k.fill:SetPoint("LEFT"); k.fill:SetHeight(10); round(k.fill, 5, C.bar)
    k.locked = label(k.rest, BOLD, 13, C.partText, "CENTER"); k.locked:SetPoint("TOP", 0, -115)
    k.gold = label(k, BOLD, 30, C.white, "CENTER"); k.gold:SetPoint("BOTTOM", -8, 27)
    k.g = label(k, BOLD, 20, C.gold); k.g:SetPoint("BOTTOMLEFT", k.gold, "BOTTOMRIGHT", 4, 3); say(k.g, "g")
    k.empty = label(k, TEXT, 15, C.dim, "CENTER"); k.empty:SetWordWrap(true)
    k.empty:SetPoint("CENTER"); k.empty:SetWidth(CARD_W - 40); say(k.empty, L("Log in on another character to add a card here"))
    k.parts = { k.head, k.icon, k.ring, k.name, k.level, k.gold, k.g }
    k:SetScript("OnEnter", showTip)
    k:SetScript("OnLeave", function() hideTip(k) end)
    k:SetScript("OnClick", function(_, which)
        if which == "RightButton" and k.char and k.char.key ~= AB.key then
            k.char.hidden = true
            hideTip(k); AB.Refresh()
        end
    end)
    return k
end

local function fillCard(k, c, now, raids)
    k.char = c
    for _, p in ipairs(k.parts) do p:SetShown(c ~= nil) end
    k.empty:SetShown(c == nil); k.noCds:Hide(); k.rest:Hide()
    for _, r in ipairs(k.raids) do r:Hide() end
    for _, r in ipairs(k.cds) do r:Hide() end
    k.box.Color(c and C.card or C.none)
    if not c then return end
    local cc = classColor(c.class)
    k.head:SetVertexColor(cc[1], cc[2], cc[3], 0.62); k.ring:SetVertexColor(cc[1], cc[2], cc[3])
    k.icon:SetTexture("Interface\\Icons\\ClassIcon_" .. (c.class or "Warrior"))
    say(k.name, c.name)
    say(k.level, L("Level %s", c.level or "-"))
    say(k.gold, c.money and gold(c.money) or "-")
    if (c.level or 0) >= AB.RAID_LEVEL then
        local h = RAID_H / #raids
        for i, raid in ipairs(raids) do
            local r = k.raids[i]
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -HEAD_H - (i - 1) * h); r:SetSize(CARD_W, h)
            r.chip:SetHeight(math.min(26, h - 4))
            local s, kills, total = AB.RaidState(c, raid.map, now)
            if s == "open" then r.Set(raid.name, L("OPEN"), C.green, C.greenText)
            elseif s == "part" then r.Set(raid.name, kills .. "/" .. total, C.chip, C.partText)
            elseif s == "done" then r.Set(raid.name, L("DONE"), C.chip, C.chipText)
            elseif s == "saved" then r.Set(raid.name, L("SAVED"), C.chip, C.chipText)
            else r.Set(raid.name, "-", C.chip, C.chipText) end
        end
    else
        local pct = AB.RestedNow(c, now)
        k.rest:Show()
        say(k.pct, pct and (math.floor(pct + 0.5) .. "%") or "-")
        local w = (pct or 0) / math.max(150, pct or 0) * (CARD_W - 32)
        local n = #AB.DungeonList(c, now)
        say(k.locked, n == 0 and "" or c.dungeonsPart and L("%d+ dungeons locked", n) or n == 1 and L("1 dungeon locked") or L("%d dungeons locked", n))
        k.fill:SetShown(w >= 1); k.fill:SetWidth(math.max(10, w))
    end
    local cds = AB.CooldownList(c, now)
    k.noCds:SetShown(#cds == 0)
    say(k.noCds, c.unopened and L("Open your profession window once") or L("No cooldowns"))
    local h = CD_H / math.max(1, math.min(2, #cds))
    for i = 1, math.min(2, #cds) do
        local r, e = k.cds[i], cds[i]
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -HEAD_H - RAID_H - (i - 1) * h); r:SetSize(CARD_W, h)
        if e.left <= 0 then r.Set(L(e.name), L("READY"), C.gold, C.yellowText) else r.Set(L(e.name), AB.TimeLeft(e.left), C.chip, C.soft) end
    end
end

function AB.PlaceBoard()
    local f = AB.board
    if not f then return end
    f:SetScale(AB.db.set.scale)
    f:ClearAllPoints()
    local s = AB.db.set.spot
    if type(s) == "table" and AB.Num(s[1]) and AB.Num(s[2]) then f:SetPoint("CENTER", UIParent, "CENTER", s[1], s[2])
    else f:SetPoint("CENTER") end
end

local function resize(step)
    local set, old = AB.db.set, AB.db.set.scale
    set.scale = math.max(0.7, math.min(1.3, math.floor((old + step) * 10 + 0.5) / 10))
    if set.spot then set.spot = { set.spot[1] * old / set.scale, set.spot[2] * old / set.scale } end   -- same place on screen
    AB.PlaceBoard()
end

function AB.BuildBoard()
    local f = CreateFrame("Frame", "AltBoardFrame", UIParent)
    f:Hide()
    f:SetFrameStrata("HIGH"); f:SetToplevel(true); f:SetClampedToScreen(true)
    f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function()
        f:StopMovingOrSizing()
        local x, y = f:GetCenter()
        local px, py = UIParent:GetCenter()
        local s = f:GetScale()
        if x and px then AB.db.set.spot = { x - px / s, y - py / s } end
        AB.PlaceBoard()
    end)
    round(f, 16, C.window)
    local glow = f:CreateTexture(nil, "BORDER")
    glow:SetTexture(MEDIA .. "glow"); glow:SetPoint("TOPLEFT", 16, 0); glow:SetPoint("TOPRIGHT", -16, 0); glow:SetHeight(200)
    glow:SetVertexColor(C.glow[1], C.glow[2], C.glow[3], 0.7)
    f.title = label(f, BOLD, 28, C.white); f.title:SetPoint("TOPLEFT", PAD, -24); say(f.title, "ALT BOARD")
    f.reset = label(f, TEXT, 16, C.soft); f.reset:SetPoint("LEFT", f.title, "RIGHT", 16, -3)
    f.close = button(f, 30, "x", nil, function() f:Hide() end); f.close:SetPoint("TOPRIGHT", -PAD + 8, -24)
    f.bigger = button(f, 30, nil, "+", function() resize(0.1) end); f.bigger:SetPoint("RIGHT", f.close, "LEFT", -6, 0); f.bigger.tip = L("Bigger")
    f.smaller = button(f, 30, nil, "-", function() resize(-0.1) end); f.smaller:SetPoint("RIGHT", f.bigger, "LEFT", -6, 0); f.smaller.tip = L("Smaller")
    f.total = label(f, BOLD, 18, C.gold, "RIGHT"); f.total:SetPoint("RIGHT", f.smaller, "LEFT", -16, 0)
    f.reset:SetPoint("RIGHT", f.total, "LEFT", -12, 0)
    f.next = button(f, 30, "left", nil, function() f.page = f.page + 1; AB.Refresh() end); f.next.icon:SetTexCoord(1, 0, 0, 1)
    f.prev = button(f, 30, "left", nil, function() f.page = f.page - 1; AB.Refresh() end)
    f.pages = label(f, BOLD, 15, C.soft, "CENTER")
    f.hidden = button(f, 150, nil, "", function()
        for _, c in pairs(AB.db.chars) do c.hidden = nil end
        AB.Refresh()
    end)
    f.next:SetPoint("BOTTOMRIGHT", -PAD, 14); f.pages:SetPoint("RIGHT", f.next, "LEFT", -10, 0); f.prev:SetPoint("RIGHT", f.pages, "LEFT", -10, 0)
    f.hidden:SetPoint("BOTTOMLEFT", PAD, 14)
    f.cards, f.page = {}, 1
    for i = 1, PER do
        f.cards[i] = buildCard(f)
        f.cards[i]:SetPoint("TOPLEFT", PAD + (i - 1) * (CARD_W + GAP), -TOP)
    end
    f:SetScript("OnShow", function() AB.ScanBasics(); if RequestRaidInfo then pcall(RequestRaidInfo) end; AB.Refresh() end)
    f.tick = 0
    f:SetScript("OnUpdate", function(_, dt) f.tick = f.tick + dt; if f.tick > 30 then f.tick = 0; AB.Refresh() end end)
    AB.board = f
    if UISpecialFrames then table.insert(UISpecialFrames, "AltBoardFrame") end
    AB.PlaceBoard()
    return f
end

function AB.Refresh()
    local f = AB.board
    if not f or not f:IsShown() then return end
    local now, raids = time(), AB.RaidList()
    local list, hidden = AB.CharList()
    local pages = math.max(1, math.ceil(#list / PER))
    f.page = math.max(1, math.min(pages, f.page))
    local first = (f.page - 1) * PER
    local shown = pages > 1 and PER or math.min(PER, math.max(3, #list))
    for i, k in ipairs(f.cards) do
        k:SetShown(i <= shown)
        if i <= shown then fillCard(k, list[first + i], now, raids) end
    end
    local foot = pages > 1 or hidden > 0
    f:SetSize(PAD * 2 + shown * CARD_W + (shown - 1) * GAP, TOP + CARD_H + (foot and 56 or 24))
    local secs = C_DateAndTime and AB.Num(AB.Ask(C_DateAndTime.GetSecondsUntilWeeklyReset))
    say(f.reset, secs and secs > 0 and L("Raids reset in %s", AB.TimeLeft(secs)) or "")
    local total = 0
    for _, c in pairs(AB.db.chars) do total = total + (AB.Num(c.money) or 0) end
    say(f.total, L("All: %sg", gold(total)))
    f.prev:SetShown(pages > 1); f.next:SetShown(pages > 1); f.pages:SetShown(pages > 1)
    f.prev:SetEnabled(f.page > 1); f.next:SetEnabled(f.page < pages)
    f.prev:SetAlpha(f.page > 1 and 1 or 0.35); f.next:SetAlpha(f.page < pages and 1 or 0.35)
    say(f.pages, f.page .. " / " .. pages)
    f.hidden:SetShown(hidden > 0); say(f.hidden.text, L("Show hidden (%d)", hidden))
end

function AB.Toggle()
    local f = AB.board or AB.BuildBoard()
    f:SetShown(not f:IsShown())
end
