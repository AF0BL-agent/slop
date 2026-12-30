```
cp -ri AddOns /gameroot/Interface
```

Sends one chat message per reminder interval (default fifteen minutes) when an
enabled check fails:

- no food buff (Well Fed)
- a missing class self buff (per-class spell id sets; for paladins any Blessing and any aura counts, Righteous Fury is checked only with the tank role in a group)
- no Shadow Protection (priests only, own checkbox, ticked by default)
- no active aspect (hunters)
- no active tracking buff (hunters, miners, herbalists)
- no poison on an equipped weapon (rogues, level 20+)
- no campfire buff (one check covering every campfire aura seen on Forever)
- no companion pet summoned while you own at least one summonable pet in the Pet Journal; a second sentence after the shared "You're missing ..." reminder (or the whole line when nothing else is missing) names one random summonable pet, picked from: {pet} wants out, {pet} is napping, {pet} scratches at the door, you smell {pet}, {pet} has made quite a mess, {pet} is missing, {pet} escaped, {pet} misses you, {pet} rustles, {pet} smells food
- weapon stones, oils and mage imbue scrolls unused in your bags: sharpening stones only for bladed weapons, weightstones only for blunt weapons, imbue scrolls only for their target staff, dagger or sword, and only while the equipped weapon's unbuffed item level reaches the consumable's item level
- scrolls unused in your bags (protection, spirit, agility, intellect, stamina, strength; their buffs are named Armor, Spirit, Agility, Intellect, Stamina, Strength), skipped while a scroll buff of that family or a stronger same-stat buff is active
- familiar scrolls unused in your bags (mage only), skipped while a familiar of equal or higher Intellect is already summoned
- elixirs or flasks unused in your bags. Forever allows one elixir per stat plus one flask: an elixir is suggested unless every stat it gives is already covered by an active elixir of equal or higher item level or by the class buff for that stat (Arcane Intellect, Divine Spirit); Power Word: Fortitude does not cover health elixirs; Mark of the Wild covers no elixir; a flask is suggested unless a flask is already active

Options > Add-ons > BuffReminder holds the reminder interval and one checkbox per
check; checks for other classes are not listed. The checkboxes are grouped under
the headers Self Buffs and Inventory. Settings persist in SavedVariables.

`/buffs` status, `/buffs detail` per category, `/buffs options` settings.
