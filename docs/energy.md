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

| | Version 0.4.0 | Version 0.5.0 |
|---|---|---|
| **Resting while you work** (Winter, two windows open) | doesn't rest: 12.0 (11.8 to 12.4) | 0.0 (0.0 to 0.1) |
| Forest at night | 17.0 (15.4 to 17.6) | 8.1 (7.9 to 9.1) |
| Jungle | 7.5 (7.1 to 7.8) | 7.2 (7.1 to 7.9) |
| Forest | 7.7 (7.3 to 7.9) | 9.0 (8.2 to 9.3) |
| Desert | 3.9 (3.6 to 5.1) | 5.0 (4.5 to 5.4) |
| Ocean | 8.1 (6.8 to 8.9) | 7.2 (7.1 to 8.0) |
| Winter | 11.2 (10.3 to 11.3) | 11.1 (10.1 to 12.6) |
| Winter, two windows open | 12.0 (11.8 to 12.4) | 12.2 (11.9 to 12.7) |
| Spring | 8.7 (7.7 to 8.9) | 7.7 (7.4 to 8.3) |
| Summer | 8.2 (8.0 to 8.9) | 7.2 (6.9 to 7.7) |
| Autumn | 8.2 (7.5 to 8.4) | 7.2 (5.7 to 8.2) |

So watching it by day costs about what it did. A second run at the same time put every scenery within
0.6 of version 0.4.0, up or down, which is no real difference. What's cheaper is the night, and
above all everything you aren't looking at.

Behind a window that fills the screen, Winter went from 9.8 (9.6 to 11.0) to nothing we could measure,
and Summer from 4.5 (4.2 to 4.9) to 0.1. In full screen it already cost nothing.

Version 0.4.0 had already limited how often macOS redraws. Without that limit most sceneries cost
about 12 to 19% by day, and Desert about 6%.

## What moves, one thing at a time

With everything else switched off:

| | WindowServer | In Settings |
|---|---|---|
| Falling snow | 7.7 (7.6 to 8.7) | High |
| Fireflies | 6.7 (6.5 to 6.9) | Medium |
| Bubbles | 6.6 (6.1 to 6.8) | Medium |
| Falling leaves | 6.2 (6.1 to 6.8) | Medium |
| A sleeping animal | 5.9 (5.7 to 6.0) | Medium |
| Snow falling on windows | 5.8 (5.8 to 6.4) | Medium |
| Butterflies | 5.8 (5.8 to 6.8) | Medium |
| Jellyfish | 5.7 (5.4 to 6.4) | Medium |
| Fish | 5.7 (5.7 to 6.2) | Medium |
| Tumbleweed | 2.9 (2.8 to 3.1) | Medium |
| Animals on the ground | 1.9 to 3.8 in two runs, depending on how much they walk | Medium |
| The owl | 0.7 (0.6 to 0.7) | Low |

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
- **It redraws less often.** 30 times a second instead of 60 or 120. We tried 20, which was up to a
  third cheaper, but on a 60 Hz display it came out as an uneven 16 or so, and the snow fell in jerks.
  The fireflies used to ignore the limit and now keep to it, which is what makes the night cheaper.
- **It looks less often.** With nothing of its own to see, it stops checking where windows are.

## How we measured

`scripts/measure.sh` runs on GitHub's own Macs: a virtual Apple M1 with macOS 15 and a screen of
1024 by 768 at 60 frames a second. It compares every case with the same Mac without Kudzu, just
before and just after, for 20 seconds at a time, in three rounds in a different order each time.
To run it, start the **Measure** workflow by hand. The numbers above come from runs
[1](https://github.com/G-Lifshitz/kudzu/actions/runs/52631786782),
[2](https://github.com/G-Lifshitz/kudzu/actions/runs/52635895121),
[3](https://github.com/G-Lifshitz/kudzu/actions/runs/52650113180),
[4](https://github.com/G-Lifshitz/kudzu/actions/runs/52757357219) and
[5](https://github.com/G-Lifshitz/kudzu/actions/runs/52757363075).

## What we don't know

- What it means in watts or hours of battery, or on a real MacBook with a sharp or 120 Hz screen.
- Why WindowServer once jumped to about 70% for every moving scenery, late in our very first run.
  It didn't happen in any run since.
- Whether everything rests properly with several displays on a real Mac. The tests cover it, but
  the test Mac has only one.
- Kudzu can't tell when an ordinary app's window is see-through. What's behind one keeps still.
