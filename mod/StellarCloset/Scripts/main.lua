-- Stellar Closet's adapted copy of Stellar Blade Online's mod/StellarCoop/Scripts/main.lua:17 (MotherSphere, SBO License 1.0 or later).
-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
-- Stellar Closet, the file UE4SS runs. While Stellar Blade Online is installed and enabled (host/standdown.lua), its
-- own closet runs: this logs one line and stops before anything of ours touches the game. Else host/host.lua runs.
local folder=debug.getinfo(1,'S').source:match('^@(.*)[\\/]Scripts[\\/][^\\/]*$')
local S=require('host.standdown')
local function read(path)
    local f=io.open(path,'rb')
    if not f then return nil end
    local text=f:read('a')
    f:close()
    return text
end
local function exists(path)
    local f=io.open(path,'rb')
    if f then f:close() end
    return f~=nil
end
local mods=S.mods_of(folder)
if mods and S.sbo_on(mods,read,exists) then
    print(S.LINE..'\n')
    return
end
require('host.host').run(folder)
