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
| SecretValues.lua | combat queue | ItemSource |
| SecretValues.lua | next frame defer | ItemSource |
| SecretValues.lua | event handler arguments | ControllerFoibles |
| OptionsPanel.lua | options page | BuffReminder |
| BagItems.lua | bag scan | BuffReminder |

Verified in game on Forever: the secret value guard (SwingBlinker), the event handler arguments rule (ControllerFoibles 1.2.1), OptionsPanel.lua (BuffReminder 1.3.5) and BagItems.lua (BuffReminder reminder). CallSafely, AfterCombat and DeferToNextFrame are not confirmed in game.
