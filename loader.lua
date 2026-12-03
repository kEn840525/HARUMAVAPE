--[[ HARUMAVAPE loader v1.3
     실행 커맨드:
     loadstring(game:HttpGet('https://raw.githubusercontent.com/kEn840525/HARUMAVAPE/main/loader.lua'))()
     - main.lua 다운로드 → 컴파일 → 실행
     - 다운로드 실패 시 마지막 캐시로 폴백
     - v1.3: main.lua 경로를 repo 루트로 수정 (v1.2는 harumavape/ 경로를 봐서 404 났음)
]]

local REPO   = "kEn840525/HARUMAVAPE"
local BRANCH = "main"
local URL    = "https://raw.githubusercontent.com/" .. REPO .. "/" .. BRANCH .. "/"
local FOLDER = "harumavape"  -- 실행자 워크스페이스 캐시 폴더 (repo 구조와 무관)
local MARK   = "--HARUMAVAPE_MAIN_CACHE_MARK"

local function log(msg)
  warn("[HARUMAVAPE] " .. tostring(msg))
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

-- 404 문자열/"Not Found" 페이지 가드: 진짜 main.lua만 통과
local function isValidMain(code)
  return type(code) == "string"
    and #code > 200
    and code:find("HARUMAVAPE", 1, true) ~= nil
end

-- 파일시스템 감지 (루트 임시파일 테스트 — 폴더 유무 영향 없음, main.lua와 동일 방식)
local wf, rf, mkf
local fsOK = false
do
  local ok = pcall(function()
    writefile("harumavape_ld.tmp", "1")
    delfile("harumavape_ld.tmp")
  end)
  if ok then
    fsOK = true
    wf, rf, mkf = writefile, readfile, makefolder
    pcall(mkf, FOLDER)
  end
end

local CACHE = FOLDER .. "/main_cache.lua"
local code = nil

-- 1) GitHub 다운로드 시도
local raw = httpGet(URL .. "main.lua")
if isValidMain(raw) then
  code = raw
  if fsOK then
    local okS = pcall(wf, CACHE, MARK .. "\n" .. raw)
    if not okS then
      log("캐시 저장 실패 (무시하고 진행)")
    end
  end
else
  log("main.lua 다운로드 실패 - 캐시 확인 중")
end

-- 2) 실패 시 캐시 폴백
if not code and fsOK then
  local ok, c = pcall(rf, CACHE)
  if ok and type(c) == "string" and c:sub(1, #MARK) == MARK then
    local body = c:sub(#MARK + 2)
    if isValidMain(body) then
      code = body
      log("오프라인 폴백 - 마지막 캐시 버전으로 실행")
    end
  end
end

if not code then
  log("로드 실패 - main.lua를 못 받음. 커밋 후 5분 미만이면 기다렸다 재실행, 아니면 repo PUBLIC 확인")
  return
end

local chunk, cerr = loadstring(code)
if not chunk then
  log("컴파일 오류: " .. tostring(cerr))
  return
end

local okRun, rerr = pcall(chunk)
if not okRun then
  log("실행 오류: " .. tostring(rerr))
end
