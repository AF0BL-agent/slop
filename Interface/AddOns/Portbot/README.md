# Portbot

Three modules, one job: make it fast and easy for a buyer to get in group, see a
read-back of destination and price, and pay.

- `Portbot/` — the core. A 200-line, one-customer order loop: await customer,
  await money, portal. Loaded and active.
- `PortbotTrigger/` — sidelined. Empty TOC, so it never loads. Chat scanner, WTB
  alias resolution, ad channels and announcements, copied from the former
  monolith for later re-wiring.
- `PortbotAccountant/` — sidelined. Empty TOC. Per-customer ledger, lifetime
  aggregates, options page, payment marks, reagent and transit polling,
  settlement, copied for later re-wiring.

Buyer-facing strings and messages are out of scope: the mage macros them.

## Slash commands (core)

- `/portbot <city>` — open an order, e.g. `/portbot if`, `/portbot org`. Waits
  for the buyer to join the group; the next joiner becomes the customer.
- `/portbot <city> <first name> <last name>` — same, but invites the buyer
  first, e.g. `/portbot tb Iron Wolf`.
- `/portbot price <amount>` — set the per-portal price (`5`, `5.5`, `5g50s`);
  persisted in `PortbotDB.price`.
- `/portbot stop` — close the open order early.
- `/portbot` — status: open order phase, customer, price.

## The loop

An order runs until the customer transits (their map id reaches the portal's
destination map), the customer leaves the party, five minutes pass, or the mage
stops it. Wallet gains count while the order is active; at the price the order
is paid and the read-back asks for the portal cast. The mage casts (no
auto-cast); when the matching portal spell succeeds the loop watches the
customer's map for the transit and closes. Below a portal's level requirement
the order is refused; if the spell is untrained the mage is told to train it.
Non-mages stay silent: no events registered, no chat output.

## Backup

Copy `WTF\Account\<account>\SavedVariables\Portbot.lua`.

A warlock summoning extension is scoped in `WARLOCK.TODO.MD`; none of it is
implemented yet.
