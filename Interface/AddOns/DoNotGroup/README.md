# DoNotGroup

`/dng` (or `/donotgroup`) combines the current character's ignore list with a do-not-group list shared by every character on the account. Shared entries carry a reason.

## Names

Forever names have a first and second name ("Aldous Bexley"); type both words unquoted in every command (`/dng add Aldous Bexley ninja'd loot`, `/dng check Aldous Bexley`). A one-word name needs quotes only when a reason follows it (`/dng add "Gnomeface" ninja'd loot`); `/dng remove Gnomeface` and `/dng check Gnomeface` work unquoted.

- `/dng add <name> <reason>` - add or update a shared entry, reason optional. Re-adding a name updates its reason.
- `/dng remove <name>` - remove a shared entry (`rm`, `del` and `delete` work too).
- `/dng reason <name> <reason>` - change the reason on a shared entry.
- `/dng list` - the combined list: shared entries plus this character's ignore list, tagged by source.
- `/dng check <name>` - why a player is blocked, including who added the shared entry and when.
- `/dng adopt` - copy this character's ignore list into the shared list.
- `/dng decline on|off` - auto-decline group invites from anyone on the combined list (off by default; ignored players can still send invites).
- `/dng whisper on|off` - when auto-declining a shared entry, whisper its reason to the inviter (off by default).

The shared list is saved account-wide (`WTF/Account/<account>/SavedVariables/DoNotGroup.lua`), so every character on the account sees the same entries. To share between accounts, copy that file.
