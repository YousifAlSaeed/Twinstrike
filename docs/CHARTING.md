# Charting guide

A level is one JSON file in [`songs/`](../songs) plus three audio files. The file says what the Striker plays and what the Warden plays. It never says who is playing: the swaps decide that, and the game works out the rest.

[`songs/iron_cantor.json`](../songs/iron_cantor.json) is a complete example.

**Bars and beats count from 1**, like in any music program. Bar 1 beat 1 is the very first sample of the audio. The tempo has to be constant.

## The file

```json
{
	"id": "iron_cantor",
	"title": "Overclocked Hymn",
	"boss": "IRON CANTOR",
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

- **stems**: all three must be the same length. When a role misses, its stem goes quiet until its next hit, so put the melody of each part in its own file.
- **swaps**: `kind` is `scheduled`, `emergency` or `mastery`. `warn` is how many beats of warning the players get. Notes behind an `emergency` swap stay hidden until the warning starts.
- **hints**: short coaching lines under the lanes. `for` is `S`, `W` or `both`, and `beats` is how long it stays. Capital letters only: that is all the lettering has.
- **track**: one row per bar. Leave out bars with no notes.

## Writing a bar

Each role gets one string per bar. Split it with spaces, and the number of cells sets the grid:

| Cells | Each cell is |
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

If something can't be read, the game prints the bar and the note that caused it, and carries on without it.

## Rules a chart has to follow

`tools/run_tests.sh chart` checks these for every file in `songs/`:

- One full beat with no notes after every swap.
- No hold across a swap.
- An emergency swap is at least 4 beats away from any other swap.
- A swap's warning starts after the previous swap has landed.
- At least 0.45 beats between two notes in the same lane, and 0.2 beats between any two moments on one track.
- Striker chords must be playable with one thumb on a pad: never lanes 1+4 or 2+3.
- After a Drill ends, half a beat before the Striker's next note, because the same thumb has to get there.
- Every Finisher sits inside a Window that some Parry can open.
- Neither role has much less to do than the other, more than half of all notes are played together, and each player spends at least a third of their notes in each role.

## What makes a good one

- **Write the Warden's Parry first.** Then decide what the Striker does with the time it buys.
- **A Window needs an ending.** Parry, a few Strikes, one clear gap, Finisher. The gap is what makes the Finisher feel big.
- **Give full Charge a Heavy.** It takes about 30 Striker hits to fill. Put a Heavy just before a run of Blocks, so a Breaker turns them into Parries.
- **Introduce one idea at a time.** Iron Cantor teaches a new note about every four bars, in a safe place, before it mixes them.
- **After a swap, start simple.** The player's hands are moving. Two or three plain notes, then the pattern.
- **Hide nothing important in the last beats before a swap.** Both players are reading the gate.

## Checking the difficulty

`tools/run_tests.sh playthrough` lets bots of different skill play Iron Cantor and prints how often they win. The targets are written as checks in [`tests/test_playthrough.gd`](../tests/test_playthrough.gd): a good pair always wins, an average pair usually does, beginners lose with no-fail off, and nobody wins if one role does nothing. The dials are `boss_hp` in the chart and the constants at the top of [`link_system.gd`](../src/core/link_system.gd). The file has the level's path at the top, so point it at the new song to test that one.

## Adding a second level

1. Make the three stems, put them in `audio/music/`, and write the chart.
2. Set `song_path` in [`session.gd`](../src/autoload/session.gd). There is no song select yet.
3. The boss picture is [`iron_cantor.gd`](../src/battle/iron_cantor.gd), used in `scenes/battle.tscn`. It only draws: all of the attacks come from the chart. With one boss there is no shared base class yet, so `battle.gd`, `hud.gd` and `feedback.gd` name `IronCantor` directly. Pull out a `Boss` class with `setup()`, `core_position()`, `head_position()`, `muzzle_position()` and the `ACCENT` colour when you add the second one.

The Iron Cantor music is written in code in [`tools/render_audio.py`](../tools/render_audio.py), which also turns the chart into the two role stems. **If you change a note in the Iron Cantor chart, run `python tools/render_audio.py music`** or the music will no longer match what the players press. That script is only for this song. For a new one, any music program that can export three stems will do.
