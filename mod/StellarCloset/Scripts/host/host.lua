-- Stellar Closet's adapted copy of Stellar Blade Online's mod/StellarCoop/Scripts/main/frame.lua:7, 22-31; main/base.lua:6, 45-51; main/commands.lua:148-162; main/input.lua:320-327; main/pass.lua:127-131, 147-148 (MotherSphere, SBO License 1.0 or later).
-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
-- Stellar Closet's Lua host: the table M the closet's wiring (closet/wiring.lua) reads and writes, the closet console
-- command, the keys and the frame loop. SBO's runtime gives the closet the same M; the parts the closet does not need
-- (the Steam link, the menus, SBO's other modules) are left out. The fields of those parts the closet still reads
-- are stubs: menu and settings nil, riding, doro.active, gun.out, emote.active and wear.worn functions answering nil.
local Host={}
local NOOP=function() end
-- An export of the closet that failed at new: every field a function that does nothing (SBO's Loader.STUB).
local STUB=setmetatable({},{__index=function() return NOOP end,__call=NOOP})
Host.STUB=STUB
-- folder: the mod's folder (Mods\StellarCloset). Answers M.
function Host.run(folder)
assert(type(LoopInGameThreadWithDelay)=='function','This UE4SS lacks game-thread timers.')
local print=print
local function log(message) print('[StellarCloset] '..tostring(message)..'\n') end
local M={print=print,log=log,folder=folder}
-- Each call in the frame loop runs guarded: an error that escapes it is logged once a Lua load for that function,
-- with its traceback. The calls after it still run. A guarded call gives back its first two results, or nothing
-- after an error.
local escaped={}
local running
local function traced(message)
    if escaped[running] then return message end
    return debug.traceback(message,2)
end
function M.guarded(name,f,...)
    running=f
    local ran,ok,message=xpcall(f,traced,...)
    if ran then return ok,message end
    local key=f or name
    if not escaped[key] then
        escaped[key]=true
        log(name..': error (logged once until the mod reloads; the rest goes on): '..tostring(ok))
    end
end
-- Notices on the line above EVE (ui/kit/notice.lua), in the game's language; the log keeps English.
M.notice=require('ui.kit.notice').new()
function M.say(text,en) M.notice.say(text,en) end
local T=require('ui.text')
M.kit=require('host.kit').new({log=log,uidev=function() return M.uidev and M.uidev() end})
function M.words() return T.pick(M.kit.language(),nil) end
function M.tell(build) M.say(build(M.words()),build(T.en)) end
M.pause_tab=require('host.pause_master').new({log=log})
-- SBO's parts the closet reads but Stellar Closet has not: none holds EVE's body or rig.
M.menu,M.settings=nil,nil
M.riding=NOOP
M.doro,M.gun,M.emote,M.wear={active=NOOP},{out=NOOP},{active=NOOP},{worn=NOOP}
M.character_stage_body=NOOP -- No characters module: nil, so the closet dresses the studio's Mesh_Body.
M.off_modules={} -- SBO's loader's modules that failed at start, by name: only the closet here.
M.hud_shown,M.at_title=false,false -- Set by the 250 ms pass.
require('host.native')(M)
local Link=require('core.link')
-- The closet's kept files beside ours (core/link.lua's store). No sbo-status.txt here: status() reads nothing, so
-- closet/thumbs.lua checks cutscenes with the actor's level-sequence read only.
M.link=folder and {store=Link.new(folder).store,uidev=M.uidev,status=function() return nil end} or nil
local mods=require('host.standdown').mods_of(folder)
-- Our own coop-closet*.txt to their new names first, so the player's own files win over SBO's.
local Import=require('host.import')
if folder then
    local copied,why=Import.rename(folder,Link.files)
    if copied then
        log('rename: '..(#copied>0 and table.concat(copied,' ')..' copied from the coop- names' or 'nothing to copy')
            ..'; never again (closet-renamed.txt)')
    elseif not why:find('renamed before',1,true) then log('rename: '..why) end
end
if folder and mods then
    local copied,why=Import.run(folder,mods..'\\StellarBladeOnline',mods..'\\StellarCoop',Link.files)
    if copied then
        log('import: '..(#copied>0 and table.concat(copied,' ')..' copied from SBO' or 'nothing to copy')
            ..'; never again (closet-import.txt)')
    elseif not why:find('imported before',1,true) then log('import: '..why) end
end
local started,start_why=M.native_start()
log('native start: '..tostring(started or start_why))
-- The closet: its parts, then the Equipment page's controller. A failure leaves its exports as stubs.
local wiring=require('closet.wiring')
local handlers=M.guarded('closet',wiring.new,M)
if handlers then M.guarded('closet equip',wiring.build.equip,M,{THEME=require('host.kit').THEME})
else M.off_modules.closet='its start failed'; log('closet: off until the mod reloads (its start failed)') end
for _,x in ipairs(wiring.exports) do if M[x]==nil then M[x]=STUB end end
-- closet [words]: up to six words, on the game thread, logged as OK: or STOP: with the answer.
local USE=require('closet.commands').USE
function M.report(ok,message) log((ok and 'OK: ' or 'STOP: ')..tostring(message)) end
function M.run(a,b,c,d,e,f,g)
    if g~=nil or not handlers then M.report(false,USE); return false,USE end
    -- An error's stack traceback is logged before its STOP line: UE4SS's own errors carry no line of their own.
    local ran,ok,message=xpcall(handlers.closet,function(x) return {x,debug.traceback(tostring(x),2)} end,a,b,c,d,e,f)
    if not ran then
        log(ok[2])
        ok,message=false,ok[1]
    end
    M.report(ok,message)
    return ok,message
end
RegisterConsoleCommandHandler('closet',function(_,p)
    local a,b,c,d,e,f,g=p[1],p[2],p[3],p[4],p[5],p[6],p[7]
    ExecuteInGameThread(function() M.run(a,b,c,d,e,f,g) end)
    return true
end)
require('host.input')(M)
-- Each frame: the closet's restore, the native tick, the closet's tick, the notices, the pad's events. Each 250 ms:
-- whether a world is loaded (our HUD may show) or the title screen, then in a world the pause menu's hook and one UI
-- sound looked up. Shortcut: SBO's photo-mode read is not here, so SB's photo mode counts as the world.
local Where,U=require('core.where'),require('core.unreal')
local pass_at,packs_said=0,false
local function hook() return M.pause_tab.try_hook(U.controller()) end
LoopInGameThreadWithDelay(1,function()
    M.guarded('closet',M.closet.restore)
    if M.native_tick and M.native_tick() and not packs_said then
        packs_said=true
        log('native: the pack list is written')
    end
    M.guarded('closet',M.closet.tick)
    M.guarded('notice',M.notice.tick)
    if M.native_pad then -- At most 8 pad events a frame, the native part's whole ring.
        for _=1,8 do
            local what=M.PAD[M.pad()]
            if not what then break end
            M.guarded('pad',M.pad_event,what)
        end
    end
    local now=os.clock()
    if now>=pass_at then
        pass_at=now+0.25
        local world,title=M.guarded('where',Where.world)
        M.hud_shown,M.at_title=world==true,title==true
        if M.hud_shown then
            M.guarded('pause menu',hook)
            M.guarded('kit',M.kit.slow)
        end
    end
end)
log('Loaded. Console: '..USE)
return M
end
return Host
