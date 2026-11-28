-- GoldGrind: Real-time TradeSkillMaster pricing, vendor fallback, and GPH/KPH engine
local _, GG = ...

local Pricing = {}
GG.Pricing = Pricing

local priceCache = {}
local killTimestamps = {}
local LIVE_KPH_WINDOW = 900 -- 15-minute rolling window (seconds)
local MIN_KILLS_FOR_LIVE = 3

function Pricing:Init()
    wipe(priceCache)
    wipe(killTimestamps)
end

function Pricing:InvalidatePriceCache()
    wipe(priceCache)
end

function Pricing:IsTSMAvailable()
    return type(TSM_API) == "table" and type(TSM_API.GetCustomPriceValue) == "function"
end

function Pricing:ValidatePriceSource(sourceStr)
    if not sourceStr or strtrim(sourceStr) == "" then
        return false, "Price source cannot be empty."
    end
    if self:IsTSMAvailable() and type(TSM_API.IsCustomPriceValid) == "function" then
        local valid, err = TSM_API.IsCustomPriceValid(sourceStr)
        return valid, err
    end
    -- Allow saving when TSM isn't loaded so user can pre-configure
    return true
end

-- Returns: unitCopper, sourceTag ("TSM" | "Vendor" | "None")
function Pricing:GetItemValue(dropEntry)
    local itemID = dropEntry.id
    if not itemID then return 0, "None" end

    local priceSource = (GG.db and GG.db.priceSource) or "DBMarket"
    local cacheKey = itemID .. ":" .. priceSource .. ":" .. (dropEntry.bop and "1" or "0")
    local cached = priceCache[cacheKey]
    if cached then
        return cached.value, cached.tag
    end

    -- Inspect client item cache for bindType and vendor sell price
    local _, _, _, _, _, _, _, _, _, _, sellPrice, _, _, bindType = GG.GetItemInfo(itemID)
    local isBoP = dropEntry.bop or (bindType == 1) or (bindType == 4) -- 1 = BoP, 4 = Quest
    local vendorCopper = (sellPrice and sellPrice > 0) and sellPrice or (dropEntry.vendor or 0)

    local value = 0
    local tag = "None"

    if isBoP then
        value = vendorCopper
        tag = vendorCopper > 0 and "Vendor" or "None"
    else
        -- Try TSM live pricing first
        if self:IsTSMAvailable() then
            local ok, tsmVal = pcall(TSM_API.GetCustomPriceValue, priceSource, "i:" .. tostring(itemID))
            if ok and type(tsmVal) == "number" and tsmVal > 0 then
                value = tsmVal
                tag = "TSM"
            end
        end

        -- Fallback to vendor price if TSM returned nil or 0
        if value <= 0 and vendorCopper > 0 then
            value = vendorCopper
            tag = "Vendor"
        end
    end

    priceCache[cacheKey] = { value = value, tag = tag }
    return value, tag
end

-- Track player/pet kills for optional Live KPH calculation
function Pricing:OnCombatLogEvent()
    if not GG.db or not GG.db.useLiveKPH then return end
    if not CombatLogGetCurrentEventInfo then return end

    local _, subEvent, _, sourceGUID, _, sourceFlags = CombatLogGetCurrentEventInfo()
    if subEvent ~= "PARTY_KILL" then return end

    local isMine = (sourceGUID == UnitGUID("player"))
        or (sourceFlags and COMBATLOG_OBJECT_AFFILIATION_MINE and bit.band(sourceFlags, COMBATLOG_OBJECT_AFFILIATION_MINE) > 0)

    if isMine then
        local now = GetTime()
        table.insert(killTimestamps, now)
        self:PruneKillTimestamps(now)
    end
end

function Pricing:PruneKillTimestamps(now)
    local cutoff = (now or GetTime()) - LIVE_KPH_WINDOW
    local writeIdx = 1
    for i = 1, #killTimestamps do
        if killTimestamps[i] >= cutoff then
            killTimestamps[writeIdx] = killTimestamps[i]
            writeIdx = writeIdx + 1
        end
    end
    for i = writeIdx, #killTimestamps do
        killTimestamps[i] = nil
    end
end

function Pricing:ResetLiveKPH()
    wipe(killTimestamps)
end

-- Returns effective KPH and whether live tracking is actively driving it
function Pricing:GetEffectiveKPH()
    local manualKPH = (GG.db and GG.db.kph) or 60
    if not (GG.db and GG.db.useLiveKPH) then
        return manualKPH, false
    end

    local now = GetTime()
    self:PruneKillTimestamps(now)
    local count = #killTimestamps
    if count < MIN_KILLS_FOR_LIVE then
        return manualKPH, false
    end

    local elapsed = math.max(now - killTimestamps[1], 60) -- At least 1 min denominator to prevent spikes
    local liveKPH = math.floor((count / elapsed) * 3600 + 0.5)
    return math.max(liveKPH, 1), true
end

-- Evaluate a single mob entry and return expected copper/kill, GPH, and sorted drop breakdown
function Pricing:EvaluateMob(mob)
    local minDropRate = (GG.db and GG.db.minDropRate) or 0.005
    local rawCopper = mob.rawCopper or 0
    local lootCopper = 0
    local breakdown = {}

    if mob.drops then
        for i = 1, #mob.drops do
            local drop = mob.drops[i]
            local rate = drop.rate or 0
            if rate >= minDropRate then
                local unitValue, tag = self:GetItemValue(drop)
                local expected = unitValue * rate
                lootCopper = lootCopper + expected
                if expected > 0 then
                    table.insert(breakdown, {
                        id = drop.id,
                        name = drop.name,
                        rate = rate,
                        unitValue = unitValue,
                        expected = expected,
                        tag = tag,
                        bop = drop.bop,
                    })
                end
            end
        end
    end

    table.sort(breakdown, function(a, b)
        return a.expected > b.expected
    end)

    local copperPerKill = rawCopper + lootCopper
    local kph, isLive = self:GetEffectiveKPH()
    local gphCopper = copperPerKill * kph

    return {
        copperPerKill = copperPerKill,
        rawCopper = rawCopper,
        lootCopper = lootCopper,
        gphCopper = gphCopper,
        kph = kph,
        isLiveKPH = isLive,
        breakdown = breakdown,
    }
end
