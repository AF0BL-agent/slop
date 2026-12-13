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

local MELEE_WEAPON_CLASS_ID = 2
local INVENTORY_SLOT_MAIN_HAND = 16
local INVENTORY_SLOT_OFF_HAND = 17

local SHARP_WEAPON_SUBCLASS_IDS = { [0] = true, [1] = true, [6] = true,
                                    [7] = true, [8] = true, [13] = true, [15] = true }
local BLUNT_WEAPON_SUBCLASS_IDS = { [4] = true, [5] = true, [10] = true }

local WEAPON_SUBCLASS_STAFF_ID = 10
local WEAPON_SUBCLASS_DAGGER_ID = 15
local WEAPON_SUBCLASS_SWORD_1H_ID = 7
local WEAPON_SUBCLASS_SWORD_2H_ID = 8

local WEAPON_CONSUMABLE_FAMILIES = {
    { kind = "sharp",
      itemNames = { "Rough Sharpening Stone", "Coarse Sharpening Stone", "Heavy Sharpening Stone",
                    "Solid Sharpening Stone", "Dense Sharpening Stone", "Elemental Sharpening Stone" } },
    { kind = "blunt",
      itemNames = { "Rough Weightstone", "Coarse Weightstone", "Heavy Weightstone",
                    "Solid Weightstone", "Dense Weightstone", "Elemental Weightstone" } },
    { kind = "oil",
      itemNames = { "Minor Wizard Oil", "Lesser Wizard Oil", "Wizard Oil", "Brilliant Wizard Oil",
                    "Minor Mana Oil", "Lesser Mana Oil", "Brilliant Mana Oil", "Frost Oil",
                    "Shadow Oil" } },
    { kind = "imbue", classes = { "MAGE" }, weaponSubclassIds = { WEAPON_SUBCLASS_STAFF_ID },
      itemNames = { "Scroll of Imbue Lesser Flame", "Scroll of Imbue Frost", "Scroll of Imbue Striking",
                    "Scroll of Imbue Baleflame", "Scroll of Imbue Accuracy", "Scroll of Imbue Quickening",
                    "Scroll of Imbue Balefrost", "Scroll of Imbue Flame", "Scroll of Imbue Greater Flame",
                    "Scroll of Imbue Greater Frost", "Scroll of Imbue Precision" } },
    { kind = "imbue", classes = { "MAGE" }, weaponSubclassIds = { WEAPON_SUBCLASS_DAGGER_ID },
      itemNames = { "Scroll of Imbue Chillknife", "Scroll of Imbue Iceknife",
                    "Scroll of Imbue Manablade" } },
    { kind = "imbue", classes = { "MAGE" },
      weaponSubclassIds = { WEAPON_SUBCLASS_SWORD_1H_ID, WEAPON_SUBCLASS_SWORD_2H_ID },
      itemNames = { "Scroll of Imbue Spark" } },
}

local SCROLL_RANK_SUFFIXES = { "", " II", " III", " IV", " V", " VI", " VII", " VIII" }
local SCROLL_FAMILIES = {
    { buffName = "Scroll of Protection", rankCount = 7, overrideNames = {} },
    { buffName = "Scroll of Spirit", rankCount = 8,
      overrideNames = { "Divine Spirit", "Prayer of Spirit" } },
    { buffName = "Scroll of Agility", rankCount = 8, overrideNames = {} },
    { buffName = "Scroll of Intellect", rankCount = 8,
      overrideNames = { "Arcane Intellect", "Arcane Brilliance" } },
    { buffName = "Scroll of Stamina", rankCount = 8,
      overrideNames = { "Power Word: Fortitude", "Prayer of Fortitude" } },
    { buffName = "Scroll of Strength", rankCount = 8, overrideNames = {} },
}

local ELIXIR_KIND_BATTLE = "battle"
local ELIXIR_KIND_GUARDIAN = "guardian"
local ELIXIR_KIND_FLASK = "flask"
local ELIXIR_RECIPES = {
    { name = "Elixir of Minor Agility", kind = ELIXIR_KIND_BATTLE, strength = 2 },
    { name = "Elixir of Lesser Agility", kind = ELIXIR_KIND_BATTLE, strength = 18 },
    { name = "Elixir of Agility", kind = ELIXIR_KIND_BATTLE, strength = 27 },
    { name = "Elixir of Greater Agility", kind = ELIXIR_KIND_BATTLE, strength = 38 },
    { name = "Elixir of the Mongoose", kind = ELIXIR_KIND_BATTLE, strength = 46 },
    { name = "Elixir of Lion's Strength", kind = ELIXIR_KIND_BATTLE, strength = 1 },
    { name = "Elixir of Ogre's Strength", kind = ELIXIR_KIND_BATTLE, strength = 20 },
    { name = "Elixir of Giants", kind = ELIXIR_KIND_BATTLE, strength = 38 },
    { name = "Elixir of Brute Force", kind = ELIXIR_KIND_BATTLE, strength = 45 },
    { name = "Elixir of Demonslaying", kind = ELIXIR_KIND_BATTLE, strength = 40 },
    { name = "Winterfall Firewater", kind = ELIXIR_KIND_BATTLE, strength = 45 },
    { name = "Juju Might", kind = ELIXIR_KIND_BATTLE, strength = 55 },
    { name = "Juju Power", kind = ELIXIR_KIND_BATTLE, strength = 55 },
    { name = "Elixir of Firepower", kind = ELIXIR_KIND_BATTLE, strength = 18 },
    { name = "Elixir of Greater Firepower", kind = ELIXIR_KIND_BATTLE, strength = 40 },
    { name = "Elixir of Frost Power", kind = ELIXIR_KIND_BATTLE, strength = 28 },
    { name = "Elixir of Shadow Power", kind = ELIXIR_KIND_BATTLE, strength = 40 },
    { name = "Elixir of Wisdom", kind = ELIXIR_KIND_GUARDIAN, strength = 10 },
    { name = "Elixir of Greater Intellect", kind = ELIXIR_KIND_GUARDIAN, strength = 37 },
    { name = "Elixir of the Sages", kind = ELIXIR_KIND_GUARDIAN, strength = 44 },
    { name = "Elixir of Fortitude", kind = ELIXIR_KIND_GUARDIAN, strength = 25 },
    { name = "Elixir of Minor Defense", kind = ELIXIR_KIND_GUARDIAN, strength = 5 },
    { name = "Elixir of Defense", kind = ELIXIR_KIND_GUARDIAN, strength = 20 },
    { name = "Elixir of Greater Defense", kind = ELIXIR_KIND_GUARDIAN, strength = 35 },
    { name = "Elixir of Superior Defense", kind = ELIXIR_KIND_GUARDIAN, strength = 43 },
    { name = "Mageblood Potion", kind = ELIXIR_KIND_GUARDIAN, strength = 50 },
    { name = "Flask of the Titans", kind = ELIXIR_KIND_FLASK, strength = 60 },
    { name = "Flask of Distilled Wisdom", kind = ELIXIR_KIND_FLASK, strength = 60 },
    { name = "Flask of Supreme Power", kind = ELIXIR_KIND_FLASK, strength = 60 },
    { name = "Flask of Chromatic Resistance", kind = ELIXIR_KIND_FLASK, strength = 60 },
}

local CAMPFIRE_AURA_IDS = { 7353, 7358, 1232234, 1229736, 1283391, 1229739, 1289723, 1229741 }
local CAMPFIRE_AURA_NAMES = { "Campfire Nearby", "Welcoming Campfire", "Camp Benefits",
                              "Cozy Fire", "Campfire" }
local CAMPFIRE_AURA_FAMILY = { ids = CAMPFIRE_AURA_IDS, names = CAMPFIRE_AURA_NAMES }

local weaponConsumableKinds = {}
for _, weaponFamily in ipairs(WEAPON_CONSUMABLE_FAMILIES) do
    for _, itemName in ipairs(weaponFamily.itemNames) do
        weaponConsumableKinds[itemName] = weaponFamily
    end
end

local scrollItemNames = {}
local scrollFamilyByItemName = {}
for _, scrollFamily in ipairs(SCROLL_FAMILIES) do
    scrollFamily.auraNames = {}
    for rankIndex = 1, scrollFamily.rankCount do
        local rankName = scrollFamily.buffName .. SCROLL_RANK_SUFFIXES[rankIndex]
        scrollItemNames[rankName] = true
        scrollFamilyByItemName[rankName] = scrollFamily
        table.insert(scrollFamily.auraNames, rankName)
    end
end

local elixirRecipesByName = {}
for _, recipe in ipairs(ELIXIR_RECIPES) do
    elixirRecipesByName[recipe.name] = recipe
end

local FAMILIAR_RECIPES = {
    { scrollName = "Scroll of Rat Familiar", auraNames = { "Rat Familiar" }, strength = 2 },
    { scrollName = "Scroll of Frog Familiar", auraNames = { "Frog Familiar" }, strength = 6 },
    { scrollName = "Scroll of Cat Familiar", auraNames = { "Cat Familiar" }, strength = 12 },
}

local familiarRecipesByScrollName = {}
local familiarRecipesByAuraName = {}
for _, familiarRecipe in ipairs(FAMILIAR_RECIPES) do
    familiarRecipesByScrollName[familiarRecipe.scrollName] = familiarRecipe
    for _, auraName in ipairs(familiarRecipe.auraNames) do
        familiarRecipesByAuraName[auraName] = familiarRecipe
    end
end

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

local function IsAtLeast(value, minimum)
    if type(value) ~= "number" or type(minimum) ~= "number" then return false end
    local comparable, isAtLeast = pcall(function() return value >= minimum end)
    return comparable and isAtLeast and true or false
end

local function ClassifyWeaponSubclass(classId, subclassId)
    local classified, isWeapon, isSharp, isBlunt, subclassTargets = pcall(function()
        return classId == MELEE_WEAPON_CLASS_ID,
            SHARP_WEAPON_SUBCLASS_IDS[subclassId] == true,
            BLUNT_WEAPON_SUBCLASS_IDS[subclassId] == true,
            { [subclassId] = true }
    end)
    if classified then
        return { isWeapon = isWeapon, sharp = isSharp, blunt = isBlunt,
                 subclassTargets = subclassTargets }
    end
    return nil
end

local function ReadWeaponClassification(itemId)
    if C_Item and C_Item.GetItemInfoInstant then
        local readable, classId, subclassId = pcall(C_Item.GetItemInfoInstant, itemId)
        if readable and type(classId) == "number" then
            return ClassifyWeaponSubclass(classId, subclassId)
        end
    end
    if C_Item and C_Item.GetItemInfo then
        local readable, _, _, _, _, _, classId, subclassId = pcall(C_Item.GetItemInfo, itemId)
        if readable and type(classId) == "number" then
            return ClassifyWeaponSubclass(classId, subclassId)
        end
    end
    return nil
end

local function ReadItemLevel(itemId)
    if C_Item and C_Item.GetItemInfo then
        local readable, _, _, _, itemLevel = pcall(C_Item.GetItemInfo, itemId)
        if readable and type(itemLevel) == "number" then return itemLevel end
    end
    return nil
end

local function ReadBaggedItemLevel(itemInfo, itemId)
    if type(itemInfo) == "table" then
        local levelReadable, itemLevel = pcall(function() return itemInfo.itemLevel end)
        if levelReadable and type(itemLevel) == "number" then return itemLevel end
    end
    return ReadItemLevel(itemId)
end

local function GetEquippedWeaponDetails(slotId)
    if not GetInventoryItemLink then return nil end
    local linkReadable, itemLink = pcall(GetInventoryItemLink, "player", slotId)
    if not linkReadable or type(itemLink) ~= "string" then return nil end
    local matchReadable, itemIdText = pcall(string.match, itemLink, "item:(%d+)")
    if not matchReadable or not itemIdText then return nil end
    local itemId = tonumber(itemIdText)
    local classification = ReadWeaponClassification(itemId)
    if not classification then return nil end
    classification.itemLevel = ReadItemLevel(itemId)
    return classification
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

local function FindBaggedConsumables()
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
                    if itemName and (weaponConsumableKinds[itemName] or scrollItemNames[itemName]
                            or elixirRecipesByName[itemName]
                            or familiarRecipesByScrollName[itemName]) then
                        table.insert(found, {
                            name = itemName,
                            itemLevel = ReadBaggedItemLevel(itemInfo, itemInfo.itemID),
                        })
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
    local weaponRequested, weaponDetailsRequested, bagsRequested = false, false, false
    for _, category in ipairs(CATEGORIES) do
        if GetCategoryEnabled(category) then
            if category.needsWeaponEnchant then weaponRequested = true end
            if category.needsWeaponDetails then weaponDetailsRequested = true end
            if category.needsBagScan then bagsRequested = true end
        end
    end
    return true, false, {
        auraIds = activeAuraIds,
        auraNames = activeAuraNames,
        weaponState = weaponRequested and { GetWeaponEnchantState() } or nil,
        equippedWeapons = weaponDetailsRequested and {
            [INVENTORY_SLOT_MAIN_HAND] = GetEquippedWeaponDetails(INVENTORY_SLOT_MAIN_HAND),
            [INVENTORY_SLOT_OFF_HAND] = GetEquippedWeaponDetails(INVENTORY_SLOT_OFF_HAND),
        } or nil,
        baggedConsumables = bagsRequested and FindBaggedConsumables() or nil,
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
local function BaggedWeaponConsumablesFor(state, weapon)
    local names, seenNames = {}, {}
    for _, baggedItem in ipairs(state.baggedConsumables or {}) do
        local weaponFamily = weaponConsumableKinds[baggedItem.name]
        if weaponFamily and not seenNames[baggedItem.name]
                and ClassApplicable(weaponFamily) then
            local appliesToWeapon = false
            if weaponFamily.kind == "oil" then
                appliesToWeapon = weapon.sharp or weapon.blunt
            elseif weaponFamily.kind == "sharp" then
                appliesToWeapon = weapon.sharp
            elseif weaponFamily.kind == "blunt" then
                appliesToWeapon = weapon.blunt
            else
                for _, subclassId in ipairs(weaponFamily.weaponSubclassIds) do
                    if weapon.subclassTargets and weapon.subclassTargets[subclassId] then
                        appliesToWeapon = true
                    end
                end
            end
            if appliesToWeapon and IsAtLeast(weapon.itemLevel, baggedItem.itemLevel) then
                seenNames[baggedItem.name] = true
                table.insert(names, baggedItem.name)
                if #names >= MAX_BAGGED_ITEM_LABELS then break end
            end
        end
    end
    return names
end

table.insert(CATEGORIES, {
    id = "weaponconsumables",
    label = "Weapon stones, oils and imbues in bags",
    needsWeaponEnchant = true,
    needsWeaponDetails = true,
    needsBagScan = true,
    check = function(_, state)
        local pieces = {}
        for _, slotId in ipairs({ INVENTORY_SLOT_MAIN_HAND, INVENTORY_SLOT_OFF_HAND }) do
            local weapon = state.equippedWeapons and state.equippedWeapons[slotId] or nil
            if weapon and weapon.isWeapon and (weapon.sharp or weapon.blunt) then
                local slotEnchanted = nil
                if state.weaponState then
                    if slotId == INVENTORY_SLOT_MAIN_HAND then
                        slotEnchanted = state.weaponState[1]
                    else
                        slotEnchanted = state.weaponState[2]
                    end
                end
                if slotEnchanted == false then
                    local names = BaggedWeaponConsumablesFor(state, weapon)
                    if #names > 0 then
                        local slotLabel = slotId == INVENTORY_SLOT_MAIN_HAND and "main hand" or "off hand"
                        table.insert(pieces, table.concat(names, "/") .. " (" .. slotLabel .. ")")
                    end
                end
            end
        end
        if #pieces > 0 then return "unused " .. table.concat(pieces, " + ") .. " in bags" end
        return nil
    end,
})
table.insert(CATEGORIES, {
    id = "scrolls",
    label = "Scrolls in bags",
    needsBagScan = true,
    check = function(_, state)
        if not state.auraNames then return nil end
        local names, seenFamilies = {}, {}
        for _, baggedItem in ipairs(state.baggedConsumables or {}) do
            local scrollFamily = scrollFamilyByItemName[baggedItem.name]
            if scrollFamily and not seenFamilies[scrollFamily] then
                local overridden = false
                for _, auraName in ipairs(scrollFamily.auraNames) do
                    if state.auraNames[auraName] then overridden = true end
                end
                for _, overrideName in ipairs(scrollFamily.overrideNames) do
                    if state.auraNames[overrideName] then overridden = true end
                end
                if not overridden then
                    seenFamilies[scrollFamily] = true
                    table.insert(names, baggedItem.name)
                    if #names >= MAX_BAGGED_ITEM_LABELS then break end
                end
            end
        end
        if #names > 0 then return "unused " .. table.concat(names, "/") .. " in bags" end
        return nil
    end,
})
table.insert(CATEGORIES, {
    id = "elixirsflasks",
    label = "Elixirs and flasks in bags",
    needsBagScan = true,
    check = function(_, state)
        if not state.auraNames then return nil end
        local activeFlask = false
        local activeBattleStrength, activeGuardianStrength = nil, nil
        for auraName in pairs(state.auraNames) do
            local activeRecipe = elixirRecipesByName[auraName]
            if activeRecipe then
                if activeRecipe.kind == ELIXIR_KIND_FLASK then
                    activeFlask = true
                elseif activeRecipe.kind == ELIXIR_KIND_BATTLE then
                    if not activeBattleStrength or activeRecipe.strength > activeBattleStrength then
                        activeBattleStrength = activeRecipe.strength
                    end
                elseif not activeGuardianStrength or activeRecipe.strength > activeGuardianStrength then
                    activeGuardianStrength = activeRecipe.strength
                end
            end
        end
        local names, seenNames = {}, {}
        for _, baggedItem in ipairs(state.baggedConsumables or {}) do
            local baggedRecipe = elixirRecipesByName[baggedItem.name]
            if baggedRecipe and not seenNames[baggedRecipe.name] then
                local overridden = activeFlask
                if not overridden then
                    if baggedRecipe.kind == ELIXIR_KIND_BATTLE then
                        overridden = activeBattleStrength ~= nil
                            and activeBattleStrength >= baggedRecipe.strength
                    elseif baggedRecipe.kind == ELIXIR_KIND_GUARDIAN then
                        overridden = activeGuardianStrength ~= nil
                            and activeGuardianStrength >= baggedRecipe.strength
                    end
                end
                if not overridden then
                    seenNames[baggedRecipe.name] = true
                    table.insert(names, baggedRecipe.name)
                    if #names >= MAX_BAGGED_ITEM_LABELS then break end
                end
            end
        end
        if #names > 0 then return "unused " .. table.concat(names, "/") .. " in bags" end
        return nil
    end,
})
table.insert(CATEGORIES, {
    id = "campfire",
    label = "Campfire buffs",
    check = function(_, state)
        if FamilyMatch(CAMPFIRE_AURA_FAMILY, state.auraIds, state.auraNames) == nil then
            return "campfire buff"
        end
        return nil
    end,
})
table.insert(CATEGORIES, {
    id = "familiars",
    label = "Familiar scrolls (Mage only)",
    classes = { "MAGE" },
    needsBagScan = true,
    check = function(_, state)
        if not state.auraNames then return nil end
        local activeStrength = nil
        for auraName in pairs(state.auraNames) do
            local activeRecipe = familiarRecipesByAuraName[auraName]
            if activeRecipe and (not activeStrength or activeRecipe.strength > activeStrength) then
                activeStrength = activeRecipe.strength
            end
        end
        local names, seenNames = {}, {}
        for _, baggedItem in ipairs(state.baggedConsumables or {}) do
            local familiarRecipe = familiarRecipesByScrollName[baggedItem.name]
            if familiarRecipe and not seenNames[familiarRecipe.scrollName]
                    and (not activeStrength or activeStrength < familiarRecipe.strength) then
                seenNames[familiarRecipe.scrollName] = true
                table.insert(names, familiarRecipe.scrollName)
                if #names >= MAX_BAGGED_ITEM_LABELS then break end
            end
        end
        if #names > 0 then return "unused " .. table.concat(names, "/") .. " in bags" end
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
                equippedWeapons = category.needsWeaponDetails and {
                    [INVENTORY_SLOT_MAIN_HAND] = GetEquippedWeaponDetails(INVENTORY_SLOT_MAIN_HAND),
                    [INVENTORY_SLOT_OFF_HAND] = GetEquippedWeaponDetails(INVENTORY_SLOT_OFF_HAND),
                } or nil,
                baggedConsumables = category.needsBagScan and FindBaggedConsumables() or nil,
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
