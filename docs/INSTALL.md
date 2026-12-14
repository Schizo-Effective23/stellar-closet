# Installing Stellar Closet

**Close the game before you copy, change or delete any mod file.**

## Requirements

- Stellar Blade on Steam, game build 26123051.
- UE4SS 4.0, as packaged for Stellar Blade Online ([Nexus mod 4200](https://www.nexusmods.com/stellarblade/mods/4200)).
  The first lines of `UE4SS.log` show the version, for example `UE4SS - v4.0.0 - Git SHA #9a61a393`. Version 0.1.0 ran
  on "Stellar Blade UE4SS 1.3" (v3.0.1 Beta). This version was not tested there.
- Optional: ConsoleEnablerMod, which comes with that UE4SS package, for the `closet` console commands. It needs the
  line `ConsoleEnablerMod : 1` in `Mods/mods.txt`. Everything else works without it.
- Optional: outfit packs in the CNS JSON format (`*.dekcns.json`) under `SB/Content/Paks/~mods/`.

Not needed: Stellar Blade Online, Steam networking, DekCNS.

## Find the folders

- Game folder: in Steam, right-click Stellar Blade, then Manage, then Browse local files.
- Mods folder: `SB/Binaries/Win64/ue4ss/Mods/` inside the game folder, next to `UE4SS.log`.
- Some UE4SS setups have no `ue4ss` folder. Their Mods folder is `SB/Binaries/Win64/Mods/`. Stellar Closet works
  there too: put the `StellarCloset` folder in that Mods folder.

The mod's folder is `<Mods folder>/StellarCloset/`.

## Install with Vortex

Use `StellarCloset-<version>-vortex.zip`. Add it to Vortex, then install, enable and deploy it. The zip holds only
`SB/Binaries/Win64/ue4ss/Mods/StellarCloset/`, so Vortex puts nothing else in the game folder. For a setup with no
`ue4ss` folder, install by hand.

## Install by hand

1. Close the game.
2. Unzip the Nexus file `StellarCloset-<version>-vortex.zip`, or the full `StellarCloset-<version>.zip`, into an empty
   folder outside the game folder.
3. Optional, full zip only: check the files (see "Check the files" below).
4. Copy `SB/Binaries/Win64/ue4ss/Mods/StellarCloset/` from there into your Mods folder. In a setup with no `ue4ss`
   folder, copy it into `SB/Binaries/Win64/Mods/`.
5. Check the result: `<Mods folder>/StellarCloset/Scripts/main.lua` exists, with `StellarCloset.dll` and
   `enabled.txt` next to `Scripts/`.

UE4SS starts every mod folder that contains an `enabled.txt` file, so you do not need to edit `mods.txt`.

The other files of the full zip stay out of the game: `README.txt`, this `INSTALL.md`, `LICENSE`, `NOTICE`,
`EXCLUDED-PARTIES.md`, `CHANGELOG.md`, `SHA256SUMS.txt` and `source/`, the source code of `StellarCloset.dll`.

### Check the files

`SHA256SUMS.txt` lists the SHA-256 of every file in the zip. In PowerShell, in the folder you unzipped into:

```
Get-FileHash -Algorithm SHA256 SB\Binaries\Win64\ue4ss\Mods\StellarCloset\StellarCloset.dll
```

The hash must equal the line of that file in `SHA256SUMS.txt` (PowerShell prints it in capitals).

## Check that it runs

Start the game and load a save. `UE4SS.log` then has lines that start with `[StellarCloset]`:

- `[StellarCloset] Native part loaded.` `Native part not loaded` means that `StellarCloset.dll` is missing or was
  quarantined by an antivirus.
- `[StellarCloset] Loaded. Console: ...`, then the list of `closet` words.

`closet-native.log` in the mod's folder has `start: pinned build 26123051`. On another game build it has
`start: off: ...`. Every part that reads the game's memory then stays off.

Open the pause menu and pick Equipment. The closet's rows come after the game's rows in the Nano Suit and Earring
lists. There is no opening key. With the console, `closet menu` opens the pause menu on Equipment.

## With Stellar Blade Online

Stellar Closet is also part of Stellar Blade Online (SBO). SBO's folder is `Mods/StellarBladeOnline/`, or
`Mods/StellarCoop/` for an SBO from before its rename. Two closets never run at once. Stellar Closet stands down when
either SBO folder is installed (its `Scripts/main.lua` exists) and enabled: either its `enabled.txt` exists, or
`Mods/mods.txt` has the folder's line set to 1 (`StellarBladeOnline : 1` or `StellarCoop : 1`). `UE4SS.log` then has
one line:

```
[StellarCloset] Stellar Blade Online is installed and enabled: its closet runs, Stellar Closet stands down.
```

Stellar Closet then does nothing else: no DLL, no key, no hook, no console command. SBO's own closet runs. To use
Stellar Closet, turn SBO off: delete its `enabled.txt` (`Mods/StellarBladeOnline/enabled.txt`, or
`Mods/StellarCoop/enabled.txt`). If `mods.txt` has a line for that folder, set it to 0 (`StellarBladeOnline : 0`).

At its first start Stellar Closet copies the closet's saved files (`sbo-closet*.txt`, `coop-closet*.txt` in an older
SBO: the look, colours, shapes, options, presets, the weapon, the studio and the comrades) from SBO's folder into its
own folder. It copies each file only
when its own folder has none of that name. It then writes `closet-import.txt` with the names it copied. It never
copies again. It only reads SBO's files.

## Console

With ConsoleEnablerMod, `F10` or `~` (tilde) opens the console in game. The commands start with `closet`, for example:

- `closet status`: what is worn.
- `closet menu`: opens the pause menu on its Equipment page.
- `closet rescan`: reads every installed CNS-format pack again.
- `closet off`: gives EVE her own look back.

An unknown word answers with the full list in `UE4SS.log`. [closet.md](closet/closet.md#console-words) describes
each one. The answer of each command goes to `UE4SS.log` in a line with `[StellarCloset] OK:` or
`[StellarCloset] STOP:`.

## CNS-format packs

At each game start the DLL lists the files under `SB/Content/Paks/~mods/` that end in `.dekcns.json`, 1 MiB each at
most. The closet reads them as data only. A new pack shows after a game restart. `closet rescan` reads the listed
packs again. See [cns-import.md](closet/cns-import.md).

## Files the mod writes

All in the mod's folder:

- The kept look and settings: `sbo-closet.txt` and the other `sbo-closet*.txt` files. Back these up to keep your
  looks and presets. Version 0.1.0 named them `coop-closet*.txt`: they are copied to the new names once.
- Caches the closet makes in game: `closet-index.txt`, `closet-stock.txt` and `closet-thumbs/`.
- The pack list: `sbo-cns-packs.txt` and `sbo-cns-pack-<n>.json`, written at each start.
- `closet-native.log` (the DLL's log), `closet-import.txt` (the one-time import) and
  `closet-renamed.txt` (the one-time rename).

It writes nothing else: no game save, no file in `~mods`, no change to `mods.txt`.

## Turn the mod off or on

- Off: close the game and delete `Mods/StellarCloset/enabled.txt`. If `Mods/mods.txt` has a `StellarCloset` line,
  set it to `StellarCloset : 0` too.
- On again: close the game and create an empty file named `enabled.txt` in `Mods/StellarCloset/`. If you changed
  the `StellarCloset` line in `mods.txt`, set it back to `StellarCloset : 1`.

## After a game update

This version runs on game build 26123051 only. On another build, the parts that read the game's memory stay off (see
"Check that it runs"), until a Stellar Closet version supports the new build.

## Uninstall

Close the game and delete the `Mods/StellarCloset/` folder. With Vortex, remove the mod in Vortex. Back up the
`sbo-closet*.txt` files first if you want to keep your looks.
