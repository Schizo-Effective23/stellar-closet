-- Stellar Closet's adapted copy of Stellar Blade Online's mod/StellarCoop/Scripts/main/boot.lua:7-25, 54-271 (MotherSphere, SBO License 1.0 or later).
-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
-- The native part: StellarCloset.dll's exports as the closet calls them, on M. Changed from SBO's boot.lua: the DLL's
-- name; only the closet's exports; M.wheel_reads built from coop_held alone (SBO also wants coop_stick and coop_fkey,
-- which this DLL does not have); the new closet_start, closet_tick and closet_uidev. Each export is a C function in
-- Lua's shape that ignores its Lua state (the DLL links no Lua): its answer is how many of its arguments it hands
-- back. A missing export: nil (and why) from its wrapper, said once in the log.
return function(M)
local log=M.log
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
-- these fourteen arguments it hands back.
M.native_pad=nil
do
    local f,pad_why=export('coop_pad')
    if f then M.native_pad=f elseif loaded then log('Native pad unavailable: '..tostring(pad_why)) end
end
function M.pad() return select('#',M.native_pad(0,0,0,0,0,0,0,0,0,0,0,0,0,0)) end
-- The closet's pad and key reads, as SBO's boot.lua documents them: M.wheel_reads.held() the D-pad button held (4
-- arguments: 1 D-pad Left alone, 3 D-pad Right alone, 4 both, 2 not in front), M.pad_bits() X, L3, R3 and Back held as
-- bits 1, 2, 4, 8 (16 arguments: 1 + the bits), M.pad_levels() the right stick's x and y, the triggers and the left
-- stick's x and y (six calls of 390 arguments: 1 + 65 * which + a level of 0 to 64), M.held_keys() the keys and mouse
-- buttons held as bits (1024 arguments: 1 + the bits), M.mouse_wheel() the notches since the last call (130 arguments:
-- 65 + the notches), M.nav_held() the menu keys held as bits (16 arguments: 1 + the bits), M.nav_presses() the Up and
-- Down arrow presses since the last call (290 arguments: 2 + up + 17 * down; 1 then nil), M.nav_presses_drop() forgets
-- them and the left clicks, M.left_clicks() the left mouse presses since the last call (18 arguments: 2 + the presses;
-- 1 then nil).
M.wheel_reads,M.pad_bits,M.pad_levels,M.held_keys,M.mouse_wheel,M.nav_held=nil,nil,nil,nil,nil,nil
M.nav_presses,M.nav_presses_drop,M.left_clicks=nil,nil,nil
if loaded then
    local zeros={}
    for i=1,1024 do zeros[i]=0 end
    local fns,missing={},{}
    for _,name in ipairs({'coop_held','coop_padbits','coop_levels','coop_keys','coop_wheel','coop_nav','coop_navpress',
        'coop_navdrop','coop_clicks'}) do
        local f,fn_why=export(name)
        if f then fns[name]=f else missing[name]=name..': '..tostring(fn_why) end
    end
    -- Only coop_held: the closet reads the D-pad Right held (closet/reads.lua dpad_held), never the emote wheel's stick.
    if missing.coop_held then log('Native D-pad reads unavailable: '..missing.coop_held)
    else M.wheel_reads={held=function() return select('#',fns.coop_held(0,0,0,0)) end} end
    local closet=missing.coop_padbits or missing.coop_levels
    if closet then log('Native pad bits and levels unavailable: '..closet)
    else
        function M.pad_bits() return select('#',fns.coop_padbits(table.unpack(zeros,1,16)))-1 end
        function M.pad_levels()
            local got={32,32,0,0,32,32}
            for _=1,6 do
                local n=select('#',fns.coop_levels(table.unpack(zeros,1,390)))-1
                got[n//65+1]=n%65
            end
            return (got[1]-32)/32,(got[2]-32)/32,got[3]/64,got[4]/64,(got[5]-32)/32,(got[6]-32)/32
        end
    end
    if missing.coop_keys then log('Native held keys unavailable: '..missing.coop_keys)
    else function M.held_keys() return select('#',fns.coop_keys(table.unpack(zeros,1,1024)))-1 end end
    if missing.coop_wheel then log('Native mouse wheel unavailable: '..missing.coop_wheel)
    else function M.mouse_wheel() return select('#',fns.coop_wheel(table.unpack(zeros,1,130)))-65 end end
    if missing.coop_nav then log('Native menu keys unavailable: '..missing.coop_nav)
    else function M.nav_held() return select('#',fns.coop_nav(table.unpack(zeros,1,16)))-1 end end
    if missing.coop_navpress then log('Native arrow presses unavailable: '..missing.coop_navpress)
    else
        function M.nav_presses()
            local n=select('#',fns.coop_navpress(table.unpack(zeros,1,290)))-2
            if n>=0 then return n%17,n//17 end
        end
    end
    if missing.coop_navdrop then log('Native arrow presses unavailable: '..missing.coop_navdrop)
    else function M.nav_presses_drop() fns.coop_navdrop(0) end end
    if missing.coop_clicks then log('Native left clicks unavailable: '..missing.coop_clicks)
    else
        function M.left_clicks()
            local n=select('#',fns.coop_clicks(table.unpack(zeros,1,18)))-2
            if n>=0 then return n end
        end
    end
end
-- The open pause menu's tab, out of thirteen arguments: 1 to 10, 'other' (11), 'none' (12: no pause menu open) or
-- 'off' (13). Without the export: nil and why.
local TAB={[11]='other',[12]='none',[13]='off'}
local native_page,page_why=export('coop_pause_page')
function M.pause_page()
    if not native_page then return nil,'the native part has no coop_pause_page ('..tostring(page_why)..')' end
    local n=select('#',native_page(0,0,0,0,0,0,0,0,0,0,0,0,0))
    if n>=1 and n<=10 then return n end
    if TAB[n] then return TAB[n] end
    return nil,'coop_pause_page answered '..n
end
-- The closet's hold on SB's Equipment and Hair Salon input (native/src/closet/equip_hold.h): n 0 (SB gets every
-- action), 1 (none but the pause key), 2 (none of the triggers and Cancel) or 3 (none of Confirm and the triggers).
-- Out of two arguments: 'set' (1) or 'off' (2: not the pinned game build, a slot another mod holds, or after its
-- fault). Without the export: nil and why.
local HOLDS={[0]='coop_equip_hold_off','coop_equip_hold_all','coop_equip_hold_camera','coop_equip_hold_pick'}
local native_hold,hold_why={},{}
for n,name in pairs(HOLDS) do native_hold[n],hold_why[n]=export(name) end
local function set_or_off(f,name,f_why)
    if type(f)~='function' then return nil,'the native part has no '..tostring(name)..' ('..tostring(f_why)..')' end
    local got=select('#',f(0,0))
    if got==1 then return 'set' end
    if got==2 then return 'off' end
    return nil,name..' answered '..got
end
function M.pause_hold(n) return set_or_off(native_hold[n],HOLDS[n],hold_why[n] or why) end
-- The closet's top hold (its Custom and Stock sort): SB's UI_FaceButton_Top kept from SB and its presses counted.
-- M.pause_top(on) answers as M.pause_hold. M.top_presses() the kept presses since the last call (18 arguments: 2 +
-- presses, 1 off then nil).
local TOPS={[true]='coop_equip_top_on',[false]='coop_equip_top_off',read='coop_equip_top_read'}
local native_top,top_why={},{}
for k,name in pairs(TOPS) do native_top[k],top_why[k]=export(name) end
function M.pause_top(on)
    local k=on==true -- Its own local: t[on==true] inside a concatenation read nil under Lua 5.4.5 (SBO's note).
    return set_or_off(native_top[k],TOPS[k],top_why[k] or why)
end
function M.top_presses()
    local f=native_top.read
    if type(f)~='function' then return nil,'the native part has no coop_equip_top_read' end
    local got=select('#',f(0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0))
    if got>=2 then return got-2 end
    return nil,'coop_equip_top_read answered '..got
end
-- The closet's stick hold (its camera mode): SB's right stick turns and zooms the studio no more. Answers as
-- M.pause_hold.
local STICKS={[true]='coop_equip_sticks_on',[false]='coop_equip_sticks_off'}
local native_sticks,sticks_why={},{}
for k,name in pairs(STICKS) do native_sticks[k],sticks_why[k]=export(name) end
function M.pause_sticks(on)
    local k=on==true
    return set_or_off(native_sticks[k],STICKS[k],sticks_why[k] or why)
end
-- SB's pause menu asked for on its Equipment page (native/src/closet/pause_open.h), out of four arguments: 'opened',
-- 'shown' (it was open: now on Equipment), 'locked' (SB's tab lock, not playing, a cutscene or photo mode) or 'off'.
-- Without the export: nil and why.
local OPEN={'opened','shown','locked','off'}
local native_open,open_why=export('coop_pause_open_equip')
function M.pause_open_equip()
    if not native_open then return nil,'the native part has no coop_pause_open_equip ('..tostring(open_why)..')' end
    local n=select('#',native_open(0,0,0,0))
    if OPEN[n] then return OPEN[n] end
    return nil,'coop_pause_open_equip answered '..n
end
-- The game's equipped suit, hair, earring and face accessory of EVE (native/src/closet/sb_equip.h), one character a
-- call out of 129 arguments: 1 + the character, 1 at the text's end, 0 off. The text, or nil and why.
local native_sb,sb_why=export('coop_closet_sb')
function M.closet_sb()
    if not native_sb then return nil,'the native part has no coop_closet_sb ('..tostring(sb_why)..')' end
    local zeros,out={},{}
    for i=1,129 do zeros[i]=0 end
    for _=1,600 do -- The native text holds 511 characters at most.
        local n=select('#',native_sb(table.unpack(zeros)))
        if n==0 then return nil,'coop_closet_sb is off (not the pinned game build, or after its fault)' end
        if n==1 then return table.concat(out) end
        out[#out+1]=string.char(n-1)
    end
    return nil,'coop_closet_sb gave no end'
end
end
