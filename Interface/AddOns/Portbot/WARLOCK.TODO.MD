# WARLOCK.TODO.MD — Portbot warlock summoning extension

Scoping only; nothing here is implemented. The mage flow is split into three
modules: Portbot (200-line order loop, loaded), PortbotTrigger and
PortbotAccountant (sidelined: empty TOCs, code copied from the former monolith
for later re-wiring). The warlock extension is future work. Tracked today:
nothing in the runtime mentions warlocks, Soul Shards, or clickers.

## Shared with the mage flow (reuse as-is)
- Customer ledger and repeat/lifetime stats (per-customer transits, paid,
  discount, unpaid, fees, tips, lastUsed, lastKind).
- Wallet-first payment intake with the pre-payment-complete gate: PLAYER_MONEY
  deltas are the money truth; trade events resolve identity only.
- Tips/fees ledger schema and the one configurable signal window.
- Options framework (checkboxes, sliders, dropdowns, template popups) and the
  DB shape/backup story.
- Dormancy + WTB wake + non-class silence (events registered once, handlers
  gate on session state).
- Ad/announce machinery including name-based channel routing and the live
  channel list.
- Whisper templates and the paid-notification path.

## New (warlock-specific)
- Ritual of Summoning two-phase flow: the ritual channel plus required
  clickers; per-summon one rider versus per-portal multi-rider pooling;
  "pooling trips" maps to chained summons.
- Clicker attribution: observe group members completing the ritual (likely
  UNIT_SPELLCAST_SUCCEEDED from group members casting the summon-completion
  spell - event needs in-game verification; COMBAT_LOG never fires on forever).
- Clicker tipping: route or split customer tips to clickers; clickers need
  their own mini-ledger (helpers, not customers). Template tokens {clicker} /
  {rider} if attribution lands.
- Reagent bookkeeping: mage casts burn a Rune of Portals (group portals) or a
  Rune of Teleportation (self teleports), already bag-diff tracked with
  shared used/skipped counters; warlock casts burn a Soul Shard. The bag-diff
  approach is shared; the source item is class-specific.
- Class gate: MAGE versus WARLOCK dormancy plus per-class spell tables
  (portal/teleport IDs versus ritual/summon IDs).

## Open questions (verify in game on the 16001 client before coding)
- Does the summon-completion cast fire UNIT_SPELLCAST_SUCCEEDED with the
  clicker as the casting unit?
- One rider per ritual - confirm; how multi-rider pooling maps to chained
  summons.
- Whether clicker tips split automatically or are recorded for manual payout.
- Portal clickers are warlock-specific (Ritual of Summoning two-click portal);
  the mage flow is clicker-free and stays that way.
