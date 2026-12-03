# Changelog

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
