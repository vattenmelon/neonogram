# NEONOGRAM

A futuristic nonogram (picross) puzzle game for the Commodore 64, written
in 6502 assembly.

## Features

- **50 difficulty-ramped levels** — grids grow from 5×5 up to 15×15 and the
  fill density tightens toward the hardest ~50% as you progress. After
  level 50 the game continues endlessly at maximum difficulty.
- **Non-deterministic puzzles** — every level is generated procedurally at
  play time. The RNG is seeded from the CIA hardware timers at the moment
  you press fire on the title screen, so no two runs are the same. Any
  grid that satisfies all row/column clues counts as solved, so every
  puzzle is always solvable.
- **PULSE SCAN (unique feature)** — you carry a scanner with limited
  energy. Firing it (S key) briefly reveals the hidden truth of the 3×3
  cells around your cursor as decaying "ghost" glyphs (green square =
  filled, red diamond = empty). Completing a row or column **recharges
  one unit** — a solve-to-recharge economy: spend information now, earn
  it back by playing well. Unused energy pays 50 points per unit at the
  end of each level.
- **Hex clues** — clue numbers are shown as single hex digits (A=10 … F=15)
  to keep 15×15 boards compact. Solved lines dim their clues.
- **Arcade pressure** — every level has a countdown (30 + 2·size² seconds,
  PAL timing). The last 10 seconds tick audibly. Timeout = signal lost.
- **SID sound effects, no music** — cursor blips, fill thumps, line-complete
  chimes, the scan sweep, a win fanfare and a falling "connection lost"
  sweep. Between them: silence, as the void intended.
- **Savable high scores** — the top-8 table is saved to disk (drive 8,
  file `HISCORES`) and loaded on startup. Enter your 3-letter handle with
  keyboard or joystick.
- **Title screen** — runtime-generated 2× "big letter" logo with a colour
  shimmer, high score table and instructions.

## Controls

| Action        | Joystick (port 2)  | Keyboard          |
|---------------|--------------------|-------------------|
| Move cursor   | stick              | cursor keys       |
| Fill cell     | tap fire           | SPACE             |
| Mark cell (X) | hold fire          | X                 |
| Pulse scan    | —                  | S                 |
| Abort run     | —                  | Q (or RUN/STOP)   |

Marks are visual aids only; filled cells are what count. Score: 25 points
per completed line, plus per-level bonuses for remaining time, remaining
scan energy (50 each) and grid size.

## Building

Requires [ACME](https://sourceforge.net/projects/acme-crossass/) and
[VICE](https://vice-emu.sourceforge.io/) (`c1541` for the disk image,
`x64sc` to play):

```sh
brew install acme vice
make        # builds build/neonogram.d64
make run    # boots it in VICE
```

Run from the `.d64` (not the bare `.prg`) if you want high scores to
persist.

## Testing

`scripts/drive.py` drives an automated end-to-end session (title → play →
solve → game over → high score entry → disk save) through VICE's remote
monitor, taking screenshots along the way (written to `tmp/`, which
also collects emulator logs and the assembler symbol list):

```sh
python3 scripts/drive.py full     # warp-speed full game flow
python3 scripts/drive.py play     # realtime input mechanics
python3 scripts/drive.py persist  # verify high scores survive reboot
```

Debug keys (in-game): `@` auto-solves the level, `*` drains the timer to
6 seconds.

## Technical notes

- PRG loads at $0801 (BASIC stub `SYS 2061`), RAM charset at $3800,
  game state at $C000. The cursor is sprite 0; screen is text mode with
  custom glyphs for cells, gauges and the logo (generated at init by
  pixel-doubling the ROM font).
- The timer counts 50 frames per second (PAL). On NTSC machines the
  countdown runs ~17% fast — consider it hard mode.
- High scores are written with KERNAL SAVE (`@0:HISCORES`); load/save
  errors are silently ignored so the game also runs happily from tape or
  a bare PRG.
