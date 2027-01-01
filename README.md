# TwinStrike

**A two-player co-op rhythm game. One strikes, one guards, and the machine keeps swapping you.**

![The Warden's parry has opened a Window, so the Striker's lanes are gold](docs/images/window.jpg)

You and a friend are linked together against a living machine, and its pulse is the song. The **Warden** parries its attacks on the beat. A clean parry cracks its armour, and for a few beats everything the **Striker** does counts double, triple, or more. Then the machine flips the Link, and you trade jobs in the middle of the fight.

There is a short lesson and three full levels, each about two minutes long:

| | |
|---|---|
| **Metronome** ◆ | The lesson. It teaches both roles, ticks along with you, and can't beat you. **Start here** |
| **Iron Cantor** ◆◆ | A pipe organ that woke up. The first real fight |
| **Merry Ruin** ◆◆◆ | A carousel nobody could switch off. A waltz that climbs higher with every turn |
| **Janus** ◆◆◆◆◆ | A gate with two faces. Drum and bass, and it lies about when you swap |

![Merry Ruin: a role swap is two beats away](docs/images/merry_ruin.jpg)

![Janus: an emergency swap, one beat before it lands](docs/images/janus.jpg)

## Play it

**On Windows:**

1. Download [TwinStrike-windows.zip](https://github.com/YousifAlSaeed/Twinstrike/releases/latest/download/TwinStrike-windows.zip).
2. Right-click it, choose **Extract All**, and double-click `TwinStrike.exe`.
3. If Windows says it protected your PC, click **More info** and then **Run anyway**. It says that about every small program it doesn't know yet.

**On anything else, or to change the game:** get [Godot 4.8](https://godotengine.org/download), the standard version. There is nothing else to install.

1. Clone or download this repository.
2. Open Godot, choose **Import**, and pick `project.godot`.
3. Press **F5**.

It is made for two people on one computer. If nobody is around, choose **PLAY WITH CPU** on the title screen: the computer takes the other side, plays both roles and swaps with you. Pick how good it is: Rookie, Solid or Ace.

If your partner is somewhere else, you can play over the internet. See [Play with someone far away](#play-with-someone-far-away).

## Controls

There are three layouts for every gamepad and keyboard: **MODERN**, which is the normal one, **CLASSIC**, and **CUSTOM** for your own buttons. These are the buttons for lanes 1 to 4, from left to right:

| | MODERN | CLASSIC | Link |
|---|---|---|---|
| **Gamepad** | `LB` D-pad right `X` `RB` | Striker: `X` `A` `Y` `B`. Warden: `LT` `LB` `RB` `RT` | MODERN: `LT` or `RT`. CLASSIC: D-pad |
| **Alone, keyboard, two hands** | `D` `F` `J` `K` | `←` `↓` `↑` `→` | `Space` |
| **Player 1, keyboard** | `A` `S` `D` `F` | `A` `S` `W` `D` | `Space` |
| **Player 2, keyboard** | `J` `K` `L` `;` | `←` `↓` `↑` `→` | `Enter` |

You keep the same buttons when you swap roles. Only CLASSIC on a gamepad has four buttons for each role, so there a swap means moving your hands.

Pick a layout under **OPTIONS > CONTROLS**. A picture of your gamepad or keyboard shows where the buttons are, and lights up when you press them (`LB`, `RB`, `Q` and `E` switch tabs there, so try those in the lobby). MODERN and CLASSIC are fixed. Pick CUSTOM to change buttons: it starts as a copy of the layout you had. **AFTER A SWAP** gives CUSTOM other buttons for each role. **KEYS FOR** switches between the keys for one player and for two.

`Esc` or Start pauses, and again to carry on. `F11` switches full screen. In the menus, `A` on a gamepad picks and `B` goes back. In the lobby `B` is one of the buttons you try out, so pick **BACK** there.

The options have five tabs. Switch with `Q` and `E`, with `LB` and `RB`, or click one.

| Tab | What is in it |
|---|---|
| **GAME** | No-fail, note speed, hints, one shared board instead of one each (a try-out), and for that board: button letters, and a ball on every note that shows the exact moment |
| **DISPLAY** | Window, borderless or full screen, resolution of the window, V-Sync, FPS limit and counter, screen shake, less flashing |
| **AUDIO** | Where the sound comes out, how loud everything is, mute in the background |
| **CONTROLS** | MODERN, CLASSIC or CUSTOM for the gamepad and for the keyboard, every single button, rumble |
| **CALIBRATION** | Calibrate, and the measured delays |

To use a gamepad, press any button on it in the lobby, where you also pick the level and can try your buttons. If a gamepad comes loose during a fight, the game pauses until it is back. The lobby shows a picture of what each of you plays on. Two gamepads are the most comfortable way to play. Many keyboards can't register eight fingers at once.

## How a fight works

1. The Warden hits a gold **diamond** cleanly. A **Window** opens and the Striker's lanes turn gold.
2. The Striker hits everything in the gold. Missing anything slams it shut and hurts you both.
3. The Striker lands the **star** at the end to cash the Window in. That is where most of the damage comes from.
4. All of this fills the **Charge**. When it is full, the Striker's next big hit is a **Breaker**, and for a while every block the Warden makes opens a Window.
5. When a bright line comes down the lanes, you swap roles as it reaches your buttons.

**HOW TO PLAY** on the title screen shows every note. Playing for the first time? Start with the lesson, **METRONOME**, or turn on **NO-FAIL** under **OPTIONS > GAME**. Stuck on one part? **START AT** in the lobby lets you practise from there, and so does the menu after a loss.

**Calibrate once** before your first fight. The game asks you to, and you also find it under **OPTIONS > CALIBRATION**. One of you is enough. It takes half a minute: tap to a beat you hear, then on notes you see. The game works out how late your sound, screen and buttons are and remembers it for every fight after that. Do it again when you change headphones, speakers, screen or gamepads. In the same place you can change the numbers yourself. If your hits still read as early or late, the results screen says by how much and can fix it for you.

![A role swap coming down the lanes](docs/images/swap.jpg)

## Play with someone far away

You each use your own computer. They find each other through [Tailscale](https://tailscale.com), a free program that makes your computers act as if they were in the same room.

**Once, before the first time:**

1. Both install Tailscale and sign in.
2. Get into the same Tailscale network: one of you invites the other on Tailscale's admin page. Or the one who will host shares only their computer there.
3. Both need the same copy of TwinStrike. The game checks this and says so if they differ.

**Every time:**

1. Both turn Tailscale on.
2. One of you chooses **PLAY ONLINE > HOST A GAME**. The screen shows an address that starts with `100`. Send it to your partner.
3. The other chooses **PLAY ONLINE > JOIN A GAME**, types or pastes that address, and presses Enter. The computer's name in Tailscale works too. The game remembers it for next time.
4. The host picks the level and holds **START**.

Good to know:

- The first time you host, Windows may ask whether the game may use the network. Allow it, or your partner can't get in.
- The host is Player 1. The host's **NO-FAIL** setting counts for both.
- Either of you can pause. The song goes on when you have both chosen **CARRY ON**.
- If the connection is gone for a second, the fight pauses by itself. After ten seconds it stops.
- Your own hits always feel instant. Your partner's show up as late as the connection is slow. Every press counts for the moment it was made, so a slow connection costs nobody a hit.
- Both should calibrate once, each on their own computer.

## Give it to a friend

Send them the [download](https://github.com/YousifAlSaeed/Twinstrike/releases/latest/download/TwinStrike-windows.zip). If you play online, you both need the same version.

**New versions come out by themselves.** Every time something is merged into `main`, GitHub runs all the tests, makes the zip and puts it there. If a test fails, nothing comes out. The size of the change decides the number:

| What changed | Example |
|---|---|
| Nothing in the game, only tests or documents | no new version |
| Something small, like a fix | 0.2.4 → 0.2.5 |
| Something big: a new level, 500 changed lines or more, or old and new can't play online together | 0.2.4 → 0.3.0 |
| You say so | 0.2.4 → 1.0.0 |

To decide it yourself, write `[minor]` or `[major]` in the title of the pull request. Or open **Actions > Check and release** on GitHub, press **Run workflow**, and type a number.

Every pull request also gets a zip to try, at the bottom of its **Check and release** run.

## Working on it

- [`docs/DESIGN.md`](docs/DESIGN.md): the pitch and every rule, with numbers
- [`docs/CHARTING.md`](docs/CHARTING.md): how to write a level
- [`CLAUDE.md`](CLAUDE.md): how the code is put together, and what to watch out for. Written for the next developer, with or without an AI assistant

All of the art, lettering, music and sound effects are made by code in this repository.
