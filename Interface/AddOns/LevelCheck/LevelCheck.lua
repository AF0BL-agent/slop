local MaximumPlayerLevel = 60

local InstanceBosses = {
    { abbreviation = "RFC", name = "Ragefire Chasm", finalBossName = "Bazzalan", finalBossLevel = 16, aliases = { "rfc", "ragefire" } },
    { abbreviation = "WC", name = "Wailing Caverns", finalBossName = "Mutanus the Devourer", finalBossLevel = 22, aliases = { "wc", "wailing" } },
    { abbreviation = "VC", name = "The Deadmines", finalBossName = "Edwin VanCleef", finalBossLevel = 21, aliases = { "vc", "dm", "deadmines" } },
    { abbreviation = "SFK", name = "Shadowfang Keep", finalBossName = "Archmage Arugal", finalBossLevel = 24, aliases = { "sfk", "shadowfang" } },
    { abbreviation = "BFD", name = "Blackfathom Deeps", finalBossName = "Aku'mai", finalBossLevel = 28, aliases = { "bfd", "blackfathom" } },
    { abbreviation = "Stocks", name = "The Stockade", finalBossName = "Bazil Thredd", finalBossLevel = 29, aliases = { "stocks", "stockade", "stormwindstockade" } },
    { abbreviation = "Gnomer", name = "Gnomeregan", finalBossName = "Mekgineer Thermaplugg", finalBossLevel = 34, aliases = { "gnomer" } },
    { abbreviation = "RFK", name = "Razorfen Kraul", finalBossName = "Charlga Razorflank", finalBossLevel = 33, aliases = { "rfk", "kraul" } },
    { abbreviation = "SM GY", name = "Scarlet Monastery: Graveyard", finalBossName = "Bloodmage Thalnos", finalBossLevel = 34, aliases = { "smgy", "smgraveyard", "gy" } },
    { abbreviation = "SM Lib", name = "Scarlet Monastery: Library", finalBossName = "Arcanist Doan", finalBossLevel = 37, aliases = { "smlib", "smlibrary", "lib" } },
    { abbreviation = "SM Arm", name = "Scarlet Monastery: Armory", finalBossName = "Herod", finalBossLevel = 40, aliases = { "smarm", "smarmory", "arm" } },
    { abbreviation = "SM Cath", name = "Scarlet Monastery: Cathedral", finalBossName = "High Inquisitor Whitemane", finalBossLevel = 42, aliases = { "smcath", "smcathedral", "cath" } },
    { abbreviation = "RFD", name = "Razorfen Downs", finalBossName = "Amnennar the Coldbringer", finalBossLevel = 41, aliases = { "rfd" } },
    { abbreviation = "Ulda", name = "Uldaman", finalBossName = "Archaedas", finalBossLevel = 47, aliases = { "ulda" } },
    { abbreviation = "ZF", name = "Zul'Farrak", finalBossName = "Chief Ukorz Sandscalp", finalBossLevel = 48, aliases = { "zf" } },
    { abbreviation = "Mara", name = "Maraudon", finalBossName = "Princess Theradras", finalBossLevel = 51, aliases = { "mara" } },
    { abbreviation = "ST", name = "Sunken Temple", finalBossName = "Shade of Eranikus", finalBossLevel = 55, aliases = { "st", "temple", "atalhakkar" } },
    { abbreviation = "BRD", name = "Blackrock Depths", finalBossName = "Emperor Dagran Thaurissan", finalBossLevel = 59, aliases = { "brd" } },
    { abbreviation = "DME", name = "Dire Maul: East", finalBossName = "Alzzin the Wildshaper", finalBossLevel = 58, aliases = { "dme" } },
    { abbreviation = "DMN", name = "Dire Maul: North", finalBossName = "King Gordok", finalBossLevel = 62, aliases = { "dmn" } },
    { abbreviation = "DMW", name = "Dire Maul: West", finalBossName = "Prince Tortheldrin", finalBossLevel = 61, aliases = { "dmw" } },
    { abbreviation = "LBRS", name = "Lower Blackrock Spire", finalBossName = "Overlord Wyrmthalak", finalBossLevel = 60, aliases = { "lbrs" } },
    { abbreviation = "UBRS", name = "Upper Blackrock Spire", finalBossName = "General Drakkisath", finalBossLevel = 62, aliases = { "ubrs" } },
    { abbreviation = "Scholo", name = "Scholomance", finalBossName = "Darkmaster Gandling", finalBossLevel = 61, aliases = { "scholo" } },
    { abbreviation = "Strat Main", name = "Stratholme: Living", finalBossName = "Balnazzar", finalBossLevel = 62, aliases = { "stratmaingate", "stratlive", "living" } },
    { abbreviation = "Strat UD", name = "Stratholme: Undead", finalBossName = "Baron Rivendare", finalBossLevel = 62, aliases = { "stratservicegate", "stratud", "undead" } },
    { abbreviation = "HoT", name = "Hall of Thanes", finalBossName = "Durgen Dirgehammer", finalBossLevel = 16, aliases = { "hot", "hallofthanes", "thanes" } },
    { abbreviation = "RoL", name = "Ruins of Lordaeron", finalBossName = "Rath'mael", finalBossLevel = 20, aliases = { "rol", "ruins", "lordaeron" } },
    { abbreviation = "ESW", name = "Excavation Site: Wetlands", finalBossName = "Relic Guardian", finalBossLevel = 31, aliases = { "esw", "excavation", "wetlands" } },
    { abbreviation = "CoD", name = "City of Dalaran", finalBossName = "Shade of the Archmage", finalBossLevel = 33, aliases = { "cod", "dalaran" } },
    { abbreviation = "TDC", name = "The Drowned City", finalBossName = "Min'loth the Serpent", aliases = { "tdc", "drowned" } },
    { abbreviation = "KS", name = "Krol'dok Stronghold", finalBossName = "Overlord Mugg", finalBossLevel = 45, aliases = { "kroldok", "mugg" } },
    { abbreviation = "AP", name = "Alcaz Prison", finalBossName = "Blazeroar", finalBossLevel = 53, aliases = { "alcaz", "blazeroar" } },
    { abbreviation = "BMH", name = "Blackmaw Hold", finalBossName = "Varrox Bleakhoof", finalBossLevel = 60, aliases = { "blackmaw", "bmh", "varrox" } },
    { abbreviation = "Shapers", name = "Shaper's Terrace", finalBossName = "Nanaya", finalBossLevel = 62, aliases = { "shapers", "shaper", "terrace" } },
    { abbreviation = "MC", name = "Molten Core", finalBossName = "Ragnaros", aliases = { "mc", "moltencore" } },
    { abbreviation = "BWL", name = "Blackwing Lair", finalBossName = "Nefarian", aliases = { "bwl", "blackwing" } },
    { abbreviation = "ZG", name = "Zul'Gurub", finalBossName = "Hakkar", aliases = { "zg" } },
    { abbreviation = "AQ20", name = "Ruins of Ahn'Qiraj", finalBossName = "Ossirian the Unscarred", aliases = { "aq20", "ruinsaq" } },
    { abbreviation = "AQ40", name = "Temple of Ahn'Qiraj", finalBossName = "C'Thun", aliases = { "aq40", "ahnqiraj" } },
    { abbreviation = "Naxx", name = "Naxxramas", finalBossName = "Kel'Thuzad", aliases = { "naxx" } },
    { abbreviation = "Ony", name = "Onyxia's Lair", finalBossName = "Onyxia", aliases = { "ony", "onyxia" } },
    { abbreviation = "BD", name = "Barrow Deeps", finalBossName = "Sonya Darkhallow", aliases = { "bd", "barrow", "sonya" } },
    { abbreviation = "HS", name = "Hyjal Summit", finalBossName = "The Wild King", aliases = { "hs", "hyjal", "summit", "wildking" } },
    { abbreviation = "WSG", name = "Warsong Gulch", minimumEntryLevel = 10, aliases = { "wsg", "warsong" } },
    { abbreviation = "AB", name = "Arathi Basin", minimumEntryLevel = 20, aliases = { "ab", "arathi" } },
    { abbreviation = "DI", name = "Darkspear Islands", minimumEntryLevel = 30, aliases = { "darkspear" } },
    { abbreviation = "AV", name = "Alterac Valley", minimumEntryLevel = 51, aliases = { "av", "alterac" } },
}

local function LowerAlpha(rawText)
    local normalizedText = rawText:lower():gsub("[^%a%d]", "")
    return normalizedText
end

local ExactAliasMatches = {}

for _, instance in ipairs(InstanceBosses) do
    instance.matchAliases = { LowerAlpha(instance.name) }
    for _, alias in ipairs(instance.aliases) do
        table.insert(instance.matchAliases, alias)
    end
    for _, alias in ipairs(instance.matchAliases) do
        local aliasMatches = ExactAliasMatches[alias]
        if not aliasMatches then
            aliasMatches = {}
            ExactAliasMatches[alias] = aliasMatches
        end
        table.insert(aliasMatches, instance)
    end
end

local function DescribeInstance(instance)
    local namedInstance = instance.abbreviation .. " (" .. instance.name .. ")"
    if instance.minimumEntryLevel then
        return namedInstance .. " suggest L" .. instance.minimumEntryLevel .. "+"
    end
    if not instance.finalBossName then
        return namedInstance .. " final boss unconfirmed"
    end
    if not instance.finalBossLevel then
        return namedInstance .. " boss: " .. instance.finalBossName .. ", level unconfirmed"
    end
    local suggestedLevel = math.min(instance.finalBossLevel - 4, MaximumPlayerLevel)
    local suffix = (suggestedLevel < MaximumPlayerLevel and "+" or "")
    return namedInstance .. " boss: " .. instance.finalBossName .. " L" .. instance.finalBossLevel .. ", suggest L" .. suggestedLevel .. suffix
end

local function FindMatchingInstances(normalizedQuery)
    local exactMatches = ExactAliasMatches[normalizedQuery]
    if exactMatches then
        return exactMatches
    end
    local partialMatches = {}
    for _, instance in ipairs(InstanceBosses) do
        for _, alias in ipairs(instance.matchAliases) do
            if string.find(alias, normalizedQuery, 1, true) then
                table.insert(partialMatches, instance)
                break
            end
        end
    end
    return partialMatches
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

local function RecommendedAbbreviations(playerLevel)
    local abbreviations = {}
    for _, instance in ipairs(InstanceBosses) do
        if instance.finalBossLevel
            and playerLevel >= instance.finalBossLevel - 4
            and playerLevel <= instance.finalBossLevel + 3 then
            table.insert(abbreviations, instance.abbreviation)
        end
    end
    return abbreviations
end

local function RecommendInstances()
    local readable, playerLevel = pcall(UnitLevel, "player")
    if not readable or type(playerLevel) ~= "number" or SecretValue(playerLevel) then
        ChatMessage("LevelCheck: player level unreadable right now")
        return
    end
    local abbreviations = RecommendedAbbreviations(playerLevel)
    if #abbreviations == 0 then
        ChatMessage("LevelCheck: nothing recommended at L" .. playerLevel)
        return
    end
    ChatMessage(table.concat(abbreviations, ", "), 1.0, 0.6, 0.15)
end

SLASH_LEVELCHECK1 = "/levelcheck"
SLASH_LEVELCHECK2 = "/level"
SLASH_LEVELCHECK3 = "/lvl"
SlashCmdList["LEVELCHECK"] = function(message)
    local rawQuery = message or ""
    local normalizedQuery = LowerAlpha(rawQuery)
    if #normalizedQuery == 0 then
        RecommendInstances()
        return
    end
    if #normalizedQuery < 2 then
        ChatMessage("Usage: /lvl instance - e.g. /lvl deadmines")
        return
    end
    local matchingInstances = FindMatchingInstances(normalizedQuery)
    if #matchingInstances == 0 then
        local echoedQuery = #rawQuery > 60 and rawQuery:sub(1, 60) .. "..." or rawQuery
        ChatMessage("LevelCheck: nothing matches " .. echoedQuery .. " - try a shorter name")
        return
    end
    for _, instance in ipairs(matchingInstances) do
        ChatMessage(DescribeInstance(instance), 1.0, 0.6, 0.15)
    end
end
