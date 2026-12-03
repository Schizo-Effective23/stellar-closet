-- Copyright (C) 2026 the Stellar Closet contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE; NOTICE adds a permission.
-- The stand-down (host/standdown.lua) over a fake Mods folder: SBO counts as on when its main.lua is there and either
-- its enabled.txt is there or mods.txt says StellarCoop : 1.
local run=dofile('tests/lua/closet/run.lua')
local S=require('host.standdown')

local MODS='C:\\G\\Mods'
local MAIN=MODS..'\\StellarCoop\\Scripts\\main.lua'
local ENABLED=MODS..'\\StellarCoop\\enabled.txt'
local LIST=MODS..'\\mods.txt'
-- files: path to text; a path absent from it does not exist.
local function on(files)
    return S.sbo_on(MODS,function(p) return files[p] end,function(p) return files[p]~=nil end)
end

run('standdown',{
    no_sbo=function()
        eq(on({[LIST]='StellarCoop : 1\n',[ENABLED]=''}),false,'no main.lua: not installed')
    end,
    installed_no_switch=function()
        eq(on({[MAIN]=''}),false,'main.lua alone')
        eq(on({[MAIN]='',[LIST]='Other : 1\n'}),false,'mods.txt without StellarCoop')
    end,
    enabled_txt=function() eq(on({[MAIN]='',[ENABLED]=''}),true) end,
    enabled_txt_beats_mods_txt_zero=function()
        eq(on({[MAIN]='',[ENABLED]='',[LIST]='StellarCoop : 0\n'}),true,'enabled.txt plus StellarCoop : 0')
    end,
    mods_txt_one=function() eq(on({[MAIN]='',[LIST]='CheatManagerEnablerMod : 1\r\nStellarCoop : 1\r\n'}),true) end,
    mods_txt_zero=function() eq(on({[MAIN]='',[LIST]='StellarCoop : 0\n'}),false) end,
    spacing=function()
        eq(on({[MAIN]='',[LIST]='StellarCoop:1'}),true,'no spaces')
        eq(on({[MAIN]='',[LIST]='  StellarCoop \t:   1  \n'}),true,'many spaces')
    end,
    comments=function()
        eq(on({[MAIN]='',[LIST]='; StellarCoop : 1\n'}),false,'a ; comment line')
        eq(on({[MAIN]='',[LIST]='StellarCoop : 1 ; on for the online session\n'}),true,'a trailing comment')
        eq(on({[MAIN]='',[LIST]='StellarCoop : 0 ; StellarCoop : 1\n'}),false,'a 1 inside a trailing comment')
    end,
    name_is_exact=function()
        eq(on({[MAIN]='',[LIST]='StellarCoopX : 1\nXStellarCoop : 1\n'}),false)
    end,
    mods_of=function()
        eq(S.mods_of('C:\\G\\Mods\\StellarCloset'),'C:\\G\\Mods')
        eq(S.mods_of('C:/G/Mods/StellarCloset'),'C:/G/Mods')
        eq(S.mods_of(nil),nil)
    end,
})
