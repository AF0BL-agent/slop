# Portbot

`/portbot` shows status. Dormant until enabled in Options > AddOns > Portbot or passive chat sees a `WTB` portal request.

- Tracks completed trade payments toward the flat portal price, lifetime paid per player, and portal transits.
- Uses party map polling after a portal cast; ungrouped travel needs `/portbot used`.
- Available portals are auto-selected from known spells, level, and faction. Options > AddOns > Portbot shows one line for Alliance portals and one for Horde portals; click a line for per-portal details.
- The options page also configures service, the price, the three message templates (customer whisper sent when a portal becomes paid, /say, and the Trade (Services) channel), and automatic announcements. An empty template disables its message. Templates use `{destination}` and `{price}` tokens.
- Changing the price offers a yes/no prompt when a template contains the old price as digits plus an optional g/s/gold/silver unit. Accepting updates only the price digits and unit substrings; declining or a missing price leaves templates untouched.
- `/portbot help` lists commands; `/portbot options` opens the configuration page.
