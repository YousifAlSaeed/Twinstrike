# One board for both players

SHARED can be played: OPTIONS, GAME, BOARD. It is off by default, and a try-out: only bots have played on it so far. The rest of this page is how it was chosen, and what the other ideas were.

## How SHARED works

![Two holds in one lane, a gold Window, a swap gate, and notes that save the partner](images/one-board/5_playable.jpg)

It only changes the picture. The rules, the songs and the buttons are the same, and bots get exactly the same score on both (`tests/test_board.gd`). Online, each player picks the board for their own screen.

- **One lane, two notes.** Striker notes ride a little higher and Warden notes a little lower, so a clash is one six-sided note. The buttons are cut in two the same way. If a drill and a beam are in one lane, each gets half of its width.
- **Whose is it?** Orange and pointing up is the Striker's, blue and pointing down the Warden's. The edges of the board, the name plates and the gate say who that is. If the partner is a CPU or at another computer, their notes are dim.
- **A swap** changes no note. The buttons flip over, and beforehand the next buttons are shown under each name, unless they are the same ones.
- **Gold** fills the board of both, but only Striker notes get a gold rim.
- **Resonance Holds** have an orange roof for the Striker and a blue keel for the Warden.
- **Cover notes** are in the colour of whoever has to hit them, with a thin rim in the partner's.

The price: the boss is half its size, and big words are written on top of it.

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

## Ideas for making it easier to read

Only pictures, nothing is decided. They are in `tests/board_ideas.gd`, and only the snapshot tool can turn them on, with `board=shared try=keys,fill,frame`.

| | What is wrong now | Idea A | Idea B |
|---|---|---|---|
| [Buttons](images/one-board/ideas_1_buttons.jpg) | A note covers the letter it needs. A hit is yellow for both players, and a miss is only a word far away | `keys`: letters on key caps below, Player 1's always left, Player 2's always right | `notes`: letters on the notes |
| [Switching](images/one-board/ideas_2_switching.jpg) | The letters trade places, the words of the gate run into them, and the flash is white | `fill`: the key caps fill up with the next colour | `gate`: one big bar, and words afterwards |
| [Colours](images/one-board/ideas_3_colors.jpg) | The gold floor is close to orange | `frame`: the floor stays dark, gold is around it | - |

All of them also have a wider board, targets that never flip, hits in the colour of the role, and a red cross for a miss. Hollow Warden notes were tried too. They look like empty targets, so they are gone.

## The concepts

The pictures come from the real game with real notes (Iron Cantor), with the MODERN buttons, where a lane is always the same finger.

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

- **SHARED**: all of it is done, see above.
- **WIDE**: the least new. It is today's game with the gap taken out, and the boss pays for it.
- **CLASH**: rows from top to bottom are less natural for fingers that lie from left to right. This has to be tried with real hands before anything else. Eight buttons, two hit sparks and the middle line are close together, so hits need smaller effects.
- **All**: the lesson, the hint texts, the opening card with the role, and the place where the next buttons are shown before a swap.

A fourth picture, [orange rising and blue falling](images/one-board/4_meet.jpg), is CLASH standing up. Lanes stay lanes, but each side gets half the height, the boss becomes tiny, and after a swap you look at the other half. CLASH does the same thing better.

## Take the pictures again

```
godot --path . res://tests/snapshots.tscn -- out=<folder> beats=16.55,44.6,164.2,214.3 labels=keys level=1 real=1 board=shared
```

Without `board=shared` you get two boards. The code for WIDE, CLASH and the fourth idea was only good for pictures. It is in commit `e594a93`, in `tests/one_board.gd`.
