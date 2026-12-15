# DoNotGroup

`/dng` (or `/donotgroup`) with no arguments opens the list window. `/dng <name> <reason>` adds a shared entry directly, e.g. `/dng Andy baby glorified terrorism`. Shared entries are visible to every character on the account.

## List window

- Name and Added column headers sort the list; clicking the active header flips the direction.
- Shared rows carry an editable reason box (Enter saves, Esc cancels) and an X button to remove the entry.
- Ignored rows come from this character's ignore list; hover any row for the full reason, who added it and when.
- The filter box narrows rows by name or reason.
- Adopt ignores copies this character's ignore list into the shared list. Forever can hide the ignore count and the ignore names from addon code, so the list is read by probing the ignore API one index at a time and, if that yields nothing, by reading the names shown in the social window's ignore list while it is open. When nothing is imported, a red line lists what each source returned (count, first name, collected).
- Auto-decline declines group invites from anyone on the combined list (off by default).
- Ignore chats: when checked, chat messages (say, yell, emotes, channels, party, raid, guild, whispers) from anyone on the combined list are not shown in any chat window; the check applies to the whole list; off by default.
- Group notice: when a listed player (shared list or this character's ignore list) is first seen in your group, one chat line names them; shared entries show the reason, ignore-list entries show "ignored"; independent of auto-decline.

## Names

Forever names have a first and second name ("Aldous Bexley"); type both words unquoted in every command. A one-word name needs quotes only when a reason follows it (`/dng "Gnomeface" ninja'd loot`).

## Storage

The shared list is saved account-wide (`WTF/Account/<account>/SavedVariables/DoNotGroup.lua`), so every character on the account sees the same entries. To share between accounts, copy that file.
