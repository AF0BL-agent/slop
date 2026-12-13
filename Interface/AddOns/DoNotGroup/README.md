# DoNotGroup

`/dng` (or `/donotgroup`) with no arguments opens the list window. `/dng <name> <reason>` adds a shared entry directly, e.g. `/dng Andy baby glorified terrorism`. Shared entries are visible to every character on the account.

## List window

- Name and Added column headers sort the list; clicking the active header flips the direction.
- Shared rows carry an editable reason box (Enter saves, Esc cancels) and an X button to remove the entry.
- Ignored rows show the ignore note read-only; hover any row for the full reason, who added it and when.
- The filter box narrows rows by name, reason or note.
- Adopt ignores copies this character's ignore list into the shared list. The game only exposes the ignore list after it has loaded it (e.g. once the social window has been opened); the window refreshes automatically when that happens.
- Auto-decline declines group invites from anyone on the combined list (off by default).

## Names

Forever names have a first and second name ("Aldous Bexley"); type both words unquoted in every command. A one-word name needs quotes only when a reason follows it (`/dng "Gnomeface" ninja'd loot`).

## Storage

The shared list is saved account-wide (`WTF/Account/<account>/SavedVariables/DoNotGroup.lua`), so every character on the account sees the same entries. To share between accounts, copy that file.
