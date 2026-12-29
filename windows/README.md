# Kudzu on Windows: a prototype

An experiment for [#39](https://github.com/G-Lifshitz/kudzu/issues/39), not a release or a promise. It grows the Jungle on the desktop's real icons, at every stage, and has a tray icon with Hide Plants, All Files Old and Quit Kudzu. It only reads: it never moves, renames or changes files or settings, uses no network, needs no admin rights and puts nothing inside Explorer.

## The choice

**The Mac app's own Swift drawing code, compiled for Windows, inside a small C++ program.**

The art is what makes Kudzu, and it changes often. So it has one source: `Sources/Kudzu/Art`, used here as it is. It draws with Core Graphics, which Windows doesn't have, so `Canvas/` and `Shims/` (about 650 lines of Swift) stand in for the part it uses. The rest is Explorer, windows and dates, where C++ and the plain Windows API are the shortest way, with nothing extra to ship.

| | One source for the art | Follows an icon's real outline | Download |
|---|---|---|---|
| **Swift art + C++ (chosen)** | yes | yes | 2.5 MB |
| Porting the art to C#, C++ or Rust | no: 3,000–5,000 lines to keep in step by hand | yes | small in C++ or Rust; .NET adds its runtime |
| Pictures made on the Mac | yes | no | about 8–17 KB a picture, times sceneries, styles, ages, variations and scales |

What it costs: Swift on Windows is less travelled than C# or C++, drawing takes about ten times as long as with Core Graphics (4 ms rather than 0.4 ms a plant, once), and art that starts using more of Core Graphics needs the same in `Canvas/`. `scripts/build.ps1` also has to cut two Mac files in half, which splitting them would avoid.

192 pictures (8 sceneries, 3 styles, 4 ages, 2 shapes) drawn both ways on a Mac differ by about 0.1 of 255 on average and 0.9 at worst. The tests compare a set with the Mac's on every build.

## What we asked, and what Windows said

Tried on GitHub's machines: Windows 11 25H2 on ARM and Windows Server 2025 on Intel, both with the real Explorer. `scripts/try.ps1` does all of this again on every change, and fails if it stops being true.

**1. Where are the icons?** Explorer itself says, through [`IFolderView2`](https://learn.microsoft.com/en-us/windows/win32/api/shobjidl_core/nf-shobjidl_core-ifolderview-getitemposition), the [documented way](https://devblogs.microsoft.com/oldnewthing/20130318-00/?p=4933). It takes 10–60 ms and changes nothing. Plants land on the exact pixel at 100, 125, 150 and 175%, also after changing the scale without signing out. Hidden icons, the shared Public desktop and a desktop folder moved the way OneDrive moves it all work. The 5 pixels between the position Explorer gives and where it draws were measured, not documented.

**2. Can plants sit over the icons and under everything else?** Yes, with a click-through window *owned* by the desktop's. It survives Win+D, clicks on the desktop, new wallpapers, slideshows and Explorer restarting.
- A window *inside* the desktop's isn't drawn at all since 24H2, and an ordinary one kept at the bottom disappears with Win+D.
- Owning ties our input to [Explorer's](https://devblogs.microsoft.com/oldnewthing/20130412-00/?p=4683), and with Kudzu frozen the desktop really did stop taking clicks. Kudzu now unties them right away (`AttachThreadInput`), and the desktop goes on working with Kudzu frozen. This is the part most likely to need care in a future Windows.

**3. Which dates can be trusted?** Kudzu takes the latest of the first five.

| Date | Used | Why |
|---|---|---|
| Created | yes | Also says when a copy arrived |
| Written | yes | Reliable |
| Changed | yes | Also moves with renaming and moving, and often the first time a file is opened |
| Explorer's list of recent documents | yes | Says when a document was opened by hand; people can turn it off, and opening the same one again within seconds isn't always noted |
| Explorer's count of programs started | yes | The same for shortcuts; undocumented, but there since Windows 7 |
| Last access | **no** | Off on some PCs, and where it's on, virus scans, backups and copying move it too |

Opening a folder leaves no trace. Files opened from inside another program count only if that program adds them to the recent list.

**4. Can the art be shared?** Yes, as above.

**5. What does it cost?** With 55 icons, standing still: Kudzu took 0–0.2% of one core and Desktop Window Manager 0–0.5%, no different from plants hidden beyond the machines' own noise, and Kudzu has 17 MB of memory to itself. Windows keeps the picture, so nothing is drawn until something changes. The only motion is a file blooming when it's dealt with: 15 pictures a second for 2.4 seconds, and not on battery saver, with animations off or behind a window. Four at once take about 20% of one core for that time. For anything that keeps moving later: on the Mac, a limit of 30 redraws a second saved a third or more of the system's own drawing.

## Not shown yet

These machines have one display and no real graphics card. Unproven: several monitors, above all with different scales; 200% and more; a real PC's graphics and battery; the real OneDrive with files only in the cloud; Windows 10; other programs that change the desktop (Wallpaper Engine, Stardock Fences); days of use.

**Five minutes on a Windows 11 PC** (`Kudzu.exe` is in the `kudzu-…` download of the latest "Windows prototype" run on GitHub):
1. Start it and choose All Files Old in the tray. Is every icon overgrown, exactly in place?
2. Click, double-click, drag and right-click icons through the plants.
3. Press Win+D twice, open Task View, and play a video in full screen.
4. Move some icons to a second monitor, ideally with another scale. Then unplug it.
5. Switch All Files Old off, and open and change an old file. Does it bloom and clear?
6. In Task Manager, look at Kudzu and Desktop Window Manager for a minute, with plants shown and hidden.
7. Quit. Is everything as it was?

## Giving it to people

Unsigned, a download stops at ["Windows protected your PC"](https://learn.microsoft.com/windows/apps/package-and-deploy/smartscreen-reputation) until someone chooses More info and Run anyway, again with every version. Smart App Control, where it's on, may block it with no way round. Signing helps, but trust still builds up with downloads. Ways to sign:
- **Microsoft Store**: [signs packages for free](https://learn.microsoft.com/windows/apps/package-and-deploy/code-signing-options) and avoids the warning. Whether it accepts this kind of app is untested.
- **[SignPath Foundation](https://signpath.org/terms.html)**: free for open source that's already released, if accepted; its name is shown as the publisher.
- **Azure Artifact Signing**: [$9.99 a month](https://azure.microsoft.com/en-us/pricing/details/artifact-signing/); individuals only in the USA and Canada.
- **A certificate of your own**: roughly $150–500 a year.

## Building

On Windows with Visual Studio's C++ tools:

```powershell
windows/scripts/install-swift.ps1   # once, on GitHub; elsewhere, install Swift 6.4.4 from swift.org
windows/scripts/build.ps1 -Test     # makes windows/build/Kudzu.exe
```

`Kudzu.exe --log notes.txt` writes down what it sees, `--old` starts with All Files Old. `scripts/try.ps1` takes over the desktop, so it runs on GitHub only. After changing the art, `scripts/mac-reference.sh` makes the Mac's pictures for the tests again.

Shipped with it: Swift's runtime, inside the program (Apache 2.0 with the Runtime Library Exception, which asks for no notice), and Microsoft's Visual C++ files next to it (redistributable). No other libraries.
