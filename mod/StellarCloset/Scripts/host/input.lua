-- Stellar Closet's adapted copy of Stellar Blade Online's mod/StellarCoop/Scripts/main/keys.lua:101-264 and main/input.lua:129-130, 156-157 (MotherSphere, SBO License 1.0 or later).
-- Copyright (C) 2026 MotherSphere and the Stellar Blade Online contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE and at github.com/MotherSphere/stellar-blade-coop; NOTICE adds a permission.
-- The keys, the mouse buttons and the pad for the pause menu's Equipment page (closet/equip/page.lua,
-- M.closet_equip), SBO's binds with every branch for SBO's other screens cut. While the page shows
-- (M.closet_equip.shown, read off the game thread), on the game thread: the arrows as up, down, left and right, Space
-- and Enter as select (enter while its search box types), G as fav, Esc as back, F as refresh in the Hair Salon or on
-- a region page with a sort, Z (W on AZERTY) as sub_left, / or Shift+7 as search, a left or right click to its click. W, A, S, D
-- and Q never go to it otherwise (they may be SB's keys there). The studio camera's keys (J, L, I, K, U, O, C,
-- Backspace, V, Shift+U, Shift+O, P, Page Up, Page Down, N, X) go to it only while it shows. A key
-- callback runs on UE4SS's key thread: it only hands the press to the game thread. No key opens anything: players
-- open the pause menu and pick Equipment. The pad comes through the native part (M.pad_event, each frame).
return function(M)
local function bind(key,modifier,f)
    if modifier then RegisterKeyBind(Key[key],{ModifierKey[modifier]},f) else RegisterKeyBind(Key[key],f) end
end
-- Alt+Enter (the fullscreen toggle) first: if UE4SS also calls the plain bind for it, that press is dropped.
local alt_enter_at=-math.huge
bind('RETURN','ALT',function() ExecuteInGameThread(function() alt_enter_at=os.clock() end) end)
bind('RETURN',nil,function()
    ExecuteInGameThread(function()
        if os.clock()-alt_enter_at<0.2 then return end
        if M.closet_equip.shown() then -- Its search box's Enter while it types.
            M.closet_equip.key(M.closet_equip.typing and M.closet_equip.typing() and 'enter' or 'select')
        end
    end)
end)
-- The navigation keys the Equipment page takes, each with its word there. Its favourite is G, SB's own Favorite key;
-- F is SB's sort key on the Nano Suit list and stays SB's there. In the Hair Salon F is Colour & options (the same
-- UI_FaceButton_Top action as Y on a pad), on a region page with a sort its Default and Favorites sort. Z steps Mix and
-- Match's region back, wrapping (no key steps it on; a pad's LT and RT step both ways); on an AZERTY keyboard W, the
-- same place. Q and E are SB's own top tabs. kit.azerty() may read the game's language: asked on the game thread only.
for _,nav in ipairs({{'UP_ARROW','up'},{'DOWN_ARROW','down'},{'LEFT_ARROW','left'},{'RIGHT_ARROW','right'},
        {'SPACE','select'},{'G','fav'},{'Z','sub_left',false},{'W','sub_left',true}}) do
    bind(nav[1],nil,function()
        if not M.closet_equip.shown() then return end
        -- In the Hair Salon the arrows move SB's grid: the bind still runs (UE4SS cannot drop it), so the page walks
        -- the TileView itself (page.key left/right/up/down).
        ExecuteInGameThread(function()
            if nav[3]==nil or M.kit.azerty()==nav[3] then M.closet_equip.key(nav[2]) end
        end)
    end)
end
bind('F',nil,function()
    if M.closet_equip.shown() and (M.closet_equip.in_salon and M.closet_equip.in_salon()
        or M.closet_equip.sorting and M.closet_equip.sorting()) then
        ExecuteInGameThread(function() M.closet_equip.key('refresh') end)
    end
end)
-- The studio camera's keys (closet/equip/camera.lua): J and L turn, U and O zoom, I and K raise, C the camera mode,
-- Backspace resets; its lights: V the next preset, Shift+U and Shift+O the intensity down and up, Page Up and Page
-- Down the light higher and lower (the camera mode only); P the hovered custom outfit's preview picture; N Save preset
-- (the top Equipment screen only); X Mix and Match's Colour key. Shift+U and Shift+O are bound before the plain U and
-- O: a plain press within 0.2 s after one of them, if UE4SS also calls the plain bind for it, is the same press,
-- dropped.
local shifted={} -- U or O to when it was last pressed with Shift (os.clock).
for _,cam in ipairs({{'U','light_down','SHIFT'},{'O','light_up','SHIFT'},{'J','cam_left'},{'L','cam_right'},
        {'I','cam_up'},{'K','cam_down'},{'U','cam_in'},{'O','cam_out'},{'C','cam_mode'},{'BACKSPACE','cam_reset'},
        {'V','light_next'},{'P','picture'},{'PAGE_UP','light_raise'},{'PAGE_DOWN','light_lower'},
        {'N','preset_save'},{'X','colour'}}) do
    bind(cam[1],cam[3],function()
        if not M.closet_equip.shown() then return end
        ExecuteInGameThread(function()
            if cam[3] then shifted[cam[1]]=os.clock()
            elseif shifted[cam[1]] and os.clock()-shifted[cam[1]]<0.2 then return end
            -- Still shown on the game thread.
            if M.closet_equip.shown() then M.closet_equip.key(cam[2]) end
        end)
    end)
end
-- / on the Equipment page: the Nano Suit search (closet/equip/search.lua); typed into the box while it types. / is
-- VK_OEM_2 on US and UK QWERTY, Shift+7 on German, Swiss, Nordic, Spanish, Italian and Portuguese layouts.
local function search()
    if M.closet_equip.shown() then ExecuteInGameThread(function() M.closet_equip.key('search') end) end
end
if Key.OEM_TWO then bind('OEM_TWO',nil,search) end
bind('SEVEN','SHIFT',search)
bind('ESCAPE',nil,function()
    if M.closet_equip.shown() then ExecuteInGameThread(function() M.closet_equip.key('back') end) end
end)
bind('LEFT_MOUSE_BUTTON',nil,function()
    if M.closet_equip.shown() then ExecuteInGameThread(function() M.closet_equip.click('left') end) end
end)
bind('RIGHT_MOUSE_BUTTON',nil,function()
    if M.closet_equip.shown() then ExecuteInGameThread(function() M.closet_equip.click('right') end) end
end)
-- The native part's pad events by number (StellarCloset.dll's sbo_pad, as SBO's). pause_tab (SBO's Online tab) and
-- chat (SBO's LB + D-pad Left) have nothing here; every other word goes to the page's pad, as in SBO. What the page
-- does not take goes nowhere else: SBO's D-pad Left tap (closet) opens nothing here. SB's own input still gets every
-- press. sub_left and sub_right (LT and RT pulled) are Mix and Match's region's.
M.PAD={'up','down','left','right','select','back','menu','tab_left','tab_right','bike','refresh','pause_tab','wheel',
    'closet','chat','sub_left','sub_right'}
function M.pad_event(what)
    if what=='pause_tab' or what=='chat' then return end
    M.closet_equip.pad(what)
end
end
