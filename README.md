# Inside The Box

A turn-based game made in Godot 4. You start as a single cell and work your way through
zones of a body — exploring, fighting, trading and evolving.

**Play in the browser:** https://bizuunas.itch.io/inside-the-box-game

## Running it

Open the folder in Godot 4, or use the batch files on Windows:

```
open_in_godot.bat   open the project in the editor
play.bat            run the game
build_exe.bat       export a Windows build
```

## How the code is organised

Around 95 KB of GDScript, split so each module owns one thing:

```
scripts/
  autoload/game_state.gd    global state as a single autoload singleton
  core/
    designed_map.gd         hand-authored map layout
    evolution_data.gd       evolution tiers and their effects
    art.gd                  sprite and tileset lookup
  combat/combat.gd          the turn-based battle system
  explore/
    base.gd                 shared exploration behaviour
    grid_world.gd           grid movement and collision
    zone_circulation.gd     the circulation zone
    zone_lung_town.gd       the lung town zone
  screens/
    main_menu.gd
    birth_certificate.gd    character creation
  ui/
    hud.gd, dialogue_box.gd, evolution_panel.gd,
    shop_panel.gd, pause_menu.gd
scenes/                     one .tscn per screen or zone
assets/                     tilesets, sprites, fonts, shaders, design docs
```

**Scenes never talk to each other directly.** Shared state lives in the `GameState`
autoload, so adding a zone or a screen does not mean rewiring the ones that already
exist. That decision is what kept the project workable once combat, the economy and the
evolution system all started touching the same data.

`assets/kita/` holds the design material — concept art, a storyboard, and flowcharts for
the core loop, the player schema, enemies and friendly NPCs.

## Known weak points

- `combat/combat.gd` is 31 KB in one file. Turn order, damage resolution, status effects
  and the enemy AI all live there and should be separated.
- There is no save system — progress is lost when the tab or window closes.
- The browser build needs cross-origin isolation headers for `SharedArrayBuffer`, which
  is why it is hosted on itch.io rather than on GitHub Pages.
