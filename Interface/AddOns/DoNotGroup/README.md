# DoNotGroup

`/dng` (or `/donotgroup`) with no arguments opens the list window. `/dng <name> <reason>` adds a shared entry directly, e.g. `/dng Andy baby glorified terrorism`. Shared entries are visible to every character on the account.

## List window

- Name and Added column headers sort the list; clicking the active header flips the direction.
- Shared rows carry an editable reason box (Enter saves, Esc cancels) and an X button to remove the entry.
- Ignored rows show the ignore note read-only.
- The filter box narrows rows by name, reason or note.
- Adopt ignores copies this character's ignore list into the shared list.
- Auto-decline declines group invites from anyone on the combined list; Whisper reason sends the shared entry's reason to the inviter. Both default off.

## Names

Forever names have a first and second name ("Aldous Bexley"); type both words unquoted in every command. A one-word name needs quotes only when a reason follows it (`/dng "Gnomeface" ninja'd loot`).

## Storage

The shared list is saved account-wide (`WTF/Account/<account>/SavedVariables/DoNotGroup.lua`), so every character on the account sees the same entries. To share between accounts, copy that file.
