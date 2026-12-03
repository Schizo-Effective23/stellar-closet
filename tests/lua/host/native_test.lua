-- Copyright (C) 2026 the Stellar Closet contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE; NOTICE adds a permission.
-- The native part's wrappers (host/native.lua) over a fake package.loadlib: each export's answer (how many of its
-- arguments come back) mapped to the wrapper's value, and each wrapper's answer when its export is missing.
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
        eq(M.native_pad,nil) eq(M.wheel_reads,nil) eq(M.pad_bits,nil) eq(M.pad_levels,nil) eq(M.held_keys,nil)
        eq(M.mouse_wheel,nil) eq(M.nav_held,nil) eq(M.nav_presses,nil) eq(M.nav_presses_drop,nil) eq(M.left_clicks,nil)
        eq(M.native_tick(),nil) eq(M.uidev(),nil)
        local v,why=M.pause_page() eq(v,nil) ok(why:find('no coop_pause_page',1,true),why)
        v,why=M.pause_hold(1) eq(v,nil) ok(why:find('no coop_equip_hold_all',1,true),why)
        v,why=M.pause_top(true) eq(v,nil) ok(why:find('no coop_equip_top_on',1,true),why)
        v,why=M.top_presses() eq(v,nil) ok(why:find('no coop_equip_top_read',1,true),why)
        v,why=M.pause_sticks(false) eq(v,nil) ok(why:find('no coop_equip_sticks_off',1,true),why)
        v,why=M.pause_open_equip() eq(v,nil) ok(why:find('no coop_pause_open_equip',1,true),why)
        v,why=M.closet_sb() eq(v,nil) ok(why:find('no coop_closet_sb',1,true),why)
        v,why=M.native_start() eq(v,nil) ok(why:find('no closet_start',1,true),why)
    end,
    -- SBO builds its wheel reads only when coop_stick, coop_held and coop_fkey all load; ours need coop_held alone.
    wheel_reads_from_coop_held_alone=function()
        local M=load({coop_held=3})
        ok(M.wheel_reads~=nil,'built from coop_held alone')
        eq(M.wheel_reads.held(),3,'D-pad Right held')
        M=load({coop_padbits=1,coop_levels=1})
        eq(M.wheel_reads,nil,'absent without coop_held')
    end,
    pad=function()
        local M=load({coop_pad=5})
        eq(M.pad(),5,'the event number')
        M=load({})
        eq(M.native_pad,nil)
    end,
    pad_bits_and_levels=function()
        local M=load({coop_padbits=1+4+8,coop_levels=function(c)
            -- which 0 to 5 in turn: right x 64, right y 0, left trigger 64, right trigger 32, left x 32, left y 48
            local levels={64,0,64,32,32,48}
            return 1+65*(c-1)+levels[c]
        end})
        eq(M.pad_bits(),12,'R3 and Back')
        local rx,ry,lt,rt,lx,ly=M.pad_levels()
        eq(rx,1) eq(ry,-1) eq(lt,1) eq(rt,0.5) eq(lx,0) eq(ly,0.5)
        M=load({coop_padbits=1})
        eq(M.pad_bits,nil,'both needed') eq(M.pad_levels,nil)
    end,
    keys_wheel_nav=function()
        local M=load({coop_keys=1+512+4,coop_wheel=65-3,coop_nav=1+8,coop_navpress=2+2+17*5,coop_clicks=2+3})
        eq(M.held_keys(),516) eq(M.mouse_wheel(),-3) eq(M.nav_held(),8)
        local up,down=M.nav_presses() eq(up,2) eq(down,5)
        eq(M.left_clicks(),3)
        M=load({coop_navpress=1,coop_clicks=1,coop_navdrop=0})
        eq(M.nav_presses(),nil,'not in front') eq(M.left_clicks(),nil,'not in front')
        M.nav_presses_drop()
    end,
    pause_page=function()
        for n,want in pairs({[1]=1,[10]=10,[11]='other',[12]='none',[13]='off'}) do
            eq(load({coop_pause_page=n}).pause_page(),want,'answer '..n)
        end
        local v,why=load({coop_pause_page=0}).pause_page()
        eq(v,nil) eq(why,'coop_pause_page answered 0')
    end,
    holds=function()
        local M=load({coop_equip_hold_off=1,coop_equip_hold_all=2,coop_equip_hold_camera=1,coop_equip_hold_pick=1,
            coop_equip_top_on=1,coop_equip_top_off=2,coop_equip_top_read=2+4,coop_equip_sticks_on=2,
            coop_equip_sticks_off=1})
        eq(M.pause_hold(0),'set') eq(M.pause_hold(1),'off') eq(M.pause_hold(3),'set')
        eq(M.pause_top(true),'set') eq(M.pause_top(false),'off') eq(M.pause_top(nil),'off')
        eq(M.top_presses(),4)
        eq(M.pause_sticks(true),'off') eq(M.pause_sticks(false),'set')
        local v,why=load({coop_equip_top_read=1}).top_presses()
        eq(v,nil) eq(why,'coop_equip_top_read answered 1')
    end,
    pause_open_equip=function()
        for n,want in ipairs({'opened','shown','locked','off'}) do
            eq(load({coop_pause_open_equip=n}).pause_open_equip(),want)
        end
    end,
    closet_sb=function()
        local text='5=BS_05:0 8=-'
        local M=load({coop_closet_sb=function(c) return c<=#text and 1+text:byte(c) or 1 end})
        eq(M.closet_sb(),text)
        local v,why=load({coop_closet_sb=0}).closet_sb()
        eq(v,nil) ok(why:find('is off',1,true),why)
    end,
    start_tick_uidev=function()
        eq(load({closet_start=1}).native_start(),'started')
        eq(load({closet_start=2}).native_start(),'off')
        local M=load({closet_tick=function(c) return c<3 and 1 or 2 end,closet_uidev=function(c) return c==1 and 0 or 1+4 end})
        eq(M.native_tick(),false,'the pack thread runs') eq(M.native_tick(),false) eq(M.native_tick(),true,'done')
        eq(M.uidev(),nil,'0 before the first read') eq(M.uidev(),4,'1 + the device')
    end,
})
