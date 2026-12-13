# ItemSource

World of Warcraft: **Forever** addon (Interface 16001). Adds an **"Open Quest"** entry to quest
items in your bags. Selecting it opens the quest journal at that quest.

## How you reach the entry

| Input | Where the entry appears |
|---|---|
| Gamepad (Gamepad UI enabled) | Focus a bag item, press **Y** (the item's *More Actions* menu) — "Open Quest" is appended after Blizzard's entries. |
| Keyboard + mouse | Hold **Alt** and **right-click** a bag item — a small menu with the item's name and "Open Quest" opens at the cursor. |

Why Alt+Right-click and not a plain right-click: in Forever's default bags an unmodified
right-click *uses, equips or sells* the item and the client has no per-item context menu to
extend (verified in the Forever client UI source, `Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua`).
The modifier click is the taint-safe integration point (`HandleModifiedItemClick`, which only
fires for modified clicks that do not use the item). Alt is free of modified-click bindings by
default; `/itemsource modifier` can switch to Ctrl or Shift, or `off`.

## What "Open Quest" does

- Quest is in the log: the quest is selected (`C_QuestLog.SetSelectedQuest`) and the client opens
  the map/journal window on the quest's zone (`GetQuestUiMapID`, falling back to the player's
  zone). The quest is visible and selected in the journal; the details page is one click away.
- `/itemsource details` switches to Blizzard's direct opener
  (`QuestMapFrame_OpenToQuestDetails`), which opens the journal with the quest's details page
  shown. While that page is open, quest-pin refreshes on the map can run tainted and get blocked
  in combat ("Interface action failed because of an AddOn"), so it is off by default.
- The item starts a quest that is not in the log yet: the quest offer dialog is shown instead
  (skipped while a merchant window is open, so nothing is ever sold).

## Quest item detection

`C_Container.GetContainerItemQuestInfo` supplies the quest an item starts. For usable quest items
that are not quest starters, the addon matches the item against the special items of the quests
currently in your log. Plain items get no entry; the entry also appears for bank slots while the
bank is being visited.

## Commands

- `/itemsource` — show status and help.
- `/itemsource details` — toggle the details-page mode.
- `/itemsource modifier <alt|ctrl|shift|off>` — choose the keyboard trigger.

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
