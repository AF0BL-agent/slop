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
local NOTE_TEXT = "While auto running, left/right steers like the arrow keys and backward stops. Pushing forward is movement input to the engine and still ends auto run."

local db
local active = false
local enterT, exitT = 0, 0
local UIRefresh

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

local function SetMode(mode)
    if not db then return end
    db.mode = mode == "turns" and "turns" or DEFAULT_MODE
    if db.mode ~= "turns" and active then Leave() end
    if UIRefresh then UIRefresh() end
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
    if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then
        print("ControllerFoibles: settings API unavailable, /dump ControllerFoiblesDB.mode to change it")
        return
    end

    local panel = CreateFrame("Frame", "ControllerFoiblesPanel")
    panel:Hide()

    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    title:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -16)
    title:SetText(ADDON_NAME)

    local note = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    note:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    note:SetWidth(560)
    note:SetJustifyH("LEFT")
    note:SetText(NOTE_TEXT)

    local label = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -92)
    label:SetText(ROW_LABEL)

    local dropWidth, dropHeight = 200, 22

    local button = CreateFrame("Button", nil, panel)
    button:SetSize(dropWidth, dropHeight)
    button:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -24, -86)

    local function HasAtlas(atlas)
        return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) ~= nil
    end

    local bar = button:CreateTexture(nil, "BACKGROUND")
    if HasAtlas("common-dropdown-textholder") then
        bar:SetAtlas("common-dropdown-textholder")
        bar:SetPoint("TOPLEFT", button, "TOPLEFT", -7, 7)
        bar:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 7, -7)
    else
        bar:SetColorTexture(0, 0, 0, 0.4)
        bar:SetAllPoints(button)
    end

    local highlight = button:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetColorTexture(1, 1, 1, 0.12)
    highlight:SetAllPoints(bar)

    local text = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("LEFT", button, "LEFT", 8, 0)

    if HasAtlas("common-dropdown-a-button") then
        local arrow = button:CreateTexture(nil, "OVERLAY")
        arrow:SetAtlas("common-dropdown-a-button")
        arrow:SetSize(18, 18)
        arrow:SetPoint("RIGHT", button, "RIGHT", -6, 0)
    end

    local catcher = CreateFrame("Button", nil, UIParent)
    catcher:SetFrameStrata("TOOLTIP")
    catcher:SetAllPoints(UIParent)
    catcher:Hide()

    local list = CreateFrame("Frame", nil, catcher)
    list:SetSize(dropWidth + 8, dropHeight * #MODES + 8)
    list:SetPoint("TOPRIGHT", button, "BOTTOMRIGHT", 7, -4)
    local listBackground = list:CreateTexture(nil, "BACKGROUND")
    listBackground:SetColorTexture(0.05, 0.05, 0.05, 0.95)
    listBackground:SetAllPoints(list)

    local entryTexts = {}
    local refresh = function()
        local mode = db and db.mode or DEFAULT_MODE
        text:SetText(mode)
        for name, entryText in pairs(entryTexts) do
            entryText:SetFontObject(name == mode and "GameFontHighlight" or "GameFontNormal")
        end
    end
    UIRefresh = refresh

    for index, mode in ipairs(MODES) do
        local entry = CreateFrame("Button", nil, list)
        entry:SetSize(dropWidth, dropHeight)
        entry:SetPoint("TOPLEFT", list, "TOPLEFT", 4, -4 - dropHeight * (index - 1))
        local entryHighlight = entry:CreateTexture(nil, "HIGHLIGHT")
        entryHighlight:SetColorTexture(1, 1, 1, 0.15)
        entryHighlight:SetAllPoints(entry)
        local entryText = entry:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        entryText:SetPoint("LEFT", entry, "LEFT", 6, 0)
        entryText:SetText(mode)
        entryTexts[mode] = entryText
        entry:SetScript("OnClick", function()
            SetMode(mode)
            catcher:Hide()
        end)
    end
    refresh()

    catcher:SetScript("OnClick", function() catcher:Hide() end)
    button:SetScript("OnClick", function()
        if catcher:IsShown() then
            catcher:Hide()
        else
            refresh()
            catcher:Show()
        end
    end)

    function panel.OnRefresh() refresh() end
    function panel.OnDefault() SetMode(DEFAULT_MODE) end

    local category = Settings.RegisterCanvasLayoutCategory(panel, ADDON_NAME)
    Settings.RegisterAddOnCategory(category)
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
