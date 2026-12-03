local AddonName = ...

local AutoWakeSeconds = 600
local PortalSeconds = 65
local PaidWindowSeconds = 90
local PollIntervalSeconds = 0.5
local MinimumAnnounceSeconds = 30
local MaximumAnnounceSeconds = 600

local ChatPrefix = "|cff69ccf0[Portbot]|r "
local DefaultPriceCopper = 10000
local DefaultDestination = "your destination"
local DefaultAnnounceSeconds = 90
local DefaultMessage = "Portal available: {destination} for {price}. Whisper to book."
local DefaultWhisperTemplate = "Thanks! Your portal to {destination} is paid - hop in."

local SecretValue = issecretvalue or function(_probedValue) return false end

local PortalTargets = {
    { Name = "Stormwind", SpellID = 10059, TeleportSpellID = 3561, Level = 40, Faction = "alliance",
      MapID = 84, Aliases = { "stormwind", "stormwind city", "sw", "storm" } },
    { Name = "Ironforge", SpellID = 11416, TeleportSpellID = 3562, Level = 40, Faction = "alliance",
      MapID = 87, Aliases = { "ironforge", "if", "irf" } },
    { Name = "Darnassus", SpellID = 11419, TeleportSpellID = 3565, Level = 50, Faction = "alliance",
      MapID = 89, Aliases = { "darnassus", "darnassus city", "darn", "darn city" } },
    { Name = "Orgrimmar", SpellID = 11417, TeleportSpellID = 3567, Level = 40, Faction = "horde",
      MapID = 85, Aliases = { "orgrimmar", "org", "ogr" } },
    { Name = "Undercity", SpellID = 11418, TeleportSpellID = 3563, Level = 40, Faction = "horde",
      MapID = 90, Aliases = { "undercity", "uc", "ucity" } },
    { Name = "Thunder Bluff", SpellID = 11420, TeleportSpellID = 3566, Level = 50, Faction = "horde",
      MapID = 88, Aliases = { "thunder bluff", "tb", "bluff" } },
}

local ChatEvents = {
    "CHAT_MSG_CHANNEL", "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_WHISPER",
    "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER",
}

local ActiveEvents = {
    "TRADE_SHOW", "TRADE_MONEY_CHANGED", "TRADE_ACCEPT_UPDATE", "TRADE_CLOSED",
    "UI_INFO_MESSAGE", "GROUP_ROSTER_UPDATE", "PLAYER_MONEY",
}

local db
local PortbotFrame = CreateFrame("Frame")
local trade
local portal
local portalTicker
local sleepTimer
local announceTicker
local playerKey
local tradeSerial = 0

local session = {
    active = false,
    manual = false,
    eventsRegistered = false,
    currentKey = nil,
    currentName = nil,
    Pot = 0,
    Wallet = nil,
}

local TouchActivity, Activate, Deactivate, EnsureAnnouncements, RecordTransit
local CurrentDestination, SendChatLine, RenderTemplate, ChatMessagingLocked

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

local function CanRun()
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

local PriceTokenPattern = "(%d+%.?%d*)(%s*)(%a*)"
local TemplateKeys = { "whisperTemplate", "message" }

local function ValidPriceUnit(unit)
    if unit == "" then return true end
    local lowerUnit = unit:lower()
    return lowerUnit == "g" or lowerUnit == "s"
        or lowerUnit:match("^golds?$") ~= nil or lowerUnit:match("^silvers?$") ~= nil
end

local function PriceRuns(text)
    local runs = {}
    local openRun = nil
    local pos = 1
    while pos <= #text do
        local start, _, digits, gap, unit = text:find(PriceTokenPattern, pos)
        if not start then break end
        local finish = start + #digits - 1
        if unit ~= "" then finish = finish + #gap + #unit end
        pos = finish + 1
        if not ValidPriceUnit(unit) then
            openRun = nil
        else
            local sameKind = openRun ~= nil and (openRun.unit ~= "") == (unit ~= "")
            local chains = sameKind
                and text:sub(openRun.finish + 1, start - 1):match("^%s*$") ~= nil
            if chains then
                openRun.finish = finish
                openRun.unit = unit
                openRun.tokens = openRun.tokens + 1
            else
                openRun = { start = start, finish = finish, unit = unit, tokens = 1 }
                runs[#runs + 1] = openRun
            end
        end
    end
    for _, runInfo in ipairs(runs) do
        runInfo.copper = ParseMoney(text:sub(runInfo.start, runInfo.finish))
    end
    return runs
end

local function PriceHits(text, oldCopper)
    local hits = {}
    if not PlainText(text) then return hits end
    for _, runInfo in ipairs(PriceRuns(text)) do
        if runInfo.copper == oldCopper then hits[#hits + 1] = runInfo end
    end
    return hits
end

local function PriceReplacement(runInfo, newCopper)
    if runInfo.tokens == 1 and newCopper % 10000 == 0 then
        local digits = tostring(math.floor(newCopper / 10000))
        local lowerUnit = runInfo.unit:lower()
        if runInfo.unit == "" then return digits end
        if lowerUnit == "g" or lowerUnit == "gold" or lowerUnit == "golds" then
            return lowerUnit == "g" and digits .. runInfo.unit or digits .. " " .. runInfo.unit
        end
    end
    return FormatMoney(newCopper)
end

local function RewritePriceInText(text, oldCopper, newCopper)
    local hits = PriceHits(text, oldCopper)
    if #hits == 0 then return text, 0 end
    table.sort(hits, function(first, second) return first.start > second.start end)
    local updated = text
    for _, hit in ipairs(hits) do
        updated = updated:sub(1, hit.start - 1) .. PriceReplacement(hit, newCopper)
            .. updated:sub(hit.finish + 1)
    end
    return updated, #hits
end

local function TemplateDefault(key)
    if key == "whisperTemplate" then return DefaultWhisperTemplate end
    return DefaultMessage
end

local function RewriteTemplates(oldCopper, newCopper)
    local changed = 0
    for _, key in ipairs(TemplateKeys) do
        if PlainText(db[key]) then
            local updated, hits = RewritePriceInText(db[key], oldCopper, newCopper)
            if hits > 0 then
                db[key] = updated
                changed = changed + hits
            end
        end
    end
    if changed > 0 then
        ChatMessage("Updated price in " .. changed .. " message templates.")
    end
end

local function ApplyPrice(newPrice)
    if not PlainNumber(newPrice) then return end
    newPrice = math.floor(newPrice)
    local oldPrice = db.price
    if newPrice == oldPrice then return end
    db.price = newPrice
    ChatMessage("Portal price set to " .. FormatMoney(newPrice) .. ".")
    for _, key in ipairs(TemplateKeys) do
        if PlainText(db[key]) and #PriceHits(db[key], oldPrice) > 0 then
            StaticPopup_Show("PORTBOT_PRICE_CONFIRM", FormatMoney(oldPrice), FormatMoney(newPrice),
                { old = oldPrice, new = newPrice })
            return
        end
    end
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
    text = "%s template ({destination}, {price}):",
    button1 = ACCEPT, button2 = CANCEL, hasEditBox = true, maxLetters = 255,
    OnShow = function(dialog)
        if dialog.editBox then dialog.editBox:SetText(db[dialog.data] or "") end
    end,
    OnAccept = function(dialog)
        local updated = Trim(dialog.editBox and dialog.editBox:GetText() or "")
        db[dialog.data] = updated ~= "" and updated or TemplateDefault(dialog.data)
        ChatMessage("Template updated. Tokens: {destination}, {price}.")
    end,
    EditBoxOnEnterPressed = function(editBox)
        if StaticPopup_OnClick then StaticPopup_OnClick(editBox:GetParent(), 1) end
    end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

StaticPopupDialogs["PORTBOT_PRICE_CONFIRM"] = {
    text = "Update price %s to %s in message templates?",
    button1 = YES, button2 = NO,
    OnAccept = function(dialog)
        RewriteTemplates(dialog.data.old, dialog.data.new)
    end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

local function Customer(name, create)
    local key = NameKey(name)
    if not key then return nil, nil end
    local record = db.customers[key]
    if not record and create then
        record = {
            name = Trim(name),
            transits = 0,
            paid = 0,
            unpaid = 0,
            payments = 0,
            totalPaid = 0,
            lastUsed = 0,
            lastPayment = 0,
        }
        db.customers[key] = record
    end
    if record then
        record.transits = record.transits or record.visits or 0
        record.totalPaid = record.totalPaid or record.totalReceived or 0
        record.paid = record.paid or 0
        record.unpaid = record.unpaid or 0
        record.credit = nil
        record.visits = nil
        record.totalReceived = nil
        record.currentPortal = nil
        record.inferred = nil
        record.manual = nil
    end
    return record, key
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
    local records = SortedCustomers()
    local revenue, topRecord = 0, nil
    for _, record in ipairs(records) do
        revenue = revenue + (record.totalPaid or 0)
        if not topRecord or (record.totalPaid or 0) > (topRecord.totalPaid or 0) then
            topRecord = record
        end
    end
    ChatMessage(string.format("Stats: lifetime revenue %s; %d portals cast; %d self teleports.",
        FormatMoney(revenue), db.portalsCast or 0, db.teleportsCast or 0))
    if topRecord and (topRecord.totalPaid or 0) > 0 then
        ChatMessage(string.format("Top customer: %s (%s lifetime).", topRecord.name,
            FormatMoney(topRecord.totalPaid)))
    end
    local recent = {}
    for index = 1, math.min(3, #records) do
        local record = records[index]
        recent[#recent + 1] = string.format("%s (%d transits: %d paid, %d unpaid)", record.name,
            record.transits or 0, record.paid or 0, record.unpaid or 0)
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

local function MarkPortalPaid()
    if not portal or portal.PaidCounted then return end
    portal.PaidCounted = true
    local upgraded = false
    for _, entry in pairs(portal.Counted) do
        if not entry.Paid and entry.Record then
            entry.Paid = true
            entry.Record.paid = (entry.Record.paid or 0) + 1
            entry.Record.unpaid = math.max(0, (entry.Record.unpaid or 0) - 1)
            upgraded = true
        end
    end
    local record = CurrentCustomer()
    local countedNew = false
    if record then
        ChatMessage(record.name .. ": this portal is paid.", 0.4, 1.0, 0.4)
        if SOUNDKIT and SOUNDKIT.RAID_WARNING then
            pcall(PlaySound, SOUNDKIT.RAID_WARNING)
        end
        if PlainText(db.whisperTemplate) and not ChatMessagingLocked() then
            SendChatLine(RenderTemplate(db.whisperTemplate), "WHISPER", nil, record.name)
        end
        if not portal.Counted[session.currentKey] then
            RecordTransit(record.name, true)
            countedNew = true
        end
    else
        ChatMessage("This portal is paid.", 0.4, 1.0, 0.4)
    end
    if upgraded and not countedNew then ShowStats() end
end

local function PortalPaidCheck()
    if not portal or portal.PaidCounted then return end
    if portal.Pot >= portal.Price and GetTime() - portal.Started <= PaidWindowSeconds then
        MarkPortalPaid()
    end
end

local function ReadMoneyValue(readFunction)
    if type(readFunction) ~= "function" then return 0 end
    local readable, value = pcall(readFunction)
    if readable and PlainNumber(value) then return math.max(0, math.floor(value)) end
    return 0
end

local function PlayerMoney()
    local readable, value = pcall(GetMoney)
    if readable and PlainNumber(value) then return value end
    return nil
end

local function NoteWallet()
    local now = PlayerMoney()
    if not now then return end
    local last = session.Wallet
    session.Wallet = now
    if not last then return end
    local gain = now - last
    if gain <= 0 then return end
    if portal then
        portal.Pot = portal.Pot + gain
        PortalPaidCheck()
    else
        session.Pot = session.Pot + gain
    end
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

local function CommitTrade(completedTrade, amount)
    if not completedTrade or completedTrade.committed then return end
    completedTrade.committed = true
    completedTrade.completed = true
    if not PlainNumber(amount) then return end
    amount = math.floor(amount)
    if amount <= 0 or not completedTrade.name then return end

    local record = Customer(completedTrade.name, true)
    record.payments = (record.payments or 0) + 1
    record.totalPaid = (record.totalPaid or 0) + amount
    record.lastPayment = time()
    completedTrade.finalAmount = amount
    if portal then
        ChatMessage(string.format("%s paid %s; portal pot %s of %s; lifetime total %s.",
            record.name, FormatMoney(amount), FormatMoney(portal.Pot),
            FormatMoney(portal.Price), FormatMoney(record.totalPaid)))
    else
        ChatMessage(string.format("%s paid %s; lifetime total %s.",
            record.name, FormatMoney(amount), FormatMoney(record.totalPaid)))
    end
    PortalPaidCheck()
    TouchActivity()
end

local function BeginTrade()
    if not session.active then return end
    tradeSerial = tradeSerial + 1
    local name = TradeTargetName()
    trade = {
        id = tradeSerial,
        name = name,
        key = NameKey(name),
        offered = ReadMoneyValue(GetTargetTradeMoney),
        playerOffer = ReadMoneyValue(GetPlayerTradeMoney),
        startMoney = PlayerMoney() or 0,
        acceptedOffer = nil,
        acceptedPlayerOffer = nil,
        bothAccepted = false,
        committed = false,
        completed = false,
    }
    if name then
        SetCurrentCustomer(name)
        local record = Customer(name, false)
        if record and (record.transits or 0) > 0 then
            ChatMessage(string.format("%s is a repeat customer (%d transits; %s lifetime).",
                name, record.transits, FormatMoney(record.totalPaid)))
        end
    else
        ChatMessage("Trade opened, but the customer name is not readable yet.")
    end
    TouchActivity()
end

local function UpdateTrade()
    if not trade or trade.committed then return end
    trade.offered = ReadMoneyValue(GetTargetTradeMoney)
    trade.playerOffer = ReadMoneyValue(GetPlayerTradeMoney)
end

local function AcceptTrade(playerAccepted, targetAccepted)
    if not trade or trade.committed or SecretValue(playerAccepted) or SecretValue(targetAccepted) then
        return
    end
    UpdateTrade()
    trade.bothAccepted = playerAccepted == 1 and targetAccepted == 1
    if trade.bothAccepted then
        trade.acceptedOffer = trade.offered
        trade.acceptedPlayerOffer = trade.playerOffer
    else
        trade.acceptedOffer = nil
        trade.acceptedPlayerOffer = nil
    end
end

local function FinishTradeSoon(finishedTrade)
    C_Timer.After(1, function()
        if trade == finishedTrade then
            trade = nil
        end
    end)
end

local function CompleteTradeMessage(message)
    if not trade or trade.committed or SecretValue(message) then return end
    if not ERR_TRADE_COMPLETE or message ~= ERR_TRADE_COMPLETE then return end
    CommitTrade(trade, trade.acceptedOffer ~= nil and trade.acceptedOffer or trade.offered)
    FinishTradeSoon(trade)
end

local function CloseTrade()
    if not trade then return end
    local closingTrade = trade
    if not closingTrade.committed and closingTrade.bothAccepted then
        local nowMoney = PlayerMoney()
        if PlainNumber(nowMoney) then
            local targetAmount = closingTrade.acceptedOffer ~= nil and closingTrade.acceptedOffer
                or closingTrade.offered
            local ownAmount = closingTrade.acceptedPlayerOffer or closingTrade.playerOffer or 0
            local moneyDelta = nowMoney - closingTrade.startMoney
            if (targetAmount > 0 and moneyDelta == targetAmount - ownAmount)
                    or (targetAmount == 0 and moneyDelta > 0 and ownAmount == 0) then
                CommitTrade(closingTrade, targetAmount > 0 and targetAmount or moneyDelta)
            end
        end
    end
    FinishTradeSoon(closingTrade)
end

RecordTransit = function(name, paid)
    if not session.active then return false end
    local key = NameKey(name)
    if not key or (portal and portal.Counted[key]) then return false end
    local record = Customer(name, true)
    if not record then return false end
    SetCurrentCustomer(record.name)

    local now = time()
    if record.lastUsed and now - record.lastUsed < 15 then
        ChatMessage("Duplicate portal transit for " .. record.name .. " ignored.")
        return false
    end

    record.transits = (record.transits or 0) + 1
    if paid then
        record.paid = (record.paid or 0) + 1
    else
        record.unpaid = (record.unpaid or 0) + 1
    end
    record.lastUsed = now
    if portal then portal.Counted[key] = { Paid = paid, Record = record } end

    ChatMessage(string.format("%s transit #%d (%s); lifetime total %s.%s", record.name,
        record.transits, paid and "paid" or "unpaid", FormatMoney(record.totalPaid),
        record.transits > 1 and " repeat customer" or ""))
    if paid then ShowStats() end
    TouchActivity()
    return true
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

local function StopPortal()
    if portalTicker then
        portalTicker:Cancel()
        portalTicker = nil
    end
    if portal then
        PortalPaidCheck()
        portal = nil
        SetCurrentCustomer(nil)
    end
    session.Pot = 0
end

local function PollParty()
    if not portal then return end
    if GetTime() >= portal.Expires then
        StopPortal()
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
                    RecordTransit(entry.Name, portal.Pot >= portal.Price)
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

local function StartPortal(spellID)
    if not session.active then return end
    local target = PortalTargetBySpellID(spellID)
    if not target then return end
    local carriedPot = session.currentKey and session.Pot or 0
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
        Expires = GetTime() + PortalSeconds,
        Price = db.price,
        Pot = carriedPot,
        Tracked = {},
        Counted = {},
        PaidCounted = false,
    }
    PollParty()
    portalTicker = C_Timer.NewTicker(PollIntervalSeconds, PollParty)
    ChatMessage("Monitoring nearby party members for transits to " .. target.Name .. ".")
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

ChatMessagingLocked = function()
    if not C_ChatInfo or not C_ChatInfo.InChatMessagingLockdown then return false end
    local readable, locked = pcall(C_ChatInfo.InChatMessagingLockdown)
    return readable and not SecretValue(locked) and locked == true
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

RenderTemplate = function(template, destination)
    if not PlainText(template) then return "" end
    local rendered = template:gsub("{destination}", function() return destination or CurrentDestination() end)
    rendered = rendered:gsub("{price}", function() return FormatMoney(db.price) end)
    return rendered:sub(1, 255)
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
    local adChannel = AdChannels[db.adChannel] or AdChannels.say
    local text = RenderTemplate(db.message)
    if text == "" then
        if not automatic then ChatMessage("The ad message template is empty.") end
        return
    end
    if adChannel.Type == "CHANNEL" then
        local channelID = ChannelIDByName(adChannel.Names)
        if channelID then
            SendChatLine(text, "CHANNEL", channelID)
        elseif not automatic then
            ChatMessage("Join the " .. adChannel.Label .. " channel to post there.")
        end
    else
        SendChatLine(text, adChannel.Type)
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

local function RegisterActiveEvents()
    if session.eventsRegistered then return end
    for _, event in ipairs(ActiveEvents) do
        PortbotFrame:RegisterEvent(event)
    end
    session.eventsRegistered = true
end

local function UnregisterActiveEvents()
    if not session.eventsRegistered then return end
    for _, event in ipairs(ActiveEvents) do
        PortbotFrame:UnregisterEvent(event)
    end
    session.eventsRegistered = false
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
        if trade or portal then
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
    if not CanRun() then return false end
    session.Wallet = PlayerMoney()
    local wasActive = session.active
    session.active = true
    session.manual = manual
    RegisterActiveEvents()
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

Deactivate = function(automatic)
    session.active = false
    session.manual = false
    UnregisterActiveEvents()
    if sleepTimer then
        sleepTimer:Cancel()
        sleepTimer = nil
    end
    StopAnnouncements()
    StopPortal()
    trade = nil
    ChatMessage(automatic and "Inactivity timeout; sleeping." or "Sleeping.", 0.65, 0.65, 0.65)
end

local function SetService(enabled)
    if enabled then
        if not CanRun() then return end
        db.serviceEnabled = true
        Activate(true)
        ChatMessage("Service enabled until disabled.")
    else
        db.serviceEnabled = false
        Deactivate(false)
    end
end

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
    local noticeKey = (playerKey or "player") .. ":" .. target.Name
    if trainNotices[noticeKey] and GetTime() - trainNotices[noticeKey] < 300 then return end
    trainNotices[noticeKey] = GetTime()
    ChatMessage("Train Portal: " .. target.Name .. ".", 1.0, 0.6, 0.15)
end

local function TargetUsable(target)
    local faction = PlayerFaction()
    if target.Faction and faction ~= target.Faction then return false, "faction" end
    local level = UnitLevel("player")
    if not PlainNumber(level) or level < target.Level then return false, "level" end
    if not SpellIsKnown(target.SpellID) then return false, "untrained" end
    return true
end

CurrentDestination = function()
    if PlainText(db.destination) and db.destination ~= DefaultDestination then return db.destination end
    local faction = PlayerFaction()
    for _, target in ipairs(PortalTargets) do
        if target.Faction == (faction or "alliance") and TargetUsable(target) then return target.Name end
    end
    return DefaultDestination
end

local function WakeFromChat(text, sender)
    if not db or not db.listen or SecretValue(text) or SecretValue(sender)
            or not PlainText(text) or not PlainText(sender) then return end
    if NameKey(sender) == playerKey or not CanRun() then return end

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
        if #targets > 1 then destination = destination .. " / " .. targets[2].Name end
    end

    local wasActive = session.active
    Activate(session.manual)
    TouchActivity()
    if not trade then SetCurrentCustomer(sender) end
    if destination and not portal then db.destination = destination end
    local record = Customer(sender, false)
    if not wasActive then
        ChatMessage("WTB portal request from " .. sender .. "; awake for 10 quiet minutes.")
    end
    if record and (record.transits or 0) > 0 then
        ChatMessage(string.format("%s is a repeat customer (%d transits; %s lifetime).",
            sender, record.transits, FormatMoney(record.totalPaid)))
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

    local function AddTemplateButton(variable, name, tooltip)
        AddButton(name, "Edit...", function()
            StaticPopup_Show("PORTBOT_EDIT_TEMPLATE", name, nil, variable)
        end, tooltip)
    end

    local function AddAdChannelDropdown()
        local okSetting, setting = pcall(Settings.RegisterProxySetting, category, "PORTBOT_AD_CHANNEL",
            "string", "Ad channel", "say",
            function() return db.adChannel end,
            function(value) if AdChannels[value or ""] then db.adChannel = value end end)
        if not okSetting or not setting then return end
        local function controlText()
            if not Settings.CreateControlTextContainer then return nil end
            local ok, container = pcall(Settings.CreateControlTextContainer)
            if not ok or not container then return nil end
            for _, name in ipairs(AdChannelOrder) do
                pcall(container.Add, container, name, AdChannels[name].Label)
            end
            local okData, data = pcall(container.GetData, container)
            return okData and data or nil
        end
        pcall(Settings.CreateDropdown, category, setting, controlText,
            "Channel for /portbot ad and automatic announcements.")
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

    AddHeader("Messages")
    AddTemplateButton("whisperTemplate", "Customer whisper",
        "Whispered to the customer when this portal becomes paid. Tokens: {destination}, {price}.")
    AddTemplateButton("message", "Ad message",
        "Posted to the selected ad channel. Tokens: {destination}, {price}.")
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
        destination = DefaultDestination,
        serviceEnabled = false,
        listen = true,
        autoAnnounce = false,
        announceInterval = DefaultAnnounceSeconds,
        message = DefaultMessage,
        whisperTemplate = DefaultWhisperTemplate,
        adChannel = "say",
        portalsCast = 0,
        teleportsCast = 0,
    }
    for key, value in pairs(defaults) do
        if db[key] == nil then db[key] = value end
    end
    db.customers = type(db.customers) == "table" and db.customers or {}
    if not PlainNumber(db.announceInterval) then
        db.announceInterval = DefaultAnnounceSeconds
    end
    db.announceInterval = math.max(MinimumAnnounceSeconds,
        math.min(MaximumAnnounceSeconds, db.announceInterval))
    if not PlainText(db.destination) or Trim(db.destination) == "" then
        db.destination = DefaultDestination
    end
    if not PlainText(db.adChannel) or not AdChannels[db.adChannel] then db.adChannel = "say" end
    if not PlainText(db.message) or Trim(db.message) == "" then db.message = DefaultMessage end
end

local function ShowStatus()
    local stateText = session.active
        and (session.manual and "active (manual)" or "active (WTB wake)")
        or "sleeping"
    local adChannel = AdChannels[db.adChannel]
    ChatMessage(string.format("%s; price %s; ad channel %s; destination %s.", stateText,
        FormatMoney(db.price), adChannel and adChannel.Label or db.adChannel, db.destination))
    ChatMessage("WTB wake: " .. (db.listen and "on" or "off")
        .. "; auto chat: " .. (db.autoAnnounce and "on" or "off")
        .. "; interval " .. db.announceInterval .. "s.")
    if portal then
        ChatMessage(string.format("Portal pot %s of %s%s; monitoring transits to %s.",
            FormatMoney(portal.Pot), FormatMoney(portal.Price),
            portal.PaidCounted and " PAID" or " unpaid", portal.Destination))
    end
    local record = CurrentCustomer()
    if record then
        ChatMessage(string.format("%s: %d transits (%d paid, %d unpaid); lifetime %s.",
            record.name, record.transits or 0, record.paid or 0, record.unpaid or 0,
            FormatMoney(record.totalPaid)))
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
        ChatMessage(string.format("%s: %d transits (%d paid, %d unpaid), lifetime %s.",
            record.name, record.transits or 0, record.paid or 0, record.unpaid or 0,
            FormatMoney(record.totalPaid)))
    end
end

local function ShowHelp()
    ChatMessage("Usage: /portbot [status|ad|customers|customers stats|options|help]")
    ChatMessage("Configure price, ad channel, portals, templates and toggles in Options > AddOns > Portbot.")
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
        PortbotFrame:RegisterEvent("PLAYER_LEVEL_UP")
        PortbotFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
        PortbotFrame:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
        if db.serviceEnabled and CanRun() then Activate(true) end
    elseif event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_LEVEL_UP" then
        if not IsMage() then return end
        playerKey = NameKey(FullName("player")) or playerKey
        if db.serviceEnabled and CanRun() and not session.active then Activate(true) end
    elseif event == "CHAT_MSG_CHANNEL" or event == "CHAT_MSG_SAY" or event == "CHAT_MSG_YELL"
            or event == "CHAT_MSG_WHISPER" or event == "CHAT_MSG_PARTY"
            or event == "CHAT_MSG_PARTY_LEADER" or event == "CHAT_MSG_RAID"
            or event == "CHAT_MSG_RAID_LEADER" then
        WakeFromChat(arg1, arg2)
    elseif event == "TRADE_SHOW" then
        BeginTrade()
    elseif event == "TRADE_MONEY_CHANGED" then
        UpdateTrade()
    elseif event == "TRADE_ACCEPT_UPDATE" then
        AcceptTrade(arg1, arg2)
    elseif event == "TRADE_CLOSED" then
        CloseTrade()
    elseif event == "UI_INFO_MESSAGE" then
        CompleteTradeMessage(arg2)
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        if not SecretValue(arg1) and not SecretValue(arg3) and arg1 == "player"
                and PlainNumber(arg3) then
            if PortalTargetBySpellID(arg3) then
                db.portalsCast = (db.portalsCast or 0) + 1
                StartPortal(arg3)
            elseif IsTeleportSpell(arg3) then
                db.teleportsCast = (db.teleportsCast or 0) + 1
            end
        end
    elseif event == "GROUP_ROSTER_UPDATE" then
        if portal then PollParty() end
    elseif event == "PLAYER_MONEY" then
        NoteWallet()
    end
end)
PortbotFrame:RegisterEvent("ADDON_LOADED")
