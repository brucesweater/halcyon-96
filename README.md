# Halcyon 96

A made-up 1990s operating system for iPhone. It boots with a BIOS screen and a
startup chime, then shows a gray desktop with pixel programs. Windows really drag,
stack, minimize to the taskbar and (for Notepad, My Disk, Trash) resize and maximize.

- **Programs:** Notepad (saves .TXT files), Paint (48×48 pictures, 10 tools, can set the wallpaper), Calculator.
- **Games:** Defrag (reconnect scattered files in few moves), Y2K Bugs (squash bugs until midnight 1999), Dial-Up (repeat the number the modem dials), Bad Sectors (坏道扫雷, classic mine-sweeping rules in Halcyon's look: numbers count the bad sectors around a cluster, hold or Tag to tag, tap a number to clear around it, one bad sector crashes the drive; first scan safe, every disk solvable without guessing; best times and win streaks per level).
- **Difficulty:** every game has Easy / Medium / Hard (shared `Difficulty` + `DifficultyPicker` in `System/Controls.swift`; choice per game in `Prefs.difficulties`, best scores and progress per difficulty in `Prefs.records`). Defrag: puzzle size, bad sectors, scramble length. Y2K Bugs: bug speed, spawn rate, bug mix, lives 5/3/2. Dial-Up: 7 or 11 digits, dialing speed, digits hidden on Hard. Bad Sectors: 8×10/10, 9×12/17, 10×13/26. Quest Maker: Samples menu with two built-in quests per difficulty (`QuestLevel.library`, all checked by test-quest.sh). Pixel Pet: care pace (needs drop at 0.5×/1×/1.6×).
- **Byte Snake (贪吃蛇):** a snake game with Halcyon touches: apples, golden floppies (+50, 6 s), a wandering Y2K bug (+30). Easy wraps through walls and is slow; Medium has solid walls; Hard is fast and drops bad sectors as you grow. Swipe or arrows; best score per difficulty. Debug `-snakeAuto YES` plays itself.
- **Pixel Pet:** design a pet (6 bodies, 10 colours, eyes, hats, markings, blush, name), hatch it, then feed (6 foods), play, bathe and put it to sleep. Needs drift in real time, it never dies, it levels up and grows at levels 3 and 6, and it strolls along the taskbar (Pet > Walk on Desktop).
- **Make your own:** Quest Maker (paint a 12×12 adventure with walls, coins, keys, doors, crates, water, spikes and slimes, then play it turn by turn; .LVL files, 3 samples), Tune Box (16-step music maker, 3 instruments + drums; .TUN files; File > Set as Startup Sound replaces the chime), Icon Studio (redraw any desktop icon).
- **System:** My Disk, Trash, Control Panel (wallpaper, startup sound, vibration, Sound Check, daily reminder, seasons and birthday, system edition, screen saver, clock, icons), About, Welcome (Getting Started list + tips), Shut Down / Restart.
- **Halcyon menu:** stays below the camera on every iPhone: `DesktopView` gives it only the safe height and picks the tallest rows that fit (31 down to 25 pt); on an iPhone SE it scrolls, opening at its foot. Its side bar is `System/MenuSpine.swift`, one Canvas: a stepped night sky in the edition's colours, twinkling stars (still with Reduce Motion), the name reading upward and the kingfisher in front of the moon.

## Every day

- **Uptime** (`System/Daily.swift`): days in a row Halcyon was opened, shown on the BIOS screen. A backup battery forgives one missed day a week. `DayRoutine.run()` runs on the first visit of each day (at launch and when Halcyon comes back to the front).
- **Halcyon Mail** (`Mail/`): one letter a day. The first 30 are a story (`Letters.script`): Halcyon Systems letters with gifts, and **Wren**, who owned the computer in 1999. Wren hides a 4-digit code in a picture, a song, a level and a riddle (stars in SKY.PIC = 4, big drums in RAIN.TUN = 7, coins in WREN.LVL = 2, Floppy's legs + best friends = 5, so **4725**) to open the locked letter. Days 31-45 are Echo's story (Season 2, below). After that, a postcard (fortune + Daily Defrag number + sometimes a snack or a fresh pattern wallpaper) every day. Uptime 7/14/30 brings **Halcyon 97 / 98 / 2000** (`System/Edition.swift`: title-bar colours, boot screen; switch in Control Panel > System). Holidays and Getting Started bring extra letters. Gifts: pictures, tunes, levels, pet hats, snacks, system updates. All words are in en/zh/es inside Letters.swift.
- **Daily Defrag**: Defrag > Daily. The date seeds `SeededRNG`, so everyone gets the same puzzle (#1 = 27 Oct 2026). First finish counts; Share copies a spoiler-free result with green/orange squares.
- **Pixel Pet**: needs drop slowly enough that one or two visits a day keep it happy. Home Screen **widget** (`HalcyonWidget/`, small + medium, Feed/Play buttons that work without opening the app). One gentle reminder a day at most, also rescheduled by the widget after Feed/Play (asked once after the first egg hatches; `Shared/Reminders.swift`). Pet > Holiday Hats: gift hats always show; built-in hats make way for the holiday hat.
- **Naughty pet** (`Apps/PetAntics.swift`, walker in PixelPet.swift): naps on the front window's title bar, hides in the Trash (find it in the Trash window), leaves notes in NAMENOTE.TXT, cheers when you win (`Events.win`), says hello after hours away.
- **Getting Started** (Welcome): hatch, paint + save, picture wallpaper, beat Defrag, read a letter → graduation-cap hat in the mail. The egg waits on a new desktop with "Tap me!".
- **Seasons** (`System/Holiday.swift`): bats + pumpkin hat (24–31 Oct), snow + beanie (December), fireworks (31 Dec–2 Jan), lanterns (Lunar New Year to the Lantern Festival), confetti + party hat on the user's birthday.
- **Secrets**: tap the kingfisher in About 5 times → **Halcyon Prompt** (HELP, DIR, TYPE, PET, FORTUNE, WREN, HICCUP…). Rarely (after 3 days, at most weekly) opening a program gives Halcyon the **hiccups**: a joke crash screen that turns into catch-the-bits.
- **Sharing** (`System/Share.swift`): Paint pictures as framed PNGs, the pet's ID card, tunes as .m4a, levels (and any file from My Disk) as `.h96` files that open in Halcyon (`SharedFile`, UTI `com.brucegao.halcyon96.file`).
- **Haptics** (`System/Haptics.swift`) on buttons, window drags, wins and lost lives.
- **Screen savers:** Kingfisher Pond, My Pictures, Night Clock; start after 30 s–5 min of no touches.

## Round 9: things to do, earn and find

- **Bits and the Halcyon Store** (`System/Rewards.swift`, `Apps/StoreApp.swift`): every game pays bits (`Payout`, more on harder
  difficulties, double with TURBO), plus a daily bonus (5 + 2 per day of Uptime, up to 25), Daily Defrag (+20), surprises and
  certificates. The Store sells hardware (Turbo Button: a TURBO switch on the taskbar, faster games and double bits; Halcyon Color 32:
  16 more Paint colours; SoundWave 16: Pluck and Synth in Tune Box; 56k Modem: faster Navigator; Spare Battery: covers a missed day
  of Uptime), pet hats and toys (ball, duck, yarn), Golden Snacks, four wallpapers and two screen savers. One item is half price
  each day (`Catalog.dealID`). `Wallet` keeps bits, owned items and stock.
- **Hall of Fame** (`Apps/HallOfFame.swift`): top-5 tables per game and difficulty for Y2K Bugs, Byte Snake, Dial-Up, Bad Sectors
  and Pinball, filled with 1999 scores (WRN, JUN, MOM, GRY, FLP). A score that makes the table asks for 3 initials. Beating Wren's
  1999 score brings a certificate and a letter from Wren (`wrenbeat-<game>`). In Echo's story, ECO joins the top of every table.
- **Certificates** (`Awards`, 37 of them, some secret): each pays bits; tap one to see a printed certificate and share it as a PNG.
- **Surprise of the day** (`System/Surprises.swift`): two days in three, 40 s after the desktop is up (never during a game): Mr. Wiggles
  the virus (tap him 5 times in 30 s; the icons dance), Disk Cleanup (tap junk files, not your own, for 25 s), a power cut (find your
  pet with a flashlight) or a mystery file on the desktop. Secret times: 3 AM (Echo types to you), 11:11 (a shooting star), 12:34.
- **Pixel Camera** (`Apps/PixelCamera.swift`): take a photo or choose one; it becomes a 48×48 picture (Floyd-Steinberg "Dots" or
  "Smooth", light and contrast), saved as a .PIC, opened in Paint or used as wallpaper.
- **Paint Flipbook**: up to 4 frames (`DiskFile.frames`, `fps`), onion skin, playback at 2/4/8 frames a second, shared as an animated
  GIF; a flipbook wallpaper keeps moving.
- **Pet adventures** (`Apps/PetTrips.swift`): after 3+ hours away (twice a day at most) the pet goes exploring and brings back bits, a
  Golden Snack or a picture, written up in NAMETRIP.TXT; the pet dances to Tune Box (`TuneBeat`); Pet > Send on a Visit shares a
  .h96 pet file (`SharedFile.visitor`) — your pet is away 30 minutes and brings back a souvenir; a friend's pet that arrives walks on
  your taskbar for 12 hours and leaves 25 bits and a portrait.
- **Halcyon Navigator** (`Apps/Navigator.swift`, `Apps/WebPages.swift`): dial up, then browse made-up 1996 sites: Halcyon Net, Daily
  News (3 headlines a day), Kingfisher Search, Pixel Pet Fan Club (guestbook), Free Downloads (files land on drive C:), Wren's and
  Jun's homepages (a hidden page with a gift), Y2K Watch, Byte Snake Fans, Halcyon Support (FAQ) and, in Echo's story, Echo's page.
- **Desktop Pinball** (`Games/Pinball.swift`): physics at 480 steps a second; H-A-L lanes raise the multiplier, Y2K drop targets,
  the mailbox, the pet's saucer, ball saver, nudge (shake or the Nudge button) and TILT.
- **Season 2** (`Mail/Season2.swift`): after Wren's 30 letters, 15 more (days 31-45) about Echo, a 1999 homework program whose clock
  stopped at 23:59 on 31 Dec 1999. Reading the midnight letter plays the countdown (`MidnightView`); afterwards Echo answers
  `ECHO <text>` in Halcyon Prompt.
- **Earthquake** (`System/Quake.swift`): shake the iPhone (not while Pinball is in front) and the icons and windows tumble into a pile;
  Arrange Icons puts them back. Prompt: QUAKE.
- **CRT screen** (`System/CRT.swift`, Control Panel > Display): scan lines, vignette, glare, a rolling band; the picture pops on at boot
  and shrinks to a dot at shut down.
- **Byte Snake battle**: 2 Players on one iPhone; player 2 swipes on the top half (its score reads upside down), first to 3 rounds.
- **Lock Screen widget**: the pet widget also comes in circular (pet inside a ring for its lowest need), rectangular and inline sizes.

Debug launch arguments for round 9: `-bits 500`, `-own turbo,gfx,sound,modem`, `-surprise virus|disk|power|mystery`,
`-secret night|wish|count`, `-quake YES`, `-crt YES`, `-trip YES`, `-guestMinutes 1`, `-cameraTest YES`, `-open navigator -url <address>`,
`-pinballAuto YES`, `-snakeAuto YES` (both snakes in a battle), `-mailDays 45` (Echo's whole story).

Everything is drawn in SwiftUI: the pixel font (Halcyon Sans), icons, and every sound
(synthesized at launch in `System/Sound.swift`).

**Languages:** English, 中文 (Simplified Chinese) and Español. `T("English text")` in `Shared/Language.swift`
looks the text up in `Shared/Strings.swift`; use `T("Moves {0}", n)` for values. Control Panel > Language
switches it (takes effect after a restart). Chinese is drawn with Halcyon CJK, a subset of
Fusion Pixel Font (SIL OFL 1.1, licences in `Halcyon96/Fonts/Licenses`), cascaded behind Halcyon Sans.

## Round 10: folders and Halcyon Weekly

- **Desktop folders** (`System/Folders.swift`, sprites in `System/PixelArtFolders.swift`): the desktop starts with a
  **Games** folder (Defrag, Y2K Bugs, Dial-Up, Bad Sectors, Byte Snake, Desktop Pinball) and a **Create** folder
  (Paint, Pixel Camera, Tune Box, Icon Studio, Quest Maker); the first launch with folders lays the icons out afresh.
  Tap a folder for its window (`AppKind.folder`, the folder is the window's `fileID`). Drag a program onto a folder
  icon or an open folder window to put it inside; drag it out of the window onto the desktop to take it out (a ghost
  icon follows the finger, `FolderDrag`; the desktop decides where it lands via the `Folders.dropped` notification).
  Long-press empty desktop for **New Folder** and **Arrange Icons**; a folder window's File menu has New Folder,
  Rename… and Delete Folder (its programs go back on the desktop). The Trash can't go in a folder; no folders in
  folders. Desktop spots are keyed by `DeskItem.key` (program raw value or `folder:<id>`), also used by Quake.
- **Pop-out menus:** the Halcyon menu lists Mail, Navigator, Store, Notepad, Calculator and My Disk, then
  **Create ▸** and **Games ▸**, which pop out beside it (`MenuGroup`, `PopoutMenu`, `DesktopModel.popout`).
- **Halcyon Weekly** (`System/Weekly.swift`): one game a week, Monday to Sunday, the same for everyone (each run of
  five weeks plays Y2K Bugs, Byte Snake, Dial-Up, Bad Sectors and Pinball once, shuffled, never twice in a row).
  On Medium, beat Gary's, Wren's mom's and Wren's 1999 scores for bronze, silver and gold (10, 20 and 40 bits).
  Hall of Fame opens on **Challenges** (the Weekly's medals, your best, today's challenges, past weeks, Play). A newsletter, *Halcyon Weekly No. N*,
  arrives in Mail each week from the second day of use, with the challenge, last week's result, a tip and a reader's
  letter. Certificates: Champion of the Week (a gold) and Weekly Regular (medals in five weeks) — 39 in all.
  DEBUG `-weeklyGame bugs|snake|dialup|sectors|pinball` picks this week's game.

## Rules from the round-10 review

- **Files from outside** can't break the art: a visiting pet goes through `PetDesign.safe` (every part wrapped into
  range, name cut to 12), and `PetArt` indexes with `PetArt.wrap`.
- **Notices** (`Notices.show(_:whenFree:)`) queue up and never cover a takeover (Echo's midnight, the hiccups, a
  surprise or secret). News on its own clock (trips, visitors, a guest going home) passes `whenFree` and also waits
  until no game (`AppKind.isGame`) is in front.
- **No bit farms:** a Defrag puzzle pays once (Start Over replays it for fun), Quest Maker pays for 3 different levels
  a day (keyed by a hash of the tiles), HICCUP from the Prompt pays nothing, TURBO doubles only runs that really ran
  turbo (`Events.finish(turbo:)`), and a pet visit counts only when the share went to someone (not Copy, Print or
  Save to Files).
- **Weekly Play** opens the game on Medium through `Prefs.startNext(_:on:)`, a one-off level the next game window
  takes (`startingDifficulty`); the player's own level stays as it was.
- **Uptime:** a clock turned back waits for the date to catch up (only a DEBUG build moves `lastDay` back).
- **Season 2:** letters keep the facts they were delivered with (`Season2.delivered`); a letter's effect runs on its
  first opening only; Echo's midnight runs once.
- **Earthquake:** maximized windows tumble too and are maximized again by Arrange Icons; closed windows are forgotten.

## Polish round (small screens, battery, VoiceOver)

- **Battery** (`System/Pace.swift`): the always-on animations draw through `PacedSchedule`, which asks before each
  frame how long to wait. The taskbar pet draws 12 times a second while walking, at its blinks while resting, once a
  second asleep; the visiting pet and the season's bats/snow draw 12 times a second. Bats and snow slow to once a
  second behind a game or a maximized window (`Pace.covered`) and in Low Power Mode (`Pace.calm`), and stop with Reduce
  Motion, like the CRT's rolling band. Screen savers are capped at 30 frames a second. Idle desktop with bats and the
  pet: ~12% → ~8% CPU in the simulator, ~4% with a game in front (`Tools/cpu.sh`).
- **The taskbar pet** goes into its room while the Pixel Pet window is open, and lets taps through to a window it is
  walking in front of (it can still be patted on the bare taskbar or napping on a title bar).
- **Small screens / long words:** dialog buttons stack when they don't fit side by side; taskbar buttons share the
  room the Halcyon button and tray leave and drop to icons when a short name won't fit; pop-out menus are sized from
  the real text width (`UI.textWidth`) and slide left over the Halcyon menu; Getting Started rows wrap; Mail drops the
  word "Inbox" before the letter count; Spanish "Desfrag\u{AD}mentar" carries a soft hyphen so it breaks as
  "Desfrag-/mentar". Checked on an iPhone SE (3rd gen) sim in Spanish.
- **VoiceOver:** desktop icons are buttons with their unread letters, title-bar buttons, taskbar buttons and tray,
  Snake/Quest arrows, Paint tools (`PaintTool.label`) and Quest tiles have names, and check boxes, radio buttons and
  picked tools say they're selected. Not yet tried with VoiceOver on a phone.

## Round 11: every game gets better

- **Bad Sectors (坏道扫雷)** now uses classic mine-sweeping rules (see Games above). `SectorGame.solvable` is a small
  deduction solver; `lay(avoiding:)` re-deals for up to 0.35 s until the disk can be cleared without a guess (about
  0.1 ms a try, Hard needs ~4 tries). Openings ripple, a crash shakes the drive and shows the bad sectors ring by
  ring, wrong tags are crossed out, wins keep a streak (`sectorStreak.<level>`). Old times and tables restarted once
  (`SectorGame.startClassicRecords`, flag `sectorsClassic`). DEBUG `-sectorsAuto YES` clears a disk by itself.
- **Y2K Bugs:** combos (x2 at 4 quick squashes, x3 at 10, x4 at 18; a miss or an escape breaks it) with a timer bar,
  floating points, a shake and a 1900 glitch when a bug gets in, a rare BACKUP disk that gives a life back, and the
  Millennium Bug boss at 23:59:44 (6/9/12 hits, costs two lives). The last ten seconds count down. The loop now rests
  after the end card instead of running fireworks forever.
- **Dial-Up:** connecting no longer ends the game: bonus rounds add a digit each until the first mistake (score =
  longest number dialed back). Progress cells, round counter, the right key lit next to a wrong one, and one free
  redial per game on Easy. DEBUG `-dialAuto YES` plays and slips at 14 digits.
- **Byte Snake:** pause (middle of the arrow pad, the score strip, or the window going to the back), apple combos
  with rising notes, crumbs and floating points, FASTER!/TOP SPEED! as Medium and Hard speed up, and a crash that
  flashes, shakes and greys the snake before Game Over. 2-player battles unchanged.
- **Desktop Pinball:** a MISSION line under the score walks through five goals (H-A-L, mailbox, Y2K targets, the pet's
  saucer, bumper hits) with the part to hit blinking, mission rewards, extra balls, floating points and an end-of-ball
  bonus count. Physics unchanged.
- **Defrag:** blocks slide, can be dragged, undo really takes a move back on the levels, 3 hints per puzzle (a solver
  that finished 315 test puzzles), best stars per level (`defrag.stars.<difficulty>.<level>`) with ◀ ▶ to replay, and
  a defrag sweep on solve. Daily Defrag rules unchanged (no hints, undo still costs a move).
- **Today's Challenges** (`System/Challenges.swift`): three games a day, the same for everyone (seeded by the day),
  each with a goal and bits, plus 25 for all three; ticked off from `Events.finish`. Shown in the Welcome window once
  Getting Started is done and under the Weekly in the Hall of Fame, whose first tab is now **Challenges**.
- Scores rose with combos, bonus rounds and missions, so the 1999 scores, Weekly medals and payouts were retuned and
  saved tables refreshed once (`HallOfFame.refreshLegendsOnce`, flag `hofScoring2`, the player's own scores kept).

## Run

```
Tools/run.sh                         # build, install, launch on the iPhone 17 Pro sim, sound off
Tools/run.sh -fastboot YES -open paint
SIM=61BD3519-6B89-4B72-A992-8343CF747A7C Tools/run.sh -lang es   # the iPhone SE sim
Tools/shot.sh name                   # screenshot to Tools/out/name.png
Tools/cpu.sh 10                      # average CPU of the running app over 10 s (SIM as above)
```

Debug launch arguments for the daily features: `-today 2026-12-24` (pretend date: holidays, postcards),
`-mailDays 14` (pretend 14 days of letters arrived), `-open defrag -daily YES` (Daily Defrag), `-defragWin YES` (its result box),
`-hiccup YES` (crash game now), `-antics YES` / `-sneak YES` (pet naps on the front window / hides in the Trash after 4 s),
`-edition 2 -editionsOwned 3` (boot as Halcyon 98).

Launch arguments: `-sound NO` (always passed by run.sh), `-fastboot YES` (skip BIOS + splash),
`-open <disk|notepad|paint|calculator|defrag|bugs|dialup|sectors|snake|quest|tunes|icons|pet|control|trash|about|welcome|mail|store|fame|camera|navigator|pinball>`,
`-resetDisk YES` (fresh drive C:), `-showSaver <pond|pictures|clock>` (screen saver right away), `-lang <en|zh|es>`,
and in Debug `-bugsAuto YES` (Y2K Bugs plays itself).

`Tools/test-quest.sh` compiles the Quest Maker rules (`Games/QuestModel.swift`, Foundation only) on the Mac,
solves every sample level and the two mail levels (`QuestLevel.mail`) and checks the rules. Run it after changing the rules or the samples.
`Tools/check-strings.py` lists any UI text missing a Chinese or Spanish translation (run after adding T("…") text);
`Tools/find-strings.py` lists UI text not yet wrapped in T().

## Tools

- `Tools/make-font.py` builds `Halcyon96/Fonts/HalcyonSans*.ttf` from the glyph table in the script (needs fonttools).
- `Tools/icon-sheet.py` renders every sprite in `System/PixelArt.swift` to `Tools/out/icons.png` (needs Pillow).
- `Tools/make-icon.py` draws the app icon from the kingfisher sprite (sprites now live in `Shared/PixelArt.swift`) (needs Pillow).
- `Tools/make-icons.py` draws the 8 alternate Home Screen icons (AppIcon-Night, -Sunset, -Floppy, -Terminal, -Bug, -Snake, -Pet, -Beige) and the `IconPreview-*` images Control Panel > App Icon shows. New icons must also be added to `ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES` in the project and to `ControlPanelView.appIcons`.
- `Tools/make-cjk-font.py <fusion-pixel-12px-proportional-zh_hans.ttf>` rebuilds `HalcyonCJK.ttf` (GB2312 subset, rescaled to 1 px = 1 pt, renamed).

The Xcode project uses synced folders, so new Swift files are picked up automatically:
`Halcyon96/` (the app), `HalcyonWidget/` (the Home Screen widget) and `Shared/` (both: pet model and art, pixel art,
language and translations). The pet lives in the App Group `group.com.brucegao.halcyon96` (`PetVault`), which the
app and the widget share; the app also copies its pixel fonts there for the widget.

## Made with

Built with [Claude Code](https://claude.com/claude-code), an AI coding tool, from my ideas and direction.

## License

The code is under the [GNU GPL v3](LICENSE). The app's name and icon aren't part of that license, so please use your own if you publish a version.
The pixel fonts are built from open fonts; their licenses are in `Halcyon96/Fonts/Licenses`.
