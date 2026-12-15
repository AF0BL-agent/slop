# ItemSource

World of Warcraft: **Forever** addon (Interface 16001). Opens a quest item's quest in the quest
journal. On keyboard and mouse, quest items in your bags also get an **"Open Quest"** entry.

## How you reach the entry

| Input | How the quest opens |
|---|---|
| Gamepad (Gamepad UI enabled) | Focus the bag item and press **Y**: the quest opens directly; Blizzard's More Actions popup opens as usual and can be closed with **B**. |
| Keyboard + mouse | Hold **Alt** and **right-click** a bag item — a small menu with the item's name and "Open Quest" opens at the cursor. With the **gamepad UI enabled** there is no popup (the gamepad UI anchors popups to the focused region, so a cursor-anchored menu lands off-screen): the quest opens directly. |

Why Alt+Right-click and not a plain right-click: in Forever's default bags an unmodified
right-click *uses, equips or sells* the item and the client has no per-item context menu to
extend (verified in the Forever client UI source, `Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua`).
The modifier click is the taint-safe integration point (`HandleModifiedItemClick`, which only
fires for modified clicks that do not use the item). Alt is free of modified-click bindings by
default; `/itemsource modifier` can switch to Ctrl or Shift, or `off`.

## What "Open Quest" does

- Quest in the log: the quest is selected (`C_QuestLog.SetSelectedQuest`) and the client opens the
  map/journal window on the quest. By default it opens straight onto the quest's **details page**
  (Blizzard's direct opener, `QuestMapFrame_OpenToQuestDetails`); with the details page turned off
  it opens on the quest's zone (`GetQuestUiMapID`, falling back to the player's zone), with the
  quest visible and selected in the journal.
- `/itemsource details` turns the details page off. While that page is open, quest-pin refreshes
  on the map can run tainted and get blocked in combat ("Interface action failed because of an
  AddOn"), which is why it can be switched off.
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
- `/itemsource details` — toggle opening the quest's details page (on by default).
- `/itemsource modifier <alt|ctrl|shift|off>` — choose the keyboard trigger.
- `/itemsource gamemenu` — toggle the gamepad Y direct open (on by default).

## Gamepad notes

The addon does not write anything into the bag item's **Y** (*More Actions*) popup; the popup stays
exactly as Blizzard builds it. Two ways of adding an "Open Quest" entry to that popup were both
tried — `Menu.ModifyMenu("MORE_CONTEXT_ACTIONS", ...)` in 1.2, and appending to the More Actions
prompted binding's `moreActionsMenuEntries` list in 1.3/1.4 — and both made the popup lose
controller navigation on Forever ("Interface action failed because of an AddOn"), so 1.5 dropped
the entry.

Instead, pressing **Y** on a quest item opens the quest through a timer (every 0.2s) that watches
for the More Actions popup being open (`Menu.GetOpenMenuTags`) while the controller cursor is still
on the focused bag item (`SmartNavigation:GetCurrentButton`); the first tick that sees both opens
the quest for that bag slot. Nothing is ever written into Blizzard's popup, so its controller
navigation stays untouched. Pressing Y on a plain item does nothing. The watcher runs only when
the gamepad UI is enabled and `/itemsource gamemenu` is on (on by default). Not yet verified in game.

## Install

Unzip so that the game has:

```
World of Warcraft\_forever_\Interface\AddOns\ItemSource\ItemSource.toc
World of Warcraft\_forever_\Interface\AddOns\ItemSource\ItemSource.lua
```

Restart the client if the addon does not appear (a fresh addon folder is not always picked up by
/reload).
