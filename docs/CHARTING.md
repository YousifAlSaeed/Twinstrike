# Charting guide

A level is one JSON file in [`songs/`](../songs) plus three audio files. The file says what the Striker plays and what the Warden plays. It never says who is playing: the swaps decide that, and the game works out the rest.

There are four complete examples: [`metronome.json`](../songs/metronome.json), the lesson and the easiest to read, [`iron_cantor.json`](../songs/iron_cantor.json), [`merry_ruin.json`](../songs/merry_ruin.json) in 3/4 time, and [`janus.json`](../songs/janus.json), the fast one.

**Bars and beats count from 1**, like in any music program. Bar 1 beat 1 is the very first sample of the audio. The tempo has to be constant.

## The file

```json
{
	"id": "iron_cantor",
	"title": "Overclocked Hymn",
	"boss": "IRON CANTOR",
	"hall": "cathedral",
	"difficulty": 2,
	"about": "A CHURCH ORGAN THAT WOKE UP ANGRY. A GOOD PLACE TO START",
	"bpm": 126,
	"beats_per_bar": 4,
	"bars": 67,
	"boss_hp": 4400,
	"stems": { "backing": "res://...", "striker": "res://...", "warden": "res://..." },
	"phases": [ { "bar": 5, "name": "HANDSHAKE" } ],
	"swaps":  [ { "bar": 21, "beat": 1, "kind": "scheduled", "warn": 8 } ],
	"hints":  [ { "bar": 6, "beat": 1, "beats": 6, "for": "W", "text": "DIAMOND = PARRY. HIT IT CLEAN" } ],
	"track":  [ { "bar": 7, "S": ". 2s 3s 2s", "W": "2p:7 . 3b ." } ]
}
```

- **hall**: the room behind the fight: `cathedral`, `fairground` or `storm`. **difficulty** (1 to 5) and **about** are shown in the lobby.
- **lesson**: `true` if the level teaches the game. It can't be lost, and its hints are shown even when hints are turned off.
- **stems**: all three must be the same length. When a role misses, its stem goes quiet until its next hit, so put the melody of each part in its own file.
- **swaps**: `kind` is `scheduled`, `emergency` or `mastery`. `warn` is how many beats of warning the players get. Notes behind an `emergency` swap stay hidden until the warning starts.
- **hints**: short coaching lines under the lanes. `for` is `S`, `W` or `both`, and `beats` is how long it stays. Give people a second for every 16 characters. Capital letters only: that is all the lettering has.
- **track**: one row per bar. Leave out bars with no notes.

## Writing a bar

Each role gets one string per bar. Split it with spaces, and the number of cells sets the grid:

| Cells in 4/4 | Each cell is |
|---|---|
| 4 | a quarter note |
| 8 | an eighth |
| 12 | an eighth-note triplet |
| 16 | a sixteenth |

A cell is `.` for a rest, or a note: the **lane** (1 to 4), then a **letter**, then sometimes a **length in beats**. Put `+` between two notes to play them together, like `1s+2s`.

| Striker | Note | Warden | Note |
|---|---|---|---|
| `2s` | Strike | `2b` | Block |
| `2h` | Heavy | `2p:7` | Parry. Its Window stays open for 7 beats |
| `2d:3` | Drill, held for 3 beats | `2g:3` | Brace, held for 3 beats |
| `2f` | Finisher | `2r>3` | Redirect: catch in lane 2, throw half a beat later in lane 3 |
| `2c` | Cover, protects the Warden's lane 2 | `2c` | Cover, protects the Striker's lane 2 |
| `2R:4` | Resonance Hold, 4 beats | `2R:4` | Resonance Hold, 4 beats |
| `1T` | the final hit of the song | `1T` | the final hit of the song |

`R` and `T` need a partner on the same beat of the other track. The lanes can differ.

In 3/4 time, 3 cells are quarter notes, 6 are eighths and 12 are sixteenths.

If something can't be read, the game prints the bar and what is wrong with it, and carries on without it.

## Rules a chart has to follow

`tools/run_tests.sh chart` checks these for every file in `songs/`:

- No notes for one full beat after every swap, and for at least 0.45 seconds. At 175 BPM that means a beat and a half.
- No hold across a swap.
- An emergency swap is at least 4 beats away from any other swap.
- A swap's warning starts after the previous swap has landed.
- At least 0.45 beats between two notes in the same lane, and 0.2 beats between any two moments on one track.
- Striker chords must be playable with one thumb on a pad with CLASSIC buttons: never lanes 1+4 or 2+3.
- After a Drill ends, half a beat before the Striker's next note, because the same thumb has to get there.
- Two Striker notes less than 0.19 seconds apart must be on buttons next to each other: never 1 and 4, or 2 and 3. One thumb can roll from A to B, but it can't jump from A to Y that fast.
- Every Cover has something to protect: a note in that lane of the other track within the next 4 beats, before a swap.
- Every Finisher sits inside a Window that some Parry can open.
- Neither role has much less to do than the other, more than half of all notes are played together, and each player spends at least a third of their notes in each role.

## What makes a good one

- **Write the Warden's Parry first.** Then decide what the Striker does with the time it buys.
- **A Window needs an ending.** Parry, a few Strikes, one clear gap, Finisher. The gap is what makes the Finisher feel big.
- **Give full Charge a Heavy.** It takes about 30 Striker hits to fill. Put a Heavy just before a run of Blocks, so a Breaker turns them into Parries.
- **Introduce one idea at a time.** Metronome and Iron Cantor bring in a new note about every four bars, in a safe place, before they mix them.
- **After a swap, start simple.** The players are changing jobs, and some of them move their hands. Two or three plain notes, then the pattern.
- **Hide nothing important in the last beats before a swap.** Both players are reading the gate.

## Checking the difficulty

`tools/run_tests.sh playthrough` lets bots of different skill play Iron Cantor and prints how often they win. `playthrough2` and `playthrough3` do the same for the other levels. The targets are written as checks in [`tests/test_playthrough.gd`](../tests/test_playthrough.gd): a good pair always wins, beginners lose with no-fail off, and nobody wins if one role does nothing. How often an average pair should win is set for each level. The main dial is `boss_hp` in the chart. The constants at the top of [`link_system.gd`](../src/core/link_system.gd) change every level at once.

**Count the Charge.** The Striker needs about 100 points to fill it: 3 for a hit, 5 for a Finisher, 10 for a Redirect. A Heavy that comes a few hits too early is a wasted Breaker, even for perfect players.

## Adding a level

1. Write the chart in `songs/`, and add its path to `SONGS` in [`session.gd`](../src/autoload/session.gd). It shows up in the lobby.
2. Make the three stems and put them in `audio/music/`. Any music program will do, as long as the tempo is constant. The chart tests compare the notes with `audio/music/rendered_from.json`, which only the renderer in `tools/` writes, so leave your level out of that check in `tests/test_chart.gd` if its music comes from somewhere else.
3. Draw a boss: a script that extends [`Boss`](../src/battle/boss.gd), added to `SCRIPTS` in that file under the chart's id. It sets its colour and its cracks, and draws itself. Everything a boss does in a fight comes from the chart. Until you have one, the level borrows Iron Cantor.
4. If it needs a room of its own, add the name to `HALLS` in [`chart.gd`](../src/core/chart.gd) and a branch to [`backdrop.gdshader`](../shaders/backdrop.gdshader).
5. Give it a balance test and a scene test: copy `tests/test_playthrough_3.gd` and `tests/test_fullsong_3.gd`, and add them to `tests/test_runner.gd` and `tools/run_tests.sh`.

### Music written in code

The songs here are Python programs in [`tools/songs/`](../tools/songs). They use the instruments in [`synth.py`](../tools/synth.py) and the timeline in [`score.py`](../tools/score.py), and [`stems.py`](../tools/stems.py) turns the chart into the two players' parts. **If you change a note in one of these charts, render that song again**, or the music will no longer match what the players press. The chart tests notice when you forget:

```
python tools/render_audio.py janus
```

The tempo has to divide 2,646,000 (44,100 samples × 60 seconds), so that every beat starts exactly on a sample. 126, 140, 144, 150, 168, 175 and 180 all work.
