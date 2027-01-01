# One board for both players

SHARED can be played: OPTIONS, GAME, BOARD. It is off by default, and a try-out: only bots have played on it so far. The rest of this page is how it was chosen, and what the other ideas were.

## How SHARED works

![One line, targets without letters, and a gold Window](images/one-board/6_one_line.jpg)

The [first version](images/one-board/5_playable.jpg) had letters on the buttons, and orange notes were higher than blue ones.

It only changes the picture. The rules, the songs and the buttons are the same, and bots get exactly the same score on both (`tests/test_board.gd`). Online, each player picks the board for their own screen.

- **One line for both** ([before and after](images/one-board/ideas_1_timing.jpg)). On its beat, the middle of every note is on the line, whoever it is for. Striker notes used to ride higher and Warden notes lower all the time, and the 33 pixels between them looked like a tenth of a second (113 ms in Iron Cantor). The rules never had a difference, but one player seemed to press early and the other late.
- **One lane, two notes.** Only two notes in the same lane on the same beat move apart: the Striker's up, the Warden's down. Together they are one six-sided note with the line in its middle. If a drill and a beam are in one lane, each gets half of its width.
- **The targets belong to nobody.** They are white and never change. A hit fills one with the colour of the role, and a miss puts a red cross on it. For two notes together, the upper half is the Striker's.
- **No letters.** OPTIONS, GAME, BUTTON LETTERS brings them back, below the lanes: Player 1's always on the left, Player 2's on the right. Without them, the buttons are still on the card before the song, and they appear for a moment after a press of the other role's buttons (that can only happen with CLASSIC and CUSTOM).
- **A ball for the exact moment**, if you want one: OPTIONS, GAME, TIMING BALL, off by default ([picture](images/one-board/7_timing_ball.jpg)). Every target gets a ring, and every note a ball on its flat side. Ball in the ring means now. Orange notes are then always above their ball and blue ones below it, so look at the ball and not at the note. Two notes together share one. Stars, diamonds and Resonance Holds have a bright middle already, so they only get one when they share their spot. The arrows of catch and throw notes move to both sides of the ball.
- **Whose is it?** Orange and pointing up is the Striker's, blue and pointing down the Warden's. The edges of the board and the name plates say who that is. If the partner is a CPU or at another computer, their notes are dim.
- **A swap** ([picture](images/one-board/8_swap.jpg)) changes no note and no target, only who plays which colour. The gate is a bright line that carries a big ball: its left half has Player 1's colour and its right half Player 2's, with an arrow in each. The name plates count down to the next role (WARDEN IN 3), so nothing is written on the gate. The ball winds up a little on each of the last three beats. On the line it spins half around, so the colours trade sides, and each half of the board lights up in its new one. The notes behind the gate are only half as bright. When the ball spins, a wave goes up the road and every note turns over once and lights up. It lands as it was, because orange always points up. Every note is still again at least half a beat before it is hit, and the ball is gone by then (a test looks at all of them). With letters on, the next buttons are shown under each name beforehand, unless they are the same ones.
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

## Ideas that wait for a decision

Only pictures. They are in `tests/board_ideas.gd`, and only the snapshot tool can turn them on, with `board=shared try=colors`.

- **One meaning for every colour**, [picture](images/one-board/ideas_3_colors.jpg) and [the whole list](images/one-board/ideas_4_color_list.jpg). `colors`: gold is only around the board, so it doesn't lie under orange notes. The words for hits go from white to grey, because PERFECT looked like the gold of a Window and GREAT like the green of Integrity. The star of the Striker gets an orange body.

Tried and thrown out: hollow Warden notes, because they look like empty targets.

For the swap there were [bars in your colour](images/one-board/ideas_2_switching.jpg) below the board, and [small balls](images/one-board/ideas_5_spin.jpg) that spin in every target. The big ball won. Their code is in commit `76d41f8`, in `tests/board_ideas.gd`.

For seeing the exact moment there were [five ways](images/one-board/five_ways.jpg), and number 2 became TIMING BALL. The others: notes that lie sideways, with or without the ball, where the left half of every lane is Player 1's. Both notes are level then, but only half as wide. A piece of the line on every note, which covers its arrow. And a ring that closes around the target, which runs into the rings of its neighbours. Their code is in commit `0aa0710`, in `tests/board_ideas.gd`.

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

Add `ball=1` for the TIMING BALL and `letters=1` for the BUTTON LETTERS. Without `board=shared` you get two boards. For a film, put `film=76.6,82.2` instead of `beats` and `--fixed-fps 60` before the `--`: that makes 30 pictures a second. The code for WIDE, CLASH and the fourth idea was only good for pictures. It is in commit `e594a93`, in `tests/one_board.gd`.
