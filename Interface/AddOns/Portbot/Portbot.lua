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

-- Trade events carry identity only; wallet deltas (PLAYER_MONEY) are the money truth.
local ActiveEvents = { "TRADE_SHOW", "TRADE_CLOSED", "GROUP_ROSTER_UPDATE", "PLAYER_MONEY" }

local db
local PortbotFrame = CreateFrame("Frame")
local portal
local portalTicker
local sleepTimer
local announceTicker
local playerKey

local session = {
    active = false,
    manual = false,
    currentKey = nil,
    currentName = nil,
    Pot = 0,
    FeesPaid = 0,
    Wallet = nil,
    PaidFlag = false,
    pendingCast = nil,
}

local TouchActivity, Activate, Deactivate, EnsureAnnouncements
local SendChatLine, RenderTemplate, ChatMessagingLocked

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

local function ParseMoney(text)
    text = Trim((text or ""):lower())
    if text == "" then return nil end
    local plainGold = text:match("^(%d+%.?%d*)$")
    if plainGold then
        local gold = tonumber(plainGold)
        if gold and gold >= 0 and gold <= 1000000 then
            return math.floor(gold * 10000 + 0.5)
        end
        return nil
    end
    local total = 0
    local matched = false
    for amount, unit in text:gmatch("(%d+%.?%d*)%s*([gsc])") do
        local value = tonumber(amount)
        if not value then return nil end
        matched = true
        if unit == "g" then
            total = total + value * 10000
        elseif unit == "s" then
            total = total + value * 100
        else
            total = total + value
        end
    end
    if matched and total >= 0 and total <= 10000000000 then
        return math.floor(total + 0.5)
    end
    return nil
end

local function TemplateDefault(key)
    if key == "whisperTemplate" then return DefaultWhisperTemplate end
    return DefaultMessage
end

-- Templates carry {price}/{cities}/{selfCities}/{destination} tokens, so price changes need no rewrite.
local function ApplyPrice(newPrice)
    if not PlainNumber(newPrice) then return end
    newPrice = math.floor(newPrice)
    if newPrice == db.price then return end
    db.price = newPrice
    ChatMessage("Portal price set to " .. FormatMoney(newPrice) .. ".")
end

local function PriceInputText()
    if db.price % 10000 == 0 then return tostring(math.floor(db.price / 10000)) end
    return FormatMoney(db.price)
end

StaticPopupDialogs = StaticPopupDialogs or {}

StaticPopupDialogs["PORTBOT_SET_PRICE"] = {
    text = "Portal price (2g50s; a bare number is gold):",
    button1 = ACCEPT, button2 = CANCEL, hasEditBox = true, maxLetters = 32,
    OnShow = function(dialog)
        if dialog.editBox then dialog.editBox:SetText(PriceInputText()) end
    end,
    OnAccept = function(dialog)
        local newPrice = ParseMoney(dialog.editBox and dialog.editBox:GetText())
        if newPrice then
            ApplyPrice(newPrice)
        else
            ChatMessage("Usage: 2g50s. A bare number means gold.")
        end
    end,
    EditBoxOnEnterPressed = function(editBox)
        if StaticPopup_OnClick then StaticPopup_OnClick(editBox:GetParent(), 1) end
    end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

StaticPopupDialogs["PORTBOT_EDIT_TEMPLATE"] = {
    text = "%s template ({destination}, {price}, {cities}, {selfCities}):",
    button1 = ACCEPT, button2 = CANCEL, hasEditBox = true, maxLetters = 255,
    OnShow = function(dialog)
        if dialog.editBox then dialog.editBox:SetText(db[dialog.data] or "") end
    end,
    OnAccept = function(dialog)
        local updated = Trim(dialog.editBox and dialog.editBox:GetText() or "")
        db[dialog.data] = updated ~= "" and updated or TemplateDefault(dialog.data)
        ChatMessage("Template updated. Tokens: {destination}, {price}, {cities}, {selfCities}.")
    end,
    EditBoxOnEnterPressed = function(editBox)
        if StaticPopup_OnClick then StaticPopup_OnClick(editBox:GetParent(), 1) end
    end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

-- Denormalized ledger: per-customer counters and lifetime aggregates are updated
-- in place at event time, so the stats report never scans the customer table.
local function Customer(name, create)
    local key = NameKey(name)
    if not key then return nil, nil end
    local record = db.customers[key]
    if not record and create then
        record = {
            name = Trim(name),
            transits = 0,
            paid = 0,
            discount = 0,
            unpaid = 0,
            fees = 0,
            tips = 0,
            lastUsed = 0,
            lastKind = nil,
        }
        db.customers[key] = record
        db.lifetime.customers = (db.lifetime.customers or 0) + 1
    end
    return record, key
end

local function CreditCustomer(record, feePart, tipPart)
    if not record then return end
    if feePart > 0 then record.fees = (record.fees or 0) + feePart end
    if tipPart > 0 then
        record.tips = (record.tips or 0) + tipPart
        -- Top tipper ranks by SUMMED tips: the running record.tips total, not
        -- the number of tips and not any single largest tip.
        if not db.topTipper or record.tips > (db.topTipper.tips or 0) then
            db.topTipper = { name = record.name, tips = record.tips }
        end
    end
    local lifetime = db.lifetime
    lifetime.fees = (lifetime.fees or 0) + feePart
    lifetime.tips = (lifetime.tips or 0) + tipPart
    lifetime.revenue = (lifetime.revenue or 0) + feePart + tipPart
end

local function PushRecent(name, kind)
    table.insert(db.recent, 1, { name = name, kind = kind, when = time() })
    if #db.recent > 3 then table.remove(db.recent) end
end

local function SortedCustomers()
    local records = {}
    for key, record in pairs(db.customers) do
        record.key = key
        records[#records + 1] = record
    end
    table.sort(records, function(firstRecord, secondRecord)
        if (firstRecord.lastUsed or 0) ~= (secondRecord.lastUsed or 0) then
            return (firstRecord.lastUsed or 0) > (secondRecord.lastUsed or 0)
        end
        return (firstRecord.name or "") < (secondRecord.name or "")
    end)
    return records
end

local function ShowStats()
    local lifetime = db.lifetime
    ChatMessage(string.format(
        "Stats: lifetime revenue %s (%s fees, %s tips); %d portals cast; %d self teleports.",
        FormatMoney(lifetime.revenue or 0), FormatMoney(lifetime.fees or 0),
        FormatMoney(lifetime.tips or 0), lifetime.portalsCast or 0, lifetime.teleportsCast or 0))
    ChatMessage(string.format(
        "Transits: %d paid, %d discount, %d free; reagents used %d, Reagent-Economy skips %d.",
        lifetime.transitsPaid or 0, lifetime.transitsDiscount or 0, lifetime.transitsFree or 0,
        lifetime.reagentsUsed or 0, lifetime.reagentsSkipped or 0))
    local topTraveler = db.topTraveler
    if topTraveler and (topTraveler.count or 0) > 0 then
        ChatMessage(string.format("Top traveler: %s (%d transits).",
            topTraveler.name, topTraveler.count))
    end
    local topTipper = db.topTipper
    if topTipper and (topTipper.tips or 0) > 0 then
        ChatMessage(string.format("Top tipper: %s (%s in tips).",
            topTipper.name, FormatMoney(topTipper.tips)))
    end
    local recent = {}
    for _, entry in ipairs(db.recent) do
        recent[#recent + 1] = string.format("%s (%s)", entry.name, entry.kind or "?")
    end
    ChatMessage(#recent > 0 and "Recent customers: " .. table.concat(recent, "; ") .. "."
        or "No customers recorded yet.")
end

local function SetCurrentCustomer(name)
    local key = NameKey(name)
    session.currentKey = key
    session.currentName = key and Trim(name) or nil
end

local function CurrentCustomer()
    return session.currentKey and db.customers[session.currentKey] or nil
end

local function UnitMap(unit)
    if not C_Map or not C_Map.GetBestMapForUnit then return nil end
    local readable, mapID = pcall(C_Map.GetBestMapForUnit, unit)
    return readable and PlainNumber(mapID) and mapID or nil
end

local function UnitVisible(unit)
    local readable, visible = pcall(UnitIsVisible, unit)
    return readable and not SecretValue(visible) and visible == true
end

local function GroupUnitTokens()
    local tokens = {}
    local inRaid, isRaid = pcall(IsInRaid)
    if inRaid and isRaid then
        local readable, groupSize = pcall(GetNumGroupMembers)
        if readable then
            for unitIndex = 1, groupSize do
                tokens[#tokens + 1] = "raid" .. unitIndex
            end
        end
    else
        local readable, subgroupSize = pcall(GetNumSubgroupMembers)
        if readable then
            for unitIndex = 1, subgroupSize do
                tokens[#tokens + 1] = "party" .. unitIndex
            end
        end
    end
    return tokens
end

local function PartyNames()
    local names = {}
    for _, unit in ipairs(GroupUnitTokens()) do
        local name = FullName(unit)
        local key = NameKey(name)
        if key and key ~= playerKey then names[#names + 1] = name end
    end
    return names
end

-- Top-customer watch: when the top traveler or top tipper joins the group, tell
-- the mage. The first roster snapshot seeds silently; later joins announce.
local function NoteGroupJoins()
    local current = {}
    for _, unit in ipairs(GroupUnitTokens()) do
        local key = NameKey(FullName(unit))
        if key then current[key] = true end
    end
    local previous = session.roster
    session.roster = current
    if previous == nil then return end
    local tops = {}
    if db.topTraveler and (db.topTraveler.count or 0) > 0 then
        tops[#tops + 1] = { entry = db.topTraveler,
            text = string.format("top traveler (%d transits)", db.topTraveler.count) }
    end
    if db.topTipper and (db.topTipper.tips or 0) > 0 then
        tops[#tops + 1] = { entry = db.topTipper,
            text = string.format("top tipper (%s tips)", FormatMoney(db.topTipper.tips)) }
    end
    local joined = {}
    for _, top in ipairs(tops) do
        local key = NameKey(top.entry.name)
        if key and current[key] and not previous[key] then
            local line = joined[key]
            if not line then
                line = { name = top.entry.name, texts = {} }
                joined[key] = line
            end
            line.texts[#line.texts + 1] = top.text
        end
    end
    for _, line in pairs(joined) do
        ChatMessage(line.name .. " joined the group: " .. table.concat(line.texts, ", ") .. ".")
    end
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

local function WhisperPaid(portalData)
    local mode = db.whisperWhen or "none"
    if mode == "none" or not PlainText(db.whisperTemplate) or ChatMessagingLocked() then return end
    local text = RenderTemplate(db.whisperTemplate, portalData and portalData.Destination or nil)
    if text == "" then return end
    if mode == "first" then
        local name = portalData and portalData.CustomerName or session.currentName
        if name then SendChatLine(text, "WHISPER", nil, name) end
    else
        for _, name in ipairs(PartyNames()) do
            SendChatLine(text, "WHISPER", nil, name)
        end
    end
end

local function MarkOrderPaid()
    if session.PaidFlag then return end
    session.PaidFlag = true
    local record = CurrentCustomer()
    if record then
        ChatMessage(record.name .. ": this portal is paid.", 0.4, 1.0, 0.4)
        PushRecent(record.name, "paid")
    else
        ChatMessage("This portal is paid.", 0.4, 1.0, 0.4)
    end
    if SOUNDKIT and SOUNDKIT.RAID_WARNING then
        pcall(PlaySound, SOUNDKIT.RAID_WARNING)
    end
    WhisperPaid(nil)
    ShowStats()
end

local function MarkPortalPaid()
    if not portal or portal.PaidCounted then return end
    portal.PaidCounted = true
    local record = portal.CustomerKey and db.customers[portal.CustomerKey] or nil
    if record then
        ChatMessage(record.name .. ": this portal is paid.", 0.4, 1.0, 0.4)
        PushRecent(record.name, "paid")
        portal.Pushed[portal.CustomerKey] = true
    else
        ChatMessage("This portal is paid.", 0.4, 1.0, 0.4)
    end
    if SOUNDKIT and SOUNDKIT.RAID_WARNING then
        pcall(PlaySound, SOUNDKIT.RAID_WARNING)
    end
    WhisperPaid(portal)
    ShowStats()
end

local function PortalPaidCheck()
    if not portal or portal.PaidCounted then return end
    if portal.Pot >= portal.Price then MarkPortalPaid() end
end

local function PlayerMoney()
    local readable, value = pcall(GetMoney)
    if readable and PlainNumber(value) then return value end
    return nil
end

local function DestinationLocked()
    return PlainText(db.destination)
end

-- Wallet = money truth. Gains count toward the pot only while an order is active:
-- a destination locked by chat plus a current customer, or an in-flight portal.
-- Pre-cast gains up to the price are fees; the overage and post-cast gains are tips.
local function NoteWallet()
    if not session.active then return end
    local now = PlayerMoney()
    if not now then return end
    local last = session.Wallet
    session.Wallet = now
    if not last then return end
    local gain = now - last
    if gain <= 0 then return end
    if portal then
        portal.Pot = portal.Pot + gain
        local payKey = session.currentKey or portal.CustomerKey
        local payRecord = payKey
            and Customer(session.currentName or portal.CustomerName or payKey, true) or nil
        CreditCustomer(payRecord, 0, gain)
        if payRecord then
            ChatMessage(string.format("%s added %s after the portal; pot %s of %s.", payRecord.name,
                FormatMoney(gain), FormatMoney(portal.Pot), FormatMoney(portal.Price)))
        end
        PortalPaidCheck()
        TouchActivity()
        return
    end
    if not session.currentKey or not DestinationLocked() then return end
    local record = Customer(session.currentName or session.currentKey, true)
    if not record then return end
    local price = db.price
    local feePart = math.min(gain, math.max(0, price - session.FeesPaid))
    local tipPart = gain - feePart
    session.FeesPaid = session.FeesPaid + feePart
    session.Pot = session.Pot + gain
    CreditCustomer(record, feePart, tipPart)
    ChatMessage(string.format("%s paid %s toward the portal; pot %s of %s.", record.name,
        FormatMoney(gain), FormatMoney(session.Pot), FormatMoney(price)))
    if session.Pot >= price and not session.PaidFlag then
        MarkOrderPaid()
    end
    TouchActivity()
end

local function TradeTargetName()
    local name = FullName("npc")
    if name then return name end
    if GetTradeTargetName then
        local readable, targetName = pcall(GetTradeTargetName)
        if readable and PlainText(targetName) and targetName ~= "" then return targetName end
    end
    return nil
end

-- Trade is identity only: name the customer, note repeat business, nothing more.
local function BeginTrade()
    if not session.active then return end
    local name = TradeTargetName()
    if not name then
        ChatMessage("Trade opened, but the customer name is not readable yet.")
        return
    end
    SetCurrentCustomer(name)
    local record = Customer(name, false)
    if record and (record.transits or 0) > 0 then
        ChatMessage(string.format("%s is a repeat customer (%d transits; %s lifetime).",
            name, record.transits, FormatMoney((record.fees or 0) + (record.tips or 0))))
    end
    if not DestinationLocked() then
        ChatMessage("Pot started, but no destination is confirmed yet - wait for a named WTB or ask.")
    end
    TouchActivity()
end

local function CountItem(name)
    if not GetItemCount then return nil end
    local ok, count = pcall(GetItemCount, name, false)
    if ok and PlainNumber(count) then return count end
    return nil
end

local function UnitMapPosition(unit)
    if not C_Map or not C_Map.GetPlayerMapPosition then return nil end
    local ok, first, second = pcall(C_Map.GetPlayerMapPosition, unit)
    if not ok then return nil end
    if type(first) == "table" and first.GetXY then
        local okXY, x, y = pcall(first.GetXY, first)
        if okXY and PlainNumber(x) and PlainNumber(y) then return x, y end
        return nil
    end
    if PlainNumber(first) and PlainNumber(second) then return first, second end
    return nil
end

-- Reagent Economy fallback: diff bag counts (Rune of Portals for portals, Rune
-- of Teleportation for teleports) between spell start and success; no drop with
-- a successful cast means the legacy talent skipped the reagent.
local function CountReagentUse(spellID)
    if not session.active then return end
    local pending = session.pendingCast
    local isPortal = PortalTargetBySpellID(spellID) ~= nil
    local before = pending and (isPortal and pending.portal or pending.teleport) or nil
    local after = CountItem(isPortal and PortalReagent or TeleportReagent)
    if not (PlainNumber(before) and PlainNumber(after)) then return end
    local lifetime = db.lifetime
    if after < before then
        lifetime.reagentsUsed = (lifetime.reagentsUsed or 0) + 1
    elseif after == before then
        if before > 0 then
            lifetime.reagentsSkipped = (lifetime.reagentsSkipped or 0) + 1
        end
    else
        lifetime.reagentsUsed = (lifetime.reagentsUsed or 0) + 1
    end
end

-- Self transit: the mage's own teleport. Coords delta over SelfMoveTolerance
-- units means travel; an unchanged position (e.g. org>org) still counts.
local function NoteSelfTransit()
    local pending = session.pendingCast
    local moved
    if pending and pending.x and pending.y then
        local x, y = UnitMapPosition("player")
        if x and y then
            local okW, width, height
            if C_Map and C_Map.GetMapWorldSize then
                okW, width, height = pcall(C_Map.GetMapWorldSize, UnitMap("player"))
            end
            if okW and PlainNumber(width) and PlainNumber(height) then
                local dx = (x - pending.x) * width
                local dy = (y - pending.y) * height
                moved = math.sqrt(dx * dx + dy * dy) > SelfMoveTolerance
            end
        end
    end
    db.lifetime.transitsSelf = (db.lifetime.transitsSelf or 0) + 1
    if moved == nil then
        ChatMessage("Self teleport counted.")
    elseif moved then
        ChatMessage("Self teleport counted (traveled).")
    else
        ChatMessage("Self teleport counted (already at destination; reagent may still burn).")
    end
end

-- One transit dedupe: the per-portal Counted roster. A player zoning through two
-- different portals counts twice; there is no second time-window clock.
local function RecordTransit(name)
    if not session.active or not portal then return false end
    local key = NameKey(name)
    if not key or portal.Counted[key] then return false end
    local record = Customer(name, true)
    if not record then return false end
    portal.Counted[key] = { Record = record }
    record.transits = (record.transits or 0) + 1
    record.lastUsed = time()
    record.lastKind = "pending"
    if not db.topTraveler or record.transits > (db.topTraveler.count or 0) then
        db.topTraveler = { name = record.name, count = record.transits }
    end
    ChatMessage(string.format("%s: transit #%d pending settle (pot %s of %s).", record.name,
        record.transits, FormatMoney(portal.Pot), FormatMoney(portal.Price)))
    TouchActivity()
    return true
end

-- Settlement finalizes the portal kind from the pot (wallet truth) and applies
-- the denormalized transit counters once: paid, discount (some but not all fee),
-- or free. Transits are provisional until this single write.
local function SettlePortal()
    if not portal then return end
    local kind = portal.Pot >= portal.Price and "paid" or (portal.Pot > 0 and "discount" or "free")
    local lifetime = db.lifetime
    local counted = 0
    for key, entry in pairs(portal.Counted) do
        local record = entry.Record
        if record then
            if kind == "paid" then
                record.paid = (record.paid or 0) + 1
                lifetime.transitsPaid = (lifetime.transitsPaid or 0) + 1
            elseif kind == "discount" then
                record.discount = (record.discount or 0) + 1
                lifetime.transitsDiscount = (lifetime.transitsDiscount or 0) + 1
            else
                record.unpaid = (record.unpaid or 0) + 1
                lifetime.transitsFree = (lifetime.transitsFree or 0) + 1
            end
            record.lastKind = kind
            if not portal.Pushed or not portal.Pushed[key] then
                PushRecent(record.name, kind)
            end
            counted = counted + 1
        end
    end
    if counted == 0 and kind == "paid" and portal.CustomerKey
            and not (portal.Pushed and portal.Pushed[portal.CustomerKey]) then
        local record = db.customers[portal.CustomerKey]
        if record then PushRecent(record.name, "paid") end
    end
    ChatMessage(string.format("Portal to %s settled: %s (%d transits; pot %s).",
        portal.Destination, kind, counted, FormatMoney(portal.Pot)), 0.65, 0.65, 0.65)
    if portalTicker then
        portalTicker:Cancel()
        portalTicker = nil
    end
    portal = nil
    session.Pot = 0
    session.FeesPaid = 0
    session.PaidFlag = false
    SetCurrentCustomer(nil)
end

// TODO: This becomes CloseSession, 
local function StopPortal()
    if portal then SettlePortal() end
end

local function PollParty()
    if not portal then return end
    if GetTime() >= portal.Expires then
        SettlePortal()
        return
    end
    local seenKeys = {}
    for _, unit in ipairs(GroupUnitTokens()) do
        local name = FullName(unit)
        local key = NameKey(name)
        if key and key ~= playerKey then
            seenKeys[key] = true
            local mapID = UnitMap(unit)
            local entry = portal.Tracked[key]
            if not entry then
                if mapID == portal.OriginMapID and UnitVisible(unit) then
                    portal.Tracked[key] = { Name = name, MapID = mapID }
                end
            elseif not entry.Recorded and not entry.Disqualified
                    and PlainNumber(mapID) and mapID ~= entry.MapID then
                if mapID == portal.TargetMapID then
                    entry.Recorded = true
                    RecordTransit(entry.Name)
                else
                    entry.Disqualified = true
                end
            end
        end
    end
    for _, entry in pairs(portal.Tracked) do
        if not seenKeys[NameKey(entry.Name)] then
            entry.Misses = (entry.Misses or 0) + 1
            if entry.Misses >= 4 then entry.Disqualified = true end
        end
    end
end

local function StartPortal(spellID, target)
    if not session.active then return end
    if not target then target = PortalTargetBySpellID(spellID) end
    if not target then return end
    StopPortal()
    db.destination = target.Name
    local originMapID = UnitMap("player")
    if not originMapID then
        ChatMessage("Portal cast detected, but the origin map is unavailable.")
        return
    end
    portal = {
        SpellID = target.SpellID,
        Destination = target.Name,
        TargetMapID = target.MapID,
        OriginMapID = originMapID,
        Started = GetTime(),
        Expires = GetTime() + (db.signalWindow or CountPaymentsWithinSecondsOfPort),
        Price = db.price,
        Pot = session.Pot,
        CustomerKey = session.currentKey,
        CustomerName = session.currentName,
        PaidCounted = session.PaidFlag,
        Tracked = {},
        Counted = {},
        Pushed = session.PaidFlag and session.currentKey
            and { [session.currentKey] = true } or {},
    }
    session.Pot = 0
    session.FeesPaid = 0
    session.PaidFlag = false
    PollParty()
    portalTicker = C_Timer.NewTicker(PollIntervalSeconds, PollParty)
    ChatMessage(string.format("Monitoring party transits to %s for %d seconds.", target.Name,
        db.signalWindow or CountPaymentsWithinSecondsOfPort))
    PortalPaidCheck()
    TouchActivity()
    EnsureAnnouncements()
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

local function ArmSleep()
    if sleepTimer then
        sleepTimer:Cancel()
        sleepTimer = nil
    end
    if not session.active or session.manual then return end
    sleepTimer = C_Timer.NewTimer(AutoWakeSeconds, function()
        sleepTimer = nil
        if not session.active or session.manual then return end
        if portal or session.currentKey then
            ArmSleep()
        else
            Deactivate(true)
        end
    end)
end

TouchActivity = function()
    if session.active and not session.manual then ArmSleep() end
end

Activate = function(manual)
    if not IsFortyMage() then return false end
    session.Wallet = PlayerMoney()
    local wasActive = session.active
    session.active = true
    session.manual = manual
    if manual then
        if sleepTimer then
            sleepTimer:Cancel()
            sleepTimer = nil
        end
    elseif not wasActive or not sleepTimer then
        ArmSleep()
    end
    EnsureAnnouncements()
    return true
end

-- Sleeping clears the confirmed destination; only a new customer chat message
-- locks one again. Events stay registered once; handlers gate on session state.
Deactivate = function(automatic)
    session.active = false
    session.manual = false
    if sleepTimer then
        sleepTimer:Cancel()
        sleepTimer = nil
    end
    StopAnnouncements()
    StopPortal()
    session.pendingCast = nil
    session.Wallet = nil
    db.destination = nil
    ChatMessage(automatic and "Inactivity timeout; sleeping." or "Sleeping.", 0.65, 0.65, 0.65)
end

local function SetService(enabled)
    if enabled then
        if not IsFortyMage() then return end
        db.serviceEnabled = true
        Activate(true)
        ChatMessage("Service enabled until disabled.")
    else
        db.serviceEnabled = false
        Deactivate(false)
    end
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

local optionsCategoryID

local function AvailablePortalsLine(faction)
    local names = {}
    for _, target in ipairs(PortalTargets) do
        if target.Faction == faction and TargetUsable(target) then
            names[#names + 1] = target.Name
        end
    end
    return #names > 0 and table.concat(names, ", ") or "none"
end

local function PortalDetails(faction)
    for _, target in ipairs(PortalTargets) do
        if target.Faction == faction then
            local usable, reason = TargetUsable(target)
            local stateText = "available"
            if not usable then
                stateText = reason == "faction" and "wrong faction"
                    or reason == "level" and "level too low" or "spell not trained"
            end
            ChatMessage(string.format("%s (level %d): %s.", target.Name, target.Level, stateText))
        end
    end
end

local function RegisterOptions()
    if not Settings or not Settings.RegisterVerticalLayoutCategory
            or not Settings.RegisterProxySetting or not Settings.RegisterAddOnCategory then
        return
    end
    local okCategory, category, layout = pcall(Settings.RegisterVerticalLayoutCategory, "Portbot")
    if not okCategory or not category or not layout then return end

    local function AddHeader(text)
        if CreateSettingsListSectionHeaderInitializer then
            local okHeader, header = pcall(CreateSettingsListSectionHeaderInitializer, text)
            if okHeader and header then pcall(layout.AddInitializer, layout, header) end
        end
    end

    local function AddButton(name, labelText, onClick, tooltip)
        if not CreateSettingsButtonInitializer then return end
        local okButton, button = pcall(CreateSettingsButtonInitializer, name, labelText, onClick, tooltip, false)
        if okButton and button then pcall(layout.AddInitializer, layout, button) end
    end

    local function AddCheckbox(variable, name, tooltip, get, set)
        local okSetting, setting = pcall(Settings.RegisterProxySetting, category, variable,
            "boolean", name, false, get, set)
        if okSetting and setting then pcall(Settings.CreateCheckbox, category, setting, tooltip) end
    end

    local function AddIntervalSlider()
        local okSetting, setting = pcall(Settings.RegisterProxySetting, category, "PORTBOT_INTERVAL",
            "number", "Announce interval", DefaultAnnounceSeconds,
            function() return db.announceInterval end, function(value)
                local snapped = math.floor((value - MinimumAnnounceSeconds) / 30 + 0.5) * 30
                    + MinimumAnnounceSeconds
                db.announceInterval = math.max(MinimumAnnounceSeconds,
                    math.min(MaximumAnnounceSeconds, snapped))
                EnsureAnnouncements(true)
            end)
        if not okSetting or not setting then return end
        local okOptions, options = pcall(Settings.CreateSliderOptions,
            MinimumAnnounceSeconds, MaximumAnnounceSeconds, 30)
        if not okOptions or not options then return end
        if MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label then
            pcall(options.SetLabelFormatter, options, MinimalSliderWithSteppersMixin.Label.Right,
                function(value) return tostring(math.floor(value + 0.5)) .. "s" end)
        end
        pcall(Settings.CreateSlider, category, setting, options,
            "Seconds between automatic announcements (30-600).")
    end

    local function AddWindowSlider()
        local okSetting, setting = pcall(Settings.RegisterProxySetting, category, "PORTBOT_WINDOW",
            "number", "Signal window", CountPaymentsWithinSecondsOfPort,
            function() return db.signalWindow end, function(value)
                local snapped = math.floor((value - MinimumWindowSeconds) / 30 + 0.5) * 30
                    + MinimumWindowSeconds
                db.signalWindow = math.max(MinimumWindowSeconds,
                    math.min(MaximumWindowSeconds, snapped))
            end)
        if not okSetting or not setting then return end
        local okOptions, options = pcall(Settings.CreateSliderOptions,
            MinimumWindowSeconds, MaximumWindowSeconds, 30)
        if not okOptions or not options then return end
        if MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label then
            pcall(options.SetLabelFormatter, options, MinimalSliderWithSteppersMixin.Label.Right,
                function(value) return tostring(math.floor(value + 0.5)) .. "s" end)
        end
        pcall(Settings.CreateSlider, category, setting, options,
            "One window, before and after a portal: seconds used to collect fees, tips and "
            .. "transits; party and reagent polling runs every 5s inside it.")
    end

    local function AddTemplateButton(variable, name, tooltip)
        AddButton(name, "Edit...", function()
            StaticPopup_Show("PORTBOT_EDIT_TEMPLATE", name, nil, variable)
        end, tooltip)
    end

    local function AddWhisperDropdown()
        local okSetting, setting = pcall(Settings.RegisterProxySetting, category, "PORTBOT_WHISPER_WHEN",
            "string", "Whisper on paid", "none",
            function() return db.whisperWhen end,
            function(value)
                if value == "none" or value == "first" or value == "all" then
                    db.whisperWhen = value
                end
            end)
        if not okSetting or not setting then return end
        local function controlText()
            if not Settings.CreateControlTextContainer then return nil end
            local ok, container = pcall(Settings.CreateControlTextContainer)
            if not ok or not container then return nil end
            pcall(container.Add, container, "none", "None")
            pcall(container.Add, container, "first", "First payer")
            pcall(container.Add, container, "all", "All party members")
            local okData, data = pcall(container.GetData, container)
            return okData and data or nil
        end
        pcall(Settings.CreateDropdown, category, setting, controlText,
            "Who gets the paid whisper when a pending portal becomes paid. Default: none.")
    end

    local function AddAdChannelDropdown()
        local okSetting, setting = pcall(Settings.RegisterProxySetting, category, "PORTBOT_AD_CHANNEL",
            "string", "Ad channel", "say",
            function() return db.adChannel end,
            function(value) if IsAdChannelKey(value) then db.adChannel = value end end)
        if not okSetting or not setting then return end
        local function controlText()
            if not Settings.CreateControlTextContainer then return nil end
            local ok, container = pcall(Settings.CreateControlTextContainer)
            if not ok or not container then return nil end
            for _, name in ipairs(AdChannelOrder) do
                pcall(container.Add, container, name, AdChannels[name].Label)
            end
            local staticNames = {}
            for _, entry in pairs(AdChannels) do
                for _, name in ipairs(entry.Names or {}) do
                    staticNames[name:lower()] = true
                end
            end
            for _, channelName in ipairs(JoinedChannelNames()) do
                if not staticNames[channelName:lower()] then
                    pcall(container.Add, container, "chan:" .. channelName, channelName)
                end
            end
            local okData, data = pcall(container.GetData, container)
            return okData and data or nil
        end
        pcall(Settings.CreateDropdown, category, setting, controlText,
            "Channel for /portbot ad and automatic announcements. Joined channels are listed live.")
    end

    AddHeader("Portal service")
    AddCheckbox("PORTBOT_SERVICE", "Service enabled", "Keep Portbot awake and tracking until disabled.",
        function() return db.serviceEnabled == true end, function(value) SetService(value) end)
    AddCheckbox("PORTBOT_LISTEN", "Listen for WTB requests", "Wake when nearby chat asks to buy a portal.",
        function() return db.listen == true end, function(value)
            db.listen = value == true
            ChatMessage("WTB chat wake " .. (db.listen and "on." or "off."))
        end)
    AddButton("Alliance portals", function() return AvailablePortalsLine("alliance") end,
        function() PortalDetails("alliance") end,
        "Auto-selected from known spells, level and faction. Click for per-portal details.")
    AddButton("Horde portals", function() return AvailablePortalsLine("horde") end,
        function() PortalDetails("horde") end,
        "Auto-selected from known spells, level and faction. Click for per-portal details.")
    AddButton("Portal price", function() return FormatMoney(db.price) end,
        function() StaticPopup_Show("PORTBOT_SET_PRICE") end,
        "Flat per-portal price. Click to set (e.g. 2g50s; a bare number is gold).")

    AddHeader("Tracking")
    AddWindowSlider()

    AddHeader("Messages")
    AddTemplateButton("whisperTemplate", "Customer whisper",
        "Whispered when this portal becomes paid. Tokens: {destination} (e.g. Orgrimmar), "
        .. "{price} (e.g. 1g), {cities} (e.g. Org, UC), {selfCities} (e.g. Org, UC).")
    AddTemplateButton("message", "Ad message",
        "Posted to the selected ad channel. Tokens: {cities} (e.g. IF, SW), "
        .. "{selfCities} (e.g. SW, IF), {destination} (e.g. Orgrimmar), {price} (e.g. 1g).")
    AddWhisperDropdown()
    AddAdChannelDropdown()
    AddCheckbox("PORTBOT_ANNOUNCE", "Automatic announcements",
        "Repeat the ad message on the selected channel while awake.",
        function() return db.autoAnnounce == true end, function(value)
            db.autoAnnounce = value == true
            EnsureAnnouncements(true)
            ChatMessage("Automatic announcements " .. (db.autoAnnounce and "on." or "off."))
        end)
    AddIntervalSlider()

    local okRegister = pcall(Settings.RegisterAddOnCategory, category)
    if okRegister and category.GetID then
        local okID, categoryID = pcall(category.GetID, category)
        if okID then optionsCategoryID = categoryID end
    end
end

local function InitializeDatabase()
    PortbotDB = type(PortbotDB) == "table" and PortbotDB or {}
    db = PortbotDB
    local defaults = {
        price = DefaultPriceCopper,
        serviceEnabled = false,
        listen = true,
        autoAnnounce = false,
        announceInterval = DefaultAnnounceSeconds,
        signalWindow = CountPaymentsWithinSecondsOfPort,
        whisperWhen = "none",
        message = DefaultMessage,
        whisperTemplate = DefaultWhisperTemplate,
        adChannel = "say",
    }
    for key, value in pairs(defaults) do
        if db[key] == nil then db[key] = value end
    end
    db.customers = type(db.customers) == "table" and db.customers or {}
    db.lifetime = type(db.lifetime) == "table" and db.lifetime or {}
    db.recent = type(db.recent) == "table" and db.recent or {}
    for key, value in pairs({
        revenue = 0, fees = 0, tips = 0, portalsCast = 0, teleportsCast = 0,
        transitsPaid = 0, transitsDiscount = 0, transitsFree = 0, transitsSelf = 0,
        reagentsUsed = 0, reagentsSkipped = 0, customers = 0,
    }) do
        if db.lifetime[key] == nil then db.lifetime[key] = value end
    end
    if not PlainNumber(db.announceInterval) then
        db.announceInterval = DefaultAnnounceSeconds
    end
    db.announceInterval = math.max(MinimumAnnounceSeconds,
        math.min(MaximumAnnounceSeconds, db.announceInterval))
    if not PlainNumber(db.signalWindow) then db.signalWindow = CountPaymentsWithinSecondsOfPort end
    db.signalWindow = math.max(MinimumWindowSeconds, math.min(MaximumWindowSeconds, db.signalWindow))
    if db.whisperWhen ~= "none" and db.whisperWhen ~= "first" and db.whisperWhen ~= "all" then
        db.whisperWhen = "none"
    end
    if not IsAdChannelKey(db.adChannel) then db.adChannel = "say" end
    if not PlainText(db.message) or Trim(db.message) == "" then db.message = DefaultMessage end
    if not PlainText(db.whisperTemplate) or Trim(db.whisperTemplate) == "" then
        db.whisperTemplate = DefaultWhisperTemplate
    end
end

local function ShowStatus()
    local stateText = session.active
        and (session.manual and "active (manual)" or "active (WTB wake)")
        or "sleeping"
    local adChannel = AdChannels[db.adChannel]
    local adLabel = adChannel and adChannel.Label
        or (PlainText(db.adChannel) and db.adChannel:sub(1, 5) == "chan:"
            and db.adChannel:sub(6) or tostring(db.adChannel))
    ChatMessage(string.format("%s; price %s; ad channel %s; destination %s.", stateText,
        FormatMoney(db.price), adLabel,
        DestinationLocked() and db.destination or "unconfirmed"))
    ChatMessage("WTB wake: " .. (db.listen and "on" or "off")
        .. "; auto chat: " .. (db.autoAnnounce and "on" or "off")
        .. "; interval " .. db.announceInterval .. "s; window " .. db.signalWindow
        .. "s; whisper on paid: " .. (db.whisperWhen or "none") .. ".")
    if portal then
        ChatMessage(string.format("Portal pot %s of %s%s; monitoring transits to %s.",
            FormatMoney(portal.Pot), FormatMoney(portal.Price),
            portal.PaidCounted and " PAID" or " unpaid", portal.Destination))
    end
    local record = CurrentCustomer()
    if record then
        ChatMessage(string.format("%s: %d transits (%d paid, %d discount, %d unpaid); fees %s, tips %s.",
            record.name, record.transits or 0, record.paid or 0, record.discount or 0,
            record.unpaid or 0, FormatMoney(record.fees or 0), FormatMoney(record.tips or 0)))
    end
end

local function PrintCustomers()
    local records = SortedCustomers()
    if #records == 0 then
        ChatMessage("No customers recorded.")
        return
    end
    ChatMessage("Customers: " .. #records)
    for recordIndex, record in ipairs(records) do
        if recordIndex > 20 then
            ChatMessage("... " .. (#records - 20) .. " more.")
            break
        end
        ChatMessage(string.format(
            "%s: %d transits (%d paid, %d discount, %d unpaid), fees %s, tips %s.",
            record.name, record.transits or 0, record.paid or 0, record.discount or 0,
            record.unpaid or 0, FormatMoney(record.fees or 0), FormatMoney(record.tips or 0)))
    end
end

local function ShowHelp()
    ChatMessage("Usage: /portbot [status|ad|customers|customers stats|options|help]")
    ChatMessage("Configure price, portals, templates, ad channel, whisper mode, and the signal window in Options > AddOns > Portbot.")
end

SLASH_PORTBOT1 = "/portbot"
SlashCmdList["PORTBOT"] = function(message)
    if not db or not IsMage() then return end
    local command, rest = Trim(message):match("^(%S*)%s*(.-)%s*$")
    command = command:lower()
    if command == "" or command == "status" then
        ShowStatus()
    elseif command == "ad" then
        SendAnnouncement(false)
    elseif command == "options" then
        if optionsCategoryID and Settings and Settings.OpenToCategory then
            pcall(Settings.OpenToCategory, optionsCategoryID)
        else
            ChatMessage("The Options > AddOns page is unavailable.")
        end
    elseif command == "customers" then
        if rest == "stats" then ShowStats() else PrintCustomers() end
    else
        ShowHelp()
    end
end

local function SnapshotCast(spellID)
    local x, y = UnitMapPosition("player")
    session.pendingCast = {
        spellID = spellID,
        portal = CountItem(PortalReagent),
        teleport = CountItem(TeleportReagent),
        x = x,
        y = y,
        at = GetTime(),
    }
end

-- Cast-begin warning: the mage decides to cancel or complete. Surfaces an
-- incomplete pot and an unconfirmed or mismatched destination before reagents burn.
local function CastStartWarning(target)
    if not session.active then return end
    local parts = {}
    if session.Pot >= db.price then
        parts[#parts + 1] = "pot complete (" .. FormatMoney(session.Pot) .. ")"
    elseif session.Pot > 0 then
        parts[#parts + 1] = "pot " .. FormatMoney(session.Pot) .. " of " .. FormatMoney(db.price)
    else
        parts[#parts + 1] = "no pot"
    end
    if not DestinationLocked() then
        parts[#parts + 1] = "destination unconfirmed"
    elseif db.destination ~= target.Name then
        parts[#parts + 1] = "differs from requested " .. db.destination
    end
    ChatMessage("Portal to " .. target.Name .. " starting - " .. table.concat(parts, ", ")
        .. " - cancel or complete?", 1.0, 0.6, 0.15)
end

PortbotFrame:SetScript("OnEvent", function(_, event, ...)
    local arg1, arg2, arg3 = ...
    if event == "ADDON_LOADED" then
        if arg1 ~= AddonName then return end
        InitializeDatabase()
        playerKey = NameKey(FullName("player"))
        if not IsMage() then return end
        RegisterOptions()
        for _, chatEvent in ipairs(ChatEvents) do
            PortbotFrame:RegisterEvent(chatEvent)
        end
        for _, activeEvent in ipairs(ActiveEvents) do
            PortbotFrame:RegisterEvent(activeEvent)
        end
        PortbotFrame:RegisterEvent("PLAYER_LEVEL_UP")
        PortbotFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
        PortbotFrame:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
        PortbotFrame:RegisterEvent("UNIT_SPELLCAST_START")
        if db.serviceEnabled and IsFortyMage() then Activate(true) end
    elseif event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_LEVEL_UP" then
        if not IsMage() then return end
        playerKey = NameKey(FullName("player")) or playerKey
        if db.serviceEnabled and IsFortyMage() and not session.active then Activate(true) end
    elseif event == "CHAT_MSG_CHANNEL" or event == "CHAT_MSG_SAY" or event == "CHAT_MSG_YELL"
            or event == "CHAT_MSG_WHISPER" or event == "CHAT_MSG_PARTY"
            or event == "CHAT_MSG_PARTY_LEADER" or event == "CHAT_MSG_RAID"
            or event == "CHAT_MSG_RAID_LEADER" then
        WakeFromChat(arg1, arg2)
    elseif event == "TRADE_SHOW" then
        BeginTrade()
    elseif event == "TRADE_CLOSED" then
        if session.active then TouchActivity() end
    elseif event == "UNIT_SPELLCAST_START" then
        if not SecretValue(arg1) and not SecretValue(arg3) and arg1 == "player"
                and PlainNumber(arg3) then
            local target = PortalTargetBySpellID(arg3)
            if target or IsTeleportSpell(arg3) then
                SnapshotCast(arg3)
                if target then CastStartWarning(target) end
            end
        end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        if not SecretValue(arg1) and not SecretValue(arg3) and arg1 == "player"
                and PlainNumber(arg3) then
            local target = PortalTargetBySpellID(arg3)
            if target then
                db.lifetime.portalsCast = (db.lifetime.portalsCast or 0) + 1
                CountReagentUse(arg3)
                StartPortal(arg3, target)
            elseif IsTeleportSpell(arg3) then
                db.lifetime.teleportsCast = (db.lifetime.teleportsCast or 0) + 1
                if session.active then
                    CountReagentUse(arg3)
                    NoteSelfTransit()
                end
            end
            session.pendingCast = nil
        end
    elseif event == "GROUP_ROSTER_UPDATE" then
        if portal then PollParty() end
        NoteGroupJoins()
    elseif event == "PLAYER_MONEY" then
        NoteWallet()
    end
end)
PortbotFrame:RegisterEvent("ADDON_LOADED")
