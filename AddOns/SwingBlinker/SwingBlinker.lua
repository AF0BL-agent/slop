local ShowSwingTimerCVarName = "showSwingTimer"

local PureCasterClassTokens = {
    MAGE = true,
    PRIEST = true,
    WARLOCK = true,
}

local AutoAttackToggleSpellIdentifiers = {
    MainHandAttack = 6603,
    AutoShot = 75,
    WandShoot = 5019,
}

local AutoAttackToggleStateActive = "active"
local AutoAttackToggleStateInactive = "inactive"
local AutoAttackToggleStateUnknown = "unknown"

local SwingRecencyWindowSeconds = 5

local SwingTimerOverlayDefinitions = {
    { swingTimerFrameName = "SwingTimerMainHandFrame" },
    { swingTimerFrameName = "SwingTimerOffHandFrame" },
    { swingTimerFrameName = "SwingTimerRangedFrame" },
}

local ConditionEvaluationIntervalSeconds = 0.15
local AlertBlinkPeriodSeconds = 0.3
local AlertBlinkVisibleFractionOfPeriod = 0.5
local AlertBlinkVisibleAlpha = 0.65
local AlertBlinkHiddenAlpha = 0.0
local AlertBlinkColorRed = 1.0
local AlertBlinkColorGreen = 0.15
local AlertBlinkColorBlue = 0.15
local AlertOverlayTextureDrawLayer = "BACKGROUND"

local IsSecretValue = issecretvalue or function(_probedValue) return false end

local TrackedSwingTimersByName = {}
local IsAlertBlinking = false
local SecondsUntilNextConditionEvaluation = 0
local AlertBlinkClockSeconds = 0
local LastPlayerSwingTimeSeconds = nil

local AlertDriverFrame = CreateFrame("Frame")

local function ResolveTrackedSwingTimers()
    for _, swingTimerOverlayDefinition in ipairs(SwingTimerOverlayDefinitions) do
        local swingTimerFrameName = swingTimerOverlayDefinition.swingTimerFrameName
        if not TrackedSwingTimersByName[swingTimerFrameName] then
            local swingTimerFrame = _G[swingTimerFrameName]
            if swingTimerFrame then
                local alertOverlayFrame = CreateFrame("Frame", nil, UIParent)
                alertOverlayFrame:SetFrameStrata(swingTimerFrame:GetFrameStrata())
                alertOverlayFrame:SetFrameLevel(swingTimerFrame:GetFrameLevel() + 1)
                alertOverlayFrame:SetPoint("TOPLEFT", swingTimerFrame, "TOPLEFT", 0, 0)
                alertOverlayFrame:SetPoint("BOTTOMRIGHT", swingTimerFrame, "BOTTOMRIGHT", 0, 0)
                local alertOverlayTexture = alertOverlayFrame:CreateTexture(nil, AlertOverlayTextureDrawLayer)
                alertOverlayTexture:SetAllPoints(true)
                alertOverlayTexture:SetColorTexture(AlertBlinkColorRed, AlertBlinkColorGreen, AlertBlinkColorBlue, 1)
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

local function AssessAutoAttackToggleState()
    local isAnyToggleActive = false
    local isAnyToggleStateUnknown = false
    for _, autoAttackSpellIdentifier in pairs(AutoAttackToggleSpellIdentifiers) do
        local isToggleStateKnown, isToggleActive = pcall(IsCurrentSpell, autoAttackSpellIdentifier)
        if not isToggleStateKnown or IsSecretValue(isToggleActive) then
            isAnyToggleStateUnknown = true
        elseif isToggleActive == true then
            isAnyToggleActive = true
        end
    end
    if isAnyToggleActive then
        return AutoAttackToggleStateActive
    end
    if isAnyToggleStateUnknown then
        return AutoAttackToggleStateUnknown
    end
    return AutoAttackToggleStateInactive
end

local function AreAutoAttacksHappening()
    local autoAttackToggleState = AssessAutoAttackToggleState()
    if autoAttackToggleState == AutoAttackToggleStateActive then
        return true
    end
    if autoAttackToggleState == AutoAttackToggleStateInactive then
        return false
    end
    return ArePlayerSwingsRecent()
end

local function IsPlayerAssignedHealerRole()
    local assignedGroupRole = UnitGroupRolesAssigned and UnitGroupRolesAssigned("player")
    return assignedGroupRole == "HEALER"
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
    if IsPlayerAssignedHealerRole() then
        return false
    end
    if AreAutoAttacksHappening() then
        return false
    end
    return true
end

local function StartAlertBlink()
    IsAlertBlinking = true
    AlertBlinkClockSeconds = 0
    ResolveTrackedSwingTimers()
end

local function StopAlertBlink()
    IsAlertBlinking = false
    for _, trackedSwingTimer in pairs(TrackedSwingTimersByName) do
        trackedSwingTimer.alertOverlayFrame:Hide()
    end
end

local function ApplyAlertBlinkToAllSwingTimerOverlays()
    ResolveTrackedSwingTimers()
    local secondsIntoCurrentBlinkPeriod = AlertBlinkClockSeconds % AlertBlinkPeriodSeconds
    local blinkIsInVisiblePhase = secondsIntoCurrentBlinkPeriod < AlertBlinkPeriodSeconds * AlertBlinkVisibleFractionOfPeriod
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

local function EvaluateAlertBlinkState()
    local shouldBlinkForMissingAutoAttacks = ShouldBlinkForMissingAutoAttacks()
    if shouldBlinkForMissingAutoAttacks and not IsAlertBlinking then
        StartAlertBlink()
    elseif not shouldBlinkForMissingAutoAttacks and IsAlertBlinking then
        StopAlertBlink()
    end
end

AlertDriverFrame:SetScript("OnUpdate", function(_alertDriverFrame, elapsedFrameSeconds)
    SecondsUntilNextConditionEvaluation = SecondsUntilNextConditionEvaluation - elapsedFrameSeconds
    if SecondsUntilNextConditionEvaluation <= 0 then
        SecondsUntilNextConditionEvaluation = ConditionEvaluationIntervalSeconds
        EvaluateAlertBlinkState()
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
