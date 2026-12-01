# GWG Snake: Game Design

This document is the source of truth for the game's rules, stage numbers and content. The technical design (`docs/superpowers/specs/2026-12-01-snake-roguelite-design.md`) describes how the code is built; when the two disagree on a rule or a number, this document wins and the other is updated.

## Overview

A one-finger snake game played as a run of stages. The player steers a snake around a grid, eats food to grow and score, and clears a stage by eating enough food. The board and the snake carry over from stage to stage, so the snake keeps growing and the board keeps filling up. After each stage the player picks one of three modifier cards that change the rules for the rest of the run. From stage 2, random events disrupt play for a few seconds. The run ends when the snake dies, and the goal is the highest score.

Platforms: desktop (keyboard) and mobile (one-finger touch) from the first version, in a landscape layout.

## Controls

| Action | Keyboard | Touch |
|---|---|---|
| Turn | Arrow keys or WASD | Swipe in the direction to turn; keep the finger down and keep swiping to steer |
| Pause / resume | Esc or P | Pause button in the top-right corner |
| Confirm (start, continue) | Enter or Space | Tap the screen |
| Pick card 1, 2 or 3 | 1, 2, 3, or click the card | Tap the card |

A swipe counts once the finger has moved 30 pixels; the direction is whichever axis moved more. Up to two turns can be queued within one move, so quick inputs such as up then left both take effect on consecutive moves. A turn straight back into the snake's own neck is ignored. Turns can be queued during the countdown.

## Core rules

- The board is 30 by 16 cells. The snake moves one cell per tick in its current direction, and is drawn gliding smoothly from cell to cell; all rules work on whole cells.
- One food is always on the board while there is a free cell. Eating it adds score and makes the snake one cell longer, and a new food appears on a random free cell.
- The snake dies when its head enters a wall, an obstacle or its own body.
- Moving into the cell the tail is leaving is allowed, unless the snake is growing on that move.
- If a death is prevented (for example by Second Wind), the snake stays where it is for that tick and the player gets one tick to turn away.

## Run structure

1. The title screen starts a new run. The snake starts 3 cells long in the center of an empty board, facing right.
2. A 3, 2, 1 countdown plays before the snake moves.
3. Eating the stage's food goal clears the stage. Any running event, or event warning, ends at once and the event's items disappear.
4. The game pauses and shows three modifier cards. The player picks one.
5. The next stage starts on the same board: the snake keeps its length, position and direction, the food and obstacles stay, and one new obstacle is added. A 3, 2, 1 countdown plays, then the snake moves faster than before.
6. When the snake dies, the game over screen shows the final score, the stage reached and the modifiers taken.

New obstacles are placed on random free cells, never next to the snake or in the 3 cells ahead of its head. Resuming from pause also plays the 3, 2, 1 countdown.

There is no last stage. Stages continue until the snake dies. Because the snake keeps its length, later stages get harder from both speed and a crowded board.

## Scoring

| Source | Points |
|---|---|
| Food | 1 |
| Golden food (Golden Apple) | 5 |
| Glutton | +1 per stack on every food eaten |
| Clearing a stage | 10 × stage number |

## Stages

| Stage | Food to clear | Seconds per move | Moves per second | Obstacles on board | Clear bonus | Events possible |
|---|---|---|---|---|---|---|
| 1 | 5 | 0.150 | 6.7 | 0 | 10 | none |
| 2 | 7 | 0.138 | 7.2 | 1 | 20 | Food Rain |
| 3 | 9 | 0.127 | 7.9 | 2 | 30 | Food Rain, Blackout |
| 4 | 11 | 0.117 | 8.6 | 3 | 40 | Food Rain, Blackout |
| 5 | 13 | 0.107 | 9.3 | 4 | 50 | Food Rain, Blackout |
| 6 | 15 | 0.099 | 10.1 | 5 | 60 | Food Rain, Blackout |
| 7 | 17 | 0.091 | 11.0 | 6 | 70 | Food Rain, Blackout |
| 8 | 19 | 0.084 | 12.0 | 7 | 80 | Food Rain, Blackout |
| 9 | 21 | 0.077 | 13.0 | 8 | 90 | Food Rain, Blackout |
| 10 | 23 | 0.071 | 14.1 | 9 | 100 | Food Rain, Blackout |
| 11 | 25 | 0.065 | 15.3 | 10 | 110 | Food Rain, Blackout |
| 12+ | 5 + 2 × (stage − 1) | 0.060 (cap) | 16.7 | stage − 1 | 10 × stage | Food Rain, Blackout |

Formulas: food to clear `5 + 2 × (stage − 1)`; seconds per move `max(0.06, 0.15 × 0.92^(stage − 1))`; one obstacle added at the start of every stage after the first; clear bonus `10 × stage`. Modifiers such as Slow Time change the speed on top of these values. Without Glutton, the snake is 3 + 5 = 8 cells long when stage 1 clears and 3 + 140 = 143 cells long when stage 10 clears, out of 480 cells on the board.

## Modifiers

Modifiers are picked from cards after each stage and last for the rest of the run. Some can be picked more than once (stacked).

| Modifier | Rarity | Max stacks | Card text |
|---|---|---|---|
| Wraparound | Rare | 1 | Walls no longer kill you. Leave one edge and come back from the opposite one. |
| Glutton | Common | 3 | Each food gives +1 point and +1 length per stack. |
| Second Wind | Epic | 1 | Once per stage, survive a fatal crash. Time freezes for a moment so you can turn. |
| Slow Time | Common | 2 | The snake moves 15% slower per stack. |
| Golden Apple | Rare | 1 | Food has a 15% chance to spawn golden, worth 5 points. |

### How cards are drawn

- Three cards are drawn, with no duplicates in one draw.
- Each card is weighted by rarity: Common 60, Rare 30, Epic 10.
- A modifier already at its max stacks is never offered, and neither is one marked incompatible with a modifier the player owns.
- If fewer than three modifiers are eligible, fewer cards are shown. If none are, the pick is skipped and the countdown for the next stage starts.
- Rarity colors on cards: Common gray, Rare blue, Epic purple.

## Events

Events start on their own during play. From stage 2, after 15 to 25 seconds of unpaused play, an event is chosen from those allowed at the current stage. A banner with the event's name and icon warns the player 3 seconds before it starts. Only one event is warned or running at a time, and the next 15 to 25 second wait starts when the event ends. Event time stops while the game is paused, counting down, or the player is choosing a card.

| Event | From stage | Duration | Effect |
|---|---|---|---|
| Food Rain | 2 | 8 s | Five extra food appear on free cells. They count toward the stage goal, and any left vanish when the event ends. |
| Blackout | 3 | 8 s | The screen goes dark except for a circle of light around the snake's head. |

## Screens

- **Title:** game name and "Press Enter or tap to start".
- **HUD** (top strip): score, stage number, food progress such as `3 / 9`, icons of owned modifiers with stack counts, the active event's name with a seconds countdown, and the pause button.
- **Countdown:** large 3, 2, 1 over the board before play starts or resumes.
- **Event warning:** banner with the coming event's name, icon and a 3-second countdown.
- **Pause:** "Paused" over the frozen board, with a resume button.
- **Card pick:** three cards, each with icon, name, rarity, card text and its key (1, 2, 3).
- **Game over:** final score, stage reached and the modifiers taken; Enter or a tap returns to the title.

## Tuning values

| What | Where |
|---|---|
| Board size, start length, stage formulas, clear bonus, countdown length | `resources/run_config.tres` |
| Food and golden food score and growth | `resources/items/*.tres` |
| Modifier rarity, max stacks, card text, incompatibilities | `resources/modifiers/*.tres` |
| Event duration, first stage, weight | `resources/events/*.tres` |
| Which modifiers and events can appear | `resources/modifier_pool.tres`, `resources/event_pool.tres` |
| Rarity weights, event interval (15 to 25 s), event warning (3 s), swipe distance (30 px) | constants in `scripts/game/draft_service.gd`, `scripts/game/event_director.gd` and `scripts/game/swipe_input.gd` |
| Colors | `resources/palette.tres` |

When you change a value, update the matching row in this document.

## Adding a modifier or event

1. Write its row for the Modifiers or Events table above: name, rarity or first stage, stacks or duration, and the card text.
2. Create its script and scene in `scripts/modifiers/` and `scenes/modifiers/` (or the `events/` folders).
3. Create its definition file in `resources/modifiers/` or `resources/events/` with the values from the table.
4. Add the definition to the modifier or event pool.

The game's core code never changes to add content.

## Later

Ideas kept for after the first version: portrait layout for phones, and the variants from the brainstorm (snake with minesweeper, falling platforms, snake versus snake, snake with breakout).
