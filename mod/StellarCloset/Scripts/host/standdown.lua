-- Copyright (C) 2026 the Stellar Closet contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE; NOTICE adds a permission.
-- The stand-down: Stellar Closet runs nothing while Stellar Blade Online (Mods/StellarCoop) is installed and enabled,
-- so two closets never hold the same game slots. Installed: its Scripts/main.lua exists. Enabled: its enabled.txt
-- exists (UE4SS starts every mod folder that has one; whether mods.txt's StellarCoop : 0 overrides it is not checked
-- in game, so enabled.txt alone counts), or mods.txt says StellarCoop : 1. Pure: the caller hands in the file reads.
local S={}
S.LINE='[StellarCloset] Stellar Blade Online is installed and enabled: its closet runs, Stellar Closet stands down.'
-- The Mods folder above a mod folder ('C:\\...\\Mods\\StellarCloset' gives 'C:\\...\\Mods'), or nil.
function S.mods_of(folder) return folder and folder:match('^(.*)[\\/][^\\/]+$') end
-- mods.txt's StellarCoop value: true for 1, false for another value, nil without a line. Spaces around ':' are
-- allowed; ';' starts a comment, on a line of its own or after the value. The last StellarCoop line counts.
function S.listed(text)
    local value
    for line in (text or ''):gmatch('[^\r\n]+') do
        local v=line:gsub(';.*$',''):match('^%s*StellarCoop%s*:%s*(%S+)%s*$')
        if v then value=v=='1' end
    end
    return value
end
-- read(path): the file's text or nil; exists(path): true when the file exists.
function S.sbo_on(mods,read,exists)
    local sbo=mods..'\\StellarCoop\\'
    if not exists(sbo..'Scripts\\main.lua') then return false end
    if exists(sbo..'enabled.txt') then return true end
    return S.listed(read(mods..'\\mods.txt'))==true
end
return S
