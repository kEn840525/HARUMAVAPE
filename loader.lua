--[[ HARUMAVAPE LOADER ]]

local REPO = "kEn840525/HARUMAVAPE"
local FOLDER = "harumavape"
local BRANCH = "main"
local MARK = "--HARUMAVAPE_CACHE_MARK"

local function downloadFile(path)
    local ok, content = pcall(function()
        return game:HttpGet("https://raw.githubusercontent.com/" .. REPO .. "/" .. BRANCH .. "/" .. path)
    end)
    if ok and content and #content > 0 then
        return content
    end
    return nil
end

pcall(function()
    if isfolder and isfolder(FOLDER) and listfiles then
        for _, f in ipairs(listfiles(FOLDER)) do
            pcall(function()
                if readfile(f):find(MARK, 1, true) then
                    delfile(f)
                end
            end)
        end
    end
end)

pcall(function()
    if makefolder and not isfolder(FOLDER) then
        makefolder(FOLDER)
    end
end)

local main = downloadFile(FOLDER .. "/main.lua")

if not main then
    warn("[HARUMAVAPE] main.lua 다운로드 실패! 레포가 Public인지, 브랜치가 main인지 확인하세요")
    return
end

pcall(function()
    writefile(FOLDER .. "/main.lua", MARK .. "\n" .. main)
end)

loadstring(MARK .. "\n" .. main, "main")()