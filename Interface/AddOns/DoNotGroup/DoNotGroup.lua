local ADDON_NAME = "DoNotGroup"

local SharedList
local Settings

local function ChatMessage(text, red, green, blue)
    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage(text, red, green, blue)
    else
        print(text)
    end
end

local function CapitalizeName(name)
    local capitalizedName = name:gsub("(%S+)", function(word)
        return word:sub(1, 1):upper() .. word:sub(2):lower()
    end)
    return capitalizedName
end

local function LowerCaseName(name)
    return name:lower()
end

local function QuotedName(commandArguments)
    return commandArguments:match('^"([^"]+)"')
end

local function SplitNameAndRemainder(commandArguments)
    local firstName, secondName, remainder = commandArguments:match("^(%S+)%s*(%S*)%s*(.-)$")
    if not firstName then
        return nil, nil
    end
    if secondName == "" then
        return firstName, remainder
    end
    return firstName .. " " .. secondName, remainder
end

local function LookupCandidates(commandArguments)
    local candidates = {}
    local quotedName = QuotedName(commandArguments)
    if quotedName then
        candidates[#candidates + 1] = quotedName
        return candidates
    end
    local firstName, secondName = commandArguments:match("^(%S+)%s*(%S*)")
    if not firstName then
        return candidates
    end
    if secondName ~= "" then
        candidates[#candidates + 1] = firstName .. " " .. secondName
    end
    candidates[#candidates + 1] = firstName
    return candidates
end

local function PlayerName()
    local playerName = UnitName("player")
    if type(playerName) ~= "string" or playerName == "" then
        return "unknown"
    end
    return playerName
end

local function CurrentDate()
    return date("%Y-%m-%d")
end

local function GetIgnoreEntries()
    local ignoreEntries = {}
    if C_FriendList and C_FriendList.GetNumIgnores and C_FriendList.GetIgnoreInfo then
        for ignoreIndex = 1, C_FriendList.GetNumIgnores() do
            local ignoreInfo = C_FriendList.GetIgnoreInfo(ignoreIndex)
            local ignoreName, ignoreNote
            if type(ignoreInfo) == "table" then
                ignoreName = ignoreInfo.name
                ignoreNote = ignoreInfo.note
            elseif type(ignoreInfo) == "string" then
                ignoreName = ignoreInfo
            end
            if type(ignoreName) == "string" and ignoreName ~= "" then
                if ignoreNote == "" then
                    ignoreNote = nil
                end
                ignoreEntries[LowerCaseName(ignoreName)] = { name = ignoreName, note = ignoreNote }
            end
        end
    elseif GetNumIgnores and GetIgnoreName then
        for ignoreIndex = 1, GetNumIgnores() do
            local ignoreName = GetIgnoreName(ignoreIndex)
            if type(ignoreName) == "string" and ignoreName ~= "" then
                ignoreEntries[LowerCaseName(ignoreName)] = { name = ignoreName, note = nil }
            end
        end
    end
    return ignoreEntries
end

local function SharedReasonText(sharedEntry)
    if sharedEntry.reason and sharedEntry.reason ~= "" then
        return sharedEntry.reason
    end
    return "no reason given"
end

local function BuildCombinedEntries()
    local combinedEntries = {}
    for lowerName, ignoreEntry in pairs(GetIgnoreEntries()) do
        combinedEntries[lowerName] = { name = ignoreEntry.name, note = ignoreEntry.note, ignored = true, shared = false }
    end
    for lowerName, sharedEntry in pairs(SharedList.entries) do
        local combinedEntry = combinedEntries[lowerName]
        if combinedEntry then
            combinedEntry.shared = true
            combinedEntry.sharedEntry = sharedEntry
        else
            combinedEntries[lowerName] = { name = sharedEntry.name, note = nil, ignored = false, shared = true, sharedEntry = sharedEntry }
        end
    end
    return combinedEntries
end

local function BuildEntryLine(combinedEntry)
    local sourceNames = {}
    if combinedEntry.ignored then
        sourceNames[#sourceNames + 1] = "ignored"
    end
    if combinedEntry.shared then
        sourceNames[#sourceNames + 1] = "shared"
    end
    local entryLine = combinedEntry.name .. " [" .. table.concat(sourceNames, ", ") .. "]"
    local reasonParts = {}
    if combinedEntry.sharedEntry then
        reasonParts[#reasonParts + 1] = SharedReasonText(combinedEntry.sharedEntry)
    end
    if combinedEntry.note then
        reasonParts[#reasonParts + 1] = "ignore note: " .. combinedEntry.note
    end
    if #reasonParts > 0 then
        entryLine = entryLine .. " - " .. table.concat(reasonParts, "; ")
    end
    return entryLine
end

local function PrintCombinedList()
    local combinedEntries = BuildCombinedEntries()
    local lowerNames = {}
    local sharedOnlyCount = 0
    local ignoredOnlyCount = 0
    local bothCount = 0
    for lowerName, combinedEntry in pairs(combinedEntries) do
        lowerNames[#lowerNames + 1] = lowerName
        if combinedEntry.ignored and combinedEntry.shared then
            bothCount = bothCount + 1
        elseif combinedEntry.ignored then
            ignoredOnlyCount = ignoredOnlyCount + 1
        else
            sharedOnlyCount = sharedOnlyCount + 1
        end
    end
    table.sort(lowerNames)
    if #lowerNames == 0 then
        ChatMessage("DoNotGroup: the combined list is empty")
        return
    end
    ChatMessage("DoNotGroup: " .. #lowerNames .. " blocked players (shared " .. sharedOnlyCount .. ", ignored " .. ignoredOnlyCount .. ", both " .. bothCount .. ")")
    for _, lowerName in ipairs(lowerNames) do
        ChatMessage("  " .. BuildEntryLine(combinedEntries[lowerName]), 1.0, 0.6, 0.15)
    end
end

local function AddEntry(commandArguments)
    local quotedName = QuotedName(commandArguments)
    local targetName, reason
    if quotedName then
        targetName = quotedName
        reason = commandArguments:match('^"[^"]+"%s*(.-)$')
    else
        targetName, reason = SplitNameAndRemainder(commandArguments)
    end
    if not targetName then
        ChatMessage("Usage: /dng add <name> <reason> - the reason is optional; quote one-word names before a reason")
        return
    end
    local displayName = CapitalizeName(targetName)
    SharedList.entries[LowerCaseName(targetName)] = {
        name = displayName,
        reason = reason,
        addedBy = PlayerName(),
        addedAt = CurrentDate(),
    }
    ChatMessage("DoNotGroup: " .. displayName .. " added to the shared do-not-group list", 1.0, 0.6, 0.15)
end

local function RemoveEntry(commandArguments)
    local candidates = LookupCandidates(commandArguments)
    if #candidates == 0 then
        ChatMessage("Usage: /dng remove <name>")
        return
    end
    for _, candidateName in ipairs(candidates) do
        local lowerName = LowerCaseName(candidateName)
        local sharedEntry = SharedList.entries[lowerName]
        if sharedEntry then
            SharedList.entries[lowerName] = nil
            ChatMessage("DoNotGroup: " .. sharedEntry.name .. " removed from the shared do-not-group list")
            return
        end
    end
    ChatMessage("DoNotGroup: " .. CapitalizeName(candidates[1]) .. " is not on the shared do-not-group list")
end

local function SetReason(commandArguments)
    local quotedName = QuotedName(commandArguments)
    local targetName, reason
    if quotedName then
        targetName = quotedName
        reason = commandArguments:match('^"[^"]+"%s*(.-)$')
    else
        targetName, reason = SplitNameAndRemainder(commandArguments)
    end
    if not targetName then
        ChatMessage("Usage: /dng reason <name> <reason>")
        return
    end
    local sharedEntry = SharedList.entries[LowerCaseName(targetName)]
    if not sharedEntry then
        ChatMessage("DoNotGroup: " .. CapitalizeName(targetName) .. " is not on the shared do-not-group list - add first with /dng add")
        return
    end
    sharedEntry.reason = reason
    ChatMessage("DoNotGroup: reason for " .. sharedEntry.name .. " set to: " .. SharedReasonText(sharedEntry), 1.0, 0.6, 0.15)
end

local function PrintCheck(commandArguments)
    local candidates = LookupCandidates(commandArguments)
    if #candidates == 0 then
        ChatMessage("Usage: /dng check <name>")
        return
    end
    local sharedEntry = nil
    local ignoreEntry = nil
    for _, candidateName in ipairs(candidates) do
        local lowerName = LowerCaseName(candidateName)
        sharedEntry = SharedList.entries[lowerName]
        ignoreEntry = GetIgnoreEntries()[lowerName]
        if sharedEntry or ignoreEntry then
            break
        end
    end
    if not sharedEntry and not ignoreEntry then
        ChatMessage("DoNotGroup: " .. CapitalizeName(candidates[1]) .. " is not on the shared list or this character's ignore list")
        return
    end
    ChatMessage("DoNotGroup: " .. ((sharedEntry and sharedEntry.name) or ignoreEntry.name))
    if sharedEntry then
        ChatMessage("  shared do-not-group: " .. SharedReasonText(sharedEntry) .. " (added by " .. (sharedEntry.addedBy or "unknown") .. " on " .. (sharedEntry.addedAt or "unknown date") .. ")", 1.0, 0.6, 0.15)
    else
        ChatMessage("  shared do-not-group: not listed")
    end
    if ignoreEntry then
        local ignoreLine = "  character ignore: yes"
        if ignoreEntry.note then
            ignoreLine = ignoreLine .. " (note: " .. ignoreEntry.note .. ")"
        end
        ChatMessage(ignoreLine, 1.0, 0.6, 0.15)
    else
        ChatMessage("  character ignore: no")
    end
end

local function AdoptIgnores()
    local playerName = PlayerName()
    local importedCount = 0
    for lowerName, ignoreEntry in pairs(GetIgnoreEntries()) do
        if not SharedList.entries[lowerName] then
            SharedList.entries[lowerName] = {
                name = ignoreEntry.name,
                reason = "imported from " .. playerName .. "'s ignore list",
                addedBy = playerName,
                addedAt = CurrentDate(),
            }
            importedCount = importedCount + 1
        end
    end
    ChatMessage("DoNotGroup: imported " .. importedCount .. " ignore list entries into the shared do-not-group list")
end

local function ToggleSetting(settingsKey, slashName, settingLabel, commandArguments)
    local newValue = nil
    local lowerArguments = commandArguments:lower()
    if lowerArguments == "on" or lowerArguments == "true" then
        newValue = true
    elseif lowerArguments == "off" or lowerArguments == "false" then
        newValue = false
    elseif lowerArguments == "" then
        newValue = not Settings[settingsKey]
    end
    if newValue == nil then
        ChatMessage("Usage: /dng " .. slashName .. " on|off - " .. settingLabel .. " (currently " .. (Settings[settingsKey] and "on" or "off") .. ")")
        return
    end
    Settings[settingsKey] = newValue
    ChatMessage("DoNotGroup: " .. settingLabel .. " " .. (newValue and "on" or "off"))
end

local function HandleGroupInvite(...)
    local inviterName = ...
    if not Settings or not Settings.autoDecline then
        return
    end
    if type(inviterName) ~= "string" or inviterName == "" then
        return
    end
    if issecretvalue and issecretvalue(inviterName) then
        return
    end
    local lowerName = LowerCaseName(inviterName)
    local sharedEntry = SharedList.entries[lowerName]
    local blocked = sharedEntry ~= nil or GetIgnoreEntries()[lowerName] ~= nil
    if not blocked then
        return
    end
    DeclineGroup()
    if StaticPopup_Hide then
        StaticPopup_Hide("PARTY_INVITE")
    end
    if Settings.declineWhisper and sharedEntry and sharedEntry.reason and sharedEntry.reason ~= "" then
        SendChatMessage("DoNotGroup: " .. sharedEntry.reason, "WHISPER", nil, inviterName)
    end
    local declineSource = "character ignore list"
    if sharedEntry then
        declineSource = "shared do-not-group list"
    end
    ChatMessage("DoNotGroup: declined group invite from " .. inviterName .. " (" .. declineSource .. ")", 1.0, 0.3, 0.3)
end

local function PrintHelp()
    ChatMessage("DoNotGroup: shared do-not-group list combined with this character's ignore list")
    ChatMessage("Usage: /dng add <name> <reason> - add or update a shared entry, reason optional; quote one-word names before a reason")
    ChatMessage("Usage: /dng remove <name> - remove a shared entry")
    ChatMessage("Usage: /dng reason <name> <reason> - change the reason on a shared entry")
    ChatMessage("Usage: /dng list - show the combined list")
    ChatMessage("Usage: /dng check <name> - show why a player is blocked")
    ChatMessage("Usage: /dng adopt - copy this character's ignore list into the shared list")
    ChatMessage("Usage: /dng decline on|off - auto-decline group invites from blocked players (currently " .. (Settings.autoDecline and "on" or "off") .. ")")
    ChatMessage("Usage: /dng whisper on|off - whisper the reason when auto-declining shared entries (currently " .. (Settings.declineWhisper and "on" or "off") .. ")")
end

local function HandleCommand(message)
    local commandArguments = message or ""
    local commandName, arguments = commandArguments:match("^(%S*)%s*(.-)$")
    commandName = commandName:lower()
    if commandName == "add" then
        AddEntry(arguments)
    elseif commandName == "remove" or commandName == "rm" or commandName == "delete" or commandName == "del" then
        RemoveEntry(arguments)
    elseif commandName == "reason" then
        SetReason(arguments)
    elseif commandName == "list" then
        PrintCombinedList()
    elseif commandName == "check" then
        PrintCheck(arguments)
    elseif commandName == "adopt" then
        AdoptIgnores()
    elseif commandName == "decline" then
        ToggleSetting("autoDecline", "decline", "auto-decline group invites from blocked players", arguments)
    elseif commandName == "whisper" then
        ToggleSetting("declineWhisper", "whisper", "whisper the reason when auto-declining shared entries", arguments)
    else
        PrintHelp()
    end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PARTY_INVITE_REQUEST")
eventFrame:SetScript("OnEvent", function(self, eventName, ...)
    if eventName == "ADDON_LOADED" then
        local loadedAddOnName = ...
        if loadedAddOnName == ADDON_NAME then
            DoNotGroupShared = DoNotGroupShared or {}
            DoNotGroupShared.entries = DoNotGroupShared.entries or {}
            DoNotGroupShared.settings = DoNotGroupShared.settings or {}
            DoNotGroupShared.settings.autoDecline = DoNotGroupShared.settings.autoDecline == true
            DoNotGroupShared.settings.declineWhisper = DoNotGroupShared.settings.declineWhisper == true
            SharedList = DoNotGroupShared
            Settings = DoNotGroupShared.settings
        end
    elseif eventName == "PARTY_INVITE_REQUEST" then
        HandleGroupInvite(...)
    end
end)

SLASH_DONOTGROUP1 = "/dng"
SLASH_DONOTGROUP2 = "/donotgroup"
SlashCmdList["DONOTGROUP"] = HandleCommand
