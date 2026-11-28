-- GoldGrind: Core namespace, SavedVariables, event dispatch, and slash commands
local ADDON_NAME, GG = ...
_G.GoldGrind = GG

GG.VERSION = "1.0.0"

-- Compatibility wrapper for Classic Era / WoW Forever item info API
GG.GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
GG.GetItemIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon

GG.DEFAULTS = {
    priceSource = "DBMarket",
    kph = 60,
    useLiveKPH = false,
    minDropRate = 0.005,       -- 0.5% minimum drop rate to exclude lottery outliers
    sortMode = "nearby",       -- "nearby" | "global"
    compactMode = false,       -- false = expanded view, true = compact HUD (top 5)
    collapsed = false,
    shown = true,
    levelDeltaBelow = 4,       -- Recommend mobs from (playerLevel - 4) to playerLevel
    levelDeltaAbove = 0,
    window = {
        point = "CENTER",
        relativePoint = "CENTER",
        x = 0,
        y = 0,
        width = 360,
        height = 420,
    },
    minimap = {
        hide = false,
        angle = 220,
    },
}

-- Deep copy helper for defaults
local function CopyDefaults(src, dst)
    if type(dst) ~= "table" then
        dst = {}
    end
    for k, v in pairs(src) do
        if type(v) == "table" then
            dst[k] = CopyDefaults(v, dst[k])
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
    return dst
end

function GG:Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cFFE8B949[GoldGrind]|r " .. tostring(msg))
end

function GG:GetPlayerLevel()
    local lvl = UnitLevel("player")
    return (lvl and lvl > 0) and lvl or 1
end

-- Simple internal callback registry
GG._callbacks = {}

function GG:RegisterCallback(event, fn)
    if not self._callbacks[event] then
        self._callbacks[event] = {}
    end
    table.insert(self._callbacks[event], fn)
end

function GG:FireCallback(event, ...)
    local list = self._callbacks[event]
    if not list then return end
    for i = 1, #list do
        list[i](self, ...)
    end
end

-- Throttled full recalculation & UI refresh
local pendingRefresh = false
function GG:RequestRefresh(delay)
    if pendingRefresh then return end
    pendingRefresh = true
    C_Timer.After(delay or 0.2, function()
        pendingRefresh = false
        if self.Pricing then
            self.Pricing:InvalidatePriceCache()
        end
        self:FireCallback("DATA_UPDATED")
    end)
end

-- Event driver frame
local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("PLAYER_LEVEL_UP")
eventFrame:RegisterEvent("ZONE_CHANGED")
eventFrame:RegisterEvent("ZONE_CHANGED_INDOORS")
eventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
eventFrame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
eventFrame:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")

local itemInfoQueued = false

eventFrame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        local name = ...
        if name ~= ADDON_NAME then return end

        GoldGrindDB = CopyDefaults(GG.DEFAULTS, GoldGrindDB)
        GG.db = GoldGrindDB

        if GG.Pricing and GG.Pricing.Init then GG.Pricing:Init() end
        if GG.Location and GG.Location.Init then GG.Location:Init() end
        if GG.UI and GG.UI.Init then GG.UI:Init() end
        if GG.MinimapButton and GG.MinimapButton.Init then GG.MinimapButton:Init() end

        -- Periodic position & price refresh ticker (lightweight, every 5s when visible)
        GG._ticker = C_Timer.NewTicker(5, function()
            if GG.db and GG.db.shown and not GG.db.collapsed then
                if GG.Location then GG.Location:UpdatePlayerPosition() end
                GG:FireCallback("DATA_UPDATED")
            end
        end)

        GG:Print("v" .. GG.VERSION .. " loaded. Type |cFFE8B949/gg|r to toggle.")

    elseif event == "PLAYER_ENTERING_WORLD" then
        if GG.Location then GG.Location:UpdatePlayerPosition() end
        GG:RequestRefresh(0.5)

    elseif event == "PLAYER_LEVEL_UP" then
        local newLevel = ...
        GG._overrideLevel = newLevel
        C_Timer.After(0.5, function()
            GG._overrideLevel = nil
            GG:RequestRefresh(0.1)
        end)
        GG:RequestRefresh(0.1)

    elseif event == "ZONE_CHANGED" or event == "ZONE_CHANGED_INDOORS" or event == "ZONE_CHANGED_NEW_AREA" then
        if GG.Location then GG.Location:UpdatePlayerPosition() end
        GG:FireCallback("DATA_UPDATED")

    elseif event == "GET_ITEM_INFO_RECEIVED" then
        local itemID, success = ...
        if success and not itemInfoQueued then
            itemInfoQueued = true
            C_Timer.After(0.8, function()
                itemInfoQueued = false
                GG:RequestRefresh(0.1)
            end)
        end

    elseif event == "COMBAT_LOG_EVENT_UNFILTERED" then
        if GG.Pricing and GG.Pricing.OnCombatLogEvent then
            GG.Pricing:OnCombatLogEvent()
        end
    end
end)

-- Slash commands
SLASH_GOLDGRIND1 = "/gg"
SLASH_GOLDGRIND2 = "/goldgrind"

SlashCmdList["GOLDGRIND"] = function(msg)
    local cmd, arg = strsplit(" ", strtrim(msg or ""), 2)
    cmd = strlower(cmd or "")

    if cmd == "" or cmd == "toggle" then
        if GG.UI then GG.UI:Toggle() end
    elseif cmd == "show" then
        if GG.UI then GG.UI:Show() end
    elseif cmd == "hide" then
        if GG.UI then GG.UI:Hide() end
    elseif cmd == "config" or cmd == "settings" then
        if GG.UI then
            GG.UI:Show()
            if GG.SettingsPanel then GG.SettingsPanel:Toggle() end
        end
    elseif cmd == "compact" then
        GG.db.compactMode = not GG.db.compactMode
        if GG.UI then GG.UI:ApplyLayoutMode() end
    elseif cmd == "nearby" then
        GG.db.sortMode = "nearby"
        GG:FireCallback("DATA_UPDATED")
    elseif cmd == "global" then
        GG.db.sortMode = "global"
        GG:FireCallback("DATA_UPDATED")
    elseif cmd == "reset" then
        GG.db.window = CopyDefaults(GG.DEFAULTS.window, {})
        GG.db.collapsed = false
        GG.db.compactMode = false
        if GG.UI then GG.UI:ResetPosition() end
        GG:Print("Window position and size reset.")
    elseif cmd == "debug" then
        local tsmStatus = (GG.Pricing and GG.Pricing:IsTSMAvailable()) and "|cFF4ADE80Connected|r" or "|cFFF87171Not Found (Vendor Fallback)|r"
        local tomtomStatus = (TomTom and TomTom.AddWaypoint) and "|cFF4ADE80Connected|r" or "|cFFFBBF24Not Found (Native/Map Fallback)|r"
        local mapID, x, y = GG.Location and GG.Location:GetPlayerCoords()
        GG:Print(string.format("Level: %d | TSM: %s | TomTom: %s", GG:GetPlayerLevel(), tsmStatus, tomtomStatus))
        GG:Print(string.format("MapID: %s | Coords: %s, %s | Mobs in DB: %d",
            tostring(mapID or "N/A"),
            x and string.format("%.1f", x) or "?",
            y and string.format("%.1f", y) or "?",
            GG.Mobs and #GG.Mobs or 0
        ))
    else
        GG:Print("Commands: |cFFE8B949/gg|r (toggle), |cFFE8B949/gg show|r, |cFFE8B949/gg hide|r, |cFFE8B949/gg compact|r, |cFFE8B949/gg nearby|r, |cFFE8B949/gg global|r, |cFFE8B949/gg config|r, |cFFE8B949/gg reset|r, |cFFE8B949/gg debug|r")
    end
end
