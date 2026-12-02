-- PortalHUD: a FarmHud-style overlay for Project Ebonhold's Demonic Portals.
--
-- Where the portals can stand: the game's own ProjectEbonhold.PortalData (every spot of every
-- zone, world coordinates). Which spots have a portal waiting right now: the server tells your
-- client on every map change and on every change (the same messages the game's world-map pins
-- read: 1294 list, 1295 state, 1296 seen, 1297 used). This addon only listens alongside the game
-- (CHAT_MSG_ADDON) - it never replaces the game's handlers and sends nothing but the game's own
-- "send me the portal list" request.
--
-- The HUD: a see-through radar in the middle of the screen (clicks pass through), you in the
-- centre, portals around you. Green = a portal waits there now, grey with a timer = closed,
-- reopens soon. Portals beyond the range sit on the rim with their distance. /phud toggles it.

PortalHUD = PortalHUD or {}
local P = PortalHUD

local PREFIX = "AAM0x9"
local MSG_LIST, MSG_STATE, MSG_SEEN, MSG_USED = 1294, 1295, 1296, 1297
local REQUEST_LIST = 1294
local ICON = "Interface\\Icons\\Spell_Shadow_SummonFelGuard"
local RING = "Interface\\AddOns\\ProjectEbonhold\\assets\\class_ring"

local defaults = { shown = false, size = 380, range = 600, rotate = true, alpha = 0.9, minimapAngle = 200, nearest = true, maxOpen = 5, maxClosed = 1 }
local function db() PortalHUDDB = PortalHUDDB or {}; return PortalHUDDB end
local function cfg(k) local v = db()[k]; if v == nil then v = defaults[k] end; return v end
local function say(m) DEFAULT_CHAT_FRAME:AddMessage("|cff9b59ff[PortalHUD]|r " .. m) end

-- ------------------------------------------------------------------ portal state from the server
P.state = { map = nil, open = nil, closed = {} }   -- open: [spawnId] = true (nil = server sent a closed list)
P.seen = {}                                          -- [spawnId] = GetTime() when the server said "you are near it"

local function onList(body)
    local mapId, list = (body or ""):match("^(%d+)|(.*)$")
    local st = { map = tonumber(mapId), open = nil, closed = {} }
    local ids = (list or ""):match("^open|(.*)$")
    if ids then
        st.open = {}
        for id in ids:gmatch("%d+") do st.open[tonumber(id)] = true end
    else
        for id, secs in (list or ""):gmatch("(%d+):(%d+)") do
            secs = tonumber(secs)
            if secs and secs > 0 then st.closed[tonumber(id)] = GetTime() + secs end
        end
    end
    P.state = st
end

local function onState(body)
    local mapId, entries = (body or ""):match("^(%d+)|(.*)$")
    if tonumber(mapId) ~= P.state.map then return end
    for id, secs in (entries or ""):gmatch("(%d+):(%d+)") do
        id, secs = tonumber(id), tonumber(secs)
        local shut = secs and secs > 0
        P.state.closed[id] = shut and (GetTime() + secs) or nil
        if P.state.open then P.state.open[id] = (not shut) or nil end
    end
end

local function onSeen(body)
    local id = tonumber((body or ""):match("^%d+|(%d+)$"))
    if not id then return end
    P.seen[id] = GetTime()
    P.state.closed[id] = nil
    if P.state.open then P.state.open[id] = true end
end

local function onUsed(body)
    local id = tonumber((body or ""):match("^%d+|(%d+)$"))
    if id then P.used = P.used or {}; P.used[id] = GetTime() end
end

local HANDLERS = { [MSG_LIST] = onList, [MSG_STATE] = onState, [MSG_SEEN] = onSeen, [MSG_USED] = onUsed }
local inflight = {}
function P.OnAddonMessage(prefix, payload)
    if prefix ~= PREFIX or not payload then return end
    local evt, rest = payload:match("^(%d+)\t(.*)$")
    evt = tonumber(evt)
    local fn = evt and HANDLERS[evt]
    if not fn then return end
    -- long messages arrive in chunks: "@<id>\t<idx>/<total>\t<slice>" (hex)
    local mid, idx, tot, slice = rest:match("^@(%x%x%x%x)\t(%x%x%x)/(%x%x%x)\t(.*)$")
    if mid then
        local key = evt .. ":" .. mid
        local rec = inflight[key] or { total = tonumber(tot, 16), got = 0, parts = {} }
        inflight[key] = rec
        local i = tonumber(idx, 16)
        if i and not rec.parts[i] then rec.parts[i] = slice; rec.got = rec.got + 1 end
        if rec.got < rec.total then return end
        inflight[key] = nil
        rest = table.concat(rec.parts, "", 1, rec.total)
    end
    local ok, err = pcall(fn, rest)
    if not ok then say("message error: " .. tostring(err)) end
end

function P.RequestList()
    if ProjectEbonhold and ProjectEbonhold.sendToServer then ProjectEbonhold.sendToServer(REQUEST_LIST, "") end
end

-- ------------------------------------------------------------------ where am I, where are they
-- world x = north, world y = west; a zone rectangle: left/right = y edges, top/bottom = x edges
function P.PlayerWorld()
    local key = GetCurrentMapAreaID and GetCurrentMapAreaID()
    local z = key and P.Zones[key]
    if not z then return nil end
    local fx, fy = GetPlayerMapPosition("player")
    if not fx or (fx == 0 and fy == 0) then return nil end
    return z.top - fy * (z.top - z.bottom), z.left - fx * (z.left - z.right), z.map
end

local function zoneName(key)
    local z = P.Zones[key]
    return z and z.name or "?"
end

-- The spots of a continent never change, so their records are built once per continent and
-- reused: building fresh tables many times a second made the garbage collector stutter.
local spotCache, spotCacheData = {}, nil
local function continentSpots(continent)
    local data = ProjectEbonhold and ProjectEbonhold.PortalData
    if not data then return nil end
    if spotCacheData ~= data then spotCache, spotCacheData = {}, data end
    local list = spotCache[continent]
    if list then return list end
    list = {}
    for key, zone in pairs(data) do
        if zone.map == continent then
            for _, p in ipairs(zone.portals) do
                list[#list + 1] = { id = p.id, x = p.x, y = p.y, zone = key }
            end
        end
    end
    spotCache[continent] = list
    return list
end

-- sets s.status ("open" | "closed" | "unknown" | "none") and s.left (secs until it reopens)
local function refreshStatus(s, st, known, now)
    local status, left = "unknown", nil
    if known then
        local untilT = st.closed[s.id]
        if untilT and untilT > now then status, left = "closed", untilT - now
        elseif st.open then status = st.open[s.id] and "open" or "none"
        else status = "open" end
    end
    s.status, s.left = status, left
end

-- every portal spot on my continent that may hold a portal (used by /phud list; not per frame)
function P.Spots(continent)
    local out, list = {}, continentSpots(continent)
    if not list then return out end
    local st, now = P.state, GetTime()
    local known = st.map == continent
    for _, s in ipairs(list) do
        refreshStatus(s, st, known, now)
        if s.status ~= "none" then out[#out + 1] = s end
    end
    return out
end

-- ------------------------------------------------------------------ the HUD
local hud, pins, nearestText
local function makeHUD()
    if hud then return end
    hud = CreateFrame("Frame", "PortalHUDFrame", UIParent)
    hud:SetFrameStrata("BACKGROUND")
    hud:SetPoint("CENTER")
    hud:EnableMouse(false)
    local ring = hud:CreateTexture(nil, "BORDER")
    ring:SetAllPoints(hud)
    ring:SetTexture(RING)
    ring:SetAlpha(0.35)
    hud.ring = ring
    local me = hud:CreateTexture(nil, "OVERLAY")
    me:SetWidth(24); me:SetHeight(24); me:SetPoint("CENTER")
    me:SetTexture("Interface\\Minimap\\MinimapArrow")
    hud.me = me
    hud.title = hud:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hud.title:SetPoint("BOTTOM", hud, "TOP", 0, 4)
    nearestText = hud:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    nearestText:SetPoint("TOP", hud, "BOTTOM", 0, -4)
    pins = {}
    hud:Hide()
end

local function pin(i)
    local p = pins[i]
    if p then return p end
    p = CreateFrame("Frame", nil, hud)
    p:SetWidth(22); p:SetHeight(22)
    p.icon = p:CreateTexture(nil, "ARTWORK")
    p.icon:SetAllPoints(p)
    p.icon:SetTexture(ICON)
    p.text = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.text:SetPoint("TOP", p, "BOTTOM", 0, -1)
    pins[i] = p
    return p
end

local function fmtTime(s)
    s = math.max(0, math.floor(s + 0.5))
    return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

-- angle 0 = north, counter-clockwise (GetPlayerFacing): 8 compass points for the text
local DIRS = { "N", "NW", "W", "SW", "S", "SE", "E", "NE" }
local function compass(dN, dW)
    local a = math.atan2(dW, dN)               -- 0 = north, towards west positive
    if a < 0 then a = a + 2 * math.pi end
    return DIRS[(math.floor(a / (math.pi / 4) + 0.5) % 8) + 1]
end

-- reused every update, so nothing new is allocated per frame
local opens, closeds, draw = {}, {}, {}
local function byD(a, b) return a.d < b.d end
local function wipeList(t) for i = #t, 1, -1 do t[i] = nil end end
local lastSize, lastAlpha

-- SetText only when the text really changed
local function setText(fs, text)
    if fs.lastText ~= text then fs.lastText = text; fs:SetText(text) end
end

function P.UpdateHUD()
    if not hud or not hud:IsShown() then return end
    local size, range = cfg("size"), cfg("range")
    if size ~= lastSize then hud:SetWidth(size); hud:SetHeight(size); lastSize = size end
    local alpha = cfg("alpha")
    if alpha ~= lastAlpha then hud:SetAlpha(alpha); lastAlpha = alpha end
    local px, py, continent = P.PlayerWorld()
    local used = 0
    if not px then
        P.ZoneCheck()                               -- maybe the map shows another zone
        setText(hud.title, "PortalHUD - |cff888888position unknown here (instance or no map)|r")
        setText(nearestText, "")
        for i = 1, #pins do pins[i]:Hide() end
        return
    end
    local facing = cfg("rotate") and (GetPlayerFacing and GetPlayerFacing() or 0) or 0
    local cosF, sinF = math.cos(facing), math.sin(facing)
    local radius = size / 2 - 12
    local scale = radius / range
    local spots = continentSpots(continent) or opens   -- (empty list when PortalData is missing)
    local st, now = P.state, GetTime()
    local known = st.map == continent
    local bestOpen, bestD
    local nOpen, nClosed = 0, 0
    wipeList(opens); wipeList(closeds); wipeList(draw)
    for i = 1, #spots do
        local s = spots[i]
        refreshStatus(s, st, known, now)
        local status = s.status
        if status == "open" or status == "closed" then
            local dN, dW = s.x - px, s.y - py
            s.dN, s.dW = dN, dW
            s.d = math.sqrt(dN * dN + dW * dW)
            if status == "open" then
                nOpen = nOpen + 1
                opens[#opens + 1] = s
                if not bestD or s.d < bestD then bestOpen, bestD = s, s.d end
            else
                nClosed = nClosed + 1
                if s.d <= range then closeds[#closeds + 1] = s end
            end
        end
    end
    -- draw only the nearest few: open ones anywhere (on the rim when far), closed ones within range
    table.sort(opens, byD); table.sort(closeds, byD)
    for i = 1, math.min(cfg("maxOpen"), #opens) do draw[#draw + 1] = opens[i] end
    for i = 1, math.min(cfg("maxClosed"), #closeds) do draw[#draw + 1] = closeds[i] end
    for i = 1, #draw do
        local s = draw[i]
        local dN, dW, d = s.dN, s.dW, s.d
        do
            local e = -dW                          -- east
            local sx = e * cosF + dN * sinF        -- screen right
            local sy = -e * sinF + dN * cosF       -- screen up (your facing)
            local r = d * scale
            local far = r > radius
            if far then sx, sy = sx / d * range, sy / d * range end
            used = used + 1
            local p = pin(used)
            p:ClearAllPoints()
            p:SetPoint("CENTER", hud, "CENTER", sx * scale, sy * scale)
            local small = far and 16 or 22
            if p.size ~= small then p:SetWidth(small); p:SetHeight(small); p.size = small end
            local open = s.status == "open"
            if p.open ~= open then
                p.open = open
                if open then
                    p.icon:SetDesaturated(false); p.icon:SetVertexColor(1, 1, 1); p:SetAlpha(1)
                else
                    p.icon:SetDesaturated(true); p.icon:SetVertexColor(0.6, 0.6, 0.6); p:SetAlpha(0.8)
                end
            end
            if open then
                setText(p.text, far and string.format("%dyd", d) or string.format("|cff40ff40%dyd|r", d))
            else
                setText(p.text, "|cffbbbbbb" .. fmtTime(s.left) .. "|r")
            end
            if not p:IsShown() then p:Show() end
        end
    end
    for i = used + 1, #pins do if pins[i]:IsShown() then pins[i]:Hide() end end
    if not known then
        setText(hud.title, "PortalHUD - |cffffd100waiting for the portal list (/phud refresh)|r")
    else
        setText(hud.title, string.format("PortalHUD - |cff40ff40%d open|r, %d closed on this continent", nOpen, nClosed))
    end
    if bestOpen then
        setText(nearestText, string.format("Nearest portal: |cff40ff40%d yd %s|r (%s)", bestD, compass(bestOpen.x - px, bestOpen.y - py), zoneName(bestOpen.zone)))
    else
        setText(nearestText, "|cff888888No open portal known on this continent|r")
    end
end

function P.Toggle(on)
    makeHUD()
    if on == nil then on = not hud:IsShown() end
    db().shown = on
    if on then
        hud:Show()
        P.ZoneCheck()
        if P.state.map == nil then P.RequestList() end
        P.UpdateHUD()
    else
        hud:Hide()
    end
end

-- Point the (closed) world map back at my zone, but only when it doesn't show where I am.
-- SetMapToCurrentZone fires WORLD_MAP_UPDATE, which makes every map addon redraw its pins, so
-- calling it on a timer caused the lag spikes. Now: only when needed, at most every 3 s.
local lastZoneFix = 0
function P.ZoneCheck()
    if WorldMapFrame and WorldMapFrame:IsShown() then return end
    if P.PlayerWorld() then return end             -- the map already shows where I am
    local now = GetTime()
    if now - lastZoneFix < 3 then return end
    lastZoneFix = now
    if SetMapToCurrentZone then SetMapToCurrentZone() end
end

-- nearest open portals in chat
function P.PrintList(n)
    P.ZoneCheck()
    local px, py, continent = P.PlayerWorld()
    if not px then return say("Position unknown here (instance, or no map).") end
    local rows = {}
    for _, s in ipairs(P.Spots(continent)) do
        if s.status == "open" then
            local dN, dW = s.x - px, s.y - py
            rows[#rows + 1] = { s = s, d = math.sqrt(dN * dN + dW * dW), dir = compass(dN, dW) }
        end
    end
    table.sort(rows, function(a, b) return a.d < b.d end)
    if #rows == 0 then return say(P.state.map == continent and "No open portal on this continent right now." or "No portal list yet: /phud refresh") end
    say(#rows .. " open portal" .. (#rows == 1 and "" or "s") .. " on this continent. Nearest:")
    for i = 1, math.min(n or 5, #rows) do
        local r = rows[i]
        local z = P.Zones[r.s.zone]
        local mx = z and (z.left - r.s.y) / (z.left - z.right) * 100
        local my = z and (z.top - r.s.x) / (z.top - z.bottom) * 100
        say(string.format("  %d. %d yd %s - %s %.1f, %.1f", i, r.d, r.dir, zoneName(r.s.zone), mx or 0, my or 0))
    end
end

-- ------------------------------------------------------------------ minimap button
local function minimapButton()
    local b = CreateFrame("Button", "PortalHUDMinimapButton", Minimap)
    b:SetWidth(31); b:SetHeight(31)
    b:SetFrameStrata("MEDIUM"); b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetWidth(20); bg:SetHeight(20); bg:SetPoint("TOPLEFT", 7, -5)
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    local ic = b:CreateTexture(nil, "ARTWORK")
    ic:SetWidth(17); ic:SetHeight(17); ic:SetPoint("TOPLEFT", 7, -6)
    ic:SetTexture(ICON)
    b.icon = ic
    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetWidth(53); border:SetHeight(53); border:SetPoint("TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    local function place()
        local a = math.rad(cfg("minimapAngle"))
        b:ClearAllPoints()
        b:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * 80, math.sin(a) * 80)
    end
    b:SetScript("OnDragStart", function(self)
        if self.DragonUI_CollectorManaged then return end
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local s = Minimap:GetEffectiveScale()
            db().minimapAngle = math.deg(math.atan2(cy / s - my, cx / s - mx))
            place()
        end)
    end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    b:SetScript("OnClick", function(_, mouse)
        if IsShiftKeyDown() then P.ShowGuide()
        elseif mouse == "RightButton" then P.PrintList(5) else P.Toggle() end
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("PortalHUD")
        GameTooltip:AddLine("|cffffd100Left-click:|r show / hide the portal HUD", 1, 1, 1)
        GameTooltip:AddLine("|cffffd100Right-click:|r nearest open portals in chat", 1, 1, 1)
        GameTooltip:AddLine("|cffffd100Shift-click:|r best zones for your level", 1, 1, 1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    place()
    return b
end

-- ------------------------------------------------------------------ events
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("CHAT_MSG_ADDON")
ev:SetScript("OnEvent", function(_, event, ...)
    if event == "CHAT_MSG_ADDON" then
        P.OnAddonMessage(...)
    elseif event == "PLAYER_LOGIN" then
        db()
        makeHUD()
        P.minimap = minimapButton()
        if cfg("shown") then P.Toggle(true) end
    end
end)

-- 20 redraws a second keeps the turning smooth; an update allocates (almost) nothing now, and the
-- ticker does nothing while the radar is hidden
local acc = 0
local ticker = CreateFrame("Frame")
ticker:SetScript("OnUpdate", function(_, el)
    if not hud or not hud:IsShown() then return end
    acc = acc + el
    if acc < 0.05 then return end
    acc = 0
    P.UpdateHUD()
end)

SLASH_PORTALHUD1 = "/phud"
SLASH_PORTALHUD2 = "/portalhud"
SlashCmdList["PORTALHUD"] = function(msg)
    msg = (msg or ""):lower()
    local cmd, arg = msg:match("^(%S*)%s*(%S*)")
    if cmd == "" then P.Toggle()
    elseif cmd == "list" then P.PrintList(tonumber(arg) or 5)
    elseif cmd == "zones" or cmd == "guide" then P.ShowGuide()
    elseif cmd == "options" or cmd == "config" or cmd == "key" then P.ShowOptions()
    elseif cmd == "refresh" then P.RequestList(); say("Asked the server for this map's portal list.")
    elseif cmd == "range" and tonumber(arg) then db().range = tonumber(arg); say("Range " .. arg .. " yards.")
    elseif cmd == "size" and tonumber(arg) then db().size = tonumber(arg); say("Size " .. arg .. " px.")
    elseif cmd == "alpha" and tonumber(arg) then db().alpha = tonumber(arg); say("Opacity " .. arg .. ".")
    elseif cmd == "pins" and tonumber(arg) then db().maxOpen = math.max(1, tonumber(arg)); say("Showing the nearest " .. db().maxOpen .. " open portals.")
    elseif cmd == "closed" and tonumber(arg) then db().maxClosed = math.max(0, tonumber(arg)); say("Showing up to " .. db().maxClosed .. " closed portals in range.")
    elseif cmd == "rotate" then db().rotate = not cfg("rotate"); say(cfg("rotate") and "HUD turns with you." or "HUD is north-up.")
    else
        say("/phud - show/hide | /phud options - key binding | /phud zones - best zones for your level | /phud list [n] - nearest open portals | /phud refresh | /phud range <yards> | /phud size <px> | /phud alpha <0-1> | /phud pins <n> | /phud closed <n> | /phud rotate")
    end
end
