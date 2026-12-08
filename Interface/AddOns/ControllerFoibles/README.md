# ControllerFoibles

Changes what the left stick does while the character is auto running. Options > AddOns > ControllerFoibles exposes one dropdown, "left stick left/right while auto running":

- `strafes` (default) — stock behavior: any left stick input breaks auto run.
- `turns` — while auto running, left stick left/right steers the character like the arrow keys at run speed (auto run keeps going) and left stick backward stops auto run. While the option is selected, the left stick's vertical deadzone is raised so accidental forward/backward tilts do not register at all; push firmly for deliberate movement or to stop. The stick's forward push is movement input to the engine and still ends auto run; no CVar isolates the stick's Y axis. While not auto running, steering reverts to stock strafing and movement.

## How it works

The settings page uses the standard vertical layout, so it is navigable with a controller.

While auto running the addon also sets `GamePadRunThreshold` to `0`, so partial stick tilt never drops steering to walking speed; the previous value is restored with the rest.

While `turns` is selected, the left stick's `deadzoneY` in the active gamepad config (`C_GamePad.GetConfig`/`SetConfig`/`ApplyConfigs`) is raised to 0.5, so small vertical tilts while toggling auto run or steering are filtered out by the engine itself; the original deadzone is restored when the option changes, and retried after combat or controller reconnects if the game refused the write. Config writes are skipped during combat and deferred off the gamepad's own config-change events, which the engine may run in protected contexts.

While auto running (and only then) the addon sets `GamePadTankTurnSpeed` to `1`, which makes the stick's left/right axis turn the character tank-style instead of moving sideways; tank-style turning does not end auto run. The previous value is saved and restored when auto run ends, combat starts, or the option changes, so the addon never leaves the CVar behind.

Auto run is detected with `IsAutoRepeat("AUTO_RUN")`; on clients where that is unreadable the addon falls back to "moving with the left stick released". `GetUnitSpeed` and stick axes are guarded against secret values.

State lives in `ControllerFoiblesDB`, so a `/reload` or logout during auto run restores the original `GamePadTankTurnSpeed` at the next login. If the game refuses a change during combat, the restore is retried after combat ends.

Don't run this together with AutoWalkCamera's tank option — both own `GamePadTankTurnSpeed`.

## Install

Copy the `ControllerFoibles` folder into `Interface/AddOns/`.
