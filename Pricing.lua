-- GoldGrind: Item pricing, expected loot value, and kills-per-hour tracking.
local _, GG = ...

local Pricing = {}
GG.Pricing = Pricing

local PRICE_TTL = 30
local LIVE_KPH_WINDOW = 900
local MIN_KILLS_FOR_LIVE = 3
local MIN_SAMPLE_SECONDS = 60

local priceCache = {}
local pendingItems = {}
local killTimestamps = {}
local sampleStart

function Pricing:Init()
    wipe(pendingItems)
    self:InvalidatePriceCache()
    self:ResetLiveKPH()
end

function Pricing:InvalidatePriceCache()
    wipe(priceCache)
    self.refreshPricesAt = GetTime() + PRICE_TTL
end

function Pricing:OnItemInfoReceived(itemID)
    if not pendingItems[itemID] then return false end
    pendingItems[itemID] = nil
    priceCache[itemID] = nil
    return true
end

function Pricing:IsTSMAvailable()
    return type(TSM_API) == "table" and type(TSM_API.GetCustomPriceValue) == "function"
end

function Pricing:ValidatePriceSource(source)
    if not source or strtrim(source) == "" then
        return false, "Enter a price source."
    end
    if self:IsTSMAvailable() and type(TSM_API.IsCustomPriceValid) == "function" then
        local ok, valid, err = pcall(TSM_API.IsCustomPriceValid, source)
        if not ok then return false, "TSM could not validate this source." end
        return valid, err
    end
    return true
end

function Pricing:GetItemValue(drop)
    if not self.refreshPricesAt or GetTime() >= self.refreshPricesAt then
        self:InvalidatePriceCache()
    end

    local itemCache = priceCache[drop.id]
    if not itemCache then
        itemCache = {}
        priceCache[drop.id] = itemCache
    end
    local cached = itemCache[drop]
    if cached then return cached end

    -- Wait for bind info before using auction prices. A cold cache can otherwise
    -- briefly value a soulbound item at the auction house.
    local name, _, _, _, _, _, _, _, _, _, sellPrice, _, _, bindType
    if GG.GetItemInfo then
        name, _, _, _, _, _, _, _, _, _, sellPrice, _, _, bindType = GG.GetItemInfo(drop.id)
    end
    local awaitingItem = GG.GetItemInfo and not GG.IsSecret(name) and not name
    if awaitingItem then pendingItems[drop.id] = true end

    local knowsBinding = not GG.IsSecret(bindType) and type(bindType) == "number"
    local isBound = drop.bop or (knowsBinding and (bindType == 1 or bindType == 4))
    local vendor = not GG.IsSecret(sellPrice) and type(sellPrice) == "number" and sellPrice or (drop.vendor or 0)
    local result = {
        value = vendor,
        vendor = vendor,
        tag = vendor > 0 and "Vendor" or "None",
        pending = awaitingItem,
    }

    if not isBound and knowsBinding and self:IsTSMAvailable() then
        local ok, value = pcall(TSM_API.GetCustomPriceValue, GG.db.priceSource, "i:" .. drop.id)
        if ok and not GG.IsSecret(value) and type(value) == "number" and value > 0 and value < math.huge then
            result.value, result.tag = value, "TSM"
        end
    end

    itemCache[drop] = result
    return result
end

function Pricing:RecordKill(attackerGUID, targetGUID, sourceFlags)
    if not GG.db.useLiveKPH then return end
    if GG.IsSecret(attackerGUID) or GG.IsSecret(targetGUID) then
        self.restrictedSample = true
        return
    end
    if not attackerGUID or type(targetGUID) ~= "string" or not targetGUID:match("^Creature%-") then
        return
    end

    local playerGUID, petGUID = UnitGUID("player"), UnitGUID("pet")
    local ownKill = (not GG.IsSecret(playerGUID) and attackerGUID == playerGUID)
        or (not GG.IsSecret(petGUID) and attackerGUID == petGUID)
        or (sourceFlags and COMBATLOG_OBJECT_AFFILIATION_MINE and bit
            and bit.band(sourceFlags, COMBATLOG_OBJECT_AFFILIATION_MINE) ~= 0)
    if not ownKill then return end

    if self.restrictedSample then self:ResetLiveKPH() end
    local now = GetTime()
    killTimestamps[#killTimestamps + 1] = now
    self:PruneKillTimestamps(now)
end

function Pricing:OnCombatLogEvent()
    if not GG.db.useLiveKPH then return end
    local _, event, _, attackerGUID, _, sourceFlags, _, targetGUID = CombatLogGetCurrentEventInfo()
    if event == "PARTY_KILL" then self:RecordKill(attackerGUID, targetGUID, sourceFlags) end
end

function Pricing:PruneKillTimestamps(now)
    local cutoff = now - LIVE_KPH_WINDOW
    local kept = 0
    for i = 1, #killTimestamps do
        if killTimestamps[i] > cutoff then
            kept = kept + 1
            killTimestamps[kept] = killTimestamps[i]
        end
    end
    for i = kept + 1, #killTimestamps do killTimestamps[i] = nil end
end

function Pricing:ResetLiveKPH()
    wipe(killTimestamps)
    sampleStart = GetTime()
    self.restrictedSample = false
end

function Pricing:GetEffectiveKPH()
    local manual = GG.db.kph
    if not GG.db.useLiveKPH then return manual, false, "manual" end
    if not self.canTrackKills then return manual, false, "kill event unavailable" end

    if self.restrictedSample then return manual, false, "kill data restricted" end

    local now = GetTime()
    self:PruneKillTimestamps(now)
    local elapsed = math.min(now - sampleStart, LIVE_KPH_WINDOW)
    if elapsed < MIN_SAMPLE_SECONDS or #killTimestamps < MIN_KILLS_FOR_LIVE then
        return manual, false, "collecting kills"
    end

    local live = math.max(1, math.floor(#killTimestamps * 3600 / elapsed + 0.5))
    return live, true, "live"
end

function Pricing:EvaluateMob(mob, kph, isLive)
    if not kph then kph, isLive = self:GetEffectiveKPH() end
    local minDropRate = GG.db.minDropRate
    local rawCopper = mob.rawCopper or 0
    local lootCopper, pending, hasTSMPrices = 0, false, false
    local breakdown = {}

    for _, drop in ipairs(mob.drops or {}) do
        local price = self:GetItemValue(drop)
        pending = pending or price.pending
        local value, tag = price.value, price.tag
        -- Keep the vendor floor on low-probability drops, while excluding their
        -- speculative auction premium. Zero disables the filter.
        if drop.rate < minDropRate and tag == "TSM" then
            value, tag = price.vendor, "Vendor"
        end
        hasTSMPrices = hasTSMPrices or tag == "TSM"
        local expected = value * drop.rate * (drop.quantity or 1)
        lootCopper = lootCopper + expected
        if expected > 0 then
            breakdown[#breakdown + 1] = {
                id = drop.id,
                name = drop.name,
                rate = drop.rate,
                quantity = drop.quantity or 1,
                expected = expected,
                tag = tag,
            }
        end
    end

    table.sort(breakdown, function(a, b)
        if a.expected ~= b.expected then return a.expected > b.expected end
        return a.id < b.id
    end)

    local copperPerKill = rawCopper + lootCopper
    return {
        copperPerKill = copperPerKill,
        rawCopper = rawCopper,
        gphCopper = copperPerKill * kph,
        kph = kph,
        isLiveKPH = isLive,
        breakdown = breakdown,
        pending = pending,
        hasTSMPrices = hasTSMPrices,
    }
end
