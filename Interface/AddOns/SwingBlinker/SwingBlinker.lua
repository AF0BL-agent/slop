local ShowSwingTimerCVarName = "showSwingTimer"

local PureCasterClassTokens = {
    MAGE = true,
    PRIEST = true,
    WARLOCK = true,
}

local AutoAttackSpellIds = { 6603, 75, 5019 }

local SwingRecencyWindowSeconds = 5

local SwingTimerFrameNames = {
    "SwingTimerMainHandFrame",
    "SwingTimerOffHandFrame",
    "SwingTimerRangedFrame",
}

local ConditionEvaluationIntervalSeconds = 0.15
local AlertBlinkPeriodSeconds = 0.3
local AlertBlinkVisiblePhaseSeconds = 0.15
local AlertBlinkVisibleAlpha = 0.65
local AlertBlinkHiddenAlpha = 0.0

local IsSecretValue = issecretvalue or function(_probedValue) return false end

local TrackedSwingTimersByName = {}
local IsAlertBlinking = false
local SecondsUntilNextConditionEvaluation = 0
local AlertBlinkClockSeconds = 0
local LastPlayerSwingTimeSeconds = nil

local AlertDriverFrame = CreateFrame("Frame")

local function ResolveTrackedSwingTimers()
    for _, swingTimerFrameName in ipairs(SwingTimerFrameNames) do
        if not TrackedSwingTimersByName[swingTimerFrameName] then
            local swingTimerFrame = _G[swingTimerFrameName]
            if swingTimerFrame then
                local alertOverlayFrame = CreateFrame("Frame", nil, UIParent)
                alertOverlayFrame:SetFrameStrata(swingTimerFrame:GetFrameStrata())
                alertOverlayFrame:SetFrameLevel(swingTimerFrame:GetFrameLevel() + 1)
                alertOverlayFrame:SetPoint("TOPLEFT", swingTimerFrame, "TOPLEFT", 0, 0)
                alertOverlayFrame:SetPoint("BOTTOMRIGHT", swingTimerFrame, "BOTTOMRIGHT", 0, 0)
                local alertOverlayTexture = alertOverlayFrame:CreateTexture(nil, "BACKGROUND")
                alertOverlayTexture:SetAllPoints(true)
                alertOverlayTexture:SetColorTexture(1.0, 0.15, 0.15, 1)
                alertOverlayFrame:SetAlpha(AlertBlinkHiddenAlpha)
                alertOverlayFrame:Hide()
                TrackedSwingTimersByName[swingTimerFrameName] = {
                    swingTimerFrame = swingTimerFrame,
                    alertOverlayFrame = alertOverlayFrame,
                }
            end
        end
    end
end

local function ArePlayerSwingsRecent()
    if LastPlayerSwingTimeSeconds == nil then
        return false
    end
    return (GetTime() - LastPlayerSwingTimeSeconds) <= SwingRecencyWindowSeconds
end

local function AreAutoAttacksHappening()
    local toggleStateUnknown = false
    for _, spellId in ipairs(AutoAttackSpellIds) do
        local isToggleStateKnown, isToggleActive = pcall(IsCurrentSpell, spellId)
        if not isToggleStateKnown or IsSecretValue(isToggleActive) then
            toggleStateUnknown = true
        elseif isToggleActive == true then
            return true
        end
    end
    if toggleStateUnknown then
        return ArePlayerSwingsRecent()
    end
    return false
end

local function ShouldBlinkForMissingAutoAttacks()
    if not C_CVar.GetCVarBool(ShowSwingTimerCVarName) then
        return false
    end
    local _, playerClassToken = UnitClass("player")
    if PureCasterClassTokens[playerClassToken] then
        return false
    end
    if not UnitAffectingCombat("player") then
        return false
    end
    if UnitGroupRolesAssigned and UnitGroupRolesAssigned("player") == "HEALER" then
        return false
    end
    return not AreAutoAttacksHappening()
end

local function SetAlertBlink(shouldBlink)
    if shouldBlink == IsAlertBlinking then
        return
    end
    IsAlertBlinking = shouldBlink
    AlertBlinkClockSeconds = 0
    if shouldBlink then
        ResolveTrackedSwingTimers()
        return
    end
    for _, trackedSwingTimer in pairs(TrackedSwingTimersByName) do
        trackedSwingTimer.alertOverlayFrame:Hide()
    end
end

local function ApplyAlertBlinkToAllSwingTimerOverlays()
    ResolveTrackedSwingTimers()
    local blinkIsInVisiblePhase = AlertBlinkClockSeconds % AlertBlinkPeriodSeconds < AlertBlinkVisiblePhaseSeconds
    local alertOverlayAlpha = blinkIsInVisiblePhase and AlertBlinkVisibleAlpha or AlertBlinkHiddenAlpha
    for _, trackedSwingTimer in pairs(TrackedSwingTimersByName) do
        if trackedSwingTimer.swingTimerFrame:IsShown() then
            trackedSwingTimer.alertOverlayFrame:SetAlpha(alertOverlayAlpha)
            trackedSwingTimer.alertOverlayFrame:Show()
        else
            trackedSwingTimer.alertOverlayFrame:Hide()
        end
    end
end

AlertDriverFrame:SetScript("OnUpdate", function(_alertDriverFrame, elapsedFrameSeconds)
    SecondsUntilNextConditionEvaluation = SecondsUntilNextConditionEvaluation - elapsedFrameSeconds
    if SecondsUntilNextConditionEvaluation <= 0 then
        SecondsUntilNextConditionEvaluation = ConditionEvaluationIntervalSeconds
        SetAlertBlink(ShouldBlinkForMissingAutoAttacks())
    end
    if IsAlertBlinking then
        AlertBlinkClockSeconds = AlertBlinkClockSeconds + elapsedFrameSeconds
        ApplyAlertBlinkToAllSwingTimerOverlays()
    end
end)

AlertDriverFrame:SetScript("OnEvent", function(_alertDriverFrame, eventName)
    if eventName == "PLAYER_SWING" then
        LastPlayerSwingTimeSeconds = GetTime()
    elseif eventName == "PLAYER_ENTERING_WORLD" then
        ResolveTrackedSwingTimers()
    end
    SecondsUntilNextConditionEvaluation = 0
end)

AlertDriverFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
AlertDriverFrame:RegisterEvent("PLAYER_ENTER_COMBAT")
AlertDriverFrame:RegisterEvent("PLAYER_LEAVE_COMBAT")
AlertDriverFrame:RegisterEvent("GROUP_ROSTER_UPDATE")
AlertDriverFrame:RegisterEvent("PLAYER_SWING")
