# TwinStrike: game design

Two parts: the **pitch** (what the game is and why it is worth making) and the **core mechanics** (exact rules, numbers and patterns). Every number here matches the code. If you change one, change both. Bars and beats count from 1. The tuning constants live at the top of [`link_system.gd`](../src/core/link_system.gd), [`judge.gd`](../src/core/judge.gd) and [`score_keeper.gd`](../src/core/score_keeper.gd).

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
3. **Position is the player, colour is the role.** Player 1 is always on the left and Player 2 is always on the right, for the whole game. Orange always means Striker and blue always means Warden. Nobody ever has to look for their own lanes. (With the BOARD option on SHARED, a try-out that is off by default, both players' notes come down one board. There only colour and shape say whose a note is, all notes meet the same line, and the buttons have no letters unless BUTTON LETTERS is on. TIMING BALL adds a ball to every note and a ring to every target, for the exact moment. In a swap a big ball in both colours spins half around, and the notes on the road turn over once. See [`ONE_BOARD.md`](ONE_BOARD.md).)
4. **An attack aimed at you is stopped by your partner.** The machine attacks both players on the beat, and you can never fully protect yourself.

## 2.2 Roles and buttons

A player has four buttons, one for each lane, and one for Link. Every kind of device has three layouts:

- **MODERN** is what everybody starts with. Every lane has a finger of its own, in the same order as on the screen, so nobody has to translate a lane into a place in a diamond of buttons.
- **CLASSIC** is left, down, up, right, the same as every dance game. On a gamepad these are the game's first buttons, with four others for the Warden.
- **CUSTOM** is whatever people make of it.

| Lane | 1 | 2 | 3 | 4 | Link |
|---|---|---|---|---|---|
| **Gamepad, MODERN** | LB / L1 | D-pad right | X / □ | RB / R1 | LT or RT |
| **Gamepad, CLASSIC, Striker** | X / □ | A / ✕ | Y / △ | B / ○ | any D-pad direction |
| **Gamepad, CLASSIC, Warden** | LT / L2 | LB / L1 | RB / R1 | RT / R2 | any D-pad direction |
| **Keyboard, two hands, MODERN** | D | F | J | K | Space |
| **Keyboard, two hands, CLASSIC** | ← | ↓ | ↑ | → | Space |
| **P1 keys, MODERN** | A | S | D | F | Space |
| **P1 keys, CLASSIC** | A | S | W | D | Space |
| **P2 keys, MODERN** | J | K | L | ; | Enter |
| **P2 keys, CLASSIC** | ← | ↓ | ↑ | → | Enter |

- **The buttons stay the same after a swap.** The swap changes the job, and that is hard enough. A press then counts for the player's own closest note in that lane, whichever role it belongs to, so nobody has to know on which side of the gate they are. CLASSIC on a gamepad is the exception: there a swap moves your work from your thumb to your index fingers.
- **AFTER A SWAP** in the options gives CUSTOM four other buttons for the Warden, or takes them away. Then the two sets never overlap.
- The keyboard has one layout for everybody, with other keys for two people than for one.
- MODERN and CLASSIC are fixed, and the options only show their buttons. Only CUSTOM can be changed. The first time it is picked, it starts as a copy of the layout before it. A button that is already in use trades places. Whoever had changed their buttons before there were layouts has them as CUSTOM.
- The options show a picture of the gamepad or keyboard, and so does the lobby. White buttons are for both roles, orange and blue ones for one of them, violet is Link. What is pressed lights up. The labels, and the places of the left stick and the D-pad, follow the maker of the gamepad.
- Keys are matched by physical position, so the layout still works on AZERTY and other keyboards.
- With four buttons for each role, pressing the *wrong set* after a swap is never punished. The game flashes your correct buttons instead.

### Striker notes (orange, pointed, aggressive)

| Note | Input | What a hit does | What a miss does |
|---|---|---|---|
| **Strike** | tap | 10 damage, +3 Charge | Breaks your combo. Inside a Window, it **collapses** |
| **Heavy** | tap | 25 damage inside a Window, but only 10 against closed armour. +6 Charge. With full Charge it becomes a **Breaker** | Same as Strike |
| **Drill** | hold | 6 damage and +1 Charge every half beat | Letting go early loses the rest |
| **Finisher** | tap | Only live while a Window is open: 60 damage × the Window tier, +5 Charge, and it closes the Window as *cleared*. With no Window it is sealed and does 10 | Collapse |
| **Cover** | tap, blue rim | Stops an attack aimed at your Warden, and does 5 damage | Jams that lane on the Warden's side for 4 beats |

### Warden notes (blue, flat, solid)

| Note | Input | What a hit does | What a miss does |
|---|---|---|---|
| **Block** | tap | Stops the attack | Team loses 5 Integrity |
| **Parry** | tap | Great or better **opens an Attack Window**. A Good only counts as a Block | Team loses 7, and the Window never opens |
| **Redirect** | two taps: catch, then throw half a beat later in another lane | 20 damage to the boss and **+10 Charge for the Striker** | Team loses 5 |
| **Brace** | hold | Holds back a beam that would burn the team | Team loses 2 every half beat until the beam ends, **and it knocks the Striker's Drill loose** |
| **Cover** | tap, orange rim | Stops an attack aimed at your Striker | Team loses 4, and jams that lane on the Striker's side for 4 beats |

A **jammed** lane is out of use. Notes in it are taken away without counting as misses, but an attack in it can't be stopped, so it does half its damage.

Every Warden note hands the Striker something different: safety, a Window, Charge, a steady Drill, or working lanes. That is on purpose. "Defence" should never feel like waiting.

### Notes both players share

- **Resonance Hold** (violet, both sides at once): see 2.4.
- **Twin Strike**: not a separate note. Whenever both tracks have a note on the same beat and both players land it, lightning jumps between the two highways. About three quarters of the notes in the first level are Twins. This is the game's title and its basic unit of teamwork.

## 2.3 Interlocked Windows

The boss's armour is closed by default. A Window is the crack.

**Life of a Window**

1. **Telegraph.** A Parry diamond comes down the Warden's side. On the Striker's side, the stretch of road it could open is outlined in dashed gold, and the Finisher star inside it glows. If the chance is gone, the star turns grey with a padlock. Both players can see what is at stake before it happens.
2. **Open.** The Warden parries with Great or better. The Striker's highway turns gold at that instant, and the ring in the centre of the screen starts counting down. Tier 1, damage ×2.
3. **Stoke.** Each further Parry while the Window is open raises it one tier: **×2 → ×3 → ×4**, and can extend it. So both players work at once: one keeps it alive, the other makes it worth more.
4. **Cash out.** The Finisher hits for 60 × tier, closes the Window as *cleared*, restores 4 Integrity and removes one Pressure.
   A Finisher takes the Window as it stands on its beat, so a Parry on that same beat doesn't change it.
5. **Or collapse.** If the Striker misses anything inside it, the Window slams shut. The team gains one **Pressure** and loses 4 Integrity, which that Pressure already makes 5.2.

**Pressure** (0 to 3) is how a Striker mistake lands on the Warden. Each stack makes every incoming hit 30% stronger. A Perfect Parry (which also restores 1 Integrity) or a Finisher removes one. A Resonance Hold or a tactical swap removes all of them. One player's mistake becomes the other player's emergency, and the other player's skill cleans it up.

**Charge** (0 to 100) is how the Striker pays the Warden back:

- Striker hits build it, landed Finishers add a little, and the Warden's Redirects build it fastest.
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

A swap always looks the same: a bright **gate** comes down both highways with the notes. Everything above the gate belongs to the new roles and is already drawn in the new colours. When the gate reaches your buttons, you are the other role. If you have other buttons for that role, they are shown under the current ones during the warning, so your hands can start moving.

| Swap | Warning | When it is used |
|---|---|---|
| **Scheduled** | 8 beats, with a count of 4-3-2-1 that you can hear and see | End of a phase |
| **Emergency** | 2 beats. Siren, red glitch, and the notes above the gate are *hidden* until the warning starts | A boss attack, in the middle of a pattern |
| **Mastery** | 4 beats, shrinking to 3, several in a row | The final phase of a major boss |
| **Tactical** | Players choose it | Both players press **Link** on the same strong beat (beat 1 or 3 of a bar, or beat 1 in a waltz) |

**Fairness rules** (checked by the automated tests for every chart):

- No notes in the first full beat after any swap.
- No hold ever crosses a charted swap.
- An emergency swap never comes within 4 beats of another swap.

**What carries over:** Charge, Pressure, Integrity, Resonance, combos, and an open Window. That last one is deliberate: see "Hot potato" below.

**Tactical swaps** take effect on the next bar line that is at least 2 beats away. They clear all Pressure, and the Link then needs 16 beats to recharge. The first 4 beats afterwards count toward swap stability, like any other swap. They are refused within 6 beats of a charted swap, which rules out most of the final phase. This is a real decision: you spend your composure to wipe the danger away.

**Why nobody can hide in one role.** Your personal grade, called Mastery, is 65% your *weaker* role and 35% your stronger one. If you played fewer than a fifth of your notes in a role, that role's accuracy is capped at 70%. Using tactical swaps to dodge a role costs you the good ranks.

**Example, bars 33 to 35 of the first level**

| Beat | Player 1 | Player 2 |
|---|---|---|
| Bar 33, beat 1 | Striker, resting | Warden: **Parry**, and an 11-beat Window opens |
| Bar 33, beats 2 to 4 | Strikes in the gold | Blocks |
| Bar 34, beat 1 | Strike. **Siren: EMERGENCY SWAP** | Block. Siren |
| Bar 34, beat 2 | Strike. Get ready | Block. Get ready |
| Bar 34, beat 3 | Gate lands. Now the **Warden** | Gate lands. Now the **Striker**. The Window is still open |
| Bar 35, beats 1 and 2 | Blocks | Strikes, still ×2 |
| Bar 35, beat 3 | Block | **Finisher** on the Window they opened themselves |

## 2.6 Timing

Measured from the exact beat, either side:

| Judgement | Window | Points | Damage |
|---|---|---|---|
| **Perfect** | 45 ms | 100 | 100% |
| **Great** | 90 ms | 70 | 85% |
| **Good** | 130 ms | 35 | 60% |
| **Miss** | later than that, or never | 0 | 0 |

- These are slightly generous. Two people swapping roles on one screen have more to read than one person in a solo rhythm game.
- A press counts for the note it is closest to, so one missed note in a fast run doesn't spoil the next ones.
- Pressing a lane with nothing in it costs nothing, but it uses up the press, so mashing gives you early Goods and no Windows.
- Holds only need a good start and to be held. There is no release timing.
- **Calibration.** A TV and a laptop differ by more than a whole Perfect window, so the game measures it. Each player taps to 16 beats they only hear, then on 16 notes they only see (plus four to warm up in each part). Taps on the picture give that player's *press delay*: it belongs to a player because two people may hold different things, and a wireless gamepad is later than a keyboard. Taps on the sound minus taps on the picture give the *sound delay*, which belongs to the computer. One person is enough: if nobody taps on the other side, it gets the same press delay. Whoever wants to play without ever having calibrated is asked to do it first. They can put it off until the next time the game starts, or for good. The average of the middle half counts, so a slip or two changes nothing, and taps that scatter by more than 45 ms are refused. Everything is saved, can be fine-tuned in the Calibration tab of the options, and the results screen offers to correct whatever error is left.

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

S needs 95, A 86, B 75, C 60, and anything lower is a D. Accuracy alone is only half of it. The other half has to be earned together.

## 2.8 Losing

- **Link severed** (hard fail): the shared Integrity bar reaches 0. The song winds down like a dying motor, the screen says what cost you the most, and one button restarts. There are no separate lives, so nobody ever sits out.
- **It's still running** (soft fail): the song ends and the boss is alive. You see your results, but the rank is capped at D. This is what happens if you defend perfectly and never cash in your Windows.
- **No-fail** is a switch in the options, under Game, for learning a level or playing with someone new.
- **The lesson**, Metronome, can't be lost either, and its last hit always finishes the machine if at least one of you lands it. A first try should end with the ending.
- **Practice** starts at a later part of the song. Pick the part in the lobby, or take the offer on the losing screen to go back to the part that beat you. The music comes in 8 beats early so hands can find their place. The boss has already taken its share of the damage, and a little more, because your Charge starts out empty. Practice gives no rank and no record: both are for the whole song.

The boss cannot die before the finale. Once its health drops under the last 12% its core is exposed, and the final Twin Strike is the only thing that can kill it. Each half of that hit takes 6%, any button lands it, and its timing is 50% wider, because it should be a celebration and not a trap. Damage you deal after the boss is already on its last point is counted as **overkill**. Everybody gets the ending.

## 2.9 Playing alone

**PLAY WITH CPU** gives one side to the computer. The rules, the level and the score are exactly the same: it plays its notes as well as its skill allows, changes roles at every swap, and always agrees when you call a tactical swap. You choose which role you start in, and on a keyboard you can use both hands.

| Partner | Spread of its timing | Notes it doesn't press |
|---|---|---|
| **Rookie** | 45 ms | 7% |
| **Solid** | 27 ms | 2% |
| **Ace** | 12 ms | none |

Best results with the CPU are kept apart from the ones two people earned.

## 2.10 Playing online

Two computers, one player at each. The rules, the levels and the score are exactly the same as on one sofa. Best results count as earned by two people.

**Neither computer is the judge.** If one of them decided, the other player's hits would only count after a trip there and back, or would sometimes be taken away again. Instead both computers keep the same list of presses, each with the moment in the song at which it was made. Both work out the fight from that list in the same order and in the same small steps of 1/120 s, so they arrive at the same result, down to the last point. Every 2 seconds they compare a fingerprint of the whole fight. If the two ever differed, the fight would stop and say so.

| What | Rule |
|---|---|
| Your own presses | Count and show at once |
| Your partner's presses | Judged by when they were made in the song, and shown when they arrive |
| Your partner's missed notes | Shown as missed once it is certain, so a little later than your own |
| Losing, the boss's end and the results | Decided from the list, when both players' presses are known. That is behind the song by about as long as a message takes |
| Two presses at the same instant | Player 1's goes first, on both computers |

**One song.** The computers find out how far apart their clocks are, agree on a moment, and both start the song then. Each takes its own sound delay into account, so both players *hear* it together. After a pause, whoever stopped earlier in the song starts first. If one song falls more than 40 ms behind because its computer stuttered, the other one plays 2% slower until they are within 15 ms again.

**Who decides what.** The host is Player 1, picks the level and the part, and starts the fight. The host's no-fail setting counts for both. Either player can pause, and it takes both to carry on. Either can ask for another try, practice or the lobby.

**When the line is bad:**

| Nothing heard from the partner for | What happens |
|---|---|
| less than 1 s | Nothing. Every packet repeats all presses that aren't confirmed yet |
| 1 s | Both games pause |
| 10 s | The fight stops: CONNECTION LOST. It gives no results |

If the partner goes away after the end, the results stay: they were already certain.

**Who gets in.** The host only listens on its own Tailscale address, so nobody outside that private network can reach the game. It takes one partner and tells everybody else that it is full. Before anything else both send a fingerprint of their rules and one of their levels, and the game says which of the two differs. Every message has a fixed layout and limits. Anything that doesn't fit ends the connection.

## 2.11 Interdependent patterns

`S` is the Striker and `W` is the Warden. Each column is one beat. All of these are in Iron Cantor, the first level, at the bars shown.

**1. Crack and cash** (bars 7 and 8). The basic sentence of the game.

```
beat   1    2    3    4  |  1    2    3    4
W      P    .    b    .  |  b    .    b    .
S      .    s    s    s  |  s    s    F    .
```
If the Warden only gets a Good on `P`, the Striker plays the same notes for a quarter of the damage and the Finisher stays sealed.

**2. Stoke the fire** (bars 13 to 16). The Warden parries *again* inside the open Window while the Striker keeps it alive, and it builds to the best payoff in the game.

```
beat   1    2    3    4  |  1    2    3    4  |  1    2    3    4  |  1    2    3    4
W      P    .    b    b  |  P    .    b    .  |  b    .    b    b  |  b    b=P  b    .
S      s    s    s    s  |  s    s    .    H  |  .    s    s    ss |  H!   s    F    .
tier   x2                |  x3                |                     |  Breaker  x4
```
By bar 16 the Charge is full, so that Heavy is a Breaker. The boss staggers, the next Block counts as a Parry (`b=P`), and the Finisher lands at ×4 for 240 damage. Miss one Parry and the Window is a tier lower, or already shut. Miss one Strike inside it and the whole thing collapses.

**3. Shield wall** (bars 17 and 18). Both players hold. The Warden braces a beam while the Striker drills under it. If the Warden lets go, the beam knocks the Drill loose. The Striker is fine, but their damage is gone, and it wasn't their fault.

**4. Cover me** (bars 29 and 30). The boss aims at your partner's lanes, and only you can stop it. The numbers are lanes.

```
beat   1    2    3    4  |  1    2     3    4
W      c2   .    c3   b1 |  b4   .b1   b1   .
S      s1   s2   c4   s3 |  s2   s3s3  H2   .
```
If the Warden misses `c2`, the Striker's lane 2 jams for four beats, and two of the Striker's next Strikes were coming down it. If the Striker misses `c4`, the Warden's lane 4 jams, and the Block that opens the next bar can't be made.

**5. Hot potato** (bars 33 to 35). An emergency swap in the middle of an open Window. The player who opened it has to finish it. The table in 2.5 shows it beat by beat.

**6. Heartbeat** (bars 37 to 40). The drums drop out. Two long Resonance Holds with a single hit between them, and two people trying not to let go. This is the stillest and the most tense part of the song, and it hands you a doubled score for the start of the hardest phase.

**7. Cascade** (bars 41 to 57). The mastery check: swaps every four bars, then every two, then every bar. The notes themselves stay simple. The difficulty is entirely in changing jobs.

```
from bar  41      45      49      51      53      54      55      57
P1        STRIKE  GUARD   STRIKE  GUARD   STRIKE  GUARD   STRIKE  GUARD
P2        GUARD   STRIKE  GUARD   STRIKE  GUARD   STRIKE  GUARD   STRIKE
```

**8. Twin Strike** (bar 65). After one last Resonance Hold the whole band drops out, and four heartbeats count you in. Both players press together on the downbeat. If both land it on an exposed core, the machine dies.

## 2.12 The levels

The lesson comes first: **Metronome**, "Count Me In", 105 BPM. It shows one thing at a time and always says what it is: single notes, a Parry and its Window, two Parries in a row, long notes, a Heavy with full Charge. Then it swaps the roles once and starts over, so both players get to do everything with their own hands. The boss is part of the teaching. Its arm reaches one side or the other exactly on the beat, and the lamps on its case count the bar.

The three fights use the same rules and the same notes. What changes is how the two parts fit together.

| | Iron Cantor | Merry Ruin | Janus |
|---|---|---|---|
| Song | Overclocked Hymn | Waltz for Two | Two-Faced |
| Tempo | 126 BPM, 4/4 | 150 BPM, 3/4 | 175 BPM, 4/4 |
| The two parts | One tune shared by two voices | The Warden is the "oom", the Striker is the "pah-pah" | The Warden is the kick drum, the Striker is the snare |
| Swaps | 11, close together near the end | 11, in the middle of open Windows near the end | 13, and 4 of them are emergencies |
| Asks you to | Learn every note, and change jobs calmly | Count in threes, and carry a Window through a swap | Stay together when nothing is announced |
| Boss | An organ. Its chest opens with the Window | A carousel. It turns half around with every swap | A gate with two faces. The angry one always looks at the Warden |
| Average bots win | about 13 of 16 | about 11 of 16 | about 8 of 16 |

**The songs carry the idea too.** Merry Ruin moves up a semitone whenever the ride gets faster, so you hear how far you are. Janus has a second half that is the first half in a mirror: every note of the tune and the chords is turned upside down around the middle of D and A, which turns a dark D minor into a bright D major. Its last chord is D and A alone, because that is its own reflection.

**In 3/4 time** a tactical swap can only be called on beat 1, and swaps land on the first beat of a bar as always.
