# TwinStrike: notes for the next developer

A two-player co-op rhythm game in Godot 4.8, GDScript only, for one computer or for two computers in a Tailscale network. One player is the Striker, one is the Warden, and the song keeps swapping them. Someone alone can play with a CPU partner. There is a lesson, Metronome, and three complete levels: Iron Cantor, Merry Ruin and Janus.

Read [`docs/DESIGN.md`](docs/DESIGN.md) first. It has every rule and the reason for it, and it is meant to match the code exactly. [`docs/CHARTING.md`](docs/CHARTING.md) covers writing levels. [`README.md`](README.md) has the controls.

## Commands

`godot` below is your Godot 4.8 program. The shell scripts need Bash (Git Bash is fine on Windows).

| Task | Command |
|---|---|
| **Once after cloning** | `godot --headless --path . --import` |
| Play | `godot --path .` |
| Refresh imports after adding a file or a `class_name` | `godot --headless --path . --import` |
| All tests, in parallel, about two minutes | `GODOT=/path/to/godot tools/run_tests.sh` |
| Some of them | `tools/run_tests.sh link judge` |
| Two real games playing one whole song together over a bad line | `tools/run_tests.sh twogameslong`. Takes minutes, so it is not in the usual set |
| Take pictures of the game at any beat | `godot --path . res://tests/snapshots.tscn -- out=<folder> beats=27,61.5 labels=keys level=1` (0 is the lesson) |
| Take pictures of the menus | the same with `screens=title,lobby,solo,guide,options,display,audio,controls,calibration,warning,calibrate,hear,see,measured,results,pause,severed`. `options`, `display`, `audio`, `controls` and `calibration` are the tabs of the options, `warning` asks for a calibration, `calibrate` is the screen that measures. The online pages, with a made-up partner: `online,join,calling,hosting,hostlobby,guestlobby,stopped` |
| Choose the buttons in those pictures | add `labels=pads` or `labels=keys`, `preset=modern`, `classic` or `custom`, `pad=xbox`, `ps5` or `switch`, `layout=keyboard_both` for whose buttons are on the `controls` tab, `hold=1` to hold two buttons down |
| Take those pictures with LESS FLASHING on | add `calm=1` |
| Take them with one board for both players | add `board=shared`, `letters=1` for its button letters, `ball=1` for its TIMING BALL, and `alone=1` for one person with a CPU |
| Start those pictures at a later part of the song, as in practice | add `part=2` |
| Make a program for Windows | `godot --headless --path . --export-release "Windows Desktop" build/TwinStrike.exe` (needs a `build` folder and Godot's export templates). The preset leaves the tests out |
| Render the music and sounds again | `python tools/render_audio.py`, or only one song: `python tools/render_audio.py janus` (needs numpy, and ffmpeg on PATH) |

The snapshot tool plays the level with bots, much faster than real time. Use it after any visual change: it is the quickest way to see the climax of the song.

## How it fits together

```
songs/*.json -> Chart -> BattleSim (all the rules) -> signals -> Feedback (sparks, sounds, shake)
                            ^      ^                \-> read by -> Highway, Hud, boss, Operatives (drawing)
              BeatManager --/      \-- PlayerInput x2, or BotPlayer
              (time, from the audio)
```

Online, `SharedFight` sits between the buttons and the `BattleSim` on the screen, and has two more of its own:

```
my buttons ------------> SharedFight -> truth    (all presses, in order: score, end, results)
partner's -> Online --/              \-> preview  (truth + presses not confirmed yet, never seen)
                                      \-> stage    (the one on screen, takes over the preview's state every frame)
```

| Folder | What is in it |
|---|---|
| `src/core/` | The rules. No drawing and no sound |
| `src/battle/` | Everything on screen during a fight. `battle.gd` connects it all, `boss.gd` is what all bosses share |
| `src/ui/` | Title and lobby, calibration, results, menus |
| `src/autoload/` | `Settings` (saved options), `Sfx` (sounds by name), `Online` (the connection to a partner), `Session` (who plays on what, level list, scene changes) |
| `src/online/` | What `Online` needs: `Wire` (messages to bytes and back), `NetClock` (what time it is over there), `SameGame` (fingerprints of the rules and levels) |
| `tests/` | Test suites, robots that play the levels, and the snapshot tool |
| `tools/` | The music and sound renderer: instruments, a timeline, and one Python file per song in `tools/songs/` |

The parts of `BattleSim`:

| Class | Job |
|---|---|
| `NoteSpawner` | Which notes are in play |
| `RoleManager` | Who is Striker and who is Warden **at any beat**, and every kind of swap |
| `Judge` | Which note a press belongs to, and how good it was |
| `LinkSystem` | Everything shared: Windows, Charge, Pressure, Integrity, Resonance, jams, boss health |
| `ScoreKeeper` | Combos, Link Score, Mastery, rank |

`SharedFight` is in `src/core/` too. It knows nothing about networks: it fills and reads packets, and the tests pass them around by hand.

## Rules worth keeping

- **Notes belong to roles, never to players.** Ask `RoleManager.role_at(player, beat)` or `player_for(role, beat)`. This is why a swap can happen anywhere, even one the players start themselves.
- **If a rule can be decided without looking at pixels, it goes in `src/core/`.** `BattleSim.step(time)` can play the whole song in under a second, and that is how the balance is tested. `Feedback` and the drawing code never change the game.
- **Time comes from the music.** Only `BeatManager` talks to the audio player. Everything else reads `clock.song_beat`.
- **On the same beat, press order must not matter.** Two people never press at the same instant. `is_staggered()` and `_is_finisher_beat()` in `link_system.gd` exist for this, and both have tests.
- **One button can be for both roles.** A press of it has the role `Role.EITHER`, and the `Judge` gives it to the player's own closest note in that lane. Never turn it into the role of this moment: around a swap that would be wrong.
- **Position is the player, colour is the role, and shape repeats the colour.** Player 1 is always on the left. Orange and pointing up is the Striker, blue and pointing down is the Warden. Gold only means a Window, violet only means Resonance.
- **Whatever blinks, flickers or shakes listens to LESS FLASHING.** Multiply flashes and shake by `Settings.flash_scale()`, and send blinking through `Settings.steady()`.
- **A new variable in a rules class belongs in its `copy_from()`** (or `copy()`), and in `BattleSim.fingerprint()` if it can change the result. Online play copies the whole fight every frame. The `shared` tests notice most of what is forgotten.
- **The rules may not ask for chance, the real time or the frame rate.** Two computers have to get the same answer from the same presses.
- **Never trust what comes in from the network.** `Wire.unpack()` checks the layout, `Online` checks what it means, and `SharedFight.receive()` checks presses. Refuse a bad message as a whole.
- **A swap needs a full beat of rest after it.** The chart tests check this and the other fairness rules.

## Where to change things

| To change | Look at |
|---|---|
| Damage, healing, Charge, how long things last | constants at the top of `link_system.gd` |
| Timing windows | `judgement.gd` |
| Ranks and score weights | constants at the top of `score_keeper.gd` |
| Boss health, notes, swaps, hints | the level's file in `songs/`, then **render its music again** if notes changed |
| Adding a level or a boss | the list in `docs/CHARTING.md`, under "Adding a level" |
| Buttons in a fight | `PRESETS` in `control_scheme.gd` has MODERN and CLASSIC. Ask `inputs()` for the ones in use, and `keeps_hands()` whether both roles have the same |
| The picture of a gamepad or keyboard | `device_art.gd` for everything that lights up, `src/ui/art/` for the gamepad itself. The places in the script are places in that drawing |
| Where the rows of the CONTROLS tab and the lobby are | `_place_controls()` and `_place_lobby()` in `title.gd`. `MenuList.place()` draws them |
| Buttons in menus | `ui_accept` and `ui_cancel` in the project settings. Godot 4.8 gives them no gamepad button by itself |
| An option, or its tab | `options_list.gd` for its row, its help and what left and right do, `settings.gd` for the value (`SAVED`, `LIMITS`, `apply()`) |
| The board that both players can share (the BOARD option) | `shared_board.gd`. It is a `Highway` that draws everything in the middle, and `arrange()` moves the rest of the screen. `docs/ONE_BOARD.md` has the reasons |
| Colours | `palette.gd` |
| How a hit looks and sounds | `feedback.gd` |
| What the two computers tell each other | `wire.gd` for the layout, `online.gd` for the rest. Raise `SameGame.PROTOCOL` when a message changes, or when a rule changes that isn't a constant |
| How long online play waits before it pauses or gives up | `HICCUP` in `battle.gd`, `LOST_AFTER` in `online.gd` |
| How strong the CPU partner is | `SKILLS` in `bot_player.gd` |
| What calibration measures | `tap_test.gd` for the arithmetic, `calibrate.gd` for the screen |

After a balance change, run `tools/run_tests.sh playthrough playthrough2 playthrough3`. It prints how bots of different skill do. Change the numbers in `docs/DESIGN.md` too.

## Things that will surprise you

- **2D HDR is on**, so colours in shaders are linear: 0.01 is already a visible grey. `Palette.hot()` makes a colour glow. Don't multiply colours yourself: orange turns yellow, and yellow means something else here.
- **The lettering is drawn in code** (`VectorFont`): capitals, digits and some symbols. Any other character is skipped, which is why key labels fall back to Latin letters on other keyboard layouts.
- **The first entry of `Session.SONGS` is the lesson.** It has its own balance test, because nobody should be able to lose it. The lobby opens on the level that was started last.
- **Commit the `.uid` files.** Godot uses them to find scripts.
- **Some fight buttons also mean "accept"**: A on a gamepad, Space and Enter. That is why START in the lobby has to be held (`MenuList.hold_row`), and why menus after a fight ignore input for a moment.
- **Tests and snapshots must not touch the player's files.** `Settings` only saves in a real window, the snapshot tool turns that off, and both tools point `Records.path` somewhere else.
- **A gamepad is ignored while another window has the focus** (a project setting). Without it, Godot hears a gamepad that is playing a different game, and that once changed somebody's saved options.
- **`Settings.apply()` leaves the window, V-Sync, the FPS limit and the sound card alone in tests**, because there it can't save. After a change there, try it in a real window.
- **Losing window focus pauses the fight.** When you automate the game, set `battle.pause_on_focus_loss = false`.
- **Two online games on one PC keep pausing each other**, because only one window can have the focus. The tests turn `pause_on_focus_loss` off.
- **An online fight outlives itself for a moment.** After START AGAIN the old `Battle` is still there while the screen goes dark, but `Online` is already at the next fight. Anything a `Battle` tells the partner has to ask `_is_on()` first.
- **ENet's reliable packets are too slow after a gap**: it doubles the waiting time with every try. `Online._post()` repeats important messages itself, and ENet's own way is only used for hello and goodbye.
- **Without a window there is no real sound card.** Godot's pretend one starts songs up to 93 ms late, so the two-game tests can't be strict about time. `TWIN_AUDIO=WASAPI tools/run_tests.sh twogames` uses the real one, muted, on Windows.
- **Don't edit `tools/run_tests.sh` while it runs.** Bash reads it bit by bit and gets lost.
- **Tests must not change scenes under themselves**: `Session.is_pinned` stops that, and `Session.last_request` tells you what was asked for.
- **Headless Godot sleeps between frames.** The test runner turns that down, or the scene tests would take minutes.
- "V-Sync mode Mailbox is not available" at startup is harmless. Godot falls back to normal V-Sync.
- `docs/` has a `.gdignore`, so Godot doesn't import the pictures in it.

## What has and hasn't been checked

Checked by the tests: every rule above, every script and scene, the whole level played through real keyboard and gamepad events, and two separate games that play a fight together and get the same result. Also checked in real time on one Windows 10 PC: the clock stays within about 10 ms of the audio, pausing and resuming keeps them together, and the game holds the display's 180 frames per second.

Not checked yet:

- Two people playing it. All of the balance comes from bots.
- **Online play between two computers.** It was only tested on one: two copies of the game with a pretend bad line between them (40 to 70 ms late, 8% lost, cut for seconds), and through menus with a made-up address. The real Tailscale network, the Windows firewall question and two different sound cards have not been tried.
- Real gamepads in real hands. The events were simulated, also those for changing buttons.
- How a full screen that isn't borderless behaves on computers other than one with Windows 11.
- How the music sounds to a person. It was written and mixed by numbers.
- A whole fight in an exported build. A Windows export was made, its title runs and every level loads.
- Other operating systems, other graphics cards, slow computers, and screens with another shape than 16:9.

## Commits

Commits belong to the person who makes them. Don't list AI tools as an author, co-author or contributor, and don't add "generated with" lines.
