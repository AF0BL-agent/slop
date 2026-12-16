local DEFAULTS = { turns = false, speed = 1 }

local function WithDefaults(saved)
    saved = type(saved) == "table" and saved or {}
    for key, value in pairs(DEFAULTS) do
        if saved[key] == nil then
            saved[key] = value
        end
    end
    return saved
end

local function MoveRenamedKey(saved)
    if saved.mode == "turns" then
        saved.turns = true
    end
    saved.mode = nil
end

local function OnEvent(self, event, arg1)
    if event == "ADDON_LOADED" and arg1 == "Examples" then
        ExamplesDB = WithDefaults(ExamplesDB)
        MoveRenamedKey(ExamplesDB)
    end
end

local SavedVariablesFrame = CreateFrame("Frame")
SavedVariablesFrame:RegisterEvent("ADDON_LOADED")
SavedVariablesFrame:SetScript("OnEvent", OnEvent)
