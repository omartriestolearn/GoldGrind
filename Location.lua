-- GoldGrind: Map position, straight-line distance, and mob ranking.
local _, GG = ...

local Location = {}
GG.Location = Location

local spawnWorldPositions = {}

local function WorldPosition(mapID, position)
    if not C_Map.GetWorldPosFromMapPos then return end
    local continent, worldPos = C_Map.GetWorldPosFromMapPos(mapID, position)
    if GG.IsSecret(continent) or GG.IsSecret(worldPos) or not continent or not worldPos then return end
    local x, y = worldPos:GetXY()
    if GG.IsSecret(x) or GG.IsSecret(y) then return end
    return continent, x, y
end

function Location:UpdatePlayerPosition()
    self.playerMapID, self.playerZoneID = nil, nil
    self.playerX, self.playerY = nil, nil
    self.playerContinent, self.playerWorldX, self.playerWorldY = nil, nil, nil
    if not (C_Map and C_Map.GetBestMapForUnit) then return end

    local mapID = C_Map.GetBestMapForUnit("player")
    if GG.IsSecret(mapID) or not mapID then return end
    self.playerMapID = mapID

    local id = mapID
    for _ = 1, 8 do
        if GG.Zones[id] then
            self.playerZoneID = id
            break
        end
        local info = C_Map.GetMapInfo and C_Map.GetMapInfo(id)
        id = info and info.parentMapID
        if not id or id == 0 then break end
    end

    local pos = C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(mapID, "player")
    if GG.IsSecret(pos) or not pos then return end
    local x, y = pos:GetXY()
    if GG.IsSecret(x) or GG.IsSecret(y) or not x or not y then return end
    self.playerX, self.playerY = x * 100, y * 100
    self.playerContinent, self.playerWorldX, self.playerWorldY = WorldPosition(mapID, pos)
end

function Location:GetPlayerCoords()
    return self.playerMapID, self.playerX, self.playerY
end

function Location:GetZoneName(mapID)
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    local zone = GG.Zones[mapID]
    return (info and info.name) or (zone and zone.name) or "Unknown zone"
end

function Location:GetDistanceYards(mapID, spawn)
    if not self.playerX then return end

    if self.playerWorldX and CreateVector2D then
        local target = spawnWorldPositions[spawn]
        if not target then
            local continent, x, y = WorldPosition(mapID, CreateVector2D(spawn[1] / 100, spawn[2] / 100))
            if continent and x and y then
                target = { continent = continent, x = x, y = y }
                spawnWorldPositions[spawn] = target
            end
        end
        if target then
            if target.continent ~= self.playerContinent then return nil, true end
            local dx, dy = target.x - self.playerWorldX, target.y - self.playerWorldY
            return math.sqrt(dx * dx + dy * dy)
        end
    end

    if mapID == self.playerMapID and C_Map.GetMapWorldSize then
        local width, height = C_Map.GetMapWorldSize(mapID)
        if width and height and width > 0 and height > 0 then
            local dx = (spawn[1] - self.playerX) * width / 100
            local dy = (spawn[2] - self.playerY) * height / 100
            return math.sqrt(dx * dx + dy * dy)
        end
    end
end

function Location:GetNearestSpawn(mob)
    local bestSpawn, bestDistance, crossContinent
    for _, spawn in ipairs(mob.spawns or {}) do
        local distance, differentContinent = self:GetDistanceYards(mob.mapID, spawn)
        if not bestSpawn or (distance and (not bestDistance or distance < bestDistance)) then
            bestSpawn, bestDistance, crossContinent = spawn, distance, differentContinent
        end
    end
    return bestSpawn, bestDistance, crossContinent
end

local function FormatDistance(distance, crossContinent)
    if distance then
        if distance < 1760 then return string.format("%d yd", math.floor(distance + 0.5)) end
        return string.format("%.1f mi", distance / 1760)
    end
    return crossContinent and "Overseas" or "—"
end

function Location:GetRankedMobs(minLevel, maxLevel, kph, isLive)
    local results = {}
    local playerZone = GG.Zones[self.playerZoneID]
    local nearby = GG.db.sortMode == "nearby"

    for _, mob in ipairs(GG.Mobs) do
        local low = math.max(mob.minLevel, minLevel)
        local high = math.min(mob.maxLevel, maxLevel)
        if low <= high then
            local eval = GG.Pricing:EvaluateMob(mob, kph, isLive)
            local spawn, distance, crossContinent = self:GetNearestSpawn(mob)
            local sameZone = mob.mapID == self.playerZoneID or mob.mapID == self.playerMapID
            local targetZone = GG.Zones[mob.mapID]
            crossContinent = crossContinent or (playerZone and targetZone and playerZone.continent ~= targetZone.continent)

            -- Local farms first, then reachable farms, then known overseas farms.
            -- Within a group, discount the hourly estimate by straight-line distance.
            local group = sameZone and 1 or (crossContinent and 3 or 2)
            results[#results + 1] = {
                mob = mob,
                eval = eval,
                zoneName = self:GetZoneName(mob.mapID),
                spawn = spawn,
                distYards = distance,
                sameZone = sameZone,
                distText = FormatDistance(distance, crossContinent),
                nearbyGroup = group,
                nearbyScore = eval.gphCopper / (1 + (distance or 0) / 3000),
                levelText = low == high and ("Lv " .. low) or string.format("Lv %d-%d", low, high),
            }
        end
    end

    table.sort(results, function(a, b)
        if nearby then
            if a.nearbyGroup ~= b.nearbyGroup then return a.nearbyGroup < b.nearbyGroup end
            if (a.distYards ~= nil) ~= (b.distYards ~= nil) then return a.distYards ~= nil end
            if a.nearbyScore ~= b.nearbyScore then return a.nearbyScore > b.nearbyScore end
        end
        if a.eval.gphCopper ~= b.eval.gphCopper then return a.eval.gphCopper > b.eval.gphCopper end
        if a.distYards ~= b.distYards then
            return (a.distYards or math.huge) < (b.distYards or math.huge)
        end
        return a.mob.id < b.mob.id
    end)
    return results
end
