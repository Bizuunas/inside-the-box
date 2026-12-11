# Resprite Godot export guide

- Exported with: Resprite ` 1.33.1.313 `
- Exported at: 2026-11-26 02:56:34 +02:00

## Open the map

Use Godot 4.5 or newer. Copy or extract the entire folder into an existing project, then open `map.tscn` after import. Keep the files in their relative locations. No additional plugins are needed.

## Continue editing

The package includes all placed tiles in the current frame, including tiles outside the canvas, along with tilesets and supported terrain rules. Raster layers are excluded. Tile animations are preserved.

Select a tile layer (`TileMapLayer`) in Godot to continue painting. Exported terrain rules work with the terrain brush; see the [compatibility report](compatibility_report.md) for limitations affecting this export.

## Before editing

- Some tiles need auxiliary atlases or alternative tiles. Keep these resources.
- Editing a tileset or image may affect other layers using it. Create independent resource copies before making separate changes; if editing an image, copy it too and update the reference.

## Export again

- Re-exporting overwrites generated files and does not merge your Godot edits. Back up edited scenes and resources outside the export folder first.
- Use the new export as a complete set. Do not mix old and new files or replace only the images.
- If Godot still shows old content after re-export, restart Godot.

## Layers using the same TileSet

Each tileset below lists the layers that use it. Layer paths start at `Map`.

### ` tilesets/profile_0.tres ` — ` "assets copy · Rectangular 16×16" `

- ` "Map/roaming/background" `
- ` "Map/roaming/map" `
- ` "Map/roaming/map2" `
- ` "Map/roaming/map3" `
- ` "Map/roaming/map4" `
- ` "Map/roaming/pc" `
- ` "Map/roaming/icons" `
- ` "Map/roaming/bg_edit" `
- ` "Map/roaming/border" `
- ` "Map/fight/background" `
- ` "Map/fight/map1" `
- ` "Map/fight/map2" `
- ` "Map/fight/npc" `
- ` "Map/fight/pc" `
- ` "Map/fight/action" `
- ` "Map/fight/bg_edit" `
- ` "Map/fight/icons" `
- ` "Map/fight/border" `
- ` "Map/heart_boss/background" `
- ` "Map/heart_boss/map1" `
- ` "Map/heart_boss/map2" `
- ` "Map/heart_boss/npc" `
- ` "Map/heart_boss/pc" `
- ` "Map/heart_boss/bg_edit" `
- ` "Map/heart_boss/icons" `
- ` "Map/heart_boss/border" `
- ` "Map/dialogue/background" `
- ` "Map/dialogue/portrait" `
- ` "Map/dialogue/bg_edit" `
- ` "Map/dialogue/border" `
