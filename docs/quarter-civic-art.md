# Gen9 civic drawing and quarter placement

`BuildingThemeCatalog.footprint(theme, variant, served)` returns `size`, `entrance_offset`, `served_type`, `clear_apron`, `has_entry` and `render_variant`. All offsets are in canonical south-facing local coordinates. Bounded visual dressing has no entrance. The existing `Orientation` and `BuildingGeometry` remain the authority for the placed hospital. Nothing in the catalog grants a service at the exterior threshold.

After collecting actual roads, stations and civic frontage but before the runtime prepares chunk geometry, call:

```gdscript
preload("res://scripts/world/quarter_dressing.gd").install(model, cell, role, transit.stops)
```

Use `centre` (alias `town`), `suburb` or `park` for the lumber districts. `centre` decor is reserved to the planner's actual `use="plaza"` parcel. Do not create a second square. The planner schema uses `parcel.footprint`, `parcel.path` and `parcel.id`; every other lot, access lane, civic apron, building and transit node is exclusion geometry. Skips use the existing terrain as fallback; never insert a visual obstacle in a forbidden area. The front of the square remains clear. Stall/monument/bin props are added to the normal world prop path before navigation so the existing collision broad phase and exact shapes agree. Garden/bed/park/paving layers are walkable ground, not painted fake doors or sockets.

The styling defaults to the old scene until Gen9. Existing IDs, interiors, civilian routines and medical service mechanics are unchanged.
