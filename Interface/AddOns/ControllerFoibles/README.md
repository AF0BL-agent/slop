# ControllerFoibles

Changes what the left stick does while the character is auto running. Options > AddOns > ControllerFoibles exposes one dropdown, "left stick left/right while auto running":

- `strafes` (default) — stock behavior: any left stick input breaks auto run.
- `turns` — while auto running, left stick left/right steers the character like the arrow keys (auto run keeps going) and left stick backward stops auto run. The stick's forward push is movement input to the engine, so it still ends auto run; no CVar isolates the stick's Y axis. While not auto running the addon has no effect and the stick behaves stock.

## How it works

The settings page uses the standard vertical layout, so it is navigable with a controller.

While auto running (and only then) the addon sets `GamePadTankTurnSpeed` to `1`, which makes the stick's left/right axis turn the character tank-style instead of moving sideways; tank-style turning does not end auto run. The previous value is saved and restored when auto run ends, combat starts, or the option changes, so the addon never leaves the CVar behind.

Auto run is detected with `IsAutoRepeat("AUTO_RUN")`; on clients where that is unreadable the addon falls back to "moving with the left stick released". `GetUnitSpeed` and stick axes are guarded against secret values.

State lives in `ControllerFoiblesDB`, so a `/reload` or logout during auto run restores the original `GamePadTankTurnSpeed` at the next login. If the game refuses a change during combat, the restore is retried after combat ends.

Don't run this together with AutoWalkCamera's tank option — both own `GamePadTankTurnSpeed`.

## Install

Copy the `ControllerFoibles` folder into `Interface/AddOns/`.
