--[[ HARUMAVAPE v4.5 ]]

local VERSION = "v4.5"
local FOLDER = "harumavape"
local MARK = "--HARUMAVAPE_CACHE_MARK"
local LOADER_URL = "https://raw.githubusercontent.com/kEn840525/HARUMAVAPE/main/loader.lua"
local MODULE_URL = "https://raw.githubusercontent.com/kEn840525/HARUMAVAPE/main/harumavape/modules/"

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local plr = Players.LocalPlayer

-- 재실행 정리
pcall(function()
    local parent = (gethui and gethui()) or game:GetService("CoreGui")
    for _, cont in ipairs({parent, plr:FindFirstChildOfClass("PlayerGui")}) do
        if cont then
            local old = cont:FindFirstChild("HARUMAVAPE")
            if old then old:Destroy() end
        end
    end
end)

local guiParent = game:GetService("CoreGui")
pcall(function()
    if gethui then guiParent = gethui() end
end)

-- ===== 헬퍼 =====
local function log(msg) warn("[HARUMAVAPE] " .. tostring(msg)) end

local function mk(class, props, parent)
    local inst = Instance.new(class)
    for k, v in pairs(props or {}) do inst[k] = v end
    if parent then inst.Parent = parent end
    return inst
end

local function addCorner(parent, radius)
    mk("UICorner", { CornerRadius = UDim.new(0, radius or 6) }, parent)
end

local function httpGet(url)
    local ok, res = pcall(function() return game:HttpGet(url) end)
    if ok and type(res) == "string" and #res > 0 then return res end
    return nil
end

-- 외부 시그널 연결 관리 (GUI 내부 연결은 파괴 시 자동 해제라 여기만 수동 관리)
local conns = {}
local function bind(signal, fn)
    local c = signal:Connect(fn)
    table.insert(conns, c)
    return c
end

-- ===== 파일 시스템 =====
local fsOK = false
local function ensureFolders()
    if not (isfolder and makefolder and isfile and writefile and readfile and listfiles and delfile) then
        return false
    end
    local ok = pcall(function()
        if not isfolder(FOLDER) then makefolder(FOLDER) end
        if not isfolder(FOLDER .. "/profiles") then makefolder(FOLDER .. "/profiles") end
        if not isfolder(FOLDER .. "/modules") then makefolder(FOLDER .. "/modules") end
    end)
    return ok
end
fsOK = ensureFolders()
if not fsOK then log("파일 시스템 사용 불가 - 저장 기능 비활성화") end

-- ===== 카테고리/모듈 =====
local CATEGORIES = {
    combat = { icon = "⚔", mods = {"AutoClicker","KillAura","AimAssist","SmartAim","GuaranteedShoot","Reach","Hitbox","LegitAntiHit","DamageBoost"} },
    blatant = { icon = "☠", mods = {"Nuker","FastPlace","ShopTierBypass","PhaseMine","FireballClutch","AutoClutch","CannonBreaker"} },
    render = { icon = "👁", mods = {"ESP","TargetHUD","KitRender","Minimap","BdScanner","MiningHighlight","CrosshairCustomizer","FontChanger","OutlineColor"} },
    bed = { icon = "🛏", mods = {"AutoPatch","AutoBedProtect","BridgeAssist"} },
    utility = { icon = "🔧", mods = {"BackTrackAlert","PearlAlert","AutoTool","AutoSeal","StaffDetector","PurchaseTracker","SafeFall","Clipper","StreamProof"} },
    performance = { icon = "⚡", mods = {"FPSBooster","AntiGhostHit","Panic","DebugPanel"} },
}
local catOrder = {"combat","blatant","render","bed","utility","performance"}

local VALID_MODULES, catOf, allModuleNames = {}, {}, {}
for _, cat in ipairs(catOrder) do
    for _, m in ipairs(CATEGORIES[cat].mods) do
        VALID_MODULES[m] = true
        catOf[m] = cat
        table.insert(allModuleNames, m)
    end
end

local moduleStates = {}

-- ===== 프로필/설정 저장 =====
local applyStatesCore -- 아래에서 정의 (순환 참조 방지용 선언)

local function sanitizeName(raw)
    local n = tostring(raw or ""):gsub("[%c/\\:%*%?\"<>|]", "")
    n = n:gsub("^%s+", ""):gsub("%s+$", ""):gsub("[%.%s]+$", "")
    if #n > 30 then n = n:sub(1, 30) end
    return n
end

local function getProfileNames()
    if not fsOK then return nil, "파일 시스템 사용 불가" end
    local ok, files = pcall(listfiles, FOLDER .. "/profiles")
    if not ok or type(files) ~= "table" then return nil, "목록 조회 실패" end
    local names = {}
    for _, f in ipairs(files) do
        local n = f:match("profiles[/\\](.+)%.json$")
        if n and n ~= "_autosave" then table.insert(names, n) end
    end
    table.sort(names)
    return names
end

local function autoSave()
    if not fsOK then return end
    pcall(function()
        writefile(FOLDER .. "/profiles/_autosave.json",
            HttpService:JSONEncode({ version = VERSION, modules = moduleStates }))
    end)
end

local function saveProfile(name)
    if not fsOK then return false, "파일 시스템 사용 불가" end
    local ok, err = pcall(function()
        writefile(FOLDER .. "/profiles/" .. name .. ".json",
            HttpService:JSONEncode({ version = VERSION, modules = moduleStates }))
    end)
    if not ok then return false, "저장 실패: " .. tostring(err) end
    return true
end

local function loadProfile(name)
    if not fsOK then return false, "파일 시스템 사용 불가" end
    local path = FOLDER .. "/profiles/" .. name .. ".json"
    if not isfile(path) then return false, "프로필이 없음" end
    local ok, content = pcall(readfile, path)
    if not ok then return false, "읽기 실패" end
    local ok2, data = pcall(function() return HttpService:JSONDecode(content) end)
    if not ok2 or type(data) ~= "table" then return false, "파싱 실패" end
    local mods = type(data.modules) == "table" and data.modules or data
    applyStatesCore(mods)
    autoSave()
    return true
end

local function deleteProfile(name)
    if not fsOK then return false, "파일 시스템 사용 불가" end
    local path = FOLDER .. "/profiles/" .. name .. ".json"
    if not isfile(path) then return false, "프로필이 없음" end
    local ok = pcall(delfile, path)
    if not ok then return false, "삭제 실패" end
    return true
end

-- ===== 🧠 스캐너 (공유 분석기 - 세상 분석은 여기 1곳에서만) =====
local Scanner = { state = {
    players = {},   -- 생존 플레이어 전체 (팀원 포함, dist 정렬)
    enemies = {},   -- 적만 (dist 정렬, [1]이 가장 가까운 적)
    nearest = nil,  -- 가장 가까운 적
    beds = {},      -- 침대 목록
    pickups = {},   -- 아이템 픽업 (추후 실데이터 연결)
    myPos = nil,
    tick = 0,
} }
local bedCache = {}

function Scanner.isTeammate(p)
    return p.Team ~= nil and plr.Team ~= nil and p.Team == plr.Team
end

local function getEntry(p)
    local char = p.Character
    if not char or not char.Parent then return nil end
    local hum = char:FindFirstChildOfClass("Humanoid")
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hum or not hrp or hum.Health <= 0 then return nil end
    return { player = p, char = char, hum = hum, hrp = hrp,
        pos = hrp.Position, health = hum.Health, maxHealth = hum.MaxHealth }
end

local function rebuildBedArray()
    local arr = {}
    for _, b in pairs(bedCache) do
        if b.model.Parent then table.insert(arr, b) end
    end
    Scanner.state.beds = arr
end

function Scanner.rescanBeds()
    local found = {}
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("Model") and d.Name:lower():find("bed") then
            found[d] = true
            if not bedCache[d] then
                local pos = Vector3.zero
                pcall(function() pos = d:GetPivot().Position end)
                bedCache[d] = { model = d, name = d.Name, pos = pos }
            end
        end
    end
    for m in pairs(bedCache) do
        if not found[m] then bedCache[m] = nil end
    end
    rebuildBedArray()
end

-- 침대 이벤트 기반 추가/제거 (매 프레임 폴링 대신)
bind(workspace.DescendantAdded, function(d)
    if d:IsA("Model") and d.Name:lower():find("bed") then
        if not bedCache[d] then
            local pos = Vector3.zero
            pcall(function() pos = d:GetPivot().Position end)
            bedCache[d] = { model = d, name = d.Name, pos = pos }
        end
        rebuildBedArray()
    end
end)
bind(workspace.DescendantRemoving, function(d)
    if bedCache[d] then
        bedCache[d] = nil
        rebuildBedArray() -- 죽은 침대가 배열에 남지 않게 즉시 갱신
    end
end)

function Scanner.update(dt)
    local s = Scanner.state
    s.tick += 1
    local myChar = plr.Character
    local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
    s.myPos = myRoot and myRoot.Position or workspace.CurrentCamera.CFrame.Position

    -- 플레이어/적: 매 프레임 (읽기는 공짜, 정렬은 틱당 1회 공유)
    local list = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= plr then
            local e = getEntry(p)
            if e then
                e.dist = (e.pos - s.myPos).Magnitude
                e.isTeammate = Scanner.isTeammate(p)
                table.insert(list, e)
            end
        end
    end
    table.sort(list, function(a, b) return a.dist < b.dist end)
    s.players = list
    local enemies = {}
    for _, e in ipairs(list) do
        if not e.isTeammate then table.insert(enemies, e) end
    end
    s.enemies = enemies
    s.nearest = enemies[1]

    -- 느린 틱(5초): 침대 재조정 (이벤트 누락 대비 안전망)
    s.slowAcc = (s.slowAcc or 0) + dt
    if s.slowAcc >= 5 then
        s.slowAcc = 0
        Scanner.rescanBeds()
    end
end

-- ===== ⏱ 중앙 틱 + 모듈 매니저 =====
-- 모듈이 하트비트 연결을 만들지 않는다. 틱 1개가 켜진 모듈의 onUpdate를 순서대로 호출.
-- scanCount = def(실체)까지 로드된 모듈 수. 0이면 스캐너 포함 전부 0비용.
local Tick = { modules = {}, order = {}, scanCount = 0 }

for _, name in ipairs(allModuleNames) do
    local m = { name = name, cat = catOf[name], enabled = false, queued = false,
        def = nil, cleanup = nil, conns = {}, objs = {}, ctx = nil }
    m.ctx = {
        track = function(_, sigOrConn, fn)
            local conn = sigOrConn
            if type(fn) == "function" then conn = sigOrConn:Connect(fn) end
            table.insert(m.conns, conn)
            return conn
        end,
        trackObj = function(_, obj) table.insert(m.objs, obj) return obj end,
        state = function() return Scanner.state end,
    }
    Tick.modules[name] = m
    table.insert(Tick.order, name)
end

-- 모듈 파일 로드 (디스크 캐시 → HttpGet)
local modCache, modFailReason = {}, {}
local function getModuleDef(cat, name)
    if modCache[name] ~= nil then
        return type(modCache[name]) == "table" and modCache[name] or nil, modFailReason[name]
    end
    local relPath = cat .. "/" .. name .. ".lua"
    local code = nil
    if fsOK then
        pcall(function()
            local p = FOLDER .. "/modules/" .. relPath
            if isfile(p) then
                local c = readfile(p)
                if type(c) == "string" and c:find(MARK, 1, true) then code = c end
            end
        end)
    end
    if not code then code = httpGet(MODULE_URL .. relPath) end
    if not code then
        modCache[name] = false
        modFailReason[name] = "다운로드/캐시 실패"
        return nil, modFailReason[name]
    end
    -- 일부 실행기는 404를 문자열로 반환함 → 내용 검증 (loader v1.2와 동일 방어)
    if #code < 30 or not code:find("onEnable", 1, true) then
        modCache[name] = false
        modFailReason[name] = "내용 비정상 (404 추정)"
        return nil, modFailReason[name]
    end
    if fsOK then
        pcall(function()
            local dir = FOLDER .. "/modules/" .. cat
            if not isfolder(dir) then makefolder(dir) end
            writefile(FOLDER .. "/modules/" .. relPath, MARK .. "\n" .. code)
        end)
    end
    local fn, err = loadstring(code, name)
    if not fn then
        modCache[name] = false
        modFailReason[name] = "컴파일 오류"
        log(name .. " 모듈 컴파일 오류: " .. tostring(err))
        return nil, modFailReason[name]
    end
    local ok, def = pcall(fn)
    if not ok or type(def) ~= "table" or type(def.onEnable) ~= "function" then
        modCache[name] = false
        modFailReason[name] = "형식 오류 (onEnable 필요)"
        if not ok then log(name .. " 모듈 실행 오류: " .. tostring(def)) end
        return nil, modFailReason[name]
    end
    modCache[name] = def
    return def
end

-- 로드 큐: 다운로드 필요한 모듈을 한 번에 하나씩 처리 (동시요청/프레임 블로킹 방지)
local loadQueue, queueRunning = {}, false
local function activateDef(m, def)
    m.def = def
    Tick.scanCount += 1
    local ok, res = pcall(def.onEnable, m.ctx, Scanner.state)
    if not ok then
        log(m.name .. " onEnable 오류: " .. tostring(res))
    elseif type(res) == "function" then
        m.cleanup = res -- 커스텀 뒷정리 함수 반환 지원
    end
end

local function processQueue()
    if queueRunning then return end
    queueRunning = true
    task.spawn(function()
        while #loadQueue > 0 do
            local m = table.remove(loadQueue, 1)
            m.queued = false
            if m.enabled and not m.def then
                local def = getModuleDef(m.cat, m.name)
                if def and m.enabled and not m.def then
                    activateDef(m, def) -- 대기 중 꺼졌으면 onEnable 스킵
                end
            end
            task.wait()
        end
        queueRunning = false
    end)
end

local function tryActivate(m)
    local cached = modCache[m.name]
    if type(cached) == "table" then
        activateDef(m, cached) -- 캐시된 모듈은 즉시 활성화
        return
    end
    if modCache[m.name] == false then
        log(m.name .. " 모듈 사용 불가 (" .. tostring(modFailReason[m.name] or "파일 없음") .. ") - 코어 전용 모드")
        return
    end
    if not m.queued then
        m.queued = true
        table.insert(loadQueue, m)
        processQueue()
    end
end

local function handleModulePower(name, state)
    local m = Tick.modules[name]
    if not m then return end
    if state then
        if m.enabled then return end
        m.enabled = true
        tryActivate(m)
    else
        if not m.enabled then return end
        if m.def and m.def.onDisable then pcall(m.def.onDisable, m.ctx, Scanner.state) end
        if m.cleanup then pcall(m.cleanup) end
        -- 정리 보증: 모듈이 까먹어도 매니저가 전부 해제/파괴
        for _, c in ipairs(m.conns) do pcall(function() c:Disconnect() end) end
        for _, o in ipairs(m.objs) do pcall(function() o:Destroy() end) end
        if m.def then Tick.scanCount = math.max(0, Tick.scanCount - 1) end
        m.conns, m.objs, m.cleanup, m.def = {}, {}, nil, nil
        m.enabled = false
    end
end

bind(RunService.Heartbeat, function(dt)
    -- 실체 있는 모듈이 0개면 스캔 0비용 (Idle 성능 보장)
    if Tick.scanCount <= 0 then return end
    Scanner.update(dt)
    for _, name in ipairs(Tick.order) do
        local m = Tick.modules[name]
        if m.enabled and m.def and m.def.onUpdate then
            local ok, err = pcall(m.def.onUpdate, dt, Scanner.state, m.ctx)
            if not ok then log(name .. " onUpdate 오류: " .. tostring(err)) end
        end
    end
end)

-- ===== 상태 적용 (UI + 전원 + 저장 통합) =====
local refreshRowsFn -- UI 행 갱신 (UI 섹션에서 할당)

local function applyModuleState(name, state, silent)
    if not VALID_MODULES[name] then return end
    if moduleStates[name] == state and not state then return end -- false 중복 방지
    moduleStates[name] = state
    if refreshRowsFn then refreshRowsFn(name) end
    pcall(handleModulePower, name, state)
    if not silent then
        autoSave()
        print(("[HARUMAVAPE] %s %s"):format(name, state and "활성화" or "비활성화"))
    end
end

applyStatesCore = function(tbl)
    for _, m in ipairs(allModuleNames) do
        local want = (type(tbl[m]) == "boolean") and tbl[m] or false
        applyModuleState(m, want, true)
    end
end

-- ===== GUI 뼈대 =====
local COLOR = {
    Background = Color3.fromRGB(13, 13, 15),
    Sidebar = Color3.fromRGB(9, 9, 11),
    Section = Color3.fromRGB(17, 17, 19),
    Hover = Color3.fromRGB(24, 24, 27),
    ModuleOn = Color3.fromRGB(236, 80, 154),
    Text = Color3.fromRGB(235, 235, 235),
    TextDim = Color3.fromRGB(110, 110, 115),
}

local gui = mk("ScreenGui", {
    Name = "HARUMAVAPE", ResetOnSpawn = false, IgnoreGuiInset = true,
    DisplayOrder = 999, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, guiParent)

local root = mk("Frame", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1 }, gui)
local rootScale = mk("UIScale", {}, root)

-- ===== 사이드바 =====
local mainExpanded = true
local mainFrame = mk("Frame", {
    Size = UDim2.new(0, 230, 0, 560), Position = UDim2.new(0, 15, 0.5, -280),
    BackgroundColor3 = COLOR.Sidebar, BorderSizePixel = 0,
}, root)
addCorner(mainFrame, 8)

-- 로고 (드래그 핸들 겸용)
local logoBox = mk("Frame", { Size = UDim2.new(0, 26, 0, 26), Position = UDim2.new(0, 12, 0, 9),
    BackgroundColor3 = COLOR.ModuleOn, BorderSizePixel = 0 }, mainFrame)
addCorner(logoBox, 6)
mk("Frame", { Size = UDim2.new(0, 16, 0, 16), Position = UDim2.new(0, 5, 0, 5),
    BackgroundColor3 = COLOR.Sidebar, BorderSizePixel = 0 }, logoBox)
mk("TextLabel", { Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "H",
    TextColor3 = COLOR.ModuleOn, Font = Enum.Font.GothamBold, TextSize = 12 }, logoBox)
mk("TextLabel", { Size = UDim2.new(0, 120, 0, 44), Position = UDim2.new(0, 44, 0, 0),
    BackgroundTransparency = 1, Text = "harumavape", TextXAlignment = Enum.TextXAlignment.Left,
    TextColor3 = COLOR.Text, Font = Enum.Font.GothamBold, TextSize = 14 }, mainFrame)

local collapseBtn = mk("TextButton", { Size = UDim2.new(0, 20, 0, 20), Position = UDim2.new(1, -26, 0, 12),
    BackgroundTransparency = 1, Text = "^", TextColor3 = COLOR.TextDim,
    Font = Enum.Font.GothamBold, TextSize = 14 }, mainFrame)

local logoHit = mk("TextButton", { Size = UDim2.new(1, -46, 0, 44), BackgroundTransparency = 1,
    Text = "", AutoButtonColor = false }, mainFrame)

-- 검색
local searchBox = mk("TextBox", { Size = UDim2.new(1, -16, 0, 26), Position = UDim2.new(0, 8, 0, 50),
    BackgroundColor3 = COLOR.Section, BorderSizePixel = 0, PlaceholderText = "search modules",
    Text = "", TextColor3 = COLOR.Text, PlaceholderColor3 = COLOR.TextDim,
    Font = Enum.Font.Gotham, TextSize = 12, ClearTextOnFocus = false }, mainFrame)
addCorner(searchBox, 6)
mk("TextLabel", { Size = UDim2.new(0, 16, 0, 16), Position = UDim2.new(1, -20, 0, 5),
    BackgroundColor3 = COLOR.Hover, Text = "/", TextColor3 = COLOR.TextDim,
    Font = Enum.Font.GothamBold, TextSize = 10 }, searchBox)

-- 카테고리 목록
local listFrame = mk("Frame", { Size = UDim2.new(1, -16, 1, -186), Position = UDim2.new(0, 8, 0, 86),
    BackgroundTransparency = 1 }, mainFrame)
mk("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, listFrame)

-- 설정 (하단)
local settingsFrame = mk("Frame", { Size = UDim2.new(1, -16, 0, 88), Position = UDim2.new(0, 8, 1, -96),
    BackgroundTransparency = 1 }, mainFrame)
mk("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, settingsFrame)

-- ===== 컬럼 (열린 카테고리들) =====
local columnsHolder = mk("Frame", { Size = UDim2.new(0, 0, 0, 0), Position = UDim2.new(0, 253, 0.5, -280),
    BackgroundTransparency = 1 }, root)
local colsLayout = mk("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, columnsHolder)
local colOrderCounter = 0

-- ===== 모듈 행 공용 =====
local moduleButtons = {} -- [name] = {cat=..., rows={...}}
for _, name in ipairs(allModuleNames) do moduleButtons[name] = { cat = catOf[name], rows = {} } end

local function applyRowVisual(row, state)
    row.BackgroundColor3 = state and COLOR.ModuleOn or COLOR.Section
    row.BackgroundTransparency = state and 0 or 1
    row.labelColor.TextColor3 = state and COLOR.Text or COLOR.TextDim
end

local function makeModuleRow(parent, name, order)
    local row = mk("TextButton", { Size = UDim2.new(1, -8, 0, 26), BackgroundTransparency = 1,
        Text = "", AutoButtonColor = false, LayoutOrder = order or 1 }, parent)
    addCorner(row, 6)
    mk("Frame", { Size = UDim2.new(0, 3, 0, 12), Position = UDim2.new(0, 5, 0.5, -6),
        BackgroundColor3 = COLOR.ModuleOn, BorderSizePixel = 0 }, row)
    local lbl = mk("TextLabel", { Size = UDim2.new(1, -40, 1, 0), Position = UDim2.new(0, 14, 0, 0),
        BackgroundTransparency = 1, Text = name:lower(), TextXAlignment = Enum.TextXAlignment.Left,
        Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = COLOR.TextDim }, row)
    row.labelColor = lbl
    local kebab = mk("TextButton", { Size = UDim2.new(0, 18, 0, 18), Position = UDim2.new(1, -22, 0.5, -9),
        BackgroundTransparency = 1, Text = "...", TextColor3 = COLOR.TextDim,
        Font = Enum.Font.GothamBold, TextSize = 10 }, row)
    row.Activated:Connect(function()
        applyModuleState(name, not moduleStates[name], false)
    end)
    kebab.Activated:Connect(function()
        print("[HARUMAVAPE] 설정 - 준비 중")
    end)
    applyRowVisual(row, moduleStates[name])
    table.insert(moduleButtons[name].rows, row)
    return row
end

refreshRowsFn = function(name)
    local entry = moduleButtons[name]
    if not entry then return end
    for _, row in ipairs(entry.rows) do applyRowVisual(row, moduleStates[name]) end
end

-- ===== 카테고리 컬럼 생성/닫기 =====
local openCols = {}
local chevOf = {} -- [cat] = 사이드바 화살표 (컬럼 × 닫기 시 동기화용)

local function closeColumn(cat)
    local col = openCols[cat]
    if col then col:Destroy() openCols[cat] = nil end
    local ch = chevOf[cat]
    if ch then ch.Text = "›" end
end

local function createColumn(cat)
    local info = CATEGORIES[cat]
    colOrderCounter += 1
    local col = mk("Frame", { Size = UDim2.new(0, 210, 0, 560), BackgroundColor3 = COLOR.Background,
        BorderSizePixel = 0, LayoutOrder = colOrderCounter }, columnsHolder)
    addCorner(col, 8)
    local header = mk("Frame", { Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1 }, col)
    mk("TextLabel", { Size = UDim2.new(0, 20, 1, 0), BackgroundTransparency = 1, Text = info.icon,
        Font = Enum.Font.Gotham, TextSize = 13, TextColor3 = COLOR.Text }, header)
    mk("TextLabel", { Size = UDim2.new(1, -90, 1, 0), Position = UDim2.new(0, 24, 0, 0),
        BackgroundTransparency = 1, Text = cat, TextXAlignment = Enum.TextXAlignment.Left,
        Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = COLOR.Text }, header)
    mk("TextLabel", { Size = UDim2.new(0, 24, 1, 0), Position = UDim2.new(1, -56, 0, 0),
        BackgroundTransparency = 1, Text = tostring(#info.mods), Font = Enum.Font.Gotham,
        TextSize = 11, TextColor3 = COLOR.TextDim }, header)
    local foldBtn = mk("TextButton", { Size = UDim2.new(0, 18, 0, 18), Position = UDim2.new(1, -50, 0.5, -9),
        BackgroundTransparency = 1, Text = "^", TextColor3 = COLOR.TextDim,
        Font = Enum.Font.GothamBold, TextSize = 12 }, header)
    local closeBtn = mk("TextButton", { Size = UDim2.new(0, 18, 0, 18), Position = UDim2.new(1, -26, 0.5, -9),
        BackgroundTransparency = 1, Text = "×", TextColor3 = COLOR.TextDim,
        Font = Enum.Font.GothamBold, TextSize = 14 }, header)
    local list = mk("ScrollingFrame", { Size = UDim2.new(1, -8, 1, -38), Position = UDim2.new(0, 4, 0, 34),
        BackgroundTransparency = 1, BorderSizePixel = 0, CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
        ScrollBarThickness = 2, ScrollBarImageColor3 = COLOR.Hover }, col)
    mk("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, list)
    for i, m in ipairs(info.mods) do makeModuleRow(list, m, i) end

    local collapsed = false
    foldBtn.Activated:Connect(function()
        collapsed = not collapsed
        col.Size = collapsed and UDim2.new(0, 210, 0, 36) or UDim2.new(0, 210, 0, 560)
        list.Visible = not collapsed
        foldBtn.Text = collapsed and "v" or "^"
    end)
    closeBtn.Activated:Connect(function()
        closeColumn(cat) -- 화살표 동기화 포함
    end)
    openCols[cat] = col
    return col
end

for i, cat in ipairs(catOrder) do
    local row = mk("TextButton", { Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1, Text = "",
        AutoButtonColor = false, LayoutOrder = i }, listFrame)
    addCorner(row, 6)
    local chev = mk("TextLabel", { Size = UDim2.new(0, 14, 1, 0), Position = UDim2.new(0, 6, 0, 0),
        BackgroundTransparency = 1, Text = "›", TextColor3 = COLOR.TextDim,
        Font = Enum.Font.GothamBold, TextSize = 12 }, row)
    chevOf[cat] = chev
    mk("TextLabel", { Size = UDim2.new(0, 20, 1, 0), Position = UDim2.new(0, 22, 0, 0),
        BackgroundTransparency = 1, Text = CATEGORIES[cat].icon, Font = Enum.Font.Gotham,
        TextSize = 12, TextColor3 = COLOR.Text }, row)
    mk("TextLabel", { Size = UDim2.new(1, -40, 1, 0), Position = UDim2.new(0, 44, 0, 0),
        BackgroundTransparency = 1, Text = cat, TextXAlignment = Enum.TextXAlignment.Left,
        Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = COLOR.Text }, row)
    row.Activated:Connect(function()
        if openCols[cat] then
            closeColumn(cat)
        else
            createColumn(cat)
            chev.Text = "▾"
        end
    end)
end

-- ===== 검색 컬럼 =====
local searchColumn = nil
local searchCount = nil
local searchRowOf = {} -- [name] = 검색 컬럼의 행 (카테고리 행과 절대 섞이지 않게 별도 관리)

local function ensureSearchColumn()
    if searchColumn then return end
    searchColumn = mk("Frame", { Size = UDim2.new(0, 210, 0, 560), BackgroundColor3 = COLOR.Background,
        BorderSizePixel = 0, LayoutOrder = 999, Visible = false }, columnsHolder)
    addCorner(searchColumn, 8)
    local header = mk("Frame", { Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1 }, searchColumn)
    mk("TextLabel", { Size = UDim2.new(1, -60, 1, 0), Position = UDim2.new(0, 10, 0, 0),
        BackgroundTransparency = 1, Text = "search", TextXAlignment = Enum.TextXAlignment.Left,
        Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = COLOR.Text }, header)
    searchCount = mk("TextLabel", { Size = UDim2.new(0, 24, 1, 0), Position = UDim2.new(1, -56, 0, 0),
        BackgroundTransparency = 1, Text = "0", Font = Enum.Font.Gotham, TextSize = 11,
        TextColor3 = COLOR.TextDim }, header)
    local closeBtn = mk("TextButton", { Size = UDim2.new(0, 18, 0, 18), Position = UDim2.new(1, -26, 0.5, -9),
        BackgroundTransparency = 1, Text = "×", TextColor3 = COLOR.TextDim,
        Font = Enum.Font.GothamBold, TextSize = 14 }, header)
    local list = mk("ScrollingFrame", { Size = UDim2.new(1, -8, 1, -38), Position = UDim2.new(0, 4, 0, 34),
        BackgroundTransparency = 1, BorderSizePixel = 0, CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
        ScrollBarThickness = 2 }, searchColumn)
    mk("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, list)
    for i, m in ipairs(allModuleNames) do
        local row = makeModuleRow(list, m, i)
        row.Visible = false
        searchRowOf[m] = row
    end
    closeBtn.Activated:Connect(function()
        searchColumn.Visible = false
        for _, c in pairs(openCols) do if typeof(c) == "Instance" then c.Visible = true end end
        searchBox.Text = ""
    end)
end

local function endSearch()
    if searchColumn then searchColumn.Visible = false end
    for _, c in pairs(openCols) do if typeof(c) == "Instance" then c.Visible = true end end
end

local function updateSearch()
    local q = searchBox.Text:lower()
    if q == "" then endSearch() return end
    ensureSearchColumn()
    searchColumn.Visible = true
    for _, c in pairs(openCols) do if typeof(c) == "Instance" then c.Visible = false end end
    local n = 0
    for _, name in ipairs(allModuleNames) do
        local srow = searchRowOf[name]
        if srow then
            local match = name:lower():find(q, 1, true) ~= nil
            srow.Visible = match
            if match then n += 1 end
        end
    end
    searchCount.Text = tostring(n)
end
searchBox:GetPropertyChangedSignal("Text"):Connect(updateSearch)

-- ===== 설정: connect / ui scale / native / profiles =====
local connectState = "connect"
local connectBtn = mk("TextButton", { Size = UDim2.new(1, 0, 0, 24), BackgroundColor3 = COLOR.Section,
    BorderSizePixel = 0, Text = "connect", TextColor3 = COLOR.Text,
    Font = Enum.Font.GothamMedium, TextSize = 12, LayoutOrder = 1 }, settingsFrame)
addCorner(connectBtn, 6)
connectBtn.Activated:Connect(function()
    if connectState == "checking" then return end
    if connectState == "disconnect" then
        connectState = "connect"; connectBtn.Text = "connect"
        return
    end
    connectState = "checking"; connectBtn.Text = "..."
    task.spawn(function()
        local res = httpGet(LOADER_URL)
        if res and res:find("HARUMAVAPE", 1, true) then
            connectState = "disconnect"; connectBtn.Text = "disconnect"
        else
            connectState = "connect"; connectBtn.Text = "connect"
            log("연결 확인 실패 - 레포/네트워크 확인")
        end
    end)
end)

-- ui scale 드롭다운
local scaleMode = "auto"
local currentScale = 1
local scaleRow = mk("Frame", { Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, LayoutOrder = 2 }, settingsFrame)
mk("TextLabel", { Size = UDim2.new(1, -70, 1, 0), BackgroundTransparency = 1, Text = "ui scale",
    TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.Gotham, TextSize = 12,
    TextColor3 = COLOR.TextDim }, scaleRow)
local scaleBtn = mk("TextButton", { Size = UDim2.new(0, 64, 0, 20), Position = UDim2.new(1, -64, 0, 0),
    BackgroundColor3 = COLOR.Section, BorderSizePixel = 0, Text = "auto",
    TextColor3 = COLOR.Text, Font = Enum.Font.Gotham, TextSize = 11 }, scaleRow)
addCorner(scaleBtn, 5)
local scaleOptionsFrame = mk("Frame", { Size = UDim2.new(0, 90, 0, 100), Position = UDim2.new(0, 134, 1, -210),
    BackgroundColor3 = COLOR.Section, BorderSizePixel = 0, Visible = false, ZIndex = 60 }, mainFrame)
addCorner(scaleOptionsFrame, 6)
mk("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, scaleOptionsFrame)
mk("UIPadding", { PaddingTop = UDim.new(0, 4) }, scaleOptionsFrame)

local function applyScale()
    local vp = workspace.CurrentCamera.ViewportSize
    if scaleMode == "auto" then
        currentScale = math.clamp(vp.Y / 900, 0.8, 1.2)
    else
        currentScale = scaleMode
    end
    currentScale = math.clamp(currentScale, 0.5, 2)
    rootScale.Scale = currentScale
    scaleBtn.Text = scaleMode == "auto" and "auto" or (tostring(scaleMode) .. "x")
end
applyScale()

for i, opt in ipairs({"auto", "0.8x", "1.0x", "1.2x"}) do
    local b = mk("TextButton", { Size = UDim2.new(1, -8, 0, 22), BackgroundColor3 = COLOR.Hover,
        BorderSizePixel = 0, Text = opt, TextColor3 = COLOR.Text,
        Font = Enum.Font.Gotham, TextSize = 11, ZIndex = 61, LayoutOrder = i }, scaleOptionsFrame)
    b.Activated:Connect(function()
        scaleMode = opt == "auto" and "auto" or tonumber(opt:gsub("x", ""))
        applyScale()
        scaleOptionsFrame.Visible = false
    end)
end
scaleBtn.Activated:Connect(function()
    scaleOptionsFrame.Visible = not scaleOptionsFrame.Visible
end)

-- 카메라 변경 감시 (auto 스케일 재적용)
local viewportConn = nil
local function watchViewport()
    if viewportConn then pcall(function() viewportConn:Disconnect() end) viewportConn = nil end
    local cam = workspace.CurrentCamera
    if cam then
        viewportConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
            if scaleMode == "auto" then applyScale() end
        end)
        table.insert(conns, viewportConn)
    end
end
watchViewport()
bind(workspace:GetPropertyChangedSignal("CurrentCamera"), function()
    watchViewport()
    if scaleMode == "auto" then applyScale() end
end)

-- native + 리바인드
local toggleKey = Enum.KeyCode.RightShift
local rebinding = false
local nativeRow = mk("Frame", { Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, LayoutOrder = 3 }, settingsFrame)
mk("TextLabel", { Size = UDim2.new(1, -70, 1, 0), BackgroundTransparency = 1, Text = "native",
    TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.Gotham, TextSize = 12,
    TextColor3 = COLOR.TextDim }, nativeRow)
local rshiftBadge = mk("TextButton", { Size = UDim2.new(0, 64, 0, 20), Position = UDim2.new(1, -64, 0, 0),
    BackgroundColor3 = COLOR.Section, BorderSizePixel = 0, Text = toggleKey.Name:lower(),
    TextColor3 = COLOR.Text, Font = Enum.Font.Gotham, TextSize = 11 }, nativeRow)
addCorner(rshiftBadge, 5)
rshiftBadge.Activated:Connect(function()
    rebinding = true
    rshiftBadge.Text = "press key"
end)

-- profiles 버튼
local profilesBtn = mk("TextButton", { Size = UDim2.new(1, 0, 0, 20), BackgroundColor3 = COLOR.Section,
    BorderSizePixel = 0, Text = "profiles", TextColor3 = COLOR.Text,
    Font = Enum.Font.GothamMedium, TextSize = 12, LayoutOrder = 4 }, settingsFrame)
addCorner(profilesBtn, 5)

-- ===== 프로필 창 =====
local profileOpen = false -- 유저가 직접 연/닫은 상태 (UI 토글이 덮어쓰지 않게)
local profileWindow = mk("Frame", { Size = UDim2.new(0, 240, 0, 222), Position = UDim2.new(0, 263, 0.5, -280),
    BackgroundColor3 = COLOR.Background, BorderSizePixel = 0, Visible = false }, root)
addCorner(profileWindow, 8)
local profHeader = mk("TextButton", { Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, Text = "",
    AutoButtonColor = false }, profileWindow)
mk("TextLabel", { Size = UDim2.new(1, -40, 1, 0), Position = UDim2.new(0, 10, 0, 0), BackgroundTransparency = 1,
    Text = "profiles", TextXAlignment = Enum.TextXAlignment.Left, Font = Enum.Font.GothamBold,
    TextSize = 12, TextColor3 = COLOR.Text }, profHeader)
local profClose = mk("TextButton", { Size = UDim2.new(0, 18, 0, 18), Position = UDim2.new(1, -24, 0.5, -9),
    BackgroundTransparency = 1, Text = "×", TextColor3 = COLOR.TextDim,
    Font = Enum.Font.GothamBold, TextSize = 14 }, profHeader)
local nameBox = mk("TextBox", { Size = UDim2.new(1, -68, 0, 24), Position = UDim2.new(0, 8, 0, 34),
    BackgroundColor3 = COLOR.Section, BorderSizePixel = 0, PlaceholderText = "profile name",
    Text = "", TextColor3 = COLOR.Text, PlaceholderColor3 = COLOR.TextDim,
    Font = Enum.Font.Gotham, TextSize = 12, ClearTextOnFocus = false }, profileWindow)
addCorner(nameBox, 5)
local saveBtn = mk("TextButton", { Size = UDim2.new(0, 52, 0, 24), Position = UDim2.new(1, -60, 0, 34),
    BackgroundColor3 = COLOR.ModuleOn, BorderSizePixel = 0, Text = "저장",
    TextColor3 = COLOR.Text, Font = Enum.Font.GothamBold, TextSize = 12 }, profileWindow)
addCorner(saveBtn, 5)
local profileList = mk("ScrollingFrame", { Size = UDim2.new(1, -16, 1, -110), Position = UDim2.new(0, 8, 0, 64),
    BackgroundTransparency = 1, BorderSizePixel = 0, CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y,
    ScrollBarThickness = 2 }, profileWindow)
mk("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, profileList)
local profileStatus = mk("TextLabel", { Size = UDim2.new(1, -16, 0, 18), Position = UDim2.new(0, 8, 1, -24),
    BackgroundTransparency = 1, Text = "", TextXAlignment = Enum.TextXAlignment.Left,
    Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = COLOR.TextDim, TextTruncate = Enum.TextTruncate.AtEnd }, profileWindow)

local pendingOverwrite = false
local function setStatus(msg, isErr)
    profileStatus.Text = msg
    profileStatus.TextColor3 = isErr and Color3.fromRGB(231, 76, 60) or COLOR.TextDim
end

local profileRowCounter = 0
local function refreshProfileList()
    for _, c in ipairs(profileList:GetChildren()) do
        if c:IsA("TextButton") then c:Destroy() end
    end
    local names, err = getProfileNames()
    profileRowCounter = 0
    if not names then
        setStatus("프로필 목록 조회 실패 (" .. tostring(err) .. ")", true)
        return
    end
    if #names == 0 then
        setStatus("저장된 프로필이 없습니다", false)
        return
    end
    setStatus(#names .. "개 프로필", false)
    for _, n in ipairs(names) do
        profileRowCounter += 1
        local row = mk("TextButton", { Size = UDim2.new(1, -8, 0, 22), BackgroundColor3 = COLOR.Section,
            BorderSizePixel = 0, Text = "", AutoButtonColor = false, LayoutOrder = profileRowCounter }, profileList)
        addCorner(row, 5)
        mk("TextLabel", { Size = UDim2.new(1, -60, 1, 0), Position = UDim2.new(0, 8, 0, 0),
            BackgroundTransparency = 1, Text = n, TextXAlignment = Enum.TextXAlignment.Left,
            Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = COLOR.Text, TextTruncate = Enum.TextTruncate.AtEnd }, row)
        local del = mk("TextButton", { Size = UDim2.new(0, 40, 0, 16), Position = UDim2.new(1, -44, 0.5, -8),
            BackgroundColor3 = COLOR.Hover, BorderSizePixel = 0, Text = "삭제",
            TextColor3 = COLOR.TextDim, Font = Enum.Font.Gotham, TextSize = 11 }, row)
        row.Activated:Connect(function()
            local ok, lerr = loadProfile(n)
            setStatus(ok and ("불러옴: " .. n) or tostring(lerr), not ok)
        end)
        del.Activated:Connect(function()
            local ok, derr = deleteProfile(n)
            setStatus(ok and ("삭제: " .. n) or tostring(derr), not ok)
            refreshProfileList()
        end)
    end
end

profilesBtn.Activated:Connect(function()
    pendingOverwrite = false
    profileOpen = not profileOpen
    profileWindow.Visible = profileOpen
    if profileOpen then refreshProfileList() end
end)
profClose.Activated:Connect(function()
    profileOpen = false
    profileWindow.Visible = false
end)
nameBox:GetPropertyChangedSignal("Text"):Connect(function() pendingOverwrite = false end)
saveBtn.Activated:Connect(function()
    local name = sanitizeName(nameBox.Text)
    if name == "" then setStatus("이름을 입력하세요", true) return end
    if not fsOK then setStatus("파일 시스템 사용 불가", true) return end
    local exists = isfile(FOLDER .. "/profiles/" .. name .. ".json")
    if exists and not pendingOverwrite then
        pendingOverwrite = true
        setStatus("같은 이름이 있음 - 한 번 더 누르면 덮어씀", true)
        return
    end
    local ok, err = saveProfile(name)
    if ok then
        pendingOverwrite = false
        setStatus("저장 완료: " .. name, false)
        refreshProfileList()
    else
        setStatus(tostring(err), true)
    end
end)

-- ===== 드래그 (AbsolutePosition 방식 + IgnoreGuiInset로 좌표계 완전 일치) =====
local dragActive, dragStart, dragStartAbs = false, nil, nil
local profDragActive, profDragStart, profDragStartAbs = false, nil, nil

local function logicalSize()
    local colsW = colsLayout.AbsoluteContentSize.X
    local anyCol = false
    for _, c in pairs(openCols) do if typeof(c) == "Instance" then anyCol = true end end
    local W = math.max(230, 238 + colsW, profileWindow.Visible and (248 + 240) or 0)
    local H = math.max((mainExpanded and 560 or 44), anyCol and 560 or 0, profileWindow.Visible and 222 or 0)
    return W, H
end

local function moveMain(inputPos)
    local s = currentScale
    local delta = Vector2.new(inputPos.X - dragStart.X, inputPos.Y - dragStart.Y)
    local newAbs = Vector2.new(dragStartAbs.X + delta.X, dragStartAbs.Y + delta.Y)
    local W, H = logicalSize()
    local vp = workspace.CurrentCamera.ViewportSize
    local newX = math.clamp(newAbs.X, 0, math.max(0, vp.X - W * s))
    local newY = math.clamp(newAbs.Y, 0, math.max(0, vp.Y - H * s))
    local mx, my = newX / s, newY / s
    mainFrame.Position = UDim2.new(0, mx, 0, my)
    columnsHolder.Position = UDim2.new(0, mx + 238, 0, my)
    profileWindow.Position = UDim2.new(0, mx + 248, 0, my)
end

local function moveProfile(inputPos)
    local s = currentScale
    local delta = Vector2.new(inputPos.X - profDragStart.X, inputPos.Y - profDragStart.Y)
    local newAbs = Vector2.new(profDragStartAbs.X + delta.X, profDragStartAbs.Y + delta.Y)
    local vp = workspace.CurrentCamera.ViewportSize
    local newX = math.clamp(newAbs.X, 0, math.max(0, vp.X - 240 * s))
    local newY = math.clamp(newAbs.Y, 0, math.max(0, vp.Y - 222 * s))
    profileWindow.Position = UDim2.new(0, newX / s, 0, newY / s)
end

logoHit.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragActive = true
        dragStart = Vector2.new(input.Position.X, input.Position.Y)
        dragStartAbs = Vector2.new(mainFrame.AbsolutePosition.X, mainFrame.AbsolutePosition.Y)
    end
end)
profHeader.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        profDragActive = true
        profDragStart = Vector2.new(input.Position.X, input.Position.Y)
        profDragStartAbs = Vector2.new(profileWindow.AbsolutePosition.X, profileWindow.AbsolutePosition.Y)
    end
end)

bind(UserInputService.InputChanged, function(input)
    if dragActive and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        moveMain(input.Position)
    elseif profDragActive and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        moveProfile(input.Position)
    end
end)
bind(UserInputService.InputEnded, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragActive = false
        profDragActive = false
    end
end)

-- 접기
collapseBtn.Activated:Connect(function()
    mainExpanded = not mainExpanded
    mainFrame.Size = mainExpanded and UDim2.new(0, 230, 0, 560) or UDim2.new(0, 230, 0, 44)
    searchBox.Visible = mainExpanded
    listFrame.Visible = mainExpanded
    settingsFrame.Visible = mainExpanded
    collapseBtn.Text = mainExpanded and "^" or "v"
end)

-- ===== 키 바인드 (UI 토글 + 리바인드) =====
local function toggleUI()
    local vis = not mainFrame.Visible
    mainFrame.Visible = vis
    columnsHolder.Visible = vis
    profileWindow.Visible = vis and profileOpen -- 유저가 닫아둔 프로필 창 강제 재오픈 방지
end

bind(UserInputService.InputBegan, function(input)
    if rebinding then
        -- 채팅/검색창 입력 중엔 무시 (Escape 취소는 gameProcessed=true라도 통과시켜야 함)
        if UserInputService:GetFocusedTextBox() then return end
        if input.KeyCode == Enum.KeyCode.Escape then
            rebinding = false
            rshiftBadge.Text = toggleKey.Name:lower()
        elseif input.KeyCode ~= Enum.KeyCode.Unknown then
            toggleKey = input.KeyCode
            rebinding = false
            rshiftBadge.Text = toggleKey.Name:lower()
        end
        return
    end
    if UserInputService:GetFocusedTextBox() then return end
    if input.KeyCode == toggleKey then toggleUI() end
end)

-- ===== 종료 정리 (정리 보증: 켜진 모듈 전부 off + 외부 연결 해제) =====
gui.Destroying:Connect(function()
    for _, name in ipairs(Tick.order) do
        local m = Tick.modules[name]
        if m.enabled then pcall(handleModulePower, name, false) end
    end
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
end)

-- ===== 시작: 자동 복구 =====
task.spawn(function()
    if not fsOK then return end
    pcall(function()
        local p = FOLDER .. "/profiles/_autosave.json"
        if isfile(p) then
            local data = HttpService:JSONDecode(readfile(p))
            local mods = type(data.modules) == "table" and data.modules or data
            applyStatesCore(mods)
        end
    end)
    print("[HARUMAVAPE] " .. VERSION .. " 로드 완료 - 모듈 " .. #allModuleNames .. "개 (스캐너/틱/모듈 큐 탑재)")
end)
