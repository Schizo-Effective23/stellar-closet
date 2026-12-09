-- Stellar Closet's copy of Stellar Blade Online's mod/StellarBladeOnline/Scripts/closet/debug.lua (MotherSphere, SBO License 1.0 or later), synced from 51995e9f by tools/sync_from_sbo.py. Change it in SBO.
-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later (LICENSE, github.com/StellarBladeOnline/stellar-blade-online); NOTICE adds a permission.
-- The closet's diagnostic dumps (the studio's material dumps and comrade mesh scan, the hint tree, the Hair Salon's
-- widget tree, Overlay_Root's children): off by default, so the pause menu never pays for them (220 ms of
-- the Equipment page's first show were material dumps). closet debug on turns them on for this Lua load.
local Debug={on=false}
return Debug
