-- Copyright (C) 2026 the Stellar Closet contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE; NOTICE adds a permission.
-- The host's kit (host/kit.lua) over fake UE4SS objects: the fixed stubs, paused, language, pointer and the UI sounds
-- (looked up one a slow call, played with the player controller as world context).
local run=dofile('tests/lua/closet/run.lua')

local next_address=0x1000
local function obj(full,fields)
    local o=fields or {}
    next_address=next_address+8
    local at=next_address
    o.alive=true
    o.type=function() return 'UObject' end
    o.IsValid=function(self) return self.alive end
    o.GetFullName=function() return full end
    o.GetAddress=function() return at end
    return o
end
local world={paused=false,culture='fr-FR',mouse={X=12,Y=34},plays={},objects={},loads={}}
local pc=obj('PlayerController /Game/PC',{bShowMouseCursor=false,IsA=function() return true end})
world.pc=pc
package.loaded.UEHelpers={GetPlayerController=function() return world.pc end}
world.objects['/Script/Engine.PlayerController']=obj('Class /Script/Engine.PlayerController')
world.objects['/Script/Engine.Default__GameplayStatics']=obj('GameplayStatics Default',{
    IsGamePaused=function(_,c) assert(c==pc) return world.paused end,
    PlaySound2D=function(_,ctx,s,volume,pitch,start,conc,owner,ui)
        if world.refuse then error('PlaySound2D refused') end
        world.plays[#world.plays+1]={ctx=ctx,s=s,volume=volume,ui=ui}
    end})
world.objects['/Script/Engine.Default__KismetInternationalizationLibrary']=obj('Lib',{
    GetCurrentLanguage=function() if world.culture==false then error('no culture') end return world.culture end})
world.objects['/Script/UMG.Default__WidgetLayoutLibrary']=obj('Layout',{
    GetMousePositionOnViewport=function(_,c) assert(c==pc) return world.mouse end})
function StaticFindObject(path) return world.objects[path] end
function LoadAsset(path) world.loads[#world.loads+1]=path end
local Kit=require('host.kit')
local function new() local logged={}; return Kit.new({log=function(m) logged[#logged+1]=m end}),logged end

run('kit',{
    -- SB's keyboard byte (1 QWERTY, 2 AZERTY) wins and stays when it reads 0; with none read, a French game is AZERTY.
    azerty=function()
        local dev
        local k=Kit.new({log=function() end,uidev=function() return dev end})
        world.culture='en-US'
        eq(k.azerty(),false,'no byte, English')
        world.culture='fr-FR'
        eq(k.azerty(),true,'no byte, French')
        dev=1 eq(k.azerty(),false,'QWERTY read')
        dev=2 eq(k.azerty(),true,'AZERTY read')
        dev=0 eq(k.azerty(),true,'the last keyboard kept')
    end,
    stubs=function()
        local k=new()
        eq(k.ready(),false) eq(k.off(),true) eq(k.holding(),false) eq(k.refocus(),nil) eq(k.screen(),nil)
        eq(k.menu_held(true),false)
    end,
    theme=function()
        eq(Kit.THEME.white.R,1) eq(Kit.THEME.clear.A,0) eq(Kit.THEME.panel.A,0.78)
        ok(math.abs(Kit.THEME.teal.R-0.42)<0.01,'linear, not sRGB: '..Kit.THEME.teal.R)
    end,
    paused=function()
        local k=new()
        world.paused=false; pc.bShowMouseCursor=false
        eq(k.paused(true),false)
        world.paused=true
        eq(k.paused(true),true,'the game paused')
        world.paused=false; pc.bShowMouseCursor=true
        eq(k.paused(true),true,'a game screen with the cursor')
        pc.bShowMouseCursor=false
        world.pc=nil
        eq(k.paused(true),false,'no controller')
        world.pc=pc
    end,
    language=function()
        local k=new()
        world.culture='de-DE'
        eq(k.language(),'de-DE')
        world.culture=false
        eq(k.language(),'de-DE','the last one read')
        world.culture='fr-FR'
    end,
    pointer=function()
        local k,logged=new()
        local x,y=k.pointer()
        eq(x,12) eq(y,34)
        world.pc=nil
        eq(k.pointer(),nil) eq(k.pointer(),nil)
        eq(#logged,1,'said once')
        world.pc=pc
    end,
    sounds=function()
        local k,logged=new()
        local cue=obj('SoundCue /Game/Sound/UI/MainMenu/UI_Setting_Confirm_Cue.UI_Setting_Confirm_Cue')
        world.objects[Kit.SOUNDS.confirm[1]]=cue
        k.sound('confirm')
        eq(#world.plays,0,'not looked up yet')
        local n=0
        while k.slow() do n=n+1 end
        eq(n,6,'one sound a slow call')
        eq(#world.loads,5,'each sound not in memory loaded once')
        k.sound('confirm')
        eq(#world.plays,1) eq(world.plays[1].ctx,pc,'the controller as world context') eq(world.plays[1].s,cue)
        eq(world.plays[1].volume,1) eq(world.plays[1].ui,true)
        k.sound('refuse') k.sound('nope')
        eq(#world.plays,1,'not in this build, or not a sound')
        cue.alive=false
        k.sound('confirm')
        eq(#world.plays,1,'freed')
        cue.alive=true
        eq(k.slow(),true,'looked up again')
        world.refuse=true
        k.sound('confirm')
        world.refuse=false
        k.sound('confirm')
        eq(#world.plays,1,'quiet after a refusal')
        ok(logged[#logged]:find('UI sounds off',1,true),logged[#logged])
    end,
})
