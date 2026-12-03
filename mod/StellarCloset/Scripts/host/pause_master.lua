-- Stellar Closet's adapted copy of Stellar Blade Online's mod/StellarCoop/Scripts/ui/kit/pause_tab.lua:49, 55-61, 160-186, 290-293 (MotherSphere, SBO License 1.0 or later).
-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
-- The live pause menu (WB_GameMenu_Master) for the closet's pages (M.pause_tab.master): kept from the hook on its
-- Construct. Changed from SBO's pause_tab.lua: no Online tab and no keeper object. The hook goes on once the menu's
-- class is in memory (loaded once when it is not). It goes on again when the class in memory is another object (the
-- old one was freed with its hook).
local U=require('core.unreal')
local P={}
P.MASTER='/Game/Art/UI/Widget/GameMenu/WB_GameMenu_Master.WB_GameMenu_Master'
-- o: {log=}.
function P.new(o)
    local log=o.log or function() end
    local self={}
    local hooked_at -- The address of the class the hook went on.
    local loaded=false -- LoadAsset tried once this Lua load.
    local master,master_named
    local function on_construct(ctx)
        local ok,e=pcall(function()
            local m=assert(U.valid(ctx),'Construct gave no pause menu')
            master,master_named=m,U.text(m:GetFullName())
        end)
        if not ok then log('pause menu: '..tostring(e)) end
    end
    -- Called each 250 ms in a world (ctx: the player controller, for core/unreal.lua's soft class path): true while
    -- the hook is on the class in memory.
    function self.try_hook(ctx)
        local class=U.class_at(P.MASTER..'_C',ctx)
        if not class and not loaded then
            loaded=true
            pcall(LoadAsset,P.MASTER)
            class=U.class_at(P.MASTER..'_C',ctx)
        end
        if not class then return false end
        local at=U.address(class)
        if at==hooked_at then return true end
        RegisterHook(P.MASTER..'_C:Construct',on_construct)
        log('pause menu: hook on WB_GameMenu_Master_C:Construct'..(hooked_at and ' again (its class was made again)' or ''))
        hooked_at=at
        return true
    end
    -- The live pause menu kept since its Construct, or nil: the kept object, then its full name (another widget may
    -- sit at a freed one's address).
    function self.master()
        local w=U.valid(master)
        if w and U.text(w:GetFullName())==master_named then return w end
    end
    return self
end
return P
