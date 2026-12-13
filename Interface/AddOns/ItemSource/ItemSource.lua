local addonName = ...;

local MSG_PREFIX = "|cff9fd55fItemSource|r:";
local ENTRY_LABEL = "Open Quest";

local DEFAULTS = {
	openDetailsPage = false,
	modifier = "ALT",
};

local db;

local function GetItemIDFromLink(link)
	if type(link) ~= "string" then
		return nil;
	end
	return tonumber(string.match(link, "item:(%d+)"));
end

local function ResolveQuestIDForSlot(bagID, slot)
	if not (bagID and slot) then
		return nil;
	end

	if not (C_Container and C_Container.GetContainerItemQuestInfo) then
		return nil;
	end

	local questInfo = C_Container.GetContainerItemQuestInfo(bagID, slot);
	if questInfo and questInfo.questID and questInfo.questID > 0 then
		return questInfo.questID;
	end

	local itemID;
	if C_Container.GetContainerItemLink then
		itemID = GetItemIDFromLink(C_Container.GetContainerItemLink(bagID, slot));
	end
	if not itemID then
		return nil;
	end

	if not (C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetQuestIDForLogIndex) then
		return nil;
	end
	if type(GetQuestLogSpecialItemInfo) ~= "function" then
		return nil;
	end

	local numEntries = C_QuestLog.GetNumQuestLogEntries();
	for logIndex = 1, (numEntries or 0) do
		local questID = C_QuestLog.GetQuestIDForLogIndex(logIndex);
		if questID then
			local itemString = GetQuestLogSpecialItemInfo(logIndex);
			if type(itemString) == "string" and GetItemIDFromLink(itemString) == itemID then
				return questID;
			end
		end
	end

	return nil;
end

local function IsQuestInLog(questID)
	if not (C_QuestLog and C_QuestLog.GetLogIndexForQuestID) then
		return false;
	end
	return (C_QuestLog.GetLogIndexForQuestID(questID) ~= nil);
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
		uiMapID = GetQuestUiMapID(questID);
	end
	if (not uiMapID or uiMapID == 0) and C_Map and C_Map.GetBestMapForUnit then
		uiMapID = C_Map.GetBestMapForUnit("player");
	end
	if uiMapID and uiMapID ~= 0 and C_Map and C_Map.OpenWorldMap then
		C_Map.OpenWorldMap(uiMapID);
	end
end

local function OpenQuestOffer(bagID, slot)
	if MerchantFrame and MerchantFrame:IsShown() then
		print(MSG_PREFIX, "Close the merchant window before opening a quest offer.");
		return;
	end
	if C_Container and C_Container.UseContainerItem then
		C_Container.UseContainerItem(bagID, slot);
	end
end

local function OpenQuest(questID, bagID, slot)
	if not questID then
		return;
	end
	if IsQuestInLog(questID) then
		OpenQuestJournalToQuest(questID);
	elseif bagID and slot then
		OpenQuestOffer(bagID, slot);
	end
end

local function GetBagAndSlotFromOwner(ownerRegion)
	if type(ownerRegion) ~= "table" then
		return nil;
	end
	if type(ownerRegion.GetBagID) ~= "function" or type(ownerRegion.GetID) ~= "function" then
		return nil;
	end

	local okBag, bagID = pcall(ownerRegion.GetBagID, ownerRegion);
	local okSlot, slot = pcall(ownerRegion.GetID, ownerRegion);
	if not (okBag and okSlot) or not (bagID and slot) then
		return nil;
	end
	return bagID, slot;
end

local function OnMoreActionsMenu(ownerRegion, rootDescription)
	if not db then
		return;
	end

	local bagID, slot = GetBagAndSlotFromOwner(ownerRegion);
	if not bagID then
		return;
	end

	local questID = ResolveQuestIDForSlot(bagID, slot);
	if not questID then
		return;
	end

	rootDescription:CreateButton(ENTRY_LABEL, function()
		OpenQuest(questID, bagID, slot);
	end);
end

if Menu and Menu.ModifyMenu then
	Menu.ModifyMenu("MORE_CONTEXT_ACTIONS", OnMoreActionsMenu);
else
	print(MSG_PREFIX, "Blizzard_Menu is missing; the gamepad Y entry is unavailable.");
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
	local questID = ResolveQuestIDForSlot(bagID, slot);
	if not questID then
		return;
	end

	local itemName;
	if C_Item and C_Item.GetItemInfo then
		itemName = C_Item.GetItemInfo(itemLink);
	end
	if not (MenuUtil and MenuUtil.CreateContextMenu) then
		OpenQuest(questID, bagID, slot);
		return;
	end

	MenuUtil.CreateContextMenu(UIParent, function(_, rootDescription)
		if type(itemName) == "string" then
			rootDescription:CreateTitle(itemName);
		end
		rootDescription:CreateButton(ENTRY_LABEL, function()
			OpenQuest(questID, bagID, slot);
		end);
	end);
end

if hooksecurefunc then
	hooksecurefunc("HandleModifiedItemClick", OnHandleModifiedItemClick);
end

local eventFrame = CreateFrame("Frame");
eventFrame:RegisterEvent("ADDON_LOADED");
eventFrame:SetScript("OnEvent", function(self, event, loadedName)
	if event == "ADDON_LOADED" and loadedName == addonName then
		if type(ItemSourceDB) ~= "table" then
			ItemSourceDB = {};
		end
		for key, value in pairs(DEFAULTS) do
			if ItemSourceDB[key] == nil then
				ItemSourceDB[key] = value;
			end
		end
		db = ItemSourceDB;
		self:UnregisterEvent("ADDON_LOADED");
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
			print(MSG_PREFIX, "Keyboard trigger disabled. The gamepad Y menu stays available.");
		else
			print(MSG_PREFIX, "Usage: /itemsource modifier <alt|ctrl|shift|off>");
		end
	else
		local trigger = db.modifier == "OFF" and "no keyboard trigger" or (db.modifier .. "+Right Click");
		local detailsState = db.openDetailsPage and "ON" or "OFF";
		print(MSG_PREFIX, "\"Open Quest\" appears on quest items in your bags:");
		print(MSG_PREFIX, "- Gamepad: focus the item, press Y (More Actions).");
		print(MSG_PREFIX, "- Keyboard + mouse:", trigger, "on the item.");
		print(MSG_PREFIX, "It selects the quest and opens the quest journal on its zone; quests not in the log open their offer.");
		print(MSG_PREFIX, "/itemsource details  - toggle opening the quest's details page (currently " .. detailsState .. ")");
		print(MSG_PREFIX, "/itemsource modifier <alt|ctrl|shift|off>  - choose the keyboard trigger (currently " .. db.modifier .. ")");
	end
end
