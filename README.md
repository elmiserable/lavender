# Lavender & the Hush

A single-player 2D top-down game with elemental combat: one base that grows,
and a handcrafted world you travel through a map. Made with [Godot 4.7](https://godotengine.org) (free, MIT licence)
and GDScript.

## What's in it so far
- **A base you build up freely**: you arrive in a small clearing among
  overgrown ruins. In building mode you place, move and remove things where
  you like, in steps of half a tile: green fits, red doesn't, with the reason.
  Nothing overlaps and every door stays reachable. The first building, the
  decoration maker, needs the person from the forest and 9 wood; it opens the
  lake and makes paving, fences (they join up by themselves), benches,
  lanterns and statues. Removing a decoration gives back all it cost, and
  the ruins can stay, move or go. Clearing forest twice turns the clearing
  into a village and then a city, and the village opens the hills.
- **A world map** at the map table: pick a place, see who is to be found and what
  it gives, and go. So far a forest, a lake, hills, and the practice ground
  (the old test map: a cottage, dummies, a campfire, a pond and wind). A post
  where you arrive takes you home.
- **People and resources**: each place holds one special Hush, with a warm
  light shining out of it. Clear the Hush around it and the person inside is
  free and waits for you in the base. The places, people, buildings and
  amounts are placeholders.
- **Gathering with the elements**: wood gives in only to air, stone only to
  earth, clay only to water and metal only to fire. Each lies right beside its
  element: dead trees and logs in windy clearings, clay in the lake's banks,
  ore around fires that light themselves again. Small piles give 3, big
  sources 6. What you break bursts into
  shiny little blobs that bounce and then fly to you, wherever you are; every
  catch in a row sounds a step higher. A small sign shows the element when you come close and shakes if
  you use another. Burnt logs are lost. Everything is back on the next trip.
  It works with every attack an element has, so there is no extra button.
- **Saved by itself** the moment something changes (`user://progress.json`,
  in a browser its own storage). "Start over" on the map wipes it.
  Saves from when there were three fixed houses get their full cost back.
- A loading screen with the game's name over a lavender field full of Hush
  (`tools/art/title.py`); on the web it has a progress bar
  (`tools/web_shell/loading.js`).
- A camera that shows about 12 tiles top to bottom (pixel-sharp on any
  screen), leans ahead where you're going, leans into attacks, shifts to
  keep nearby enemies in view, shakes and zooms in a touch on big hits, and
  stays inside the map (`scripts/camera_rig.gd`).
- Depth effects: objects sort by height on screen, and trees turn
  see-through when you walk behind them.
- **Light and shade**: a warm low sun over cool shade. Everything throws a
  long shadow that falls across whatever it lands on, clouds drift over,
  fires and fire attacks light up their surroundings (on a computer the
  biggest few also throw flickering shadows), and lights pick out
  the shape of each thing (normal maps, made by `tools/art/normals.py`).
  Water mirrors what stands beside it and ripples where something hits it.
- **Things have weight**: crates, barrels, rocks and boulders can be pushed
  by walking or dashing into them, attacks throw them around, and crates and
  barrels break. Trees and walls stop what flies into them; trees shake
  and lose leaves.
- **Elements act on the world** (first guesses, to be tuned): fire spreads
  through grass and always burns out, wind drives it on, water
  runs into puddles and puts fire out with a burst of steam, earth smothers
  it. Wet things don't burn. Burnt grass grows back in half a minute.
- Tall grass that bends in the wind, parts around whoever walks through it
  and lies flat under a gust.
- Footsteps that fit the ground, wind, water and fire you can hear around you,
  and rumble on a controller or a phone.
- Extras such as reflections and fire shadows step down by themselves
  when a device can't keep up (`scripts/light/quality.gd`).
- Phones draw a lighter picture: at most 1.5 pixels per page pixel instead of
  every one the screen has (`tools/web_shell/pixels.js`).
- The game runs at the same speed at any frame rate, also while a phone
  switches between 60 and 120 (`run/delta_smoothing` is off in
  `project.godot`; leave it off).
- A speed readout: frames per second, slowest frame, picture size. On a phone
  a second press draws every pixel, to compare.
- A player with a real skeleton under the pixels: `tools/art/rig.py` turns
  poses into pixel art from any angle, `tools/art/character.py` holds his
  face and poses. He turns through 8 directions, runs, walks, strolls, skids to a
  stop, breathes, blinks, and keeps his guard up for a moment after a fight.
  Movement (`scripts/player.gd`) eases in and out; `scripts/player_visual.gd`
  picks the animation, with steps matched to the ground covered.
- A **dash** (short burst of speed with a cooldown).
- **Combat prototype** (element idea): four stances, earth, water, fire
  and air, that you switch between. Each stance gets three attacks: light,
  AoE and heavy.
  - Earth (done, works anywhere): light = spray dry dirt in a cone that stuns
    for a second; AoE = slam the ground, damaging and stunning
    everything around you; heavy = a nearby boulder lifts off and flies at the enemy (it
    lies where it lands and can be thrown again). With no boulder near, a
    rock is ripped out of the ground beside you and flung at the enemy; this
    chains into a 3-step combo (the third rock is a big one).
  - Light attacks chain: press light again quickly for a 3-step combo
    (steps 1 and 2 sweep from alternate sides, step 3 is a bigger finisher).
    Pips under the player show the step.
  - Water, fire and air only work near their source (water, a fire, inside
    wind) and so far only have their light attack.
  - A combat test area in the practice ground, south-west of where you arrive: three training dummies,
    a small pond, a campfire, boulders, crates, barrels and a
    patch of wind.
- **Simple Hush enemies**: people taken over by the lavender. Dusty
  lavender bodies (hunched, standing, crawling) whose ragged outline never
  holds still, with suffering faces. They only wander for now and never attack.
  You can hit, push and stun them; at zero health they fall apart into dust.
  Five of them drift around the combat test area.
- "Magical martial arts" feel: every attack is a small step forward, and
  whatever it hits is knocked back by exactly the same distance (Hush
  creatures slide back, dummies rock back on their post). Hits freeze the
  game for a split second (hit-stop) and nudge the camera.
- Hit feedback: the character strikes martial arts poses (alternating
  palm strikes, a double palm for the combo finisher, a fist to the ground for
  the slam, both arms up to lift rocks by mind), and his hands leave streaks
  in the element's colour. Every swing whooshes, every hit has its element's
  sound (earth crunch, water splash, fire crackle, air gust; big hits add a
  deep boom), and an attack with no element nearby fizzles. Hit Hush squash
  flat, lean away from the blow, stop for a moment and spray dust out of
  their back.
- Controls (all three work at once, the game follows whatever you touch last):
  - Keyboard + mouse: WASD / arrows to move, mouse to aim. Light = left click
    or J, heavy = right click or K, AoE = F / L / middle click.
    Stance: 1-4, Q / E or the mouse wheel. Space to dash,
    hold C to walk instead of run. E (or Enter) uses the thing in front of you while its
    prompt shows. On the map: A / D, E to go, Esc to close, or click. F3 shows the speed readout.
    Building: B opens and closes, mouse or WASD to move, wheel or Q / E to
    choose, left click or Enter to place or pick up, right click or Delete to
    remove, Esc to cancel.
  - Controller: left stick to move (tilt a little to
    walk), right stick to aim (light aim assist).
    Light = X (or RT), heavy = Y, AoE = B. Stance: D-pad (down
    earth, left water, right fire, up air) or LB / RB. A to dash, or to use
    the thing in front of you while its prompt shows. On the map: stick or
    D-pad, A to go, B to close.
    Building: Start opens and closes, left stick, LB / RB to choose, A to
    place or pick up, X to remove, B to cancel.
    View / Select shows the speed readout.
  - Touch: left half of the screen is a joystick (drag a little to
    walk). Bottom right: LIGHT,
    HEAVY (tap = the way you face with aim assist, or drag out to aim and
    let go) and AOE; USE appears beside something you can use; tap places and
    buttons on the map; stance buttons up the right edge; DASH;
    FPS in the top right corner shows the speed readout.
    Building: BUILD (only in the base), drag to move (it floats above your
    finger), tap a thing to pick it up, tap the bar to choose; PLACE, REMOVE,
    CANCEL and DONE.
    Always landscape: held upright, the game is drawn sideways, and on Android
    the first tap also goes fullscreen and locks landscape
    (`tools/web_shell/landscape.js`).
- Automatic tests (GUT) that run without a screen.
- Builds for Windows (.exe) and the web (plays in a phone browser).

## Where things live
| Folder | What it's for |
|---|---|
| `scenes/` | The game's building blocks (`main.tscn` is the world, `player.tscn` the player) |
| `scripts/` | The code. `player.gd` = movement and dash, `world.gd` = builds the map and places objects, `camera_rig.gd` = camera, `touch_controls.gd` = phone controls, `game_input.gd` = keyboard/gamepad keys |
| `scripts/base/` | The base and the trips. `regions.gd` = every place on the map, `placeables.gd` = everything you can place and its cost (change numbers here), `base_land.gd` = the three sizes of the base, the ruins and the forest, `placement.gd` = the rules of what fits where, `base_builder.gd` = puts it all on the ground, `progress.gd` = what you have achieved, and saving, `interactable.gd` = things you can use, `resource_source.gd` = dead trees, rock faces, clay banks and ore veins, `need_sign.gd` = the element sign over them, `resource_drop.gd` = the blobs that fly to you |
| `scripts/world/region_layout.gd` | Turns a place's entry in `regions.gd` into land, trees and what you came for |
| `scripts/ui/world_map.gd`, `goal_panel.gd` | The map screen; resources, goal, prompts and banners |
| `scripts/combat/` | Combat. `elements.gd` = the elements, their numbers and the "which source is near" rule; `player_combat.gd` = aiming and attacking; `projectile.gd`, `fx.gd` = what flies and the effects; `training_dummy.gd`, `boulder.gd`, `campfire.gd`, `wind_zone.gd` = things in the test area; `hush_enemy.gd` = the simple Hush enemy |
| `scripts/light/` | How things look lit: `look.gd` = shared materials and "give this a shadow / a reflection", `sun_light.gd` = colours of sun and shade, `glow.gd` = lights from fires and attacks, `meadow.gd` = moving grass, `water_fx.gd` = ripples, `quality.gd` = what to switch off on slow devices |
| `scripts/physics/` | How things behave: `element_field.gd` = fire and water on the ground, `loose_body.gd` = things you can push and break, `forces.gd` = what each attack does to its surroundings, `afflictions.gd` = being wet or on fire, `debris.gd` = splinters, sparks, drops and leaves |
| `scripts/ui/hud.gd` | The corner panel (element in reach, control hints) |
| `scripts/ui/speed_readout.gd` | How fast the game runs on this device |
| `scripts/world/dual_grid.gd` | Auto-tiling: rounded edges for water, soil and paths from 16 tiles each |
| `scripts/props/` | Objects. `prop_library.gd` is the list of every object (picture, shadow, collision); add a line there to add a new object |
| `shaders/` | Small GPU effects: sun and shade, shadows, reflections, water, moving grass, cloud shadows, vignette |
| `scripts/audio/sound.gd`, `sfx/` | Sound effects (the "Sound" autoload). All sounds are made by `tools/audio/build_sfx.py`, no recordings; WAV because the web engine has no ogg/mp3 |
| `art/` | Pixel art (16×16 tiles). All of it is generated by `tools/art/` |
| `tools/art/` | Python scripts that draw every picture in `art/`. Change a colour in `pixel.py` and run `python3 tools/art/build_all.py` to restyle the game |
| `tests/unit/` | Automatic tests |
| `addons/gut/` | The test tool (GUT), free and open source |

## Running it yourself (on a computer)
1. Download Godot 4.7.2 (standard, not .NET) from godotengine.org.
2. Open Godot, choose **Import**, pick this folder's `project.godot`.
3. Press **F5** (or the ▶ play button).

## Tests and builds from the command line
```
godot --headless --path . --import
godot --headless --path . -s addons/gut/gut_cmdln.gd            # run tests
godot --headless --path . --export-release "Windows" build/windows/LavenderAndTheHush.exe
godot --headless --path . --export-release "Web" build/web/index.html
```
Every push to `main` does all of this automatically on GitHub
(see `.github/workflows/build.yml`) and updates the web version online.
