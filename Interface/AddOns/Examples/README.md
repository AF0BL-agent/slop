# Examples

Short reference implementations for the Forever addons in this repo. This folder is the source of truth for those snippets: when an addon needs one of these behaviors, copy it from here.

Not an addon and never loaded by the game: no .toc file on purpose.

## Rules

- Every function: at most 10 lines, body at most 8.
- Standalone: no dependency on any addon's globals, everything needed is a parameter.
- No comments anywhere; names say what the code does.
- Marked "verified in game on Forever" only where that is true.

## Snippets

| File | Topic | Source |
| --- | --- | --- |
| SecretValues.lua | secret value guard | LevelCheck, SwingBlinker |
| SecretValues.lua | safe call wrapper | BuffReminder |
| ChatLines.lua | chat line helper and colours | BuffReminder, LevelCheck, DoNotGroup |
| SavedVariables.lua | defaults and renamed-key migration | BuffReminder, ControllerFoibles |
| EventsAndTimers.lua | event handler arguments | ControllerFoibles |
| EventsAndTimers.lua | poll with combat guard | ControllerFoibles |
| EventsAndTimers.lua | debounce | ItemSource |
| EventsAndTimers.lua | combat queue, next frame defer | ItemSource |
| OptionsPanel.lua | options page | BuffReminder |
| BagItems.lua | bag scan | BuffReminder |

SavedVariables.lua only works when the addon's .toc declares the variable, for example `## SavedVariables: ExamplesDB`; without that line the variable is a fresh empty table at every login.

Verified in game on Forever: the secret value guard (SwingBlinker), the safe call wrapper and chat lines (BuffReminder reminder, LevelCheck results, DoNotGroup notices), the event handler arguments rule (ControllerFoibles 1.2.1), the poll with combat guard (ControllerFoibles auto-run steering), the saved-variable defaults (BuffReminder, DoNotGroup), OptionsPanel.lua (BuffReminder 1.3.5) and BagItems.lua (BuffReminder reminder). Not confirmed in game: the renamed-key migration, the debounce, the combat queue and the next frame defer.
