--[[ HARUMAVAPE LOADER v1.2 ]]

local REPO = "kEn840525/HARUMAVAPE"
local FOLDER = "harumavape"
local BRANCH = "main"
local MARK = "--HARUMAVAPE_CACHE_MARK"
local URL = "https://raw.githubusercontent.com/" .. REPO .. "/" .. BRANCH .. "/"

local function log(msg)
    warn("[HARUMAVAPE] " .. tostring(msg))
end

-- 다운로드한 내용이 진짜 main.lua인지 검사
-- 일부 실행기는 404여도 에러 대신 "404: Not Found" 같은 문자열을 반환함
local function isValidMain(code)
    return type(code) == "string"
        and #code > 200
        and code:find("HARUMAVAPE", 1, true) ~= nil
end

local function httpGet(url)
    local ok, res = pcall(function()
        return game:HttpGet(url)
    end)
    if ok and type(res) == "string" and #res > 0 then
        return res
    end
    return nil
end

-- 캐시된 버전 미리 읽어두기 (다운로드 실패 시 폴백용)
local cachedMain = nil
pcall(function()
    if isfile and isfile(FOLDER .. "/main.lua") then
        local c = readfile(FOLDER .. "/main.lua")
        if type(c) == "string" and c:find(MARK, 1, true) then
            cachedMain = c
        end
    end
end)

local main = httpGet(URL .. FOLDER .. "/main.lua")

if main and not isValidMain(main) then
    log("다운로드 결과가 비정상함 (404 페이지 추정) - 캐시 폴백 시도")
    main = nil
end

if main then
    -- 다운로드 성공: 워터마크 붙은 오래된 잡파일만 청소 (main.lua는 아래에서 덮어씀)
    pcall(function()
        if listfiles and isfolder(FOLDER) then
            for _, f in ipairs(listfiles(FOLDER)) do
                pcall(function()
                    if not f:find("main%.lua$") and readfile(f):find(MARK, 1, true) then
                        delfile(f)
                    end
                end)
            end
        end
    end)
    -- 캐시 저장 (실패해도 이번 실행에는 지장 없음 - 알림만 남김)
    local ok, cacheErr = pcall(function()
        if makefolder and not isfolder(FOLDER) then
            makefolder(FOLDER)
        end
        writefile(FOLDER .. "/main.lua", MARK .. "\n" .. main)
    end)
    if not ok then
        log("캐시 저장 실패 (오프라인 폴백만 불가, 실행에는 영향 없음): " .. tostring(cacheErr))
    end
elseif cachedMain then
    log("다운로드 실패 - 캐시된 버전으로 실행")
    -- 마크 뒤부터 잘라냄 (gsub은 마크를 '패턴'으로 취급해서 '-' 매직문자 문제가 있음)
    local markPos = cachedMain:find(MARK, 1, true)
    main = cachedMain:sub(markPos + #MARK)
end

if not main then
    log("main.lua 로드 실패! 레포가 Public인지, 브랜치가 main인지 확인하세요")
    return
end

local code = MARK .. "\n" .. main

local fn, loadErr = loadstring(code, "main")
if not fn then
    log("main.lua 컴파일 오류: " .. tostring(loadErr))
    return
end

local ok, runErr = pcall(fn)
if not ok then
    log("실행 오류: " .. tostring(runErr))
end