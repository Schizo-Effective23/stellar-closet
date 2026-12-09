-- Copyright (C) 2026 the Stellar Closet contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE; NOTICE adds a permission.
-- Two one-time copies at start, each only into a name of ours that surely has no file, so nothing is ever overwritten:
-- I.rename: SBO renamed the closet's kept files from coop-closet*.txt to sbo-closet*.txt (its ff8ca7e5b), and the
--   synced closet reads the new names. Our own old files are copied to them; closet-renamed.txt then lists what was
--   copied, so a file the player deletes later never comes back. The old files stay.
-- I.run: the closet's kept files (looks, colours, shapes, options, presets, the studio, the comrades) are copied from
--   Stellar Blade Online's folder into ours: Mods/StellarBladeOnline with the new names, else the older
--   Mods/StellarCoop with the old ones. closet-import.txt then lists what was copied, so the import never runs again.
--   SBO's files are only read. closet-index.txt and closet-thumbs/ are not copied: the closet makes them again.
local I={}
I.FILE='closet-import.txt'
I.RENAMED='closet-renamed.txt'
-- Every sbo-closet*.txt the closet code names (tests/lua/host/import_test.lua checks the list against closet/**).
I.NAMES={'sbo-closet.txt','sbo-closet-colour.txt','sbo-closet-shape.txt','sbo-closet-options.txt',
    'sbo-closet-presets.txt','sbo-closet-presets-v1.txt','sbo-closet-studio.txt','sbo-closet-thumbs.txt',
    'sbo-closet-own-hair.txt','sbo-closet-weapon.txt','sbo-closet-restoring.txt','sbo-closet-selftest.txt',
    'sbo-closet-lily.txt','sbo-closet-lily-colour.txt',
    'sbo-closet-adam.txt','sbo-closet-adam-colour.txt','sbo-closet-adam-world.txt',
    'sbo-closet-drone.txt','sbo-closet-drone-colour.txt','sbo-closet-drone-world.txt'}
-- A name's form before SBO's rename.
function I.old(name) return 'coop-'..name:sub(5) end

-- Copies each name absent from ours, from the first source that has it; source(name) -> its path, or nil.
-- Answers the names copied and the names that failed.
local function copy(ours,fs,source)
    local copied,failed={},{}
    for _,name in ipairs(I.NAMES) do
        local mine,_,code=fs.read(ours..'\\'..name)
        -- Only a file that is surely absent here: a refused read (a lock) never gets its file overwritten.
        if mine==nil and code==2 then
            for _,from in ipairs(source(name)) do
                local text=fs.read(from)
                if text then
                    if fs.write(ours..'\\'..name,text) then copied[#copied+1]=name else failed[#failed+1]=name end
                    break
                end
            end
        end
    end
    return copied,failed
end

-- Writes the record once every copy went well; a failed copy leaves it unwritten, so the next start tries again.
local function done(ours,fs,record,copied,failed)
    if failed[1] then return nil,'not copied: '..table.concat(failed,' ') end
    if not fs.write(ours..'\\'..record,table.concat(copied,'\n')..'\n') then return nil,record..' not written' end
    return copied
end

-- ours: our mod folder. fs: {read=(path) -> text, or nil, message, errno (2: no file); write=(path, text) -> true},
-- as core/link.lua's Link.files. Answers the new names copied (a list), or nil and why.
function I.rename(ours,fs)
    if fs.read(ours..'\\'..I.RENAMED) then return nil,I.RENAMED..' is there: renamed before' end
    return done(ours,fs,I.RENAMED,copy(ours,fs,function(name) return {ours..'\\'..I.old(name)} end))
end

-- ours, sbo, sbo_old: our folder, SBO's folder and SBO's folder before its rename. Answers as I.rename.
function I.run(ours,sbo,sbo_old,fs)
    if fs.read(ours..'\\'..I.FILE) then return nil,I.FILE..' is there: imported before' end
    return done(ours,fs,I.FILE,copy(ours,fs,function(name)
        return {sbo..'\\'..name,sbo_old..'\\'..I.old(name)}
    end))
end
return I
