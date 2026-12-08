local ADDON_NAME = ...

local TANK_CVAR = "GamePadTankTurnSpeed"
local TANK_VALUE = "1"
local RUN_CVAR = "GamePadRunThreshold"
local RUN_VALUE = "0"
local STICK_DEADZONE_Y = 0.5
local SETTINGS = {
    { name = TANK_CVAR, value = TANK_VALUE },
    { name = RUN_CVAR, value = RUN_VALUE },
}
local TICK_SECONDS = 0.1
local ENTER_TICKS = 3
local EXIT_TICKS = 3
local DEADZONE = 0.25
local MODES = { "strafes", "turns" }
local DEFAULT_MODE = "strafes"
local ROW_LABEL = "left stick left/right while auto running"
local DROPDOWN_DESCRIPTION = "strafes is stock behavior. turns steers left/right like the arrow keys while auto running, always at run speed, and raises the left stick's vertical deadzone so accidental tilts do not break auto run. A firm backward push still stops, a firm forward push still ends auto run."

local db
local active = false
local enterT, exitT = 0, 0
local deadzoneWarningShown = false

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
    for _, setting in ipairs(SETTINGS) do
        local previous = GetCVar(setting.name)
        if previous ~= nil and db.saved[setting.name] == nil then
            db.saved[setting.name] = previous
        end
        SetCVarSafe(setting.name, setting.value)
    end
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

local function SingleConfigID()
    if not (C_GamePad and C_GamePad.GetAllConfigIDs) then return nil end
    local ok, configIDs = pcall(C_GamePad.GetAllConfigIDs)
    if not ok or type(configIDs) ~= "table" or #configIDs ~= 1 then return nil end
    return configIDs[1]
end

local function LeftStickConfigName()
    if C_GamePad and C_GamePad.StickIndexToConfigName then
        local ok, stickName = pcall(C_GamePad.StickIndexToConfigName, 1)
        if ok and type(stickName) == "string" then return stickName end
    end
    return "PADLSTICK"
end

local function FindLeftStickConfig(config)
    if type(config) ~= "table" or type(config.stickConfigs) ~= "table" then return nil end
    local stickName = LeftStickConfigName()
    for _, candidate in ipairs(config.stickConfigs) do
        if candidate.stick == stickName then return candidate end
    end
    return nil
end

local function WriteLeftStickDeadzoneY(value)
    if UnitAffectingCombat("player") then return false end
    if not (C_GamePad and C_GamePad.GetConfig and C_GamePad.SetConfig) then return false end
    local configID = SingleConfigID()
    if not configID then return false end
    local got, config = pcall(C_GamePad.GetConfig, configID)
    if not got then return false end
    local stickConfig = FindLeftStickConfig(config)
    if not stickConfig then return false end
    if stickConfig.deadzoneY == value then return true end
    stickConfig.deadzoneY = value
    local written = pcall(C_GamePad.SetConfig, config)
    if not written then return false end
    if C_GamePad.ApplyConfigs then pcall(C_GamePad.ApplyConfigs) end
    return true
end

local function ApplyTurnsDeadzone()
    if db.deadzoneApplied then return true end
    local configID = SingleConfigID()
    if not configID then return false end
    local got, config = pcall(C_GamePad.GetConfig, configID)
    if not got then return false end
    local stickConfig = FindLeftStickConfig(config)
    if not stickConfig then return false end
    db.deadzoneApplied = true
    db.deadzoneYOriginal = stickConfig.deadzoneY
    if not WriteLeftStickDeadzoneY(STICK_DEADZONE_Y) then
        db.deadzoneApplied = nil
        db.deadzoneYOriginal = nil
        return false
    end
    return true
end

local function RestoreTurnsDeadzone()
    if not db.deadzoneApplied then return true end
    if WriteLeftStickDeadzoneY(db.deadzoneYOriginal) then
        db.deadzoneApplied = nil
        db.deadzoneYOriginal = nil
        return true
    end
    return false
end

local function ReassertTurnsDeadzone()
    if not db or db.mode ~= "turns" then return end
    if db.deadzoneApplied then
        WriteLeftStickDeadzoneY(STICK_DEADZONE_Y)
    else
        local applied = ApplyTurnsDeadzone()
        if not applied and not deadzoneWarningShown and not UnitAffectingCombat("player") then
            deadzoneWarningShown = true
            print("ControllerFoibles: left stick vertical deadzone not adjustable on this device config")
        end
    end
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
        if enterT >= (flag ~= nil and 1 or ENTER_TICKS) then Enter() end
    else
        enterT = 0
    end
end

local function OnModeChanged()
    if not db then return end
    if db.mode == "turns" then
        ReassertTurnsDeadzone()
    else
        if active then Leave() end
        RestoreTurnsDeadzone()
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
    pcall(setting.SetValueChangedCallback, setting, OnModeChanged)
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
f:RegisterEvent("GAME_PAD_CONNECTED")
f:RegisterEvent("GAME_PAD_CONFIGS_CHANGED")
f:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
        db = ControllerFoiblesDB or {}
        ControllerFoiblesDB = db
        if db.mode ~= "turns" then db.mode = DEFAULT_MODE end
        BuildSettings()
        local deviceConnected = C_GamePad and C_GamePad.GetActiveDeviceID and C_GamePad.GetActiveDeviceID()
        if deviceConnected then ReassertTurnsDeadzone() end
    elseif event == "PLAYER_LOGIN" and db then
        RestoreSaved()
        RestoreTurnsDeadzone()
        ReassertTurnsDeadzone()
        C_Timer.NewTicker(TICK_SECONDS, OnTick)
    elseif event == "PLAYER_REGEN_DISABLED" then
        enterT, exitT = 0, 0
        if active then Leave() end
    elseif event == "PLAYER_REGEN_ENABLED" then
        RestoreSaved()
        if db and db.mode == "turns" then
            ReassertTurnsDeadzone()
        else
            RestoreTurnsDeadzone()
        end
    elseif event == "GAME_PAD_CONNECTED" or event == "GAME_PAD_CONFIGS_CHANGED" then
        C_Timer.After(0.2, ReassertTurnsDeadzone)
    end
end)
