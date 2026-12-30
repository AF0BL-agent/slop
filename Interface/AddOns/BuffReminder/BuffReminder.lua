local ADDON_NAME = "BuffReminder"
local STARTUP_MESSAGE = "Buff Reminder active. /buffs for status"
local DEFAULT_INTERVAL_MINUTES = 15
local MIN_INTERVAL_MINUTES = 1
local MAX_INTERVAL_MINUTES = 60
local FIRST_CHECK_DELAY_SECONDS = 15
local POLL_INTERVAL_SECONDS = 30
local POISON_MIN_LEVEL = 20
local MAX_PIECE_LABELS = 2
local MAX_BAGS = 5
local INVENTORY_SLOT_MAIN_HAND = 16
local INVENTORY_SLOT_OFF_HAND = 17
local MELEE_WEAPON_CLASS_ID = 2

local FOOD_BUFF_NAMES = { "Well Fed" }

local CLASS_BUFF_FAMILIES = {
    DRUID = {
        { label = "mark",
          ids   = { 1126, 5232, 6756, 5234, 8907, 9884, 9885, 26990, 21849, 21850 },
          names = { "Mark of the Wild", "Gift of the Wild" } },
        { label = "thorns",
          ids   = { 467, 782, 1075, 8914, 9756, 9910, 26992 },
          names = { "Thorns" } },
    },
    MAGE = {
        { label = "int",
          ids   = { 1459, 1460, 1461, 10156, 10157, 23028 },
          names = { "Arcane Intellect", "Arcane Brilliance" } },
        { label = "armor",
          ids   = { 168, 7300, 7301, 7302, 7320, 10219, 10220, 6117, 22782, 22783 },
          names = { "Frost Armor", "Ice Armor", "Mage Armor" } },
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
    PALADIN = {
        { label = "blessing",
          ids   = { 19740, 19834, 19835, 19836, 19837, 19838, 25291, 19742, 19850, 19852, 19853, 19854, 25290,
                    20217, 25898, 25782, 25916, 25894, 25918, 1044, 1022, 10278, 20729 },
          names = { "Blessing of Might", "Blessing of Wisdom", "Blessing of Kings",
                    "Greater Blessing of Might", "Greater Blessing of Wisdom", "Greater Blessing of Kings",
                    "Blessing of Freedom", "Blessing of Protection", "Blessing of Sacrifice" } },
        { label = "aura",
          ids   = { 465, 8258, 10290, 643, 10291, 10292, 10293, 7294, 8990, 10298, 10299, 10300, 10301, 19746,
                    19891, 19899, 19900, 19888, 19897, 19898, 19876, 19895, 19896, 20218 },
          names = { "Devotion Aura", "Retribution Aura", "Concentration Aura",
                    "Fire Resistance Aura", "Frost Resistance Aura", "Shadow Resistance Aura", "Sanctity Aura" } },
        { label = "Righteous Fury", role = "TANK",
          ids   = { 25780, 407627 },
          names = { "Righteous Fury" } },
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
    HUNTER = {
        { label = "Trueshot Aura",
          ids   = { 1299346, 1299348, 19506, 20905, 20906 },
          names = { "Trueshot Aura" } },
    },
}

local ASPECT_FAMILY = {
    ids   = { 13165, 14318, 14319, 14320, 14321, 14322, 25296, 13163, 5118, 13159, 13161,
              415423, 469145, 1299445, 1299446, 1299447 },
    names = { "Aspect of the Hawk", "Aspect of the Monkey",
              "Aspect of the Cheetah", "Aspect of the Pack",
              "Aspect of the Beast", "Aspect of the Wild",
              "Aspect of the Viper", "Aspect of the Falcon" },
}

local SHADOW_PROTECTION_FAMILY = {
    ids   = { 976, 10957, 10958, 27683 },
    names = { "Shadow Protection", "Prayer of Shadow Protection" },
}

local TRACKING_FAMILY = {
    ids   = { 1494, 19878, 19879, 19880, 19882, 19883, 19884, 19885, 2383, 2580 },
    names = { "Track Beasts", "Track Demons", "Track Dragonkin",
              "Track Elementals", "Track Giants", "Track Humanoids",
              "Track Undead", "Track Hidden", "Find Herbs", "Find Minerals" },
}

local CAMPFIRE_AURA_FAMILY = {
    ids   = { 7353, 7358, 1232234, 1229736, 1283391, 1229739, 1289723, 1229741 },
    names = { "Campfire Nearby", "Welcoming Campfire", "Camp Benefits", "Cozy Fire", "Campfire" },
}

local SHARP_WEAPON_SUBCLASS_IDS = { [0] = true, [1] = true, [6] = true, [7] = true,
                                    [8] = true, [13] = true, [15] = true }
local BLUNT_WEAPON_SUBCLASS_IDS = { [4] = true, [5] = true, [10] = true }

local WEAPON_CONSUMABLE_FAMILIES = {
    { kind = "sharp",
      itemNames = { "Rough Sharpening Stone", "Coarse Sharpening Stone", "Heavy Sharpening Stone",
                    "Solid Sharpening Stone", "Dense Sharpening Stone", "Elemental Sharpening Stone" } },
    { kind = "blunt",
      itemNames = { "Rough Weightstone", "Coarse Weightstone", "Heavy Weightstone",
                    "Solid Weightstone", "Dense Weightstone" } },
    { kind = "oil",
      itemNames = { "Minor Wizard Oil", "Lesser Wizard Oil", "Wizard Oil", "Brilliant Wizard Oil",
                    "Minor Mana Oil", "Lesser Mana Oil", "Brilliant Mana Oil", "Frost Oil",
                    "Shadow Oil" } },
    { kind = "imbue", classes = { "MAGE" }, weaponSubclassIds = { [10] = true },
      itemNames = { "Scroll of Imbue Lesser Flame", "Scroll of Imbue Frost", "Scroll of Imbue Striking",
                    "Scroll of Imbue Baleflame", "Scroll of Imbue Accuracy", "Scroll of Imbue Quickening",
                    "Scroll of Imbue Balefrost", "Scroll of Imbue Flame", "Scroll of Imbue Greater Flame",
                    "Scroll of Imbue Greater Frost", "Scroll of Imbue Precision", "Scroll of Imbue Spellbreak" } },
    { kind = "imbue", classes = { "MAGE" }, weaponSubclassIds = { [15] = true },
      itemNames = { "Scroll of Imbue Chillknife", "Scroll of Imbue Iceknife",
                    "Scroll of Imbue Manablade" } },
    { kind = "imbue", classes = { "MAGE" }, weaponSubclassIds = { [7] = true, [8] = true },
      itemNames = { "Scroll of Imbue Spark" } },
}

local SCROLL_RANK_SUFFIXES = { "", " II", " III", " IV" }
local SCROLL_FAMILIES = {
    { buffName = "Scroll of Protection", buffIds = { 8091, 8094, 8095, 12175 } },
    { buffName = "Scroll of Spirit", buffIds = { 8112, 8113, 8114, 12177 }, auraName = "Spirit",
      overrideNames = { "Divine Spirit", "Prayer of Spirit" } },
    { buffName = "Scroll of Agility", buffIds = { 8115, 8116, 8117, 12174 } },
    { buffName = "Scroll of Intellect", buffIds = { 8096, 8097, 8098, 12176 }, auraName = "Intellect",
      overrideNames = { "Arcane Intellect", "Arcane Brilliance" } },
    { buffName = "Scroll of Stamina", buffIds = { 8099, 8100, 8101, 12178 }, auraName = "Stamina",
      overrideNames = { "Power Word: Fortitude", "Prayer of Fortitude" } },
    { buffName = "Scroll of Strength", buffIds = { 8118, 8119, 8120, 12179 } },
}

local ELIXIRS = {
    { name = "Elixir of Minor Agility", stats = { "agility" }, itemLevel = 12, buffId = 2374, buffName = "Lesser Agility" },
    { name = "Elixir of Lesser Agility", stats = { "agility" }, itemLevel = 28, buffId = 3160 },
    { name = "Elixir of Agility", stats = { "agility" }, itemLevel = 37, buffId = 11328 },
    { name = "Elixir of Greater Agility", stats = { "agility" }, itemLevel = 48, buffId = 11334, buffName = "Greater Agility" },
    { name = "Elixir of Cunning", stats = { "agility", "intellect" }, itemLevel = 55 },
    { name = "Elixir of the Mongoose", stats = { "agility", "crit" }, itemLevel = 56 },
    { name = "Elixir of Minor Strength", stats = { "strength" }, itemLevel = 5, buffId = 2367, buffName = "Lesser Strength" },
    { name = "Elixir of Ogre Strength", stats = { "strength" }, itemLevel = 30, buffId = 3164 },
    { name = "Elixir of Greater Strength", stats = { "strength" }, itemLevel = 48, buffId = 11405, buffName = "Greater Strength" },
    { name = "Elixir of Brute Force", stats = { "strength", "stamina" }, itemLevel = 55 },
    { name = "Elixir of the Grizzly", stats = { "strength", "crit" }, itemLevel = 55 },
    { name = "Juju Power", stats = { "strength" }, itemLevel = 60 },
    { name = "Distilled Firewater", stats = { "attackPower" }, itemLevel = 45, buffId = 17038 },
    { name = "Winterfall Firewater", stats = { "attackPower" }, itemLevel = 50, buffId = 17038 },
    { name = "Potion of Demon Slaying", stats = { "attackPower" }, itemLevel = 50 },
    { name = "Juju Might", stats = { "attackPower" }, itemLevel = 60 },
    { name = "Elixir of Minor Force", stats = { "physicalDamage" }, itemLevel = 5 },
    { name = "Minor Arcane Elixir", stats = { "spellPower" }, itemLevel = 5 },
    { name = "Lesser Arcane Elixir", stats = { "spellPower" }, itemLevel = 25 },
    { name = "Arcane Elixir", stats = { "spellPower" }, itemLevel = 47 },
    { name = "Greater Arcane Elixir", stats = { "spellPower" }, itemLevel = 57 },
    { name = "Elixir of Fire Power", stats = { "fire" }, itemLevel = 28, buffId = 7844, buffName = "Fire Power" },
    { name = "Elixir of Frost Power", stats = { "frost" }, itemLevel = 38, buffId = 21920, buffName = "Frost Power" },
    { name = "Elixir of Shadow Power", stats = { "shadow" }, itemLevel = 50, buffId = 11474, buffName = "Shadow Power" },
    { name = "Elixir of Nature Power", stats = { "nature" }, itemLevel = 55 },
    { name = "Minor Cleric's Elixir", stats = { "healing" }, itemLevel = 5 },
    { name = "Lesser Cleric's Elixir", stats = { "healing" }, itemLevel = 25 },
    { name = "Greater Cleric's Elixir", stats = { "healing" }, itemLevel = 55 },
    { name = "Elixir of Wisdom", stats = { "intellect" }, itemLevel = 20, buffId = 3166, buffName = "Lesser Intellect" },
    { name = "Elixir of Lesser Intellect", stats = { "intellect" }, itemLevel = 25 },
    { name = "Elixir of the Sages", stats = { "intellect", "spirit" }, itemLevel = 44 },
    { name = "Elixir of Intellect", stats = { "intellect" }, itemLevel = 45 },
    { name = "Elixir of Greater Intellect", stats = { "intellect" }, itemLevel = 47, buffId = 11396, buffName = "Greater Intellect" },
    { name = "Elixir of the Owl", stats = { "intellect", "crit" }, itemLevel = 55 },
    { name = "Elixir of Greater Spirit", stats = { "spirit" }, itemLevel = 55 },
    { name = "Elixir of Sages", stats = { "spirit", "crit" }, itemLevel = 55 },
    { name = "Elixir of the Whale", stats = { "spirit", "crit" }, itemLevel = 55 },
    { name = "Elixir of Minor Fortitude", stats = { "health" }, itemLevel = 12, buffId = 2378, buffName = "Health" },
    { name = "Elixir of Lesser Fortitude", stats = { "health" }, itemLevel = 35, buffId = 3593, buffName = "Health II" },
    { name = "Elixir of Fortitude", stats = { "health" }, itemLevel = 45 },
    { name = "Elixir of Greater Fortitude", stats = { "health" }, itemLevel = 55 },
    { name = "Minor Troll's Blood Elixir", stats = { "healthRegen" }, itemLevel = 8 },
    { name = "Lesser Troll's Blood Elixir", stats = { "healthRegen" }, itemLevel = 25 },
    { name = "Elixir of the Phalanx", stats = { "health", "armor" }, itemLevel = 55 },
    { name = "Elixir of Minor Defense", stats = { "armor" }, itemLevel = 5 },
    { name = "Elixir of Defense", stats = { "armor" }, itemLevel = 39, buffId = 11349 },
    { name = "Elixir of Greater Defense", stats = { "armor" }, itemLevel = 53, buffId = 11348, buffName = "Greater Armor" },
    { name = "Minor Mageblood Elixir", stats = { "manaRegen" }, itemLevel = 5 },
    { name = "Lesser Mageblood Elixir", stats = { "manaRegen" }, itemLevel = 25 },
    { name = "Mageblood Elixir", stats = { "manaRegen" }, itemLevel = 50, buffId = 24363, buffName = "Mana Regeneration" },
    { name = "Greater Mageblood Elixir", stats = { "manaRegen" }, itemLevel = 55 },
    { name = "Troll's Blood Elixir", stats = { "healthRegen" }, itemLevel = 36 },
    { name = "Major Troll's Blood Elixir", stats = { "healthRegen" }, itemLevel = 58 },
    { name = "Elixir of Wicked Regeneration", stats = { "healthRegen", "manaRegen" }, itemLevel = 55 },
    { name = "Flask of the Titans", flask = true },
    { name = "Flask of Distilled Wisdom", flask = true, buffId = 17627, buffName = "Distilled Wisdom" },
    { name = "Flask of Supreme Power", flask = true, buffId = 17628, buffName = "Supreme Power" },
    { name = "Flask of Chromatic Resistance", flask = true, buffId = 17629, buffName = "Chromatic Resistance" },
    { name = "Flask of Petrification", flask = true, buffId = 17624, buffName = "Petrification" },
    { name = "Flask of Natural Accuracy", flask = true },
    { name = "Flask of Natural Aggression", flask = true },
    { name = "Flask of Natural Precision", flask = true },
    { name = "Flask of Natural Swiftness", flask = true, buffId = 1293743 },
}

local STAT_CLASS_BUFFS = {
    intellect = { "Arcane Intellect", "Arcane Brilliance" },
    spirit = { "Divine Spirit", "Prayer of Spirit" },
}

local FAMILIAR_RECIPES = {
    { scrollName = "Scroll of Rat Familiar", auraNames = { "Rat Familiar" }, strength = 2 },
    { scrollName = "Scroll of Frog Familiar", auraNames = { "Frog Familiar" }, strength = 6 },
    { scrollName = "Scroll of Cat Familiar", auraNames = { "Cat Familiar" }, strength = 12 },
}

local COMPANION_PET_LINES = {
    "{pet} wants out",
    "{pet} is napping",
    "{pet} scratches at the door",
    "you smell {pet}",
    "{pet} has made quite a mess",
    "{pet} is missing",
    "{pet} escaped",
    "{pet} misses you",
    "{pet} rustles",
    "{pet} smells food",
}

local trackedItemNames = {}
local weaponFamilyByItemName = {}
local scrollFamilyByItemName = {}
local elixirByName = {}
local elixirByBuffId, elixirByBuffName = {}, {}
local familiarRecipesByScrollName = {}
local familiarRecipesByAuraName = {}

local function TrackItem(itemName, lookup, entry)
    trackedItemNames[itemName] = true
    lookup[itemName] = entry
end

for _, weaponFamily in ipairs(WEAPON_CONSUMABLE_FAMILIES) do
    for _, itemName in ipairs(weaponFamily.itemNames) do
        TrackItem(itemName, weaponFamilyByItemName, weaponFamily)
    end
end
for _, scrollFamily in ipairs(SCROLL_FAMILIES) do
    scrollFamily.ids = scrollFamily.buffIds
    scrollFamily.names = scrollFamily.auraName and { scrollFamily.auraName } or nil
    for _, rankSuffix in ipairs(SCROLL_RANK_SUFFIXES) do
        TrackItem(scrollFamily.buffName .. rankSuffix, scrollFamilyByItemName, scrollFamily)
    end
end
for _, elixir in ipairs(ELIXIRS) do
    TrackItem(elixir.name, elixirByName, elixir)
    if elixir.buffId then elixirByBuffId[elixir.buffId] = elixir end
    if elixir.buffName then elixirByBuffName[elixir.buffName] = elixir end
end
for _, familiarRecipe in ipairs(FAMILIAR_RECIPES) do
    TrackItem(familiarRecipe.scrollName, familiarRecipesByScrollName, familiarRecipe)
    for _, auraName in ipairs(familiarRecipe.auraNames) do
        familiarRecipesByAuraName[auraName] = familiarRecipe
    end
end

local CATEGORIES = {}

local classFamilies
local playerClass
local lastReminderAt
local pollLeft = FIRST_CHECK_DELAY_SECONDS

local frame = CreateFrame("Frame", ADDON_NAME .. "Frame")

local function ChatMessage(text, red, green, blue)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage(text, red, green, blue)
    else
        print(text)
    end
end

local function NormalizeMinutes(value)
    if type(value) ~= "number" then return DEFAULT_INTERVAL_MINUTES end
    if value < MIN_INTERVAL_MINUTES then return MIN_INTERVAL_MINUTES end
    if value > MAX_INTERVAL_MINUTES then return MAX_INTERVAL_MINUTES end
    return math.floor(value)
end

local function GetInterval()
    return NormalizeMinutes(type(BuffReminderDB) == "table" and BuffReminderDB.minutesBetweenReminders)
end

local function SetInterval(minutes)
    if type(BuffReminderDB) ~= "table" then BuffReminderDB = {} end
    BuffReminderDB.minutesBetweenReminders = NormalizeMinutes(minutes)
    lastReminderAt = GetTime()
end

local function EnsureDB()
    if type(BuffReminderDB) ~= "table" then BuffReminderDB = {} end
    if type(BuffReminderDB.categories) ~= "table" then BuffReminderDB.categories = {} end
    for _, category in ipairs(CATEGORIES) do
        if BuffReminderDB.categories[category.id] == nil then
            BuffReminderDB.categories[category.id] = true
        end
    end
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

local function AurasReadable()
    if C_Secrets and C_Secrets.ShouldAurasBeSecret then
        local readable, isSecret = pcall(C_Secrets.ShouldAurasBeSecret)
        if readable and isSecret then return false end
    end
    return true
end

local function IsDeadOrGhost()
    local readable, dead = pcall(function() return UnitIsDeadOrGhost("player") and true or false end)
    return readable and dead or false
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
    for _, wantedName in ipairs(wantedNames or {}) do
        if activeNames[wantedName] then return wantedName end
    end
    return nil
end

local function FamilyMatch(family, activeAuraIds, activeAuraNames)
    for _, spellId in ipairs(family.ids or {}) do
        if activeAuraIds[spellId] then return tostring(spellId) end
    end
    return FindActiveName(family.names, activeAuraNames)
end

local function FamilyIsKnown(family)
    local isKnown = (C_SpellBook and C_SpellBook.IsSpellKnown) or IsSpellKnown
    if not isKnown then return true end
    local checkedAny = false
    for _, spellId in ipairs(family.ids or {}) do
        local readable, known = pcall(isKnown, spellId)
        if readable then
            checkedAny = true
            if known then return true end
        end
    end
    return not checkedAny
end

local function FamilyRoleActive(family)
    if not family.role then return true end
    if not UnitGroupRolesAssigned then return false end
    local readable, matches = pcall(function()
        local role = UnitGroupRolesAssigned("player")
        return not (issecretvalue and issecretvalue(role) or false) and role == family.role
    end)
    return readable and matches == true
end

local function GetWeaponEnchantState()
    if not GetWeaponEnchantInfo then return nil end
    local readable, mainHandEnchanted, _, _, _, offHandEnchanted = pcall(GetWeaponEnchantInfo)
    if not readable then return nil end
    local normalized, mainHand, offHand = pcall(function()
        return mainHandEnchanted and true or false, offHandEnchanted and true or false
    end)
    if not normalized then return nil end
    return mainHand, offHand
end

local function HasSlotItem(slotId)
    if not GetInventoryItemLink then return false end
    local readable, hasItem = pcall(function() return GetInventoryItemLink("player", slotId) ~= nil end)
    return readable and hasItem or false
end

local function IsAtLeast(value, minimum)
    if type(value) ~= "number" or type(minimum) ~= "number" then return false end
    local comparable, isAtLeast = pcall(function() return value >= minimum end)
    return comparable and isAtLeast or false
end

local function ReadItemLevel(itemId)
    if not (C_Item and C_Item.GetItemInfo) then return nil end
    local readable, _, _, _, itemLevel = pcall(C_Item.GetItemInfo, itemId)
    if readable and type(itemLevel) == "number" then return itemLevel end
    return nil
end

local function ReadEquippedWeapon(slotId)
    if not GetInventoryItemLink then return nil end
    local linkReadable, itemId = pcall(function()
        return tonumber(GetInventoryItemLink("player", slotId):match("item:(%d+)"))
    end)
    if not linkReadable or not itemId then return nil end
    if not (C_Item and C_Item.GetItemInfo) then return nil end
    local readable, _, _, _, itemLevel, _, classId, subclassId = pcall(C_Item.GetItemInfo, itemId)
    if not readable or type(classId) ~= "number" or type(subclassId) ~= "number" then return nil end
    local classified, isWeapon, sharp, blunt = pcall(function()
        return classId == MELEE_WEAPON_CLASS_ID,
               SHARP_WEAPON_SUBCLASS_IDS[subclassId] == true,
               BLUNT_WEAPON_SUBCLASS_IDS[subclassId] == true
    end)
    if not classified then return nil end
    return { subclassId = subclassId, itemLevel = itemLevel, isWeapon = isWeapon, sharp = sharp, blunt = blunt }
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
    local itemName = nil
    if C_Item and C_Item.GetItemInfo then
        local readable, resolvedName = pcall(C_Item.GetItemInfo, itemId)
        if readable and type(resolvedName) == "string" then itemName = resolvedName end
    end
    itemNameCache[itemId] = itemName
    return itemName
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
                    if itemName and trackedItemNames[itemName] then
                        local levelReadable, itemLevel = pcall(function() return itemInfo.itemLevel end)
                        if not levelReadable or type(itemLevel) ~= "number" then
                            itemLevel = ReadItemLevel(itemInfo.itemID)
                        end
                        table.insert(found, { name = itemName, itemLevel = itemLevel })
                    end
                end
            end
        end
    end
    return found
end

local function CollectState()
    if IsDeadOrGhost() then return nil, true end
    if not AurasReadable() then return nil, false end
    local readable, auraIds, auraNames = pcall(ReadPlayerAuras)
    if not readable or not auraIds then return nil, false end
    local state = { auraIds = auraIds, auraNames = auraNames }
    local needsWeaponEnchant, needsWeaponDetails, needsBagScan = false, false, false
    for _, category in ipairs(CATEGORIES) do
        if GetCategoryEnabled(category) then
            needsWeaponEnchant = needsWeaponEnchant or category.needsWeaponEnchant
            needsWeaponDetails = needsWeaponDetails or category.needsWeaponDetails
            needsBagScan = needsBagScan or category.needsBagScan
        end
    end
    if needsWeaponEnchant then
        state.mainHandEnchanted, state.offHandEnchanted = GetWeaponEnchantState()
    end
    if needsWeaponDetails then
        state.equippedWeapons = {
            [INVENTORY_SLOT_MAIN_HAND] = ReadEquippedWeapon(INVENTORY_SLOT_MAIN_HAND),
            [INVENTORY_SLOT_OFF_HAND] = ReadEquippedWeapon(INVENTORY_SLOT_OFF_HAND),
        }
    end
    if needsBagScan then
        state.baggedConsumables = FindBaggedConsumables()
    end
    return state, false
end

local function BaggedNames(state, entryByItemName, isWanted)
    local names, seen = {}, {}
    for _, baggedItem in ipairs(state.baggedConsumables or {}) do
        local entry = entryByItemName[baggedItem.name]
        if entry and not seen[entry] and isWanted(entry) then
            seen[entry] = true
            table.insert(names, baggedItem.name)
            if #names >= MAX_PIECE_LABELS then break end
        end
    end
    return #names > 0 and table.concat(names, "/") or nil
end

local function FamilyAppliesToWeapon(family, weapon)
    if family.kind == "oil" then return weapon.sharp or weapon.blunt end
    if family.kind == "sharp" then return weapon.sharp end
    if family.kind == "blunt" then return weapon.blunt end
    return family.weaponSubclassIds[weapon.subclassId] == true
end

local function WeaponConsumablesFor(state, weapon)
    local names = {}
    for _, baggedItem in ipairs(state.baggedConsumables or {}) do
        local family = weaponFamilyByItemName[baggedItem.name]
        if family and ClassApplicable(family) and FamilyAppliesToWeapon(family, weapon)
                and IsAtLeast(weapon.itemLevel, baggedItem.itemLevel) then
            table.insert(names, baggedItem.name)
        end
    end
    return names
end

local function MissingFamily(family, state)
    return FamilyMatch(family, state.auraIds, state.auraNames) == nil
end

local function UsableName(value)
    local secretReadable, isSecret = pcall(issecretvalue, value)
    if secretReadable and isSecret then return nil end
    if type(value) == "string" and value ~= "" then return value end
    return nil
end

local function ReadPetName(petInfo)
    if type(petInfo) ~= "table" then return nil end
    local nameReadable, petName = pcall(function() return petInfo.name end)
    if not nameReadable then return nil end
    local usableName = UsableName(petName)
    if usableName then return usableName end
    local customReadable, customName = pcall(function() return petInfo.customName end)
    if not customReadable then return nil end
    return UsableName(customName)
end

local function PickRandomIndex(count)
    if type(count) ~= "number" or count < 1 then return nil end
    local pickReadable, index = pcall(math.random, count)
    if not pickReadable or type(index) ~= "number" then return nil end
    return index
end

local function MissingCompanionPetPiece()
    if not (C_PetJournal and C_PetJournal.GetOwnedPetIDs and C_PetJournal.IsCurrentlySummoned) then return nil end
    local ownedReadable, ownedPetIDs = pcall(C_PetJournal.GetOwnedPetIDs)
    if not ownedReadable or type(ownedPetIDs) ~= "table" then return nil end
    local countReadable, ownedCount = pcall(function() return #ownedPetIDs end)
    if not countReadable or type(ownedCount) ~= "number" or ownedCount == 0 then return nil end
    local summonedReadable, petSummoned = pcall(function()
        for _, petID in ipairs(ownedPetIDs) do
            if C_PetJournal.IsCurrentlySummoned(petID) then return true end
        end
        return false
    end)
    if not summonedReadable or petSummoned then return nil end
    local summonablePetIds, summonableCount = ownedPetIDs, ownedCount
    if C_PetJournal.GetPetSummonInfo then
        summonablePetIds, summonableCount = {}, 0
        for _, petID in ipairs(ownedPetIDs) do
            local summonReadable, isSummonable = pcall(function()
                local summonable = C_PetJournal.GetPetSummonInfo(petID)
                return not (issecretvalue and issecretvalue(summonable) or false) and summonable == true
            end)
            if summonReadable and isSummonable then
                summonableCount = summonableCount + 1
                summonablePetIds[summonableCount] = petID
            end
        end
    end
    if summonableCount == 0 then return nil end
    local petName = nil
    local startIndex = PickRandomIndex(summonableCount)
    if startIndex then
        for offset = 0, summonableCount - 1 do
            local petID = summonablePetIds[(startIndex + offset - 1) % summonableCount + 1]
            local infoReadable, petInfo = pcall(C_PetJournal.GetPetInfoTableByPetID, petID)
            if infoReadable then petName = ReadPetName(petInfo) end
            if petName then break end
        end
    end
    if not petName then petName = "companion pet" end
    local template = COMPANION_PET_LINES[PickRandomIndex(#COMPANION_PET_LINES)] or COMPANION_PET_LINES[1]
    return (template:gsub("{pet}", petName))
end

local function MissingLabels(state)
    local labels, ownLineLabels = {}, {}
    for _, category in ipairs(CATEGORIES) do
        if GetCategoryEnabled(category) then
            local checked, label = pcall(category.check, category, state)
            if checked and label then
                if category.ownLine then
                    table.insert(ownLineLabels, label)
                else
                    table.insert(labels, label)
                end
            end
        end
    end
    return labels, ownLineLabels
end

local function MaybeRemind()
    local state, dead = CollectState()
    if dead or not state then return end
    local labels, ownLineLabels = MissingLabels(state)
    if #labels == 0 and #ownLineLabels == 0 then return end
    if lastReminderAt and GetTime() - lastReminderAt < GetInterval() * 60 then return end
    lastReminderAt = GetTime()
    local reminderLine = nil
    if #labels > 0 then
        reminderLine = "You're missing " .. table.concat(labels, " + ")
    end
    if #ownLineLabels > 0 then
        local ownLineSentences = table.concat(ownLineLabels, " ")
        reminderLine = reminderLine and (reminderLine .. ". " .. ownLineSentences) or ownLineSentences
    end
    ChatMessage(reminderLine, 1.0, 0.6, 0.15)
end

local settingsCategory

local function MinutesLabel(minutes)
    return minutes .. "m"
end

local function RegisterSettings()
    EnsureDB()
    if not (Settings and Settings.VarType and Settings.RegisterVerticalLayoutCategory
            and Settings.RegisterProxySetting and Settings.RegisterAddOnSetting
            and Settings.CreateSliderOptions and Settings.CreateSlider and Settings.CreateCheckbox
            and Settings.RegisterAddOnCategory) then
        return
    end
    local categoryCreated, category = pcall(Settings.RegisterVerticalLayoutCategory, ADDON_NAME)
    if not categoryCreated or not category then return end
    settingsCategory = category
    local intervalCreated, intervalSetting = pcall(Settings.RegisterProxySetting, category,
        ADDON_NAME .. ".minutesBetweenReminders", Settings.VarType.Number, "Minutes between reminders",
        DEFAULT_INTERVAL_MINUTES, GetInterval, SetInterval)
    if intervalCreated and intervalSetting then
        local optionsCreated, sliderOptions = pcall(Settings.CreateSliderOptions, MIN_INTERVAL_MINUTES, MAX_INTERVAL_MINUTES, 1)
        if optionsCreated and sliderOptions then
            pcall(function() sliderOptions:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, MinutesLabel) end)
            pcall(Settings.CreateSlider, category, intervalSetting, sliderOptions, "Minimum minutes between reminders")
        end
    end
    local function RegisterGroup(needsBagScan, header)
        if Settings.RegisterInitializer and CreateSettingsListSectionHeaderInitializer then
            pcall(Settings.RegisterInitializer, category, CreateSettingsListSectionHeaderInitializer(header))
        end
        for _, reminderCategory in ipairs(CATEGORIES) do
            if ClassApplicable(reminderCategory) and (reminderCategory.needsBagScan == true) == needsBagScan then
                local created, categorySetting = pcall(Settings.RegisterAddOnSetting, category,
                    ADDON_NAME .. ".categories." .. reminderCategory.id, reminderCategory.id,
                    BuffReminderDB.categories, type(true), reminderCategory.label, true)
                if created and categorySetting then
                    pcall(Settings.CreateCheckbox, category, categorySetting)
                end
            end
        end
    end
    RegisterGroup(false, "Self Buffs")
    RegisterGroup(true, "Inventory")
    pcall(Settings.RegisterAddOnCategory, category)
end

local function OpenSettings()
    if settingsCategory and Settings and Settings.OpenToCategory
            and pcall(Settings.OpenToCategory, settingsCategory.ID) then
        return
    end
    ChatMessage("Buff Reminder: options page unavailable; edit BuffReminderDB instead.")
end

CATEGORIES = {
    {
        id = "food",
        label = "Food (Well Fed)",
        check = function(_, state)
            return FindActiveName(FOOD_BUFF_NAMES, state.auraNames) == nil and "food" or nil
        end,
    },
    {
        id = "classbuffs",
        label = "Class buffs",
        check = function(_, state)
            local missing = {}
            for _, family in ipairs(classFamilies) do
                if FamilyIsKnown(family) and FamilyRoleActive(family)
                        and not FamilyMatch(family, state.auraIds, state.auraNames) then
                    table.insert(missing, family.label)
                end
            end
            return #missing > 0 and table.concat(missing, "/") or nil
        end,
    },
    {
        id = "shadowprotection",
        label = "Shadow Protection (Priest only)",
        classes = { "PRIEST" },
        check = function(_, state)
            if not FamilyIsKnown(SHADOW_PROTECTION_FAMILY) then return nil end
            return MissingFamily(SHADOW_PROTECTION_FAMILY, state) and "shadow protection" or nil
        end,
    },
    {
        id = "aspect",
        label = "Aspect (Hunter only)",
        classes = { "HUNTER" },
        check = function(_, state)
            return MissingFamily(ASPECT_FAMILY, state) and "aspect" or nil
        end,
    },
    {
        id = "tracking",
        label = "Tracking (Hunter/Miner/Herbalist)",
        check = function(_, state)
            return TrackingApplies() and MissingFamily(TRACKING_FAMILY, state) and "tracking" or nil
        end,
    },
    {
        id = "poisons",
        label = "Poisons (Rogue only)",
        classes = { "ROGUE" },
        needsWeaponEnchant = true,
        check = function(_, state)
            if not HasSlotItem(INVENTORY_SLOT_MAIN_HAND) then return nil end
            local levelReadable, level = pcall(UnitLevel, "player")
            if not levelReadable or (type(level) == "number" and level < POISON_MIN_LEVEL) then return nil end
            if state.mainHandEnchanted == false
                    or (HasSlotItem(INVENTORY_SLOT_OFF_HAND) and state.offHandEnchanted == false) then
                return "poison"
            end
            return nil
        end,
    },
    {
        id = "weaponconsumables",
        label = "Weapon stones, oils and imbues",
        needsWeaponEnchant = true,
        needsWeaponDetails = true,
        needsBagScan = true,
        check = function(_, state)
            local names, seen = {}, {}
            for _, slotId in ipairs({ INVENTORY_SLOT_MAIN_HAND, INVENTORY_SLOT_OFF_HAND }) do
                local weapon = state.equippedWeapons[slotId]
                local enchanted = slotId == INVENTORY_SLOT_MAIN_HAND and state.mainHandEnchanted or state.offHandEnchanted
                if enchanted == false and weapon and weapon.isWeapon and (weapon.sharp or weapon.blunt) then
                    for _, itemName in ipairs(WeaponConsumablesFor(state, weapon)) do
                        if not seen[itemName] then
                            seen[itemName] = true
                            table.insert(names, itemName)
                            if #names >= MAX_PIECE_LABELS then break end
                        end
                    end
                end
            end
            return #names > 0 and table.concat(names, "/") or nil
        end,
    },
    {
        id = "scrolls",
        label = "Scrolls",
        needsBagScan = true,
        check = function(_, state)
            return BaggedNames(state, scrollFamilyByItemName, function(scrollFamily)
                return FamilyMatch(scrollFamily, state.auraIds, state.auraNames) == nil
                    and FindActiveName(scrollFamily.overrideNames, state.auraNames) == nil
            end)
        end,
    },
    {
        id = "elixirsflasks",
        label = "Elixirs and flasks",
        needsBagScan = true,
        check = function(_, state)
            local flaskActive = false
            local coveredByClassBuff, activeItemLevel = {}, {}
            for stat, buffNames in pairs(STAT_CLASS_BUFFS) do
                coveredByClassBuff[stat] = FindActiveName(buffNames, state.auraNames) ~= nil
            end
            local function NoteActive(active)
                if not active then return end
                if active.flask then
                    flaskActive = true
                else
                    for _, stat in ipairs(active.stats) do
                        activeItemLevel[stat] = math.max(activeItemLevel[stat] or 0, active.itemLevel)
                    end
                end
            end
            for auraName in pairs(state.auraNames) do
                NoteActive(elixirByName[auraName] or elixirByBuffName[auraName])
            end
            for spellId in pairs(state.auraIds) do
                NoteActive(elixirByBuffId[spellId])
            end
            return BaggedNames(state, elixirByName, function(elixir)
                if elixir.flask then return not flaskActive end
                for _, stat in ipairs(elixir.stats) do
                    if not coveredByClassBuff[stat] and (activeItemLevel[stat] or 0) < elixir.itemLevel then
                        return true
                    end
                end
                return false
            end)
        end,
    },
    {
        id = "campfire",
        label = "Campfire buffs",
        check = function(_, state)
            return MissingFamily(CAMPFIRE_AURA_FAMILY, state) and "campfire" or nil
        end,
    },
    {
        id = "companionpet",
        label = "Companion pet",
        ownLine = true,
        check = function()
            return MissingCompanionPetPiece()
        end,
    },
    {
        id = "familiars",
        label = "Familiar scrolls (Mage only)",
        classes = { "MAGE" },
        needsBagScan = true,
        check = function(_, state)
            local activeStrength = 0
            for auraName in pairs(state.auraNames) do
                local activeRecipe = familiarRecipesByAuraName[auraName]
                if activeRecipe then activeStrength = math.max(activeStrength, activeRecipe.strength) end
            end
            return BaggedNames(state, familiarRecipesByScrollName, function(familiarRecipe)
                return activeStrength < familiarRecipe.strength
            end)
        end,
    },
}

frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(_, event)
    if event ~= "PLAYER_LOGIN" then return end
    local classReadable, resolvedClass = pcall(function() return select(2, UnitClass("player")) end)
    playerClass = classReadable and resolvedClass or nil
    classFamilies = (playerClass and CLASS_BUFF_FAMILIES[playerClass]) or {}
    EnsureDB()
    ChatMessage(STARTUP_MESSAGE)
    RegisterSettings()
    pollLeft = FIRST_CHECK_DELAY_SECONDS
end)

frame:SetScript("OnUpdate", function(_, elapsed)
    pollLeft = pollLeft - (elapsed or 0)
    if pollLeft > 0 then return end
    pollLeft = POLL_INTERVAL_SECONDS
    MaybeRemind()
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
    local state, dead = CollectState()
    if dead then
        ChatMessage("Buff Reminder: dead or ghost; buffs are hidden.")
        return
    end
    if not state then
        ChatMessage("Buff Reminder: aura data unreadable right now (combat / secret values).")
        return
    end
    for _, category in ipairs(CATEGORIES) do
        local prefix = "Buff Reminder: " .. category.label .. " - "
        if not ClassApplicable(category) then
            ChatMessage(prefix .. "wrong class.")
        elseif not GetCategoryEnabled(category) then
            ChatMessage(prefix .. "disabled.")
        else
            local checked, label = pcall(category.check, category, state)
            if checked and label then
                ChatMessage(prefix .. "MISSING (" .. label .. ").")
            elseif checked then
                ChatMessage(prefix .. "present or not applicable.")
            else
                ChatMessage(prefix .. "check failed.")
            end
        end
    end
end
