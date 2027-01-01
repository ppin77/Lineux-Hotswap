# Intai Auto XY

**Status: planning. There is no code yet.**

Optional add-on that measures the X/Y tool offsets automatically with the Intai
camera. It is meant to run next to the manual method (Mata v1.5) and to be
disabled by removing its `[include]` line.

## Planned parts

| Part | Task |
|---|---|
| Klipper extra | G-code commands and moves |
| Detection service | Image processing in its own process, so Klipper is not slowed down |
| `.cfg` file | Macro that measures all tools one after another |

## Planned run

1. Put the Intai on the bed and position the reference tool over the lens.
2. Calibrate the camera (scale and rotation) for this run only.
3. Centre the reference tool and set it as origin, then measure the other tools.
4. Measure the reference tool again. If it moved, save nothing.

Lift in Z before every move over the camera. A printed positioning aid, to make
the start position repeatable, may follow later.

## Rules

- First version only measures and reports. Saving offsets comes later, through
  `TOOL_OFFSET_SET`.
- Existing offsets are already applied at tool pickup, so a new result has to be
  combined with the stored value, not simply replace it.
- Z stays with the Z pin (`tools_calibrate_z`).
- If a nozzle cannot be detected reliably, abort and ask for cleaning.

## Detection methods to compare

- Blob detection (kTAMV)
- Ring based detection (as in the PrintStructor fork)
- Optional neural network

## Based on

- [kTAMV](https://github.com/TypQxQ/kTAMV) by TypQxQ, GPL-3.0
- [Carbine3d/kTAMV](https://github.com/Carbine3d/kTAMV), crash and installer fixes
- [PrintStructor/kTAMV](https://github.com/PrintStructor/kTAMV), ring based detection
