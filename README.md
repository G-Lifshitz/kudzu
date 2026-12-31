<div align="center">

<img src="assets/icon.png" width="128" height="128" alt="Kudzu icon: a blue folder sinking into vines">

# Kudzu

**The files you ignore get overgrown.**

A tiny Mac menu bar app that lets nature reclaim your messy desktop. Named after the vine
that swallows whatever is left standing.

![macOS 13+](https://img.shields.io/badge/macOS-13%2B-2f9c6b) ![Swift 6](https://img.shields.io/badge/Swift-6-e0924e) [![Website](https://img.shields.io/badge/website-try%20it-9fd98c)](https://g-lifshitz.github.io/kudzu/) [![MIT license](https://img.shields.io/badge/license-MIT-7d7596)](LICENSE)

<img src="assets/demo.gif" width="720" alt="An animation of a made-up desktop. Four folders are slowly overgrown by jungle, a monkey runs along the top of a window, one folder is opened and bursts into flowers, and then the desktop changes into seven other sceneries.">

</div>

## What happens

| Ignored for | Your file |
|---|---|
| 🌫️ **A week** | gathers dust |
| 🌱 **A month** | grows moss |
| 🌿 **Three months** | is swallowed by jungle, and a monkey moves in |
| 🌸 **Then you open, move or delete it** | it bursts into flowers and comes up clean |

It only draws on top of the desktop. Clicks reach your files through the plants, and your files
are never changed. Only the strip of ground along the bottom takes clicks for itself, and you can
switch that off.

Vines creep from one old file to the next once both have been ignored for a month. They go around
the file names, never over them, and have a switch of their own.

In Desert, Ocean and Summer every file gets a little sand or a shell from the start.

## Pick a scenery

Open **Settings…** in the 🌿 menu. Each one dresses the whole desktop, and old files get
overgrown in its own way.

<img src="assets/sceneries.png" alt="The eight sceneries: Jungle, Forest, Desert, Winter, Ocean, Summer, Spring and Autumn, each with an overgrown folder.">

| | On your desktop | In files you ignore |
|---|---|---|
| 🌴 **Jungle** | banana plants, monsteras and fireflies | moss, vines and a monkey |
| 🌲 **Forest** | pines, mushrooms and falling needles | pinecones, ferns, more pines and a squirrel |
| 🌵 **Desert** | dunes, cacti and a tumbleweed | sand, cacti and a meerkat |
| 🐠 **Ocean** | coral, bubbles and passing fish | seaweed, a reef and a crab |
| ❄️ **Winter** | falling snow, a snowman, snow on every icon | frost, icicles, fir trees and a penguin |
| 🌷 **Spring** | flowers and drifting petals | grass, tulips, a cherry tree and a rabbit |
| 🏖️ **Summer** | a beach with palms, a parasol and a ball | shells, a sandcastle, a palm and a crab |
| 🍂 **Autumn** | pumpkins and falling leaves | leaf piles, red creeper and a squirrel |

**Automatic** follows the seasons for you.

## Install

You need macOS 13 or later, on Apple silicon or Intel. On an Intel Mac, only a script has tried it so
far, on macOS 15: opening and dragging files, planting, feeding and clicking the animals and a rare
find all worked. If you use one, [tell us how it goes](https://github.com/G-Lifshitz/kudzu/issues).

1. **[Download the latest release](https://github.com/G-Lifshitz/kudzu/releases/latest)**
   (the `.dmg` file), open it and drag the app into Applications.
2. Open the app. It's signed and checked by Apple, so macOS only asks whether you want to open
   something from the internet.

Look for 🌿 in the menu bar. If it didn't get that far,
[tell us where it stopped](https://github.com/G-Lifshitz/kudzu/issues/23).

> Coming from version 0.1.0? That was called Desktop Jungle. Kudzu keeps your settings and offers
> to move the old app to the Trash.

<details>
<summary><b>Or build it yourself</b></summary>

<br>

You need Xcode or its command line tools
(`xcode-select --install`) with Swift 6.

```sh
git clone https://github.com/G-Lifshitz/kudzu.git
cd kudzu
./scripts/install.sh
```

That builds the app, puts it in Applications and opens it. macOS asks for Accessibility again
after each build. `KEEP_PERMISSIONS=1 ./scripts/install.sh` avoids that, but then any app that
calls itself Kudzu would get that permission too, so it's only for working on the app.

</details>

A welcome window explains the two permissions it needs:

- **Desktop folder**, to see how long files have been ignored.
- **Accessibility**, to see where each icon is. If you downloaded the app, macOS asks for this one again after an update.

🔒 There is no network code in the app. Nothing leaves your Mac. It can't tell you about new
versions either: **Help > Look for Updates** opens the download page in your browser.

<details>
<summary><b>Uninstalling</b></summary>

<br>

Turn off **Open at login** in Settings, quit, and move the app to the Trash.

</details>

## Play with it

- **The ground**: click it to plant something, click that to pick it. Shake a tree and
  see what falls out, or who. Kick the ball. Brush past things and they sway.
- **The animals**: a couple of them live on the ground. They stroll, eat, sit about and look at
  your pointer. Click one and it jumps. At night they sleep, unless you wake one.
- **Feeding**: right-click the ground and choose **Feed**, or shake a tree. They come running.
- **Your windows**: snow, leaves and sand settle on top of windows that keep still, and
  fall off when you move them. Now and then an animal runs along the top
  and jumps to the next window if it's close enough.

What you plant stays until you pick it, or
right-click the ground and choose **Remove All … Plants**. If that was a mistake, choose
**Put Plants Back** in the same menu.

## Find the rare ones

Now and then something rare turns up on the ground and twinkles for a minute or two. Click it
to add it to your **Journal**, in the 🌿 menu, with the date you found it. Every scenery has
three of its own, 24 in all. The Journal shows only the outlines of the ones you're missing.

## Leave your mark

Deal with an overgrown file, and it leaves something on the ground near where it was. The older
the file, the bigger the thing:

| Ignored for | It leaves |
|---|---|
| a week | a pile of stones |
| a month | a carved standing stone |
| three months | whatever suits the place: a longhorn's skull, a rusty anchor, an axe in a stump, a sword in a rock |
| a year | a ruined gate |

Click one to see how old the file was. That's all it remembers: no names. While this is switched on,
the Journal also counts the overgrown files you deal with. Right-click the ground to clear them away, or to put them back.

## Fill the whole desktop

Switch on **Scenic background** in Settings, under Scenery, and the scenery gets a view of its own behind
your icons: hills, dunes, mountains or a reef, by day and by night. It only covers your wallpaper and never
changes it. Switch it off, or quit Kudzu, and your wallpaper is back.

## Show it off

**Share a Picture…** in the 🌿 menu makes a picture of your desktop to copy, share or save, with a
line underneath saying how bad it's got. File names and previews are never in it: every file is
drawn as a plain icon of its kind. Your wallpaper stays out too, unless you switch it on. With the scenic background on, the picture has that.

## Your Mac changes the world

| When | The scenery |
|---|---|
| 🌙 **Evening comes** | goes through dusk into night: stars, the real phase of the moon, an owl, glowing mushrooms and a sleeping animal you can wake |
| 🪫 **The battery is low** | wilts and keeps still, then perks up when you plug in |
| 🌋 **Your Mac is hot or working hard** | the jungle's volcano wakes, the desert hazes over, the snowman slumps, and most movement stops |
| 💾 **The disk is nearly full** | gets crowded with undergrowth |
| 🎉 **You come back after a long break** | you catch the animals having a party |
| 🕸️ **It's been a week without a restart** | cobwebs grow in the corners |

See any of them right away under **Preview** in the 🌿 menu. **Stop Preview** ends them all.

## Keep only what you like

Everything has its own switch in **Settings…**: the volcano, the snow, the owl, the
fireflies, the piles on your windows, all of it.

## Easy on your Mac

Whatever windows cover keeps still, and after 20 seconds in another app the whole desktop
does. Go back to it and it carries on. **Settings > Energy** lets you choose *Always moving*,
*Rest while I work* or *Always still*, and shows what Kudzu uses and which things cost the most to draw.
[What we measured, and what we don't know](docs/energy.md).

## Pick a style

| | Dust → moss → jungle, with a monkey → bloom |
|---|---|
| **Botanical** | <img src="assets/style-botanical.png" width="600" alt="Botanical style"> |
| **Paper Cut** | <img src="assets/style-paper-cut.png" width="600" alt="Paper Cut style"> |
| **Pixel** | <img src="assets/style-pixel.png" width="600" alt="Pixel style"> |

## Things to try

- 🐒 **Monkey** if you can't wait for one. They come by every few minutes. Other sceneries send their own animal.
- 🕰️ **All Files Old** to see a jungle on a tidy desktop.
- 🌸 **Flowers** to make everything flower without touching a file.

All of them are under **Preview** in the 🌿 menu.

<details>
<summary><b>How it works</b></summary>

<br>

- **Icon positions** come from Finder's accessibility tree, which gives exact
  frames and file URLs. Without that permission it draws nothing.
- **Stacks** are drawn at the stage of the most neglected file inside. Finder
  doesn't list a stack's files, so they are sorted by kind using macOS's own
  rules and translated names. When stacks are grouped by date or tag and there is
  more than one, the files can't be told apart and nothing grows on them.
- **Age** counts from when a file was last modified, added to the Desktop or
  opened. macOS doesn't record opening web links, so the app also notes
  double-clicks on desktop icons, in its own preferences.
- **Changes**: Finder sends no notification when an icon moves. The app reacts to
  desktop selection changes, mouse releases while Finder is active, folder writes
  and disks mounting, with a check every 30 seconds for anything else.
- **Art** is drawn in code. `Plant` decides once per file where everything grows,
  from the file's name and its icon's outline; `PlantPainter` draws it at a given
  age and style. Finished pictures are kept, so nothing is redrawn unless a plant
  changes or something is animating.
- **The animals** are idle most of the time. macOS plays each walk by itself, along a path
  worked out once, and they never cross an icon or its name.
- **Moving things** only move where no window covers them, and not in Low Power Mode
  or with Reduce Motion on. By default they also rest while you work in another app. Disks and servers get no plants.
- **The ground** takes the mouse only while the pointer is on it or on something standing
  there. With clicking switched off, it never does. Icons, their names and the rest of the desktop always belong to Finder.
- **Windows**: macOS tells any app where windows are without a permission. The app looks
  up to twice a second and while you drag something, not at all when nothing it draws can be
  seen, and never sees what's in them or what they're called.
- **Rare finds** come every half hour or so, only where no window covers the ground, and more
  often ones you haven't got. The journal is kept in the app's own preferences.
- **What old files leave** is kept there too, as a place, an age and a number to draw it from.
  Renaming a file isn't dealing with it.
- **Shared pictures** are drawn from scratch, so the app never records your screen and doesn't
  need permission to. The code that draws them is never given a file's name.
- **The state of the Mac** needs no permission. macOS announces most changes, and one check
  every 30 seconds covers the rest. Dawn and dusk go by the date and clock, so they're
  approximate, and the app never asks where you are.
- **Automatic** goes by the date and your Mac's region, so July is winter in Australia.

</details>

<details>
<summary><b>Development</b></summary>

<br>

```sh
./scripts/build-app.sh   # makes build/Kudzu.app
swift test
./scripts/make-icon.sh   # makes the app icon and preview picture from design/icon.png
./scripts/make-dmg.sh    # makes a disk image for Apple silicon and Intel
```

Log what the app sees, and speed things up for testing (`-restless YES` keeps the animals busy, `-findSeconds 10` brings rare finds):

```sh
open --stdout /tmp/kudzu.txt "build/Kudzu.app" --args --debug -pretendOld YES -squirrelSeconds 10 -settleSeconds 5 -scenery ocean
```

Get a picture of all the art without running the app:

```sh
KUDZU_SHEET=/tmp/sheet.png swift test --filter testContactSheet
```

Make the clip and pictures in this README again after changing the art:

```sh
KUDZU_README=assets swift test --filter ReadmePictures
```

The [website](https://g-lifshitz.github.io/kudzu/) is in `site` and goes live with each release, or by hand with `gh workflow run site.yml`. Its pictures come from the app's own art:

```sh
./scripts/site-art.sh
```

Fill the Desktop with made-up overgrown files to try things on, then take them away again:

```sh
swift scripts/clip-files.swift start
swift scripts/clip-files.swift stop
```

</details>

## License

[MIT](LICENSE)

The app's icon was made with an AI image generator. Everything the app draws on your desktop is drawn by its own code.
