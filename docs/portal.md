# Mod portal page

**Title:** World export
**Summary:** A button that writes your save's train stops, train groups, interrupts, logistic groups, research, recipes, qualities, planets and platforms to a JSON file, for blueprint tools outside the game. Read-only.
**Licence:** MIT
**Homepage:** https://github.com/stonecodemonkey/cyanotype
**Source:** https://github.com/stonecodemonkey/factorio-world-export

## Description

World export adds one button to the shortcut bar. Press it, and the names in your world are written to a file that a blueprint program outside the game can read, so you no longer type station and group names by hand.

[Cyanotype](https://github.com/stonecodemonkey/cyanotype), a free blueprint designer for Windows, reads the file from version 1.1.0 on. It offers your stations, train groups, interrupts and logistic groups where you pick them. The file's layout is [documented on GitHub](https://github.com/stonecodemonkey/factorio-world-export/blob/main/docs/export-format.md), so any other program can use it too.

### How to use it

1. Press **Export world** on the shortcut bar. If you don't see it, open the menu at the end of the bar and turn it on.
2. Chat tells you which file was written, in the `script-output/world-export` folder of Factorio's user data folder.
3. Press it again whenever you want newer names. The file is a snapshot.

If you play several saves, give each its own name in *Settings ▸ Mod settings ▸ Map ▸ Save name*. Without one, the file is named after the map's ID, and saves of the same map, or games started from the same seed, share a file.

### What is in the file

- Train stops, with their train limits.
- Train groups, with their schedules.
- Interrupts, with their conditions and targets.
- Logistic groups, with their items.
- Research, unlocked recipes and qualities, discovered planets, and your space platforms.
- How much research has added to artillery's range.

### What it does to your save

Nothing. It changes nothing in the world and stores nothing beyond its own setting, so you can add it to a save or remove it at any time. Nothing runs until you press the button. In a test world with 1,000 trains and 2,000 stops, one export took about 50 to 60 ms, a single short stutter. In multiplayer, only the player who pressed the button gets the file, but everyone has the same short pause.

### Known limits

- Train groups and interrupts that no train uses are not in the file: the game gives mods no list of them.
- Schedules of space platforms are not in the file, only the platforms' names and places.
- Research without an end, such as mining productivity, is not in the file, except how much artillery's range has grown.
- Multiplayer hasn't been tried with real players yet. If something goes wrong there, please report it.

Works with and without Space Age.

Built with AI assistance. Tested in game on 2.1.28.
