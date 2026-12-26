local function OnEvent(self, event, arg1)
    if event == "ADDON_LOADED" and arg1 == "Examples" then
        print("addon loaded:", arg1)
    end
end

local EventFrame = CreateFrame("Frame")
EventFrame:RegisterEvent("ADDON_LOADED")
EventFrame:SetScript("OnEvent", OnEvent)

local function OnTick()
    if UnitAffectingCombat("player") then
        return
    end
end

local function StartPolling()
    C_Timer.NewTicker(0.1, OnTick)
end

local rebuildScheduled = false

local function ScheduleRebuild(rebuild)
    if rebuildScheduled then
        return
    end
    rebuildScheduled = true
    C_Timer.After(0.25, function()
        rebuildScheduled = false
        rebuild()
    end)
end

local PendingAfterCombatActions = {}

local function RunPendingAfterCombatActions()
    while #PendingAfterCombatActions > 0 do
        table.remove(PendingAfterCombatActions, 1)()
    end
end

local AfterCombatFrame = CreateFrame("Frame")
AfterCombatFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
AfterCombatFrame:SetScript("OnEvent", RunPendingAfterCombatActions)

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
