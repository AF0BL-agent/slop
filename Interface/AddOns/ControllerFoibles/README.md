# ControllerFoibles

Changes what the left stick does while the character is auto running. Options > AddOns > ControllerFoibles exposes:

- Dropdown "left stick left/right while auto running":
  - `strafes` (default) — stock behavior: any left stick input breaks auto run.
  - `turns` — while auto running, left stick left/right steers the character like the arrow keys (auto run keeps going) and left stick backward stops auto run. The stick's forward push is movement input to the engine and still ends auto run; no CVar isolates the stick's Y axis. While not auto running, steering reverts to stock strafing and movement.
- Checkbox "run speed while steering" — while auto running, sets `GamePadRunThreshold` to `0` so partial stick tilt never drops steering to walking speed. On by default.
- Slider "steering speed" — the turn rate used to steer while auto running (`GamePadTankTurnSpeed`, default 1).

## How it works

While auto running (and only then) the addon applies the selected overrides: `GamePadTankTurnSpeed` for the steering rate, and `GamePadRunThreshold = 0` when the run-speed toggle is on. Each previous value is stashed in `ControllerFoiblesDB` before the first write and restored when auto run ends, combat starts, or the option changes; restores that the game refuses are retried after combat. The tick loop re-syncs the overrides, so option changes take effect within 0.1 seconds.

Auto run is detected with `IsAutoRepeat("AUTO_RUN")` (steering engages on the next tick); on clients where that is unreadable the addon falls back to "moving with the left stick released". `GetUnitSpeed` and stick axes are guarded against secret values.

## Install

Copy the `ControllerFoibles` folder into `Interface/AddOns/`.
