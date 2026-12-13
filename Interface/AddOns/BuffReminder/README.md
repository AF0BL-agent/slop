```
cp -ri AddOns /gameroot/Interface
```

Sends one chat message per reminder interval (default fifteen minutes) when an
enabled check fails:

- no food buff (Well Fed)
- a missing class self buff (per-class spell id sets)
- no active aspect (hunters)
- no active tracking buff (hunters, miners, herbalists)
- no poison on an equipped weapon (rogues, level 20+)
- no campfire buff (one check covering every campfire aura seen on Forever)
- weapon stones, oils and mage imbue scrolls sitting unused in your bags: sharpening stones only for bladed weapons, weightstones only for blunt weapons, imbue scrolls only for their target staff, dagger or sword, and only while the equipped weapon's unbuffed item level reaches the consumable's item level
- scrolls sitting unused in your bags (protection, spirit, agility, intellect, stamina, strength), skipped while a scroll buff of that family or a stronger same-stat buff is active
- familiar scrolls in bags (mage only), skipped while a familiar of equal or higher Intellect is already summoned
- elixirs or flasks sitting unused in your bags, skipped while a stronger overlapping buff is active (flasks override both elixir slots; an elixir is only suggested when no active elixir of its kind has an equal or higher required level)

Toggle categories under Options > Buff Reminder categories; class-specific
checks grey out on other classes. Settings persist in SavedVariables.

`/buffs` status, `/buffs detail` per category, `/buffs options` settings.
