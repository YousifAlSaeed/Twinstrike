# One board for both players: concepts

An idea that is being looked at, not a part of the game. The pictures come from the real game with real notes (Iron Cantor), but nobody has played on these boards yet. All of them assume the MODERN buttons, where a lane is always the same finger.

## Do the notes get in each other's way?

Measured with `godot --headless --path . --script res://tests/board_clash.gd`, at the normal note speed. A clash is a Striker note and a Warden note in the same lane at the same time.

| Song | Notes | Notes in a clash | Beats where both play | Of those, with a clash |
|---|---|---|---|---|
| Metronome (lesson) | 183 | 110 (60%) | 81 | 55 (68%) |
| Iron Cantor | 346 | 120 (35%) | 129 | 58 (45%) |
| Merry Ruin | 374 | 162 (43%) | 136 | 79 (58%) |
| Janus | 470 | 172 (37%) | 177 | 82 (46%) |
| **All** | **1373** | **564 (41%)** | **523** | **274 (52%)** |

Every clash is on exactly the same beat. There is not one near miss, and no note inside the other role's hold. Eight more pairs are shared notes (Resonance, Twin Strike) in the same lane, which are one note for two people anyway.

So plain notes on top of each other don't work, but it is enough to solve one case: two notes at the very same spot. Striker notes point up and Warden notes point down, so together they make one six-sided note. No song has to be written again.

## The concepts

| | Today | 1 SHARED | 2 WIDE | 3 CLASH |
|---|---|---|---|---|
| Picture | [open](images/one-board/0_before.jpg) | [open](images/one-board/1_shared.jpg) | [open](images/one-board/2_wide.jpg) | [open](images/one-board/3_clash.jpg) |
| What it is | Two boards | Four lanes, all notes in them | Eight lanes, four each | Four rows, notes come from the left and the right |
| My side, your side | Yes | **Gone.** Only colour and shape say whose a note is | Yes | Yes |
| After a swap | The boards change colour | The notes stay as they are. You read the other colour | The halves change colour | The halves change colour, and two gates close in on the middle |
| Without colour | Shape, and the side | Shape alone | Shape, and the side | Shape, and the side |
| Room for the boss | All of it | About half its size, and notes start on top of it | The same as SHARED | About 70% of its size, and nothing in front of it but words |
| New notes for songs | - | No | No | No |
| Rules in `src/core/` | - | No change | No change | No change |
| Online | - | Could dim the partner's notes | Could dim the partner's half | Could dim the partner's half |

What else would have to be done:

- **SHARED**: a violet Resonance Hold in two different lanes doesn't show whose is whose. A gold Window fills the board of both, although it only matters to the Striker. Cover notes (one role's shape with the other's rim) need a new look. Twin Strike lightning has nowhere to jump, but the six-sided note says the same thing better. The third of the four main rules in [`DESIGN.md`](DESIGN.md) would have to go.
- **WIDE**: the least new. It is today's game with the gap taken out, and the boss pays for it.
- **CLASH**: rows from top to bottom are less natural for fingers that lie from left to right. This has to be tried with real hands before anything else. Eight buttons, two hit sparks and the middle line are close together, so hits need smaller effects.
- **All**: the lesson, the hint texts, the opening card with the role, and the place where the next buttons are shown before a swap.

A fourth picture, [orange rising and blue falling](images/one-board/4_meet.jpg), is CLASH standing up. Lanes stay lanes, but each side gets half the height, the boss becomes tiny, and after a swap you look at the other half. CLASH does the same thing better.

## Take the pictures again

```
godot --path . --position 4000,0 res://tests/snapshots.tscn -- out=<folder> beats=16.55,44.6,164.2,214.3 labels=keys level=1 real=1 board=clash
```

`board=` is `shared`, `wide`, `clash` or `meet`. Without it you get the normal game. `mine=1` dims the partner, as it could look online. The code is in `tests/one_board.gd`, which the game never loads. In `src/battle/` some fixed places became variables with the same values.
