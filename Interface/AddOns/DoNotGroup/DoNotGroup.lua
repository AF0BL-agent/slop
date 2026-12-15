local ADDON_NAME = "DoNotGroup"
local WINDOW_NAME = "DoNotGroupWindow"

local WINDOW_WIDTH = 640
local WINDOW_HEIGHT = 440
local ROW_WIDTH = 560
local ROW_HEIGHT = 20

local SharedList
local Settings

local windowFrame
local statusText
local filterInput
local nameHeaderText
local addedHeaderText
local scrollChild
local listScrollFrame
local autoDeclineCheck
local ignoreChatsCheck
local addNameInput
local addReasonInput
local rowFrames = {}
local sortBy = "name"
local sortAscending = true
local RefreshWindow
local ApplyIgnoreChats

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

local IGNORE_PROBE_LIMIT = 100

local function UsableIgnoreName(value)
    if value == nil then
        return nil, "nil"
    end
    if issecretvalue and issecretvalue(value) then
        return nil, "secret"
    end
    if type(value) ~= "string" then
        return nil, "wrongtype"
    end
    local trimmedName = value:match("^%s*(%S+%s+%S+)%s*$")
    if not trimmedName then
        return nil, "badname"
    end
    return trimmedName, "name"
end

local function UsableIgnoreCount(getCountFunction)
    if type(getCountFunction) ~= "function" then
        return nil, "missing"
    end
    local ok, ignoreCount = pcall(getCountFunction)
    if not ok then
        return nil, "error"
    end
    if ignoreCount == nil then
        return nil, "nil"
    end
    if issecretvalue and issecretvalue(ignoreCount) then
        return nil, "secret"
    end
    if type(ignoreCount) ~= "number" then
        return nil, "wrongtype"
    end
    return ignoreCount, "number"
end

local function RecordIgnoreEntry(ignoreEntries, ignoreName)
    local lowerName = LowerCaseName(ignoreName)
    if not ignoreEntries[lowerName] then
        ignoreEntries[lowerName] = { name = ignoreName }
    end
end

local function CollectIgnoreSource(ignoreEntries, label, getCountFunction, getNameFunction)
    local ignoreCount, countStatus = UsableIgnoreCount(getCountFunction)
    local firstStatus = "missing"
    local collectedCount = 0
    if type(getNameFunction) == "function" then
        local probeLimit = ignoreCount or IGNORE_PROBE_LIMIT
        for ignoreIndex = 1, probeLimit do
            local ok, ignoreNameValue = pcall(getNameFunction, ignoreIndex)
            local ignoreName, nameStatus
            if ok then
                ignoreName, nameStatus = UsableIgnoreName(ignoreNameValue)
            else
                nameStatus = "error"
            end
            if ignoreIndex == 1 then
                firstStatus = nameStatus
            end
            if ignoreName then
                RecordIgnoreEntry(ignoreEntries, ignoreName)
                collectedCount = collectedCount + 1
            elseif ignoreCount == nil then
                break
            end
        end
    end
    local countText = ignoreCount
    if type(countText) ~= "number" then
        countText = countStatus
    end
    return label .. "(count=" .. countText .. ",name1=" .. firstStatus .. ",got=" .. collectedCount .. ")"
end

local function HarvestIgnoreEntryNames(ignoreEntries)
    if not SocialUIFrame then
        return "ui(missing)"
    end
    local harvestedCount = 0
    local function VisitFrame(frame, depth)
        if not frame or depth > 10 then
            return
        end
        local ok, nameText = pcall(function()
            if not frame.GetBlockType or not frame.Name then
                return nil
            end
            return frame.Name:GetText()
        end)
        if ok then
            local ignoreName = UsableIgnoreName(nameText)
            if ignoreName then
                local lowerName = LowerCaseName(ignoreName)
                if not ignoreEntries[lowerName] then
                    ignoreEntries[lowerName] = { name = ignoreName }
                    harvestedCount = harvestedCount + 1
                end
            end
        end
        local ok, childFrames = pcall(frame.GetChildren, frame)
        if ok and type(childFrames) == "table" then
            for _, childFrame in pairs(childFrames) do
                local childType = type(childFrame)
                if childType == "table" or childType == "userdata" then
                    VisitFrame(childFrame, depth + 1)
                end
            end
        end
    end
    VisitFrame(SocialUIFrame, 0)
    return "ui(" .. harvestedCount .. ")"
end

local function GetIgnoreEntries()
    local ignoreEntries = {}
    local diagnostics = {}
    if type(C_FriendList) == "table" and type(C_FriendList.GetIgnoreName) == "function" then
        diagnostics[#diagnostics + 1] = CollectIgnoreSource(ignoreEntries, "friendlist", C_FriendList.GetNumIgnores, C_FriendList.GetIgnoreName)
    else
        diagnostics[#diagnostics + 1] = "friendlist(missing)"
    end
    if type(GetIgnoreName) == "function" then
        diagnostics[#diagnostics + 1] = CollectIgnoreSource(ignoreEntries, "global", GetNumIgnores, GetIgnoreName)
    else
        diagnostics[#diagnostics + 1] = "global(missing)"
    end
    if next(ignoreEntries) == nil then
        diagnostics[#diagnostics + 1] = HarvestIgnoreEntryNames(ignoreEntries)
    end
    return ignoreEntries, table.concat(diagnostics, " ")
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
        combinedEntries[lowerName] = { key = lowerName, name = ignoreEntry.name, note = ignoreEntry.note, ignored = true, shared = false }
    end
    for lowerName, sharedEntry in pairs(SharedList.entries) do
        local combinedEntry = combinedEntries[lowerName]
        if combinedEntry then
            combinedEntry.shared = true
            combinedEntry.sharedEntry = sharedEntry
        else
            combinedEntries[lowerName] = { key = lowerName, name = sharedEntry.name, note = nil, ignored = false, shared = true, sharedEntry = sharedEntry }
        end
    end
    return combinedEntries
end

local function EntryMatchesFilter(combinedEntry, filterText)
    if filterText == "" then
        return true
    end
    local searchableTexts = { combinedEntry.name }
    if combinedEntry.sharedEntry then
        searchableTexts[#searchableTexts + 1] = combinedEntry.sharedEntry.reason or ""
    end
    if combinedEntry.note then
        searchableTexts[#searchableTexts + 1] = combinedEntry.note
    end
    for _, searchText in ipairs(searchableTexts) do
        if LowerCaseName(searchText):find(filterText, 1, true) then
            return true
        end
    end
    return false
end

local function CompareEntries(entryA, entryB)
    if sortBy == "added" then
        local addedA = (entryA.sharedEntry and entryA.sharedEntry.addedAt) or ""
        local addedB = (entryB.sharedEntry and entryB.sharedEntry.addedAt) or ""
        if addedA ~= addedB then
            if sortAscending then
                return addedA < addedB
            end
            return addedA > addedB
        end
    end
    local nameA = LowerCaseName(entryA.name)
    local nameB = LowerCaseName(entryB.name)
    if sortAscending then
        return nameA < nameB
    end
    return nameA > nameB
end

local function ReleaseRowFrames()
    for _, rowFrame in ipairs(rowFrames) do
        rowFrame:Hide()
        rowFrame:SetParent(nil)
    end
    rowFrames = {}
end

local function BuildRow(combinedEntry, rowIndex)
    local rowFrame = CreateFrame("Frame", nil, scrollChild)
    rowFrame:SetWidth(ROW_WIDTH)
    rowFrame:SetHeight(ROW_HEIGHT)
    rowFrame:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 0, -((rowIndex - 1) * ROW_HEIGHT))
    rowFrame:EnableMouse(true)
    rowFrames[#rowFrames + 1] = rowFrame

    local sharedEntry = combinedEntry.sharedEntry
    rowFrame:SetScript("OnEnter", function()
        GameTooltip:SetOwner(rowFrame, "ANCHOR_RIGHT")
        GameTooltip:AddLine(combinedEntry.name)
        if sharedEntry then
            GameTooltip:AddLine(SharedReasonText(sharedEntry), 1.0, 0.6, 0.15, true)
            GameTooltip:AddLine("added by " .. (sharedEntry.addedBy or "unknown") .. " on " .. (sharedEntry.addedAt or "unknown date"))
        end
        if combinedEntry.note then
            GameTooltip:AddLine("ignore note: " .. combinedEntry.note, 0.6, 0.8, 1.0, true)
        end
        GameTooltip:Show()
    end)
    rowFrame:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    local nameText = rowFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    nameText:SetPoint("LEFT", rowFrame, "LEFT", 4, 0)
    nameText:SetWidth(140)
    nameText:SetJustifyH("LEFT")
    nameText:SetWordWrap(false)
    nameText:SetText(combinedEntry.name)

    local tagText = rowFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    tagText:SetPoint("LEFT", rowFrame, "LEFT", 148, 0)
    tagText:SetWidth(56)
    tagText:SetJustifyH("LEFT")
    tagText:SetWordWrap(false)
    if combinedEntry.ignored and combinedEntry.shared then
        tagText:SetText("both")
        tagText:SetTextColor(1.0, 0.35, 0.35)
    elseif combinedEntry.ignored then
        tagText:SetText("ignored")
        tagText:SetTextColor(0.6, 0.8, 1.0)
    else
        tagText:SetText("shared")
        tagText:SetTextColor(1.0, 0.6, 0.15)
    end

    if sharedEntry then
        local reasonInput = CreateFrame("EditBox", nil, rowFrame, "InputBoxTemplate")
        reasonInput:SetSize(260, 18)
        reasonInput:SetPoint("LEFT", rowFrame, "LEFT", 208, 0)
        reasonInput:SetFontObject("GameFontHighlight")
        reasonInput:SetAutoFocus(false)
        reasonInput:SetText(sharedEntry.reason or "")
        reasonInput:SetScript("OnEnterPressed", function(self)
            sharedEntry.reason = self:GetText()
            self:ClearFocus()
        end)
        reasonInput:SetScript("OnEscapePressed", function(self)
            self:SetText(sharedEntry.reason or "")
            self:ClearFocus()
        end)
        reasonInput:SetScript("OnEditFocusLost", function(self)
            sharedEntry.reason = self:GetText()
        end)
    else
        local noteText = rowFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        noteText:SetPoint("LEFT", rowFrame, "LEFT", 208, 0)
        noteText:SetWidth(260)
        noteText:SetJustifyH("LEFT")
        noteText:SetWordWrap(false)
        if combinedEntry.note then
            noteText:SetText(combinedEntry.note)
            noteText:SetTextColor(0.8, 0.8, 0.8)
        end
    end

    local addedText = rowFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    addedText:SetPoint("LEFT", rowFrame, "LEFT", 472, 0)
    addedText:SetWidth(60)
    addedText:SetJustifyH("LEFT")
    addedText:SetWordWrap(false)
    if sharedEntry then
        addedText:SetText(sharedEntry.addedAt or "")
    end

    if sharedEntry then
        local removeButton = CreateFrame("Button", nil, rowFrame)
        removeButton:SetSize(18, 16)
        removeButton:SetPoint("RIGHT", rowFrame, "RIGHT", -4, 0)
        removeButton:SetScript("OnClick", function()
            SharedList.entries[combinedEntry.key] = nil
            ApplyIgnoreChats()
            RefreshWindow()
        end)
        local removeText = removeButton:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        removeText:SetPoint("CENTER")
        removeText:SetText("X")
        removeButton:SetFontString(removeText)
    end
end

local function AddStoredEntry(rawName, reason)
    if type(rawName) ~= "string" or rawName:match("^%s*$") then
        return nil
    end
    local trimmedName = rawName:match("^%s*(.-)%s*$")
    local displayName = CapitalizeName(trimmedName)
    SharedList.entries[LowerCaseName(trimmedName)] = {
        name = displayName,
        reason = reason or "",
        addedBy = PlayerName(),
        addedAt = CurrentDate(),
    }
    ApplyIgnoreChats()
    return displayName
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
        ChatMessage("Usage: /dng <name> <reason> - or /dng alone for the list window")
        return
    end
    local displayName = AddStoredEntry(targetName, reason)
    ChatMessage("DoNotGroup: " .. displayName .. " added to the shared do-not-group list", 1.0, 0.6, 0.15)
    if windowFrame and windowFrame:IsShown() then
        RefreshWindow()
    end
end

local function AdoptIgnores()
    local playerName = PlayerName()
    local ignoreEntries, ignoreDiagnostics = GetIgnoreEntries()
    local importedCount = 0
    for lowerName, ignoreEntry in pairs(ignoreEntries) do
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
    if importedCount > 0 then
        ChatMessage("DoNotGroup: imported " .. importedCount .. " ignore list entries; " .. ignoreDiagnostics, 1.0, 0.6, 0.15)
    else
        ChatMessage("DoNotGroup: imported 0 ignore list entries; " .. ignoreDiagnostics, 1.0, 0.3, 0.3)
    end
    ApplyIgnoreChats()
end

local function CreateWindow()
    windowFrame = CreateFrame("Frame", WINDOW_NAME, UIParent)
    windowFrame:SetSize(WINDOW_WIDTH, WINDOW_HEIGHT)
    windowFrame:SetPoint("CENTER")
    windowFrame:SetFrameStrata("DIALOG")
    windowFrame:SetToplevel(true)
    windowFrame:EnableMouse(true)
    windowFrame:SetMovable(true)
    windowFrame:SetClampedToScreen(true)
    windowFrame:RegisterForDrag("LeftButton")
    windowFrame:SetScript("OnDragStart", windowFrame.StartMoving)
    windowFrame:SetScript("OnDragStop", windowFrame.StopMovingOrSizing)
    windowFrame:Hide()
    table.insert(UISpecialFrames, WINDOW_NAME)

    local windowBackground = windowFrame:CreateTexture(nil, "BACKGROUND")
    windowBackground:SetAllPoints(windowFrame)
    windowBackground:SetColorTexture(0.03, 0.03, 0.03, 0.88)

    local titleStrip = windowFrame:CreateTexture(nil, "BACKGROUND")
    titleStrip:SetPoint("TOPLEFT", windowFrame, "TOPLEFT", 0, 0)
    titleStrip:SetPoint("TOPRIGHT", windowFrame, "TOPRIGHT", 0, 0)
    titleStrip:SetHeight(26)
    titleStrip:SetColorTexture(0.12, 0.12, 0.12, 0.95)

    local titleText = windowFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    titleText:SetPoint("LEFT", titleStrip, "LEFT", 10, 0)
    titleText:SetText(ADDON_NAME)

    local closeButton = CreateFrame("Button", nil, windowFrame, "UIPanelCloseButton")
    closeButton:SetPoint("TOPRIGHT", windowFrame, "TOPRIGHT", -2, -2)
    closeButton:SetScript("OnClick", function()
        windowFrame:Hide()
    end)

    statusText = windowFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    statusText:SetPoint("TOPLEFT", windowFrame, "TOPLEFT", 12, -32)
    statusText:SetJustifyH("LEFT")

    local filterLabel = windowFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    filterLabel:SetPoint("TOPRIGHT", windowFrame, "TOPRIGHT", -160, -34)
    filterLabel:SetText("Filter:")

    filterInput = CreateFrame("EditBox", nil, windowFrame, "InputBoxTemplate")
    filterInput:SetSize(120, 16)
    filterInput:SetPoint("TOPRIGHT", windowFrame, "TOPRIGHT", -34, -40)
    filterInput:SetFontObject("GameFontHighlightSmall")
    filterInput:SetAutoFocus(false)
    filterInput:SetScript("OnTextChanged", function()
        RefreshWindow()
    end)

    local nameHeaderButton = CreateFrame("Button", nil, windowFrame)
    nameHeaderButton:SetSize(140, 16)
    nameHeaderButton:SetPoint("TOPLEFT", windowFrame, "TOPLEFT", 12, -76)
    nameHeaderText = nameHeaderButton:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    nameHeaderText:SetPoint("LEFT", nameHeaderButton, "LEFT", 4, 0)
    nameHeaderButton:SetFontString(nameHeaderText)
    nameHeaderButton:SetScript("OnClick", function()
        if sortBy == "name" then
            sortAscending = not sortAscending
        else
            sortBy = "name"
            sortAscending = true
        end
        RefreshWindow()
    end)

    local tagHeaderText = windowFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    tagHeaderText:SetPoint("TOPLEFT", windowFrame, "TOPLEFT", 160, -76)
    tagHeaderText:SetText("Source")

    local reasonHeaderText = windowFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    reasonHeaderText:SetPoint("TOPLEFT", windowFrame, "TOPLEFT", 220, -76)
    reasonHeaderText:SetText("Reason")

    local addedHeaderButton = CreateFrame("Button", nil, windowFrame)
    addedHeaderButton:SetSize(60, 16)
    addedHeaderButton:SetPoint("TOPLEFT", windowFrame, "TOPLEFT", 484, -76)
    addedHeaderText = addedHeaderButton:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    addedHeaderText:SetPoint("LEFT", addedHeaderButton, "LEFT", 0, 0)
    addedHeaderButton:SetFontString(addedHeaderText)
    addedHeaderButton:SetScript("OnClick", function()
        if sortBy == "added" then
            sortAscending = not sortAscending
        else
            sortBy = "added"
            sortAscending = false
        end
        RefreshWindow()
    end)

    listScrollFrame = CreateFrame("ScrollFrame", nil, windowFrame, "UIPanelScrollFrameTemplate")
    listScrollFrame:SetPoint("TOPLEFT", windowFrame, "TOPLEFT", 12, -96)
    listScrollFrame:SetPoint("BOTTOMRIGHT", windowFrame, "BOTTOMRIGHT", -32, 62)
    scrollChild = CreateFrame("Frame", nil, listScrollFrame)
    scrollChild:SetWidth(ROW_WIDTH)
    scrollChild:SetHeight(1)
    listScrollFrame:SetScrollChild(scrollChild)

    addNameInput = CreateFrame("EditBox", nil, windowFrame, "InputBoxTemplate")
    addNameInput:SetSize(130, 18)
    addNameInput:SetPoint("BOTTOMLEFT", windowFrame, "BOTTOMLEFT", 54, 34)
    addNameInput:SetFontObject("GameFontHighlightSmall")
    addNameInput:SetAutoFocus(false)
    local addNameLabel = windowFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    addNameLabel:SetPoint("RIGHT", addNameInput, "LEFT", -6, 0)
    addNameLabel:SetText("Name:")

    addReasonInput = CreateFrame("EditBox", nil, windowFrame, "InputBoxTemplate")
    addReasonInput:SetSize(280, 18)
    addReasonInput:SetPoint("BOTTOMLEFT", windowFrame, "BOTTOMLEFT", 258, 34)
    addReasonInput:SetFontObject("GameFontHighlightSmall")
    addReasonInput:SetAutoFocus(false)
    local addReasonLabel = windowFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    addReasonLabel:SetPoint("RIGHT", addReasonInput, "LEFT", -6, 0)
    addReasonLabel:SetText("Reason:")

    local function AddFromInputs()
        local displayName = AddStoredEntry(addNameInput:GetText(), addReasonInput:GetText())
        if displayName then
            addNameInput:SetText("")
            addReasonInput:SetText("")
            RefreshWindow()
        end
    end

    local addButton = CreateFrame("Button", nil, windowFrame, "UIPanelButtonTemplate")
    addButton:SetSize(52, 22)
    addButton:SetPoint("BOTTOMRIGHT", windowFrame, "BOTTOMRIGHT", -12, 34)
    addButton:SetText("Add")
    addButton:SetScript("OnClick", AddFromInputs)
    addNameInput:SetScript("OnEnterPressed", function()
        addReasonInput:SetFocus()
    end)
    addReasonInput:SetScript("OnEnterPressed", AddFromInputs)

    local adoptButton = CreateFrame("Button", nil, windowFrame, "UIPanelButtonTemplate")
    adoptButton:SetSize(110, 22)
    adoptButton:SetPoint("BOTTOMLEFT", windowFrame, "BOTTOMLEFT", 12, 6)
    adoptButton:SetText("Adopt ignores")
    adoptButton:SetScript("OnClick", function()
        AdoptIgnores()
        RefreshWindow()
    end)

    autoDeclineCheck = CreateFrame("CheckButton", nil, windowFrame, "UICheckButtonTemplate")
    autoDeclineCheck:SetPoint("BOTTOMLEFT", windowFrame, "BOTTOMLEFT", 150, 6)
    autoDeclineCheck:SetHitRectInsets(0, -80, 0, 0)
    local autoDeclineLabel = windowFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    autoDeclineLabel:SetPoint("LEFT", autoDeclineCheck, "RIGHT", 2, 0)
    autoDeclineLabel:SetText("Auto-decline")
    autoDeclineCheck:SetScript("OnClick", function(self)
        Settings.autoDecline = self:GetChecked() and true or false
    end)

    ignoreChatsCheck = CreateFrame("CheckButton", nil, windowFrame, "UICheckButtonTemplate")
    ignoreChatsCheck:SetPoint("LEFT", autoDeclineLabel, "RIGHT", 40, 0)
    ignoreChatsCheck:SetHitRectInsets(0, -80, 0, 0)
    local ignoreChatsLabel = windowFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ignoreChatsLabel:SetPoint("LEFT", ignoreChatsCheck, "RIGHT", 2, 0)
    ignoreChatsLabel:SetText("Ignore chats")
    ignoreChatsCheck:SetScript("OnClick", function(self)
        Settings.ignoreChats = self:GetChecked() and true or false
        ApplyIgnoreChats()
    end)
end

RefreshWindow = function()
    if not windowFrame or not windowFrame:IsShown() then
        return
    end
    ReleaseRowFrames()
    local combinedEntries = BuildCombinedEntries()
    local totalEntries = 0
    local sharedOnlyCount = 0
    local ignoredOnlyCount = 0
    local bothCount = 0
    for _, combinedEntry in pairs(combinedEntries) do
        totalEntries = totalEntries + 1
        if combinedEntry.ignored and combinedEntry.shared then
            bothCount = bothCount + 1
        elseif combinedEntry.ignored then
            ignoredOnlyCount = ignoredOnlyCount + 1
        else
            sharedOnlyCount = sharedOnlyCount + 1
        end
    end
    statusText:SetText(totalEntries .. " blocked players (shared " .. sharedOnlyCount .. ", ignored " .. ignoredOnlyCount .. ", both " .. bothCount .. ")")

    local filterText = LowerCaseName(filterInput:GetText() or "")
    local displayEntries = {}
    for _, combinedEntry in pairs(combinedEntries) do
        if EntryMatchesFilter(combinedEntry, filterText) then
            displayEntries[#displayEntries + 1] = combinedEntry
        end
    end
    table.sort(displayEntries, CompareEntries)
    nameHeaderText:SetText("Name" .. (sortBy == "name" and (sortAscending and " ^" or " v") or ""))
    addedHeaderText:SetText("Added" .. (sortBy == "added" and (sortAscending and " ^" or " v") or ""))
    for rowIndex, combinedEntry in ipairs(displayEntries) do
        BuildRow(combinedEntry, rowIndex)
    end
    scrollChild:SetHeight(math.max(#displayEntries * ROW_HEIGHT, 1))
    listScrollFrame:UpdateScrollChildRect()
    autoDeclineCheck:SetChecked(Settings.autoDecline)
    ignoreChatsCheck:SetChecked(Settings.ignoreChats)
end

local function ToggleWindow()
    if not windowFrame then
        CreateWindow()
    end
    if windowFrame:IsShown() then
        windowFrame:Hide()
    else
        windowFrame:Show()
        RefreshWindow()
    end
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
    local declineSource = "character ignore list"
    if sharedEntry then
        declineSource = "shared do-not-group list"
    end
    ChatMessage("DoNotGroup: declined group invite from " .. inviterName .. " (" .. declineSource .. ")", 1.0, 0.3, 0.3)
end

local announcedGroupMembers = {}

local function ReadableGroupMemberName(unit)
    local ok, unitName = pcall(UnitName, unit)
    if not ok or type(unitName) ~= "string" or unitName == "" then
        return nil
    end
    if issecretvalue and issecretvalue(unitName) then
        return nil
    end
    return unitName
end

local function GroupAnnouncementText(combinedEntry)
    local reason = (combinedEntry.sharedEntry and combinedEntry.sharedEntry.reason) or ""
    if reason == "" and not combinedEntry.shared and combinedEntry.ignored then
        reason = "ignored"
    end
    if reason == "" then
        return "DoNotGroup: " .. combinedEntry.name .. " is in your group"
    end
    return "DoNotGroup: " .. combinedEntry.name .. " is in your group (" .. reason .. ")"
end

local function AnnounceListedGroupMember(unit, combinedEntries, currentListed)
    if UnitIsUnit and UnitIsUnit(unit, "player") then
        return
    end
    local unitName = ReadableGroupMemberName(unit)
    local lowerName = unitName and LowerCaseName(unitName)
    if not lowerName or lowerName == LowerCaseName(PlayerName()) or not combinedEntries[lowerName] then
        return
    end
    if not currentListed[lowerName] then
        if not announcedGroupMembers[lowerName] then
            ChatMessage(GroupAnnouncementText(combinedEntries[lowerName]), 1.0, 0.6, 0.15)
        end
        currentListed[lowerName] = true
    end
end

local function AnnounceListedGroupMembers()
    local ok, memberCount = pcall(function()
        return GetNumGroupMembers and GetNumGroupMembers()
    end)
    if not ok or type(memberCount) ~= "number" or memberCount <= 0 then
        announcedGroupMembers = {}
        return
    end
    local raidOk, inRaid = pcall(IsInRaid)
    local unitPrefix = raidOk and inRaid == true and "raid" or "party"
    local lastUnitIndex = (raidOk and inRaid == true) and memberCount or memberCount - 1
    local combinedEntries = BuildCombinedEntries()
    local listedMembers = {}
    for unitIndex = 1, lastUnitIndex do
        AnnounceListedGroupMember(unitPrefix .. unitIndex, combinedEntries, listedMembers)
    end
    announcedGroupMembers = listedMembers
end

local HIDDEN_CHAT_EVENTS = { "CHAT_MSG_CHANNEL", "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_EMOTE", "CHAT_MSG_TEXT_EMOTE", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID_WARNING", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER", "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER", "CHAT_MSG_WHISPER", "CHAT_MSG_AFK", "CHAT_MSG_DND" }
local listedChatNames
local ownChatName
local chatFilterRegistered = false

local function RebuildListedChatNames()
    pcall(function()
        if not Settings or Settings.ignoreChats ~= true then
            listedChatNames = nil
            return
        end
        ownChatName = LowerCaseName(PlayerName())
        local rebuiltChatNames = {}
        for lowerName in pairs(BuildCombinedEntries()) do
            rebuiltChatNames[lowerName] = true
        end
        listedChatNames = rebuiltChatNames
    end)
end

local function HideListedChat(chatFrame, eventName, message, sender, ...)
    if not listedChatNames then
        return false
    end
    if type(sender) ~= "string" then
        return false
    end
    local plainName = sender:match("^[^%-]*")
    local lowerName = LowerCaseName(plainName)
    return lowerName ~= ownChatName and listedChatNames[lowerName] == true
end

ApplyIgnoreChats = function()
    if Settings and Settings.ignoreChats == true and ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter then
        RebuildListedChatNames()
        if not chatFilterRegistered then
            for _, eventName in ipairs(HIDDEN_CHAT_EVENTS) do
                ChatFrameUtil.AddMessageEventFilter(eventName, HideListedChat)
            end
            chatFilterRegistered = true
        end
        return
    end
    if chatFilterRegistered and ChatFrameUtil and ChatFrameUtil.RemoveMessageEventFilter then
        for _, eventName in ipairs(HIDDEN_CHAT_EVENTS) do
            ChatFrameUtil.RemoveMessageEventFilter(eventName, HideListedChat)
        end
        chatFilterRegistered = false
    end
    listedChatNames = nil
end

local function HandleSlash(message)
    local commandArguments = message or ""
    if commandArguments:match("^%s*$") then
        ToggleWindow()
        return
    end
    AddEntry(commandArguments)
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PARTY_INVITE_REQUEST")
eventFrame:RegisterEvent("FRIENDLIST_UPDATE")
eventFrame:RegisterEvent("GROUP_ROSTER_UPDATE")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:SetScript("OnEvent", function(self, eventName, ...)
    if eventName == "ADDON_LOADED" then
        local loadedAddOnName = ...
        if loadedAddOnName == ADDON_NAME then
            DoNotGroupShared = DoNotGroupShared or {}
            DoNotGroupShared.entries = DoNotGroupShared.entries or {}
            DoNotGroupShared.settings = DoNotGroupShared.settings or {}
            DoNotGroupShared.settings.autoDecline = DoNotGroupShared.settings.autoDecline == true
            DoNotGroupShared.settings.ignoreChats = DoNotGroupShared.settings.ignoreChats == true
            DoNotGroupShared.settings.declineWhisper = nil
            SharedList = DoNotGroupShared
            Settings = DoNotGroupShared.settings
            ApplyIgnoreChats()
        end
    elseif eventName == "PARTY_INVITE_REQUEST" then
        HandleGroupInvite(...)
    elseif eventName == "FRIENDLIST_UPDATE" then
        if windowFrame and windowFrame:IsShown() then
            RefreshWindow()
        end
        ApplyIgnoreChats()
    elseif eventName == "GROUP_ROSTER_UPDATE" or eventName == "PLAYER_ENTERING_WORLD" then
        pcall(AnnounceListedGroupMembers)
    end
end)

SLASH_DONOTGROUP1 = "/dng"
SLASH_DONOTGROUP2 = "/donotgroup"
SlashCmdList["DONOTGROUP"] = HandleSlash
