-------------------------------------------------------------------------------
-- BuffReminder.lua -- World of Warcraft: Forever addon
--
-- Sends chat reminders when:
--   1. the player has no food buff ("Well Fed"), or
--   2. the player is missing a key self buff lasting 10+ minutes
--      (hardcoded per-class spell id sets in CLASS_BUFF_FAMILIES below).
--
-- Messaging discipline:
--   * "Buff Reminder active" is sent exactly once per session start (login
--     or /reload).
--   * Reminder messages are never sent less than REMINDER_INTERVAL seconds
--     apart (default 15 minutes).
--
-- Written for the Forever client (Interface 16001, build 1.60.x):
--   * Mainline-style API: C_UnitAuras, C_SpellBook/IsSpellKnown, C_Secrets.
--   * Forever inherits Midnight "secret value" restrictions: aura data may be
--     unreadable during combat. Every read is pcall-guarded and the cycle is
--     skipped while unreadable instead of throwing errors.
--   * Reminders are also suppressed while dead or ghost.
--
-- Install (folder name must match the TOC name):
--   <Forever game folder>\Interface\AddOns\BuffReminder\BuffReminder.toc
--   <Forever game folder>\Interface\AddOns\BuffReminder\BuffReminder.lua
--   then /reload and enable the addon at character select if asked.
--
-- Type /buffreminder or /bfr in game for a status report. TODO replace with only /buffs
-------------------------------------------------------------------------------

local ADDON_NAME = "BuffReminder"

-- =============================== config ====================================

local INIT_MESSAGE      = "Buff Reminder active. /buffs for status" -- exact initialization message
local REMINDER_INTERVAL = 15 * 60  -- minimum seconds between reminder messages
local FIRST_CHECK_DELAY = 15       -- seconds after login until the first check;
                                   -- set to 900 if the first warning must also
                                   -- wait a full 15 minutes after the start msg
local POLL_INTERVAL     = 30       -- seconds between buff scans

-- Food buff detection (aura names, English client; extend if needed).
local FOOD_BUFF_NAMES = { "Well Fed" }

-- Key self buffs with 10+ minute durations: hardcoded sets of spell ids per
-- class. One row = one buff family; it counts as present when ANY of its ids
-- or names is active on the player. Ids absent from this client are harmless
-- extras; the names are a fallback in case ids are shuffled between builds.
-- Families whose spells the character never learned are skipped, so low-level
-- characters are not nagged about spells they cannot cast yet.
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
        -- Situational 10-minute buff; uncomment to track it too:
        -- { label = "Shadow Protection",
        --   ids   = { 976, 10957, 10958, 25433, 27683 },
        --   names = { "Shadow Protection", "Prayer of Shadow Protection" } },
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
    -- These classes have no vanilla-era self buff of 10+ minutes (paladin
    -- blessings are 5 minutes, hunter aspects and paladin auras last until
    -- cancelled, warrior shouts are far shorter), so their sets are empty;
    -- the food reminder still applies to them.
    WARRIOR = {},
    HUNTER  = {},
    PALADIN = {},
    ROGUE   = {},
}

-- ================================ state ====================================

local families           -- buff families for the player's class (set at login)
local initSent           -- init message already sent this session
local pendingFirstCheck  -- first check countdown armed after login
local firstCheckLeft     -- seconds left until first check
local pollLeft           -- seconds left until next periodic scan
local lastReminderAt     -- GetTime() of last reminder; nil = none sent yet

local frame = CreateFrame("Frame", ADDON_NAME .. "Frame")
pollLeft = POLL_INTERVAL

-- ============================== helpers ====================================

local function ChatMessage(text, r, g, b)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage(text, r, g, b)
    else
        print(text)
    end
end

-- Forever can mark aura data "secret" (unreadable) during combat.
local function AurasReadable()
    if C_Secrets and C_Secrets.ShouldAurasBeSecret then
        local ok, secret = pcall(C_Secrets.ShouldAurasBeSecret)
        if ok and secret then return false end
    end
    return true
end

-- Truth-safe wrapper: UnitIsDeadOrGhost may itself be a secret value.
local function IsDeadOrGhost()
    local ok, dead = pcall(UnitIsDeadOrGhost, "player")
    if not ok then return false end
    local okTest, result = pcall(function() return dead and true or false end)
    if okTest then return result end
    return false -- value unreadable; assume alive, the aura guard covers rest
end

-- Collect the player's helpful auras into id/name lookup tables.
-- Returns nil when auras could not be read this cycle.
local function ReadPlayerAuras()
    if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then
        return nil
    end
    local ids, names = {}, {}
    for i = 1, 40 do
        local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
        if not ok then return nil end
        if not aura then break end
        local sid = aura.spellId or aura.spellID
        if sid then ids[sid] = true end
        if aura.name then names[aura.name] = true end
    end
    return ids, names
end

local function NameInList(list, names)
    for _, n in ipairs(list) do
        if names[n] then return n end
    end
    return nil
end

-- A family counts as present when any of its ids or names is active.
local function FamilyMatch(family, ids, names)
    for _, id in ipairs(family.ids or {}) do
        if ids[id] then return tostring(id) end
    end
    return NameInList(family.names or {}, names)
end

-- True when the character knows at least one spell of the family; skips
-- nagging characters that cannot cast it yet. If the API is unavailable,
-- returns true (do not gate on it).
local function FamilyIsKnown(family)
    local checkedAny = false
    for _, id in ipairs(family.ids or {}) do
        if C_SpellBook and C_SpellBook.IsSpellKnown then
            local ok, known = pcall(C_SpellBook.IsSpellKnown, id)
            if ok then
                checkedAny = true
                if known then return true end
            end
        end
        if IsSpellKnown then
            local ok, known = pcall(IsSpellKnown, id)
            if ok then
                checkedAny = true
                if known then return true end
            end
        end
    end
    if checkedAny then return false end
    return true
end

-- Current state: readable, dead, foodMissing, missingLabels
local function GetState()
    if IsDeadOrGhost() then return true, true, false, {} end
    if not AurasReadable() then return false end
    local okScan, ids, names = pcall(ReadPlayerAuras)
    if not okScan or not ids then return false end
    local missing = {}
    local foodMissing = (NameInList(FOOD_BUFF_NAMES, names) == nil)
    for _, family in ipairs(families or {}) do
        if FamilyIsKnown(family) and not FamilyMatch(family, ids, names) then
            table.insert(missing, family.label)
        end
    end
    return true, false, foodMissing, missing
end

-- ============================== reminders ==================================

local function MaybeRemind()
    local readable, dead, foodMissing, missing = GetState()
    if not readable or dead then return end
    if not foodMissing and #missing == 0 then return end
    if lastReminderAt and (GetTime() - lastReminderAt) < REMINDER_INTERVAL then
        return
    end
    lastReminderAt = GetTime()
    local text
    if foodMissing and #missing > 0 then
        text = "You're missing food buff + "
               .. table.concat(missing, " + ")
    elseif foodMissing then
        text = "You're missing food buff"
    else
        text = "You're well fed but missing " .. table.concat(missing, " + ")
    end
    ChatMessage(text, 1.0, 0.6, 0.15)
end

-- ============================= events / loop ===============================

frame:SetScript("OnEvent", function(_, event)
    if event ~= "PLAYER_LOGIN" then return end
    local ok, class = pcall(function() return select(2, UnitClass("player")) end)
    families = (ok and class and CLASS_BUFF_FAMILIES[class]) or {}
    if not initSent then
        initSent = true
        ChatMessage(INIT_MESSAGE) -- single initialization message on start
    end
    pendingFirstCheck = true
    firstCheckLeft = FIRST_CHECK_DELAY
end)
pcall(frame.RegisterEvent, frame, "PLAYER_LOGIN")

frame:SetScript("OnUpdate", function(_, elapsed)
    elapsed = elapsed or 0
    if pendingFirstCheck then
        firstCheckLeft = firstCheckLeft - elapsed
        if firstCheckLeft <= 0 then
            pendingFirstCheck = false
            pollLeft = POLL_INTERVAL
            MaybeRemind()
        end
        return
    end
    pollLeft = pollLeft - elapsed
    if pollLeft <= 0 then
        pollLeft = POLL_INTERVAL
        MaybeRemind()
    end
end)

-- =========================== status command ================================

SLASH_BUFFREMINDER1 = "/buffs"
SlashCmdList.BUFFREMINDER = function()
    if not families then
        ChatMessage("Buff Reminder: not initialized yet (log in first).")
        return
    end
    local okClass, class = pcall(function() return select(2, UnitClass("player")) end)
    local tracked = #families
    local lastText = "none yet"
    if lastReminderAt then
        lastText = string.format("%d s ago", math.floor(GetTime() - lastReminderAt))
    end
    ChatMessage(string.format(
        "Buff Reminder: class %s, %d buff famil%s tracked, last reminder: %s.",
        (okClass and class) or "?", tracked, (tracked == 1) and "y" or "ies", lastText))
    local readable, dead, foodMissing = GetState()
    if not readable then
        ChatMessage("Buff Reminder: aura data unreadable right now (combat / secret values).")
        return
    end
    if dead then
        ChatMessage("Buff Reminder: dead or ghost; buffs are hidden.")
        return
    end
    if foodMissing then
        ChatMessage("Buff Reminder: food buff MISSING.")
    else
        ChatMessage("Buff Reminder: food buff present.")
    end
    local okScan, ids, names = pcall(ReadPlayerAuras)
    if not okScan or not ids then
        ChatMessage("Buff Reminder: aura scan failed; details unavailable.")
        return
    end
    for _, family in ipairs(families) do
        if not FamilyIsKnown(family) then
            ChatMessage("Buff Reminder: " .. family.label .. " - spell not learned; skipped.")
        else
            local match = FamilyMatch(family, ids, names)
            if match then
                ChatMessage("Buff Reminder: " .. family.label .. " - present (matched " .. match .. ").")
            else
                ChatMessage("Buff Reminder: " .. family.label .. " - MISSING.")
            end
        end
    end
end
