-- HARUMAVAPE LOADER
local REPO = 'kEn840525/HARUMAVAPE'
local FOLDER = 'harumavape'
local BRANCH = 'main'

-- 익스큐터 함수 호환
local isfile = isfile or function(f)
	local ok, res = pcall(readfile, f)
	return ok and res ~= nil and res ~= ''
end

local delfile = delfile or function(f)
	writefile(f, '')
end

-- 폴더 세팅
for _, f in {FOLDER, FOLDER..'/modules', FOLDER..'/profiles'} do
	if not isfolder(f) then makefolder(f) end
end

-- 파일 다운로드 + 캐시
local function downloadFile(path)
	if not isfile(path) then
		local suc, res = pcall(function()
			return game:HttpGet('https://raw.githubusercontent.com/'..REPO..'/'..BRANCH..'/'..path, true)
		end)
		if not suc or res == '404: Not Found' then
			warn('[HARUMAVAPE] 다운로드 실패: '..path)
			return nil
		end
		if path:find('.lua') then
			res = '--HARUMAVAPE_CACHE_MARK\n'..res
		end
		writefile(path, res)
	end
	return readfile(path)
end

-- 메인 실행
local mainCode = downloadFile(FOLDER..'/main.lua')
if mainCode then
	local ok, err = pcall(function()
		loadstring(mainCode, 'main')()
	end)
	if not ok then
		warn('[HARUMAVAPE] main 로드 에러: '..tostring(err))
	end
end
