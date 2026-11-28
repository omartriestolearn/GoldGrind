-- GoldGrind: Sleek dark main window, Compact HUD & Expanded views, and loot breakdown tooltips
local _, GG = ...

local UI = {}
GG.UI = UI

local ROW_HEIGHT = 44
local COMPACT_MAX_ROWS = 5
local HEADER_HEIGHT = 30
local TOOLBAR_HEIGHT = 28
local MIN_WIDTH = 300
local MIN_HEIGHT = 220

local rowPool = {}

local function ShowMobTooltip(row)
    local entry = row.entry
    if not entry then return end

    local mob = entry.mob
    local eval = entry.eval
    local Theme = GG.Theme

    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:ClearLines()

    GameTooltip:AddDoubleLine(
        mob.name,
        entry.levelText,
        0.910, 0.725, 0.286,
        0.75, 0.80, 0.88
    )

    local locLine = entry.zoneName
    if mob.subzone and mob.subzone ~= "" then
        locLine = locLine .. " — " .. mob.subzone
    end
    local coordStr = entry.spawn and string.format("(%.1f, %.1f)", entry.spawn[1], entry.spawn[2]) or ""
    GameTooltip:AddDoubleLine(locLine, coordStr, 0.65, 0.70, 0.78, 0.65, 0.70, 0.78)
    if entry.distYards then GameTooltip:AddLine(entry.distText .. " straight line", 0.65, 0.70, 0.78) end

    GameTooltip:AddLine(" ")
    local kphLabel = eval.isLiveKPH and string.format("Live %d KPH", eval.kph) or string.format("%d KPH", eval.kph)
    GameTooltip:AddDoubleLine("Estimated Gold / Hour (" .. kphLabel .. ")", Theme:FormatGold(eval.gphCopper), 0.93, 0.95, 0.98, 1, 1, 1)
    GameTooltip:AddDoubleLine("Expected / Kill", Theme:FormatGold(eval.copperPerKill), 0.70, 0.75, 0.82, 1, 1, 1)

    if eval.rawCopper > 0 then
        GameTooltip:AddDoubleLine("  Raw Coin Drop", Theme:FormatGold(eval.rawCopper), 0.58, 0.63, 0.72, 1, 1, 1)
    end

    if eval.breakdown and #eval.breakdown > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Top drops by expected value per kill", 0.910, 0.725, 0.286)
        local maxItems = math.min(#eval.breakdown, 6)
        for i = 1, maxItems do
            local d = eval.breakdown[i]
            local tagColor = (d.tag == "TSM") and "|cFF4ADE80TSM|r" or "|cFFFBBF24Vend|r"
            local amount = d.quantity ~= 1 and string.format(" ×%g", d.quantity) or ""
            local left = string.format("  %s%s (%.2f%%)", d.name, amount, d.rate * 100)
            local right = string.format("%s [%s]", Theme:FormatGold(d.expected), tagColor)
            GameTooltip:AddDoubleLine(left, right, 0.88, 0.90, 0.94, 1, 1, 1)
        end
    end

    GameTooltip:AddLine(" ")
    if eval.pending then GameTooltip:AddLine("Waiting for item data", 0.65, 0.70, 0.78) end
    GameTooltip:AddLine("Click to navigate · Shift-click to open map", 0.48, 0.54, 0.64)
    if TomTom and TomTom.AddWaypoint then
        GameTooltip:AddLine("Alt-click to show spawn clusters with TomTom", 0.48, 0.54, 0.64)
    end
    GameTooltip:Show()
end

local function CreateMobRow(parent, index)
    local Theme = GG.Theme
    local row = CreateFrame("Button", nil, parent, "BackdropTemplate")
    row:SetHeight(ROW_HEIGHT - 4)
    Theme:ApplyBackdrop(row, Theme.Colors.cardBg, Theme.Colors.borderSubtle, 1)

    -- Left rank accent stripe (gold for #1)
    local stripe = row:CreateTexture(nil, "ARTWORK")
    stripe:SetTexture(Theme.WHITE8X8)
    stripe:SetWidth(2)
    stripe:SetPoint("TOPLEFT", 1, -1)
    stripe:SetPoint("BOTTOMLEFT", 1, 1)
    row.stripe = stripe

    -- Rank number
    row.rankText = Theme:CreateFontString(row, 10, Theme.Colors.muted, "CENTER")
    row.rankText:SetWidth(20)
    row.rankText:SetPoint("TOPLEFT", 6, -6)

    -- Mob name
    row.nameText = Theme:CreateFontString(row, 11, Theme.Colors.text, "LEFT")
    row.nameText:SetPoint("TOPLEFT", 28, -5)
    row.nameText:SetPoint("RIGHT", -92, 0)

    -- GPH (top right, warm gold)
    row.gphText = Theme:CreateFontString(row, 11, Theme.Colors.gold, "RIGHT")
    row.gphText:SetPoint("TOPRIGHT", -8, -5)

    -- Subline: Level + Zone/Subzone
    row.subText = Theme:CreateFontString(row, 10, Theme.Colors.muted, "LEFT")
    row.subText:SetPoint("BOTTOMLEFT", 28, 6)
    row.subText:SetPoint("RIGHT", -65, 0)

    -- Distance pill (bottom right)
    row.distText = Theme:CreateFontString(row, 10, Theme.Colors.muted, "RIGHT")
    row.distText:SetPoint("BOTTOMRIGHT", -8, 6)

    row:SetScript("OnEnter", function(selfRow)
        local c = Theme.Colors
        selfRow:SetBackdropColor(c.cardHoverBg[1], c.cardHoverBg[2], c.cardHoverBg[3], c.cardHoverBg[4])
        selfRow:SetBackdropBorderColor(c.goldDim[1], c.goldDim[2], c.goldDim[3], 1)
        ShowMobTooltip(selfRow)
    end)

    row:SetScript("OnLeave", function(selfRow)
        local c = Theme.Colors
        local bg = (selfRow._idx % 2 == 0) and c.cardAltBg or c.cardBg
        selfRow:SetBackdropColor(bg[1], bg[2], bg[3], bg[4])
        selfRow:SetBackdropBorderColor(c.borderSubtle[1], c.borderSubtle[2], c.borderSubtle[3], c.borderSubtle[4])
        GameTooltip:Hide()
    end)

    row:SetScript("OnClick", function(selfRow)
        if selfRow.entry and GG.Waypoints then
            GG.Waypoints:SetWaypoint(selfRow.entry, IsShiftKeyDown(), IsAltKeyDown())
        end
    end)

    row._idx = index
    return row
end

function UI:Init()
    local Theme = GG.Theme
    local win = GG.db.window

    local frame = CreateFrame("Frame", "GoldGrindMainFrame", UIParent, "BackdropTemplate")
    frame:SetSize(win.width or 360, win.height or 420)
    frame:SetPoint(win.point or "CENTER", UIParent, win.relativePoint or "CENTER", win.x or 0, win.y or 0)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:SetResizable(true)
    if frame.SetResizeBounds then
        frame:SetResizeBounds(MIN_WIDTH, MIN_HEIGHT, 560, 720)
    elseif frame.SetMinResize then
        frame:SetMinResize(MIN_WIDTH, MIN_HEIGHT)
        frame:SetMaxResize(560, 720)
    end
    frame:EnableMouse(true)
    Theme:ApplyBackdrop(frame, Theme.Colors.bg, Theme.Colors.border, 1)
    self.frame = frame

    -- Top 2px gold accent strip
    local topAccent = frame:CreateTexture(nil, "ARTWORK")
    topAccent:SetTexture(Theme.WHITE8X8)
    topAccent:SetVertexColor(Theme.Colors.gold[1], Theme.Colors.gold[2], Theme.Colors.gold[3], 1)
    topAccent:SetHeight(2)
    topAccent:SetPoint("TOPLEFT", 1, -1)
    topAccent:SetPoint("TOPRIGHT", -1, -1)

    -- Header bar (draggable handle)
    local header = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    header:SetHeight(HEADER_HEIGHT)
    header:SetPoint("TOPLEFT", 1, -3)
    header:SetPoint("TOPRIGHT", -1, -3)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() frame:StartMoving() end)
    header:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        UI:SaveWindowPosition()
    end)
    Theme:ApplyBackdrop(header, Theme.Colors.headerBg, Theme.Colors.borderSubtle, 1)
    self.header = header

    local title = Theme:CreateFontString(header, 12, Theme.Colors.text, "LEFT")
    title:SetPoint("LEFT", 10, 0)
    title:SetText("|cFFE8B949Gold|rGrind")

    local levelBadge = Theme:CreateFontString(header, 10, Theme.Colors.muted, "LEFT")
    levelBadge:SetPoint("LEFT", title, "RIGHT", 8, 0)
    levelBadge:SetText("Lv 1-1")
    self.levelBadge = levelBadge

    -- Header action buttons (right to left)
    local closeBtn = Theme:CreateButton(header, "x", 20, 18, function() UI:Hide() end)
    closeBtn:SetPoint("RIGHT", -6, 0)

    local collapseBtn = Theme:CreateButton(header, "-", 20, 18, function()
        GG.db.collapsed = not GG.db.collapsed
        UI:ApplyLayoutMode()
    end)
    collapseBtn:SetPoint("RIGHT", closeBtn, "LEFT", -4, 0)
    self.collapseBtn = collapseBtn

    local cfgBtn = Theme:CreateButton(header, "Cfg", 30, 18, function()
        if GG.SettingsPanel then GG.SettingsPanel:Toggle() end
    end)
    cfgBtn:SetPoint("RIGHT", collapseBtn, "LEFT", -4, 0)

    local compactBtn = Theme:CreateButton(header, "HUD", 34, 18, function()
        GG.db.compactMode = not GG.db.compactMode
        UI:ApplyLayoutMode()
    end)
    compactBtn:SetPoint("RIGHT", cfgBtn, "LEFT", -4, 0)
    self.compactBtn = compactBtn

    -- Toolbar (Nearby / Global segmented toggle + TSM status)
    local toolbar = CreateFrame("Frame", nil, frame)
    toolbar:SetHeight(TOOLBAR_HEIGHT)
    toolbar:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 6, -4)
    toolbar:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", -6, -4)
    self.toolbar = toolbar

    local nearbyBtn = Theme:CreateButton(toolbar, "Best Nearby", 78, 22, function()
        GG.db.sortMode = "nearby"
        UI:Refresh()
    end)
    nearbyBtn:SetPoint("LEFT", 0, 0)
    self.nearbyBtn = nearbyBtn

    local globalBtn = Theme:CreateButton(toolbar, "Best Global", 76, 22, function()
        GG.db.sortMode = "global"
        UI:Refresh()
    end)
    globalBtn:SetPoint("LEFT", nearbyBtn, "RIGHT", 4, 0)
    self.globalBtn = globalBtn

    local statusBadge = Theme:CreateFontString(toolbar, 10, Theme.Colors.muted, "RIGHT")
    statusBadge:SetPoint("RIGHT", -2, 0)
    self.statusBadge = statusBadge

    -- Content container + ScrollFrame
    local content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", toolbar, "BOTTOMLEFT", 0, -4)
    content:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -6, 14)
    self.content = content

    local scrollFrame = CreateFrame("ScrollFrame", "GoldGrindScrollFrame", content, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", 0, 0)
    scrollFrame:SetPoint("BOTTOMRIGHT", -18, 0)
    self.scrollFrame = scrollFrame

    -- Style scrollbar subtly
    if scrollFrame.ScrollBar then
        scrollFrame.ScrollBar:SetAlpha(0.65)
    end

    local scrollChild = CreateFrame("Frame", nil, scrollFrame)
    scrollChild:SetSize(300, 1)
    scrollFrame:SetScrollChild(scrollChild)
    self.scrollChild = scrollChild

    -- Empty state message
    local emptyText = Theme:CreateFontString(content, 11, Theme.Colors.muted, "CENTER")
    emptyText:SetPoint("CENTER", 0, 10)
    emptyText:SetWidth(260)
    emptyText:SetWordWrap(true)
    emptyText:SetText("No mobs found in your level range.")
    emptyText:Hide()
    self.emptyText = emptyText

    -- Subtle bottom-right resize grip
    local resizeGrip = CreateFrame("Button", nil, frame)
    resizeGrip:SetSize(14, 14)
    resizeGrip:SetPoint("BOTTOMRIGHT", -2, 2)
    resizeGrip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    resizeGrip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    resizeGrip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    resizeGrip:SetScript("OnMouseDown", function()
        if not GG.db.collapsed and not GG.db.compactMode then
            frame:StartSizing("BOTTOMRIGHT")
        end
    end)
    resizeGrip:SetScript("OnMouseUp", function()
        frame:StopMovingOrSizing()
        UI:SaveWindowPosition()
        UI:UpdateScrollWidth()
    end)
    self.resizeGrip = resizeGrip

    frame:SetScript("OnSizeChanged", function()
        UI:UpdateScrollWidth()
    end)

    -- Create Settings Popover
    if GG.SettingsPanel then
        GG.SettingsPanel:Create(frame)
    end

    -- Subscribe to data updates
    GG:RegisterCallback("DATA_UPDATED", function()
        UI:Refresh()
    end)

    self:ApplyLayoutMode()
    if GG.db.shown then
        frame:Show()
    else
        frame:Hide()
    end
end

function UI:UpdateScrollWidth()
    if not self.scrollFrame or not self.scrollChild then return end
    local w = self.scrollFrame:GetWidth()
    if w and w > 40 then
        self.scrollChild:SetWidth(w)
    end
end

function UI:SaveWindowPosition()
    if not self.frame or not GG.db then return end
    local point, _, relativePoint, x, y = self.frame:GetPoint()
    GG.db.window.point = point
    GG.db.window.relativePoint = relativePoint
    GG.db.window.x = math.floor((x or 0) + 0.5)
    GG.db.window.y = math.floor((y or 0) + 0.5)
    if not GG.db.collapsed and not GG.db.compactMode then
        GG.db.window.width = math.floor(self.frame:GetWidth() + 0.5)
        GG.db.window.height = math.floor(self.frame:GetHeight() + 0.5)
    end
end

function UI:ResetPosition()
    if not self.frame then return end
    self.frame:ClearAllPoints()
    self.frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    self.frame:SetSize(GG.DEFAULTS.window.width, GG.DEFAULTS.window.height)
    self:ApplyLayoutMode()
    self:Show()
end

function UI:ApplyLayoutMode()
    if not self.frame or not GG.db then return end

    local collapsed = GG.db.collapsed
    local compact = GG.db.compactMode

    self.collapseBtn.label:SetText(collapsed and "+" or "-")
    GG.Theme:StyleButtonState(self.compactBtn, compact)

    if collapsed then
        self.toolbar:Hide()
        self.content:Hide()
        self.resizeGrip:Hide()
        if GG.SettingsPanel and GG.SettingsPanel.frame then
            GG.SettingsPanel.frame:Hide()
        end
        self.frame:SetHeight(HEADER_HEIGHT + 6)
    elseif compact then
        self.toolbar:Hide()
        self.content:Show()
        self.resizeGrip:Hide()
        self.content:ClearAllPoints()
        self.content:SetPoint("TOPLEFT", self.header, "BOTTOMLEFT", 6, -5)
        self.content:SetPoint("BOTTOMRIGHT", self.frame, "BOTTOMRIGHT", -6, 6)
        local compactHeight = HEADER_HEIGHT + 12 + (COMPACT_MAX_ROWS * ROW_HEIGHT)
        self.frame:SetSize(math.max(GG.db.window.width or 340, MIN_WIDTH), compactHeight)
    else
        self.toolbar:Show()
        self.content:Show()
        self.resizeGrip:Show()
        self.content:ClearAllPoints()
        self.content:SetPoint("TOPLEFT", self.toolbar, "BOTTOMLEFT", 0, -4)
        self.content:SetPoint("BOTTOMRIGHT", self.frame, "BOTTOMRIGHT", -6, 14)
        self.frame:SetSize(GG.db.window.width or 360, GG.db.window.height or 420)
    end

    self:UpdateScrollWidth()
    self:Refresh()
end

function UI:Refresh()
    if not self.frame or not GG.db or not GG.Location then return end

    local Theme = GG.Theme
    local minLvl, maxLvl = GG:GetLevelRange()
    self.levelBadge:SetText(string.format("Lv %d-%d", minLvl, maxLvl))

    local sortMode = GG.db.sortMode or "nearby"
    Theme:StyleButtonState(self.nearbyBtn, sortMode == "nearby")
    Theme:StyleButtonState(self.globalBtn, sortMode == "global")

    if not self.frame:IsShown() or GG.db.collapsed then return end

    local kph, isLive = GG.Pricing:GetEffectiveKPH()
    local currentEntries = GG.Location:GetRankedMobs(minLvl, maxLvl, kph, isLive)
    local priceLabel = "|cFFFBBF24Vendor|r"
    for _, entry in ipairs(currentEntries) do
        if entry.eval.hasTSMPrices then
            priceLabel = "|cFF4ADE80TSM|r"
            break
        end
    end
    self.statusBadge:SetText(string.format("%s · %d KPH%s", priceLabel, kph, isLive and " live" or ""))
    local maxToShow = GG.db.compactMode and math.min(#currentEntries, COMPACT_MAX_ROWS) or #currentEntries

    if maxToShow == 0 then
        self.emptyText:SetText(string.format("No farms in the starter database for Lv %d-%d.", minLvl, maxLvl))
        self.emptyText:Show()
    else
        self.emptyText:Hide()
    end

    for i = 1, maxToShow do
        local entry = currentEntries[i]
        local row = rowPool[i]
        if not row then
            row = CreateMobRow(self.scrollChild, i)
            rowPool[i] = row
        end

        row.entry = entry
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", self.scrollChild, "TOPLEFT", 0, -((i - 1) * ROW_HEIGHT))
        row:SetPoint("TOPRIGHT", self.scrollChild, "TOPRIGHT", 0, -((i - 1) * ROW_HEIGHT))

        local c = Theme.Colors
        local bg = (i % 2 == 0) and c.cardAltBg or c.cardBg
        row:SetBackdropColor(bg[1], bg[2], bg[3], bg[4])

        if i == 1 then
            row.stripe:SetVertexColor(c.gold[1], c.gold[2], c.gold[3], 1)
            row.rankText:SetTextColor(c.gold[1], c.gold[2], c.gold[3], 1)
        else
            row.stripe:SetVertexColor(c.border[1], c.border[2], c.border[3], 0.6)
            row.rankText:SetTextColor(c.muted[1], c.muted[2], c.muted[3], 1)
        end

        row.rankText:SetText("#" .. i)
        row.nameText:SetText(entry.mob.name)
        row.gphText:SetText(Theme:FormatGold(entry.eval.gphCopper) .. "|cFF8F9CB3/hr|r")

        row.subText:SetText(entry.levelText .. " · " .. entry.zoneName)

        row.distText:SetText(entry.distText)
        if entry.sameZone then
            row.distText:SetTextColor(c.green[1], c.green[2], c.green[3], 1)
        else
            row.distText:SetTextColor(c.muted[1], c.muted[2], c.muted[3], 1)
        end

        row:Show()
        if GameTooltip:IsOwned(row) then ShowMobTooltip(row) end
    end

    for i = maxToShow + 1, #rowPool do
        local row = rowPool[i]
        if GameTooltip:IsOwned(row) then GameTooltip:Hide() end
        row.entry = nil
        row:Hide()
    end

    self.scrollChild:SetHeight(math.max(1, maxToShow * ROW_HEIGHT))
    local maxScroll = math.max(0, self.scrollChild:GetHeight() - self.scrollFrame:GetHeight())
    if self.scrollFrame:GetVerticalScroll() > maxScroll then
        self.scrollFrame:SetVerticalScroll(maxScroll)
    end
end

function UI:Show()
    if not self.frame then return end
    GG.db.shown = true
    self.frame:Show()
    GG.Location:UpdatePlayerPosition()
    self:Refresh()
end

function UI:Hide()
    if not self.frame then return end
    GG.db.shown = false
    self.frame:Hide()
    for _, row in ipairs(rowPool) do
        if GameTooltip:IsOwned(row) then GameTooltip:Hide() end
    end
    if GG.SettingsPanel and GG.SettingsPanel.frame then
        GG.SettingsPanel.frame:Hide()
    end
end

function UI:Toggle()
    if not self.frame then return end
    if self.frame:IsShown() then
        self:Hide()
    else
        self:Show()
    end
end
