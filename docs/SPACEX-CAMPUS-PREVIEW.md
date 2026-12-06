# SpaceX research campus pilot

Opt-in for seed 42, zone 2-2. The campus shares the connected-road implementation explored at Pine Creek, but uses wide graphite freight pavement and a different parcel plan: a ribbed hangar with a clear working aisle, a lab with distinct work rooms, an open instrument-calibration apron with equipment on the perimeter, and a compact operations center with three active vehicle bays.

- Test Options → SpaceX · Campus Preview, or `godot --path . -- --spacex-preview`.
- Pine Creek remains independently selectable. A normal new game or a loaded save does not enable either pilot.
- The prototype cannot overwrite campaign saves. The HQ retains the existing terminal, approach, fort site and fleet slots.
- Two chunks receive this visual treatment. This is a review branch, not a global terrain migration.

Game-entry integration check:

```sh
godot --headless --path . --fixed-fps 60 --script tests/spacex_campus_playthrough.gd -- --seed=42
```

With a graphical display, pass `--capture-dir=/path` after `--` to capture four actual Godot frames (overview, two interiors and operations).
