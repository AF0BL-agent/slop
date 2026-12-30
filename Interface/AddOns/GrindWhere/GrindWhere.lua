local MaximumPlayerLevel = 60

local GrindTargets = {
    { name = "Kobolds", zone = "Elwynn Forest", minLevel = 3, maxLevel = 8, cloth = "Linen" },
    { name = "Duskbats", zone = "Tirisfal Glades", minLevel = 6, maxLevel = 9, cookingDrops = { { stat = "intellect", item = "Meaty Bat Wing" } } },
    { name = "Riverpaw gnolls", zone = "Westfall", minLevel = 11, maxLevel = 20, cloth = "Wool", patternDrops = { { profession = "blacksmithing", item = "Runed Copper Breastplate" } } },
    { name = "Savannah lions", zone = "The Barrens", minLevel = 11, maxLevel = 18, darkmoon = "Small Furry Paw" },
    { name = "Moonstalkers", zone = "Ashenvale", minLevel = 14, maxLevel = 20, darkmoon = "Small Furry Paw" },
    { name = "Stags", zone = "Ashenvale", minLevel = 18, maxLevel = 27, cookingDrops = { { stat = "strength", item = "Stag Meat" } } },
    { name = "Gray bears", zone = "Hillsbrad Foothills", minLevel = 21, maxLevel = 26, darkmoon = "Torn Bear Pelt", cookingDrops = { { stat = "strength", item = "Big Bear Meat" } } },
    { name = "Mosshide gnolls", zone = "Wetlands", minLevel = 22, maxLevel = 25, cloth = "Wool" },
    { name = "Whelps", zone = "Wetlands", minLevel = 23, maxLevel = 27, pet = "Tiny Crimson Whelpling", cookingDrops = { { stat = "spirit", item = "Small Flame Sac" } } },
    { name = "Ashenvale bears", zone = "Ashenvale", minLevel = 21, maxLevel = 30, darkmoon = "Torn Bear Pelt", cookingDrops = { { stat = "strength", item = "Big Bear Meat" } } },
    { name = "Snapjaws", zone = "Hillsbrad Foothills", minLevel = 30, maxLevel = 31, cookingDrops = { { stat = "stamina", item = "Turtle Meat" } } },
    { name = "Bonepaw hyenas", zone = "Desolace", minLevel = 30, maxLevel = 38, darkmoon = "Soft Bushy Tail" },
    { name = "Jungle predators", zone = "Stranglethorn Vale", minLevel = 30, maxLevel = 41, cookingDrops = { { stat = "spirit", item = "Wicked Claw" }, { stat = "agility", item = "Tiger Meat" }, { stat = "intellect", item = "Raptor Flesh" } } },
    { name = "Syndicate", zone = "Alterac Mountains", minLevel = 30, maxLevel = 35, cloth = "Silk", rep = "Ravenholdt" },
    { name = "Dalaran mages", zone = "Alterac Mountains", minLevel = 31, maxLevel = 35, pet = "Black Tabby", hordeOnly = true },
    { name = "Mesa buzzards", zone = "Arathi Highlands", minLevel = 31, maxLevel = 38, cookingDrops = { { stat = "intellect", item = "Buzzard Wing" } } },
    { name = "Magram centaurs", zone = "Desolace", minLevel = 32, maxLevel = 41, rep = "Gelkis", patternDrops = { { profession = "engineering", item = "Craftsman's Monocle" } } },
    { name = "Gelkis centaurs", zone = "Desolace", minLevel = 32, maxLevel = 41, rep = "Magram" },
    { name = "Bloodscalp trolls", zone = "Stranglethorn Vale", minLevel = 34, maxLevel = 37, cloth = "Silk", patternDrops = { { profession = "tailoring", item = "Shadow Hood" } } },
    { name = "Dreaming Whelps", zone = "Swamp of Sorrows", minLevel = 35, maxLevel = 36, pet = "Tiny Emerald Whelpling", cookingDrops = { { stat = "spirit", item = "Small Flame Sac" } } },
    { name = "Crag coyotes", zone = "Badlands", minLevel = 35, maxLevel = 40, darkmoon = "Soft Bushy Tail", cookingDrops = { { stat = "agility", item = "Red Wolf Meat" } } },
    { name = "Swamp spiders", zone = "Swamp of Sorrows", minLevel = 36, maxLevel = 41, cookingDrops = { { stat = "stamina", item = "White Spider Meat" } } },
    { name = "Scalding Whelps", zone = "Badlands", minLevel = 41, maxLevel = 43, pet = "Dark Whelpling" },
    { name = "Bloodsail pirates", zone = "Stranglethorn Vale", minLevel = 41, maxLevel = 44, pet = "Hyacinth Macaw" },
    { name = "Skullsplitter trolls", zone = "Stranglethorn Vale", minLevel = 41, maxLevel = 44, patternDrops = { { profession = "alchemy", item = "Limited Invulnerability Potion" } } },
    { name = "Wastewander bandits", zone = "Tanaris", minLevel = 41, maxLevel = 46, cloth = "Mageweave", patternDrops = { { profession = "leatherworking", item = "Tough Scorpid Breastplate" } } },
    { name = "Rocs", zone = "Tanaris", minLevel = 41, maxLevel = 49, darkmoon = "Vibrant Plume", cookingDrops = { { stat = "stamina", item = "Giant Egg" } } },
    { name = "Marsh murlocs", zone = "Swamp of Sorrows", minLevel = 41, maxLevel = 45, cookingDrops = { { stat = "spellpower", item = "Raw Spotted Yellowtail" } } },
    { name = "Owlbeasts", zone = "The Hinterlands", minLevel = 42, maxLevel = 47, darkmoon = "Vibrant Plume", cookingDrops = { { stat = "stamina", item = "Giant Egg" } } },
    { name = "Searing Whelps", zone = "Dustwallow Marsh", minLevel = 42, maxLevel = 43, pet = "Dark Whelpling" },
    { name = "Oozes", zone = "Un'Goro Crater", minLevel = 48, maxLevel = 54, patternDrops = { { profession = "leatherworking", item = "Devilsaur Leggings" } } },
    { name = "Deadwood Furbolgs", zone = "Felwood", minLevel = 48, maxLevel = 55, rep = "Timbermaw Hold", cloth = "Mageweave" },
    { name = "Oozes", zone = "Felwood", minLevel = 49, maxLevel = 53, pet = "Disgusting Oozeling (Oozing Bag)" },
    { name = "Jadefire satyrs", zone = "Felwood", minLevel = 50, maxLevel = 51, patternDrops = { { profession = "alchemy", item = "Elixir of the Mongoose" } } },
    { name = "Carrion Vultures", zone = "Western Plaguelands", minLevel = 50, maxLevel = 52, darkmoon = "Vibrant Plume", cookingDrops = { { stat = "stamina", item = "Giant Egg" }, { stat = "intellect", item = "Buzzard Wing" } } },
    { name = "Scourge undead", zone = "Western Plaguelands", minLevel = 50, maxLevel = 57, rep = "Argent Dawn", cloth = "Runecloth", cookingDrops = { { stat = "healingpower", item = "Sungrass" } }, patternDrops = { { profession = "blacksmithing", item = "Thorium Bracers" }, { profession = "engineering", item = "Thorium Shells" } } },
    { name = "Lurkers", zone = "Western Plaguelands", minLevel = 50, maxLevel = 55, cookingDrops = { { stat = "stamina", item = "White Spider Meat" } } },
    { name = "Diseased wolves", zone = "Western Plaguelands", minLevel = 53, maxLevel = 54, cookingDrops = { { stat = "healingpower", item = "Mountain Silversage" }, { stat = "agility", item = "Red Wolf Meat" } } },
    { name = "Winterfall Furbolgs", zone = "Winterspring", minLevel = 53, maxLevel = 58, rep = "Timbermaw Hold", cloth = "Runecloth", patternDrops = { { profession = "engineering", item = "Arcane Bomb" }, { profession = "leatherworking", item = "Frostsaber Leggings" } } },
    { name = "Plaguebats", zone = "Eastern Plaguelands", minLevel = 53, maxLevel = 58, darkmoon = "Evil Bat Eye" },
    { name = "Scourge undead", zone = "Eastern Plaguelands", minLevel = 53, maxLevel = 60, rep = "Argent Dawn", cloth = "Runecloth", patternDrops = { { profession = "engineering", item = "Flawless Arcanite Rifle" } } },
    { name = "Cobalt Whelps", zone = "Winterspring", minLevel = 54, maxLevel = 56, pet = "Azure Whelpling" },
    { name = "Oozes", zone = "Eastern Plaguelands", minLevel = 54, maxLevel = 57, pet = "Disgusting Oozeling (Oozing Bag)" },
    { name = "Firetail scorpids", zone = "Burning Steppes", minLevel = 52, maxLevel = 57, darkmoon = "Glowing Scorpid Blood" },
    { name = "Vile Slimes & Decaying Horrors", zone = "Western Plaguelands", minLevel = 54, maxLevel = 57, cookingDrops = { { stat = "healingpower", item = "Mountain Silversage" } } },
    { name = "Stonelash scorpids", zone = "Silithus", minLevel = 54, maxLevel = 58, darkmoon = "Glowing Scorpid Blood" },
    { name = "Blackrock orcs", zone = "Burning Steppes", minLevel = 55, maxLevel = 58, patternDrops = { { profession = "leatherworking", item = "Heavy Scorpid Leggings" } } },
    { name = "Anguished Highborne", zone = "Winterspring", minLevel = 55, maxLevel = 56, patternDrops = { { profession = "enchanting", item = "Enchant Weapon - Icy Chill" } } },
    { name = "Dredge worms", zone = "Silithus", minLevel = 55, maxLevel = 58, cookingDrops = { { stat = "strength", item = "Sandworm Meat" } } },
    { name = "Ashen Acolytes", zone = "Mount Hyjal", minLevel = 56, maxLevel = 57, pet = "Corrupted Kitten" },
    { name = "Scarlet Spellbinders", zone = "Western Plaguelands", minLevel = 57, maxLevel = 58, patternDrops = { { profession = "enchanting", item = "Enchant Weapon - Crusader" } } },
    { name = "Twilight cultists", zone = "Silithus", minLevel = 57, maxLevel = 61, rep = "Cenarion Circle", patternDrops = { { profession = "tailoring", item = "Runed Stygian Leggings" } } },
}

local CategoryKeys = { "rep", "cloth", "pet", "darkmoon" }
local CategoryDefaults = { rep = true, cloth = true, pet = true, darkmoon = true }
local CategoryLabels = {
    rep = "Reputation targets",
    cloth = "Cloth targets",
    pet = "Companion pet targets",
    darkmoon = "Darkmoon drops",
}

local CookingKeys = { "spirit", "stamina", "spellpower", "attackpower", "healingpower", "strength", "agility", "intellect" }
local CookingDefaults = { spirit = false, stamina = false, spellpower = true, attackpower = true, healingpower = true, strength = false, agility = false, intellect = false }
local CookingLabels = {
    spirit = "Cooking: spirit",
    stamina = "Cooking: stamina",
    spellpower = "Cooking: spellpower",
    attackpower = "Cooking: attack power (only fishing)",
    healingpower = "Cooking: healing power",
    strength = "Cooking: strength",
    agility = "Cooking: agility",
    intellect = "Cooking: intellect",
}

local PatternKeys = { "alchemy", "blacksmithing", "enchanting", "engineering", "leatherworking", "tailoring" }
local PatternDefaults = { alchemy = true, blacksmithing = true, enchanting = true, engineering = true, leatherworking = true, tailoring = true }
local PatternLabels = {
    alchemy = "Patterns: alchemy",
    blacksmithing = "Patterns: blacksmithing",
    enchanting = "Patterns: enchanting",
    engineering = "Patterns: engineering",
    leatherworking = "Patterns: leatherworking",
    tailoring = "Patterns: tailoring",
}

local function GrayLevel(playerLevel)
    if playerLevel <= 5 then
        return 0
    end
    if playerLevel <= 39 then
        return playerLevel - 5 - math.floor(playerLevel / 10)
    end
    if playerLevel <= 59 then
        return playerLevel - 1 - math.floor(playerLevel / 5)
    end
    return playerLevel - 9
end

local function RewardsFor(target, db)
    local rewards = {}
    local categories = db.categories
    if target.rep and categories.rep then
        table.insert(rewards, "rep " .. target.rep)
    end
    if target.cloth and categories.cloth then
        table.insert(rewards, "cloth " .. target.cloth)
    end
    if target.pet and categories.pet then
        table.insert(rewards, "pet " .. target.pet)
    end
    if target.darkmoon and categories.darkmoon then
        table.insert(rewards, "darkmoon " .. target.darkmoon)
    end
    local cooking = db.cooking
    if type(cooking) == "table" and type(target.cookingDrops) == "table" then
        for _, drop in ipairs(target.cookingDrops) do
            if cooking[drop.stat] then
                table.insert(rewards, "cooking " .. drop.item)
            end
        end
    end
    local patterns = db.patterns
    if type(patterns) == "table" and type(target.patternDrops) == "table" then
        for _, drop in ipairs(target.patternDrops) do
            if patterns[drop.profession] then
                table.insert(rewards, "pattern " .. drop.item)
            end
        end
    end
    return rewards
end

local function DescribeTarget(target, db)
    local rewards = RewardsFor(target, db)
    if target.hordeOnly then
        table.insert(rewards, "Horde only")
    end
    return target.name .. " (" .. target.zone .. ") L" .. target.minLevel .. "-" .. target.maxLevel .. " - " .. table.concat(rewards, ", ")
end

local function IsLevelAppropriate(target, playerLevel)
    return target.maxLevel >= GrayLevel(playerLevel) + 1 and target.minLevel <= playerLevel + 2
end

local function LevelAppropriateTargets(playerLevel, db)
    local targets = {}
    for _, target in ipairs(GrindTargets) do
        if IsLevelAppropriate(target, playerLevel) and #RewardsFor(target, db) > 0 then
            table.insert(targets, target)
        end
    end
    return targets
end

local function ChatMessage(text, red, green, blue)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage(text, red, green, blue)
    else
        print(text)
    end
end

local function SecretValue(value)
    if issecretvalue then
        local readable, secret = pcall(issecretvalue, value)
        return readable and secret
    end
    return false
end

local function ListTargets()
    if type(GrindWhereDB) ~= "table" or type(GrindWhereDB.categories) ~= "table" then
        ChatMessage("GrindWhere: not initialized yet (log in first).")
        return
    end
    local readable, playerLevel = pcall(UnitLevel, "player")
    if not readable or type(playerLevel) ~= "number" or SecretValue(playerLevel) then
        ChatMessage("GrindWhere: player level unreadable right now")
        return
    end
    if playerLevel > MaximumPlayerLevel then
        playerLevel = MaximumPlayerLevel
    end
    local targets = LevelAppropriateTargets(playerLevel, GrindWhereDB)
    if #targets == 0 then
        ChatMessage("GrindWhere: nothing to grind at L" .. playerLevel)
        return
    end
    for _, target in ipairs(targets) do
        ChatMessage(DescribeTarget(target, GrindWhereDB), 1.0, 0.6, 0.15)
    end
end

local function EnsureDB()
    if type(GrindWhereDB) ~= "table" then
        GrindWhereDB = {}
    end
    if type(GrindWhereDB.categories) ~= "table" then
        GrindWhereDB.categories = {}
    end
    if type(GrindWhereDB.cooking) ~= "table" then
        GrindWhereDB.cooking = {}
    end
    if type(GrindWhereDB.patterns) ~= "table" then
        GrindWhereDB.patterns = {}
    end
    for _, categoryId in ipairs(CategoryKeys) do
        if GrindWhereDB.categories[categoryId] == nil then
            GrindWhereDB.categories[categoryId] = CategoryDefaults[categoryId]
        end
    end
    for _, statId in ipairs(CookingKeys) do
        if GrindWhereDB.cooking[statId] == nil then
            GrindWhereDB.cooking[statId] = CookingDefaults[statId]
        end
    end
    for _, professionId in ipairs(PatternKeys) do
        if GrindWhereDB.patterns[professionId] == nil then
            GrindWhereDB.patterns[professionId] = PatternDefaults[professionId]
        end
    end
end

local function LockCheckbox(checkboxInitializer)
    if checkboxInitializer and checkboxInitializer.AddModifyPredicate then
        pcall(checkboxInitializer.AddModifyPredicate, checkboxInitializer, function()
            return false
        end)
    end
end

local settingsCategory

local function RegisterSettings()
    if not (Settings and Settings.RegisterVerticalLayoutCategory
            and Settings.RegisterAddOnSetting and Settings.CreateCheckbox
            and Settings.RegisterAddOnCategory) then
        return
    end
    local categoryCreated, category = pcall(Settings.RegisterVerticalLayoutCategory, "GrindWhere")
    if not categoryCreated or not category then
        return
    end
    settingsCategory = category
    local sections = {
        { variablePrefix = "GrindWhere.categories.", keys = CategoryKeys, defaults = CategoryDefaults, labels = CategoryLabels, dbTable = GrindWhereDB.categories },
        { variablePrefix = "GrindWhere.cooking.", keys = CookingKeys, defaults = CookingDefaults, labels = CookingLabels, dbTable = GrindWhereDB.cooking, lockedKeys = { attackpower = true } },
        { variablePrefix = "GrindWhere.patterns.", keys = PatternKeys, defaults = PatternDefaults, labels = PatternLabels, dbTable = GrindWhereDB.patterns },
    }
    for _, section in ipairs(sections) do
        for _, key in ipairs(section.keys) do
            local created, categorySetting = pcall(Settings.RegisterAddOnSetting, category,
                section.variablePrefix .. key, key,
                section.dbTable, type(true), section.labels[key], section.defaults[key])
            if created and categorySetting then
                local checkboxCreated, checkboxInitializer = pcall(Settings.CreateCheckbox, category, categorySetting)
                if checkboxCreated and checkboxInitializer and section.lockedKeys and section.lockedKeys[key] then
                    LockCheckbox(checkboxInitializer)
                end
            end
        end
    end
    pcall(Settings.RegisterAddOnCategory, category)
end

local function OpenSettings()
    if settingsCategory and Settings and Settings.OpenToCategory
            and pcall(Settings.OpenToCategory, settingsCategory.ID) then
        return
    end
    ChatMessage("GrindWhere: options page unavailable; edit GrindWhereDB instead.")
end

local frame = CreateFrame("Frame", "GrindWhereFrame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(_, event)
    if event ~= "PLAYER_LOGIN" then
        return
    end
    EnsureDB()
    RegisterSettings()
end)

SLASH_GRINDWHERE1 = "/grind"
SLASH_GRINDWHERE2 = "/grindwhere"
SlashCmdList["GRINDWHERE"] = function(message)
    local argument = string.lower(message or "")
    if argument == "options" then
        OpenSettings()
        return
    end
    ListTargets()
end
