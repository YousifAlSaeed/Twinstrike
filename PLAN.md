# TwinStrike: the plan

This turns our whiteboard into steps. Work from top to bottom and tick the boxes.

**The one idea behind the order:** first find out what really feels wrong, then fix how it *plays*, then how you *learn* it, then how it *looks*. If we paint it first, we paint it twice.

**Where it ends:** a game on Steam that two friends buy because they want to play it together.

**How to read it**

- **S / M / L** is how big a step is: small, medium, large.
- 👥 needs real people. No computer can do it for us.
- ⭐ is not on the whiteboard. It is a suggestion.
- Every phase ends with a **Done when**. Don't start the next phase before that is true.

---

## The whiteboard, and where each thing is

**Good. Don't change it:** it's a rhythm game, it's for two players, each player has their own job, and there are three ways to play (alone, online, on one couch).

| Whiteboard | What we make of it | Phase |
|---|---|---|
| Theme (neon) | A whole new look, picked from pictures | 4 |
| Timing | Every press gets a clear answer: right, wrong, or off | 1 |
| Each role has its own buttons/tricks | New *ways to press* the same four buttons, different for each role | 2 |
| New buttons/tricks | Same thing | 2 |
| The two roles (it said "rules") | Each role feels different, and can be explained in one sentence | 2 |
| CPU mode becomes solo | SOLO, with one fixed partner and no levels to pick | 1 |
| Tutorial | Short steps that wait until you got it | 3 |
| Levels/buttons progression | New things come one at a time | 3 |
| Story | A few short lines that tie the four machines together | 4 |
| Logo and font (added later) | Their own phase, right after the new look | 5 |
| Menuing | Fewer rows, and things that belong together in one row | 1 and 6 |

---

## Phase 0: Decide

### Answered on 2027-01-02

- [x] **1. "The two rules"** means the two **roles**.
- [x] **2. Own tricks** means a **new way to press**, like the Redirect. **Not** a new button.
- [x] **3. Timing:** it should *feel* like pressing a button. Sometimes the game doesn't tell you if you pressed right, wrong, or off.
- [x] **4. The neon:** the whole vibe has to go, not just one part of it.
- [x] **5. SOLO** still has a computer partner.
- [x] **6. Who is it for?** A game to sell on Steam, one day.
- [x] **7. The menus** aren't annoying, just too complicated. Combine rows and polish them.

### Still open 👥

- [ ] Does the other maker agree with all seven?
- [ ] ⭐ **The name.** Before we make a logo, we need to be sure of it. See Phase 5. *Looking for names can start any time.*
- [ ] ⭐ **The free version.** Today anyone can see all of our code and download every version for free. How does that fit with selling it? *Pick: decide before the Steam page goes up, not now.*

**Done when:** both makers have said yes to the seven answers.

---

## Phase 1: Find out, and fix the easy things

### Before anything else

- [ ] **The calibration text (S).** It says to press when the note *touches* the line. The fight wants the note to be *on* the line. Following the words puts everything about 30 ms off.
- [ ] Then everybody calibrates again. Until then, no timing number can be trusted.

### Every press gets an answer

This is our timing problem. The button lights up while your finger is on it. This is what else happens today:

| You press | What the game tells you today |
|---|---|
| The wrong lane | **Nothing.** The music even keeps playing your note, as if you hit it |
| Too early or too late to count | **Nothing** |
| A lane that is jammed | **Nothing** |
| Good or Great | The same sparks, flash and sound. Only the word is different (a Parry does sound different) |
| A bit early or late | One small grey word. On the shared board it's far away from the button |
| A star that is locked | It says PERFECT, although it did almost nothing |

- [ ] **1. The button always moves (S).** It sinks when you press and springs back, even if there is no note.
- [ ] **2. Wrong presses say why (M).** Wrong lane: a dry click and a grey X. Too early or too late: it says so. Jammed: a dull clack.
- [ ] **3. Perfect, Great and Good look and sound different (M).** Perfect rings, Great is normal, Good is dull.
- [ ] **4. See how far off you were (M).** A ghost of the note stays for a moment where it was when you pressed. Above the line is early, below is late.
- [ ] **5. Your part of the music stops at once (S)** when you press wrong, not only after a miss.
- [ ] **6. Honest words (S).** SEALED for a locked star. ONLY BLOCKED for a Parry that wasn't good enough to open the gold.
- [ ] **7. A tiny rumble for every hit (S),** and a bump for a miss.
- [ ] All of it on both boards, and with LESS FLASHING. So use shape, movement and sound, not more light.
- [ ] 👥 **The test:** look away from the words. Can you still tell right, wrong and off? Both makers, one song each.

### If it still feels off

- [ ] **Timing bar (M).** A thin bar shows how early or late every hit was. The results show it for each role.
- [ ] 👥 Play Iron Cantor in pairs and change one thing each time: hit sounds quieter/louder, TIMING BALL on/off (on the shared board), slower/faster notes.
- [ ] **Same speed in every song (S).** Today notes move faster in faster songs, so your eyes start over each time.
- [ ] Leave the hit windows alone (45, 90 and 130 ms). Changing them changes every rank and every level.

### Easy fixes

- [ ] **SOLO (S).** PLAY WITH CPU becomes SOLO. Rookie, Solid and Ace go away. One fixed partner who sounds human but never skips a note, so a loss is never the computer's fault. Old records stay, and a SOLO win must not land in the record for two players.
- [ ] **Lesson repairs (S).** No rank at the end, and a full Charge when the lesson says it's full. Do it in the rules, not in the song, so no music has to be made again.
- [ ] **TUTORIAL in the main menu (S).** Until Phase 3 it opens the lesson. Don't show the calibration warning before it.
- [ ] **Options in the pause menu (M).** One new row, OPTIONS, with only the things that can change during a song: volume, note speed, less flashing, rumble.
- [ ] **Hide options that do nothing (S),** like TIMING BALL on the wrong board.
- [ ] ⭐ **Faster retry (S).** After a loss, skip most of the empty start of the song. Not online at first.
- [ ] ⭐ **Version number on the title screen (S).** Online needs the same version on both sides, and today you can't see yours. Started from Godot it says TEST COPY, because only the download has the real number.

### Play it with real people 👥 ⭐

Do this after "Every press gets an answer". Otherwise they tell us what we already know.

- [ ] Three pairs play the lesson and Iron Cantor. One pair never plays rhythm games, one pair uses real gamepads.
- [ ] We stay silent and only write down where they get stuck.
- [ ] Ask them after: *What were you two doing? What was unfair? Again?*
- [ ] One pair tries both boards (ONE EACH and SHARED). Pick the main one. *We have to know this before Phase 4, because the boss is half as big on the shared board.*
- [ ] Write down the three biggest problems here.

### One evening of checks nobody has done yet 👥 ⭐

- [ ] Online between two homes, one whole song.
- [ ] Two real gamepads from different makers, one of them wireless.
- [ ] The downloaded zip on a PC that never had Godot, one whole song.
- [ ] A laptop without a graphics card: play Janus with the FPS counter on. One plays, one watches the number and writes down the lowest.
- [ ] A TV, seen from the couch. Can you read everything?

**Done when:** both makers always know if a press was right, wrong or off. And we know the three biggest problems from real players.

---

## Phase 2: Two roles that feel different

Today a Strike and a Block are the same tap. Different color, same feeling. The Redirect is the only trick that belongs to one role.

### New ways to press

Same four buttons. One idea for each role first:

| | The trick | How it feels |
|---|---|---|
| **Striker: WIND-UP** | Press, hold, and **let go on the beat** | Like pulling back a bow. You hit when your finger goes *up* |
| **Warden: SHIELD AND PARRY** | **Hold one lane** and block or parry with your other fingers | One finger is the wall, the others work |

Together: the Warden holds the shield and parries. The gold opens. The Striker lets go into the gold.

- [ ] **Small practice level (M)** with only these two, about 16 bars, on a branch. No real song changes for this.
- [ ] 👥 Both makers play both roles, three times each.
- [ ] Each trick stays only if both say: *it feels different from a tap, and my fingers could do it.*
- [ ] 👥 Try it with two people on one keyboard. Some keyboards lose keys when many are held at once.

**If we want more, or one of them doesn't work:**

- [ ] Warden: **WIDE GUARD.** Two lanes at once for the biggest attacks, like slamming a gate shut.
- [ ] Striker: **DRILL BEND.** A long note that moves to the next lane, and your finger follows.
- [ ] Striker: **SLASH.** One quick cut over two lanes.

Two or three new tricks are enough. Every trick also has to be learned.

- [ ] **Build the winners properly (L):** how they look on both boards, sounds, online, the computer partner. Rule 1 in `docs/DESIGN.md` says "only tap and hold", so change it on purpose.

The real songs get the new tricks at the end of Phase 3, not now. Every changed song needs its music made again, so we change the notes only once.

### Simpler rules

Ten rules at once is a lot for two people who also keep swapping.

- [ ] **Keep and teach:** the gold Window, the star, the swap, holding together.
- [ ] **Explain with fewer words:** full Charge = big hit.
- [ ] **Switch off one at a time, and see if anybody misses it:**
  - [ ] The swap you can call yourself with the Link button. Did you ever do that on purpose?
  - [ ] Cover notes and jammed lanes. Only 14 of 1,373 notes, but the most exceptions.
  - [ ] Pressure (a miss makes the next attacks hurt more).
- [ ] Let the bots play all levels again, and set the boss health new if it got too easy or too hard.
- [ ] One sentence for each role. First try: **STRIKER: hit it, and when it's gold, miss nothing. WARDEN: stop it, the diamond makes the gold.**

**Done when:** with the colors hidden, you can feel which role you are. And someone new can explain the gold, the diamond and their job after one song.

---

## Phase 3: Make it easy to learn

Start this only when the tricks from Phase 2 are decided. Otherwise we teach the wrong ones.

### The order

- [ ] Agree on one order for new things. Suggestion:
  1. two lanes in the middle
  2. all four lanes
  3. Parry, gold, star
  4. the swap
  5. holds
  6. Charge and the big hit
  7. holding together
  8. faster notes
  9. the rest: Redirect, sudden swaps, two notes at once, and the new tricks from Phase 2, one at a time
- [ ] One new thing at a time, and play it at least four times before it gets mixed.
- [ ] A small check that prints when every song brings what (S). *Today Iron Cantor shows about twelve things in its first minute. About five of them are new after the lesson, most of them in the last 15 seconds.*

### The tutorial

The lesson we have is a song with captions. It goes on, even if you understood nothing.

- [ ] **Test version with four steps (L).** Each step waits until you got it, and repeats if not. After three tries you may go on anyway.
  1. Press each of your buttons. No beat yet.
  2. Hit notes in two lanes.
  3. Parry, gold, star.
  4. Swap, and do it again with the other job.
- [ ] 👥 One person who never saw the game plays it. We say nothing.
- [ ] Then finish it, for two people on a couch and for SOLO. Online players do it before they connect.
- [ ] Metronome stays, as the first real song.
- [ ] A second short tutorial for the harder things, before Iron Cantor.

### The levels

- [ ] **Show the way, don't lock it (M).** The next level is marked NEXT. Everything can still be played, because four levels are few, and a friend may visit for one evening.
- [ ] Save how far you got and how often you tried, not only wins.
- [ ] **Change the songs once (L).** Put in the new tricks, and give each level its own trick to learn. If new players are still lost, make the first half of Iron Cantor simpler too. Then make the music again in today's sound, and let the bots check the balance. The new sound comes in Phase 7.

**Done when:** two people who never saw the game finish the tutorial and Metronome without our help, and want another song.

---

## Phase 4: A look and a story of its own

The best idea in the game is already there: **the bosses are living music machines, and the two players are tied together by one cable.** The neon hides it. The whole vibe changes: colors, rooms, light, letters and sound.

### Pick the look

- [ ] **Three quick pictures (S)** of the same moment in a fight:
  - **A. Hall of Machines.** An old museum of music machines at night. Ivory, grey metal, dark wood, one warm lamp. *My pick.*
  - **B. Stained glass.** Every room is a glowing church window.
  - **C. Two-ink poster.** Cream paper, black, orange and blue. The boldest and the most work.
- [ ] Put a matching font into each picture, so we pick the look and the letters together.
- [ ] 👥 Each maker picks alone. Then compare.
- [ ] **One fight, really playable (M):** Iron Cantor in the new look, on a branch. Both play it.
- [ ] 👥 Play it on the weak laptop too. Is it still fast enough?
- [ ] Yes or no. Don't paint the rest before a yes.

**Keep in every look:** orange pointing up is the Striker, blue pointing down is the Warden, gold is only the Window, violet is only holding together. So no shiny brass, or it looks like a Window. **New rule: only things that mean something may glow.**

### Build it (L)

- [ ] Notes, lanes and bars
- [ ] Iron Cantor and its room
- [ ] The two fighters and the cable
- [ ] Metronome
- [ ] Merry Ruin and Janus
- [ ] The tutorial
- [ ] The pause menu. All other menus and the results come in Phase 6
- [ ] Check it in grey and with a color-blindness filter, with LESS FLASHING on and off ⭐

### The story

Small, and in few words. Nobody can read while playing. Suggestion, if we pick the Hall of Machines:

> These machines were built to be played by two people. Nobody came for years, so they started playing by themselves. You two are the night keepers. They aren't evil. They want to be played.

| Machine | Its line |
|---|---|
| Metronome | IT HAS WAITED A LONG TIME TO COUNT FOR TWO |
| Iron Cantor | IT SINGS BOTH PARTS. TAKE ONE BACK |
| Merry Ruin | NOBODY TOLD IT THE PARTY IS OVER |
| Janus | IT OPENS ONLY FOR TWO WHO ARE ONE |

- [ ] Agree on the story (S). Also: who is the second keeper in SOLO?
- [ ] One line before the first note of each song (M). The lines in the lobby and in the results come in Phase 6, when those pages are made new.
- [ ] A short ending after Janus.
- [ ] Put the words in their own file, **not** in `songs/`. A changed word there stops old and new versions from playing online together.

**Done when:** both makers like one whole fight in the new look, nothing in a fight still has the old one except the letters (they come in Phase 5), and a new player can say who the two are and what the machines want.

---

## Phase 5: Name, logo and font

In this order: name, font, logo. The logo is made of the name, so the other way round means making it twice.

### The name ⭐

We searched for TwinStrike on 2027-01-02. No game on Steam has the name. But a phone game called **Twin Strike: Action RPG** just came out, with two heroes who switch. Twin Strike is also a well-known card in Slay the Spire.

- [ ] 👥 Each maker writes down five other names that fit two people, one cable and music machines.
- [ ] Look up each one on Steam, the phone stores and the web.
- [ ] Pick one: keep TWINSTRIKE, keep it and add a second line, or take a new name. *My pick: a second line or a new name, so people find us when they search.*
- [ ] Before we pay for anything: let someone who knows about trademarks check the name. We can't do that ourselves.

### The font

Today every letter is drawn by our own code. There are only capitals, all thin, and that's a big part of the neon feeling.

- [ ] **Use real fonts (M).** Two free ones that may be used in a game we sell: a **loud** one for names and big words, and a **plain** one for everything you have to read.

| Look from Phase 4 | Loud | Plain |
|---|---|---|
| Hall of Machines | Big Shoulders | Sofia Sans Condensed |
| Stained glass | Grenze Gotisch | Fira Sans Condensed |
| Two-ink poster | Alfa Slab One | Archivo |

- [ ] Keep our own drawn signs for the gamepad buttons and arrows. Many fonts don't have them.
- [ ] Read the licence file of each font, and keep it with the game.
- [ ] Capitals for short words, normal letters for sentences.
- [ ] **Bigger small letters (M).** Some are only 9.5 pixels. Nothing smaller than 18, so you can read it from a couch and on a Steam Deck.
- [ ] Check every screen with the picture tool. New letters are wider or narrower, so some words won't fit.

### The logo

- [ ] **A sign and a name.** The sign is an arrow up and an arrow down, tied by the cable. The name is written in the loud font.
- [ ] **Nine rough ones (S),** only in black. Make them tiny (120 x 45, the smallest on Steam). Throw out what you can't read.
- [ ] 👥 Each maker picks two alone. Then show the best ones to three to five people for two seconds: *What did it say? What kind of game is it?*
- [ ] Only then add color. No gold in it, because gold means the Window. Today the word STRIKE is in the Warden's blue, so fix that too.
- [ ] The icon for the program, sharp at 16 pixels.
- [ ] **The title moves (M):** the two halves fly in, hit together on the first beat, and the cable lights up. With LESS FLASHING it just fades in.

**Done when:** someone who sees the tiny logo for two seconds can read the name, and every screen of a fight uses the new fonts.

---

## Phase 6: Simpler menus

Same things, fewer rows.

| Page | Rows now | Rows after | How |
|---|---|---|---|
| Main menu | 6 | 4 | PLAY, LEARN, OPTIONS, QUIT |
| Lobby | 5 to 7 | 5 | START, LEVEL, WITH, PLAY ON, BACK |
| Options | 25 in 5 tabs | 15 in 3 tabs | See below |

- [ ] **PLAY** opens the lobby the way you left it. One big row, **WITH**, picks SAME SCREEN, ONLINE or SOLO. *So the three ways to play become one row.*
- [ ] **LEARN** is the tutorial and HOW TO PLAY in one place. The cursor starts there until you finished the tutorial.
- [ ] **The lobby (L):** all four levels next to each other with your rank. PRACTISE is a sixth row that only shows up after you tried a song. With two people on one computer, PLAY ON is two boxes next to each other, one for each player. YOU START AS goes away: the song makes you play both roles anyway.
- [ ] **Options (M):** three tabs.
  - **Game (5):** note speed, no-fail, board, less flashing, calibrate.
  - **Picture and sound (5):** screen, overall volume, music, effects, MORE.
  - **Behind MORE (3):** FPS limit, show FPS, where the sound comes out.
  - **Buttons (2):** layout and rumble. CUSTOM still shows its five buttons.
- [ ] **Where the other rows go:**
  - Into another row: resolution (into screen), V-Sync (into FPS limit), screen shake (into less flashing), the three delays (behind calibrate).
  - Decided by us: button letters and TIMING BALL, once the main board is picked.
  - Gone: hints (always on), mute in background, and "buttons of" (the page follows whatever you press).
- [ ] B on a gamepad goes back everywhere. In the lobby you *hold* it, because with CLASSIC buttons it is also one of your four.
- [ ] The new look, logo and fonts on every menu page.
- [ ] The story lines in the lobby and in the results.
- [ ] ⭐ **Results that tell you one thing (M).** "3 MORE FOR AN A." "THE STAR: 4 OF 10." Then NEXT LEVEL, or practise the part you missed most.

**Done when:** someone new gets from the title into a song without asking anything, and no page makes them wonder if they should have set something first.

---

## Phase 7: Sound, and reasons to come back

- [ ] 👥 **Listen (S).** Three people listen to all four songs and say what is too loud or annoying. Nobody has done this yet.
- [ ] One song with new sounds that fit the new look (M). Compare old and new without knowing which is which.
- [ ] If the new sounds win: all four songs and all hit sounds get them (L).
- [ ] Each machine gets its own roar and its own swap warning.
- [ ] ⭐ Show what got better since last time: LINK SCORE +6%.
- [ ] ⭐ Small goals for the pair: NO WINDOW LOST, BOTH ROLES ABOVE 90%.
- [ ] ⭐ The cable gets tighter and the lamps go on while you two play well.
- [ ] 👥 **Is four songs enough to ask for money?** It's about eight minutes of music today. Probably not.
- [ ] Now is the time for new songs and bosses, or harder versions of the old ones.

**Done when:** a new pair asks for another round without us offering it.

---

## Phase 8: Steam

Valve changes its rules sometimes. These are from 2027-01-02, so check them again before you plan a date.

### Get ready

- [ ] 👥 The three pairs from Phase 1 play again. Are their three problems gone?
- [ ] 👥 **Talk about money first.** What does the game cost? Who signs and owns the bank account? How do you two share? Write it down.
- [ ] Decide about the free version and the open code (Phase 0).
- [ ] If the weak laptop is below 60 FPS: a LIGHT picture option.
- [ ] Credits, licences, and a list of what was made with which tool.

### Online without Tailscale

- [ ] **A small test first (M):** two Steam accounts, one invitation, messages both ways. A free add-on for Godot exists, called GodotSteam.
- [ ] **INVITE A FRIEND (L).** No address to type, no second program. The fight itself stays the same.

### The store page

- [ ] The fee is $100 per game. You get it back once the game has sold for $1,000. After paying you have to wait 21 days before you can release. Valve also checks your name, bank account and tax papers. That can take up to 30 days, so start early.
- [ ] At least five real pictures from the game, the store pictures in all sizes, and the logo on a clear background.
- [ ] A 30-second video. First shot: the swap.
- [ ] **Say that AI helped make it.** Steam asks about pictures, music and texts that players see and hear.
- [ ] Put the COMING SOON page up early, but only with the new look. It has to be up at least two weeks before the game comes out.

### Demo and release

- [ ] A demo: the tutorial, Metronome and Iron Cantor.
- [ ] **Steam Next Fest.** A big week for demos, and a game may join only **once**. February 2027 is cancelled. June 2027 is possible if we're really ready. *Pick: the one after that, in autumn 2027.*
  - The store page must already be public.
  - Sign up about 7 weeks before (for June: by April 25).
  - Send the demo at least 3 weeks before, or 5 weeks if the press should see it.
- [ ] Before the release: send the page and the game to Valve at least a week early, better more. They check both.
- [ ] Release.

**Done when:** a stranger finds the page, buys it, and finishes a song with a friend, without asking us anything.

---

## Rules while we work

1. **One test at a time.** Two new things at once, and we don't know which one was good.
2. **Try it before you finish it.** A rough version, two people, one song. Then decide.
3. **Every merge into `main` goes out to everybody by itself.** Tests and half-finished looks stay on a branch.
4. **Change songs last, and all at once.** When a note changes, its music has to be made again.
5. **When a rule or a button changes:** new numbers in `docs/DESIGN.md`, the three bot tests, and a higher `PROTOCOL` number in `src/online/same_game.gd`. Then an old and a new game can't connect by mistake.

## Not now

- A new boss, until Phase 7. First we find out what the game is.
- New hit windows.
- A new extra button.
- Locked levels.
- A story with long scenes.

## What we learned

After each session write one line: date, who played, on what, and the one thing that stood out.

-
