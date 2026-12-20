# Metro: continuous station finishes

The earlier Sculta package remains the authored architecture, including the 33 stop exhibits, both platform faces and end wings. These finishes connect the scenery: no large structural part should appear as an unstyled blocking volume between pieces of the set.

| Area | Station art or finish |
|---|---|
| Platforms, outer deck, landing and ceiling spans | Founding profiles and Sculta architecture are left intact; visible native deck/soffit/shell fields use the controlling faction's repeating finish. Existing safety stripes retain their contrast. |
| View across tracks and through windows | Both sides of the raised island wall carry cladding, a base course, a coping and repeated trim, pierced at the real bridge. The portal return volumes continue to the tunnel pool. |
| Track trench and portal run-ins | Separate grayscale ballast/stained slab family samples; running steel and safety paint remain independent. |
| Fare hall, kiosk and street exit side | Faced slabs, return walls, ticket and gate housings; the Beaver timber-water installation and dry walkway remain intact. |
| Primary decline and track-two access | Faced steps, walls and ceilings around mode-specific features. Neither the express belt nor the Beaver creek is replaced by a texture. |
| Both interchange arms | Full shell material (floor, outer/inner walls, ceiling and inactive shutter), preserving lights, line names and uninterrupted walkway. |

Finishes: Beaver's staggered wood and earthy gravel; lumber brick/terrazzo/timber; SpaceX fabricated panels, seams and drained slab; the neutral network's damaged glazed panels, staining, oxide and ballast; Outcast slate with brass ogives and dark stone. Lighting, safety line emission, and directly authored signs retain their cues.

Original 4×256 px atlases are generated with `python3 tools/author_metro_surface_atlas.py` (Pillow and NumPy). There is one sampled texture per architectural fragment, repeated via world projection and derivative-aware mipmapping; no material scan or changes per frame, added lights, triangle collision or new shadow casters. Selected face colour changes once on the current station's controlling-faction snapshot. Multimesh batches are grouped by architecture, ballast and existing functional trim. Tunnel openings remain dark depth apertures by design.

Validation uses `tests/metropolis_sculta_station_art.gd` on actual Metropolis and all ownership families, the existing Metro Explorer/hotfix suites, and real viewport evidence from above, guide arms and behind the trains. Device-specific FPS and user visual acceptance are separate from this logic/renderer verification.
