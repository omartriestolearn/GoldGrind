-- GoldGrind: Inline settings popover for TSM price source, KPH, Live KPH, and outlier filter
local _, GG = ...

local SettingsPanel = {}
GG.SettingsPanel = SettingsPanel

function SettingsPanel:Create(parent)
    local Theme = GG.Theme
    local panel = CreateFrame("Frame", "GoldGrindSettingsPanel", parent, "BackdropTemplate")
    panel:SetSize(250, 232)
    panel:SetPoint("TOPLEFT", parent, "TOPRIGHT", 6, 0)
    panel:SetFrameStrata("DIALOG")
    panel:SetClampedToScreen(true)
    panel:EnableMouse(true)
    Theme:ApplyBackdrop(panel, Theme.Colors.bg, Theme.Colors.border, 1)
    panel:Hide()

    -- Gold top accent bar
    local accent = panel:CreateTexture(nil, "ARTWORK")
    accent:SetTexture(Theme.WHITE8X8)
    accent:SetVertexColor(Theme.Colors.gold[1], Theme.Colors.gold[2], Theme.Colors.gold[3], 1)
    accent:SetHeight(2)
    accent:SetPoint("TOPLEFT", 1, -1)
    accent:SetPoint("TOPRIGHT", -1, -1)

    local title = Theme:CreateFontString(panel, 12, Theme.Colors.gold, "LEFT")
    title:SetPoint("TOPLEFT", 12, -12)
    title:SetText("Settings")

    local closeBtn = Theme:CreateButton(panel, "x", 20, 18, function()
        panel:Hide()
    end)
    closeBtn:SetPoint("TOPRIGHT", -8, -8)

    local function CreateInput(yOffset, labelText, width)
        local lbl = Theme:CreateFontString(panel, 10, Theme.Colors.muted, "LEFT")
        lbl:SetPoint("TOPLEFT", 12, yOffset)
        lbl:SetText(labelText)

        local box = CreateFrame("EditBox", nil, panel, "BackdropTemplate")
        box:SetSize(width or 226, 22)
        box:SetPoint("TOPLEFT", 12, yOffset - 15)
        box:SetAutoFocus(false)
        box:SetFont(Theme.FONT, 11, "")
        box:SetTextColor(Theme.Colors.text[1], Theme.Colors.text[2], Theme.Colors.text[3], 1)
        box:SetTextInsets(6, 6, 0, 0)
        Theme:ApplyBackdrop(box, Theme.Colors.inputBg, Theme.Colors.border, 1)
        box:SetScript("OnEscapePressed", function(selfBox) selfBox:ClearFocus() end)
        box:SetScript("OnEnterPressed", function(selfBox)
            selfBox:ClearFocus()
            SettingsPanel:Save()
        end)
        return box
    end

    panel.priceBox = CreateInput(-36, "TSM price source (e.g. DBMarket)")

    -- Clean side-by-side KPH and Min Drop % row
    local kphLbl = Theme:CreateFontString(panel, 10, Theme.Colors.muted, "LEFT")
    kphLbl:SetPoint("TOPLEFT", 12, -82)
    kphLbl:SetText("Estimated KPH")

    local kphBox = CreateFrame("EditBox", nil, panel, "BackdropTemplate")
    kphBox:SetSize(104, 22)
    kphBox:SetPoint("TOPLEFT", 12, -97)
    kphBox:SetAutoFocus(false)
    kphBox:SetNumeric(true)
    kphBox:SetFont(Theme.FONT, 11, "")
    kphBox:SetTextColor(Theme.Colors.text[1], Theme.Colors.text[2], Theme.Colors.text[3], 1)
    kphBox:SetTextInsets(6, 6, 0, 0)
    Theme:ApplyBackdrop(kphBox, Theme.Colors.inputBg, Theme.Colors.border, 1)
    kphBox:SetScript("OnEscapePressed", function(s) s:ClearFocus() end)
    kphBox:SetScript("OnEnterPressed", function(s) s:ClearFocus(); SettingsPanel:Save() end)
    panel.kphBox = kphBox

    local minDropLbl = Theme:CreateFontString(panel, 10, Theme.Colors.muted, "LEFT")
    minDropLbl:SetPoint("TOPLEFT", 128, -82)
    minDropLbl:SetText("Auction cutoff (%)")

    local minDropBox = CreateFrame("EditBox", nil, panel, "BackdropTemplate")
    minDropBox:SetSize(110, 22)
    minDropBox:SetPoint("TOPLEFT", 128, -97)
    minDropBox:SetAutoFocus(false)
    minDropBox:SetFont(Theme.FONT, 11, "")
    minDropBox:SetTextColor(Theme.Colors.text[1], Theme.Colors.text[2], Theme.Colors.text[3], 1)
    minDropBox:SetTextInsets(6, 6, 0, 0)
    Theme:ApplyBackdrop(minDropBox, Theme.Colors.inputBg, Theme.Colors.border, 1)
    minDropBox:SetScript("OnEscapePressed", function(s) s:ClearFocus() end)
    minDropBox:SetScript("OnEnterPressed", function(s) s:ClearFocus(); SettingsPanel:Save() end)
    panel.minDropBox = minDropBox

    -- Live KPH Toggle
    local liveBtn = Theme:CreateButton(panel, "Live KPH: OFF", 148, 22, function()
        GG.db.useLiveKPH = not GG.db.useLiveKPH
        GG.Pricing:ResetLiveKPH()
        SettingsPanel:UpdateLiveButton()
        GG:RequestRefresh(0.05)
    end)
    liveBtn:SetPoint("TOPLEFT", 12, -132)
    panel.liveBtn = liveBtn

    local resetKphBtn = Theme:CreateButton(panel, "Reset", 70, 22, function()
        if GG.Pricing then GG.Pricing:ResetLiveKPH() end
        GG:Print("Live KPH session counter reset.")
        GG:RequestRefresh(0.05)
    end)
    resetKphBtn:SetPoint("LEFT", liveBtn, "RIGHT", 8, 0)

    -- Status feedback text
    local statusText = Theme:CreateFontString(panel, 10, Theme.Colors.muted, "LEFT")
    statusText:SetPoint("TOPLEFT", 12, -166)
    statusText:SetWidth(226)
    statusText:SetWordWrap(true)
    statusText:SetText("")
    panel.statusText = statusText

    -- Save button
    local saveBtn = Theme:CreateButton(panel, "Apply Settings", 226, 24, function()
        SettingsPanel:Save()
    end)
    saveBtn:SetPoint("BOTTOMLEFT", 12, 12)
    Theme:StyleButtonState(saveBtn, true)

    self.frame = panel
    self:SyncFromDB()
    return panel
end

function SettingsPanel:SyncFromDB()
    if not self.frame or not GG.db then return end
    self.frame.priceBox:SetText(GG.db.priceSource or "DBMarket")
    self.frame.kphBox:SetText(tostring(GG.db.kph or 60))
    self.frame.minDropBox:SetText(string.format("%.2f", (GG.db.minDropRate or 0.005) * 100))

    self:UpdateLiveButton()
end

function SettingsPanel:UpdateLiveButton()
    local isLive = GG.db.useLiveKPH
    self.frame.liveBtn.label:SetText(isLive and "Live KPH: ON" or "Live KPH: OFF")
    GG.Theme:StyleButtonState(self.frame.liveBtn, isLive)
end

function SettingsPanel:Save()
    if not self.frame or not GG.db then return end

    local newPrice = strtrim(self.frame.priceBox:GetText() or "")
    local valid, err = GG.Pricing:ValidatePriceSource(newPrice)
    if not valid then
        self.frame.statusText:SetTextColor(0.973, 0.443, 0.443, 1)
        self.frame.statusText:SetText("Invalid TSM price: " .. tostring(err or newPrice))
        return
    end

    local newKPH = tonumber(self.frame.kphBox:GetText())
    if not newKPH or newKPH < 1 or newKPH > 1000 then
        self.frame.statusText:SetTextColor(0.973, 0.443, 0.443, 1)
        self.frame.statusText:SetText("KPH must be between 1 and 1000.")
        return
    end

    local newDropPct = tonumber(self.frame.minDropBox:GetText())
    if not newDropPct or newDropPct < 0 or newDropPct > 100 then
        self.frame.statusText:SetTextColor(0.973, 0.443, 0.443, 1)
        self.frame.statusText:SetText("Min drop % must be between 0 and 100.")
        return
    end

    GG.db.priceSource = newPrice
    GG.db.kph = math.floor(newKPH)
    GG.db.minDropRate = newDropPct / 100

    self.frame.statusText:SetTextColor(0.290, 0.871, 0.502, 1)
    self.frame.statusText:SetText("Settings saved.")
    GG.Pricing:InvalidatePriceCache()
    GG:RequestRefresh(0.05)
end

function SettingsPanel:Toggle()
    if not self.frame then return end
    if GG.db.collapsed then
        GG.db.collapsed = false
        GG.UI:ApplyLayoutMode()
    end
    if self.frame:IsShown() then
        self.frame:Hide()
    else
        self:SyncFromDB()
        self.frame.statusText:SetText("Drops below the auction cutoff use vendor prices. Enter 0% to include all drops.")
        self.frame:Show()
    end
end
