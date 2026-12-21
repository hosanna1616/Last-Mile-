# LAST MILE - Style Lock (from the reference-to-game method)

Anchors (from the 5 reference images): realistic couriers (black tech jacket, teal trim, cargo pants,
backpack, watch), a 3rd-person quest HUD with round mini-map, and eight settings: city at sunset,
jungle falls, depot, river dock, helipad, night market, village, night facility.

- Palette: near-black jackets, teal (#1EC8C8) trim/UI accent, warm sunset oranges, deep night blues, jungle greens.
- Materials: PBR (StandardMaterial3D), no outlines in Cinematic mode; cel-shaded + outline only in Toon mode.
- Camera: 3rd-person orbit (Z/X, right-mouse drag), cinematic slow orbit on the title screen.
- UI: dark glass panel, teal edge, yellow MAIN QUEST line, round rotating mini-map.
- Built environments: Neon City (dusk), Jungle Falls (day, palms, waterfall), Night Facility (floodlights, patrol drone).
- Not reproduced: photoreal assets/meshes. Code-built primitives cannot match photographs;
  a real art pipeline (Blender -> glTF) is the next step for that.
