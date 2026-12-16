# ControllerFoibles

Changes what the controller's left stick does in two situations. Options > AddOns > ControllerFoibles exposes:

- Checkbox "Autorun nostrafe" (off by default) — Left stick turns instead of strafes while auto running. Off keeps the stock behavior: any left stick input breaks auto run. On: while auto running, left stick left/right steers the character like the arrow keys and auto run keeps going; a firm backward push still stops auto run. The stick's forward push is movement input to the engine and still ends auto run.
- Checkbox "Shoot nostrafe" (off by default) — Left stick turns instead of strafes while shooting. Off keeps the stock behavior: left stick left/right strafes, which stops wand shooting and Auto Shot. On: while Shoot or Auto Shot is active, left stick left/right turns the character instead, so shooting keeps going when the target moves behind you.
- Checkbox "Full speed turning" — while auto running, sets `GamePadRunThreshold` to `0` so partial stick tilt never drops steering to walking speed. On by default.
- Slider "Turning speed" — the turn rate used while either turn option is active (`GamePadTankTurnSpeed`, default 1).

An older saved choice `mode = "turns"` is moved to the auto-running checkbox.

## How it works

While auto running (and not in combat) and/or while shooting (also in combat) the addon applies `GamePadTankTurnSpeed` at the steering speed, plus `GamePadRunThreshold = 0` while auto running when the run-speed option is on. Each previous value is stashed in `ControllerFoiblesDB` before the first write and restored as soon as it is no longer needed: when auto run ends or combat starts for the auto-run option, and when shooting stops for the shooting option. Restores the game refuses are retried on the next tick. The tick loop re-syncs every 0.1 seconds, so option changes take effect within 0.1 seconds.

Auto run is detected with `IsAutoRepeat("AUTO_RUN")` (steering engages on the next tick); on clients where that is unreadable the addon falls back to "moving with the left stick released". Shooting is detected from the client's `PLAYER_SWING` event: every ranged swing (wand or Auto Shot) keeps the turn override active until the next expected shot plus 0.3 seconds. `GetUnitSpeed`, stick axes and swing data are guarded against secret values.

## Install

Copy the `ControllerFoibles` folder into `Interface/AddOns/`.
