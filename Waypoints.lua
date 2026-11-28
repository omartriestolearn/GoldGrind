-- GoldGrind: Farm navigation with TomTom, native pins, or the world map.
local _, GG = ...

local Waypoints = {}
GG.Waypoints = Waypoints

local activeTomTomPins = {}

local function ReplaceTomTomPins(replacement)
    if TomTom and TomTom.RemoveWaypoint then
        for uid in pairs(activeTomTomPins) do
            if not replacement[uid] then pcall(TomTom.RemoveWaypoint, TomTom, uid) end
        end
    end
    activeTomTomPins = replacement
end

local function OpenMap(mapID)
    if not (WorldMapFrame and WorldMapFrame.SetMapID and ToggleWorldMap) then return false end
    return pcall(function()
        if not WorldMapFrame:IsShown() then ToggleWorldMap() end
        WorldMapFrame:SetMapID(mapID)
    end)
end

local function AddTomTomPin(mapID, spawn, title, primary)
    if not (TomTom and type(TomTom.AddWaypoint) == "function") then return end
    local ok, uid = pcall(TomTom.AddWaypoint, TomTom, mapID, spawn[1] / 100, spawn[2] / 100, {
        title = title,
        persistent = false,
        minimap = primary,
        world = true,
        crazy = primary,
        from = "GoldGrind",
    })
    if ok then return uid end
end

local function SetNativePin(mapID, spawn)
    if not (C_Map and C_Map.CanSetUserWaypointOnMap and C_Map.SetUserWaypoint
        and UiMapPoint and UiMapPoint.CreateFromCoordinates) then return false end

    local ok, canSet = pcall(C_Map.CanSetUserWaypointOnMap, mapID)
    if not ok or not canSet then return false end

    local success = pcall(function()
        C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(mapID, spawn[1] / 100, spawn[2] / 100))
    end)
    if success and C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
        pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
    end
    return success
end

function Waypoints:SetWaypoint(entry, openMap, clusters)
    if not entry or not entry.spawn then return end

    local mob, spawn = entry.mob, entry.spawn
    local location = string.format("%s in %s (%.1f, %.1f)", mob.name, entry.zoneName, spawn[1], spawn[2])

    if openMap then
        OpenMap(mob.mapID)
        GG:Print(location)
        return
    end

    local pins = {}
    if clusters and TomTom and TomTom.AddWaypoint then
        for index, cluster in ipairs(mob.spawns) do
            if cluster ~= spawn then
                local uid = AddTomTomPin(mob.mapID, cluster, mob.name .. " (spawn " .. index .. ")", false)
                if uid then pins[uid] = true end
            end
        end
    end

    local primary = AddTomTomPin(mob.mapID, spawn, mob.name .. " (GoldGrind)", true)
    if primary then pins[primary] = true end
    if next(pins) then
        ReplaceTomTomPins(pins)
        if primary and TomTom.SetCrazyArrow then pcall(TomTom.SetCrazyArrow, TomTom, primary, 10, mob.name) end
        if clusters then OpenMap(mob.mapID) end
        GG:Print("TomTom · " .. location)
    elseif SetNativePin(mob.mapID, spawn) then
        ReplaceTomTomPins({})
        if clusters then OpenMap(mob.mapID) end
        GG:Print("Map pin · " .. location)
    else
        OpenMap(mob.mapID)
        GG:Print(location)
    end
end
