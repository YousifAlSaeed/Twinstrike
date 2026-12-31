# TwinStrike: game design

Two parts: the **pitch** (what the game is and why it is worth making) and the **core mechanics** (exact rules, numbers and patterns). Every number here matches the code. If you change one, change both. The tuning constants live at the top of [`link_system.gd`](../src/core/link_system.gd), [`judge.gd`](../src/core/judge.gd) and [`score_keeper.gd`](../src/core/score_keeper.gd).

---

# 1. Pitch

**Two operatives. One heartbeat. The machine decides who holds the knife.**

You and a friend are wired into the same living machine by a cable called the Link. The machine has a pulse, and that pulse is the song. Every hammer, beam and scream it throws at you lands on the beat, so the only way to survive it is to play it. You are not dancing to a soundtrack. You are fighting the thing that is making it.

One of you is the **Striker**, the blade. The other is the **Warden**, the wall. The machine is armoured, so on their own the Striker only scratches the paint. The Warden's perfect parry cracks the armour open, and for a few beats the Striker's whole side of the screen turns gold and every hit lands two, three, four times as hard. Miss in the gold and the crack slams shut on both of you. The Striker has nothing to hit without the Warden, and the Warden is only stalling without the Striker. Neither half is a support role. It is one attack that takes two people to throw.

Then the machine flips the Link. Sirens, a gate comes screaming down both lanes, and four beats later you are the wall and your friend is the blade. Sometimes you get a full two-bar warning. Sometimes you get two beats, in the middle of a Window that *you* opened and *you* now have to finish. Most co-op games let you learn half the game and trust a friend with the rest. TwinStrike makes you learn all of it, which means that when your partner nails a brutal parry line, you know exactly how hard it was, because eight beats ago it was yours.

That is what makes it different from other two-player rhythm games. Those are usually two solo games sharing a scoreboard. Here the two charts are one conversation: what happens on the right side of the screen changes what the notes on the left side *are*. You end up calling beats out loud, breathing together, and shouting "yours!" at a sofa. A good run feels less like a high score and more like a handshake that lasted two minutes.

---

# 2. Core mechanics

## 2.1 Four rules that hold everywhere

1. **Two verbs only: tap and hold.** Depth comes from what a note *does*, never from new inputs. A beginner can hit everything without knowing the difference between a Block and a Parry, and still finish the level.
2. **Charts are written for roles, not for players.** There is one Striker track and one Warden track. A swap changes who is reading which track. This is what makes every kind of swap possible, including ones the players trigger themselves.
3. **Position is the player, colour is the role.** Player 1 is always on the left and Player 2 is always on the right, for the whole game. Orange always means Striker and blue always means Warden. Nobody ever has to look for their own lanes.
4. **An attack aimed at you is stopped by your partner.** The machine attacks both players on the beat, and you can never fully protect yourself.

## 2.2 Roles and buttons

Each role has four buttons, and the two sets never overlap. Swapping roles is a physical movement: on a controller your work moves from your thumb to your index fingers, and on a keyboard your hand moves up one row, like raising a guard.

| Lane | Striker (pad) | Warden (pad) | P1 keys: Striker / Warden | P2 keys: Striker / Warden |
|---|---|---|---|---|
| 1 | X / □ | LT / L2 | A / Q | J / U |
| 2 | A / ✕ | LB / L1 | S / W | K / I |
| 3 | Y / △ | RB / R1 | D / E | L / O |
| 4 | B / ○ | RT / R2 | F / R | ; / P |
| **Link** | any D-pad direction | any D-pad direction | Space | Enter |

- The Striker order is left, down, up, right, the same as every dance game, so it is familiar straight away.
- Keys are matched by physical position, so the layout still works on AZERTY and other keyboards.
- Pressing the *wrong set* after a swap is never punished. The game flashes your correct buttons instead.

### Striker notes (orange, pointed, aggressive)

| Note | Input | What a hit does | What a miss does |
|---|---|---|---|
| **Strike** | tap | 10 damage, +3 Charge | Breaks your combo. Inside a Window, it **collapses** |
| **Heavy** | tap | 25 damage inside a Window, but only 10 against closed armour. +6 Charge. With full Charge it becomes a **Breaker** | Same as Strike |
| **Drill** | hold | 6 damage and +1 Charge every half beat | Letting go early loses the rest |
| **Finisher** | tap | Only live while a Window is open: 60 damage × the Window tier, and it closes the Window as *cleared*. With no Window it is sealed and does 10 | Collapse |
| **Cover** | tap, blue rim | Stops an attack aimed at your Warden | Jams that lane on the Warden's side for 4 beats |

### Warden notes (blue, flat, solid)

| Note | Input | What a hit does | What a miss does |
|---|---|---|---|
| **Block** | tap | Stops the attack | Team loses 6 Integrity |
| **Parry** | tap | Great or better **opens an Attack Window**. A Good only counts as a Block | Team loses 8, and the Window never opens |
| **Redirect** | two taps: catch, then throw half a beat later in another lane | 20 damage to the boss and **+10 Charge for the Striker** | Team loses 5 |
| **Brace** | hold | Holds back a beam that would burn the team | Loses 3 every half beat, **and knocks the Striker's Drill loose** |
| **Cover** | tap, orange rim | Stops an attack aimed at your Striker | Team loses 4, and jams that lane on the Striker's side for 4 beats |

Every Warden note hands the Striker something different: safety, a Window, Charge, a steady Drill, or working lanes. That is on purpose. "Defence" should never feel like waiting.

### Notes both players share

- **Resonance Hold** (violet, both sides at once): see 2.4.
- **Twin Strike**: not a separate note. Whenever both tracks have a note on the same beat and both players land it, lightning jumps between the two highways. About two thirds of the notes in the first level are Twins. This is the game's title and its basic unit of teamwork.

## 2.3 Interlocked Windows

The boss's armour is closed by default. A Window is the crack.

**Life of a Window**

1. **Telegraph.** A Parry diamond comes down the Warden's side. Finishers on the Striker's side show as locked stars, so both players can see that a chance is coming.
2. **Open.** The Warden parries with Great or better. The Striker's highway turns gold at that instant, and the ring in the centre of the screen starts counting down. Tier 1, damage ×2.
3. **Stoke.** Each further Parry while the Window is open raises it one tier: **×2 → ×3 → ×4**, and can extend it. So both players work at once: one keeps it alive, the other makes it worth more.
4. **Cash out.** The Finisher hits for 60 × tier, closes the Window as *cleared*, restores 4 Integrity and removes one Pressure.
5. **Or collapse.** If the Striker misses anything inside it, the Window slams shut. The team loses 4 Integrity and gains one **Pressure**.

**Pressure** (0 to 3) is how a Striker mistake lands on the Warden. Each stack makes every incoming hit 30% stronger. A Perfect Parry or a Finisher removes one. A Resonance Hold or a tactical swap removes all of them. One player's mistake becomes the other player's emergency, and the other player's skill cleans it up.

**Charge** (0 to 100) is how the Striker pays the Warden back:

- Striker hits build it, and the Warden's Redirects build it faster.
- At 100, the next Heavy turns white and becomes a **Breaker**: 120 damage, and the boss is **Staggered** for 8 beats.
- While Staggered, **every Block becomes a Parry**, the Warden's timing windows are 35% wider, and incoming damage is halved.
- Charge belongs to the Link, not to a player. You can fill it and have your partner fire it after a swap.

The full loop: *Parry opens a Window → the Window builds Charge → Charge fires a Breaker → the Breaker turns every Block into a Parry → Parries push the Window to ×4 → Finisher.* Every step alternates between players. No step can be skipped by being good alone.

## 2.4 Resonance Holds

Both players get a violet hold at the same moment, always starting on a strong beat. Both must catch it and both must keep holding to the end.

- **Success:** 16 beats of **Resonance**: all score ×2, all damage ×1.5. Also restores 15 Integrity and clears all Pressure.
- **One player lets go:** it breaks for both, and the screen shows who dropped it.
- The closer together the two presses are, the brighter the beam between you. Within 50 ms counts as *in sync* and is worth extra Link Score.

## 2.5 Role swaps

A swap always looks the same: a bright **gate** comes down both highways with the notes. Everything above the gate belongs to the new roles and is already drawn in the new colours. When the gate reaches your buttons, you are the other role. During the warning, your next set of buttons is shown under the current one so your hands can start moving.

| Swap | Warning | When it is used |
|---|---|---|
| **Scheduled** | 8 beats, with a spoken-style count of 4-3-2-1 | End of a phase |
| **Emergency** | 2 beats. Siren, red glitch, and the notes above the gate are *hidden* until the warning starts | A boss attack, in the middle of a pattern |
| **Mastery** | 4 beats, shrinking to 2, several in a row | The final phase of a major boss |
| **Tactical** | Players choose it | Both players press **Link** on the same strong beat (beat 1 or 3 of a bar) |

**Fairness rules** (checked by the automated tests for every chart):

- No notes in the first full beat after any swap.
- No hold ever crosses a charted swap.
- An emergency swap never comes within 4 beats of another swap.

**What carries over:** Charge, Pressure, Integrity, Resonance, combos, and an open Window. That last one is deliberate: see "Hot potato" below.

**Tactical swaps** take effect on the next bar line that is at least 2 beats away. They clear all Pressure and add to the Link Score, then need 16 beats to recharge. They are refused close to a charted swap and during Mastery. This is a real decision: you spend your composure to wipe the danger away.

**Why nobody can hide in one role.** Your personal grade, called Mastery, is 65% your *weaker* role and 35% your stronger one. If you played fewer than a quarter of your notes in a role, that role's accuracy is capped at 70%. Using tactical swaps to dodge a role costs you the good ranks.

**Example, bars 33 and 34 of the first level**

| Beat | Player 1 | Player 2 |
|---|---|---|
| Bar 32, beat 1 | Striker, resting | Warden: **Parry**, the Window opens |
| Bar 32, beats 2 to 4 | Strikes in the gold | Blocks |
| Bar 33, beat 1 | Strike. **Siren: EMERGENCY SWAP** | Block. Siren |
| Bar 33, beat 3 | Gate lands. Now the **Warden** | Gate lands. Now the **Striker**. The Window is still open |
| Bar 34, beats 1 and 2 | Blocks | Strikes, still ×2 |
| Bar 34, beat 3 | Block | **Finisher** on the Window they opened themselves |

## 2.6 Timing

Measured from the exact beat, either side:

| Judgement | Window | Points | Damage |
|---|---|---|---|
| **Perfect** | 45 ms | 100 | 100% |
| **Great** | 90 ms | 70 | 85% |
| **Good** | 130 ms | 35 | 60% |
| **Miss** | later than that, or never | 0 | 0 |

- These are slightly generous. Two people swapping roles on one screen have more to read than one person in a solo rhythm game.
- Pressing a lane with nothing in it costs nothing, but it uses up the press, so mashing gives you early Goods and no Windows.
- Holds only need a good start and to be held. There is no release timing.
- Audio and input offsets can be adjusted on the title screen, because a TV and a laptop differ by more than a whole Perfect window.

## 2.7 Combos and score

- **Personal combo:** consecutive notes without a miss. Multiplies your score: ×1.2 at 10, ×1.4 at 25, ×1.6 at 50.
- **Link combo:** consecutive notes without a miss by *either* player. Shown in the centre and shared.
- **Personal score:** points × combo × Window tier (Striker) × Resonance.

**Link Score (0 to 100%)** measures the partnership:

| Part | Weight | Question it answers |
|---|---|---|
| Windows opened | 25% | Did the Warden create the chances? |
| Windows cleared | 25% | Did the Striker finish them? |
| Twin Strikes | 25% | Did you act together? |
| Resonance Holds | 15% | Did you hold together? |
| Swap stability | 10% | Accuracy in the 4 beats after each swap |

**Final rank** = 50% Link Score + 25% Player 1 Mastery + 25% Player 2 Mastery.

S needs 94, A 86, B 75, C 60, and anything lower is a D. Two brilliant soloists who ignore each other top out at a B.

## 2.8 Losing

- **Link severed** (hard fail): the shared Integrity bar reaches 0. The song winds down like a dying motor, and one button restarts instantly. There are no separate lives, so nobody ever sits out.
- **It's still running** (soft fail): the song ends and the boss is alive. You see your results, but the rank is capped at D. This is what happens if you defend perfectly and never cash in your Windows.
- **No-fail** is a switch on the title screen for learning a level or playing with someone new.

The boss cannot die before the finale. Once its health drops under the last 12% its core is exposed, and the final Twin Strike is the only thing that can kill it. Everybody gets the ending.

## 2.9 Interdependent patterns

`S` is the Striker and `W` is the Warden. Each column is one beat. All of these are in the first level, at the bars shown.

**1. Crack and cash** (bars 6 and 7). The basic sentence of the game.

```
beat   1    2    3    4  |  1    2    3    4
W      P    .    b    .  |  b    .    b    .
S      .    s    s    s  |  s    s    F    .
```
If the Warden only gets a Good on `P`, the Striker plays the same notes for a quarter of the damage and the Finisher stays sealed.

**2. Stoke the fire** (bars 12 to 15). The Warden parries *again* inside the open Window while the Striker keeps it alive.

```
beat   1    2    3    4  |  1    2    3    4
W      P    .    b    .  |  P    .    b    .
S      s    s    s    s  |  s    s    .    H
tier   x2                |  x3        full Charge? Breaker
```
If the Heavy at the end is a Breaker, the four Blocks that follow become Parries and the Finisher lands at ×4.

**3. Shield wall** (bars 16 and 17). Both players hold. The Warden braces a beam while the Striker drills under it. If the Warden lets go, the beam knocks the Drill loose. The Striker is fine, but their damage is gone, and it wasn't their fault.

**4. Cover me** (bars 28 and 29). The boss aims at your partner's lanes, and only you can stop it.

```
beat   1    2    3    4  |  1    2    3    4
W      c2   .    c3   b  |  P    .    b    .
S      s    s    c4   s  |  .    H2   .    H3
```
If the Warden misses `c2`, the Striker's lane 2 is jammed, and that is the lane the first Heavy comes down.

**5. Hot potato** (bars 32 to 34). An emergency swap in the middle of an open Window. The player who opened it has to finish it.

**6. Heartbeat** (bars 36 to 39). The drums drop out. Two long Resonance Holds, nothing else on screen, and two people trying not to let go. This is the quietest and the most tense part of the song, and it sets up the multiplier for the last phase.

**7. Cascade** (bars 48 to 55). The mastery check: swaps every two bars, then every bar. The notes themselves are simple. The difficulty is entirely in changing hands.

```
bar     48      50      52      53      54      55      56
P1      STRIKE  GUARD   STRIKE  GUARD   STRIKE  GUARD   STRIKE
P2      GUARD   STRIKE  GUARD   STRIKE  GUARD   STRIKE  GUARD
```

**8. Twin Strike** (bar 64). The music stops for a bar. Both players press together on the downbeat. If both land it on an exposed core, the machine dies.
