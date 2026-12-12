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
local POISON_MIN_LEVEL = 20
local MAX_BAGGED_ITEM_LABELS = 2
local MAX_BAGS = 5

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

local ASPECT_FAMILY = {
    ids   = { 13165, 14318, 14319, 14320, 14321, 14322, 25296, 27044, 13163,
              5118, 13159, 13161 },
    names = { "Aspect of the Hawk", "Aspect of the Monkey",
              "Aspect of the Cheetah", "Aspect of the Pack",
              "Aspect of the Beast", "Aspect of the Wild" },
}

local TRACKING_FAMILY = {
    ids   = { 14922, 15411, 15413, 15414 },
    names = { "Track Beasts", "Track Demons", "Track Dragonkin",
              "Track Elementals", "Track Giants", "Track Humanoids",
              "Track Undead", "Track Hidden", "Find Herbs", "Find Minerals" },
}

local WEAPON_CONSUMABLE_ITEM_NAMES = {
    ["Rough Sharpening Stone"] = true,
    ["Rough Weightstone"] = true,
    ["Coarse Sharpening Stone"] = true,
    ["Coarse Weightstone"] = true,
    ["Heavy Sharpening Stone"] = true,
    ["Heavy Weightstone"] = true,
    ["Solid Sharpening Stone"] = true,
    ["Solid Weightstone"] = true,
    ["Dense Sharpening Stone"] = true,
    ["Dense Weightstone"] = true,
    ["Elemental Sharpening Stone"] = true,
    ["Elemental Weightstone"] = true,
    ["Minor Wizard Oil"] = true,
    ["Lesser Wizard Oil"] = true,
    ["Wizard Oil"] = true,
    ["Brilliant Wizard Oil"] = true,
    ["Minor Mana Oil"] = true,
    ["Lesser Mana Oil"] = true,
    ["Brilliant Mana Oil"] = true,
    ["Frost Oil"] = true,
}

local CATEGORIES = {}

local classFamilies
local playerClass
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
    BuffReminderDB.minutesBetweenReminders = NormalizeMinutes(BuffReminderDB.minutesBetweenReminders)
    if type(BuffReminderDB.categories) ~= "table" then BuffReminderDB.categories = {} end
    for _, category in ipairs(CATEGORIES) do
        if BuffReminderDB.categories[category.id] == nil then
            BuffReminderDB.categories[category.id] = true
        end
    end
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

local function ClassApplicable(category)
    if not category.classes then return true end
    for _, class in ipairs(category.classes) do
        if class == playerClass then return true end
    end
    return false
end

local function GetCategoryEnabled(category)
    if not ClassApplicable(category) then return false end
    if type(BuffReminderDB) == "table" and type(BuffReminderDB.categories) == "table" then
        return BuffReminderDB.categories[category.id] and true or false
    end
    return true
end

local function GetWeaponEnchantState()
    if not GetWeaponEnchantInfo then return nil end
    local readable, mainHandEnchanted, _, _, _, offHandEnchanted = pcall(GetWeaponEnchantInfo)
    if not readable then return nil end
    return mainHandEnchanted and true or false, offHandEnchanted and true or false
end

local function HasSlotItem(slotId)
    if not GetInventoryItemLink then return false end
    local readable, itemLink = pcall(GetInventoryItemLink, "player", slotId)
    return readable and itemLink ~= nil
end

local function GetProfessionNames()
    if not GetProfessions then return {} end
    local readable, primary1, primary2 = pcall(GetProfessions)
    if not readable or not primary1 then return {} end
    local names = {}
    for _, professionId in ipairs({ primary1, primary2 }) do
        if professionId and GetProfessionInfo then
            local nameReadable, professionName = pcall(GetProfessionInfo, professionId)
            if nameReadable and professionName then table.insert(names, professionName) end
        end
    end
    return names
end

local function TrackingApplies()
    if playerClass == "HUNTER" then return true end
    for _, professionName in ipairs(GetProfessionNames()) do
        if professionName == "Mining" or professionName == "Herbalism" then return true end
    end
    return false
end

local itemNameCache = {}
local function GetItemName(itemId)
    if itemNameCache[itemId] ~= nil then return itemNameCache[itemId] end
    local resolved = nil
    if C_Item and C_Item.GetItemInfo then
        local readable, itemName = pcall(C_Item.GetItemInfo, itemId)
        if readable and itemName then resolved = itemName end
    end
    itemNameCache[itemId] = resolved
    return resolved
end

local function FindBaggedWeaponConsumables()
    if not (C_Container and C_Container.GetContainerItemInfo and C_Container.GetContainerNumSlots) then
        return {}
    end
    local found = {}
    for bagIndex = 0, MAX_BAGS - 1 do
        local slotsReadable, slotCount = pcall(C_Container.GetContainerNumSlots, bagIndex)
        if slotsReadable and slotCount then
            for slotIndex = 1, slotCount do
                local itemReadable, itemInfo = pcall(C_Container.GetContainerItemInfo, bagIndex, slotIndex)
                if itemReadable and type(itemInfo) == "table" and itemInfo.itemID then
                    local itemName = GetItemName(itemInfo.itemID)
                    if itemName and WEAPON_CONSUMABLE_ITEM_NAMES[itemName] then
                        table.insert(found, itemName)
                    end
                end
            end
        end
    end
    return found
end

local function CollectState()
    if IsDeadOrGhost() then return true, true, nil end
    if not AurasReadable() then return false, false, nil end
    local aurasReadable, activeAuraIds, activeAuraNames = pcall(ReadPlayerAuras)
    if not aurasReadable or not activeAuraIds then return false, false, nil end
    local weaponRequested, bagsRequested = false, false
    for _, category in ipairs(CATEGORIES) do
        if GetCategoryEnabled(category) then
            if category.needsWeaponEnchant then weaponRequested = true end
            if category.needsBagScan then bagsRequested = true end
        end
    end
    return true, false, {
        auraIds = activeAuraIds,
        auraNames = activeAuraNames,
        weaponState = weaponRequested and { GetWeaponEnchantState() } or nil,
        baggedConsumables = bagsRequested and FindBaggedWeaponConsumables() or nil,
    }
end

local function GetState()
    local readable, dead, state = CollectState()
    if not readable or dead then return readable, dead, {} end
    local missingLabels = {}
    for _, category in ipairs(CATEGORIES) do
        if GetCategoryEnabled(category) then
            local ok, piece = pcall(category.check, category, state)
            if ok and piece then table.insert(missingLabels, piece) end
        end
    end
    return true, false, missingLabels
end

local function MaybeRemind()
    local readable, dead, missingLabels = GetState()
    if not readable or dead then return end
    if #missingLabels == 0 then return end
    if lastReminderAt and (GetTime() - lastReminderAt) < intervalMinutes * 60 then return end
    lastReminderAt = GetTime()
    ChatMessage("You're missing " .. table.concat(missingLabels, " + "), 1.0, 0.6, 0.15)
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

local categoriesPanel
local categoriesCategory

local function BuildCategoriesPanel()
    if categoriesPanel then return end
    local ok, panel = pcall(CreateFrame, "Frame", ADDON_NAME .. "CategoriesPanel", UIParent)
    if not ok or not panel then return end
    categoriesPanel = panel
    panel:SetSize(360, 50 + #CATEGORIES * 30)
    panel:EnableMouse(true)
    panel:SetClampedToScreen(true)
    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("Buff Reminder categories")
    for index, category in ipairs(CATEGORIES) do
        local checkbox = CreateFrame("CheckButton", ADDON_NAME .. "Category" .. index, panel,
            "InterfaceOptionsCheckButtonTemplate")
        checkbox:SetPoint("TOPLEFT", 16, -48 - (index - 1) * 30)
        checkbox.Text:SetText(category.label)
        checkbox:SetChecked(GetCategoryEnabled(category))
        if not ClassApplicable(category) then
            checkbox:SetEnabled(false)
            if checkbox.Text then
                pcall(checkbox.Text.SetTextColor, checkbox.Text, 0.4, 0.4, 0.4)
            end
        end
        checkbox:SetScript("OnClick", function(self)
            if type(BuffReminderDB) ~= "table" then BuffReminderDB = {} end
            if type(BuffReminderDB.categories) ~= "table" then BuffReminderDB.categories = {} end
            BuffReminderDB.categories[category.id] = self:GetChecked() and true or false
        end)
    end
end

local function RegisterCategorySettings()
    if not Settings then return end
    if not (Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
    BuildCategoriesPanel()
    if not categoriesPanel then return end
    local registered, panelCategory = pcall(Settings.RegisterCanvasLayoutCategory,
        categoriesPanel, "Buff Reminder categories")
    if not registered or not panelCategory then return end
    categoriesCategory = panelCategory
    pcall(Settings.RegisterAddOnCategory, panelCategory)
end

local function OpenSettings()
    BuildCategoriesPanel()
    if categoriesCategory and Settings and Settings.OpenToCategory then
        local opened = pcall(Settings.OpenToCategory, categoriesCategory.ID or categoriesCategory)
        if opened then return end
    end
    if categoriesPanel then categoriesPanel:Show() end
end

table.insert(CATEGORIES, {
    id = "food",
    label = "Food (Well Fed)",
    check = function(_, state)
        if FindActiveName(FOOD_BUFF_NAMES, state.auraNames) == nil then
            return "food buff"
        end
        return nil
    end,
})
table.insert(CATEGORIES, {
    id = "classbuffs",
    label = "Class buffs",
    check = function(_, state)
        local missing = {}
        for _, family in ipairs(classFamilies or {}) do
            if FamilyIsKnown(family) and not FamilyMatch(family, state.auraIds, state.auraNames) then
                table.insert(missing, family.label)
            end
        end
        if #missing > 0 then return table.concat(missing, "/") end
        return nil
    end,
})
table.insert(CATEGORIES, {
    id = "aspect",
    label = "Aspect (Hunter only)",
    classes = { "HUNTER" },
    check = function(_, state)
        if FamilyMatch(ASPECT_FAMILY, state.auraIds, state.auraNames) == nil then
            return "aspect"
        end
        return nil
    end,
})
table.insert(CATEGORIES, {
    id = "tracking",
    label = "Tracking (Hunter/Miner/Herbalist)",
    check = function(_, state)
        if not TrackingApplies() then return nil end
        if FamilyMatch(TRACKING_FAMILY, state.auraIds, state.auraNames) == nil then
            return "tracking"
        end
        return nil
    end,
})
table.insert(CATEGORIES, {
    id = "poisons",
    label = "Poisons (Rogue only)",
    classes = { "ROGUE" },
    needsWeaponEnchant = true,
    check = function(_, state)
        if not HasSlotItem(16) then return nil end
        local levelReadable, level = pcall(UnitLevel, "player")
        if not levelReadable or (type(level) == "number" and level < POISON_MIN_LEVEL) then return nil end
        if not state.weaponState then return nil end
        local pieces = {}
        if state.weaponState[1] == false then table.insert(pieces, "poison (main hand)") end
        if state.weaponState[2] == false and HasSlotItem(17) then
            table.insert(pieces, "poison (off hand)")
        end
        if #pieces > 0 then return table.concat(pieces, " + ") end
        return nil
    end,
})
table.insert(CATEGORIES, {
    id = "weaponconsumables",
    label = "Weapon stones/oils in bags",
    needsWeaponEnchant = true,
    needsBagScan = true,
    check = function(_, state)
        if not HasSlotItem(16) then return nil end
        if not state.baggedConsumables or #state.baggedConsumables == 0 then return nil end
        if not state.weaponState then return nil end
        if state.weaponState[1] == false or (HasSlotItem(17) and state.weaponState[2] == false) then
            local unique = {}
            local labels = {}
            for _, itemName in ipairs(state.baggedConsumables) do
                if not unique[itemName] then
                    unique[itemName] = true
                    table.insert(labels, itemName)
                    if #labels >= MAX_BAGGED_ITEM_LABELS then break end
                end
            end
            return "unused " .. table.concat(labels, "/") .. " in bags"
        end
        return nil
    end,
})

frame:SetScript("OnEvent", function(_, event)
    if event ~= "PLAYER_LOGIN" then return end
    local classReadable, resolvedClass = pcall(function() return select(2, UnitClass("player")) end)
    playerClass = classReadable and resolvedClass or nil
    classFamilies = (playerClass and CLASS_BUFF_FAMILIES[playerClass]) or {}
    EnsureDB()
    intervalMinutes = GetInterval()
    if not initSent then
        initSent = true
        ChatMessage(STARTUP_MESSAGE)
    end
    RegisterCategorySettings()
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
SlashCmdList.BUFFREMINDER = function(msg)
    local argument = string.lower(msg or "")
    if argument == "options" then
        OpenSettings()
        return
    end
    if not classFamilies then
        ChatMessage("Buff Reminder: not initialized yet (log in first).")
        return
    end
    local lastReminderText = "none yet"
    if lastReminderAt then
        lastReminderText = string.format("%d s ago", math.floor(GetTime() - lastReminderAt))
    end
    ChatMessage(string.format(
        "Buff Reminder: class %s, reminder interval %d minutes (%d-%d), last reminder: %s. /buffs detail|options",
        playerClass or "?", GetInterval(), MIN_INTERVAL_MINUTES, MAX_INTERVAL_MINUTES, lastReminderText))
    if argument ~= "detail" then return end
    if IsDeadOrGhost() then
        ChatMessage("Buff Reminder: dead or ghost; buffs are hidden.")
        return
    end
    local aurasReadable, activeAuraIds, activeAuraNames = pcall(ReadPlayerAuras)
    if not aurasReadable or not activeAuraIds then
        ChatMessage("Buff Reminder: aura data unreadable right now (combat / secret values).")
        return
    end
    for _, category in ipairs(CATEGORIES) do
        if not ClassApplicable(category) then
            ChatMessage("Buff Reminder: " .. category.label .. " - wrong class.")
        elseif not GetCategoryEnabled(category) then
            ChatMessage("Buff Reminder: " .. category.label .. " - disabled.")
        else
            local state = {
                auraIds = activeAuraIds,
                auraNames = activeAuraNames,
                weaponState = category.needsWeaponEnchant and { GetWeaponEnchantState() } or nil,
                baggedConsumables = category.needsBagScan and FindBaggedWeaponConsumables() or nil,
            }
            local ok, piece = pcall(category.check, category, state)
            if ok and piece then
                ChatMessage("Buff Reminder: " .. category.label .. " - MISSING (" .. piece .. ").")
            elseif ok then
                ChatMessage("Buff Reminder: " .. category.label .. " - present or not applicable.")
            else
                ChatMessage("Buff Reminder: " .. category.label .. " - check failed.")
            end
        end
    end
end

RegisterSettings()
