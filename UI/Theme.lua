-- GoldGrind: Minimalist dark UI theme, flat 1px borders, typography, and coin formatters
local _, GG = ...

local Theme = {}
GG.Theme = Theme

Theme.WHITE8X8 = "Interface\\Buttons\\WHITE8X8"
Theme.FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

Theme.Colors = {
    bg           = { 0.055, 0.063, 0.086, 0.93 },
    headerBg     = { 0.075, 0.086, 0.118, 0.98 },
    cardBg       = { 0.090, 0.102, 0.137, 0.88 },
    cardAltBg    = { 0.075, 0.086, 0.118, 0.88 },
    cardHoverBg  = { 0.145, 0.169, 0.227, 0.96 },
    inputBg      = { 0.043, 0.051, 0.071, 0.98 },
    border       = { 0.165, 0.192, 0.255, 1.00 },
    borderSubtle = { 0.125, 0.145, 0.196, 0.90 },
    gold         = { 0.910, 0.725, 0.286, 1.00 }, -- #E8B949
    goldDim      = { 0.650, 0.510, 0.200, 1.00 },
    text         = { 0.933, 0.949, 0.976, 1.00 },
    muted        = { 0.561, 0.612, 0.702, 1.00 },
    green        = { 0.290, 0.871, 0.502, 1.00 }, -- #4ADE80
    amber        = { 0.984, 0.749, 0.141, 1.00 }, -- #FBBF24
    red          = { 0.973, 0.443, 0.443, 1.00 }, -- #F87171
}

function Theme:ApplyBackdrop(frame, bgColor, borderColor, edgeSize)
    if not frame.SetBackdrop then
        if BackdropTemplateMixin then
            Mixin(frame, BackdropTemplateMixin)
        else
            return
        end
    end
    frame:SetBackdrop({
        bgFile = self.WHITE8X8,
        edgeFile = self.WHITE8X8,
        tile = false,
        tileSize = 0,
        edgeSize = edgeSize or 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    local bg = bgColor or self.Colors.bg
    local bd = borderColor or self.Colors.border
    frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
    frame:SetBackdropBorderColor(bd[1], bd[2], bd[3], bd[4] or 1)
end

function Theme:CreateFontString(parent, size, color, justifyH)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(self.FONT, size or 11, "")
    local c = color or self.Colors.text
    fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
    if justifyH then
        fs:SetJustifyH(justifyH)
    end
    fs:SetWordWrap(false)
    return fs
end

function Theme:CreateButton(parent, label, width, height, onClick)
    local btn = CreateFrame("Button", nil, parent, "BackdropTemplate")
    btn:SetSize(width or 60, height or 22)
    self:ApplyBackdrop(btn, self.Colors.cardBg, self.Colors.border, 1)

    local text = self:CreateFontString(btn, 10, self.Colors.text, "CENTER")
    text:SetPoint("CENTER", 0, 0)
    text:SetText(label or "")
    btn.label = text

    btn:SetScript("OnEnter", function(selfBtn)
        if selfBtn._active then return end
        local c = Theme.Colors
        selfBtn:SetBackdropColor(c.cardHoverBg[1], c.cardHoverBg[2], c.cardHoverBg[3], c.cardHoverBg[4])
        selfBtn:SetBackdropBorderColor(c.goldDim[1], c.goldDim[2], c.goldDim[3], 1)
    end)

    btn:SetScript("OnLeave", function(selfBtn)
        Theme:StyleButtonState(selfBtn, selfBtn._active)
    end)

    if onClick then
        btn:SetScript("OnClick", onClick)
    end

    return btn
end

function Theme:StyleButtonState(btn, isActive)
    btn._active = isActive and true or false
    local c = self.Colors
    if btn._active then
        btn:SetBackdropColor(0.20, 0.165, 0.085, 0.95)
        btn:SetBackdropBorderColor(c.gold[1], c.gold[2], c.gold[3], 1)
        if btn.label then
            btn.label:SetTextColor(c.gold[1], c.gold[2], c.gold[3], 1)
        end
    else
        btn:SetBackdropColor(c.cardBg[1], c.cardBg[2], c.cardBg[3], c.cardBg[4])
        btn:SetBackdropBorderColor(c.border[1], c.border[2], c.border[3], 1)
        if btn.label then
            btn.label:SetTextColor(c.text[1], c.text[2], c.text[3], 1)
        end
    end
end

-- Colored gold formatting for UI & tooltips
function Theme:FormatGold(copper)
    copper = math.floor((copper or 0) + 0.5)
    if copper <= 0 then
        return "|cFF8F9CB30c|r"
    end
    local g = math.floor(copper / 10000)
    local s = math.floor((copper % 10000) / 100)
    local c = copper % 100

    if g >= 10 then
        return string.format("|cFFE8B949%.1fg|r", copper / 10000)
    elseif g > 0 then
        return string.format("|cFFE8B949%dg|r |cFFD1D5DB%ds|r", g, s)
    elseif s > 0 then
        return string.format("|cFFD1D5DB%ds|r |cFFD97757%dc|r", s, c)
    else
        return string.format("|cFFD97757%dc|r", c)
    end
end

-- Plain text gold formatting for TomTom / chat titles
function Theme:FormatGoldPlain(copper)
    copper = math.floor((copper or 0) + 0.5)
    if copper >= 10000 then
        return string.format("%.1fg", copper / 10000)
    elseif copper >= 100 then
        return string.format("%ds", math.floor(copper / 100))
    else
        return string.format("%dc", copper)
    end
end
