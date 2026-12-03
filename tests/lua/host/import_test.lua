-- Copyright (C) 2026 the Stellar Closet contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE; NOTICE adds a permission.
-- The one-time import (host/import.lua) over a fake file system: only absent files are copied, once; SBO's files are
-- never written; an older-format presets file from released SBO is copied as is and the synced closet reads it.
local run=dofile('tests/lua/closet/run.lua')
package.loaded.UEHelpers={GetPlayer=function() return nil end} -- closet/dress.lua needs it to load
local I=require('host.import')

local OURS,SBO='C:\\G\\Mods\\StellarCloset','C:\\G\\Mods\\StellarCoop'
-- files: path to text. locked: paths whose read is refused (errno 13). writes: each path written, in order.
local function disk(files,locked)
    local d={files=files,writes={}}
    d.read=function(p)
        if locked and locked[p] then return nil,p..': Permission denied',13 end
        if files[p]==nil then return nil,p..': No such file or directory',2 end
        return files[p]
    end
    d.write=function(p,text)
        if d.full then return false end
        d.writes[#d.writes+1]=p; files[p]=text; return true
    end
    d.remove=function(p) files[p]=nil end
    d.rename=function(a,b) files[b],files[a]=files[a],nil; return true end
    return d
end

run('import',{
    copies_only_absent_files=function()
        local d=disk({[SBO..'\\coop-closet.txt']='sbo look',[SBO..'\\coop-closet-colour.txt']='sbo colour',
            [OURS..'\\coop-closet.txt']='my look',[SBO..'\\coop-settings.txt']='not the closet\'s'})
        same(I.run(OURS,SBO,d),{'coop-closet-colour.txt'})
        eq(d.files[OURS..'\\coop-closet.txt'],'my look','ours kept')
        eq(d.files[OURS..'\\coop-closet-colour.txt'],'sbo colour','copied as is')
        eq(d.files[OURS..'\\coop-settings.txt'],nil,'only coop-closet*.txt')
        eq(d.files[OURS..'\\closet-import.txt'],'coop-closet-colour.txt\n','the list written')
        for _,p in ipairs(d.writes) do ok(p:find(OURS,1,true)==1,'SBO never written: '..p) end
    end,
    runs_once=function()
        local d=disk({[SBO..'\\coop-closet.txt']='sbo look'})
        same(I.run(OURS,SBO,d),{'coop-closet.txt'})
        d.files[OURS..'\\coop-closet.txt']=nil -- The player deleted it since.
        local again,why=I.run(OURS,SBO,d)
        eq(again,nil,'no second import') ok(why:find('imported before',1,true),why)
        eq(d.files[OURS..'\\coop-closet.txt'],nil,'not copied again')
    end,
    no_sbo_files_still_marks_done=function()
        local d=disk({})
        same(I.run(OURS,SBO,d),{})
        eq(d.files[OURS..'\\closet-import.txt'],'\n')
    end,
    a_locked_file_of_ours_is_never_overwritten=function()
        local d=disk({[SBO..'\\coop-closet.txt']='sbo look',[OURS..'\\coop-closet.txt']='my look'},
            {[OURS..'\\coop-closet.txt']=true})
        same(I.run(OURS,SBO,d),{})
        eq(d.files[OURS..'\\coop-closet.txt'],'my look')
    end,
    a_failed_copy_tries_again_next_start=function()
        local d=disk({[SBO..'\\coop-closet.txt']='sbo look'})
        d.full=true
        local got,why=I.run(OURS,SBO,d)
        eq(got,nil) ok(why:find('coop-closet.txt',1,true),why)
        eq(d.files[OURS..'\\closet-import.txt'],nil,'not marked done')
        d.full=false
        same(I.run(OURS,SBO,d),{'coop-closet.txt'})
    end,
    -- Every coop-closet*.txt that closet/** names is in the list, and nothing else.
    names_match_the_closet_code=function()
        local found={}
        local list=io.popen('git ls-files mod/StellarCloset/Scripts/closet')
        for path in list:lines() do
            if path:match('%.lua$') then
                local f=assert(io.open(path,'rb'))
                for name in f:read('a'):gmatch('coop%-closet[%w%-]*%.txt') do found[name]=true end
                f:close()
            end
        end
        list:close()
        local want={}
        for name in pairs(found) do want[#want+1]=name end
        table.sort(want)
        local have={table.unpack(I.NAMES)}
        table.sort(have)
        ok(#want>10,'the closet code was read')
        same(have,want)
    end,
    -- Released SBO's older presets line ('<n> <fit> <variant>'), copied as is: the synced presets loader reads it
    -- through core/link.lua's store over our folder and converts it.
    an_older_presets_file_is_read_by_the_synced_closet=function()
        local Fits=require('closet.fits')
        local Presets=require('closet.presets')
        local old='fav s\t1 s 1\t1 name=Old'
        local d=disk({[SBO..'\\coop-closet-presets.txt']=old})
        same(I.run(OURS,SBO,d),{'coop-closet-presets.txt'})
        eq(d.files[OURS..'\\coop-closet-presets.txt'],old,'copied byte for byte')
        Fits.use({s={UniqueFitID='s',DisplayName='S',Slot='FullOutfit',File='~mods\\P\\p.dekcns.json',
            Variants={{Mesh='/Game/P/V1.V1',HiddenMats={},Materials={},Parameters={}}},PieceHints={},
            UserConfigs={MaterialToggles={},VectorControls={}}}})
        local link=require('core.link').new(OURS,d)
        local none={words=function() return '' end,take=function() return true end,variant=function() return 1 end,
            set_variant=function() return true end}
        local p=Presets.new({store=link.store(Presets.FILE),backup=link.store(Presets.BACKUP),options=none,
            colour=none,shape=none,log=function() end,
            dress={choices=function() return {} end,installed=function() return true end,wear=function() return true end,
                off=function() end}})
        local list=p.list()
        Fits.use(nil)
        eq(#list,1,'the older preset read') eq(list[1].name,'Old')
        eq(d.files[OURS..'\\coop-closet-presets-v1.txt'],old..'\n','backed up in our folder')
        eq(d.files[SBO..'\\coop-closet-presets.txt'],old,'SBO\'s file unchanged')
    end,
})
