-- GoldGrind: Player position tracking, yard-distance math, level filtering, and mob ranking
local _, GG = ...

local Location = {}
GG.Location = Location

Location.playerMapID = nil
Location.playerX = nil      -- 0..100
Location.playerY = nil      -- 0..100
Location.playerContinent = nil
Location.playerWorldX = nil
Location.playerWorldY = nil

function Location:Init()
    self:UpdatePlayerPosition()
end

function Location:UpdatePlayerPosition()
    if not C_Map or not C_Map.GetBestMapForUnit then return end

    local mapID = C_Map.GetBestMapForUnit("player")
    self.playerMapID = mapID

    if not mapID then
        self.playerX, self.playerY = nil, nil
        self.playerContinent, self.playerWorldX, self.playerWorldY = nil, nil, nil
        return
    end

    local pos = C_Map.GetPlayerMapPosition(mapID, "player")
    if pos then
        local nx, ny = pos:GetXY()
        self.playerX = nx * 100
        self.playerY = ny * 100

        if C_Map.GetWorldPosFromMapPos then
            local continentID, worldPos = C_Map.GetWorldPosFromMapPos(mapID, pos)
            if continentID and worldPos then
                self.playerContinent = continentID
                self.playerWorldX, self.playerWorldY = worldPos:GetXY()
                return
            end
        end
    end

    self.playerX, self.playerY = nil, nil
    self.playerContinent, self.playerWorldX, self.playerWorldY = nil, nil, nil
end

function Location:GetPlayerCoords()
    return self.playerMapID, self.playerX, self.playerY
end

function Location:GetZoneName(mapID)
    if GG.Zones and GG.Zones[mapID] then
        return GG.Zones[mapID].name
    end
    if C_Map and C_Map.GetMapInfo then
        local info = C_Map.GetMapInfo(mapID)
        if info and info.name then
            return info.name
        end
    end
    return "Unknown Zone"
end

-- Compute distance in yards from player to a specific map coordinate (returns nil if other continent or unavailable)
function Location:GetDistanceYards(targetMapID, targetX, targetY)
    if not self.playerMapID or not self.playerWorldX or not self.playerWorldY then
        return nil, false
    end

    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then
        -- Fallback: approximate normalized distance within same zone
        if targetMapID == self.playerMapID and self.playerX and self.playerY then
            local dx = (targetX - self.playerX) * 30
            local dy = (targetY - self.playerY) * 20
            return math.sqrt(dx * dx + dy * dy), true
        end
        return nil, false
    end

    local vec = CreateVector2D(targetX / 100, targetY / 100)
    local continentID, worldPos = C_Map.GetWorldPosFromMapPos(targetMapID, vec)
    if not continentID or not worldPos then
        return nil, false
    end

    local sameContinent = (continentID == self.playerContinent)
    if not sameContinent then
        return nil, false
    end

    local wx, wy = worldPos:GetXY()
    local dx = wx - self.playerWorldX
    local dy = wy - self.playerWorldY
    return math.sqrt(dx * dx + dy * dy), true
end

-- Find the nearest spawn coordinate for a mob
function Location:GetNearestSpawn(mob)
    if not mob.spawns or #mob.spawns == 0 then
        return nil, nil, false
    end

    local bestSpawn = mob.spawns[1]
    local bestDist, bestSameCont = self:GetDistanceYards(mob.mapID, bestSpawn[1], bestSpawn[2])

    for i = 2, #mob.spawns do
        local sp = mob.spawns[i]
        local dist, sameCont = self:GetDistanceYards(mob.mapID, sp[1], sp[2])
        if dist and (not bestDist or dist < bestDist) then
            bestSpawn = sp
            bestDist = dist
            bestSameCont = sameCont
        end
    end

    return bestSpawn, bestDist, bestSameCont
end

-- Format distance nicely for the UI
function Location:FormatDistance(distYards, sameZone, sameContinent, targetMapID)
    if distYards then
        if distYards < 1000 then
            return string.format("%d yd", math.floor(distYards + 0.5))
        else
            return string.format("%.1f km", distYards / 1000)
        end
    end

    if not self.playerMapID then
        return "—"
    end

    if not sameContinent then
        local zoneInfo = GG.Zones and GG.Zones[targetMapID]
        if zoneInfo and zoneInfo.continent then
            return zoneInfo.continent
        end
        return "Other Cont."
    end

    return sameZone and "Here" or "—"
end

-- Check if a mob matches the player's target level band (playerLevel - 4 to playerLevel)
function Location:IsMobInLevelRange(mob, playerLevel)
    local below = (GG.db and GG.db.levelDeltaBelow) or 4
    local above = (GG.db and GG.db.levelDeltaAbove) or 0
    local targetMin = math.max(1, playerLevel - below)
    local targetMax = playerLevel + above

    -- Mob overlaps [targetMin, targetMax]
    return mob.maxLevel >= targetMin and mob.minLevel <= targetMax
end

-- Build the ranked list of mobs for the current player level, position, and sort mode
function Location:GetRankedMobs()
    local results = {}
    if not GG.Mobs or not GG.Pricing then return results end

    local playerLevel = GG._overrideLevel or GG:GetPlayerLevel()
    local sortMode = (GG.db and GG.db.sortMode) or "nearby"

    for i = 1, #GG.Mobs do
        local mob = GG.Mobs[i]
        if self:IsMobInLevelRange(mob, playerLevel) then
            local eval = GG.Pricing:EvaluateMob(mob)
            local spawn, distYards, sameContinent = self:GetNearestSpawn(mob)
            local sameZone = (self.playerMapID ~= nil and mob.mapID == self.playerMapID)
            local zoneName = self:GetZoneName(mob.mapID)

            -- Compute composite score for "nearby" mode:
            -- Strongly favor same zone, then decay GPH gently with travel distance on same continent
            local nearbyScore = eval.gphCopper
            if sameZone then
                nearbyScore = nearbyScore * 2.5
            elseif sameContinent and distYards then
                -- Distance penalty: ~50% weight at 3000 yards
                local factor = 1 / (1 + (distYards / 3000))
                nearbyScore = nearbyScore * factor
            else
                -- Different continent: keep visible at bottom of Nearby list
                nearbyScore = nearbyScore * 0.15
            end

            table.insert(results, {
                mob = mob,
                eval = eval,
                zoneName = zoneName,
                spawn = spawn,
                distYards = distYards,
                sameZone = sameZone,
                sameContinent = sameContinent,
                distText = self:FormatDistance(distYards, sameZone, sameContinent, mob.mapID),
                nearbyScore = nearbyScore,
            })
        end
    end

    if sortMode == "nearby" then
        table.sort(results, function(a, b)
            if a.nearbyScore ~= b.nearbyScore then
                return a.nearbyScore > b.nearbyScore
            end
            return a.eval.gphCopper > b.eval.gphCopper
        end)
    else
        -- "global": pure highest GPH
        table.sort(results, function(a, b)
            if a.eval.gphCopper ~= b.eval.gphCopper then
                return a.eval.gphCopper > b.eval.gphCopper
            end
            return (a.distYards or 999999) < (b.distYards or 999999)
        end)
    end

    return results
end
