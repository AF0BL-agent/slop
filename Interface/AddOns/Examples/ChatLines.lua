local REMINDER_COLOR = { 1.0, 0.6, 0.15 }
local WARNING_COLOR = { 1.0, 0.3, 0.3 }

local function ChatMessage(text, color)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage(text, color and color[1], color and color[2], color and color[3])
    else
        print(text)
    end
end

local function Notice(addonName, text)
    ChatMessage(addonName .. ": " .. text)
end

local function Remind(text)
    ChatMessage("You're missing " .. text, REMINDER_COLOR)
end

local function Warn(addonName, text)
    ChatMessage(addonName .. ": " .. text, WARNING_COLOR)
end
