# Paper Plane Playground

A calm 3D paper-plane gliding game for Godot 4.4 (GDScript). A kid throws a folded notebook-paper plane from a balcony and you glide it across a golden-hour town to land softly on a target.

Everything is built at runtime from primitives, procedural meshes, generated textures and synthesized sound effects. The project imports no models. The only pictures are the small painted textures in `res://textures/` (clouds, leaves, curtained windows and shop displays, made by the scripts in `store/textures/`), and the only sound files are the five music tracks in `res://music/`.

## Open and run

1. Install **Godot 4.4** (standard build). Later 4.x versions also work.
2. In the Project Manager choose **Import**, pick `project.godot` in this folder, then **Import & Edit**.
3. Press **F5**. The main scene is `scenes/main.tscn`.

The first launch spends a second or two on "Folding the plane..." while it builds the town and textures. Sound effects are synthesized on a worker thread at the same time.

To try the touch controls on desktop, run with the user argument `--touch-ui`. In the editor, set this under *Project Settings > Editor > Run > Main Run Args*: `-- --touch-ui`. Mouse clicks then act as touches.

### Controls

| Action | Keyboard | Gamepad | Touch |
|---|---|---|---|
| Turn | A / D or Left / Right | Left stick | Drag on the left 60% of the screen |
| Pull up / dive | W / S or Up / Down | Left stick | Drag up / down |
| Gust | Space | A | Gust button |
| Half roll (left / right) | Q / E | LB / RB | Roll button |
| Throw | Enter or Space | A | "Throw the plane" |
| Pause | Esc | Start | Pause button (top right) |

## Publish to Google Play

The game is set up as a free release with no ads and no data collection. Store text, Play Console answers and step-by-step release instructions are in **[store/STORE_LISTING.md](store/STORE_LISTING.md)**. The privacy policy is **[PRIVACY.md](PRIVACY.md)**: fill in your support email and host it publicly.

Short version:

1. Open *Editor > Manage Export Templates* and download the templates for your Godot version.
2. Open *Editor Settings > Export > Android* and set the JDK 17 path and the Android SDK path.
3. Choose *Project > Install Android Build Template*. The preset builds an **AAB** with Gradle.
4. Create an upload keystore and enter it under *Project > Export > Android > Keystore > Release*.
5. Export `export/GlideHome.aab` and upload it to an Internal testing track first.

What the **Android** preset in `export_presets.cfg` already sets:

- AAB through Gradle, arm64, min SDK 24, target SDK 35
- package id `com.vashishtastudios.glidehome` (change it before your first upload if you want a different id)
- launcher and adaptive icons from `icons/`
- the VIBRATE permission only

Store graphics are in `store/`, generated from the game:

- `feature_graphic.png` (1024×500)
- `screenshots/phone_*.png` (1080×1920)
- `screenshots/landscape_*.png` (1920×1080)

The `store/` folder has a `.gdignore` file, so Godot never imports or exports it.

Platform settings applied through feature tags:

- `rendering/renderer/rendering_method.mobile = "mobile"` selects the Mobile renderer. Desktop uses Forward+.
- The shadow atlas is 2048 on mobile and 4096 on desktop. SSAO is used only on desktop at High quality. SSR, SDFGI and volumetric fog are never used.
- `window/handheld/orientation = sensor`, so the game supports both portrait and landscape. The UI stretch base switches between 1280×720 and 720×1280 to match.
- Touch UI respects the safe area on notched phones. The back button pauses the game or returns to the menu, and switching apps pauses the flight.

## Tuning the flight

All flight constants are `@export` variables on **`scenes/plane/plane.gd`** (class `PaperPlane`). Select the `Plane` node in `scenes/plane/plane.tscn` or `scenes/main.tscn` to edit them in the inspector. The defaults match the specification exactly:

- **Pitch and roll:** stall below 4.6 m/s, stall pitch -0.45, trim -0.07, input gain 0.55, pitch range -0.75..0.5, pitch damping 2.6 (3.0 while stalled), roll 0.95 at rate 3.2, turn factor 1.2, input smoothing 10.
- **Speed and sink:** gravity 9.8, drag 0.0075, speed 2.5..21, base sink 0.25 plus 0.45 per m/s below 6, ground effect under 1.8 m, flap damping 2.2. A level can raise the top speed (`top_speed`) and thin the air (`air`): the mountain uses 27 and 0.7.
- **Gusts and tricks:** +3.4 flap and +1.8 speed per gust, 3 gusts refilling one per 9 s, +0.5 gust per star, 0.66 s half roll onto one wingtip (longer while held), launch at 10.5 m/s with pitch 0.05.

Other places to tune:

- Rising air for river sink lives in `scripts/level/level_runtime.gd` (`lift_at`). Each thermal's lift is in `scenes/gameplay/thermal.gd`.
- Camera framing, damping and FOV are exported on `scenes/camera/chase_camera.gd`.
- Scoring rules are in `autoload/game.gd` (`compute_landing_score`).

## Pets on the landing spots

Smooth, rounded pets (`props/pet.gd`, built from merged primitive shapes) sit beside every flight's landing spot, just outside the landing circle, watching the middle of it (`LEVEL_PETS` in `scripts/town/town_builder.gd`; flight 5's cat watches from the river bank and comes with the lantern festival decor). The landing circles behave exactly as they did before the pets.

| Flight | Pet | Where |
|---|---|---|
| 1 | Pickle, ginger tabby cat | On the grass past the picnic blanket |
| 2 | Pepper, black-and-white collie | At the river end of the jetty |
| 3 | Smokey, grey tabby cat | In the back corner of the tower balcony |
| 4 | Bramble, beagle | On the grass beside the backpack mat |
| 5 | Snow, white cat | On the river bank, watching the lantern raft |
| 6 | Domino, tuxedo cat | By the fireplace, next to the rug |
| 7 | Biscuit, golden dog | On the floor beside his bed |
| 8 | Marshmallow, white dog | On the river bank, watching Grandpa's boat |

When you land, the pet watching that spot reacts. Cats (`props/cat`, `variant`) swish their tail, flick their ears, hop and sparkle; idle, they flick their tail tip, twitch their ears and turn their head. Dogs (`props/dog`, `variant`) wag hard, bounce and sparkle; idle, they wag gently and breathe. Pets are solid (collider kind `pet`): a plane that runs into one comes to a gentle stop ("Bumped into a pet") with no crash.

## Plane trails

`scenes/plane/plane_trail.gd` (`PlaneTrail`) draws the trail for the flying plane and the menu plane. Each wingtip leaves a soft-edged ribbon with a bright core and a wider glow. Samples are spaced by distance so the ribbons stay smooth at any frame rate, and they fade out over the style's lifetime, so the trail drifts away when the plane stops. Every style has its own particles:
- **White:** faint air wisps.
- **Rainbow:** colours that flow along the ribbons, a soft rainbow band off the tail, twinkling rainbow sparkles and soft puffs.
- **Gold:** gold ribbons with glitter.
- **Confetti:** multicolour ribbons and tumbling confetti flakes.
- **Comet:** glowing streaks and embers.

## Title screen

The menu is a torn scrapbook page: the title *Paper Plane Playground* with the subtitle *Fun paper plane flying challenges*, a photo card per flight, a yellow Play button and paper chips for the Hangar, Settings and Credits (`scenes/ui/menu.gd`). Tap a card to pick it, then Play (or tap the picked card again). Keyboard and gamepad focus picks a card directly.

Behind the page runs a live showreel: the paper plane flies the best bits of the real flights through the real town (under the stone bridge, through the Mill Lane tunnel, in the treehouse window to the library, out the classroom window, through the flower shop, room to room on Rowan Row and down Linden Lane), with a soft paper fade between clips (`REEL` in `scenes/main.gd`). The showreel plane always flies with the rainbow trail. The menu camera uses an off-centre lens so the plane shows in the open space beside the page (right in landscape, below it in portrait).

The card photos in `ui/thumbs/` are snapshots of each flight's key moment, rendered by the game itself (HUD hidden) and saved as small JPEGs. Re-capture them if a flight's look changes.

## Flying Lessons (first-flight tutorial)

The first time someone presses Play, they get **Flying Lessons** instead of Flight 1: a short, forgiving practice course from Flight 1's balcony, across Linden Lane and into the park (`levels/lessons.tres`, run as level index `Game.LESSONS` = -1). A prompt card at the top of the screen (`scenes/gameplay/flying_lessons.gd`) teaches one thing at a time and waits until the player actually does it:

1. Let it glide
2. Turn left (toward a ring)
3. Dive, then climb
4. Ride rising air
5. Use a gust
6. Turn right (into the park)
7. Land on the big circle

There is no failing. A crash puts the plane straight back in the air at the start of the current lesson, and flying past the place for a lesson without doing it does the same ("Let's try that again!"). Landing ends the lessons (no score) and goes straight on to Flight 1. "Skip lessons" on the card skips straight to Flight 1. Finishing or skipping is saved (`lessons_done`), and Settings has **Play the flying lessons again**. The keyboard and touch versions of each prompt name the right controls.

## Levels

| # | Flight | Start | Landing target |
|---|---|---|---|
| 1 | Window to the Picnic | Upstairs balcony on Linden Lane | Picnic blanket in the park |
| 2 | Under the Old Bridge | Corner balcony by the river | Fishing jetty |
| 3 | Up to the Clock Tower | Bakery roof on Market Street, through Mill Lane to the millpond | Clock tower balcony |
| 4 | Classroom Window Escape | A desk in the upstairs classroom of Linden Primary | A friend's backpack at the bus stop on Linden Lane |
| 5 | Lantern Night | The clock tower balcony, at dusk | The lantern raft on the river, past the old bridge |
| 6 | Open House Day | The treehouse by the river on Rowan Row | The cat's rug by the cottage fireplace |
| 7 | Willow Close | A treehouse at the top of Willow Close | Biscuit the dog's bed in the den |
| 8 | The Grand Tour | The roof of Skyline Apartments, north of the school | Grandpa's rowing boat on the river |

**Difficulty climbs flight by flight.** Flights 3 to 5 mix the two hardest ideas in the game: low, precise flying over water (as under the old bridge in flight 2) and threading tight openings (as in Open House Day, flight 6, the hardest). Rings and landing targets shrink as you go:

| Flight | Ring radius | Target radius | What makes it harder |
|---|---|---|---|
| 1 | 1.7 m | 2.8 m | Gentle glide over the lane |
| 2 | 1.7 m | 2.2 m | Low over the river, under the arch |
| 3 | 1.5 m (0.8 in the archway and window) | 1.8 m | A 3.4 m archway, low down the millpond under a footbridge, through a 2.6 m shop window |
| 4 | 1.4 m (0.85 indoors) | 1.5 m | Classroom, then low over the school pond under its footbridge |
| 5 | 1.3 m (1.0 under the arch) | 1.7 m | Dusk, lantern strings to go over and under, under the old bridge low over the river, onto a small raft |
| 6 | 0.95 m | 1.7 m | Room to room through windows and doors |
| 7 | 0.9 m | 1.4 m | Room to room again: down through a library, over a car in a garage, up a stairwell |
| 8 | 1.4 m (0.9 in the bandstand and under the arch) | 1.3 m | The longest flight (about 45 s): a steep dive, the length of the lane, through the bandstand, under the bridge into a small boat |

**Up to the Clock Tower:** from the bakery roof, through the Mill Lane archway (a covered passage through the west row of shops, `props/archway`). Turn right onto the millpond through a strong updraft in the bend, then make a short low glide down the water and under the wooden footbridge (`props/footbridge`). Two updrafts in a wide right turn lift you to the open upstairs window of a flower shop (`open_upstairs` on `props/shop`). You fly in the back window, through the room and out the front over Market Street. Another updraft takes you over the rooftops opposite, then you glide behind the shops into the square and past the tower's updraft to the balcony. There's no circling; every bend is wide.

**Classroom Window Escape:** warm air rises off the radiator, and the spinning ceiling fan or a closed window crashes the plane. After the window you dive into the schoolyard, skim the wildlife pond under the bunting and its little footbridge, and leave through the yard gate. Rising air over the lane lifts you back up, and you glide about 130 m down Linden Lane to the bus stop. Rings inside the classroom are smaller (`small_gate_box`).

**Willow Close:** the same room-to-room style as Open House Day, on a second garden row of open houses behind the east side of Linden Lane (`TownBuilder._willow_close()`, layouts in `props/open_house`). It takes about 6 s along the line.
- Throw from the treehouse into the library's open upstairs window, swoop down past the tall bookshelves and out the low window on the other side.
- Over the paddling pool, in through the garage's roller door, skim over the little car and out the back window.
- Through the barbecue smoke, in through the hall's garden doors under the landing, then warm air from the floor grate lifts you up the stairwell and out the upstairs window (the reverse of Open House Day's stairwell).
- Over the washing line and in through the den's garden doors to land in Biscuit's bed. Biscuit the dog (`props/dog`) sits in the middle of it.

**The Grand Tour:** the longest flight, about 450 m and 45 s, touring the whole town. Throw from the roof of Skyline Apartments (`props/apartment`, 10 storeys, north of the school) and dive steeply for about 5 s past the school through a column of rings. Then:
- Sweep onto Linden Lane and glide its length on rising air, under the bunting.
- Swoop into the park and fly right through the bandstand (in at its east side, out at the west, between the posts and under the roof).
- Climb in the rising air at the edge of the park and head back to the lane, where more rising air near the end lifts you for a steep dive to the river.
- Thread the old bridge's arch and land in Grandpa's rowing boat (`props/rowboat`), moored just past the bridge. Skimming into the boat's side counts as hopping aboard.

**Ponds:** stone-walled basins cut into the ground (`Terrain.PONDS`, built by `TownBuilder._ponds()`). Each pond has its own water level, and `Terrain.water_height()` covers the river and the ponds alike, so skips, skims, splashes and sinking air work the same everywhere. Pond edges sit on the 4 m terrain grid so the terrain mesh can leave a clean hole for them.

**Lantern Night:** the same town at dusk. The sky deepens, the sun sits low and every window and street lamp glows. You glide about 300 m down Market Street, over some lantern strings and under others. At the end of the street you swing out over the bank, drop to the river and thread the old bridge's arch, then land on a little lantern raft moored on the far side.
- Rings are hoops of paper lanterns (`gate_style = "lantern"`).
- Rising air comes from the lanterns and carries glowing sky lanterns upward (thermal style `lantern`).
- Lantern strings across the street are hazards.
- The festival decor (`decor = "lantern_festival"`) adds floating river lanterns, lantern posts along the bridge and the lantern raft. Touching the edge of the target at deck height (a raft or jetty) hops up onto it as a landing.
- `time_of_day = "dusk"` switches the lighting through `TownBuilder.set_time_of_day()`.

**Open House Day:** a flight through the nine houses of Rowan Row, a garden street behind the east side of Market Street that runs from the river up to the town square (`TownBuilder._rowan_row()`). It takes about 13.5 s along the line.
- From the treehouse by the river, in through the attic's north gable window and out the south one, in through the bedroom's open window, through the doorway into the study and out the back.
- Over the washing line, along the stairwell house's landing, over the banister and down the stairwell, out through the french doors.
- Through the greenhouse, in through the next hall's french doors, where warm air from the floor grate lifts you up the stairwell and out the upstairs window.
- Straight into the playroom upstairs, weaving between the hanging toys, then in high through the library's upstairs window and down past the bookshelves and out low.
- Through the music room past the piano and the harp, then in at the cottage's back door, through the kitchen archway onto the round rug.
- A barbecue, a swing and a paddling pool sit in the strip beside the new houses. The new houses and the treehouse were added later: `ROWAN_LEGACY_ROUTE` keeps the old route steering the tree draws, so the rest of the town didn't move.
- Open windows and inner doorways are bare frames (no swung leaves). Bonus rings in every level are violet, so they never look like the main pink route rings.
- Closed windows, greenhouse glass, hanging lamps, furniture and the banister crash the plane. Warm air rises off the bedroom radiator, the patio, the greenhouse, the hall's floor grate and the music room.
- The secret line: line up left from the attic, go through the bedroom's left window and the small hatch beside the door (the purple bonus ring, +300), then out the study's left window and in at the stairwell house's left window.
- Houses are `props/open_house.tscn` with `layout` set to `attic` (with `north_window`), `bedroom`, `stairwell`, `greenhouse`, `stair_up`, `playroom`, `library`, `music_room` or `cottage`.

### Snowpeak Mountain

The fast map: one mountain, 550 m high and about 1.9 km long, flown from the top to the bottom at up to 97 km/h.

| Flight | From | To | Length |
|---|---|---|---|
| First Tracks | The summit gate | The ski lodge deck | 1,000 m, about 46 s |
| The Ice Gorge | The lodge balcony | The frozen lake | 700 m, about 32 s |
| Twinkle Town (dusk) | The cable-car platform by the frozen waterfall | The cocoa stand | 490 m, about 27 s |
| Avalanche Express | The summit gate | The great tree in the village square | 2 km, about 100 s |

- `SnowTerrain` describes the mountain by `s` (metres down the run) and `u` (metres right of its middle). Its `LINE` is the racing line: the flags, the gaps in the forest and the flights all follow it.
- `SnowBuilder` builds it top to bottom: slalom, ski jump, forest, timber tunnel, lodge, ice gorge and cave, frozen waterfall, lake, village and square, with a moving cable car.
- **Hands off follows the slope** (`PaperPlane.follow_slope`, `neutral_pitch()`): in town a plane left alone settles into a nearly flat glide, which on a steep mountain means climbing away from the snow. Here it flies along the slope about 4 m up, and it may dive a little steeper.
- **The avalanche** (`decor = "avalanche"`, `scenes/gameplay/avalanche.gd`) lets go partway down the slalom and chases the plane to the tunnel. It is always slower than a good dive and faster than a dawdle. Getting away is worth +500. On PC a small mirror shows it coming.
- The map uses plain soft shadows and no screen-space reflections: between the ice walls those took the frame rate from about 180 to 65.
- `store/level_tools/make_snow.gd` is the script that wrote `levels/snow_1.tres` to `snow_4.tres`.

### The Toy Factory

The hard map: eight machine halls in one straight run of 1.2 km, where nearly everything moves and has to be dodged. It opens at 50 ribbons.

| Flight | From | To | Length |
|---|---|---|---|
| Clocking On | A stack of crates in the loading dock | The toy wagon | 380 m, about 28 s at 50 km/h |
| Assembly Line | The top of the first chute | The wrapping box | 400 m, about 27 s at 54 km/h |
| Night Shift (dusk) | The top of the second chute | The giant present | 370 m, about 23 s at 58 km/h |
| Rush Order | The crates | The giant present | 1,160 m, about 70 s at 61 km/h |

- `FactoryTerrain` is the floor plan (`ROOMS`), `FactoryBuilder` builds the halls and machines: shutters, stamping presses, clock wheels, paint fountains, robot arms, belts of toys, fans, lasers and gift wrappers.
- **Machines** are functions of `FactoryBuilder.clock`, which starts again with each throw, so every try meets the same factory and it can be learned. `_machine(kind, s, parts, mesh, fn)` adds one: `fn(t)` gives its place at time `t`, `parts` its exact shapes.
- **Rings never lie**: each marks a gap that is open when the plane gets there. `LevelData.pace` holds the planned times, and `_hurry()` runs the machines a little slower or faster to keep in step with a pilot who swerves wide.
- `LevelData.cruise` holds the plane at a steady speed, and with hands off it flies level (down the chutes too), so all the attention goes to dodging.
- A machine the plane has passed turns see-through, so it never blocks the camera.
- After changing a machine, plan the flights again: `store/level_tools/factory_grid.gd` writes where everything is along a flight, `plan_factory.py` finds the smoothest way through with room to spare, and `make_factory.gd` writes `levels/factory_1.tres` to `factory_4.tres`.

Each level is a `LevelData` resource in `levels/level_N.tres`. You can edit them in the inspector. Each one holds:

- launch platform and aim point
- the route `Curve3D` (handles are smoothed at runtime)
- landing pad, radius, name and par time
- thermals, bonus stars, the bonus ring and hazard lines
- `gate_radius`, the ring size (smaller indoors)

A thermal can also set `base` (start height, for example a classroom floor) and `ceiling` (where the visual column stops).

To add a level, create `levels/level_7.tres` and add its path to `LEVEL_PATHS` in `autoload/game.gd`.

## Look and atmosphere

- **Storybook pass** (`shaders/storybook_post.gdshader`, attached to the chase camera):
  - a soft warm ink outline found from depth edges, fading with distance
  - a gentle vignette and faint paper grain
- **Color grading:** a warm split-tone 3D LUT built in `TownBuilder._storybook_lut()` and used as the environment's color correction.
- **Wind** (`shaders/foliage.gdshader`, `shaders/cloth_wind.gdshader`):
  - trees, bushes and flowers sway and rustle
  - about 9,000 grass tufts bend from the base (about 3,200 on phones)
  - bunting, washing and the school flag flutter
- **Light:**
  - soft slanted sunbeams through gaps in the trees (`shaders/sunbeam.gdshader`)
  - a sun glow on the horizon
  - warmer haze toward the sun
- **Water** (`shaders/water.gdshader`):
  - a reflection probe over the river captures the bridge, banks and houses, and re-captures at dusk
  - desktop High adds screen-space reflections
  - twinkling glints appear only where light reaches, so they respect shadows and also shine under the festival lights
- **Quality levels:**
  - Low turns off the outline, sunbeams and grass
  - Medium and High enable everything
  - SSR runs only on desktop High

## Sliding landings

A gentle belly touch on a flat surface makes the plane slide instead of crumple. This covers the ground, floors, balconies, flat roofs and the bridge deck: anything flatter than about 32°, met at under 25° (`slide_max_angle`), as long as the plane isn't diving nose-first.

- **Slide length:** about the touchdown speed divided by 2 m/s (`slide_friction`). Touching down at 9 m/s slides about 4 m.
- **Onto the target:** it's a landing. Once on the target it settles faster (`pad_friction`).
- **Scoring:** accuracy is measured where the plane comes to rest. Softness uses the first touch, so landing short and sliding to the center scores the same as landing there directly.
- **Into something:** a normal crash.
- **Off an edge:** the plane is flying again.
- **Stops before the target:** "Touched down short", without the crumple.
- **Steep or nose-first hits** still crash.

## Water: skip, skim, splash

How the river reacts to a touch (all tunable in the Water group on `Plane.gd`):

- **Skip:** a fast, flat touch (over 8 m/s and under 15°) bounces the plane back up like a stone. It keeps 70% of its speed, gets a small upward pop and a spray, and "Skip!" shows. Another skip is possible once the plane climbs about 1 m clear of the water.
- **Skim:** a slower gentle touch, or a second dip without climbing away, skims on the belly with a small wake. Water is grabby (`skim_friction`), so this lasts about 1–1.5 m. Skimming onto the bank becomes a normal slide. Otherwise the plane stops "Soaked!" and settles into the water, without the crumple or shake.
- **Splash:** a steep or nose-first touch is a crash, "Splash! Into the river".

## Collisions (what counts as a hit)

The rule: you only crash when the plane visibly touches something.

- **Plane:** a 0.2 m ball at its center (`collision_radius` in `plane.gd`), swept along its path every tick so it can't skip through thin walls.
- **Strings** (bunting, washing, lanterns, rope lines) are only what you see:
  - **The thin rope:** about 9 cm below the plane's center up to 6 cm above it counts as touching. Passing 10 cm above the rope is safe.
  - **Hanging items:** each pennant, shirt, sheet and lantern by its own shape. Flying into a flag tangles you, and the gaps between flags are really gaps.
- **Buildings and props:** every collision shape is the same size as what's drawn or slightly smaller, never bigger. This covers:
  - roof slabs with their eaves
  - porch posts and roofs, with the open space under them flyable
  - awnings as thin canvas
  - lamps as a pole and head
  - swings and the climbing frame as bars
  - the bus shelter with an open front
  - pendant lamps and the chandelier by their actual shapes
- **On a crash,** a bright burst appears at the exact point of contact.
- **Collision view:** press **F3** (or Settings > Testing in test builds) to draw every collision shape:
  - orange: walls and props
  - green: landing pads
  - red: strings and their hanging items
  - white: the plane's ball

  This helps when checking a new map.

## Hangar (plane customization)

The Hangar lets players change the plane's paper, wingtip trail and wing sticker. Its preview shows the plane flying gentle figure-eights against a little patch of sky, using the same trail (ribbons and particles) as in a flight. These are looks only, so flight behavior and level balance never change. Items unlock from the total number of ribbons earned across all flights (up to 18):

- **Papers:** Notebook (free), Graph paper (2), Red origami (4), Newspaper (6), Old map (8), Sky blue card (10), Polka dot (12)
- **Trails:** Classic white (free), Rainbow ribbon (3), Gold sparkles (5), Confetti (7), Comet glow (9)
- **Stickers:** Gold star (free), Heart (1), Smiley (2), Lightning (6), Lucky 7 (11)

The catalog and unlock thresholds are in `scripts/cosmetics/cosmetics.gd`. Paper and sticker textures are generated in `scripts/core/tex_gen.gd`. The result screen announces new unlocks.

## Settings, tips and accessibility

- **Settings** (from the menu or pause screen), with a **Reset to defaults** button:
  - Music, Effects and Wind/birds volume
  - graphics quality (Low, Medium, High)
  - steering sensitivity
  - invert climb and dive
  - vibration (phones)
  - flight tips
- **Flight tips:** one-time hints on the first flights:
  - steering
  - climbing costs speed
  - rising air
  - gusts
  - how to land

  Turning tips back on in Settings shows them again. A "Too slow!" warning appears before every stall.
- **Credits:** includes the Godot Engine license notice that publishing requires.

At runtime the game places seven stars along the route, pink rings about every 14 m, and the dotted flight line. It also removes trees near the first route segments and the pad.

## Project layout

```
autoload/        Settings (platform, input map, safe area), Game (state, levels, scoring, save), Audio (synth)
scenes/main.*    Main flow: loading, menu, intro, throw, flight, result, pause
scenes/town/     town.tscn -> scripts/town/town_builder.gd (fixed seed 20261013)
props/           One scene per prop: house, shop, civic building, clock tower, bridge, fountain,
                 bandstand, jetty, picnic blanket, cafe table, car, school, backpack mat,
                 open house (walk-through houses of Rowan Row), footbridge, archway (Mill Lane)
scenes/plane/    Plane scene, flight model, procedural paper dart
scenes/kid/      The kid who throws the plane
scenes/gameplay/ Thermal, Star, Gate (ring), LandingPad, HazardLine (bunting / washing / rope)
scenes/ambient/  Birds, butterflies, ducks, pedestrians, cyclists, drifting petals and motes
scenes/ui/       HUD, TouchControls, Menu, LevelIntro, Result, Pause, Hangar, SettingsMenu, Credits
scripts/core/    MeshBuilder, TexGen (generated textures), Mats, PropMeshes, Batcher (MultiMesh), Prop
scripts/level/   LevelData resource and LevelRuntime
scripts/cosmetics/ Paper, trail and sticker catalog
icons/           App icons (SVG sources plus Android PNGs)
store/           Play Store listing text and generated store graphics (ignored by Godot)
shaders/         Water, thermal shimmer, pad light beam
levels/          level_1.tres ... level_3.tres
```

Saves go to `user://save.cfg`: best score and ribbons per level, unlocked levels, Hangar choices, seen tips and whether the flying lessons are done. Settings go to `user://settings.cfg`.

## Swapping in real models

- **Prop scenes** (`props/*.tscn`, the kid, the plane's `Visual` node, stars): add a child named **`Model`** with your imported model. The procedural build is then skipped, and colliders are still created so gameplay keeps working.
- **Small repeated props** are drawn with MultiMesh: pickets, flowers, bushes, hedges, tree canopies and trunks, windows, shutters, flower boxes, lamps, mailboxes, benches, reeds, rocks, bunting flags. To replace one, save a scene at `res://props/overrides/<kind>.tscn` containing a `MeshInstance3D` (for example `canopy.tscn` or `lamp.tscn`). `PropMeshes` picks it up automatically. The kind names are listed in `scripts/core/prop_meshes.gd`.

## Fonts

The UI uses Caveat Brush (handwriting), Newsreader (serif body) and Barlow Condensed (UI numbers). These are SIL Open Font License fonts. Put the font files in `res://fonts/` with these names:

- `CaveatBrush-Regular.ttf`
- `Newsreader-Regular.ttf` or `Newsreader.ttf`
- `BarlowCondensed-SemiBold.ttf` or `BarlowCondensed-Medium.ttf`

Include each font's `OFL.txt` alongside it. If a file is missing, `scripts/ui/ui_kit.gd` falls back to similar system fonts, such as Segoe Print, Georgia and Arial Narrow, or casual, serif and sans-serif-condensed on Android.

## Landing and rising air

- **Touchdown rule:** the plane touches down only when it reaches the pad surface: within 0.3 m above the pad top and within the pad radius + 0.4 m. You can glide over the pad and settle near the center for a better accuracy score. The threshold is `TOUCHDOWN_HEIGHT` in `scripts/level/level_runtime.gd`.
- **Thermals:** each column shows a golden shimmer, bright rising sparkles and a swirl of leaves spiralling upward. Flying into one plays a soft whoosh and gently lifts the camera.

## Verified

- All scripts and scenes load without errors in a headless check.
- A test autopilot that steers along the dotted line and settles onto each pad lands all eight levels with the flight constants unchanged:
  - Level 1: about 10 s, 0.5 m from the center
  - Level 2: about 7.3 s, including the +500 bridge ring
  - Level 3: about 30 s, through Mill Lane, under the millpond footbridge and through the flower shop
  - Level 4: about 12 s, from the classroom under the pond bridge to the bus stop
  - Level 5: about 35 s, from the clock tower under the old bridge to the raft
  - Level 6: about 7 s, room to room
  - Level 7: about 6 s, treehouse to the dog's bed
  - Level 8: about 45 s, Skyline Apartments to Grandpa's boat
- Screenshots were checked in landscape and portrait, for every flight and for the Hangar, Settings and Credits screens.
