local ADDON_NAME = ...

local TANK_CVAR = "GamePadTankTurnSpeed"
local RUN_CVAR = "GamePadRunThreshold"
local RUN_VALUE = "0"
local DEFAULT_TANK_VALUE = "1"
local MIN_STEERING_SPEED = 0.1
local MAX_STEERING_SPEED = 2
local MIN_RESTORE_DELAY = 0
local MAX_RESTORE_DELAY = 1
local WAND_SPELL_ID = 5019
local AUTO_SHOT_SPELL_ID = 75
local TICK_SECONDS = 0.1
local ENTER_TICKS = 3
local EXIT_TICKS = 3
local DEADZONE = 0.25
local MODES = { "strafes", "turns" }
local DEFAULT_MODE = "strafes"
local ROW_LABEL = "left stick left/right while auto running"
local RUN_LABEL = "run speed while steering"
local SPEED_LABEL = "steering speed"
local WAND_LABEL = "turn while shooting a wand"
local SHOT_LABEL = "turn while hunter auto shot is firing"
local DROPDOWN_DESCRIPTION = "strafes is stock behavior. turns steers left/right like the arrow keys while auto running; a firm backward push still stops, a firm forward push still ends auto run."
local RUN_DESCRIPTION = "Never drop to walking speed while steering. Off leaves the stock run and walk threshold."
local SPEED_DESCRIPTION = "Turn rate used to steer while auto running."
local WAND_DESCRIPTION = "Steer while a wand is firing, like while auto running. Off leaves stock strafing."
local SHOT_DESCRIPTION = "Steer while the hunter's auto shot is firing, like while auto running. Off leaves stock strafing."
local RESTORE_LABEL = "strafe restore delay"
local RESTORE_DESCRIPTION = "Seconds steering lingers after auto run or shooting ends, before stock strafing returns."

local db
local active = false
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

local function ExitTicks()
    local delay = db.restoreDelay
    if type(delay) ~= "number" or delay < MIN_RESTORE_DELAY or delay > MAX_RESTORE_DELAY then
        return EXIT_TICKS
    end
    return math.floor(delay / TICK_SECONDS + 0.5)
end

local function SyncCVars(allowCombat)
    if not db or (UnitAffectingCombat("player") and not allowCombat) then return end
    local overrides
    if active then
        overrides = { [TANK_CVAR] = TankTurnValue() }
        if db.runSpeedSteering ~= false then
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

local function CastingFlag(spellID)
    local ok, value = pcall(IsCurrentSpell, spellID)
    if not ok or value == nil then return false end
    if issecretvalue and issecretvalue(value) then return false end
    return value == true or value == 1
end

local function ShootingNow()
    if not db then return false end
    if db.wandTurning == true and CastingFlag(WAND_SPELL_ID) then return true end
    if db.autoShotTurning == true and CastingFlag(AUTO_SHOT_SPELL_ID) then return true end
    return false
end

local function OnTick()
    if not db then return end
    if UnitAffectingCombat("player") then
        enterT, exitT = 0, 0
        if active and (db.mode ~= "turns" or not ShootingNow()) then
            active = false
        end
        return
    end
    if db.mode ~= "turns" then
        enterT, exitT = 0, 0
        if active then active = false end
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
    local shooting = ShootingNow()
    local running
    if flag ~= nil then
        running = (flag or shooting) and not UnitOnTaxi("player")
    elseif shooting then
        running = not UnitOnTaxi("player")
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
            if exitT >= ExitTicks() then active = false end
        end
    elseif running then
        enterT = enterT + 1
        if enterT >= ((flag ~= nil or shooting) and 1 or ENTER_TICKS) then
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

    local modeSetting = Register("mode", type(DEFAULT_MODE), ROW_LABEL, DEFAULT_MODE)
    local runSetting = Register("runSpeedSteering", type(true), RUN_LABEL, true)
    local speedSetting = Register("steeringSpeed", type(1), SPEED_LABEL, 1)
    local wandSetting = Register("wandTurning", type(true), WAND_LABEL, false)
    local shotSetting = Register("autoShotTurning", type(true), SHOT_LABEL, false)
    local restoreSetting = Register("restoreDelay", type(1), RESTORE_LABEL, EXIT_TICKS * TICK_SECONDS)

    local createDropdown = Settings.CreateDropdown or Settings.CreateDropDown
    if modeSetting and createDropdown and Settings.CreateControlTextContainer then
        local optionsCreated, options = pcall(function()
            local container = Settings.CreateControlTextContainer()
            for _, mode in ipairs(MODES) do
                container:Add(mode, mode)
            end
            return container:GetData()
        end)
        if optionsCreated and options then
            local dropdownCreated = pcall(createDropdown, category, modeSetting,
                function() return options end, DROPDOWN_DESCRIPTION)
            if not dropdownCreated then
                print("ControllerFoibles: dropdown control unavailable, edit ControllerFoiblesDB.mode")
            end
        end
    end
    local function AddCheckbox(setting, description)
        if setting and Settings.CreateCheckbox then
            pcall(Settings.CreateCheckbox, category, setting, description)
        end
    end
    AddCheckbox(runSetting, RUN_DESCRIPTION)
    AddCheckbox(wandSetting, WAND_DESCRIPTION)
    AddCheckbox(shotSetting, SHOT_DESCRIPTION)
    local function AddSlider(setting, min, max, step, description)
        if setting and Settings.CreateSliderOptions and Settings.CreateSlider then
            local optionsCreated, sliderOptions = pcall(Settings.CreateSliderOptions, min, max, step)
            if optionsCreated and sliderOptions then
                pcall(Settings.CreateSlider, category, setting, sliderOptions, description)
            end
        end
    end
    AddSlider(speedSetting, MIN_STEERING_SPEED, MAX_STEERING_SPEED, 0.1, SPEED_DESCRIPTION)
    AddSlider(restoreSetting, MIN_RESTORE_DELAY, MAX_RESTORE_DELAY, 0.1, RESTORE_DESCRIPTION)
    pcall(Settings.RegisterAddOnCategory, category)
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
        if active and (db.mode ~= "turns" or not ShootingNow()) then
            active = false
            RestoreSaved()
        elseif not active and db and db.mode == "turns" and ShootingNow() then
            active = true
            SyncCVars(true)
        end
    elseif event == "PLAYER_REGEN_ENABLED" then
        RestoreSaved()
    end
end)
