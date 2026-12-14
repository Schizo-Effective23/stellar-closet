-- Stellar Closet's adapted copy of Stellar Blade Online's mod/StellarBladeOnline/Scripts/main/boot.lua:7-55, 73-115 (MotherSphere, SBO License 1.0 or later).
-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
-- The native part: StellarCloset.dll's exports as the closet calls them, on M. Changed from SBO's boot.lua: the DLL's
-- name; only the closet's exports; M.wheel_reads built from sbo_held alone (SBO also wants sbo_stick and sbo_fkey,
-- which this DLL does not have); the new closet_start, closet_tick and closet_uidev. The closet's own reads and holds
-- are closet/native.lua's, as in SBO. Each export is a C function in
-- Lua's shape that ignores its Lua state (the DLL links no Lua): its answer is how many of its arguments it hands
-- back. A missing export: nil (and why) from its wrapper, said once in the log.
return function(M)
local log=M.log
-- The Lua GC's step multiplier, 4 and not Lua's 100: a collection spreads over seconds, not one long pass (SBO's
-- boot.lua measured 70 to 181 ms passes at 100). 0 keeps the pause.
collectgarbage('incremental',0,4)
-- UEHelpers' player controller checked at each call (core/unreal.lua keep_controller): a stale one hid the world.
do
    local ok,UE=pcall(require,'UEHelpers')
    if ok and type(UE)=='table' and UE.GetPlayerController then require('core.unreal').keep_controller(UE) end
end
local DLL=M.folder and M.folder..'\\StellarCloset.dll'
local loaded,why=false,'mod folder unknown'
if DLL and package and package.loadlib then loaded,why=package.loadlib(DLL,'*') end
log(loaded and 'Native part loaded.' or 'Native part not loaded: '..tostring(why))
local function export(name)
    if not loaded then return nil,why end
    local f,e=package.loadlib(DLL,name)
    if type(f)=='function' then return f end
    return nil,e
end
-- The start: the game build's pin check, the pack list's thread, the XInput load. 'started', or 'off' (not the
-- pinned game build), or nil and why.
local native_start,start_why=export('closet_start')
function M.native_start()
    if not native_start then return nil,'the native part has no closet_start ('..tostring(start_why)..')' end
    local n=select('#',native_start(0,0))
    if n==1 then return 'started' end
    if n==2 then return 'off' end
    return nil,'closet_start answered '..n
end
-- The per-frame entry: the wheel subclass given back, the equip hold's tick, SB's input device read, the pad hook's
-- install retry. true once the pack list's thread is done, false before; nil without the export.
local native_tick,tick_why=export('closet_tick')
if not native_tick then log('Native tick unavailable: '..tostring(tick_why)) end
function M.native_tick()
    if native_tick then return select('#',native_tick(0,0))==2 end
end
-- SB's input device (3 to 6 a pad, 1 or 2 a keyboard), read each frame by closet_tick: 1 + the device of 16
-- arguments; 0 (nil here) before the first read or after its fault.
local native_uidev=export('closet_uidev')
function M.uidev()
    if not native_uidev then return nil end
    local n=select('#',native_uidev(0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0))
    if n>=1 then return n-1 end
end
-- The XInput pad, read by the native part: UE4SS binds keyboard keys only. Its event (0 for none) is how many of
-- these seventeen arguments it hands back.
M.native_pad=nil
do
    local f,pad_why=export('sbo_pad')
    if f then M.native_pad=f elseif loaded then log('Native pad unavailable: '..tostring(pad_why)) end
end
function M.pad() return select('#',M.native_pad(0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0)) end
-- M.wheel_reads.held() the D-pad button held (4 arguments: 1 D-pad Left alone, 3 D-pad Right alone, 4 both, 2 not in
-- front), M.mouse_wheel() the notches since the last call (130 arguments: 65 + the notches).
M.wheel_reads,M.mouse_wheel=nil,nil
if loaded then
    local zeros={}
    for i=1,130 do zeros[i]=0 end
    local fns,missing={},{}
    for _,name in ipairs({'sbo_held','sbo_wheel'}) do
        local f,fn_why=export(name)
        if f then fns[name]=f else missing[name]=name..': '..tostring(fn_why) end
    end
    -- Only sbo_held: the closet reads the D-pad Right held (closet/reads.lua dpad_held), never the emote wheel's stick.
    if missing.sbo_held then log('Native D-pad reads unavailable: '..missing.sbo_held)
    else M.wheel_reads={held=function() return select('#',fns.sbo_held(0,0,0,0)) end} end
    if missing.sbo_wheel then log('Native mouse wheel unavailable: '..missing.sbo_wheel)
    else function M.mouse_wheel() return select('#',fns.sbo_wheel(table.unpack(zeros,1,130)))-65 end end
end
-- The open pause menu's tab, out of thirteen arguments: 1 to 10, 'other' (11), 'none' (12: no pause menu open) or
-- 'off' (13). Without the export: nil and why.
local TAB={[11]='other',[12]='none',[13]='off'}
local native_page,page_why=export('sbo_pause_page')
function M.pause_page()
    if not native_page then return nil,'the native part has no sbo_pause_page ('..tostring(page_why)..')' end
    local n=select('#',native_page(0,0,0,0,0,0,0,0,0,0,0,0,0))
    if n>=1 and n<=10 then return n end
    if TAB[n] then return TAB[n] end
    return nil,'sbo_pause_page answered '..n
end
end
