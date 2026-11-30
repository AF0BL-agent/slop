local ADDON_NAME = "BuffReminder"

local STARTUP_MESSAGE = "Buff Reminder active. /buffs for status"
local DEFAULT_INTERVAL_MINUTES = 15
local MIN_INTERVAL_MINUTES = 1
local MAX_INTERVAL_MINUTES = 60
local FIRST_CHECK_DELAY_SECONDS = 15
local POLL_INTERVAL_SECONDS = 30

local READOUT_FORMAT = "%dm"
local READOUT_FONT_TEMPLATE = "GameFontHighlightSmall"
local READOUT_LAYER = "OVERLAY"
local READOUT_GAP_PIXELS = 6
local READOUT_OFFSET_Y_PIXELS = 1

local FOOD_BUFF_NAMES = { "Well Fed" }

local CLASS_BUFF_FAMILIES = {
    DRUID = {
        { label = "mark",
          ids   = { 1126, 5232, 5233, 6756, 5234, 8907, 9884, 9885, 26990,
                    21849, 21850 },
          names = { "Mark of the Wild", "Gift of the Wild" } },
        { label = "thorns",
          ids   = { 467, 782, 1075, 8914, 9756, 9910, 26992 },
          names = { "Thorns" } },
    },
    MAGE = {
        { label = "int",
          ids   = { 1459, 1460, 1461, 10156, 10157, 23028, 27126 },
          names = { "Arcane Intellect", "Arcane Brilliance" } },
        { label = "armor",
          ids   = { 168, 205, 7300, 7301, 7302, 7320, 10219, 10220, 27124 },
          names = { "Frost Armor", "Ice Armor" } },
    },
    PRIEST = {
        { label = "fort",
          ids   = { 1243, 1244, 1245, 2791, 10937, 10938, 21562, 21564, 25389 },
          names = { "Power Word: Fortitude", "Prayer of Fortitude" } },
        { label = "Inner Fire",
          ids   = { 588, 602, 7128, 1006, 10951, 10952, 25431 },
          names = { "Inner Fire" } },
        { label = "spirit",
          ids   = { 14752, 14818, 14819, 27681, 32999 },
          names = { "Divine Spirit", "Prayer of Spirit" } },
    },
    WARLOCK = {
        { label = "Demon Skin/Demon Armor",
          ids   = { 687, 696, 706, 707, 1086, 11733, 11734, 11735, 27260 },
          names = { "Demon Skin", "Demon Armor" } },
    },
    SHAMAN = {
        { label = "Lightning Shield",
          ids   = { 324, 325, 905, 945, 8134, 10431, 10432, 25469, 25472 },
          names = { "Lightning Shield" } },
    },
    WARRIOR = {},
    HUNTER  = {},
    PALADIN = {},
    ROGUE   = {},
}

local classFamilies
local intervalMinutes
local initSent
local pendingFirstCheck
local firstCheckLeft
local pollLeft
local lastReminderAt

local frame = CreateFrame("Frame", ADDON_NAME .. "Frame")
intervalMinutes = DEFAULT_INTERVAL_MINUTES
pollLeft = POLL_INTERVAL_SECONDS

local function ChatMessage(text, red, green, blue)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage(text, red, green, blue)
    else
        print(text)
    end
end

local function AurasReadable()
    if C_Secrets and C_Secrets.ShouldAurasBeSecret then
        local readable, isSecret = pcall(C_Secrets.ShouldAurasBeSecret)
        if readable and isSecret then return false end
    end
    return true
end

local function IsDeadOrGhost()
    local readable, isDead = pcall(UnitIsDeadOrGhost, "player")
    if not readable then return false end
    local booleanReadable, isDeadBoolean = pcall(function() return isDead and true or false end)
    if booleanReadable then return isDeadBoolean end
    return false
end

local function ReadPlayerAuras()
    if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return nil end
    local auraIds, auraNames = {}, {}
    for auraIndex = 1, 40 do
        local readable, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", auraIndex, "HELPFUL")
        if not readable then return nil end
        if not aura then break end
        local spellId = aura.spellId or aura.spellID
        if spellId then auraIds[spellId] = true end
        if aura.name then auraNames[aura.name] = true end
    end
    return auraIds, auraNames
end

local function FindActiveName(wantedNames, activeNames)
    for _, wantedName in ipairs(wantedNames) do
        if activeNames[wantedName] then return wantedName end
    end
    return nil
end

local function FamilyMatch(family, activeAuraIds, activeAuraNames)
    for _, spellId in ipairs(family.ids or {}) do
        if activeAuraIds[spellId] then return tostring(spellId) end
    end
    return FindActiveName(family.names or {}, activeAuraNames)
end

local function FamilyIsKnown(family)
    local checkedAnySpell = false
    for _, spellId in ipairs(family.ids or {}) do
        if C_SpellBook and C_SpellBook.IsSpellKnown then
            local readable, known = pcall(C_SpellBook.IsSpellKnown, spellId)
            if readable then
                checkedAnySpell = true
                if known then return true end
            end
        end
        if IsSpellKnown then
            local readable, known = pcall(IsSpellKnown, spellId)
            if readable then
                checkedAnySpell = true
                if known then return true end
            end
        end
    end
    if checkedAnySpell then return false end
    return true
end

local function NormalizeMinutes(value)
    if type(value) ~= "number" then return DEFAULT_INTERVAL_MINUTES end
    if value < MIN_INTERVAL_MINUTES then return MIN_INTERVAL_MINUTES end
    if value > MAX_INTERVAL_MINUTES then return MAX_INTERVAL_MINUTES end
    return math.floor(value)
end

local function EnsureDB()
    if type(BuffReminderDB) ~= "table" then BuffReminderDB = {} end
    BuffReminderDB.minutesBetweenReminders =
        NormalizeMinutes(BuffReminderDB.minutesBetweenReminders)
    return BuffReminderDB
end

local function GetInterval()
    if type(BuffReminderDB) == "table" then
        return NormalizeMinutes(BuffReminderDB.minutesBetweenReminders)
    end
    return intervalMinutes
end

local function SetInterval(minutes)
    intervalMinutes = NormalizeMinutes(minutes)
    if type(BuffReminderDB) == "table" then
        BuffReminderDB.minutesBetweenReminders = intervalMinutes
    end
    lastReminderAt = GetTime()
end

local function GetState()
    if IsDeadOrGhost() then return true, true, false, {} end
    if not AurasReadable() then return false end
    local aurasReadable, activeAuraIds, activeAuraNames = pcall(ReadPlayerAuras)
    if not aurasReadable or not activeAuraIds then return false end
    local missingFamilyLabels = {}
    local foodMissing = (FindActiveName(FOOD_BUFF_NAMES, activeAuraNames) == nil)
    for _, family in ipairs(classFamilies or {}) do
        if FamilyIsKnown(family) and not FamilyMatch(family, activeAuraIds, activeAuraNames) then
            table.insert(missingFamilyLabels, family.label)
        end
    end
    return true, false, foodMissing, missingFamilyLabels
end

local function MaybeRemind()
    local readable, dead, foodMissing, missingFamilyLabels = GetState()
    if not readable or dead then return end
    if not foodMissing and #missingFamilyLabels == 0 then return end
    if lastReminderAt and (GetTime() - lastReminderAt) < intervalMinutes * 60 then return end
    lastReminderAt = GetTime()
    local reminderText
    if foodMissing and #missingFamilyLabels > 0 then
        reminderText = "You're missing food buff + " .. table.concat(missingFamilyLabels, " + ")
    elseif foodMissing then
        reminderText = "You're missing food buff"
    else
        reminderText = "You're well fed but missing " .. table.concat(missingFamilyLabels, " + ")
    end
    ChatMessage(reminderText, 1.0, 0.6, 0.15)
end

local function FormatMinutes(minutes)
    return string.format(READOUT_FORMAT, NormalizeMinutes(minutes))
end

local function AddSliderValueReadout(sliderControl, settingVariable)
    if not sliderControl or not sliderControl.CreateFontString then return nil end

    local childSlider = sliderControl.Slider
    local hasRealChildSlider = false
    if childSlider then
        local typeReadable, sliderType = pcall(childSlider.GetObjectType, childSlider)
        hasRealChildSlider = typeReadable and sliderType == "Slider"
    end

    local valueReadout = nil
    if hasRealChildSlider then
        local fontStringCreated, overlayFontString = pcall(childSlider.CreateFontString,
            childSlider, nil, READOUT_LAYER, READOUT_FONT_TEMPLATE)
        if fontStringCreated and overlayFontString then valueReadout = overlayFontString end
    end
    if not valueReadout then
        local fallbackCreated, fallbackFontString = pcall(sliderControl.CreateFontString,
            sliderControl, nil, READOUT_LAYER, READOUT_FONT_TEMPLATE)
        if not fallbackCreated or not fallbackFontString then return nil end
        valueReadout = fallbackFontString
    end

    local anchorTarget = hasRealChildSlider and childSlider or sliderControl
    local anchored = pcall(valueReadout.SetPoint, valueReadout,
        "LEFT", anchorTarget, "RIGHT", READOUT_GAP_PIXELS, READOUT_OFFSET_Y_PIXELS)
    if not anchored then return nil end

    pcall(valueReadout.SetText, valueReadout, FormatMinutes(GetInterval()))

    local function UpdateValueReadout(_, value)
        local minutes = (type(value) == "number") and value or GetInterval()
        pcall(valueReadout.SetText, valueReadout, FormatMinutes(minutes))
    end

    if hasRealChildSlider then
        pcall(childSlider.HookScript, childSlider, "OnValueChanged", UpdateValueReadout)
    end
    if Settings.SetOnValueChangedCallback then
        pcall(Settings.SetOnValueChangedCallback, settingVariable, UpdateValueReadout)
    end

    return valueReadout
end

local function RegisterSettings()
    if not Settings then return end
    if not (Settings.VarType and Settings.VarType.Number) then return end
    if not (Settings.RegisterVerticalLayoutCategory
            and Settings.RegisterProxySetting
            and Settings.RegisterAddOnCategory) then return end

    local categoryCreated, settingsCategory = pcall(Settings.RegisterVerticalLayoutCategory, ADDON_NAME)
    if not categoryCreated or not settingsCategory then return end

    local settingVariable = ADDON_NAME .. ".minutesBetweenReminders"
    local proxyCreated, proxySetting = pcall(Settings.RegisterProxySetting, settingsCategory,
        settingVariable, Settings.VarType.Number, "Minutes between reminders",
        DEFAULT_INTERVAL_MINUTES, GetInterval, SetInterval)
    if not proxyCreated or not proxySetting then return end

    local optionsCreated, sliderOptions = pcall(Settings.CreateSliderOptions,
        MIN_INTERVAL_MINUTES, MAX_INTERVAL_MINUTES, 1)
    if optionsCreated and sliderOptions then
        local sliderCreated, sliderControl = pcall(Settings.CreateSlider, settingsCategory,
            proxySetting, sliderOptions, "Minimum minutes between reminders")
        if sliderCreated and sliderControl then
            pcall(AddSliderValueReadout, sliderControl, settingVariable)
        end
    end

    pcall(Settings.RegisterAddOnCategory, settingsCategory)
end

frame:SetScript("OnEvent", function(_, event)
    if event ~= "PLAYER_LOGIN" then return end
    local classReadable, playerClass = pcall(function() return select(2, UnitClass("player")) end)
    classFamilies = (classReadable and playerClass and CLASS_BUFF_FAMILIES[playerClass]) or {}
    intervalMinutes = EnsureDB().minutesBetweenReminders
    if not initSent then
        initSent = true
        ChatMessage(STARTUP_MESSAGE)
    end
    pendingFirstCheck = true
    firstCheckLeft = FIRST_CHECK_DELAY_SECONDS
end)
pcall(frame.RegisterEvent, frame, "PLAYER_LOGIN")

frame:SetScript("OnUpdate", function(_, elapsed)
    elapsed = elapsed or 0
    if pendingFirstCheck then
        firstCheckLeft = firstCheckLeft - elapsed
        if firstCheckLeft <= 0 then
            pendingFirstCheck = false
            pollLeft = POLL_INTERVAL_SECONDS
            MaybeRemind()
        end
        return
    end
    pollLeft = pollLeft - elapsed
    if pollLeft <= 0 then
        pollLeft = POLL_INTERVAL_SECONDS
        MaybeRemind()
    end
end)

SLASH_BUFFREMINDER1 = "/buffs"
SlashCmdList.BUFFREMINDER = function()
    if not classFamilies then
        ChatMessage("Buff Reminder: not initialized yet (log in first).")
        return
    end
    local classReadable, playerClass = pcall(function() return select(2, UnitClass("player")) end)
    local trackedFamilyCount = #classFamilies
    local lastReminderText = "none yet"
    if lastReminderAt then
        lastReminderText = string.format("%d s ago", math.floor(GetTime() - lastReminderAt))
    end
    ChatMessage(string.format(
        "Buff Reminder: class %s, %d buff famil%s tracked, last reminder: %s.",
        (classReadable and playerClass) or "?", trackedFamilyCount,
        (trackedFamilyCount == 1) and "y" or "ies", lastReminderText))
    ChatMessage(string.format(
        "Buff Reminder: reminder interval %d minutes (1-60, default 15).",
        intervalMinutes or DEFAULT_INTERVAL_MINUTES))
    local readable, dead, foodMissing = GetState()
    if not readable then
        ChatMessage("Buff Reminder: aura data unreadable right now (combat / secret values).")
        return
    end
    if dead then
        ChatMessage("Buff Reminder: dead or ghost; buffs are hidden.")
        return
    end
    if foodMissing then
        ChatMessage("Buff Reminder: food buff MISSING.")
    else
        ChatMessage("Buff Reminder: food buff present.")
    end
    local aurasReadable, activeAuraIds, activeAuraNames = pcall(ReadPlayerAuras)
    if not aurasReadable or not activeAuraIds then
        ChatMessage("Buff Reminder: aura scan failed; details unavailable.")
        return
    end
    for _, family in ipairs(classFamilies) do
        if not FamilyIsKnown(family) then
            ChatMessage("Buff Reminder: " .. family.label .. " - spell not learned; skipped.")
        else
            local familyMatch = FamilyMatch(family, activeAuraIds, activeAuraNames)
            if familyMatch then
                ChatMessage("Buff Reminder: " .. family.label .. " - present (matched " .. familyMatch .. ").")
            else
                ChatMessage("Buff Reminder: " .. family.label .. " - MISSING.")
            end
        end
    end
end

RegisterSettings()
