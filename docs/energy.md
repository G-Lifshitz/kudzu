# What Kudzu costs your Mac

Kudzu itself does very little. The work is in the drawing: whenever something on the desktop
moves, macOS puts the picture together again, and it does that in a program of its own called
WindowServer. Activity Monitor shows that work under WindowServer, not under Kudzu. So we
measured both.

**Nothing here is about battery life.** We haven't measured that. These are shares of one
processor core, on a virtual Mac in a data centre with a small screen. Yours will differ, and
a bigger or faster screen probably costs more. What carries over best is which things
cost more than others, and what costs nothing.

## The short answer

- While you work in another app, or a window covers it: next to nothing.
- While you watch it move: roughly 4 to 11% of one core, depending on the scenery. Desert is the
  lightest and Winter the heaviest.
- Kudzu itself: 0.1 to 0.4% of one core and about 15 MB of memory.

## Before and after

What WindowServer uses, in percent of one core, on top of the same Mac without Kudzu. The first
number is the middle of three rounds, then the lowest and highest.

| | Version 0.4.0 | Now |
|---|---|---|
| Jungle | 7.8 (7.5 to 7.8) | 6.4 (6.0 to 6.4) |
| Forest | 9.1 (8.7 to 10.2) | 6.9 (6.8 to 7.3) |
| Forest at night | 18.3 (15.9 to 18.6) | 6.4 (6.0 to 6.8) |
| Desert | 5.3 (5.0 to 5.4) | 4.5 (4.0 to 5.0) |
| Ocean | 8.5 (7.7 to 8.8) | 7.1 (6.1 to 7.1) |
| Winter | 12.2 (11.7 to 12.9) | 8.8 (7.0 to 10.7) |
| Winter, two windows open | 12.6 (10.7 to 14.2) | 10.7 (8.8 to 10.8) |
| Spring | 9.2 (8.5 to 9.3) | 6.4 (6.0 to 7.0) |
| Summer | 7.4 (6.5 to 8.3) | 7.6 (7.0 to 7.8) |
| Autumn | 8.1 (8.0 to 8.3) | 6.6 (6.2 to 6.7) |
| **Resting while you work** | doesn't rest | 0.1 (0.1 to 0.1) |

Summer is no cheaper than it was. Desert and Winter with windows are probably a little
cheaper, but their ranges touch or overlap. Behind a window that fills the screen, Winter went from
9.8 (9.6 to 11.0) to nothing we could measure, and Summer from 4.5 (4.2 to 4.9) to 0.1. In full
screen it already cost nothing.

Version 0.4.0 had already limited how often macOS redraws. Without that limit most sceneries cost
about 12 to 19% by day, and Desert about 6%.

## What moves, one thing at a time

With everything else switched off:

| | WindowServer | In Settings |
|---|---|---|
| Falling snow | 7.2 (7.0 to 8.0) | High |
| Fireflies | 5.6 (4.6 to 5.8) | Medium |
| Bubbles | 5.6 (5.5 to 5.7) | Medium |
| Falling leaves | 5.4 (5.2 to 7.0) | Medium |
| Snow falling on windows | 5.4 (5.4 to 7.0) | Medium |
| A sleeping animal | 5.1 (4.9 to 5.4) | Medium |
| Jellyfish | 5.1 (4.6 to 5.6) | Medium |
| Fish | 4.9 (4.8 to 5.5) | Medium |
| Butterflies | 4.9 (4.9 to 5.1) | Medium |
| Animals on the ground | 3.8 (2.2 to 4.0) | Medium |
| Tumbleweed | 3.6 (3.5 to 4.1) | Medium |
| The owl | 0.7 (0.6 to 0.9) | Low |

Together they cost less than the sum, because macOS redraws once for all of them. Low is under 2%
and High is 7% or more. Needles and petals go by the falling leaves. Animals that run along
windows pass too rarely to measure, so their Low is a guess.

## What Kudzu does about it

- **What nobody can see keeps still.** Each part rests by itself when windows cover it, on each
  display, and carries on from where it was. In full screen everything rests.
- **It rests while you work.** After 20 seconds in another app, what's falling fades out,
  animals finish their step, and everything keeps still until you go back to the desktop or
  point at the ground. This is how it comes, because it saves nearly everything and the desktop
  still moves when you're looking at it. **Settings > Energy** also has *Always moving* and
  *Always still*.
- **It redraws less often.** 20 times a second for what floats and 30 for what walks, instead of
  60 or 120. Even the fastest snowflake moves less than four points at a time.
- **It looks less often.** With nothing of its own to see, it stops checking where windows are.

## How we measured

`scripts/measure.sh` runs on GitHub's own Macs: a virtual Apple M1 with macOS 15 and a screen of
1024 by 768 at 60 frames a second. It compares every case with the same Mac without Kudzu, just
before and just after, for 20 seconds at a time, in three rounds in a different order each time.
To run it, start the **Measure** workflow by hand. The numbers above come from runs
[1](https://github.com/G-Lifshitz/kudzu/actions/runs/52631786782),
[2](https://github.com/G-Lifshitz/kudzu/actions/runs/52635895121),
[3](https://github.com/G-Lifshitz/kudzu/actions/runs/52650113180) and
[4](https://github.com/G-Lifshitz/kudzu/actions/runs/52658269181).

## What we don't know

- What it means in watts or hours of battery, or on a real MacBook with a sharp or 120 Hz screen.
- Why WindowServer once jumped to about 70% for every moving scenery, late in our very first run.
  It didn't happen in any run since.
- Whether everything rests properly with several displays on a real Mac. The tests cover it, but
  the test Mac has only one.
- Kudzu can't tell when an ordinary app's window is see-through. What's behind one keeps still.
