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
- weapon stones or oils sitting unused in your bags

Toggle categories under Options > Buff Reminder categories; class-specific
checks grey out on other classes. Settings persist in SavedVariables.

`/buffs` status, `/buffs detail` per category, `/buffs options` settings.
