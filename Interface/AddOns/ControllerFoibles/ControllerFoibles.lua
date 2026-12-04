local ADDON_NAME = ...

local TANK_CVAR = "GamePadTankTurnSpeed"
local TANK_VALUE = "1"
local TICK_SECONDS = 0.1
local ENTER_TICKS = 3
local EXIT_TICKS = 3
local DEADZONE = 0.25
local MODES = { "strafes", "turns" }
local DEFAULT_MODE = "strafes"
local ROW_LABEL = "left stick left/right while auto running"
local DROPDOWN_DESCRIPTION = "strafes is stock behavior. turns steers left/right like the arrow keys while auto running and backward stops auto run. A forward push is movement input to the engine and still ends auto run."

local db
local active = false
local enterT, exitT = 0, 0

local function SetCVarSafe(name, value)
    local ok, res = pcall(SetCVar, name, value)
    return ok and res ~= false
end

local function RestoreSaved()
    if not (db and db.saved) then return end
    local pending
    for name, value in pairs(db.saved) do
        if not SetCVarSafe(name, value) then
            pending = pending or {}
            pending[name] = value
        end
    end
    db.saved = pending
end

local function Enter()
    if active then return end
    active = true
    enterT, exitT = 0, 0
    db.saved = db.saved or {}
    local previous = GetCVar(TANK_CVAR)
    if previous ~= nil then db.saved[TANK_CVAR] = previous end
    SetCVarSafe(TANK_CVAR, TANK_VALUE)
end

local function Leave()
    if not active then return end
    active = false
    exitT = 0
    RestoreSaved()
end

local function LeftStick()
    if not (C_GamePad and C_GamePad.GetActiveDeviceID) then return 0, 0 end
    local id = C_GamePad.GetActiveDeviceID()
    if not id then return 0, 0 end
    local state = C_GamePad.GetDeviceMappedState(id)
    local axes = state and state.axes
    if not axes then return 0, 0 end
    local x, y = axes[1] or 0, axes[2] or 0
    if issecretvalue and (issecretvalue(x) or issecretvalue(y)) then return 0, 0 end
    return x, y
end

local function AutorunFlag()
    local ok, value = pcall(IsAutoRepeat, "AUTO_RUN")
    if ok and value ~= nil then
        return value == true or value == 1
    end
    return nil
end

local function OnTick()
    if not db then return end
    if UnitAffectingCombat("player") then
        enterT, exitT = 0, 0
        if active then Leave() end
        return
    end
    if db.mode ~= "turns" then
        if active then Leave() end
        return
    end
    local speed = GetUnitSpeed("player")
    if issecretvalue and issecretvalue(speed) then
        enterT, exitT = 0, 0
        if active then Leave() end
        return
    end
    local moving = speed > 0 and not UnitOnTaxi("player")
    local x, y = LeftStick()
    local pushedVertical = math.abs(y) > DEADZONE
    local released = x * x + y * y <= DEADZONE * DEADZONE
    local flag = AutorunFlag()
    local running
    if flag ~= nil then
        running = flag and not UnitOnTaxi("player")
    elseif active then
        running = moving and not pushedVertical
    else
        running = moving and released
    end
    if active then
        if running then
            exitT = 0
        else
            exitT = exitT + 1
            if exitT >= EXIT_TICKS then Leave() end
        end
    elseif running then
        enterT = enterT + 1
        if enterT >= ENTER_TICKS then Enter() end
    else
        enterT = 0
    end
end

local function BuildSettings()
    if not Settings then return end
    if not (Settings.VarType and Settings.RegisterVerticalLayoutCategory and Settings.RegisterAddOnSetting and Settings.RegisterAddOnCategory) then
        print("ControllerFoibles: settings API unavailable, edit ControllerFoiblesDB.mode")
        return
    end
    local categoryCreated, category = pcall(Settings.RegisterVerticalLayoutCategory, ADDON_NAME)
    if not categoryCreated or not category then return end
    local settingCreated, setting = pcall(Settings.RegisterAddOnSetting, category,
        ADDON_NAME .. ".mode", "mode", db, type(DEFAULT_MODE), ROW_LABEL, DEFAULT_MODE)
    if not settingCreated or not setting then return end
    pcall(setting.SetValueChangedCallback, setting, function()
        if db.mode ~= "turns" and active then Leave() end
    end)
    local dropdownBuilt = false
    local createDropdown = Settings.CreateDropdown or Settings.CreateDropDown
    if createDropdown and Settings.CreateControlTextContainer then
        local optionsCreated, options = pcall(function()
            local container = Settings.CreateControlTextContainer()
            for _, mode in ipairs(MODES) do
                container:Add(mode, mode)
            end
            return container:GetData()
        end)
        if optionsCreated and options then
            local dropdownCreated, dropdown = pcall(createDropdown, category, setting,
                function() return options end, DROPDOWN_DESCRIPTION)
            dropdownBuilt = dropdownCreated and dropdown ~= nil
        end
    end
    if not dropdownBuilt then
        print("ControllerFoibles: dropdown control unavailable, edit ControllerFoiblesDB.mode")
    end
    local registered, registrationResult = pcall(Settings.RegisterAddOnCategory, category)
    if not registered then
        print("ControllerFoibles: settings registration failed:", registrationResult)
    end
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_REGEN_DISABLED")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
        db = ControllerFoiblesDB or {}
        ControllerFoiblesDB = db
        if db.mode ~= "turns" then db.mode = DEFAULT_MODE end
        BuildSettings()
    elseif event == "PLAYER_LOGIN" and db then
        RestoreSaved()
        C_Timer.NewTicker(TICK_SECONDS, OnTick)
    elseif event == "PLAYER_REGEN_DISABLED" then
        enterT, exitT = 0, 0
        if active then Leave() end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if not active then RestoreSaved() end
    end
end)
