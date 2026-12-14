# Changelog

## 0.2.0 (2026-12-13)

The closet synced from Stellar Blade Online commit 30428fd4 (branch `test-all`).

**Mix and Match is a beta preview. It does not work properly yet.** Expect clipping, missing pieces and pieces that
sit wrong. It opens from the Body tile, whose text says "In beta."

New:

- Weapons tile: lists the installed CNS-format weapon packs and Blood Edge. The weapon under the cursor turns in front
  of EVE. Display only: the equipped sword and its stats stay the game's.
- Head tile: face, eyes, piercings and accessories on any body.
- Presets, Head, Body (Mix and Match, beta) and Weapons tiles on the Equipment page in place of the six region icons.
- Search box for the Custom sort of the Nano Suit list: `/` (Shift+7 on some keyboard layouts).
- The Nano Suit list opens on the worn pack outfit.
- Custom sort: R3, G and a click on the game's Favorite hint mark a favourite.
- Mix and Match (Beta): pick a base body, then a region, then single pieces that fit that body. 31 compatibility files
  for known packs ship with the mod.

Fixed:

- Both closets ran at once beside a Stellar Blade Online from after its rename. Stellar Closet now also stands down for
  `Mods/StellarBladeOnline/`.
- Make preview and Save preset showed a white dot for their button. They show the touchpad glyph now.
- The kept look comes back after a load and a save load, sooner than before. A look that crashed the game while it went
  on is not worn again at the next start.
- The studio EVE wears the same head, colours and light as EVE in the world.
- An outfit of Lily, Adam or the Drone with a space in its name came off at each game start. It stays on now (SBO
  commit d6259086).
- The Presets page frames her whole body and opens with no long mesh load.
- A stale player controller after a load from the title kept the closet off until the next load.
- A colour file that did not read is never overwritten. A preset change whose file is not written is refused. A pack
  that did not open keeps its pick.
- Up to 4096 packs are read, not 256.
- Long garbage collection passes are spread over seconds. First opens, the Hair Salon and long lists are faster.

Changed:

- Made for UE4SS 4.0, the version Stellar Blade Online uses (Nexus mod 4200). Not tested on UE4SS 1.3 (v3.0.1 Beta).
- The saved files are named `sbo-closet*.txt`, as in Stellar Blade Online. At the first start the old `coop-closet*.txt`
  files are copied to the new names once. The old files stay.

## 0.1.0 (2026-12-03)

The first release of Stellar Closet as a mod of its own. Its closet is Stellar Blade Online's, synced from SBO commit
141c4d85 (branch `equipment-closet`).

- The equipment closet of Stellar Blade Online on the game's Equipment page: pack outfits, the Hair Salon, Colour &
  options, presets and favourites, the studio camera and lights, preview pictures, Lily, Adam and the Drone.
- Mix and match (pieces of several outfits, the region pages, body shape) is not fully implemented yet.
- Its own Lua host and its own `StellarCloset.dll` in `Mods/StellarCloset/`. SBO is not needed.
- Stands down while Stellar Blade Online is installed and enabled.
- Copies SBO's `coop-closet*.txt` files once at the first start.
- Pad and keyboard for everything, PlayStation glyphs on every pad, the game's key icons on the keyboard.
- Reads CNS-format packs (`*.dekcns.json`) as data only.
