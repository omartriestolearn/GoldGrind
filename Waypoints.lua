-- GoldGrind: Waypoint navigation (TomTom + native WoW map pin + World Map fallback)
local _, GG = ...

local Waypoints = {}
GG.Waypoints = Waypoints

local activeTomTomUID = nil

function Waypoints:ClearActive()
    if activeTomTomUID and TomTom and TomTom.RemoveWaypoint then
        pcall(TomTom.RemoveWaypoint, TomTom, activeTomTomUID)
        activeTomTomUID = nil
    end
    if C_Map and C_Map.ClearUserWaypoint then
        pcall(C_Map.ClearUserWaypoint)
    end
end

function Waypoints:SetWaypoint(entry, openMap)
    if not entry or not entry.mob or not entry.spawn then return end

    local mob = entry.mob
    local mapID = mob.mapID
    local x, y = entry.spawn[1], entry.spawn[2]
    local zoneName = entry.zoneName or (GG.Location and GG.Location:GetZoneName(mapID)) or "Unknown"
    local gphText = GG.Theme and GG.Theme:FormatGoldPlain(entry.eval.gphCopper) or ""
    local title = string.format("%s (%s/hr)", mob.name, gphText)

    self:ClearActive()

    local usedTomTom = false
    local usedNative = false

    -- 1. Try TomTom if installed
    if TomTom and type(TomTom.AddWaypoint) == "function" then
        local ok, uid = pcall(TomTom.AddWaypoint, TomTom, mapID, x / 100, y / 100, {
            title = title,
            persistent = false,
            minimap = true,
            world = true,
            crazy = true,
            from = "GoldGrind",
        })
        if ok and uid then
            activeTomTomUID = uid
            usedTomTom = true
        end
    end

    -- 2. Try native WoW map pin if supported on this client/map
    if not usedTomTom and C_Map and C_Map.CanSetUserWaypointOnMap and UiMapPoint then
        local okCan, canSet = pcall(C_Map.CanSetUserWaypointOnMap, mapID)
        if okCan and canSet then
            local okSet = pcall(function()
                local point = UiMapPoint.CreateFromCoordinates(mapID, x / 100, y / 100)
                C_Map.SetUserWaypoint(point)
                if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
                    C_SuperTrack.SetSuperTrackedUserWaypoint(true)
                end
            end)
            if okSet then
                usedNative = true
            end
        end
    end

    -- 3. Optionally open World Map to the target zone (or automatically if neither TomTom nor native pins worked)
    if openMap or (not usedTomTom and not usedNative) then
        if WorldMapFrame and WorldMapFrame.SetMapID then
            if not WorldMapFrame:IsShown() then
                ToggleWorldMap()
            end
            pcall(WorldMapFrame.SetMapID, WorldMapFrame, mapID)
        end
    end

    local methodTag = usedTomTom and "TomTom" or (usedNative and "Map Pin" or "Map")
    GG:Print(string.format(
        "Waypoint (%s): |cFFE8B949%s|r in %s (%.1f, %.1f)%s",
        methodTag,
        mob.name,
        zoneName,
        x, y,
        mob.subzone and (" — " .. mob.subzone) or ""
    ))
end
