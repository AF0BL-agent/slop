local PlayerBagIDs = { 0, 1, 2, 3, 4 }

local function EachBagSlot(bagID, slotIndex, callback)
    local itemReadable, itemInfo = pcall(C_Container.GetContainerItemInfo, bagID, slotIndex)
    if itemReadable and type(itemInfo) == "table" and itemInfo.itemID then
        callback(bagID, slotIndex, itemInfo.itemID)
    end
end

local function EachBagRange(bagID, callback)
    local slotsReadable, slotCount = pcall(C_Container.GetContainerNumSlots, bagID)
    if slotsReadable and slotCount then
        for slotIndex = 1, slotCount do
            EachBagSlot(bagID, slotIndex, callback)
        end
    end
end

local function EachBagItem(callback)
    for bagIndex = 1, #PlayerBagIDs do
        EachBagRange(PlayerBagIDs[bagIndex], callback)
    end
end

local function FindBagItems(predicate)
    local itemIDs = {}
    EachBagItem(function(bagID, slot, itemID)
        if predicate(bagID, slot, itemID) then
            table.insert(itemIDs, itemID)
        end
    end)
    return itemIDs
end
