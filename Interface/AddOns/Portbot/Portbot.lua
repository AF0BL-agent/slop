local AddonName = ...

-- Portbot core: a one-customer order loop -- await customer, await money, portal.
-- Ads, whispers, templates and the ledger live in the sidelined PortbotTrigger
-- and PortbotAccountant modules (empty TOCs, copied from the former monolith);
-- buyer-facing strings are user macros now, the core only reports to the mage.

local LoopSeconds, PollSeconds, DefaultPriceCopper = 300, 5, 10000 -- 5 minute order, 5s poll

-- Transit detection needs the destination MapID; SpellID gates the cast; Level gates orders.
local PortalTargets = {
    { Name = "Stormwind", Short = "SW", SpellID = 10059, MapID = 84, Level = 40, Faction = "alliance" },
    { Name = "Ironforge", Short = "IF", SpellID = 11416, MapID = 87, Level = 40, Faction = "alliance" },
    { Name = "Darnassus", Short = "Darn", SpellID = 11419, MapID = 89, Level = 50, Faction = "alliance" },
    { Name = "Orgrimmar", Short = "Org", SpellID = 11417, MapID = 85, Level = 40, Faction = "horde" },
    { Name = "Undercity", Short = "UC", SpellID = 11418, MapID = 90, Level = 40, Faction = "horde" },
    { Name = "Thunder Bluff", Short = "TB", SpellID = 11420, MapID = 88, Level = 50, Faction = "horde" },
}
local db, order

local function Say(text)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff69ccf0[Portbot]|r " .. text) end
end
local function IsMage()
    return select(2, UnitClass("player")) == "MAGE"
end
local function PlayerMoney()
    local ok, value = pcall(GetMoney)
    return ok and type(value) == "number" and value or nil
end
local function FullUnitName(unit)
    local ok, name, realm = pcall(UnitName, unit)
    if not ok or type(name) ~= "string" or name == "" then return nil end
    return realm and realm ~= "" and not name:find(realm, 1, true) and name .. "-" .. realm or name
end
local function NameKey(name)
    return type(name) == "string" and (name:lower():gsub("[%s%-]", "")) or nil
end
local function PartyUnits()
    local ok, size = pcall(GetNumSubgroupMembers)
    local units = {}
    for index = 1, ok and size or 0 do units[#units + 1] = "party" .. index end
    return units
end
local function UnitMap(unit)
    local ok, mapID = pcall(C_Map and C_Map.GetBestMapForUnit, unit)
    return ok and type(mapID) == "number" and mapID or nil
end
local function ResolveTarget(text)
    local key = NameKey(text)
    if not key then return nil end
    for _, target in ipairs(PortalTargets) do
        if key == NameKey(target.Short) or key == NameKey(target.Name) then return target end
    end
    return nil
end
local function ParseMoney(text)
    local gold, silver = (text or ""):lower():match("^(%d+)g%s*(%d*)s?$")
    if gold then return tonumber(gold) * 10000 + (tonumber(silver) or 0) * 100 end
    local plain = tonumber(text)
    return plain and plain >= 0 and math.floor(plain * 10000 + 0.5) or nil
end
local function FormatMoney(copper)
    copper = math.max(0, math.floor((tonumber(copper) or 0) + 0.5))
    local gold, silver = math.floor(copper / 10000), math.floor(copper % 10000 / 100)
    if gold > 0 and silver > 0 then return string.format("%dg%ds", gold, silver) end
    if gold > 0 then return gold .. "g" end
    return silver > 0 and silver .. "s" or (copper % 100) .. "c"
end
local function SpellIsKnown(spellID)
    local ok, known = pcall(C_Spell and C_Spell.IsSpellKnown or IsSpellKnown, spellID)
    return ok and known == true
end
local function Invite(name)
    local invite = C_PartyInfo and C_PartyInfo.InviteUnit or InviteUnit
    if invite then pcall(invite, name) end
end
local function CloseSession(reason)
    if order then Say("Portal " .. order.dest.Name .. ": " .. reason .. ".") end
    order = nil
end

local function BeginOrder(target, invitee)
    if order then CloseSession("superseded by a new order") end
    local level = UnitLevel("player")
    if type(level) ~= "number" or level < target.Level then
        return Say("Portal " .. target.Name .. " needs level " .. target.Level .. ".")
    end
    if not SpellIsKnown(target.SpellID) then Say("Train Portal: " .. target.Name .. ".") end
    local members = PartyUnits()
    order = { dest = target, phase = "await", pot = 0, wallet = PlayerMoney(), pre = {},
        started = GetTime(), price = db.price or DefaultPriceCopper }
    if #members ~= 1 or invitee then
        for _, unit in ipairs(members) do
            local key = NameKey(FullUnitName(unit))
            if key then order.pre[key] = true end
        end
    end
    if invitee then order.inviteKey = NameKey(invitee); Invite(invitee) end
    Say("Awaiting buyer for Portal " .. target.Name .. " (" .. FormatMoney(order.price) .. ").")
end

local function AdoptCustomer(name)
    order.customer, order.customerKey = name, NameKey(name)
    order.phase = order.price > 0 and "pay" or "paid"
    Say(order.customer .. " in group; Portal " .. order.dest.Name .. " is " .. FormatMoney(order.price)
        .. (order.phase == "pay" and ". Awaiting payment." or ". Free."))
end
local function Tick()
    if not order then return end
    if GetTime() - order.started >= LoopSeconds then
        return CloseSession("timed out after " .. LoopSeconds / 60 .. " minutes")
    end
    local customerUnit, pick
    for _, unit in ipairs(PartyUnits()) do
        local key = NameKey(FullUnitName(unit))
        if order.customerKey and key == order.customerKey then
            customerUnit = unit
        elseif order.phase == "await" and key and not order.pre[key]
                and (not order.inviteKey or key == order.inviteKey) and not pick then
            pick = unit
        end
    end
    if order.phase == "await" then
        if pick then return AdoptCustomer(FullUnitName(pick)) end
    elseif not customerUnit then
        order.misses = (order.misses or 0) + 1
        if order.misses >= 2 then return CloseSession("customer left the party") end
    else
        order.misses = 0
        if order.phase == "transit" and UnitMap(customerUnit) == order.dest.MapID then
            return CloseSession("customer transited")
        end
    end
end

local function NoteMoney()
    if not order or order.phase ~= "pay" or not order.wallet then return end
    local now = PlayerMoney()
    if not now then return end
    local gain = now - order.wallet
    order.wallet = now
    if gain <= 0 then return end
    order.pot = order.pot + gain
    if order.pot >= order.price then
        order.phase = "paid"
        Say("Paid " .. FormatMoney(order.pot) .. "; cast Portal " .. order.dest.Name .. ".")
    else
        Say(FormatMoney(order.pot) .. " of " .. FormatMoney(order.price) .. " received.")
    end
end

local Frame = CreateFrame("Frame")
Frame:SetScript("OnEvent", function(_, event, arg1, _, arg3)
    if event == "ADDON_LOADED" and arg1 == AddonName then
        PortbotDB = PortbotDB or {}
        db = PortbotDB
        db.price = db.price or DefaultPriceCopper
        if IsMage() then
            Frame:RegisterEvent("PLAYER_MONEY")
            Frame:RegisterEvent("GROUP_ROSTER_UPDATE")
            Frame:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
            if C_Timer then C_Timer.NewTicker(PollSeconds, Tick) end
        end
    elseif event == "PLAYER_MONEY" then
        NoteMoney()
    elseif event == "GROUP_ROSTER_UPDATE" then
        if order then Tick() end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" and order and arg1 == "player"
            and arg3 == order.dest.SpellID and order.phase == "paid" then
        order.phase = "transit"
        Say("Portal " .. order.dest.Name .. " up; watching " .. (order.customer or "buyer")
            .. " for transit.")
    end
end)
Frame:RegisterEvent("ADDON_LOADED")

SLASH_PORTBOT1 = "/portbot"
SlashCmdList["PORTBOT"] = function(message)
    if not db or not IsMage() then return end
    local command, rest = (message or ""):match("^%s*(%S*)%s*(.-)%s*$")
    command = (command or ""):lower()
    if command == "price" then
        local copper = ParseMoney(rest)
        if copper then db.price = copper; Say("Price set to " .. FormatMoney(copper) .. ".")
        else Say("Price stays " .. FormatMoney(db.price) .. "; e.g. /portbot price 5g50s.") end
    elseif command == "stop" then
        if order then CloseSession("stopped by the mage") end
    elseif command ~= "" and command ~= "help" then
        local target = ResolveTarget(command)
        if target then BeginOrder(target, rest ~= "" and rest or nil)
        else Say("Unknown city '" .. command .. "'.") end
    elseif order then
        Say("Portal " .. order.dest.Name .. " for " .. FormatMoney(order.price) .. ": phase "
            .. order.phase .. ", customer " .. (order.customer or "none") .. ".")
    else
        Say("No order; price " .. FormatMoney(db.price) .. ".")
        Say("/portbot <city> [buyer name] | /portbot price <amount> | /portbot stop")
    end
end
