# ItemSource

World of Warcraft: **Forever** addon (Interface 16001). Adds an **"Open Quest"** entry to quest
items in your bags. Selecting it opens the quest journal at that quest.

## How you reach the entry

| Input | Where the entry appears |
|---|---|
| Gamepad (Gamepad UI enabled) | Focus a bag item, press **Y** (the item's *More Actions* menu) — "Open Quest" is appended after Blizzard's entries. |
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
`QUEST_LOG_UPDATE` and `GET_ITEM_INFO_RECEIVED` (0.25s debounce), so opening the Y menu does no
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
- `/itemsource gamemenu` — toggle the Y menu entry (off removes the addon entry from the gamepad
  popup entirely; useful for telling apart "the popup navigation broke because of the addon
  entry" from a gamepad navigation issue of the popup itself).

## Gamepad notes

The Y menu entry is appended through `Menu.ModifyMenu("MORE_CONTEXT_ACTIONS", ...)`, the addon
extension point of the menu system. If controller navigation never enters the Y popup while the
entry is present, compare with `/itemsource gamemenu off` (popup should then behave exactly like
the vanilla one) and with the addon disabled; that decides whether the appended entry is what
blocks gamepad navigation.

## Install

Unzip so that the game has:

```
World of Warcraft\_forever_\Interface\AddOns\ItemSource\ItemSource.toc
World of Warcraft\_forever_\Interface\AddOns\ItemSource\ItemSource.lua
```

Restart the client if the addon does not appear (a fresh addon folder is not always picked up by
/reload).

## If a patch changes things

The gamepad menu tag is `MORE_CONTEXT_ACTIONS`. If a client patch changes how the item menu is
built, open the item menu (Y) and run `/dump Menu.GetOpenMenuTags()` to check the tag, and compare
against `Blizzard_GamepadSharedUtility/PromptedBindings/PromptedBinding.lua`.
