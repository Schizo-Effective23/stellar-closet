-- Copyright (C) 2026 the Stellar Closet contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE; NOTICE adds a permission.
-- The native part's wrappers (host/native.lua) over a fake package.loadlib: each export's answer (how many of its
-- arguments come back) mapped to the wrapper's value; each wrapper's answer when its export is missing. The closet's
-- own reads and holds are closet/native.lua's (tests/lua/closet/native_test.lua): the host sets none of them.
local run=dofile('tests/lua/closet/run.lua')

local FOLDER='C:\\G\\Mods\\StellarCloset'
-- answers: export name to how many arguments it hands back (a number, or a function of the call count). Absent: the
-- export is missing. dll=false: the DLL does not load. Answers M and the log.
local function load(answers,dll)
    local logged,asked={},{}
    local real=package.loadlib
    package.loadlib=function(path,name)
        asked[#asked+1]=path
        if dll==false then return nil,'The specified module could not be found.','open' end
        if name=='*' then return true end
        local a=answers[name]
        if a==nil then return nil,'The specified procedure could not be found.','init' end
        local calls=0
        return function(...)
            calls=calls+1
            local n=type(a)=='function' and a(calls) or a
            assert(n<=select('#',...),name..' hands back more than it got')
            return table.unpack({...},1,n)
        end
    end
    local M={folder=FOLDER,log=function(m) logged[#logged+1]=m end}
    local ok,e=pcall(dofile,'mod/StellarCloset/Scripts/host/native.lua')
    local okf,ef=pcall(function() e(M) end)
    package.loadlib=real
    assert(ok,e) assert(okf,ef)
    return M,logged,asked
end
local function has(lines,text)
    for _,l in ipairs(lines) do if l:find(text,1,true) then return true end end
    return false
end

run('native',{
    loads_stellar_closet_dll=function()
        local _,logged,asked=load({})
        eq(asked[1],FOLDER..'\\StellarCloset.dll')
        ok(has(logged,'Native part loaded.'))
    end,
    no_dll=function()
        local M,logged=load({},false)
        ok(has(logged,'Native part not loaded'),'said')
        eq(M.native_pad,nil) eq(M.wheel_reads,nil) eq(M.mouse_wheel,nil)
        eq(M.native_tick(),nil) eq(M.uidev(),nil)
        local v,why=M.pause_page() eq(v,nil) ok(why:find('no sbo_pause_page',1,true),why)
        v,why=M.native_start() eq(v,nil) ok(why:find('no closet_start',1,true),why)
    end,
    -- SBO builds its wheel reads only when sbo_stick, sbo_held and sbo_fkey all load; ours need sbo_held alone.
    wheel_reads_from_sbo_held_alone=function()
        local M=load({sbo_held=3})
        ok(M.wheel_reads~=nil,'built from sbo_held alone')
        eq(M.wheel_reads.held(),3,'D-pad Right held')
        M=load({sbo_wheel=65})
        eq(M.wheel_reads,nil,'absent without sbo_held')
    end,
    pad=function()
        local M=load({sbo_pad=5})
        eq(M.pad(),5,'the event number')
        eq(load({sbo_pad=17}).pad(),17,'event 17 (RT pulled) fits in the seventeen arguments')
        M=load({})
        eq(M.native_pad,nil)
    end,
    mouse_wheel=function()
        eq(load({sbo_wheel=65-3}).mouse_wheel(),-3)
        eq(load({}).mouse_wheel,nil)
    end,
    closet_reads_and_holds_are_not_the_hosts=function()
        local M=load({sbo_padbits=1,sbo_levels=1,sbo_keys=1,sbo_nav=1,sbo_navpress=1,sbo_navdrop=0,
            sbo_clicks=1,sbo_equip_hold_off=1,sbo_equip_top_on=1,sbo_equip_sticks_on=1,sbo_pause_open_equip=1,
            sbo_closet_sb=1})
        for _,f in ipairs({'pad_bits','pad_levels','held_keys','nav_held','nav_presses','nav_presses_drop',
            'left_clicks','pause_hold','pause_top','top_presses','pause_sticks','pause_open_equip','closet_sb'}) do
            eq(M[f],nil,f)
        end
    end,
    pause_page=function()
        for n,want in pairs({[1]=1,[10]=10,[11]='other',[12]='none',[13]='off'}) do
            eq(load({sbo_pause_page=n}).pause_page(),want,'answer '..n)
        end
        local v,why=load({sbo_pause_page=0}).pause_page()
        eq(v,nil) eq(why,'sbo_pause_page answered 0')
    end,
    start_tick_uidev=function()
        eq(load({closet_start=1}).native_start(),'started')
        eq(load({closet_start=2}).native_start(),'off')
        local M=load({closet_tick=function(c) return c<3 and 1 or 2 end,closet_uidev=function(c) return c==1 and 0 or 1+4 end})
        eq(M.native_tick(),false,'the pack thread runs') eq(M.native_tick(),false) eq(M.native_tick(),true,'done')
        eq(M.uidev(),nil,'0 before the first read') eq(M.uidev(),4,'1 + the device')
    end,
})
