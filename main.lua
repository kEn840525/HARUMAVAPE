--[[ HARUMAVAPE v4.3 ]]

local VERSION = "v4.3"

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")

local player = Players.LocalPlayer

-- 재실행 시 이전 GUI 제거 (외부 이벤트 연결은 Destroying에서 해제됨)
pcall(function()
    local old = game:GetService("CoreGui"):FindFirstChild("HARUMAVAPE")
    if old then old:Destroy() end
end)
pcall(function()
    local pg = player:FindFirstChild("PlayerGui")
    local old = pg and pg:FindFirstChild("HARUMAVAPE")
    if old then old:Destroy() end
end)

-- 외부 시그널 연결 관리 (GUI 내부 연결은 인스턴스 파괴 시 자동 해제)
local conns = {}
local function bind(signal, fn)
    local c = signal:Connect(fn)
    table.insert(conns, c)
    return c
end

local function addCorner(parent, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius)
    c.Parent = parent
    return c
end

local COLOR = {
    Background = Color3.fromRGB(13,13,15),
    Sidebar = Color3.fromRGB(9,9,11),
    Section = Color3.fromRGB(17,17,19),
    Hover = Color3.fromRGB(24,24,27),
    ModuleOn = Color3.fromRGB(236,80,154),
    Text = Color3.fromRGB(235,235,235),
    TextDim = Color3.fromRGB(110,110,115),
}

local states = {}
local moduleButtons = {}   -- [modName] = {row, ...}
local openCols = {}
local colData = {}         -- [catName] = {frame, rows, scroll}
local catFolded = {}
local catChevrons = {}
local catRows = {}
local searchColumn = nil
local searchCountLabel = nil
local searchRows = {}
local searchBuilt = false
local currentScale = 1
local scaleMode = "auto"
local cameraConn = nil
local fsOK = false

local CATEGORIES = {
    {name = "combat", icon = "⚔", modules = {"AutoClicker","KillAura","AimAssist","SmartAim","GuaranteedShoot","Reach","Hitbox","LegitAntiHit","DamageBoost"}},
    {name = "blatant", icon = "☠", modules = {"Nuker","FastPlace","ShopTierBypass","PhaseMine","FireballClutch","AutoClutch","CannonBreaker"}},
    {name = "render", icon = "👁", modules = {"ESP","TargetHUD","KitRender","Minimap","BdScanner","MiningHighlight","CrosshairCustomizer","FontChanger","OutlineColor"}},
    {name = "bed", icon = "🛏", modules = {"AutoPatch","AutoBedProtect","BridgeAssist"}},
    {name = "utility", icon = "🔧", modules = {"BackTrackAlert","PearlAlert","AutoTool","AutoSeal","StaffDetector","PurchaseTracker","SafeFall","Clipper","StreamProof"}},
    {name = "performance", icon = "⚡", modules = {"FPSBooster","AntiGhostHit","Panic","DebugPanel"}},
}

for i, cat in ipairs(CATEGORIES) do
    cat.order = i
end

local VALID_MODULES = {}
for _, cat in ipairs(CATEGORIES) do
    for _, m in ipairs(cat.modules) do
        VALID_MODULES[m] = true
    end
end

-- ================== 파일 함수 (검증 + 에러 반환) ==================

local function ensureFolders()
    fsOK = false
    local ok = pcall(function()
        if not isfolder("harumavape") then makefolder("harumavape") end
        if not isfolder("harumavape/profiles") then makefolder("harumavape/profiles") end
        fsOK = isfolder("harumavape") and isfolder("harumavape/profiles")
    end)
    return ok and fsOK
end

local function autoSave()
    if not fsOK then return false, "파일 시스템 사용 불가" end
    local ok, err = pcall(function()
        local data = {}
        for n, on in pairs(states) do
            if type(on) == "boolean" then
                data[n] = on
            end
        end
        writefile("harumavape/profiles/_autosave.json", HttpService:JSONEncode(data))
    end)
    if not ok then
        warn("[HARUMAVAPE] 자동저장 실패: " .. tostring(err))
    end
    return ok, err
end

local function autoLoad()
    pcall(function()
        if isfile("harumavape/profiles/_autosave.json") then
            local data = HttpService:JSONDecode(readfile("harumavape/profiles/_autosave.json"))
            if type(data) ~= "table" then return end
            for n, v in pairs(data) do
                if VALID_MODULES[n] and type(v) == "boolean" then
                    states[n] = v
                end
            end
        end
    end)
end

local function getProfileNames()
    local names = {}
    local ok = pcall(function()
        for _, f in ipairs(listfiles("harumavape/profiles")) do
            local n = f:match("profiles[/\\](.+)%.json$")
            if n and n ~= "_autosave" then
                table.insert(names, n)
            end
        end
    end)
    table.sort(names)
    return ok, names
end

local function sanitizeName(raw)
    if type(raw) ~= "string" then return nil end
    local n = raw:match("^%s*(.-)%s*$")
    n = n:gsub('[%c/\\:%*%?"<>|]', "")
    n = n:gsub("[%.%s]+$", "")
    if #n == 0 then return nil end
    if #n > 30 then n = n:sub(1, 30) end
    return n
end

local function saveProfile(name)
    if not fsOK then return false, "파일 시스템 사용 불가" end
    local ok, err = pcall(function()
        local data = {}
        for n, on in pairs(states) do
            if type(on) == "boolean" then
                data[n] = on
            end
        end
        writefile("harumavape/profiles/" .. name .. ".json", HttpService:JSONEncode(data))
    end)
    return ok, err
end

local function loadProfile(name)
    if not fsOK then return false, "파일 시스템 사용 불가" end
    local ok, err = pcall(function()
        local path = "harumavape/profiles/" .. name .. ".json"
        if not isfile(path) then
            error("파일 없음", 0)
        end
        local data = HttpService:JSONDecode(readfile(path))
        if type(data) ~= "table" then
            error("잘못된 데이터 형식", 0)
        end
        for k in pairs(states) do
            states[k] = false
        end
        for n, v in pairs(data) do
            if VALID_MODULES[n] and type(v) == "boolean" then
                states[n] = v
            end
        end
    end)
    return ok, err
end

local function deleteProfile(name)
    if not fsOK then return false, "파일 시스템 사용 불가" end
    local ok, err = pcall(function()
        local path = "harumavape/profiles/" .. name .. ".json"
        if isfile(path) then
            delfile(path)
        else
            error("파일 없음", 0)
        end
    end)
    return ok, err
end

-- ================== 모듈 행 상태 ==================

local function applyRowState(row, modName)
    if states[modName] then
        row.BackgroundColor3 = COLOR.ModuleOn
        row.BackgroundTransparency = 0
    else
        row.BackgroundTransparency = 1
    end
end

local function registerRow(modName, row)
    if not moduleButtons[modName] then
        moduleButtons[modName] = {}
    end
    table.insert(moduleButtons[modName], row)
end

local function unregisterRow(modName, row)
    local list = moduleButtons[modName]
    if list then
        for i = #list, 1, -1 do
            if list[i] == row then
                table.remove(list, i)
            end
        end
    end
end

local function refreshModuleButtons()
    for name, list in pairs(moduleButtons) do
        for _, row in ipairs(list) do
            pcall(function()
                if row.Parent then
                    applyRowState(row, name)
                end
            end)
        end
    end
end

-- ================== 루트 + UI 스케일 ==================

local gui = Instance.new("ScreenGui")
gui.Name = "HARUMAVAPE"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 999
pcall(function()
    gui.Parent = game:GetService("CoreGui")
end)
if not gui.Parent then
    gui.Parent = player:WaitForChild("PlayerGui")
end

local root = Instance.new("Frame")
root.Size = UDim2.new(1, 0, 1, 0)
root.BackgroundTransparency = 1
root.Parent = gui

local rootScale = Instance.new("UIScale")
rootScale.Scale = 1
rootScale.Parent = root

local function applyScale(v)
    v = math.clamp(v, 0.5, 2)
    currentScale = v
    rootScale.Scale = v
end

local function autoScaleValue()
    local cam = workspace.CurrentCamera
    local vh = (cam and cam.ViewportSize.Y) or 720
    return math.clamp(vh / 900, 0.8, 1.2)
end

local function watchCamera()
    if cameraConn then
        cameraConn:Disconnect()
        cameraConn = nil
    end
    local cam = workspace.CurrentCamera
    if cam then
        cameraConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
            if scaleMode == "auto" then
                applyScale(autoScaleValue())
            end
        end)
    end
end

bind(workspace:GetPropertyChangedSignal("CurrentCamera"), function()
    watchCamera()
    if scaleMode == "auto" then
        applyScale(autoScaleValue())
    end
end)

-- ================== GUI 프레임 ==================

local mainFrame = Instance.new("Frame")
mainFrame.Size = UDim2.new(0, 230, 0, 560)
mainFrame.Position = UDim2.new(0, 15, 0.5, -280)
mainFrame.BackgroundColor3 = COLOR.Sidebar
mainFrame.BorderSizePixel = 0
mainFrame.Parent = root
addCorner(mainFrame, 8)

local logoBox = Instance.new("Frame")
logoBox.Size = UDim2.new(0, 26, 0, 26)
logoBox.Position = UDim2.new(0, 12, 0, 9)
logoBox.BackgroundColor3 = COLOR.ModuleOn
logoBox.BorderSizePixel = 0
logoBox.Parent = mainFrame
addCorner(logoBox, 7)

local logoBoxInner = Instance.new("Frame")
logoBoxInner.Size = UDim2.new(0, 16, 0, 16)
logoBoxInner.Position = UDim2.new(0.5, -8, 0.5, -8)
logoBoxInner.BackgroundColor3 = COLOR.Sidebar
logoBoxInner.BorderSizePixel = 0
logoBoxInner.Parent = logoBox
addCorner(logoBoxInner, 5)

local logoLetter = Instance.new("TextLabel")
logoLetter.Size = UDim2.new(1, 0, 1, 0)
logoLetter.BackgroundTransparency = 1
logoLetter.Text = "H"
logoLetter.TextColor3 = COLOR.ModuleOn
logoLetter.Font = Enum.Font.GothamBlack
logoLetter.TextSize = 13
logoLetter.Parent = logoBoxInner

local logo = Instance.new("TextLabel")
logo.Name = "LogoDrag"
logo.Size = UDim2.new(1, -70, 0, 44)
logo.Position = UDim2.new(0, 46, 0, 0)
logo.BackgroundTransparency = 1
logo.Text = "harumavape"
logo.TextColor3 = COLOR.Text
logo.Font = Enum.Font.GothamBold
logo.TextSize = 15
logo.TextXAlignment = Enum.TextXAlignment.Left
logo.Parent = mainFrame

local collapseBtn = Instance.new("TextButton")
collapseBtn.Size = UDim2.new(0, 24, 0, 44)
collapseBtn.Position = UDim2.new(1, -30, 0, 0)
collapseBtn.BackgroundTransparency = 1
collapseBtn.Text = "^"
collapseBtn.TextColor3 = COLOR.TextDim
collapseBtn.Font = Enum.Font.GothamBold
collapseBtn.TextSize = 13
collapseBtn.Parent = mainFrame

local searchBox = Instance.new("TextBox")
searchBox.Size = UDim2.new(1, -24, 0, 28)
searchBox.Position = UDim2.new(0, 12, 0, 50)
searchBox.BackgroundColor3 = COLOR.Section
searchBox.BorderSizePixel = 0
searchBox.PlaceholderText = "search modules"
searchBox.Text = ""
searchBox.TextColor3 = COLOR.Text
searchBox.PlaceholderColor3 = COLOR.TextDim
searchBox.Font = Enum.Font.Gotham
searchBox.TextSize = 12
searchBox.TextXAlignment = Enum.TextXAlignment.Left
searchBox.ClearTextOnFocus = false
searchBox.Parent = mainFrame
addCorner(searchBox, 5)

local sbPad = Instance.new("UIPadding")
sbPad.PaddingLeft = UDim.new(0, 8)
sbPad.Parent = searchBox

local slashBadge = Instance.new("TextLabel")
slashBadge.Size = UDim2.new(0, 18, 0, 18)
slashBadge.Position = UDim2.new(1, -23, 0, 5)
slashBadge.BackgroundColor3 = COLOR.Hover
slashBadge.Text = "/"
slashBadge.TextColor3 = COLOR.TextDim
slashBadge.Font = Enum.Font.GothamBold
slashBadge.TextSize = 11
slashBadge.Parent = searchBox
addCorner(slashBadge, 3)

local listFrame = Instance.new("ScrollingFrame")
listFrame.Size = UDim2.new(1, -16, 1, -186)
listFrame.Position = UDim2.new(0, 8, 0, 86)
listFrame.BackgroundTransparency = 1
listFrame.BorderSizePixel = 0
listFrame.ScrollBarThickness = 2
listFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
listFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
listFrame.Parent = mainFrame

local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 3)
listLayout.Parent = listFrame

local columnsHolder = Instance.new("Frame")
columnsHolder.Size = UDim2.new(0, 2000, 0, 560)
columnsHolder.Position = UDim2.new(0, 253, 0.5, -280)
columnsHolder.BackgroundTransparency = 1
columnsHolder.Parent = root

local colsLayout = Instance.new("UIListLayout")
colsLayout.FillDirection = Enum.FillDirection.Horizontal
colsLayout.Padding = UDim.new(0, 8)
colsLayout.SortOrder = Enum.SortOrder.LayoutOrder
colsLayout.Parent = columnsHolder

-- ================== 설정 영역 ==================

local settingsFrame = Instance.new("Frame")
settingsFrame.Size = UDim2.new(1, -20, 0, 88)
settingsFrame.Position = UDim2.new(0, 10, 1, -96)
settingsFrame.BackgroundTransparency = 1
settingsFrame.Parent = mainFrame

local connectIcon = Instance.new("TextLabel")
connectIcon.Size = UDim2.new(0, 20, 0, 26)
connectIcon.Position = UDim2.new(0, 0, 0, 0)
connectIcon.BackgroundTransparency = 1
connectIcon.Text = "◌"
connectIcon.TextColor3 = COLOR.TextDim
connectIcon.Font = Enum.Font.Gotham
connectIcon.TextSize = 13
connectIcon.Parent = settingsFrame

local connectLabel = Instance.new("TextLabel")
connectLabel.Size = UDim2.new(1, -110, 0, 26)
connectLabel.Position = UDim2.new(0, 22, 0, 0)
connectLabel.BackgroundTransparency = 1
connectLabel.Text = "disconnected"
connectLabel.TextColor3 = COLOR.TextDim
connectLabel.Font = Enum.Font.Gotham
connectLabel.TextSize = 12
connectLabel.TextXAlignment = Enum.TextXAlignment.Left
connectLabel.Parent = settingsFrame

local connectBtn = Instance.new("TextButton")
connectBtn.Size = UDim2.new(0, 60, 0, 26)
connectBtn.Position = UDim2.new(1, -60, 0, 0)
connectBtn.BackgroundTransparency = 1
connectBtn.Text = "connect"
connectBtn.TextColor3 = COLOR.Text
connectBtn.Font = Enum.Font.GothamBold
connectBtn.TextSize = 12
connectBtn.Parent = settingsFrame

local connected = false
local checking = false

connectBtn.MouseButton1Click:Connect(function()
    if checking then return end
    if connected then
        connected = false
        connectLabel.Text = "disconnected"
        connectLabel.TextColor3 = COLOR.TextDim
        connectBtn.Text = "connect"
        return
    end
    checking = true
    connectBtn.Text = "..."
    task.spawn(function()
        local ok, body = pcall(function()
            return game:HttpGet("https://raw.githubusercontent.com/kEn840525/HARUMAVAPE/main/loader.lua")
        end)
        ok = ok and type(body) == "string" and body:find("HARUMAVAPE", 1, true) ~= nil
        connected = ok
        connectLabel.Text = ok and "connected" or "disconnected"
        connectLabel.TextColor3 = ok and COLOR.Text or COLOR.TextDim
        connectBtn.Text = ok and "disconnect" or "connect"
        checking = false
    end)
end)

local uiScaleLabel = Instance.new("TextLabel")
uiScaleLabel.Size = UDim2.new(1, -70, 0, 26)
uiScaleLabel.Position = UDim2.new(0, 0, 0, 31)
uiScaleLabel.BackgroundTransparency = 1
uiScaleLabel.Text = "ui scale"
uiScaleLabel.TextColor3 = COLOR.TextDim
uiScaleLabel.Font = Enum.Font.Gotham
uiScaleLabel.TextSize = 12
uiScaleLabel.TextXAlignment = Enum.TextXAlignment.Left
uiScaleLabel.Parent = settingsFrame

local scaleBtn = Instance.new("TextButton")
scaleBtn.Size = UDim2.new(0, 54, 0, 20)
scaleBtn.Position = UDim2.new(1, -54, 0, 34)
scaleBtn.BackgroundColor3 = COLOR.Section
scaleBtn.BorderSizePixel = 0
scaleBtn.Text = "auto"
scaleBtn.TextColor3 = COLOR.TextDim
scaleBtn.Font = Enum.Font.Gotham
scaleBtn.TextSize = 11
scaleBtn.Parent = settingsFrame
addCorner(scaleBtn, 4)

local scaleOptions = {"auto", "0.8x", "1.0x", "1.2x"}
local scaleIndex = 1

scaleBtn.MouseButton1Click:Connect(function()
    scaleIndex = scaleIndex + 1
    if scaleIndex > #scaleOptions then
        scaleIndex = 1
    end
    local txt = scaleOptions[scaleIndex]
    scaleBtn.Text = txt
    if txt == "auto" then
        scaleMode = "auto"
        applyScale(autoScaleValue())
    else
        scaleMode = "fixed"
        local v = tonumber(txt:sub(1, -2))
        if v then
            applyScale(v)
        end
    end
end)

local toggleKey = Enum.KeyCode.RightShift
local rebinding = false

local nativeLabel = Instance.new("TextButton")
nativeLabel.Size = UDim2.new(1, -70, 0, 26)
nativeLabel.Position = UDim2.new(0, 0, 0, 62)
nativeLabel.BackgroundTransparency = 1
nativeLabel.Text = "native"
nativeLabel.TextColor3 = COLOR.TextDim
nativeLabel.Font = Enum.Font.Gotham
nativeLabel.TextSize = 12
nativeLabel.TextXAlignment = Enum.TextXAlignment.Left
nativeLabel.AutoButtonColor = false
nativeLabel.Parent = settingsFrame

local rshiftBadge = Instance.new("TextButton")
rshiftBadge.Size = UDim2.new(0, 50, 0, 18)
rshiftBadge.Position = UDim2.new(0, 52, 0, 66)
rshiftBadge.BackgroundColor3 = COLOR.Section
rshiftBadge.Text = "rshift"
rshiftBadge.TextColor3 = COLOR.TextDim
rshiftBadge.Font = Enum.Font.Gotham
rshiftBadge.TextSize = 10
rshiftBadge.AutoButtonColor = false
rshiftBadge.Parent = settingsFrame
addCorner(rshiftBadge, 3)

local function startRebind()
    if not rebinding then
        rebinding = true
        rshiftBadge.Text = "press key"
    end
end

rshiftBadge.MouseButton1Click:Connect(startRebind)
nativeLabel.MouseButton1Click:Connect(startRebind)

-- ================== 모듈 행 ==================

local function makeModuleRow(parent, modName, register)
    local row = Instance.new("TextButton")
    row.Name = modName
    row.Size = UDim2.new(1, -6, 0, 26)
    row.BackgroundTransparency = 1
    row.BorderSizePixel = 0
    row.Text = ""
    row.AutoButtonColor = false
    row.Parent = parent
    addCorner(row, 4)

    local pin = Instance.new("Frame")
    pin.Size = UDim2.new(0, 3, 0, 12)
    pin.Position = UDim2.new(0, 10, 0.5, -6)
    pin.BackgroundColor3 = COLOR.ModuleOn
    pin.BorderSizePixel = 0
    pin.Parent = row
    addCorner(pin, 2)

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -50, 1, 0)
    label.Position = UDim2.new(0, 22, 0, 0)
    label.BackgroundTransparency = 1
    label.Text = modName:lower()
    label.TextColor3 = COLOR.Text
    label.Font = Enum.Font.Gotham
    label.TextSize = 12
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = row

    local kebab = Instance.new("TextButton")
    kebab.Size = UDim2.new(0, 26, 1, 0)
    kebab.Position = UDim2.new(1, -28, 0, 0)
    kebab.BackgroundTransparency = 1
    kebab.Text = "..."
    kebab.TextColor3 = COLOR.TextDim
    kebab.Font = Enum.Font.GothamBold
    kebab.TextSize = 11
    kebab.Parent = row

    if register then
        registerRow(modName, row)
    end
    applyRowState(row, modName)

    kebab.MouseButton1Click:Connect(function()
        print("[HARUMAVAPE] " .. modName .. " 설정 - 준비 중")
    end)

    row.MouseEnter:Connect(function()
        if not states[modName] then
            row.BackgroundColor3 = COLOR.Hover
            row.BackgroundTransparency = 0
        end
    end)

    row.MouseLeave:Connect(function()
        applyRowState(row, modName)
    end)

    row.MouseButton1Click:Connect(function()
        states[modName] = not states[modName]
        applyRowState(row, modName)
        refreshModuleButtons()
        autoSave()
        print("[HARUMAVAPE] " .. modName .. " : " .. tostring(states[modName]))
    end)

    return row
end

-- ================== 컬럼 ==================

local function setCatState(name, open)
    local chev = catChevrons[name]
    local row = catRows[name]
    if chev then
        chev.Text = open and "▾" or "›"
    end
    if row then
        row.BackgroundTransparency = open and 0 or 1
    end
end

local function closeColumn(name)
    local data = colData[name]
    if data then
        for _, it in ipairs(data.rows) do
            unregisterRow(it.n, it.row)
        end
        data.frame:Destroy()
        colData[name] = nil
        openCols[name] = nil
    end
    setCatState(name, false)
end

local function buildColumnShell(title, icon, count, order)
    local col = Instance.new("Frame")
    col.Size = UDim2.new(0, 210, 0, 560)
    col.BackgroundColor3 = COLOR.Background
    col.BorderSizePixel = 0
    col.LayoutOrder = order or 999
    col.Parent = columnsHolder
    addCorner(col, 8)

    local hIcon = Instance.new("TextLabel")
    hIcon.Size = UDim2.new(0, 22, 0, 36)
    hIcon.Position = UDim2.new(0, 10, 0, 0)
    hIcon.BackgroundTransparency = 1
    hIcon.Text = icon or ""
    hIcon.TextSize = 13
    hIcon.Font = Enum.Font.Gotham
    hIcon.TextColor3 = COLOR.TextDim
    hIcon.Parent = col

    local hName = Instance.new("TextLabel")
    hName.Size = UDim2.new(1, -110, 0, 36)
    hName.Position = UDim2.new(0, 34, 0, 0)
    hName.BackgroundTransparency = 1
    hName.Text = title
    hName.TextColor3 = COLOR.Text
    hName.Font = Enum.Font.GothamBold
    hName.TextSize = 13
    hName.TextXAlignment = Enum.TextXAlignment.Left
    hName.Parent = col

    local hCount = Instance.new("TextLabel")
    hCount.Size = UDim2.new(0, 30, 0, 36)
    hCount.Position = UDim2.new(1, -86, 0, 0)
    hCount.BackgroundTransparency = 1
    hCount.Text = tostring(count)
    hCount.TextColor3 = COLOR.TextDim
    hCount.Font = Enum.Font.Gotham
    hCount.TextSize = 12
    hCount.TextXAlignment = Enum.TextXAlignment.Right
    hCount.Parent = col

    return col, hCount
end

local function makeColScroll(col)
    local divider = Instance.new("Frame")
    divider.Size = UDim2.new(1, 0, 0, 1)
    divider.Position = UDim2.new(0, 0, 0, 36)
    divider.BackgroundColor3 = Color3.fromRGB(24,24,28)
    divider.BorderSizePixel = 0
    divider.Parent = col

    local scroll = Instance.new("ScrollingFrame")
    scroll.Size = UDim2.new(1, -12, 1, -48)
    scroll.Position = UDim2.new(0, 6, 0, 42)
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 2
    scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.Parent = col

    local scrollLayout = Instance.new("UIListLayout")
    scrollLayout.Padding = UDim.new(0, 3)
    scrollLayout.SortOrder = Enum.SortOrder.LayoutOrder
    scrollLayout.Parent = scroll

    return scroll
end

local function createColumn(cat)
    closeColumn(cat.name)

    local col = buildColumnShell(cat.name, cat.icon, #cat.modules, cat.order)

    local foldBtn = Instance.new("TextButton")
    foldBtn.Size = UDim2.new(0, 20, 0, 36)
    foldBtn.Position = UDim2.new(1, -52, 0, 0)
    foldBtn.BackgroundTransparency = 1
    foldBtn.Text = "^"
    foldBtn.TextColor3 = COLOR.TextDim
    foldBtn.Font = Enum.Font.GothamBold
    foldBtn.TextSize = 12
    foldBtn.Parent = col

    local xBtn = Instance.new("TextButton")
    xBtn.Size = UDim2.new(0, 20, 0, 36)
    xBtn.Position = UDim2.new(1, -26, 0, 0)
    xBtn.BackgroundTransparency = 1
    xBtn.Text = "×"
    xBtn.TextColor3 = COLOR.TextDim
    xBtn.Font = Enum.Font.GothamBold
    xBtn.TextSize = 13
    xBtn.Parent = col

    local scroll = makeColScroll(col)

    local rows = {}
    for idx, modName in ipairs(cat.modules) do
        if states[modName] == nil then
            states[modName] = false
        end
        local row = makeModuleRow(scroll, modName, true)
        row.LayoutOrder = idx
        table.insert(rows, {n = modName, row = row})
    end

    colData[cat.name] = {frame = col, rows = rows, scroll = scroll}
    openCols[cat.name] = col

    local function setFold(folded)
        catFolded[cat.name] = folded
        if folded then
            col.Size = UDim2.new(0, 210, 0, 36)
            scroll.Visible = false
            foldBtn.Text = "v"
        else
            col.Size = UDim2.new(0, 210, 0, 560)
            scroll.Visible = true
            foldBtn.Text = "^"
        end
    end

    foldBtn.MouseButton1Click:Connect(function()
        setFold(not catFolded[cat.name])
    end)

    xBtn.MouseButton1Click:Connect(function()
        closeColumn(cat.name)
    end)

    if catFolded[cat.name] then
        setFold(true)
    end

    setCatState(cat.name, true)
    return col
end

local function toggleCategory(cat)
    if openCols[cat.name] then
        closeColumn(cat.name)
    else
        local col = createColumn(cat)
        if searchBox.Text ~= "" then
            col.Visible = false
        end
    end
end

-- ================== 사이드바 목록 ==================

local openProfileWindow = function() end

local orderCounter = 0
local function addOrdered(obj)
    orderCounter = orderCounter + 1
    obj.LayoutOrder = orderCounter
end

local function makeSectionLabel(text)
    local l = Instance.new("TextLabel")
    l.Size = UDim2.new(1, -16, 0, 18)
    l.BackgroundTransparency = 1
    l.Text = text
    l.TextColor3 = COLOR.TextDim
    l.Font = Enum.Font.Gotham
    l.TextSize = 10
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.Parent = listFrame
    addOrdered(l)
end

local function makeListRow(icon, text, clickable, onClick)
    local row = Instance.new("TextButton")
    row.Size = UDim2.new(1, -8, 0, 30)
    row.BackgroundTransparency = 1
    row.BorderSizePixel = 0
    row.Text = ""
    row.AutoButtonColor = false
    row.Parent = listFrame
    addCorner(row, 5)

    local ic = Instance.new("TextLabel")
    ic.Size = UDim2.new(0, 24, 1, 0)
    ic.Position = UDim2.new(0, 10, 0, 0)
    ic.BackgroundTransparency = 1
    ic.Text = icon
    ic.TextSize = 13
    ic.Font = Enum.Font.Gotham
    ic.TextColor3 = COLOR.TextDim
    ic.Parent = row

    local lb = Instance.new("TextLabel")
    lb.Size = UDim2.new(1, -60, 1, 0)
    lb.Position = UDim2.new(0, 38, 0, 0)
    lb.BackgroundTransparency = 1
    lb.Text = text
    lb.TextSize = 12
    lb.Font = Enum.Font.Gotham
    lb.TextColor3 = clickable and COLOR.Text or COLOR.TextDim
    lb.TextXAlignment = Enum.TextXAlignment.Left
    lb.Parent = row

    local chev = Instance.new("TextLabel")
    chev.Size = UDim2.new(0, 20, 1, 0)
    chev.Position = UDim2.new(1, -26, 0, 0)
    chev.BackgroundTransparency = 1
    chev.Text = "›"
    chev.TextSize = 13
    chev.Font = Enum.Font.Gotham
    chev.TextColor3 = COLOR.TextDim
    chev.Parent = row

    addOrdered(row)

    if clickable and onClick then
        row.MouseButton1Click:Connect(onClick)
    end

    return row, chev
end

makeSectionLabel("categories")

for _, cat in ipairs(CATEGORIES) do
    local row, chev = makeListRow(cat.icon, cat.name, true, function()
        toggleCategory(cat)
    end)
    catChevrons[cat.name] = chev
    catRows[cat.name] = row
end

makeSectionLabel("lists")

makeListRow("▢", "profiles", true, function()
    openProfileWindow()
end)

-- ================== 검색 ==================

local function ensureSearchColumn()
    if searchBuilt then return end
    searchBuilt = true

    searchColumn, searchCountLabel = buildColumnShell("search", "", 0, 999)

    local xBtn = Instance.new("TextButton")
    xBtn.Size = UDim2.new(0, 20, 0, 36)
    xBtn.Position = UDim2.new(1, -26, 0, 0)
    xBtn.BackgroundTransparency = 1
    xBtn.Text = "×"
    xBtn.TextColor3 = COLOR.TextDim
    xBtn.Font = Enum.Font.GothamBold
    xBtn.TextSize = 13
    xBtn.Parent = searchColumn

    xBtn.MouseButton1Click:Connect(function()
        searchBox.Text = ""
    end)

    local scroll = makeColScroll(searchColumn)

    local idx = 0
    for _, cat in ipairs(CATEGORIES) do
        for _, modName in ipairs(cat.modules) do
            if states[modName] == nil then
                states[modName] = false
            end
            idx = idx + 1
            local row = makeModuleRow(scroll, modName, true)
            row.LayoutOrder = idx
            row.Visible = false
            searchRows[modName] = row
        end
    end

    searchColumn.Visible = false
end

local function endSearch()
    if searchColumn then
        searchColumn.Visible = false
    end
    for _, col in pairs(openCols) do
        col.Visible = true
    end
end

local function updateSearch(query)
    ensureSearchColumn()
    for _, col in pairs(openCols) do
        col.Visible = false
    end

    local count = 0
    for modName, row in pairs(searchRows) do
        local match = modName:lower():find(query, 1, true) ~= nil
        row.Visible = match
        if match then
            count = count + 1
        end
    end

    if searchCountLabel then
        searchCountLabel.Text = tostring(count)
    end
    searchColumn.Visible = true
end

searchBox:GetPropertyChangedSignal("Text"):Connect(function()
    local q = searchBox.Text:lower()
    if q == "" then
        endSearch()
    else
        updateSearch(q)
    end
end)

-- ================== 프로필 창 ==================

local profileWindow = Instance.new("Frame")
profileWindow.Size = UDim2.new(0, 240, 0, 222)
profileWindow.Position = UDim2.new(0, 263, 0.5, -280)
profileWindow.BackgroundColor3 = COLOR.Background
profileWindow.BorderSizePixel = 0
profileWindow.Visible = false
profileWindow.Parent = root
addCorner(profileWindow, 8)

local profileTitle = Instance.new("TextLabel")
profileTitle.Size = UDim2.new(1, -16, 0, 30)
profileTitle.Position = UDim2.new(0, 8, 0, 4)
profileTitle.BackgroundTransparency = 1
profileTitle.Text = "profiles"
profileTitle.TextColor3 = COLOR.Text
profileTitle.Font = Enum.Font.GothamBold
profileTitle.TextSize = 13
profileTitle.TextXAlignment = Enum.TextXAlignment.Left
profileTitle.Parent = profileWindow

local nameBox = Instance.new("TextBox")
nameBox.Size = UDim2.new(1, -16, 0, 26)
nameBox.Position = UDim2.new(0, 8, 0, 38)
nameBox.BackgroundColor3 = COLOR.Section
nameBox.BorderSizePixel = 0
nameBox.PlaceholderText = "이름 입력"
nameBox.Text = ""
nameBox.TextColor3 = COLOR.Text
nameBox.PlaceholderColor3 = COLOR.TextDim
nameBox.Font = Enum.Font.Gotham
nameBox.TextSize = 12
nameBox.ClearTextOnFocus = false
nameBox.Parent = profileWindow
addCorner(nameBox, 4)

local saveProfileBtn = Instance.new("TextButton")
saveProfileBtn.Size = UDim2.new(1, -16, 0, 26)
saveProfileBtn.Position = UDim2.new(0, 8, 0, 70)
saveProfileBtn.BackgroundColor3 = COLOR.ModuleOn
saveProfileBtn.BorderSizePixel = 0
saveProfileBtn.Text = "저장"
saveProfileBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
saveProfileBtn.Font = Enum.Font.GothamBold
saveProfileBtn.TextSize = 12
saveProfileBtn.AutoButtonColor = false
saveProfileBtn.Parent = profileWindow
addCorner(saveProfileBtn, 4)

local profileList = Instance.new("ScrollingFrame")
profileList.Size = UDim2.new(1, -16, 0, 96)
profileList.Position = UDim2.new(0, 8, 0, 100)
profileList.BackgroundTransparency = 1
profileList.BorderSizePixel = 0
profileList.ScrollBarThickness = 2
profileList.CanvasSize = UDim2.new(0, 0, 0, 0)
profileList.AutomaticCanvasSize = Enum.AutomaticSize.Y
profileList.Parent = profileWindow

local profileListLayout = Instance.new("UIListLayout")
profileListLayout.Padding = UDim.new(0, 4)
profileListLayout.Parent = profileList

local profileStatus = Instance.new("TextLabel")
profileStatus.Size = UDim2.new(1, -16, 0, 16)
profileStatus.Position = UDim2.new(0, 8, 1, -20)
profileStatus.BackgroundTransparency = 1
profileStatus.Text = ""
profileStatus.TextColor3 = COLOR.TextDim
profileStatus.Font = Enum.Font.Gotham
profileStatus.TextSize = 11
profileStatus.TextXAlignment = Enum.TextXAlignment.Left
profileStatus.TextTruncate = Enum.TextTruncate.AtEnd
profileStatus.Parent = profileWindow

local pendingOverwrite = nil

local function setStatus(msg, isErr)
    profileStatus.Text = msg
    profileStatus.TextColor3 = isErr and Color3.fromRGB(255, 90, 90) or COLOR.TextDim
end

nameBox:GetPropertyChangedSignal("Text"):Connect(function()
    pendingOverwrite = nil
end)

local function refreshProfileList()
    for _, child in ipairs(profileList:GetChildren()) do
        if child:IsA("TextButton") or child:IsA("TextLabel") then
            child:Destroy()
        end
    end

    local ok, names = getProfileNames()
    if not ok then
        setStatus("프로필 목록 조회 실패", true)
        return
    end

    setStatus("", false)

    if #names == 0 then
        local empty = Instance.new("TextLabel")
        empty.Size = UDim2.new(1, -6, 0, 24)
        empty.BackgroundTransparency = 1
        empty.Text = "저장된 프로필이 없습니다"
        empty.TextColor3 = COLOR.TextDim
        empty.Font = Enum.Font.Gotham
        empty.TextSize = 11
        empty.Parent = profileList
        return
    end

    for _, name in ipairs(names) do
        local row = Instance.new("TextButton")
        row.Size = UDim2.new(1, -6, 0, 24)
        row.BackgroundColor3 = COLOR.Section
        row.BorderSizePixel = 0
        row.Text = ""
        row.AutoButtonColor = false
        row.Parent = profileList
        addCorner(row, 4)

        local rowLabel = Instance.new("TextLabel")
        rowLabel.Size = UDim2.new(1, -50, 1, 0)
        rowLabel.Position = UDim2.new(0, 8, 0, 0)
        rowLabel.BackgroundTransparency = 1
        rowLabel.Text = name
        rowLabel.TextColor3 = COLOR.Text
        rowLabel.Font = Enum.Font.Gotham
        rowLabel.TextSize = 12
        rowLabel.TextXAlignment = Enum.TextXAlignment.Left
        rowLabel.Parent = row

        local delBtn = Instance.new("TextButton")
        delBtn.Size = UDim2.new(0, 36, 1, 0)
        delBtn.Position = UDim2.new(1, -40, 0, 0)
        delBtn.BackgroundTransparency = 1
        delBtn.Text = "삭제"
        delBtn.TextColor3 = Color3.fromRGB(255, 90, 90)
        delBtn.Font = Enum.Font.Gotham
        delBtn.TextSize = 11
        delBtn.Parent = row

        row.MouseButton1Click:Connect(function()
            local lok, lerr = loadProfile(name)
            if lok then
                refreshModuleButtons()
                autoSave()
                setStatus("불러옴: " .. name, false)
            else
                setStatus("불러오기 실패: " .. tostring(lerr), true)
            end
        end)

        delBtn.MouseButton1Click:Connect(function()
            local dok, derr = deleteProfile(name)
            if dok then
                setStatus("삭제됨: " .. name, false)
            else
                setStatus("삭제 실패: " .. tostring(derr), true)
            end
            refreshProfileList()
        end)
    end
end

openProfileWindow = function()
    profileWindow.Visible = not profileWindow.Visible
    if profileWindow.Visible then
        pendingOverwrite = nil
        refreshProfileList()
        if not fsOK then
            setStatus("파일 시스템 사용 불가 - 저장 기능 없음", true)
        end
    end
end

saveProfileBtn.MouseButton1Click:Connect(function()
    if not fsOK then
        setStatus("파일 시스템 사용 불가 - 저장 불가", true)
        return
    end
    local name = sanitizeName(nameBox.Text)
    if not name then
        setStatus("이름을 입력하세요 (특수문자 불가)", true)
        return
    end
    local existed = false
    pcall(function()
        existed = isfile("harumavape/profiles/" .. name .. ".json")
    end)
    if existed and pendingOverwrite ~= name then
        pendingOverwrite = name
        setStatus("같은 이름이 있음 - 한 번 더 누르면 덮어씀", true)
        return
    end
    local ok, err = saveProfile(name)
    pendingOverwrite = nil
    if ok then
        nameBox.Text = ""
        refreshProfileList()
        setStatus(existed and ("덮어씀: " .. name) or ("저장됨: " .. name), false)
    else
        setStatus("저장 실패: " .. tostring(err), true)
    end
end)

-- ================== 사이드바 접기 ==================

local expanded = true
collapseBtn.MouseButton1Click:Connect(function()
    expanded = not expanded
    listFrame.Visible = expanded
    settingsFrame.Visible = expanded
    searchBox.Visible = expanded
    if expanded then
        mainFrame.Size = UDim2.new(0, 230, 0, 560)
        collapseBtn.Text = "^"
    else
        mainFrame.Size = UDim2.new(0, 230, 0, 44)
        collapseBtn.Text = "v"
    end
end)

-- ================== 드래그 (AbsolutePosition 기반, 전체 창 경계 제한) ==================

local dragging = false
local dragStart = nil
local startAbs = nil

logo.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startAbs = mainFrame.AbsolutePosition
    end
end)

bind(UserInputService.InputEnded, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = false
    end
end)

bind(UserInputService.InputChanged, function(input)
    if dragging and dragStart and startAbs and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local s = currentScale
        local cam = workspace.CurrentCamera
        local vw = (cam and cam.ViewportSize.X) or 1920
        local vh = (cam and cam.ViewportSize.Y) or 1080

        local newX = startAbs.X + (input.Position.X - dragStart.X)
        local newY = startAbs.Y + (input.Position.Y - dragStart.Y)

        -- 사이드바 + 열린 컬럼 + 프로필 창까지 합친 전체 크기
        local logicalW = 230
        local logicalH = expanded and 560 or 44

        local colsW = colsLayout.AbsoluteContentSize.X
        if colsW > 0 then
            logicalW = math.max(logicalW, 238 + colsW)
            logicalH = math.max(logicalH, 560)
        end
        if profileWindow.Visible then
            logicalW = math.max(logicalW, 248 + 240)
            logicalH = math.max(logicalH, 222)
        end

        newX = math.clamp(newX, 0, math.max(0, vw - logicalW * s))
        newY = math.clamp(newY, 0, math.max(0, vh - logicalH * s))

        local mx = newX / s
        local my = newY / s

        mainFrame.Position = UDim2.new(0, mx, 0, my)
        columnsHolder.Position = UDim2.new(0, mx + 238, 0, my)
        profileWindow.Position = UDim2.new(0, mx + 248, 0, my)
    end
end)

-- ================== 키 입력 (토글 + 리바인드, Escape 취소) ==================

bind(UserInputService.InputBegan, function(input, gameProcessed)
    if rebinding then
        if input.UserInputType == Enum.UserInputType.Keyboard then
            -- 채팅창 등 텍스트 입력 중에는 등록 안 함
            if UserInputService:GetFocusedTextBox() then
                return
            end
            if input.KeyCode == Enum.KeyCode.Escape then
                rebinding = false
                rshiftBadge.Text = toggleKey.Name:lower()
            else
                toggleKey = input.KeyCode
                rshiftBadge.Text = toggleKey.Name:lower()
                rebinding = false
            end
        end
        return
    end
    if gameProcessed then
        return
    end
    if input.KeyCode == toggleKey then
        local vis = not mainFrame.Visible
        mainFrame.Visible = vis
        columnsHolder.Visible = vis
        if not vis then
            profileWindow.Visible = false
        end
    end
end)

-- ================== 정리 ==================

gui.Destroying:Connect(function()
    if cameraConn then
        pcall(function()
            cameraConn:Disconnect()
        end)
        cameraConn = nil
    end
    for _, c in ipairs(conns) do
        pcall(function()
            c:Disconnect()
        end)
    end
    table.clear(conns)
end)

-- ================== 시작 ==================

if ensureFolders() then
    autoLoad()
else
    warn("[HARUMAVAPE] 폴더 생성 실패 - config 저장 기능 비활성화")
end

applyScale(autoScaleValue())
watchCamera()

print("[HARUMAVAPE] " .. VERSION .. " 로드 완료! " .. toggleKey.Name .. " 키로 UI 켜기/끄기" .. (fsOK and "" or " (파일 시스템 없음 - 저장 기능 비활성)"))