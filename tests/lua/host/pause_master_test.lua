-- Copyright (C) 2026 the Stellar Closet contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE; NOTICE adds a permission.
-- The pause menu's Construct hook (host/pause_master.lua) over fake UE4SS globals: the hook goes on once the class is
-- in memory, once; master() answers the widget Construct gave while it lives under the same name.
local run=dofile('tests/lua/closet/run.lua')

local next_address=0x1000
local function obj(full)
    next_address=next_address+8
    local at=next_address
    return {alive=true,full=full,type=function() return 'UObject' end,IsValid=function(self) return self.alive end,
        GetFullName=function(self) return self.full end,GetAddress=function() return at end}
end
local P=require('host.pause_master')
local CLASS=P.MASTER..'_C'
local world
local function reset()
    world={objects={},hooks={},loads={}}
    function StaticFindObject(path) return world.objects[path] end
    function LoadAsset(path) world.loads[#world.loads+1]=path; world.objects[CLASS]=world.on_load end
    function RegisterHook(path,f) world.hooks[#world.hooks+1]={path=path,f=f} end
end

run('pause_master',{
    hooks_once_the_class_is_in_memory=function()
        reset()
        local p=P.new({})
        eq(p.try_hook(),false,'no class, not in this build') eq(#world.hooks,0)
        eq(#world.loads,1,'loaded once') eq(world.loads[1],P.MASTER)
        eq(p.try_hook(),false) eq(#world.loads,1,'not again')
        world.objects[CLASS]=obj('WidgetBlueprintGeneratedClass '..CLASS)
        eq(p.try_hook(),true)
        eq(p.try_hook(),true)
        eq(#world.hooks,1,'one hook')
        eq(world.hooks[1].path,P.MASTER..'_C:Construct')
    end,
    loads_the_class_when_absent=function()
        reset()
        world.on_load=obj('WidgetBlueprintGeneratedClass '..CLASS)
        local p=P.new({})
        eq(p.try_hook(),true) eq(#world.hooks,1)
    end,
    hooks_again_when_the_class_is_made_again=function()
        reset()
        world.objects[CLASS]=obj('WidgetBlueprintGeneratedClass '..CLASS)
        local p=P.new({})
        p.try_hook()
        world.objects[CLASS].alive=false
        eq(p.try_hook(),false,'freed') eq(#world.hooks,1)
        world.objects[CLASS]=obj('WidgetBlueprintGeneratedClass '..CLASS)
        eq(p.try_hook(),true) eq(#world.hooks,2,'the new class hooked')
    end,
    master_while_the_widget_lives=function()
        reset()
        world.objects[CLASS]=obj('WidgetBlueprintGeneratedClass '..CLASS)
        local p=P.new({})
        eq(p.master(),nil,'none before Construct')
        p.try_hook()
        local w=obj('WB_GameMenu_Master_C /Engine/Transient.GameEngine.WB_GameMenu_Master_C_1')
        world.hooks[1].f({get=function() return w end,type=function() return 'RemoteUnrealParam' end})
        eq(p.master(),w)
        w.full='WB_Other_C /Engine/Transient.WB_Other_C_9'
        eq(p.master(),nil,'another widget at that address')
        w.full='WB_GameMenu_Master_C /Engine/Transient.GameEngine.WB_GameMenu_Master_C_1'
        w.alive=false
        eq(p.master(),nil,'the widget died')
        local logged={}
        p=P.new({log=function(m) logged[#logged+1]=m end})
        p.try_hook()
        world.hooks[#world.hooks].f(nil)
        eq(p.master(),nil) ok(logged[#logged]:find('no pause menu',1,true),logged[#logged])
    end,
})
