local AfterCombatFrame = CreateFrame("Frame")
local PendingAfterCombatActions = {}

local function RunPendingAfterCombatActions()
    while #PendingAfterCombatActions > 0 do
        table.remove(PendingAfterCombatActions, 1)()
    end
end

AfterCombatFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
AfterCombatFrame:SetScript("OnEvent", function(self, event)
    RunPendingAfterCombatActions()
end)

local function ReadableNumber(value)
    local readable, secret = pcall(issecretvalue, value)
    if readable and secret then
        return nil
    end
    if type(value) ~= "number" then
        return nil
    end
    return value
end

local function CallSafely(func, ...)
    local ok, result = pcall(func, ...)
    return ok, result
end

local function AfterCombat(action)
    local readable, inCombat = pcall(UnitAffectingCombat, "player")
    if not readable or inCombat then
        table.insert(PendingAfterCombatActions, action)
        return
    end
    action()
end

local function DeferToNextFrame(action)
    C_Timer.After(0, action)
end

local function OnEvent(self, event, arg1)
    if event == "ADDON_LOADED" and arg1 == "Examples" then
        print("addon loaded:", arg1)
    end
end

local OnEventFrame = CreateFrame("Frame")
OnEventFrame:RegisterEvent("ADDON_LOADED")
OnEventFrame:SetScript("OnEvent", OnEvent)
