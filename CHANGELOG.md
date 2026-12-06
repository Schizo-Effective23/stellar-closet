# Changelog

## Unreleased

The closet synced again from Stellar Blade Online commit abca1975 (branch `equipment-closet`).

- Make preview and Save preset show the touchpad glyph, also over SB's dot on a DualSense.
- Presets page: frames her whole body when it opens and after SB refills the list, holds its top view after SB moves
  the camera and lets go when SB's tile takes the focus, and opens with no synchronous mesh load.
- Custom list: R3, G and a click on SB's Favorite hint mark a favourite.
- The Hair Salon's hint bar hides under the Colour & options page.
- Safer files: a colour file that did not read is never overwritten, a preset change whose file is not written is
  refused, SB's own items are saved without values they never showed, and a pack that did not open is never kept.
- A pack fit is worn only on its own character. Index lines with a call, a comment or another string kind are refused.
- The input holds chain after another mod's hook. The pause menu answers opened only for a waiting Equipment request.
- Faster first opens, Hair Salon and PlayStation glyph look-ups.
- The pad passes on LB + D-pad Left (Stellar Blade Online's chat); Stellar Closet ignores it.
- Stands down for Stellar Blade Online's renamed folder too (`Mods/StellarBladeOnline/`, mods.txt line
  `StellarBladeOnline`). Before, both closets ran at once beside an SBO from after its rename.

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
