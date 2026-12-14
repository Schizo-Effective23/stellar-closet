-- Copyright (C) 2026 the Stellar Closet contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE; NOTICE adds a permission.
-- The Lua host (host/host.lua) over fake UE4SS globals and no DLL: every field of M the closet code reads is set
-- (a grep of closet/**, so a field SBO's closet starts to read fails here); the stubs answer as stated; the frame
-- loop runs restore, then the native tick, then tick; it goes on past a raising call; the closet console command
-- hands up to six words to the closet and refuses a seventh. main.lua stands down while SBO is installed and enabled.
local run=dofile('tests/lua/closet/run.lua')

-- No folder of the test is made: the closet's thumbs make theirs with os.execute('mkdir'). Its stores write
-- beside the mod; both fail or do nothing under a folder that does not exist.
os.execute=function() return true end
local real_print=print
local FOLDER=(os.getenv('TEMP') or '.')..'\\stellar-closet-host-test-none\\Mods\\StellarCloset'
local g -- The fake UE4SS of the last start.
local function start(dll)
    g={loops={},console={},logged={},binds=0}
    function LoopInGameThreadWithDelay(_,f) g.loops[#g.loops+1]=f end
    function RegisterConsoleCommandHandler(name,f) g.console[name]=f end
    function ExecuteInGameThread(f) f() end
    function RegisterKeyBind() g.binds=g.binds+1 end
    Key=setmetatable({},{__index=function(_,k) return k end})
    ModifierKey=Key
    function StaticFindObject() return nil end
    function LoadAsset() end
    function RegisterHook() end
    package.loaded.UEHelpers={GetPlayer=function() return nil end,GetPlayerController=function() return nil end}
    _G.print=function(m) g.logged[#g.logged+1]=m end
    local real=package.loadlib
    package.loadlib=function(_,name)
        if not dll then return nil,'The specified module could not be found.','open' end
        if name=='*' then return true end
        if dll[name] then return dll[name] end
        return nil,'The specified procedure could not be found.','init'
    end
    local ok,M=pcall(function() return require('host.host').run(FOLDER) end)
    package.loadlib=real
    _G.print=real_print
    assert(ok,M)
    return M
end
local function said(text)
    for _,l in ipairs(g.logged) do if l:find(text,1,true) then return true end end
    return false
end
-- The host fields closet/** reads: M.<field> in code (comments cut) of each file that has no M of its own, and
-- B.<field> in closet/reads.lua (main/boot.lua's M, handed in as o.M).
local function fields_read()
    local found={}
    local list=io.popen('git ls-files mod/StellarCloset/Scripts/closet')
    for path in list:lines() do
        if path:match('%.lua$') then
            local f=assert(io.open(path,'rb'))
            local text=f:read('a')
            f:close()
            local own=text:find('\nlocal M%s*=')~=nil
            local name=own and (text:find('o%.M') and 'B') or (not own and 'M')
            if name then
                for line in text:gmatch('[^\n]+') do
                    line=' '..line:gsub('%-%-.*$','')
                    for field in line:gmatch('[^%w_.]'..name..'%.([%a_][%w_]*)') do found[field]=true end
                end
            end
        end
    end
    list:close()
    return found
end
-- Nil by design: no SBO menu, no SBO settings.
local NIL={menu=true,settings=true}

local fake_closet -- The fake closet's record of the last start with it.
local function with_fake_closet()
    fake_closet={calls={},words=nil,raise={}}
    local function step(name) return function()
        fake_closet.calls[#fake_closet.calls+1]=name
        if fake_closet.raise[name] then error(name..' raised') end
    end end
    package.loaded['closet.wiring']={exports={'closet','closet_equip'},
        new=function(M)
            M.closet={restore=step('restore'),tick=step('tick')}
            return {closet=function(...) fake_closet.words={n=select('#',...),...}; return true,'done' end}
        end,
        build={equip=function(M) M.closet_equip={pad=function(w) fake_closet.calls[#fake_closet.calls+1]='pad '..w end,
            shown=function() return false end} end}}
end

run('host',{
    a_every_field_the_closet_reads_is_set=function()
        package.loaded['closet.wiring']=nil
        -- Every export there, each answering 0: the DLL's fields are set.
        local M=start(setmetatable({},{__index=function() return function() end end}))
        local found=fields_read()
        local exports={}
        for _,x in ipairs(require('closet.wiring').exports) do exports[x]=true end
        local n=0
        for field in pairs(found) do
            if not exports[field] and not NIL[field] then
                n=n+1
                ok(M[field]~=nil,'M.'..field..' is read by closet/** and not set by the host')
            end
        end
        ok(n>=15,'the grep found the host fields: '..n)
        ok(found.wheel_reads and found.link and found.hud_shown,'reads.lua and wiring.lua grepped')
        eq(M.menu,nil) eq(M.settings,nil)
        -- Each M.kit and M.link function closet/wiring.lua calls is there too: one missing raises on every pass.
        local f=assert(io.open('mod/StellarCloset/Scripts/closet/wiring.lua','rb'))
        local text=f:read('a'):gsub('%-%-[^\n]*','')
        f:close()
        local called=0
        for part,name in text:gmatch('[^%w_.]M%.([%a_]+)%.([%a_]+)%(') do
            if part=='kit' or part=='link' then
                called=called+1
                eq(type(M[part][name]),'function','M.'..part..'.'..name)
            end
        end
        ok(called>=5,'the grep found the calls: '..called)
    end,
    b_link_and_stubs=function()
        package.loaded['closet.wiring']=nil
        local M=start(nil)
        eq(type(M.link.store),'function') eq(type(M.link.uidev),'function') eq(type(M.link.status),'function')
        eq(M.link.status(),nil) eq(M.link.uidev(),nil,'no DLL')
        eq(type(M.link.store('coop-closet.txt').load),'function')
        eq(M.riding(),nil) eq(M.doro.active(),nil) eq(M.gun.out(),nil) eq(M.emote.active(),nil) eq(M.wear.worn(),nil)
        eq(M.kit.ready(),false) eq(M.kit.off(),true) eq(M.kit.holding(),false) eq(M.kit.refocus(),nil)
        eq(M.kit.screen(),nil)
        ok(said('Native part not loaded'),'said')
        ok(g.binds>0,'keys bound')
    end,
    c_probe_11_answers_the_ui_is_not_up=function()
        package.loaded['closet.wiring']=nil
        start(nil)
        g.logged={}
        eq(g.console.closet(nil,{'probe','11'}),true,'handled')
        ok(said('STOP: closet probe: the UI is not up'),table.concat(g.logged))
    end,
    d_restore_native_tick_tick_order=function()
        with_fake_closet()
        local M=start({closet_tick=function() fake_closet.calls[#fake_closet.calls+1]='native'; return 1 end,
            sbo_pad=function() end})
        ok(M.native_pad,'pad loaded')
        g.loops[1]()
        same(fake_closet.calls,{'restore','native','tick'})
    end,
    e_a_raising_call_does_not_stop_the_loop=function()
        with_fake_closet()
        local pads={5,0}
        start({sbo_pad=function(...) return table.unpack({...},1,table.remove(pads,1) or 0) end})
        fake_closet.raise.restore=true
        g.loops[1]()
        same(fake_closet.calls,{'restore','tick','pad select'},'tick and the pad after a raising restore')
        fake_closet.calls={}
        fake_closet.raise.tick=true
        g.loops[1]()
        same(fake_closet.calls,{'restore','tick'},'the next frame runs too')
        ok(said('closet: error (logged once'),'logged')
    end,
    f_six_words_reach_the_closet_a_seventh_is_refused=function()
        with_fake_closet()
        start(nil)
        g.console.closet(nil,{'colour','glow','1','2','3','x'})
        same(fake_closet.words,{n=6,'colour','glow','1','2','3','x'})
        ok(said('OK: done'),'answered')
        fake_closet.words=nil
        g.console.closet(nil,{'colour','glow','1','2','3','x','y'})
        eq(fake_closet.words,nil,'not handed on')
        ok(said('STOP: '..require('closet.commands').USE),'Commands.USE')
        g.console.closet(nil,{})
        same(fake_closet.words,{n=6},'no word: status, nil-padded')
    end,
    g_main_stands_down_while_sbo_is_on=function()
        local folder,ran=nil,false
        local Host=require('host.host')
        local real_run,real_getinfo,real_open=Host.run,debug.getinfo,io.open
        local MODS='C:\\G\\Mods'
        Host.run=function(f) ran=true; folder=f end
        debug.getinfo=function() return {source='@'..MODS..'\\StellarCloset\\Scripts\\main.lua'} end
        local files
        io.open=function(p) if files[p] then return {read=function() return files[p] end,close=function() end} end end
        local logged={}
        _G.print=function(m) logged[#logged+1]=m end
        local function main()
            ran=false
            local ok,e=pcall(dofile,'mod/StellarCloset/Scripts/main.lua')
            assert(ok,e)
        end
        files={[MODS..'\\StellarCoop\\Scripts\\main.lua']='',[MODS..'\\StellarCoop\\enabled.txt']=''}
        main()
        eq(ran,false,'SBO on: nothing of ours runs')
        eq(logged[1],require('host.standdown').LINE..'\n')
        files={[MODS..'\\StellarCoop\\Scripts\\main.lua']='',[MODS..'\\mods.txt']='StellarCoop : 0\n'}
        main()
        eq(ran,true,'SBO off: the host runs') eq(folder,MODS..'\\StellarCloset')
        Host.run,debug.getinfo,io.open,_G.print=real_run,real_getinfo,real_open,real_print
    end,
})
