# Quarter civic artwork

The source clinic, plaza and service atlas illustrations are original ImageGen output made for Beaver Mayhem; no third-party game art, logos or stock packs were used. The project maintains and redistributes the packaged art under its repository license. The custom bin is a project SVG, rasterized for the existing PNG-only asset bank.

- `hospital_beaver.png`: straw nest, southern patient entrance, waiting bench and fish bins. Source SHA-256 `08cde46420513c6c1b124b142fd46a5bed531a6fb75b5bc1762a24886dd4cb06`.
- `hospital_lumber.png`: white northern clinic, medical mark on the roof, stretcher and waiting chair. Source SHA-256 `ede10ad5af9ac419a88fcdba28e52adac57103e5a568a24b286f3f1937462f45`.
- `stall_red.png`, `monument.png`, `stall_green.png`: cut from one three-sprite alpha atlas (berry goods, stone lumberjack, fruit). Source SHA-256 `57a4cf93f1db748c4354ce6babe71c743d3858075d5cd712fc87b768e65de489`.
- `bin.png` derives from the adjacent `bin.svg`.

Raster packaging: trim transparent margins, then Lanczos scale the clinics to 640 px on the largest side and the props to 192 px. Preserve alpha; color and silhouette are drawn by the generated source art. Godot rotates the clinic with the native footprint and maps the sole painted entrance to the geometry's threshold rather than assuming the door is centred.


## Civic service atlas and kiosks

- `service_roof_kit.png`: nine original ImageGen rooftop ornaments in one 384×384 filtered atlas. Rows are municipal / police / trade; columns are beaver / lumber / orbital alloy. Each cell includes its transparent margins. Source SHA-256 `f77fc2eff846069ecb1609945095594d4ba03ce539286dd68c10e8c85bf9b34c`. No brand assets or third-party logos.
- `kiosk_reed.png`, `kiosk_timber.png`, `kiosk_alloy.png`: small alpha crops of the same trade row, reduced to the native cart collider aspect ratio. The three alternate files feed the existing regional prop renderer rather than adding a second atlas or changing its drawing API.
- Integrated atlas prompt: true overhead hand-painted pixel-art fittings, warm rustic honey wood, white limestone and copper, clean charcoal orbital alloy; wood or armored watchtower, garrison prism, three produce and fabric canopy displays. Nine separated transparent ornaments, north light, no text or logos.
