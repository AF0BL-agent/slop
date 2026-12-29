# ControllerFoibles

Changes what the left stick does while the character is auto running or shooting. Options > AddOns > ControllerFoibles exposes:

- Dropdown "left stick left/right while auto running":
  - `strafes` (default) — stock behavior: any left stick input breaks auto run.
  - `turns` — while auto running, left stick left/right steers the character like the arrow keys (auto run keeps going) and left stick backward stops auto run. The stick's forward push is movement input to the engine and still ends auto run; no CVar isolates the stick's Y axis. While not auto running, steering reverts to stock strafing and movement.
- Checkbox "run speed while steering" — while auto running, sets `GamePadRunThreshold` to `0` so partial stick tilt never drops steering to walking speed. On by default.
- Checkbox "turn while shooting a wand" — while a wand is firing, the left stick steers like it does during auto run (`turns` mode only). Off by default.
- Checkbox "turn while hunter auto shot is firing" — while the hunter's auto shot is firing, the left stick steers like it does during auto run (`turns` mode only). Off by default.
- Slider "steering speed" — the turn rate used to steer while auto running (`GamePadTankTurnSpeed`, default 1).
- Slider "strafe restore delay" — seconds steering lingers after auto run or shooting ends before stock strafing returns (0 to 1, default 0.3).

## How it works

While auto running — or, in `turns` mode, while shooting a wand / the hunter's auto shot with the matching toggle on — the addon applies the selected overrides: `GamePadTankTurnSpeed` for the steering rate, and `GamePadRunThreshold = 0` when the run-speed toggle is on. Each previous value is stashed in `ControllerFoiblesDB` before the first write and restored when steering disengages; restores that the game refuses are retried after combat. The engine accepts writes outside combat and in the instant combat starts: a shot that starts the fight engages steering right then, and a steering change that would need a write mid-fight waits until combat ends. When auto run or shooting ends, steering holds for the strafe restore delay before the overrides restore, so brief detection flicker does not flip between turn and strafe. The tick loop re-syncs the overrides, so option changes take effect within 0.1 seconds.

Auto run is detected with `IsAutoRepeat("AUTO_RUN")` (steering engages on the next tick); on clients where that is unreadable the addon falls back to "moving with the left stick released". Shooting is detected with `IsCurrentSpell`: wand `Shoot` 5019 and hunter `Auto Shot` 75, each guarded with pcall and `issecretvalue`. `GetUnitSpeed` and stick axes are guarded against secret values.

## Install

Copy the `ControllerFoibles` folder into `Interface/AddOns/`.
