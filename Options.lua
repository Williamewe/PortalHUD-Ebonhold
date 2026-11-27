-- PortalHUD options: Interface > AddOns > PortalHUD. Holds the key binding for showing and
-- hiding the radar. The same binding also shows up in the game's Key Bindings menu (Bindings.xml).

local P = PortalHUD
local BINDING = "PORTALHUD_TOGGLE"

BINDING_HEADER_PORTALHUD = "PortalHUD"
BINDING_NAME_PORTALHUD_TOGGLE = "Show / hide the portal radar"

local function say(m) DEFAULT_CHAT_FRAME:AddMessage("|cff9b59ff[PortalHUD]|r " .. m) end

-- keys that only make sense together with another key
local MODIFIER_ONLY = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true, UNKNOWN = true }

local function currentKey()
    local key = GetBindingKey(BINDING)
    return key
end

local function saveBindings()
    SaveBindings(GetCurrentBindingSet())
end

local function clearBinding()
    local k1, k2 = GetBindingKey(BINDING)
    if k1 then SetBinding(k1) end
    if k2 then SetBinding(k2) end
end

local panel = CreateFrame("Frame", "PortalHUDOptionsPanel", InterfaceOptionsFramePanelContainer)
panel.name = "PortalHUD"
panel:Hide()

local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", 16, -16)
title:SetText("PortalHUD")

local sub = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
sub:SetWidth(560); sub:SetJustifyH("LEFT")
sub:SetText("Radar for Project Ebonhold's Demonic Portals. Type /phud help for all chat commands.")

local label = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
label:SetPoint("TOPLEFT", sub, "BOTTOMLEFT", 0, -24)
label:SetText("Show / hide the radar:")

local btn = CreateFrame("Button", "PortalHUDKeybindButton", panel, "UIPanelButtonTemplate")
btn:SetWidth(180); btn:SetHeight(24)
btn:SetPoint("LEFT", label, "RIGHT", 12, 0)
btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")

local hint = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
hint:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -12)
hint:SetWidth(560); hint:SetJustifyH("LEFT")

local waiting = false

local function refresh()
    if waiting then
        btn:SetText("|cffffd100Press a key...|r")
        hint:SetText("Press the key (with Shift, Ctrl or Alt if you like). Escape cancels.")
    else
        local key = currentKey()
        btn:SetText(key and GetBindingText(key, "KEY_") or "|cff888888Not bound|r")
        hint:SetText("Left-click the button, then press a key. Right-click clears it. You can also set it under Key Bindings > PortalHUD.")
    end
end

local function stopWaiting()
    waiting = false
    btn:EnableKeyboard(false)
    refresh()
end

btn:SetScript("OnClick", function(self, mouse)
    if InCombatLockdown() then say("Key bindings can't be changed in combat."); return end
    if mouse == "RightButton" then
        clearBinding(); saveBindings()
        stopWaiting()
        say("Radar key binding cleared.")
        return
    end
    waiting = not waiting
    self:EnableKeyboard(waiting)
    refresh()
end)

btn:SetScript("OnKeyDown", function(self, key)
    if not waiting then return end
    if key == "ESCAPE" then stopWaiting(); return end
    if MODIFIER_ONLY[key] then return end
    if InCombatLockdown() then say("Key bindings can't be changed in combat."); stopWaiting(); return end
    local combo = key
    if IsShiftKeyDown() then combo = "SHIFT-" .. combo end
    if IsControlKeyDown() then combo = "CTRL-" .. combo end
    if IsAltKeyDown() then combo = "ALT-" .. combo end
    local old = GetBindingAction(combo)
    clearBinding()
    if SetBinding(combo, BINDING) then
        saveBindings()
        local text = GetBindingText(combo, "KEY_")
        if old and old ~= "" and old ~= BINDING then
            say(text .. " now shows / hides the radar (it was bound to " .. (_G["BINDING_NAME_" .. old] or old) .. ").")
        else
            say(text .. " now shows / hides the radar.")
        end
    else
        say("Couldn't bind " .. combo .. ".")
    end
    stopWaiting()
end)

panel:SetScript("OnShow", refresh)
panel:SetScript("OnHide", function() if waiting then stopWaiting() end end)

InterfaceOptions_AddCategory(panel)

function P.ShowOptions()
    -- the first call on 3.3.5 sometimes only opens the frame, so call twice
    InterfaceOptionsFrame_OpenToCategory(panel)
    InterfaceOptionsFrame_OpenToCategory(panel)
end
