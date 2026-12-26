local MaximumPlayerLevel = 60

local GrindTargets = {
    { name = "Kobolds", zone = "Elwynn Forest", minLevel = 3, maxLevel = 8, cloth = "Linen" },
    { name = "Riverpaw gnolls", zone = "Westfall", minLevel = 11, maxLevel = 20, cloth = "Wool" },
    { name = "Mosshide gnolls", zone = "Wetlands", minLevel = 22, maxLevel = 25, cloth = "Wool" },
    { name = "Whelps", zone = "Wetlands", minLevel = 23, maxLevel = 27, pet = "Tiny Crimson Whelpling" },
    { name = "Syndicate", zone = "Alterac Mountains", minLevel = 30, maxLevel = 35, cloth = "Silk", rep = "Ravenholdt" },
    { name = "Dalaran mages", zone = "Alterac Mountains", minLevel = 31, maxLevel = 35, pet = "Black Tabby", hordeOnly = true },
    { name = "Magram centaurs", zone = "Desolace", minLevel = 32, maxLevel = 41, rep = "Gelkis" },
    { name = "Gelkis centaurs", zone = "Desolace", minLevel = 32, maxLevel = 41, rep = "Magram" },
    { name = "Bloodscalp trolls", zone = "Stranglethorn Vale", minLevel = 34, maxLevel = 37, cloth = "Silk" },
    { name = "Dreaming Whelps", zone = "Swamp of Sorrows", minLevel = 35, maxLevel = 36, pet = "Tiny Emerald Whelpling" },
    { name = "Scalding Whelps", zone = "Badlands", minLevel = 41, maxLevel = 43, pet = "Dark Whelpling" },
    { name = "Bloodsail pirates", zone = "Stranglethorn Vale", minLevel = 41, maxLevel = 44, pet = "Hyacinth Macaw" },
    { name = "Wastewander bandits", zone = "Tanaris", minLevel = 41, maxLevel = 46, cloth = "Mageweave" },
    { name = "Searing Whelps", zone = "Dustwallow Marsh", minLevel = 42, maxLevel = 43, pet = "Dark Whelpling" },
    { name = "Deadwood Furbolgs", zone = "Felwood", minLevel = 48, maxLevel = 55, rep = "Timbermaw Hold", cloth = "Mageweave" },
    { name = "Oozes", zone = "Felwood", minLevel = 49, maxLevel = 53, pet = "Disgusting Oozeling (Oozing Bag)" },
    { name = "Scourge undead", zone = "Western Plaguelands", minLevel = 50, maxLevel = 57, rep = "Argent Dawn", cloth = "Runecloth" },
    { name = "Winterfall Furbolgs", zone = "Winterspring", minLevel = 53, maxLevel = 58, rep = "Timbermaw Hold", cloth = "Runecloth" },
    { name = "Scourge undead", zone = "Eastern Plaguelands", minLevel = 53, maxLevel = 60, rep = "Argent Dawn", cloth = "Runecloth" },
    { name = "Cobalt Whelps", zone = "Winterspring", minLevel = 54, maxLevel = 56, pet = "Azure Whelpling" },
    { name = "Oozes", zone = "Eastern Plaguelands", minLevel = 54, maxLevel = 57, pet = "Disgusting Oozeling (Oozing Bag)" },
    { name = "Ashen Acolytes", zone = "Mount Hyjal", minLevel = 56, maxLevel = 57, pet = "Corrupted Kitten" },
    { name = "Twilight cultists", zone = "Silithus", minLevel = 57, maxLevel = 61, rep = "Cenarion Circle" },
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

local function RewardsFor(target, categories)
    local rewards = {}
    if target.rep and categories.rep then
        table.insert(rewards, "rep " .. target.rep)
    end
    if target.cloth and categories.cloth then
        table.insert(rewards, "cloth " .. target.cloth)
    end
    if target.pet and categories.pet then
        table.insert(rewards, "pet " .. target.pet)
    end
    return rewards
end

local function DescribeTarget(target, categories)
    local rewards = RewardsFor(target, categories)
    if target.hordeOnly then
        table.insert(rewards, "Horde only")
    end
    return target.name .. " (" .. target.zone .. ") L" .. target.minLevel .. "-" .. target.maxLevel .. " - " .. table.concat(rewards, ", ")
end

local function IsLevelAppropriate(target, playerLevel)
    return target.maxLevel >= GrayLevel(playerLevel) + 1 and target.minLevel <= playerLevel + 2
end

local function LevelAppropriateTargets(playerLevel, categories)
    local targets = {}
    for _, target in ipairs(GrindTargets) do
        if IsLevelAppropriate(target, playerLevel) and #RewardsFor(target, categories) > 0 then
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
    local targets = LevelAppropriateTargets(playerLevel, GrindWhereDB.categories)
    if #targets == 0 then
        ChatMessage("GrindWhere: nothing to grind at L" .. playerLevel)
        return
    end
    for _, target in ipairs(targets) do
        ChatMessage(DescribeTarget(target, GrindWhereDB.categories), 1.0, 0.6, 0.15)
    end
end

local function EnsureDB()
    if type(GrindWhereDB) ~= "table" then
        GrindWhereDB = {}
    end
    if type(GrindWhereDB.categories) ~= "table" then
        GrindWhereDB.categories = {}
    end
    for _, categoryId in ipairs({ "rep", "cloth", "pet" }) do
        if GrindWhereDB.categories[categoryId] == nil then
            GrindWhereDB.categories[categoryId] = true
        end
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
    local categoryLabels = {
        rep = "Reputation targets",
        cloth = "Cloth targets",
        pet = "Companion pet targets",
    }
    for _, categoryId in ipairs({ "rep", "cloth", "pet" }) do
        local created, categorySetting = pcall(Settings.RegisterAddOnSetting, category,
            "GrindWhere.categories." .. categoryId, categoryId,
            GrindWhereDB.categories, type(true), categoryLabels[categoryId], true)
        if created and categorySetting then
            pcall(Settings.CreateCheckbox, category, categorySetting)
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
