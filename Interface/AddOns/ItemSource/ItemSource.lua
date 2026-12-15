local addonName = ...;

local MSG_PREFIX = "|cff9fd55fItemSource|r:";
local ENTRY_LABEL = "Open Quest";
local BAG_INDICES = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14 };

local DEFAULTS = {
	openDetailsPage = false,
	modifier = "ALT",
	gamepadMenuEntry = true,
};

local db;
local slotQuests = {};
local slotItems = {};
local itemQuestByID = {};
local rebuildScheduled = false;
local rebuildNeededAfterCombat = false;
local pendingEntry;

local function UsableNumber(value)
	if type(value) ~= "number" then
		return nil;
	end
	if issecretvalue and issecretvalue(value) then
		return nil;
	end
	if value <= 0 then
		return nil;
	end
	return value;
end

local function UsableString(value)
	if type(value) ~= "string" then
		return nil;
	end
	if issecretvalue and issecretvalue(value) then
		return nil;
	end
	return value;
end

local function GetItemIDFromLink(link)
	local usableLink = UsableString(link);
	if not usableLink then
		return nil;
	end
	return tonumber(string.match(usableLink, "item:(%d+)"));
end

local function SlotKey(bagID, slot)
	return bagID * 100 + slot;
end

local function IsQuestInLog(questID)
	if not (C_QuestLog and C_QuestLog.GetLogIndexForQuestID) then
		return false;
	end
	return (UsableNumber(C_QuestLog.GetLogIndexForQuestID(questID)) ~= nil);
end

local function BuildLogMaps(specialQuestByItemID, objectiveTexts)
	if not (C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetQuestIDForLogIndex) then
		return;
	end

	local numEntries = UsableNumber(C_QuestLog.GetNumQuestLogEntries());
	if not numEntries then
		return;
	end

	for logIndex = 1, numEntries do
		local questID = UsableNumber(C_QuestLog.GetQuestIDForLogIndex(logIndex));
		if questID then
			if type(GetQuestLogSpecialItemInfo) == "function" then
				local ok, itemString, extraA, extraB = pcall(GetQuestLogSpecialItemInfo, logIndex);
				if ok then
					for candidate = 1, 3 do
						local itemID = GetItemIDFromLink(select(candidate, itemString, extraA, extraB));
						if itemID then
							specialQuestByItemID[itemID] = questID;
							break;
						end
					end
				end
			end

			if C_QuestLog.GetQuestObjectives then
				local objectivesOk, objectives = pcall(C_QuestLog.GetQuestObjectives, questID);
				if objectivesOk and type(objectives) == "table" then
					local texts = {};
					for objectiveIndex = 1, #objectives do
						local objective = objectives[objectiveIndex];
						local text = UsableString(objective and objective.text);
						if text then
							texts[#texts + 1] = string.lower(text);
						end
					end
					if #texts > 0 then
						objectiveTexts[questID] = texts;
					end
				end
			end
		end
	end
end

local function RebuildSlotQuests()
	local specialQuestByItemID = {};
	local objectiveTexts = {};
	BuildLogMaps(specialQuestByItemID, objectiveTexts);

	local resolved = {};
	local resolvedItems = {};

	for bagIndex = 1, #BAG_INDICES do
		local bagID = BAG_INDICES[bagIndex];
		local numSlots = UsableNumber(C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerNumSlots(bagID));
		for slot = 1, (numSlots or 0) do
			local key = SlotKey(bagID, slot);
			local questID;

			if C_Container.GetContainerItemQuestInfo then
				local ok, questInfo = pcall(C_Container.GetContainerItemQuestInfo, bagID, slot);
				if ok and type(questInfo) == "table" then
					questID = UsableNumber(questInfo.questID);
				end
			end

			local itemID;
			if C_Container.GetContainerItemLink then
				local linkOk, itemLink = pcall(C_Container.GetContainerItemLink, bagID, slot);
				if linkOk then
					itemID = GetItemIDFromLink(itemLink);
				end
			end

			if not questID and itemID then
				questID = specialQuestByItemID[itemID];
			end

			if not questID and itemID then
				local name;
				if C_Item and C_Item.GetItemInfo then
					local nameOk, itemName = pcall(C_Item.GetItemInfo, "item:" .. itemID);
					if nameOk then
						name = UsableString(itemName);
					end
				end
				if name then
					local lowerName = string.lower(name);
					for candidateQuestID, texts in pairs(objectiveTexts) do
						for textIndex = 1, #texts do
							if string.find(texts[textIndex], lowerName, 1, true) then
								questID = candidateQuestID;
								break;
							end
						end
						if questID then
							break;
						end
					end
				end
			end

			if not questID and itemID then
				local knownQuestID = itemQuestByID[itemID];
				if knownQuestID and IsQuestInLog and IsQuestInLog(knownQuestID) then
					questID = knownQuestID;
				end
			end

			if questID and itemID then
				itemQuestByID[itemID] = questID;
			end

			resolved[key] = questID or false;
			resolvedItems[key] = itemID;
		end
	end

	slotQuests = resolved;
	slotItems = resolvedItems;
end

local function ScheduleRebuild()
	if InCombatLockdown and InCombatLockdown() then
		rebuildNeededAfterCombat = true;
		return;
	end
	if rebuildScheduled then
		return;
	end
	rebuildScheduled = true;
	C_Timer.After(0.25, function()
		rebuildScheduled = false;
		if InCombatLockdown and InCombatLockdown() then
			rebuildNeededAfterCombat = true;
			return;
		end
		local ok, err = pcall(RebuildSlotQuests);
		if not ok then
			print(MSG_PREFIX, "Quest item scan failed:", tostring(err));
		end
	end);
end

local function OpenQuestJournalToQuest(questID)
	if C_QuestLog and C_QuestLog.SetSelectedQuest then
		C_QuestLog.SetSelectedQuest(questID);
	end

	if db and db.openDetailsPage and QuestMapFrame_OpenToQuestDetails then
		QuestMapFrame_OpenToQuestDetails(questID);
		return;
	end

	local uiMapID;
	if GetQuestUiMapID then
		local ok, mapID = pcall(GetQuestUiMapID, questID);
		if ok then
			uiMapID = UsableNumber(mapID);
		end
	end
	if not uiMapID and C_Map and C_Map.GetBestMapForUnit then
		local ok, mapID = pcall(C_Map.GetBestMapForUnit, "player");
		if ok then
			uiMapID = UsableNumber(mapID);
		end
	end
	if uiMapID and C_Map and C_Map.OpenWorldMap then
		C_Map.OpenWorldMap(uiMapID);
	end
end

local function OpenQuestOffer(bagID, slot)
	if MerchantFrame and MerchantFrame:IsShown() then
		print(MSG_PREFIX, "Close the merchant window before opening a quest offer.");
		return;
	end
	local stillThere = C_Container and C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(bagID, slot);
	if not stillThere then
		return;
	end
	if C_Container and C_Container.UseContainerItem then
		C_Container.UseContainerItem(bagID, slot);
	end
end

local function RunOpen(entry)
	local ok, err = pcall(function()
		if IsQuestInLog(entry.questID) then
			OpenQuestJournalToQuest(entry.questID);
		elseif entry.bagID and entry.slot then
			OpenQuestOffer(entry.bagID, entry.slot);
		end
	end);
	if not ok then
		print(MSG_PREFIX, "Opening the quest failed:", tostring(err));
	end
end

local function OpenQuest(entry)
	if InCombatLockdown and InCombatLockdown() then
		pendingEntry = entry;
		local title;
		if C_QuestLog and C_QuestLog.GetTitleForQuestID then
			local ok, questTitle = pcall(C_QuestLog.GetTitleForQuestID, entry.questID);
			if ok then
				title = UsableString(questTitle);
			end
		end
		print(MSG_PREFIX, "In combat - opening", title and ("\"" .. title .. "\"") or "the quest", "when you leave combat.");
	else
		C_Timer.After(0, function()
			RunOpen(entry);
		end);
	end
end

local gamepadEntryAdded = false;

local function GetBagAndSlotFromButton(button)
	if type(button) ~= "table" then
		return nil, nil;
	end
	if type(button.GetBagID) ~= "function" or type(button.GetID) ~= "function" then
		return nil, nil;
	end

	local okBag, bagID = pcall(button.GetBagID, button);
	local okSlot, slot = pcall(button.GetID, button);
	if not (okBag and okSlot) or not (bagID and slot) then
		return nil, nil;
	end
	return bagID, slot;
end

local function FindMoreActionsBinding()
	local ok, binding = pcall(function()
		local bagsFrame = _G.ContainerFrameCombinedBags;
		if type(bagsFrame) ~= "table" then
			return nil;
		end
		local footer = bagsFrame.gamepadFooter;
		if type(footer) ~= "table" or type(footer.promptedBindings) ~= "table" then
			return nil;
		end
		for index = 1, #footer.promptedBindings do
			local candidate = footer.promptedBindings[index];
			if type(candidate) == "table" and type(candidate.footerBinding) == "table"
				and type(candidate.footerBinding.moreActionsMenuEntries) == "table"
				and #candidate.footerBinding.moreActionsMenuEntries > 0 then
				return candidate;
			end
		end
		return nil;
	end);
	if ok then
		return binding;
	end
	return nil;
end

local function HasGamepadEntry(binding)
	local entries = binding.footerBinding.moreActionsMenuEntries;
	for index = 1, #entries do
		local entry = entries[index];
		if type(entry) == "table" and entry.label == ENTRY_LABEL then
			return true;
		end
	end
	return false;
end

local function AddGamepadEntry(binding)
	table.insert(binding.footerBinding.moreActionsMenuEntries, {
		label = ENTRY_LABEL,
		func = function(button)
			local bagID, slot = GetBagAndSlotFromButton(button);
			if not bagID then
				return;
			end
			local questID = slotQuests[SlotKey(bagID, slot)];
			if not questID then
				return;
			end
			OpenQuest({ questID = questID, bagID = bagID, slot = slot });
		end,
		condition = function(button)
			if not db or not db.gamepadMenuEntry then
				return false;
			end
			local bagID, slot = GetBagAndSlotFromButton(button);
			if not bagID then
				return false;
			end
			local questID = slotQuests[SlotKey(bagID, slot)];
			return questID ~= nil and questID ~= false;
		end,
	});
	gamepadEntryAdded = true;
end

local function TryAddGamepadEntry()
	if gamepadEntryAdded or not db or not db.gamepadMenuEntry then
		return;
	end
	pcall(function()
		local binding = FindMoreActionsBinding();
		if not binding then
			return;
		end
		if HasGamepadEntry(binding) then
			gamepadEntryAdded = true;
			return;
		end
		AddGamepadEntry(binding);
	end);
end

if hooksecurefunc and type(PromptedBindingFooterMixin) == "table" and type(PromptedBindingFooterMixin.AddPromptedBinding) == "function" then
	pcall(hooksecurefunc, PromptedBindingFooterMixin, "AddPromptedBinding", function()
		TryAddGamepadEntry();
	end);
end

local function RemoveGamepadEntry()
	pcall(function()
		local binding = FindMoreActionsBinding();
		if not binding then
			return;
		end
		local entries = binding.footerBinding.moreActionsMenuEntries;
		for index = #entries, 1, -1 do
			local entry = entries[index];
			if type(entry) == "table" and entry.label == ENTRY_LABEL then
				table.remove(entries, index);
			end
		end
	end);
end

local function EnsureGamepadEntry()
	pcall(function()
		local binding = FindMoreActionsBinding();
		if binding and not HasGamepadEntry(binding) then
			AddGamepadEntry(binding);
		end
	end);
end

local MODIFIED_CLICK_ACTIONS = { "CHATLINK", "DRESSUP", "EXPANDITEM", "SPLITSTACK" };

local function TriggerModifierHeld()
	local modifier = db and db.modifier;
	if modifier == "ALT" then
		return IsAltKeyDown();
	elseif modifier == "CTRL" then
		return IsControlKeyDown();
	elseif modifier == "SHIFT" then
		return IsShiftKeyDown();
	end
	return false;
end

local function AnotherModifiedClickHandled()
	for _, action in ipairs(MODIFIED_CLICK_ACTIONS) do
		if IsModifiedClick(action) then
			return true;
		end
	end
	return false;
end

local function OnHandleModifiedItemClick(itemLink, itemLocation)
	if not db or db.modifier == "OFF" then
		return;
	end
	if not (itemLocation and itemLocation.IsBagAndSlot and itemLocation:IsBagAndSlot()) then
		return;
	end
	if not TriggerModifierHeld() or AnotherModifiedClickHandled() then
		return;
	end

	local bagID, slot = itemLocation:GetBagAndSlot();
	local questID = slotQuests[SlotKey(bagID, slot)];
	if not questID then
		return;
	end

	local entry = { questID = questID, bagID = bagID, slot = slot };
	if InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled() then
		OpenQuest(entry);
		return;
	end

	local itemName;
	if C_Item and C_Item.GetItemInfo then
		local ok, name = pcall(C_Item.GetItemInfo, itemLink);
		if ok then
			itemName = UsableString(name);
		end
	end
	if not (MenuUtil and MenuUtil.CreateContextMenu) then
		OpenQuest(entry);
		return;
	end

	MenuUtil.CreateContextMenu(UIParent, function(_, rootDescription)
		if itemName then
			rootDescription:CreateTitle(itemName);
		end
		rootDescription:CreateButton(ENTRY_LABEL, function()
			OpenQuest(entry);
		end);
	end);
end

if hooksecurefunc then
	hooksecurefunc("HandleModifiedItemClick", OnHandleModifiedItemClick);
end

local eventFrame = CreateFrame("Frame");
eventFrame:RegisterEvent("ADDON_LOADED");
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD");
eventFrame:RegisterEvent("BAG_UPDATE_DELAYED");
eventFrame:RegisterEvent("QUEST_LOG_UPDATE");
eventFrame:RegisterEvent("GET_ITEM_INFO_RECEIVED");
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED");
eventFrame:SetScript("OnEvent", function(self, event, arg1)
	if event == "ADDON_LOADED" then
		if arg1 == addonName then
			if type(ItemSourceDB) ~= "table" then
				ItemSourceDB = {};
			end
			for key, value in pairs(DEFAULTS) do
				if ItemSourceDB[key] == nil then
					ItemSourceDB[key] = value;
				end
			end
			db = ItemSourceDB;
			ScheduleRebuild();
			pcall(TryAddGamepadEntry);
		end
	elseif event == "PLAYER_REGEN_ENABLED" then
		if pendingEntry then
			local entry = pendingEntry;
			pendingEntry = nil;
			RunOpen(entry);
		end
		if rebuildNeededAfterCombat then
			rebuildNeededAfterCombat = false;
			ScheduleRebuild();
		end
	elseif event == "PLAYER_ENTERING_WORLD" or event == "BAG_UPDATE_DELAYED" or event == "QUEST_LOG_UPDATE" or event == "GET_ITEM_INFO_RECEIVED" then
		if db then
			ScheduleRebuild();
			if event == "PLAYER_ENTERING_WORLD" or event == "BAG_UPDATE_DELAYED" then
				pcall(TryAddGamepadEntry);
			end
		end
	end
end);

SLASH_ITEMSOURCE1 = "/itemsource";
SlashCmdList.ITEMSOURCE = function(msg)
	msg = string.lower(msg or "");
	local cmd, rest = string.match(msg, "^(%S*)%s*(.*)$");

	if not db then
		print(MSG_PREFIX, "Not loaded yet.");
		return;
	end

	if cmd == "details" then
		db.openDetailsPage = not db.openDetailsPage;
		print(MSG_PREFIX, "Open the quest details page:", db.openDetailsPage and "ON" or "OFF");
		if db.openDetailsPage then
			print(MSG_PREFIX, "Note: with the details page open, quest pin refreshes on the map can be blocked in combat (\"Interface action failed because of an AddOn\").");
		end
	elseif cmd == "modifier" then
		local value = string.upper(rest or "");
		if value == "ALT" or value == "CTRL" or value == "SHIFT" then
			db.modifier = value;
			print(MSG_PREFIX, "Keyboard trigger set to", value .. "+Right Click.");
		elseif value == "OFF" then
			db.modifier = "OFF";
			print(MSG_PREFIX, "Keyboard trigger disabled.");
		else
			print(MSG_PREFIX, "Usage: /itemsource modifier <alt|ctrl|shift|off>");
		end
	elseif cmd == "gamemenu" then
		db.gamepadMenuEntry = not db.gamepadMenuEntry;
		print(MSG_PREFIX, "\"Open Quest\" in the gamepad Y menu:", db.gamepadMenuEntry and "ON" or "OFF");
		if db.gamepadMenuEntry then
			EnsureGamepadEntry();
		else
			RemoveGamepadEntry();
		end
	else
		local trigger = db.modifier == "OFF" and "no keyboard trigger" or (db.modifier .. "+Right Click");
		local detailsState = db.openDetailsPage and "ON" or "OFF";
		print(MSG_PREFIX, "\"Open Quest\" appears on quest items in your bags:");
		print(MSG_PREFIX, "- Gamepad: focus the item, press Y (More Actions).");
		print(MSG_PREFIX, "- Keyboard + mouse:", trigger, "on the item; with the gamepad UI on it opens the quest directly.");
		print(MSG_PREFIX, "It selects the quest and opens the quest journal on its zone; quests not in the log open their offer.");
		print(MSG_PREFIX, "In combat the open is queued until you leave combat.");
		print(MSG_PREFIX, "/itemsource details  - toggle opening the quest's details page (currently " .. detailsState .. ")");
		print(MSG_PREFIX, "/itemsource modifier <alt|ctrl|shift|off>  - choose the keyboard trigger (currently " .. db.modifier .. ")");
		print(MSG_PREFIX, "/itemsource gamemenu  - toggle the Y menu entry (currently " .. (db.gamepadMenuEntry and "ON" or "OFF") .. ")");
	end
end
