-- Copyright (C) 2026 the Stellar Closet contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE; NOTICE adds a permission.
-- The stand-down: Stellar Closet runs nothing while Stellar Blade Online is installed and enabled, so two closets never
-- hold the same game slots. SBO's folder is Mods/StellarBladeOnline since its rename (SBO #32), Mods/StellarCoop
-- before it; either one counts, each with its own name. Installed: its Scripts/main.lua exists. Enabled: its
-- enabled.txt exists (UE4SS starts every mod folder that has one; whether mods.txt's <name> : 0 overrides it is not
-- checked in game, so enabled.txt alone counts), or mods.txt says <name> : 1. Pure: the caller hands in the file reads.
local S={}
S.LINE='[StellarCloset] Stellar Blade Online is installed and enabled: its closet runs, Stellar Closet stands down.'
-- The Mods folder above a mod folder ('C:\\...\\Mods\\StellarCloset' gives 'C:\\...\\Mods'), or nil.
function S.mods_of(folder) return folder and folder:match('^(.*)[\\/][^\\/]+$') end
-- SBO's folder and mods.txt names, the new one first.
S.NAMES={'StellarBladeOnline','StellarCoop'}
-- mods.txt's value for name (StellarCoop by default): true for 1, false for another value, nil without a line.
-- Spaces around ':' are allowed; ';' starts a comment, on a line of its own or after the value. The last line counts.
function S.listed(text,name)
    local value
    local pattern='^%s*'..(name or 'StellarCoop')..'%s*:%s*(%S+)%s*$'
    for line in (text or ''):gmatch('[^\r\n]+') do
        local v=line:gsub(';.*$',''):match(pattern)
        if v then value=v=='1' end
    end
    return value
end
-- read(path): the file's text or nil; exists(path): true when the file exists.
function S.sbo_on(mods,read,exists)
    local list
    for _,name in ipairs(S.NAMES) do
        local sbo=mods..'\\'..name..'\\'
        if exists(sbo..'Scripts\\main.lua') then
            if exists(sbo..'enabled.txt') then return true end
            list=list or read(mods..'\\mods.txt') or ''
            if S.listed(list,name)==true then return true end
        end
    end
    return false
end
return S
