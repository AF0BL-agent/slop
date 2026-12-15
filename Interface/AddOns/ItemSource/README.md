# ItemSource

World of Warcraft: **Forever** addon (Interface 16001). Adds an **"Open Quest"** entry to quest
items in your bags. Selecting it opens the quest journal at that quest.

## How you reach the entry

| Input | Where the entry appears |
|---|---|
| Gamepad (Gamepad UI enabled) | With the controller UI active, focus the item and press **Y** (*More Actions*): **Open Quest** appears as the popup's last entry, only on quest items. **Alt + right-click** the item (a keyboard and mouse is needed) still opens the quest directly, no popup. |
| Keyboard + mouse | Hold **Alt** and **right-click** a bag item — a small menu with the item's name and "Open Quest" opens at the cursor. With the **gamepad UI enabled** there is no popup (the gamepad UI anchors popups to the focused region, so a cursor-anchored menu lands off-screen): the quest opens directly.

Why Alt+Right-click and not a plain right-click: in Forever's default bags an unmodified
right-click *uses, equips or sells* the item and the client has no per-item context menu to
extend (verified in the Forever client UI source, `Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua`).
The modifier click is the taint-safe integration point (`HandleModifiedItemClick`, which only
fires for modified clicks that do not use the item). Alt is free of modified-click bindings by
default; `/itemsource modifier` can switch to Ctrl or Shift, or `off`.

## What "Open Quest" does

- Quest in the log: the quest is selected (`C_QuestLog.SetSelectedQuest`) and the client opens
  the map/journal window on the quest's zone (`GetQuestUiMapID`, falling back to the player's
  zone). The quest is visible and selected in the journal; the details page is one click away.
- `/itemsource details` switches to Blizzard's direct opener
  (`QuestMapFrame_OpenToQuestDetails`), which opens the journal with the quest's details page
  shown. While that page is open, quest-pin refreshes on the map can run tainted and get blocked
  in combat ("Interface action failed because of an AddOn"), so it is off by default.
- The item starts a quest that is not in the log yet: the quest offer dialog is shown instead
  (refused while a merchant window is open, and re-checked at pick time so nothing is ever sold).
- In combat every open is queued and runs on `PLAYER_REGEN_ENABLED` ("In combat - opening
  ... when you leave combat."), because opening panels from addon code while restricted produces
  "ItemSource has been blocked from an action only available to the Blizzard UI" /
  "Interface action failed because of an AddOn".

## Quest detection (cached)

The addon caches bag-slot to quest bindings and rebuilds the cache on `BAG_UPDATE_DELAYED`,
`QUEST_LOG_UPDATE` and `GET_ITEM_INFO_RECEIVED` (0.25s debounce), so opening the keyboard and mouse menu does no
game queries at all. Rebuilds are skipped while in combat (secret values can degrade the log
data) and rerun on `PLAYER_REGEN_ENABLED`; bindings that survive re-resolution are kept per item
while the quest is still in the log. Three passes per rebuild:

1. `C_Container.GetContainerItemQuestInfo` — the quest an item starts.
2. `GetQuestLogSpecialItemInfo` — usable quest items matched against the quests in the log.
3. Objective text of the quests in the log (`C_QuestLog.GetQuestObjectives`) contains the item's
   name — covers turn-in, courier and collect items such as Warsong supplies or letters.

Plain items get no entry. Bank slots resolve while the bank is being visited. All resolved values
pass `issecretvalue` guards before use.

## Commands

- `/itemsource` — show status and help.
- `/itemsource details` — toggle the details-page mode.
- `/itemsource modifier <alt|ctrl|shift|off>` — choose the keyboard trigger.
- `/itemsource gamemenu` — toggle the Y popup entry (on by default).

## Gamepad notes

With gamepad mode on, the bag item's **Y** (*More Actions*) popup is built by the client from its own entry
list (the `moreActionsMenuEntries` of the More Actions prompted binding on the combined bags frame's
footer), and ItemSource appends its "Open Quest" entry to the end of that list once per session. The
previous 1.2 approach instead used `Menu.ModifyMenu("MORE_CONTEXT_ACTIONS", ...)` to write the entry
from addon code while the popup was being built, and that popup then lost controller navigation
("Interface action failed because of an AddOn"), which is why 1.3 dropped it; entries created by the
client's own generator from the list do not have that problem. The entry is registered on
`PLAYER_ENTERING_WORLD`, on `BAG_UPDATE_DELAYED` events after login, when the client's gamepad footer setup
wires the More Actions binding into the combined bags footer, and when `/itemsource gamemenu` is switched
on; it is removed again by `/itemsource gamemenu` with it off. Not yet verified in game.

## Install

Unzip so that the game has:

```
World of Warcraft\_forever_\Interface\AddOns\ItemSource\ItemSource.toc
World of Warcraft\_forever_\Interface\AddOns\ItemSource\ItemSource.lua
```

Restart the client if the addon does not appear (a fresh addon folder is not always picked up by
/reload).
