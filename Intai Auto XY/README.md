# Intai Auto XY

![Intai camera](../Images/intai.png)

**Status: planning. There is no code yet.**

An optional add-on for the **Intai**, the camera based nozzle offset calibration
tool of [Lineux Hotswap](https://github.com/3dfiyMyLife/Lineux-Hotswap).

## What the project tries to do

Today the X/Y offsets between the tools are measured with the Intai by hand: you
jog each nozzle over the crosshair in Mata v1.5. This project wants the printer
to do that itself: find every nozzle in the camera image, center it and report
the X/Y offset of each tool.

It is meant to run next to the manual method, not replace it, and to be disabled
by removing its `[include]` line.

## Hardware

- Intai camera with an OV9726 module (42°) and white LEDs, see
  [`BOM/Intai Bom.xlsx`](../BOM/Intai%20Bom.xlsx)
- CAD (STEP): [`CAD/Nozzle Offset Calibration`](../CAD/Nozzle%20Offset%20Calibration)
- Printed parts: [`STLs/Nozzle Offset Calibration/Intai`](../STLs/Nozzle%20Offset%20Calibration/Intai)

## Software

Nothing here is installed or written yet; this is what the plan builds on.

| Software | Used for | Source |
|---|---|---|
| Klipper | Printer firmware, moves, G-code macros | [Klipper3d/klipper](https://github.com/Klipper3d/klipper) |
| Moonraker | API between the parts | [Arksine/moonraker](https://github.com/Arksine/moonraker) |
| crowsnest | Camera stream | [mainsail-crew/crowsnest](https://github.com/mainsail-crew/crowsnest) |
| kTAMV | Starting point: Klipper extra and detection server (GPL-3.0) | [TypQxQ/kTAMV](https://github.com/TypQxQ/kTAMV) |
| kTAMV fork | Crash and installer fixes | [Carbine3d/kTAMV](https://github.com/Carbine3d/kTAMV) |
| kTAMV fork | Ring based nozzle detection | [PrintStructor/kTAMV](https://github.com/PrintStructor/kTAMV) |
| OpenCV, NumPy | Image processing (used by kTAMV) | [opencv.org](https://opencv.org), [numpy.org](https://numpy.org) |
| Flask, Waitress | Web server of the detection service (used by kTAMV) | [Flask](https://flask.palletsprojects.com), [Waitress](https://github.com/Pylons/waitress) |
| Mata v1.5 | Manual method, stays available | [`Helper Script`](../Helper%20Script) |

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
