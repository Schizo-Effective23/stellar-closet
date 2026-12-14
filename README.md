# Stellar Closet

Stellar Closet is an outfit manager for Stellar Blade on PC (Steam, game build 26123051). It is the equipment closet
of [Stellar Blade Online](https://www.stellarbladeonline.com) (SBO), released as a mod of its own. It runs in UE4SS
from `Mods/StellarCloset/` with its own Lua host and its own `StellarCloset.dll`. SBO is not needed. On Nexus Mods
it is listed as "Stellar Closet - Outfit Manager".

## What it does

- Adds its rows to the game's own Equipment page in the pause menu: outfits from installed CNS-format packs beside
  the game's suits.
- Hair Salon: pack hairs as tiles beside the game's.
- Colour & options: a colour palette, an outfit's variants and piece toggles.
- Weapons: installed CNS-format weapon packs worn in place of Blood Edge. Display only.
- Head: face, eyes, piercings and accessories on any body.
- A search box for the pack outfits.
- Presets and favourites, a studio camera with preview lights, and preview pictures of each piece.
- Outfits and colours for Lily, Adam and the Drone.
- Everything works with a gamepad and with keyboard and mouse. The hints show PlayStation glyphs on every pad and the
  game's key icons on the keyboard.

**Mix and Match is a beta preview and does not work properly yet.** It opens from the Body tile. It is there to show what is coming: pick a base
body, then single pieces of several outfits, and the body shape sliders. Expect clipping, missing pieces and pieces
that sit wrong.

The closet is display only. It never writes the game's equipment, inventory or save. There is no opening key: open
the pause menu and pick Equipment.

## Stellar Blade Online

Stellar Closet is also part of Stellar Blade Online (www.stellarbladeonline.com, Nexus Mods mod 4011), by MotherSphere
and the SBO contributors. Thanks to MotherSphere for the closet and for the permission to release it on its own.

When SBO is installed and enabled (`Mods/StellarBladeOnline/`, or `Mods/StellarCoop/` before its rename), Stellar
Closet stands down. It logs one line and does nothing else. SBO's own closet runs then, which can be an older version than this one.

At its first start Stellar Closet copies the closet's saved files (`sbo-closet*.txt`, `coop-closet*.txt` in an older
SBO) from SBO's folder once. It copies each file only when Stellar Closet has none of that name. It never changes SBO's files.

## Install

Read [docs/INSTALL.md](docs/INSTALL.md): requirements, Vortex and manual installs, the console, the files the mod
writes, and how to turn it off or uninstall it.

## Controls

The controls are in [docs/closet/closet.md](docs/closet/closet.md) (sections "The Equipment page", "Hints and
clicks" and "The studio camera"). A few of them:

| Does | Pad | Keyboard and mouse |
| --- | --- | --- |
| Back on a closet page | B (Circle) | Esc, a right click |
| Colour & options | D-pad Right (Y in the Hair Salon) | Right arrow (F in the Hair Salon) |
| Favourite | R3 | G |
| Save preset | View | N |
| Make preview | View held | P |
| Camera/Lighting | L3 | C |

With ConsoleEnablerMod the console takes `closet` commands, for example `closet status`, `closet menu` and
`closet rescan`. An unknown word answers with the list of words in `UE4SS.log`.

## CNS-format packs

Stellar Closet reads outfit packs in the CNS JSON format (`*.dekcns.json` under `SB/Content/Paks/~mods/`) as data
only. It contains no DekCNS code and is not affiliated with DekCNS. Without packs the closet still has the game's own
suits and hairs. See [docs/closet/cns-import.md](docs/closet/cns-import.md).

## Building and tests

Most of `mod/StellarCloset/Scripts/` (`closet/`, `core/`, `ui/`) and of `native/src/` is copied from SBO by
`tools/sync_from_sbo.py`. Each copied file says so in its first line. Change those files in SBO, then sync them.

- Lua tests: `python -I tests/run_lua_tests.py` (Lua 5.4 and lupa).
- DLL: `cmd.exe /c tools\build.bat` (Visual Studio 2019 and LLVM clang-cl) writes `build/windows/StellarCloset.dll`.
- Native tests: `python -I tools/native_tests.py` (clang++).
- Tool tests: `python -I tests/tools/<name>_test.py`.
- SBO sync check: `python -I tools/sync_from_sbo.py --sbo <SBO checkout> --check`.
- Release zips: `python -I tools/package.py` builds the DLL and writes both zips into `dist/` from a clean commit.

## License

The SBO License, version 1.0 or later: see [LICENSE](LICENSE), [NOTICE](NOTICE) and
[EXCLUDED-PARTIES.md](EXCLUDED-PARTIES.md). The License gives no rights to the Excluded Parties.

Stellar Blade belongs to SHIFT UP. Stellar Closet is an unofficial fan mod. It is not affiliated with or endorsed by
SHIFT UP or Sony Interactive Entertainment.
