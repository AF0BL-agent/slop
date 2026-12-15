local ADDON_NAME = ...

local TANK_CVAR = "GamePadTankTurnSpeed"
local RUN_CVAR = "GamePadRunThreshold"
local RUN_VALUE = "0"
local DEFAULT_TANK_VALUE = "1"
local MIN_STEERING_SPEED = 0.1
local MAX_STEERING_SPEED = 2
local TICK_SECONDS = 0.1
local ENTER_TICKS = 3
local EXIT_TICKS = 3
local DEADZONE = 0.25
local SHOOTING_SPELLS = { 5019, 75 }
local AUTO_RUN_LABEL = "Left stick turns instead of strafing while auto running"
local SHOOTING_LABEL = "Left stick turns instead of strafing while shooting"
local RUN_LABEL = "run speed while steering"
local SPEED_LABEL = "steering speed"
local AUTO_RUN_DESCRIPTION = "Checked: left stick left/right steers like the arrow keys while auto running, so auto run keeps going; a firm backward push still stops, a firm forward push still ends auto run. Unchecked: stock behavior, any left stick input breaks auto run."
local SHOOTING_DESCRIPTION = "Checked: left stick left/right turns the character while wand shooting or Auto Shot is active, so shooting keeps going when the target moves behind you. Unchecked: stock behavior, left/right strafes and stops shooting."
local RUN_DESCRIPTION = "Never drop to walking speed while steering. Off leaves the stock run and walk threshold."
local SPEED_DESCRIPTION = "Turn rate used to steer while auto running or shooting."

local db
local active, shooting = false, false
local enterT, exitT = 0, 0
local appliedCVars = {}

local function SetCVarSafe(name, value)
    local ok, res = pcall(SetCVar, name, value)
    return ok and res ~= false
end

local function RestoreSaved()
    if not (db and db.saved) then return end
    local pending
    for name, value in pairs(db.saved) do
        if SetCVarSafe(name, value) then
            appliedCVars[name] = nil
        else
            pending = pending or {}
            pending[name] = value
        end
    end
    db.saved = pending
end

local function TankTurnValue()
    local speed = db.steeringSpeed
    if type(speed) ~= "number" or speed < MIN_STEERING_SPEED or speed > MAX_STEERING_SPEED then
        return DEFAULT_TANK_VALUE
    end
    return tostring(speed)
end

local function IsShooting()
    if not db.turnWhileShooting then return false end
    for _, spellID in ipairs(SHOOTING_SPELLS) do
        local called, current = pcall(IsCurrentSpell, spellID)
        if called and not (issecretvalue and issecretvalue(current)) and current == true then
            return true
        end
    end
    return false
end

local function SyncCVars()
    if not db then return end
    local overrides
    if active or shooting then
        overrides = { [TANK_CVAR] = TankTurnValue() }
        if active and db.runSpeedSteering ~= false then
            overrides[RUN_CVAR] = RUN_VALUE
        end
    end
    for name in pairs(appliedCVars) do
        if overrides == nil or overrides[name] == nil then
            local previous = db.saved and db.saved[name]
            if previous ~= nil and SetCVarSafe(name, previous) then
                appliedCVars[name] = nil
                db.saved[name] = nil
            end
        end
    end
    if overrides ~= nil then
        db.saved = db.saved or {}
        for name, value in pairs(overrides) do
            if appliedCVars[name] ~= value then
                if db.saved[name] == nil then
                    local previous = GetCVar(name)
                    if previous ~= nil then
                        db.saved[name] = previous
                    end
                end
                if SetCVarSafe(name, value) then
                    appliedCVars[name] = value
                end
            end
        end
    end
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
    shooting = IsShooting()
    if UnitAffectingCombat("player") or not db.turnWhileAutoRun then
        enterT, exitT = 0, 0
        active = false
        SyncCVars()
        return
    end
    local speed = GetUnitSpeed("player")
    if issecretvalue and issecretvalue(speed) then
        enterT, exitT = 0, 0
        if active then active = false end
        SyncCVars()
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
            if exitT >= EXIT_TICKS then active = false end
        end
    elseif running then
        enterT = enterT + 1
        if enterT >= (flag ~= nil and 1 or ENTER_TICKS) then
            active = true
            enterT = 0
        end
    else
        enterT = 0
    end
    SyncCVars()
end

local function BuildSettings()
    if not Settings then return end
    if not (Settings.VarType and Settings.RegisterVerticalLayoutCategory and Settings.RegisterAddOnSetting and Settings.RegisterAddOnCategory) then
        print("ControllerFoibles: settings API unavailable, edit ControllerFoiblesDB")
        return
    end
    local categoryCreated, category = pcall(Settings.RegisterVerticalLayoutCategory, ADDON_NAME)
    if not categoryCreated or not category then return end

    local function Register(key, varType, label, defaultValue)
        local ok, setting = pcall(Settings.RegisterAddOnSetting, category,
            ADDON_NAME .. "." .. key, key, db, varType, label, defaultValue)
        return ok and setting or nil
    end

    local autoRunSetting = Register("turnWhileAutoRun", type(true), AUTO_RUN_LABEL, false)
    local shootingSetting = Register("turnWhileShooting", type(true), SHOOTING_LABEL, false)
    local runSetting = Register("runSpeedSteering", type(true), RUN_LABEL, true)
    local speedSetting = Register("steeringSpeed", type(1), SPEED_LABEL, 1)

    if autoRunSetting and Settings.CreateCheckbox then
        pcall(Settings.CreateCheckbox, category, autoRunSetting, AUTO_RUN_DESCRIPTION)
    end
    if shootingSetting and Settings.CreateCheckbox then
        pcall(Settings.CreateCheckbox, category, shootingSetting, SHOOTING_DESCRIPTION)
    end
    if runSetting and Settings.CreateCheckbox then
        pcall(Settings.CreateCheckbox, category, runSetting, RUN_DESCRIPTION)
    end
    if speedSetting and Settings.CreateSliderOptions and Settings.CreateSlider then
        local optionsCreated, sliderOptions = pcall(Settings.CreateSliderOptions,
            MIN_STEERING_SPEED, MAX_STEERING_SPEED, 0.1)
        if optionsCreated and sliderOptions then
            pcall(Settings.CreateSlider, category, speedSetting, sliderOptions, SPEED_DESCRIPTION)
        end
    end
    pcall(Settings.RegisterAddOnCategory, category)
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_REGEN_DISABLED")
f:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
        db = ControllerFoiblesDB or {}
        ControllerFoiblesDB = db
        if db.mode == "turns" then db.turnWhileAutoRun = true end
        db.mode = nil
        BuildSettings()
    elseif event == "PLAYER_LOGIN" and db then
        RestoreSaved()
        C_Timer.NewTicker(TICK_SECONDS, OnTick)
    elseif event == "PLAYER_REGEN_DISABLED" then
        enterT, exitT = 0, 0
        active = false
    end
end)
