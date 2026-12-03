# Portbot

`/portbot` shows status. Dormant until enabled in Options > AddOns > Portbot or passive chat sees a `WTB` portal request.

- Pricing is per portal, so a group can split the cost. Wallet gains are the payment signal: a pot reaching the price within 90 seconds of the cast marks the portal paid, and a party member zoning into the destination zone counts a transit - paid when the pot covers the price, unpaid otherwise (e.g. dungeon groups). Unpaid transits still count in stats.
- Uses party map polling after a portal cast to follow party members into the destination zone.
- `/portbot ad` posts the ad message; the ad channel (say, yell, general, trade, trade (services)) is chosen in options and defaults to say. Automatic announcements repeat it on that channel while awake.
- Available portals are auto-selected from known spells, level, and faction. Options > AddOns > Portbot shows one line for Alliance portals and one for Horde portals; click a line for per-portal details.
- The options page also configures the price, the ad message and customer whisper templates, and the toggles. An empty template disables its message. Templates use `{destination}` and `{price}` tokens. The whisper goes to the trade partner when the portal pot reaches the price.
- Changing the price offers a yes/no prompt when a template contains the old price as digits plus an optional g/s/gold/silver unit. Accepting updates only the price digits and unit substrings; declining or a missing price leaves templates untouched.
- `/portbot customers` lists customers; `/portbot customers stats` reports the most recent 3 customers, highest grossing customer, lifetime revenue, total portals cast, and total self teleports. The stats report also prints automatically when a paid transit is detected.
- `/portbot help` lists commands; `/portbot options` opens the configuration page.
