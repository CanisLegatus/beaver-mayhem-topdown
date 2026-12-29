# R32 — flashlight placement and first use

The v0.38.0 phone playtest reported that the mid-screen flashlight
plate obstructed cards/the view and first activation still hitched.
Replace the plate with the existing circular right-thumb UI, original
ImageGen 128px RGBA glyph and compact charge indicator. Hide it in the
active physical FreeCell and Durak views; retain the beam/charge, ordinary
supply/diagnostic access and mutual exclusion with the rifle. The normal
touch target is 54×54 logical pixels and has no overlap with the existing
visible action, dog, rifle or fire controls. Diagnostic layout is separate.

The previous warm pass activated the beam solely with zero lighting
breaker mask. New passes use the same visible held GLB, shelf visibility
transition and actual shadowed SpotLight3D via a shared visual-only
method, in representative seated and standing, front/rear and indoor
views, both grid states, entry and midnight, plus rain/storm/wet-tail when
forecast. No gameplay sound, charge, RNG or clock is advanced. No FPS
restriction, shadow quality or render resolution reduction. The loading
counter counts actual completed passes. Expected clear 59, rain 76,
storm + infestation 83. Not all 512 possible electrical masks are
enumerated. Decoder start and mobile driver cost remain unmeasured.

Isolated Godot 4.8 HUD raw touch: 2/2 on 960×540 and 1280×540,
adjacent target separation and state. Isolated warm script parsing
passed. Full Godot 4.7.2 preview CI will exercise the actual public
entry, flashlight, cards, and updated weather/loading regressions.
Physical Android first-use FPS not verified.
