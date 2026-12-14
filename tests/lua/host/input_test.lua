-- Copyright (C) 2026 the Stellar Closet contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE; NOTICE adds a permission.
-- The host's keys and pad (host/input.lua) over fake UE4SS binds: each key reaches the Equipment page only while it
-- shows, with its word; no key opens anything; the pad ring's words reach the page's pad.
local run=dofile('tests/lua/closet/run.lua')

local binds,queued
local function setup()
    binds,queued={},{}
    Key=setmetatable({},{__index=function(_,k) return k end})
    ModifierKey=setmetatable({},{__index=function(_,k) return k end})
    function RegisterKeyBind(key,a,b)
        local name=b and (a[1]..'+'..key) or key
        assert(binds[name]==nil,name..' bound twice')
        binds[name]=b or a
    end
    function ExecuteInGameThread(f) queued[#queued+1]=f end
    local page={shown=false,keys={},clicks={},pads={}}
    local M={kit={azerty=function() return page.azerty==true end},
        closet_equip={shown=function() return page.shown end,key=function(w) page.keys[#page.keys+1]=w end,
        click=function(b) page.clicks[#page.clicks+1]=b end,pad=function(w) page.pads[#page.pads+1]=w; return true end,
        in_salon=function() return page.salon end,sorting=function() return page.sorting end,
        typing=function() return page.typing end}}
    dofile('mod/StellarCloset/Scripts/host/input.lua')(M)
    return M,page
end
local function press(name)
    binds[name]()
    local q=queued
    queued={}
    for _,f in ipairs(q) do f() end
end

run('input',{
    keys_reach_the_page_only_while_it_shows=function()
        local _,page=setup()
        local WORDS={UP_ARROW='up',DOWN_ARROW='down',LEFT_ARROW='left',RIGHT_ARROW='right',SPACE='select',G='fav',
            RETURN='select',ESCAPE='back',J='cam_left',L='cam_right',I='cam_up',K='cam_down',U='cam_in',O='cam_out',
            C='cam_mode',BACKSPACE='cam_reset',V='light_next',P='picture',PAGE_UP='light_raise',
            PAGE_DOWN='light_lower',N='preset_save',X='colour',OEM_TWO='search',['SHIFT+SEVEN']='search',Z='sub_left',
            ['SHIFT+U']='light_down',['SHIFT+O']='light_up'}
        for name in pairs(WORDS) do press(name) end
        eq(#page.keys,0,'page hidden: nothing')
        page.shown=true
        -- The Shift presses last: a plain U or O within 0.2 s after one is dropped (shift_drops_the_plain_press).
        local names={}
        for name in pairs(WORDS) do names[#names+1]=name end
        table.sort(names,function(a,b)
            local sa,sb=a:find('SHIFT',1,true)~=nil,b:find('SHIFT',1,true)~=nil
            if sa~=sb then return sb end
            return a<b
        end)
        for _,name in ipairs(names) do
            page.keys={}
            press(name)
            same(page.keys,{WORDS[name]},name)
        end
    end,
    shift_drops_the_plain_press=function()
        local _,page=setup()
        page.shown=true
        press('SHIFT+U') press('U')
        same(page.keys,{'light_down'},'the plain U of the same press dropped')
    end,
    alt_enter_drops_enter=function()
        local _,page=setup()
        page.shown=true
        press('ALT+RETURN') press('RETURN')
        same(page.keys,{},'the fullscreen toggle')
    end,
    f_is_refresh_in_the_salon_or_a_sorted_page=function()
        local _,page=setup()
        page.shown=true
        press('F')
        same(page.keys,{},'SB\'s sort on the Nano Suit list')
        page.salon=true press('F')
        page.salon,page.sorting=false,true press('F')
        same(page.keys,{'refresh','refresh'})
    end,
    move_keys_stay_the_games=function()
        local _,page=setup()
        for _,k in ipairs({'A','S','D','Q','E'}) do eq(binds[k],nil,k..' is not bound') end
        -- Z steps Mix and Match's region back; on AZERTY W does (Z is up there) and Z nothing.
        page.shown=true
        press('W') press('Z')
        same(page.keys,{'sub_left'},'QWERTY: Z only')
        page.keys,page.azerty={},true
        press('W') press('Z')
        same(page.keys,{'sub_left'},'AZERTY: W only')
        page.shown,page.keys=false,{}
        press('W') press('Z')
        same(page.keys,{},'page hidden')
    end,
    enter_is_the_search_boxs_while_it_types=function()
        local _,page=setup()
        page.shown,page.typing=true,true
        press('RETURN')
        same(page.keys,{'enter'})
    end,
    no_opening_shortcut=function()
        setup()
        for name in pairs(binds) do ok(not name:match('F%d+$'),'no F-key bound: '..name) end
    end,
    mouse=function()
        local _,page=setup()
        press('LEFT_MOUSE_BUTTON') press('RIGHT_MOUSE_BUTTON')
        same(page.clicks,{},'page hidden')
        page.shown=true
        press('LEFT_MOUSE_BUTTON') press('RIGHT_MOUSE_BUTTON')
        same(page.clicks,{'left','right'})
    end,
    pad_words_reach_the_page=function()
        local M,page=setup()
        for n=1,#M.PAD do M.pad_event(M.PAD[n]) end
        local want={}
        for _,w in ipairs(M.PAD) do if w~='pause_tab' and w~='chat' then want[#want+1]=w end end
        same(page.pads,want,'every word but pause_tab and chat')
        eq(M.PAD[5],'select') eq(M.PAD[12],'pause_tab') eq(M.PAD[15],'chat') eq(M.PAD[16],'sub_left')
        eq(M.PAD[17],'sub_right') eq(#M.PAD,17)
    end,
})
