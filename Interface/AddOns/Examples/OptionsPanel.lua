local ExampleOptionsDB = {}
local ExampleOptionsCategory

local function FormatIntervalMinutes(minutes)
    return minutes .. "m"
end

local function GetInterval()
    local value = ExampleOptionsDB.minutesBetweenReminders
    if type(value) ~= "number" then
        return 15
    end
    return value
end

local function SetInterval(minutes)
    if type(minutes) ~= "number" then
        minutes = 15
    end
    ExampleOptionsDB.minutesBetweenReminders = minutes
end

local function RegisterIntervalSlider(category)
    local setting = Settings.RegisterProxySetting(category, "Examples.minutesBetweenReminders",
        Settings.VarType.Number, "Minutes between reminders", 15, GetInterval, SetInterval)
    local sliderOptions = Settings.CreateSliderOptions(1, 60, 1)
    sliderOptions:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, FormatIntervalMinutes)
    Settings.CreateSlider(category, setting, sliderOptions)
end

local function RegisterAlertCheckbox(category)
    local setting = Settings.RegisterAddOnSetting(category, "Examples.alert", "alert",
        ExampleOptionsDB, type(true), "Alert when missing", true)
    Settings.CreateCheckbox(category, setting)
end

local function RegisterOptionsCategory()
    local created, category = pcall(Settings.RegisterVerticalLayoutCategory, "Examples")
    if not created or not category then
        return
    end
    RegisterIntervalSlider(category)
    RegisterAlertCheckbox(category)
    Settings.RegisterAddOnCategory(category)
    ExampleOptionsCategory = category
end

SLASH_EXAMPLEOPTIONS1 = "/exampleoptions"
SlashCmdList["EXAMPLEOPTIONS"] = function(message)
    if ExampleOptionsCategory and Settings then
        Settings.OpenToCategory(ExampleOptionsCategory.ID)
    end
end
