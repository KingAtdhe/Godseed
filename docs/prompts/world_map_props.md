# World map structures: image prompts (10 Dec 2026)

These follow the asset workflow in HANDOFF section 2: one subject, plain white background, no shadow, a high three-quarter view to match the map camera, and the style of `docs/reference/world_map_ref_v1.png`.

What the game adds in code, so the models leave it out:
- Flags and banners, tinted blue or red per team.
- The animated Ember Seed, placed on the city plaza and on the Sanctum dais.
- Campfire flames, as particles.
- Forest trees around the lumber camp, drawn as MultiMesh.

**Priority:** city walls and houses, war camp, Sanctum, then the four fields, then the ruins.

**Mobile budget:**
- City walls and Sanctum: 8–12k tris each; each house 1.5–3k tris.
- Camp: 5–8k tris.
- Fields and ruins: 3–5k tris each.

## 1. City walls
The city is built from parts: the walls are one model and the houses are separate, so the town grows with its level and every city can mix its houses differently.

**1a. Edit instruction (recommended):** apply it to Saba's all-in-one city image (`docs/reference/city_allinone_v1.jpg`) so the style stays identical:
Remove all the houses and buildings inside the walls. Keep the round stone wall, all eight towers with red cone roofs, both gatehouses and the cobbled street from gate to gate exactly as they are. Inside the walls, show only flat empty packed-dirt ground and the round paved plaza in the centre. Same angle, same style, plain white background, no shadow.

**1b. Standalone prompt (if the edit does not work):**
A single round medieval fantasy city wall for a mobile strategy game, seen from a high three-quarter angle (about 45 degrees from above). A thick grey stone curtain wall with crenellations in a full circle, eight round stone towers evenly spaced along it with steep red conical tiled roofs, and two gatehouses on opposite sides (front and back), each with an arched wooden gate between two towers and a small red tiled roof above. A cobbled street runs from gate to gate through a round paved stone plaza in the exact centre. Everything else inside the walls is flat, empty packed-dirt ground: no houses, no buildings, nothing on the plaza. Stylized hand-painted 3D game asset, chunky readable shapes, clean silhouettes, soft even lighting. No flags, no banners, no people, no terrain outside the wall, no text. Single object centered on a plain white background, no shadow, no ground plane.

## 1c. Cottage (city level 1 and up)
A single small medieval fantasy cottage for a mobile strategy game, seen from a high three-quarter angle (about 45 degrees from above). One storey, cream plaster walls with dark brown timber framing, a stone base, a steep red-brown tiled roof with a small stone chimney, one wooden door and two small windows. Rectangular footprint, about twice as long as it is wide. Stylized hand-painted 3D game asset, chunky readable shapes, clean silhouette, soft even lighting. No people, no ground, no fence, no text. Single object centered on a plain white background, no shadow.

## 1d. Townhouse (fills in as the city levels up)
A single medieval fantasy two-storey townhouse for a mobile strategy game, seen from a high three-quarter angle (about 45 degrees from above). Stone ground floor, cream plaster upper floor with dark brown timber framing that overhangs slightly, a steep red-brown tiled roof with a dormer window and a stone chimney, a wooden door and small shuttered windows. Rectangular footprint. Stylized hand-painted 3D game asset, chunky readable shapes, clean silhouette, soft even lighting. No people, no ground, no text. Single object centered on a plain white background, no shadow.

## 1e. Great hall (high city level)
A single medieval fantasy great hall for a mobile strategy game, seen from a high three-quarter angle (about 45 degrees from above). A long stone building with tall buttressed walls, large arched windows, a big arched wooden double door at the front, a steep red-brown tiled roof with a small bell tower on top. Rectangular footprint, about three times as long as it is wide. Stylized hand-painted 3D game asset, chunky readable shapes, clean silhouette, soft even lighting. No people, no flags, no ground, no text. Single object centered on a plain white background, no shadow.

## 2. War camp
A single enemy war camp for a mobile strategy game, seen from a high three-quarter angle (about 45 degrees from above). Round footprint: a palisade ring of sharpened wooden logs with one open entrance at the front. Inside: four tents in deep red and brown cloth (two round pointed tents, two long ridge tents), a ring of stones for a campfire in the centre with charred logs but NO flames, a weapon rack with spears, a few crates and barrels, trampled dirt ground inside the palisade. Rough, aggressive, warlike mood. Stylized hand-painted 3D game asset, chunky readable shapes, clean silhouettes, soft even lighting. No flags, no banners, no people, no fire, no terrain outside the palisade, no text. Single object centered on a plain white background, no shadow, no ground plane.

## 3. Grain farm
A single small farm resource tile for a mobile strategy game, seen from a high three-quarter angle (about 45 degrees from above). Square footprint: four rectangular fields of ripe golden wheat in neat rows, separated by narrow dirt paths, with a low wooden fence around the outside, a small timber barn with a red-brown roof in one corner and a few hay bales and a wooden cart. Stylized hand-painted 3D game asset, chunky readable shapes, warm sunny colours, soft even lighting. No people, no animals, no terrain beyond the fence, no text. Single object centered on a plain white background, no shadow, no ground plane.

## 4. Lumber camp
A single lumber camp resource tile for a mobile strategy game, seen from a high three-quarter angle (about 45 degrees from above). Round footprint: a clearing of tree stumps with axes stuck in two of them, two large stacked piles of cut logs, a sawhorse with a log on it, a small open wooden shed with a plank roof, wood chips on the ground. No standing trees. Stylized hand-painted 3D game asset, chunky readable shapes, warm brown wood tones, soft even lighting. No people, no terrain beyond the clearing, no text. Single object centered on a plain white background, no shadow, no ground plane.

## 5. Stone quarry
A single stone quarry resource tile for a mobile strategy game, seen from a high three-quarter angle (about 45 degrees from above). Round footprint: a shallow terraced pit cut into pale grey rock with stepped ledges, large cut stone blocks stacked beside it, loose boulders, a simple wooden crane with a rope and pulley lifting a block, a wheelbarrow and a few tools. Stylized hand-painted 3D game asset, chunky readable shapes, cool grey stone with warm wood accents, soft even lighting. No people, no terrain beyond the quarry edge, no text. Single object centered on a plain white background, no shadow, no ground plane.

## 6. Ember crystal field
A single ember crystal deposit resource tile for a mobile strategy game, seen from a high three-quarter angle (about 45 degrees from above). Round footprint: a cluster of about twelve large and small six-sided crystals growing out of cracked black volcanic basalt, the crystals glowing bright orange and amber from inside with darker red bases, thin glowing lava cracks in the rock between them. Fiery, magical, valuable. Stylized hand-painted 3D game asset, chunky readable shapes, clean silhouettes. No people, no terrain beyond the rock base, no text. Single object centered on a plain white background, no shadow, no ground plane.

## 7. Ember Sanctum
A single ancient fire temple ruin for a mobile strategy game, seen from a high three-quarter angle (about 45 degrees from above). Round footprint: a raised circular stone platform with a broken ring wall of weathered dark stone blocks, four tall stone arches standing at the four sides with wide stone staircases leading down from each arch, and in the exact centre a large EMPTY round two-tiered stone dais with nothing on top. Glowing orange lava cracks running through some of the stones, scorch marks, a sacred and ancient feel. Stylized hand-painted 3D game asset, chunky readable shapes, dark grey and charcoal stone with warm orange glow accents, soft even lighting. No statues or objects on the dais, no people, no flags, no terrain around the platform, no text. Single object centered on a plain white background, no shadow, no ground plane.

## 8. Ruins (optional)
A single small ancient shrine ruin for a mobile strategy game, seen from a high three-quarter angle (about 45 degrees from above). Round footprint: a small roofless stone chapel with a broken pointed roof, surrounded by a ring of seven weathered stone pillars of different broken heights, moss and ivy on the stones, cracked paving. Stylized hand-painted 3D game asset, chunky readable shapes, soft even lighting. No people, no terrain around it, no text. Single object centered on a plain white background, no shadow, no ground plane.
