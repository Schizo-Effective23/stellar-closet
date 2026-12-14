-- Stellar Closet's adapted copy of Stellar Blade Online's mod/StellarCoop/Scripts/ui/kit/kit.lua:46-56, 62, 93-110, 124-126, 914-922, 992-1003, 1025-1041 (MotherSphere, SBO License 1.0 or later).
-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
-- The parts of SBO's UI kit the closet calls (M.kit): paused, language, pointer and sound; azerty for the host's keys.
-- Also the theme the Equipment page's controller takes. Stellar Closet has no kit root of its own, so: pointer() reads
-- the mouse with the player controller (SBO's kit needs its root up), sound() plays with the player controller as world
-- context (SBO's uses its root). ready, off, holding, refocus and screen answer fixed values (no root, never up: closet
-- probe then answers that the UI is not up).
local U=require('core.unreal')
local Kit={}
local function linear(byte) local c=byte/255; return c<=0.04045 and c/12.92 or ((c+0.055)/1.055)^2.4 end
-- A colour as Slate shows it ('ADD1C4') to the linear one the engine takes.
local function hex(h,a)
    return {R=linear(tonumber(h:sub(1,2),16)),G=linear(tonumber(h:sub(3,4),16)),B=linear(tonumber(h:sub(5,6),16)),
        A=a or 1}
end
Kit.THEME={text=hex('ECECEC'),grey=hex('B5B5B5'),dim=hex('6E6E6E'),teal=hex('ADD1C4'),beta=hex('CCE9F4'),
    burst=hex('DD8874'),warn=hex('DC8834'),error=hex('D85045'),white=hex('FFFFFF'),panel=hex('0A0E12',0.78),
    rail=hex('DEDBDE',0.25),focus=hex('CCE9F4',0.12),empty=hex('6E6E6E',0.5),clear=hex('000000',0),
    shade=hex('000000',0.55)}
local function path(p) return p..'.'..p:match('[^/]+$') end
local SOUND='/Game/Sound/UI/'
-- The UI sounds the closet's pages play, with their volume, as SBO's Ui.ASSETS has them.
Kit.SOUNDS={confirm={path(SOUND..'MainMenu/UI_Setting_Confirm_Cue'),1},change={path(SOUND..'MainMenu/UI_Setting_Select_Cue'),1},
    refuse={path(SOUND..'ui_beep'),1},back={path(SOUND..'ui_button_cancel'),1},tab={path(SOUND..'MainMenu/UI_Tab_2_Cue'),1},
    wheel_move={path(SOUND..'ui_move'),1}}
local STATICS='/Script/Engine.Default__GameplayStatics'
local LANGUAGE='/Script/Engine.Default__KismetInternationalizationLibrary'
local LAYOUT='/Script/UMG.Default__WidgetLayoutLibrary'

-- o: {log=, uidev=function returning SB's input device byte or nil (M.uidev)}. slow() (the host's 250 ms pass) looks
-- one sound up a call until all are tried: a path not in memory costs StaticFindObject 4 to 35 ms, so never in a frame
-- of its own.
function Kit.new(o)
    local log=o.log or function() end
    local self={}
    local cache={} -- sound name to {o=, full=}, or false when it is not in this build.
    local quiet,mouse_said=false,false
    function self.ready() return false end
    function self.off() return true end
    function self.holding() return false end
    function self.refocus() end
    function self.screen() return nil end
    -- Whether the game is paused (its own menu, a cutscene) or shows the mouse cursor (one of its screens that does
    -- not pause). false when unread.
    function self.paused()
        local ok,paused=pcall(function()
            local pc=U.controller()
            return pc and (U.find(STATICS):IsGamePaused(pc) or pc.bShowMouseCursor)
        end)
        return ok and paused==true
    end
    -- SBO's menu held while the world runs on (its no_pause in a Coop session): never here, SB's menus always pause.
    function self.menu_held() return false end
    -- The game's text culture ('fr-FR'...; ui/text.lua picks the words), or the last one read, or nil.
    local culture_seen
    function self.language()
        local ok,culture=pcall(function() return U.text(U.find(LANGUAGE):GetCurrentLanguage()) end)
        if ok and culture then culture_seen=culture end
        return culture_seen
    end
    -- AZERTY or not (host/input.lua's Z or W): SB's last keyboard answer (its device byte reads 1 for a QWERTY
    -- keyboard, 2 for an AZERTY one), else the game's language (French players type on AZERTY keyboards).
    local keyboard=nil
    function self.azerty()
        local d=o.uidev and o.uidev()
        if d==1 or d==2 then keyboard=d==2 end
        if keyboard~=nil then return keyboard end
        return (self.language() or ''):lower():find('^fr')~=nil
    end
    -- The mouse in the viewport's layout units (GetMousePositionOnViewport), x and y, or nil; a refused read is said
    -- once.
    function self.pointer()
        local ok,p=pcall(function()
            local pc=assert(U.controller(),'no player controller')
            return U.value_of(U.find(LAYOUT):GetMousePositionOnViewport(pc))
        end)
        if ok and p and tonumber(p.X) and tonumber(p.Y) then return p.X,p.Y end
        if not mouse_said then mouse_said=true; log('kit: the mouse read refused: '..tostring(ok and 'no position' or p)) end
    end
    -- One sound looked up: true when one was tried.
    function self.slow()
        for name,s in pairs(Kit.SOUNDS) do
            if cache[name]==nil then
                local x=U.valid(StaticFindObject(s[1]))
                if not x then pcall(LoadAsset,s[1]); x=U.valid(StaticFindObject(s[1])) end
                cache[name]=x and {o=x,full=U.text(x:GetFullName())} or false
                return true
            end
        end
        return false
    end
    -- One of the closet's UI sounds, once slow() found it; a refused play turns the sounds off until the mod reloads.
    function self.sound(name)
        local e=not quiet and Kit.SOUNDS[name] and cache[name]
        if not e then return end
        local ok,why=pcall(function()
            local s=U.valid(e.o)
            if not (s and U.text(s:GetFullName())==e.full) then cache[name]=nil; return end -- Freed: slow finds it.
            local pc=U.controller()
            if pc then U.find(STATICS):PlaySound2D(pc,s,Kit.SOUNDS[name][2],1,0,nil,nil,true) end
        end)
        if not ok then quiet=true; log('kit: UI sounds off until the mod reloads: '..tostring(why)) end
    end
    return self
end
return Kit
