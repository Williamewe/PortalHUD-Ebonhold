-- PortalHUD zone guide: which zones to farm portals in, for your level.
--
-- Why compact zones win: a zone has up to 4 portals (12 possible spots each). A portal reopens
-- 2 min after its fight, and one lap of 4 portals (45 sec fight + the flight to each) takes longer
-- than that, so you never wait: your rate is decided by travel. "Spread" = average distance of a
-- zone's portal spots to their centre (from the game's PortalData, 2026-11-26).
-- Why the level matters: rewards follow the portal's (= the zone's) level, and Soul Ashes come
-- from experience - monsters grey to you give nothing. So: a compact zone at or just under your level.

PortalHUD = PortalHUD or {}
local P = PortalHUD

-- key = GetCurrentMapAreaID(); lvl = zone level range (WotLK); portals; spread in yards
P.GUIDE = {
    -- Eastern Kingdoms
    { key = 31,  name = "Elwynn Forest",        lvl = { 1, 10 },  portals = 4, spread = 644 },
    { key = 28,  name = "Dun Morogh",           lvl = { 1, 10 },  portals = 4, spread = 757 },
    { key = 21,  name = "Tirisfal Glades",      lvl = { 1, 10 },  portals = 4, spread = 750 },
    { key = 40,  name = "Westfall",             lvl = { 10, 20 }, portals = 4, spread = 635 },
    { key = 36,  name = "Loch Modan",           lvl = { 10, 20 }, portals = 4, spread = 599 },
    { key = 22,  name = "Silverpine Forest",    lvl = { 10, 20 }, portals = 4, spread = 685 },
    { key = 37,  name = "Redridge Mountains",   lvl = { 15, 25 }, portals = 4, spread = 523 },
    { key = 35,  name = "Duskwood",             lvl = { 18, 30 }, portals = 4, spread = 638 },
    { key = 25,  name = "Hillsbrad Foothills",  lvl = { 20, 30 }, portals = 4, spread = 698 },
    { key = 16,  name = "Alterac Mountains",    lvl = { 30, 40 }, portals = 4, spread = 558 },
    { key = 17,  name = "Arathi Highlands",     lvl = { 30, 40 }, portals = 4, spread = 772 },
    { key = 39,  name = "Swamp of Sorrows",     lvl = { 35, 45 }, portals = 4, spread = 594 },
    { key = 18,  name = "Badlands",             lvl = { 35, 45 }, portals = 4, spread = 549 },
    { key = 27,  name = "The Hinterlands",      lvl = { 40, 50 }, portals = 4, spread = 654 },
    { key = 29,  name = "Searing Gorge",        lvl = { 43, 50 }, portals = 3, spread = 418, note = "most compact zone in the game" },
    { key = 20,  name = "Blasted Lands",        lvl = { 45, 55 }, portals = 3, spread = 449 },
    { key = 30,  name = "Burning Steppes",      lvl = { 50, 58 }, portals = 4, spread = 665 },
    { key = 23,  name = "Western Plaguelands",  lvl = { 51, 58 }, portals = 4, spread = 560 },
    { key = 24,  name = "Eastern Plaguelands",  lvl = { 53, 60 }, portals = 4, spread = 927 },
    -- Kalimdor
    { key = 5,   name = "Durotar",              lvl = { 1, 10 },  portals = 4, spread = 736 },
    { key = 10,  name = "Mulgore",              lvl = { 1, 10 },  portals = 4, spread = 792 },
    { key = 42,  name = "Teldrassil",           lvl = { 1, 10 },  portals = 4, spread = 660 },
    { key = 102, name = "Desolace",             lvl = { 30, 40 }, portals = 4, spread = 946 },
    { key = 202, name = "Un'Goro Crater",       lvl = { 48, 55 }, portals = 2, spread = 629 },
    { key = 262, name = "Silithus",             lvl = { 55, 60 }, portals = 4, spread = 800 },
    { key = 282, name = "Winterspring",         lvl = { 53, 60 }, portals = 4, spread = 814 },
    -- Outland
    { key = 466, name = "Hellfire Peninsula",   lvl = { 58, 63 }, portals = 4, spread = 958 },
    { key = 479, name = "Terokkar Forest",      lvl = { 62, 65 }, portals = 4, spread = 1024 },
    { key = 478, name = "Nagrand",              lvl = { 64, 67 }, portals = 4, spread = 1041 },
    { key = 480, name = "Netherstorm",          lvl = { 67, 70 }, portals = 4, spread = 967 },
    { key = 474, name = "Shadowmoon Valley",    lvl = { 67, 70 }, portals = 4, spread = 982 },
    { key = 500, name = "Isle of Quel'Danas",   lvl = { 70, 70 }, portals = 2, spread = 499 },
    -- Northrend
    { key = 487, name = "Borean Tundra",        lvl = { 68, 72 }, portals = 4, spread = 1105 },
    { key = 492, name = "Howling Fjord",        lvl = { 68, 72 }, portals = 4, spread = 1211 },
    { key = 489, name = "Dragonblight",         lvl = { 71, 75 }, portals = 4, spread = 1426 },
    { key = 491, name = "Grizzly Hills",        lvl = { 73, 75 }, portals = 4, spread = 1140 },
    { key = 497, name = "Zul'Drak",             lvl = { 74, 77 }, portals = 4, spread = 884 },
    { key = 494, name = "Sholazar Basin",       lvl = { 76, 78 }, portals = 4, spread = 827 },
    { key = 496, name = "The Storm Peaks",      lvl = { 77, 80 }, portals = 4, spread = 979 },
    { key = 493, name = "Icecrown",             lvl = { 77, 80 }, portals = 4, spread = 1046 },
    { key = 502, name = "Wintergrasp",          lvl = { 80, 80 }, portals = 3, spread = 602, note = "callboard kill quests here too" },
}

-- Score for your level: zones whose level you are at or just above (nothing grey, full rewards),
-- tighter = better. Out-of-range zones fall back sharply.
function P.ZoneScore(z, level)
    local lo, hi = z.lvl[1], z.lvl[2]
    local fit
    if level >= lo and level <= hi + 3 then fit = 1                       -- your level
    elseif level > hi + 3 then fit = math.max(0, 1 - (level - hi - 3) * 0.12) -- monsters turn grey
    else fit = math.max(0, 1 - (lo - level) * 0.15) end                   -- too dangerous
    local reward = math.min(1, (hi + lo) / 2 / math.max(1, level))         -- rewards follow zone level
    return fit * (0.5 + 0.5 * reward) * (z.portals / 4) * (700 / z.spread)
end

function P.RecommendZones(level, n)
    local list = {}
    for _, z in ipairs(P.GUIDE) do
        local s = P.ZoneScore(z, level)
        if s > 0.05 then list[#list + 1] = { z = z, s = s } end
    end
    table.sort(list, function(a, b) return a.s > b.s end)
    local out = {}
    for i = 1, math.min(n or 5, #list) do out[i] = list[i] end
    return out
end

-- ------------------------------------------------------------------ the guide window
local ROWS = 8
function P.ShowGuide()
    local f = P.guideFrame
    if not f then
        f = CreateFrame("Frame", "PortalHUDGuide", UIParent)
        f:SetWidth(470); f:SetHeight(ROWS * 22 + 150)
        f:SetPoint("CENTER", 0, 120)
        f:SetFrameStrata("DIALOG")
        f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 32, edgeSize = 32, insets = { left = 11, right = 12, top = 12, bottom = 11 } })
        f:EnableMouse(true); f:SetMovable(true); f:SetClampedToScreen(true); f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
        tinsert(UISpecialFrames, "PortalHUDGuide")
        local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -6, -6)
        f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        f.title:SetPoint("TOPLEFT", 22, -20)
        f.sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        f.sub:SetPoint("TOPLEFT", 22, -44); f.sub:SetWidth(426); f.sub:SetJustifyH("LEFT")
        f.rows = {}
        for i = 1, ROWS do
            local r = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            r:SetPoint("TOPLEFT", 26, -76 - (i - 1) * 22); r:SetWidth(420); r:SetJustifyH("LEFT")
            f.rows[i] = r
        end
        f.route = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        f.route:SetPoint("BOTTOMLEFT", 22, 20); f.route:SetWidth(426); f.route:SetJustifyH("LEFT")
        f.route:SetText("Route: fly to the zone, open the portal the HUD shows nearest, survive 45 s, then follow the HUD to the next "
            .. "green one. A lap of all portals takes longer than the 2 min reopen, so keep looping - no waiting. Bank at a Spirit Healer "
            .. "before anything risky: dying loses the bonus.")
        P.guideFrame = f
    end
    local level = UnitLevel("player") or 80
    local here = GetCurrentMapAreaID and GetCurrentMapAreaID()
    f.title:SetText("Portal zones for level " .. level)
    f.sub:SetText("Best first: at your level (nothing grey, full rewards), many portals, short flights between them.")
    local recs = P.RecommendZones(level, ROWS)
    for i = 1, ROWS do
        local r, rec = f.rows[i], recs[i]
        if rec then
            local z = rec.z
            local tight = z.spread < 650 and "|cff40ff40compact|r" or (z.spread < 950 and "|cffffd100medium|r" or "|cffff8040spread out|r")
            r:SetText(string.format("%d. %s%s|r  |cff888888(%d-%d)|r  %d portals, %s%s%s", i,
                z.key == here and "|cff40ff40" or "|cffffffff", z.name, z.lvl[1], z.lvl[2], z.portals, tight,
                z.note and ("  |cffaaaaaa- " .. z.note .. "|r") or "", z.key == here and "  |cff40ff40<- you are here|r" or ""))
        else
            r:SetText("")
        end
    end
    f:Show()
end
