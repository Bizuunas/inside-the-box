# Resprite Godot export compatibility report

- Exported with: Resprite ` 1.33.1.313 `
- Exported at: 2026-11-26 02:56:34 +02:00
- Document: ` "assets copy" `
- TileMapLayer count: 30
- Placed cell count: 3991

## Exported terrain sets

Indices start at 0 within each TileSet.

### ` tilesets/profile_0.tres ` — ` "assets copy · Rectangular 16×16" `

- 0: ` "border" `
  - 0: ` "border" `
- 1: ` "map" `
  - 0: ` "hole" `
  - 1: ` "rock" `

## Compatibility notices: 3


### Raster layers excluded

Raster layers are not included in Godot tilemap export.

- Source: ` "text" `
- Diagnostic code: ` [godot.layer.rasterSkipped] `

### Some terrain shapes need manual adjustment

Terrain rules were exported and can be used with Godot's terrain brush. Missing Godot neighbor patterns: 1, including the isolated-cell pattern. Godot may select approximate tiles for these shapes, including isolated cells or thin-path endpoints. Place tiles manually or configure the missing patterns in Godot if needed. Source terrain rules and placed tiles are unchanged.

- Source: ` "border / border (rect)" `
- Diagnostic code: ` [godot.terrain.incompletePatterns] `

### Multiple terrains exported with derived centers

Exported 92 source rules as 92 terrain candidates. Transition tiles share artwork and peering bits across center-terrain alternatives. Placed tiles use the most frequent non-empty terrain; ties use terrain ID order. Godot brush behavior may differ from Resprite. Source rules and placed artwork are unchanged.

- Terrain pairs without transition rules: 1.
- empty space / ` hole `: 211 of 256 binary peering combinations absent.
- empty space / ` rock `: 210 of 256 binary peering combinations absent.

Pairwise coverage does not certify center patterns or junctions of three or more terrains. Missing shapes may need manual tile placement or additional rules in Godot.

- Source: ` "world / map (rect)" `
- Diagnostic code: ` [godot.terrain.multipleTerrains] `
