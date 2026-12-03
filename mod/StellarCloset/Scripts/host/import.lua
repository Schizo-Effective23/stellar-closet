-- Copyright (C) 2026 the Stellar Closet contributors
-- SPDX-License-Identifier: LicenseRef-SBO-1.0-or-later
-- SBO License 1.0 or later, in LICENSE; NOTICE adds a permission.
-- The one-time import: at the first start, the closet's kept files (looks, colours, shapes, options, presets, the
-- studio, the comrades) are copied from Stellar Blade Online's folder (Mods/StellarCoop) into ours, each one only when
-- ours has none of that name. closet-import.txt then lists what was copied, so the import never runs again. SBO's
-- files are only read. closet-index.txt and closet-thumbs/ are not copied: the closet makes them again.
local I={}
I.FILE='closet-import.txt'
-- Every coop-closet*.txt the closet code names (tests/lua/host/import_test.lua checks the list against closet/**).
I.NAMES={'coop-closet.txt','coop-closet-colour.txt','coop-closet-shape.txt','coop-closet-options.txt',
    'coop-closet-presets.txt','coop-closet-presets-v1.txt','coop-closet-studio.txt','coop-closet-thumbs.txt',
    'coop-closet-lily.txt','coop-closet-lily-colour.txt',
    'coop-closet-adam.txt','coop-closet-adam-colour.txt','coop-closet-adam-world.txt',
    'coop-closet-drone.txt','coop-closet-drone-colour.txt','coop-closet-drone-world.txt'}
-- ours, sbo: the two mod folders. fs: {read=(path) -> text, or nil, message, errno (2: no file); write=(path, text)
-- -> true}, as core/link.lua's Link.files. Answers the names copied (a list), or nil and why.
function I.run(ours,sbo,fs)
    if fs.read(ours..'\\'..I.FILE) then return nil,I.FILE..' is there: imported before' end
    local copied,failed={},{}
    for _,name in ipairs(I.NAMES) do
        local mine,_,code=fs.read(ours..'\\'..name)
        -- Only a file that is surely absent here: a refused read (a lock) never gets its file overwritten.
        if mine==nil and code==2 then
            local text=fs.read(sbo..'\\'..name)
            if text then
                if fs.write(ours..'\\'..name,text) then copied[#copied+1]=name else failed[#failed+1]=name end
            end
        end
    end
    -- A failed copy leaves closet-import.txt unwritten: the next start tries the names still absent.
    if failed[1] then return nil,'not copied: '..table.concat(failed,' ') end
    if not fs.write(ours..'\\'..I.FILE,table.concat(copied,'\n')..'\n') then return nil,I.FILE..' not written' end
    return copied
end
return I
