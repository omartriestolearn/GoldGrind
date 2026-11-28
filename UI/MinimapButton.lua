-- GoldGrind: Lightweight draggable minimap button (no external LibDBIcon dependency)
local _, GG = ...

local MinimapButton = {}
GG.MinimapButton = MinimapButton

local RADIUS = 80

local function UpdatePosition(btn, angleDeg)
    local rad = math.rad(angleDeg or 220)
    local x = math.cos(rad) * RADIUS
    local y = math.sin(rad) * RADIUS
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

function MinimapButton:Init()
    if not Minimap or not GG.db then return end
    if GG.db.minimap and GG.db.minimap.hide then return end

    local btn = CreateFrame("Button", "GoldGrindMinimapButton", Minimap)
    btn:SetSize(31, 31)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")
    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local overlay = btn:CreateTexture(nil, "OVERLAY")
    overlay:SetSize(53, 53)
    overlay:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    overlay:SetPoint("TOPLEFT", 0, 0)

    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(20, 20)
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetPoint("CENTER", 0, 0)

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetSize(18, 18)
    icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_02")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetPoint("CENTER", 0, 0)

    btn:SetScript("OnDragStart", function(selfBtn)
        selfBtn:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            cx, cy = cx / scale, cy / scale
            local angle = math.deg(math.atan2(cy - my, cx - mx))
            GG.db.minimap.angle = angle
            UpdatePosition(selfBtn, angle)
        end)
    end)

    btn:SetScript("OnDragStop", function(selfBtn)
        selfBtn:SetScript("OnUpdate", nil)
    end)

    btn:SetScript("OnClick", function(_, mouseButton)
        if mouseButton == "RightButton" then
            GG.db.compactMode = not GG.db.compactMode
            if GG.UI then
                GG.UI:Show()
                GG.UI:ApplyLayoutMode()
            end
        else
            if GG.UI then GG.UI:Toggle() end
        end
    end)

    btn:SetScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_LEFT")
        GameTooltip:AddLine("|cFFE8B949Gold|rGrind", 1, 1, 1)
        GameTooltip:AddLine("Left-click: Toggle window", 0.75, 0.80, 0.88)
        GameTooltip:AddLine("Right-click: Toggle Compact HUD", 0.75, 0.80, 0.88)
        GameTooltip:AddLine("Drag: Move button", 0.55, 0.60, 0.70)
        GameTooltip:Show()
    end)

    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    UpdatePosition(btn, GG.db.minimap and GG.db.minimap.angle or 220)
    self.button = btn
end
