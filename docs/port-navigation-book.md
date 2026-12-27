# Port navigation book R5 (overlay on port hub R4)
This patch does not change ocean navigation, indicators, guidance, weather or the vessel. Apply over R4 and the established Beaver campaign. Gear shop (floor 2) sells a single durable inventory copy of «Основы мореплавания» for $24 in game currency. No automatic guidance is added. Re-open from the same shop or the standard owned-books inventory; the game inventory's existing book-mark dictionary and save restore preserve ownership and bookmark. The home shelf cannot grant an unpurchased copy.
The standalone harbor fixture without a campaign inventory keeps a local in-scene copy only. The existing export presets include assets/books/*.txt.
Reader: reused game book reader with original text, 10 chapters, introductory/sources pages, individual page breaks. It pauses port movement and resumes it on close. A real campaign owner debit is performed once; duplicate purchases and insufficient funds are refused. No save schema change required.
Sources of learning facts, checked:
- NOAA Office of Coast Survey nautical cartography https://nauticalcharts.noaa.gov/learn/nautical-cartography.html
- NOAA hydrography https://www.nauticalcharts.noaa.gov/learn/learn-about-hydrography.html
- NOAA chart accuracy https://www.nauticalcharts.noaa.gov/updates/how-accurate-are-nautical-charts/
- NOAA nautical miles and knots https://oceanservice.noaa.gov/facts/nautical-mile-knot.html
- NOAA tides and currents https://oceanservice.noaa.gov/facts/tidescurrents.html
- USCG GPS overview https://www.navcen.uscg.gov/global-positioning-system-overview
- USCG navigation data distinguishes heading/COG/SOG https://navcen.uscg.gov/how-ais-works
- Actual game instruments/voyage code: current-aware movement, E/N coordinates, bow vector, 12–65m trap depth, berth interaction, weather wear. Text distinguishes real equipment and simplified radar/model; not a real-world seamanship qualification.
Verified Godot 4.8 headless: PORT_NAVIGATION_BOOK 11/11 using actual hub, purchase/read controls, actual original reader turning page, inventory snapshot/restore, home shelf exclusion, owned inventory listing, duplicate and insufficient-funds behavior. Disk-save transport uses unchanged save_store.gd inventory snapshot/restore; full game F5/F9 and Android not tested. No main/release changes.
