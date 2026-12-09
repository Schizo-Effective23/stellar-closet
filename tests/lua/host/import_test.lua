-- Copyright (C) 2026 the Stellar Closet contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE; NOTICE adds a permission.
-- The one-time copies (host/import.lua) over a fake file system: our own coop- files to the sbo- names, and the import
-- from SBO's folder (new names) or its old folder (old names). Only absent files are copied, once; SBO's files are
-- never written; an older-format presets file from released SBO is copied as is and the synced closet reads it.
local run=dofile('tests/lua/closet/run.lua')
package.loaded.UEHelpers={GetPlayer=function() return nil end} -- closet/dress.lua needs it to load
local I=require('host.import')

local OURS,NEW,SBO='C:\\G\\Mods\\StellarCloset','C:\\G\\Mods\\StellarBladeOnline',
    'C:\\G\\Mods\\StellarCoop'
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
            [OURS..'\\sbo-closet.txt']='my look',[SBO..'\\coop-settings.txt']='not the closet\'s'})
        same(I.run(OURS,NEW,SBO,d),{'sbo-closet-colour.txt'})
        eq(d.files[OURS..'\\sbo-closet.txt'],'my look','ours kept')
        eq(d.files[OURS..'\\sbo-closet-colour.txt'],'sbo colour','copied as is')
        eq(d.files[OURS..'\\sbo-settings.txt'],nil,'only the closet\'s files')
        eq(d.files[OURS..'\\closet-import.txt'],'sbo-closet-colour.txt\n','the list written')
        for _,p in ipairs(d.writes) do ok(p:find(OURS,1,true)==1,'SBO never written: '..p) end
    end,
    runs_once=function()
        local d=disk({[SBO..'\\coop-closet.txt']='sbo look'})
        same(I.run(OURS,NEW,SBO,d),{'sbo-closet.txt'})
        d.files[OURS..'\\sbo-closet.txt']=nil -- The player deleted it since.
        local again,why=I.run(OURS,NEW,SBO,d)
        eq(again,nil,'no second import') ok(why:find('imported before',1,true),why)
        eq(d.files[OURS..'\\sbo-closet.txt'],nil,'not copied again')
    end,
    no_sbo_files_still_marks_done=function()
        local d=disk({})
        same(I.run(OURS,NEW,SBO,d),{})
        eq(d.files[OURS..'\\closet-import.txt'],'\n')
    end,
    a_locked_file_of_ours_is_never_overwritten=function()
        local d=disk({[SBO..'\\coop-closet.txt']='sbo look',[OURS..'\\sbo-closet.txt']='my look'},
            {[OURS..'\\sbo-closet.txt']=true})
        same(I.run(OURS,NEW,SBO,d),{})
        eq(d.files[OURS..'\\sbo-closet.txt'],'my look')
    end,
    a_failed_copy_tries_again_next_start=function()
        local d=disk({[SBO..'\\coop-closet.txt']='sbo look'})
        d.full=true
        local got,why=I.run(OURS,NEW,SBO,d)
        eq(got,nil) ok(why:find('sbo-closet.txt',1,true),why)
        eq(d.files[OURS..'\\closet-import.txt'],nil,'not marked done')
        d.full=false
        same(I.run(OURS,NEW,SBO,d),{'sbo-closet.txt'})
    end,
    -- SBO's folder after its rename wins over the old one.
    the_renamed_sbo_folder_first=function()
        local d=disk({[NEW..'\\sbo-closet.txt']='new look',[SBO..'\\coop-closet.txt']='old look',
            [SBO..'\\coop-closet-shape.txt']='old shape'})
        same(I.run(OURS,NEW,SBO,d),{'sbo-closet.txt','sbo-closet-shape.txt'})
        eq(d.files[OURS..'\\sbo-closet.txt'],'new look')
        eq(d.files[OURS..'\\sbo-closet-shape.txt'],'old shape')
    end,
    -- A released Stellar Closet's own files: copied once to the new names, never over a new one, the old ones kept.
    rename_copies_our_old_names_once=function()
        local d=disk({[OURS..'\\coop-closet.txt']='my look',[OURS..'\\coop-closet-presets.txt']='my presets',
            [OURS..'\\sbo-closet-presets.txt']='newer presets',[OURS..'\\coop-settings.txt']='not the closet\'s'})
        same(I.rename(OURS,d),{'sbo-closet.txt'})
        eq(d.files[OURS..'\\sbo-closet.txt'],'my look')
        eq(d.files[OURS..'\\sbo-closet-presets.txt'],'newer presets','a new file never overwritten')
        eq(d.files[OURS..'\\coop-closet.txt'],'my look','the old file kept')
        eq(d.files[OURS..'\\sbo-settings.txt'],nil,'only the closet\'s files')
        eq(d.files[OURS..'\\closet-renamed.txt'],'sbo-closet.txt\n')
        d.files[OURS..'\\sbo-closet.txt']=nil -- The player deleted it since.
        local again,why=I.rename(OURS,d)
        eq(again,nil) ok(why:find('renamed before',1,true),why)
        eq(d.files[OURS..'\\sbo-closet.txt'],nil,'not copied again')
    end,
    a_failed_rename_tries_again_next_start=function()
        local d=disk({[OURS..'\\coop-closet.txt']='my look'})
        d.full=true
        eq(I.rename(OURS,d),nil)
        eq(d.files[OURS..'\\closet-renamed.txt'],nil,'not marked done')
        d.full=false
        same(I.rename(OURS,d),{'sbo-closet.txt'})
    end,
    -- Every sbo-closet*.txt that closet/** names is in the list. Nothing else is.
    names_match_the_closet_code=function()
        local found={}
        local list=io.popen('git ls-files mod/StellarCloset/Scripts/closet')
        for path in list:lines() do
            if path:match('%.lua$') then
                local f=assert(io.open(path,'rb'))
                for name in f:read('a'):gmatch('sbo%-closet[%w%-]*%.txt') do found[name]=true end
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
        same(I.run(OURS,NEW,SBO,d),{'sbo-closet-presets.txt'})
        eq(d.files[OURS..'\\sbo-closet-presets.txt'],old,'copied byte for byte')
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
        eq(d.files[OURS..'\\sbo-closet-presets-v1.txt'],old..'\n','backed up in our folder')
        eq(d.files[SBO..'\\coop-closet-presets.txt'],old,'SBO\'s file unchanged')
    end,
})
