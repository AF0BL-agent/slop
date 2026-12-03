-- PortbotTrigger -- sidelined: the TOC is empty, so this module never loads.
-- Code below is copied verbatim from the former monolith (chat scanner, WTB
-- alias resolution, ad channels, announcements) for later re-wiring. When wired
-- back in, share state with the core: db, session, portal, playerKey, timers,
-- and the externals SetCurrentCustomer, Customer, DestinationLocked, Activate,
-- TouchActivity, StopPortal, PortalTargetBySpellID/IsTeleportSpell users.
local AddonName = ...

local AutoWakeSeconds = 600
local PollIntervalSeconds = 5
local MinimumAnnounceSeconds = 30
local MaximumAnnounceSeconds = 600
local MinimumWindowSeconds = 30
local MaximumWindowSeconds = 300
local SelfMoveTolerance = 0.5

local ChatPrefix = "|cff69ccf0[Portbot]|r "
local DefaultPriceCopper = 10000
local DefaultAnnounceSeconds = 120
local CountPaymentsWithinSecondsOfPort = 90
local DefaultMessage = "WTS portal {price} from {selfCities} to {cities}"
local DefaultWhisperTemplate = "Portal up to {destination}! Thanks for your business"
local PortalReagent = "Rune of Portals"
local TeleportReagent = "Rune of Teleportation"

local SecretValue = issecretvalue or function(_probedValue) return false end

local PortalTargets = {
    { Name = "Stormwind", Short = "SW", SpellID = 10059, TeleportSpellID = 3561, Level = 40, TeleportLevel = 20, Faction = "alliance",
      MapID = 84, Aliases = { "stormwind", "stormwind city", "sw", "storm" } },
    { Name = "Ironforge", Short = "IF", SpellID = 11416, TeleportSpellID = 3562, Level = 40, TeleportLevel = 20, Faction = "alliance",
      MapID = 87, Aliases = { "ironforge", "if", "irf" } },
    { Name = "Darnassus", Short = "Darn", SpellID = 11419, TeleportSpellID = 3565, Level = 50, TeleportLevel = 30, Faction = "alliance",
      MapID = 89, Aliases = { "darnassus", "darnassus city", "darn", "darn city" } },
    { Name = "Orgrimmar", Short = "Org", SpellID = 11417, TeleportSpellID = 3567, Level = 40, TeleportLevel = 20, Faction = "horde",
      MapID = 85, Aliases = { "orgrimmar", "org", "ogr" } },
    { Name = "Undercity", Short = "UC", SpellID = 11418, TeleportSpellID = 3563, Level = 40, TeleportLevel = 20, Faction = "horde",
      MapID = 90, Aliases = { "undercity", "uc", "ucity" } },
    { Name = "Thunder Bluff", Short = "TB", SpellID = 11420, TeleportSpellID = 3566, Level = 50, TeleportLevel = 30, Faction = "horde",
      MapID = 88, Aliases = { "thunder bluff", "tb", "bluff" } },
}

local function PortalTargetBySpellID(spellID)
    for _, target in ipairs(PortalTargets) do
        if target.SpellID == spellID then return target end
    end
    return nil
end

local function IsTeleportSpell(spellID)
    for _, target in ipairs(PortalTargets) do
        if target.TeleportSpellID == spellID then return true end
    end
    return false
end

local ChatEvents = {
    "CHAT_MSG_CHANNEL", "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_WHISPER",
    "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER",
}
local function PlainNumber(value)
    return not SecretValue(value) and type(value) == "number"
end

local function PlainText(value)
    return not SecretValue(value) and type(value) == "string"
end

local function IsMage()
    local _, classToken = UnitClass("player")
    return not SecretValue(classToken) and classToken == "MAGE"
end

local function IsFortyMage()
    local level = UnitLevel("player")
    return IsMage() and PlainNumber(level) and level >= 40
end

local function ChatMessage(text, red, green, blue)
    if not IsMage() then return end
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage(ChatPrefix .. text, red or 0.82, green or 0.82, blue or 0.82)
    else
        print(ChatPrefix .. text)
    end
end

local function Trim(text)
    return (text or ""):match("^%s*(.-)%s*$")
end

local function FullName(unit)
    local readable, name, suffix = pcall(UnitName, unit)
    if not readable or SecretValue(name) or SecretValue(suffix)
            or not PlainText(name) or name == "" then
        return nil
    end
    if PlainText(suffix) and suffix ~= "" and not name:find(suffix, 1, true) then
        name = name .. " " .. suffix
    end
    return name
end

local function NameKey(name)
    if not PlainText(name) then return nil end
    name = Trim(name)
    if name == "" then return nil end
    return (name:lower():gsub("[%s%-]", ""))
end

local function FormatMoney(copper)
    copper = math.max(0, math.floor((tonumber(copper) or 0) + 0.5))
    local gold = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    local remainder = copper % 100
    if gold > 0 then
        if silver > 0 and remainder > 0 then return string.format("%dg %ds %dc", gold, silver, remainder) end
        if silver > 0 then return string.format("%dg %ds", gold, silver) end
        return gold .. "g"
    elseif silver > 0 then
        if remainder > 0 then return string.format("%ds %dc", silver, remainder) end
        return silver .. "s"
    end
    return remainder .. "c"
end
local function PlayerFaction()
    local firstValue, secondValue = UnitFactionGroup("player")
    for _, value in ipairs({ firstValue, secondValue }) do
        if PlainText(value) then
            local faction = value:lower()
            if faction == "alliance" or faction == "horde" then return faction end
        end
    end
    return nil
end

local function SpellIsKnown(spellID)
    if C_Spell and C_Spell.IsSpellKnown then
        local readable, known = pcall(C_Spell.IsSpellKnown, spellID)
        if readable then return not SecretValue(known) and known == true end
    end
    if C_SpellBook and C_SpellBook.IsSpellKnown then
        local readable, known = pcall(C_SpellBook.IsSpellKnown, spellID)
        if readable then return not SecretValue(known) and known == true end
    end
    if IsSpellKnown then
        local readable, known = pcall(IsSpellKnown, spellID)
        if readable then return not SecretValue(known) and known == true end
    end
    return false
end

local function TargetUsable(target)
    local faction = PlayerFaction()
    if target.Faction and faction ~= target.Faction then return false, "faction" end
    local level = UnitLevel("player")
    if not PlainNumber(level) or level < target.Level then return false, "level" end
    if not SpellIsKnown(target.SpellID) then return false, "untrained" end
    return true
end

-- Self teleports (Teleport: ...) gate on their own, lower level requirement;
-- {selfCities} advertises the cities the mage can reach alone, portal spells aside.
local function TeleportUsable(target)
    local faction = PlayerFaction()
    if target.Faction and faction ~= target.Faction then return false end
    local level = UnitLevel("player")
    if not PlainNumber(level) or level < (target.TeleportLevel or 20) then return false end
    if not SpellIsKnown(target.TeleportSpellID) then return false end
    return true
end

local function UsableTeleportsShort()
    local shorts = {}
    for _, target in ipairs(PortalTargets) do
        if TeleportUsable(target) then shorts[#shorts + 1] = target.Short end
    end
    if #shorts == 0 then return "teleports" end
    return table.concat(shorts, ", ")
end

local function UsablePortalsShort()
    local shorts = {}
    for _, target in ipairs(PortalTargets) do
        if TargetUsable(target) then shorts[#shorts + 1] = target.Short end
    end
    if #shorts == 0 then return "portals" end
    return table.concat(shorts, ", ")
end

ChatMessagingLocked = function()
    if not C_ChatInfo or not C_ChatInfo.InChatMessagingLockdown then return false end
    local readable, locked = pcall(C_ChatInfo.InChatMessagingLockdown)
    return readable and not SecretValue(locked) and locked == true
end

local function ChannelIDByName(names)
    if not GetChannelName then return nil end
    for _, channelName in ipairs(names) do
        local readable, channelID = pcall(GetChannelName, channelName)
        if readable and PlainNumber(channelID) and channelID > 0 then return channelID end
    end
    return nil
end

SendChatLine = function(text, chatType, channelID, target)
    if text == nil or text == "" then return end
    if C_ChatInfo and C_ChatInfo.SendChatMessage then
        pcall(C_ChatInfo.SendChatMessage, text, chatType, nil, channelID or target)
    elseif SendChatMessage then
        pcall(SendChatMessage, text, chatType, nil, channelID or target)
    end
end

-- {destination} renders only observed state: the active portal, or a destination
-- locked by a customer's chat message. There is no default destination.
RenderTemplate = function(template, destination)
    if not PlainText(template) then return "" end
    local rendered = template:gsub("{destination}", function()
        return destination or (portal and portal.Destination)
            or (PlainText(db.destination) and db.destination) or "unconfirmed"
    end)
    rendered = rendered:gsub("{price}", function() return FormatMoney(db.price) end)
    rendered = rendered:gsub("{cities}", function() return UsablePortalsShort() end)
    rendered = rendered:gsub("{selfCities}", function() return UsableTeleportsShort() end)
    return rendered:sub(1, 255)
end
local function StopAnnouncements()
    if announceTicker then
        announceTicker:Cancel()
        announceTicker = nil
    end
end

local AdChannelOrder = { "say", "yell", "general", "trade", "trade (services)" }
local AdChannels = {
    say = { Label = "Say", Type = "SAY" },
    yell = { Label = "Yell", Type = "YELL" },
    general = { Label = "General", Type = "CHANNEL", Names = { "General" } },
    trade = { Label = "Trade", Type = "CHANNEL", Names = { "Trade", "Trade - City", "LookingForGroup" } },
    ["trade (services)"] = { Label = "Trade (Services)", Type = "CHANNEL",
        Names = { "Trade - Services", "Trade Services" } },
}

local function IsAdChannelKey(key)
    if AdChannels[key or ""] then return true end
    return PlainText(key) and key:sub(1, 5) == "chan:" and #key > 5
end

local function JoinedChannelNames()
    local names = {}
    if not GetChannelList then return names end
    local ok, list = pcall(function() return { GetChannelList() } end)
    if not ok or type(list) ~= "table" then return names end
    if type(list[1]) == "table" then
        for _, channel in ipairs(list) do
            if PlainNumber(channel.id) and PlainText(channel.name) and channel.name ~= "" then
                names[#names + 1] = channel.name
            end
        end
    else
        for index = 1, #list - 1, 2 do
            if PlainNumber(list[index]) and PlainText(list[index + 1]) then
                names[#names + 1] = list[index + 1]
            end
        end
    end
    return names
end

local function SendAnnouncement(automatic)
    if not session.active then
        if not automatic then ChatMessage("Enable Portbot before announcing.") end
        return
    end
    if ChatMessagingLocked() then
        if not automatic then ChatMessage("Chat messaging is currently restricted.") end
        return
    end
    if not (C_ChatInfo and C_ChatInfo.SendChatMessage) and not SendChatMessage then
        if not automatic then ChatMessage("No chat-send API is available.") end
        return
    end
    local key = db.adChannel or "say"
    local text = RenderTemplate(db.message)
    if text == "" then
        if not automatic then ChatMessage("The ad message template is empty.") end
        return
    end
    if key == "say" then
        SendChatLine(text, "SAY")
    elseif key == "yell" then
        SendChatLine(text, "YELL")
    elseif AdChannels[key] then
        local channelID = ChannelIDByName(AdChannels[key].Names)
        if channelID then
            SendChatLine(text, "CHANNEL", channelID)
        elseif not automatic then
            ChatMessage("Join the " .. AdChannels[key].Label .. " channel to post there.")
        end
    elseif PlainText(key) and key:sub(1, 5) == "chan:" then
        local channelName = key:sub(6)
        local channelID = ChannelIDByName({ channelName })
        if channelID then
            SendChatLine(text, "CHANNEL", channelID)
        elseif not automatic then
            ChatMessage("Join the " .. channelName .. " channel to post there.")
        end
    end
end

EnsureAnnouncements = function(restart)
    if announceTicker and not restart and session.active and db.autoAnnounce then return end
    StopAnnouncements()
    if not session.active or not db.autoAnnounce then return end
    announceTicker = C_Timer.NewTicker(db.announceInterval, function()
        SendAnnouncement(true)
    end)
    C_Timer.After(3, function()
        if session.active and db.autoAnnounce then SendAnnouncement(true) end
    end)
end
-- ---------------------------------------------------------------------------
-- Trigger module: the WTB chat scanner. Sole authority for waking the session
-- and locking a destination; a destination is never assumed or defaulted.
-- TODO resilience: robust channel form GetChannelName((GetChannelName(name))) > 0
-- for ad routing; locale-specific alias sets; fuzzy two-word aliases.
-- ---------------------------------------------------------------------------

local function HasWord(text, word)
    local start, finish = text:find(word, 1, true)
    while start do
        local before = start == 1 and "" or text:sub(start - 1, start - 1)
        local after = finish == #text and "" or text:sub(finish + 1, finish + 1)
        if not before:match("[%w]") and not after:match("[%w]") then return true end
        start, finish = text:find(word, finish + 1, true)
    end
    return false
end

local function RequestedTargets(text)
    local targets = {}
    local seenNames = {}
    for _, target in ipairs(PortalTargets) do
        for _, alias in ipairs(target.Aliases) do
            if HasWord(text, alias) then
                if not seenNames[target.Name] then
                    seenNames[target.Name] = true
                    targets[#targets + 1] = target
                end
                break
            end
        end
    end
    return targets
end

local function PortalRequest(text, targets)
    local buying = HasWord(text, "wtb") or text:find("want to buy", 1, true)
    return buying and (#targets > 0 or HasWord(text, "port") or HasWord(text, "portal")
        or HasWord(text, "portals"))
end

local trainNotices = {}

local function NotifyTraining(target)
    local noticeKey = (playerKey or "player") .. ":train:" .. target.Name
    if trainNotices[noticeKey] and GetTime() - trainNotices[noticeKey] < 300 then return end
    trainNotices[noticeKey] = GetTime()
    ChatMessage("Train Portal: " .. target.Name .. ".", 1.0, 0.6, 0.15)
end

local function NotifyOnce(kind, message)
    local noticeKey = (playerKey or "player") .. ":" .. kind
    if trainNotices[noticeKey] and GetTime() - trainNotices[noticeKey] < 300 then return end
    trainNotices[noticeKey] = GetTime()
    ChatMessage(message)
end

local function WakeFromChat(text, sender)
    if not db or not db.listen or SecretValue(text) or SecretValue(sender)
            or not PlainText(text) or not PlainText(sender) then return end
    if NameKey(sender) == playerKey or not IsFortyMage() then return end

    local lowerText = text:lower()
    local targets = RequestedTargets(lowerText)
    if not PortalRequest(lowerText, targets) then return end

    local destination = nil
    if #targets > 0 then
        local allUsable = true
        for _, target in ipairs(targets) do
            local usable, reason = TargetUsable(target)
            if reason == "faction" then
                return
            elseif reason == "level" then
                allUsable = false
            elseif reason == "untrained" then
                allUsable = false
                NotifyTraining(target)
            end
        end
        if not allUsable then return end
        destination = targets[1].Name
    end

    local wasActive = session.active
    Activate(session.manual)
    TouchActivity()
    if not session.currentKey then SetCurrentCustomer(sender) end
    if destination and not portal then db.destination = destination end
    local record = Customer(sender, false)
    if not wasActive then
        ChatMessage("WTB portal request from " .. sender .. "; awake for 10 quiet minutes.")
    end
    if not destination and not DestinationLocked() then
        NotifyOnce("dest", "No destination confirmed yet - waiting for a named WTB (e.g. \"WTB port org\").")
    end
    if record and (record.transits or 0) > 0 then
        ChatMessage(string.format("%s is a repeat customer (%d transits; %s lifetime).",
            sender, record.transits, FormatMoney((record.fees or 0) + (record.tips or 0))))
    end
end
