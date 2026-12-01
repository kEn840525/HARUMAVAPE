-- HARUMAVAPE MAIN v2 (Vape V4 스타일 + 테마 커스텀 + 프로필)
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

if not isfolder("harumavape") then makefolder("harumavape") end
if not isfolder("harumavape/profiles") then makefolder("harumavape/profiles") end

-- 테마 (Vape V4 색감)
local THEME = {
	Background = Color3.fromRGB(24, 25, 26),
	Sidebar   = Color3.fromRGB(19, 20, 21),
	Section   = Color3.fromRGB(35, 36, 38),
	Module    = Color3.fromRGB(30, 31, 33),
	ModuleOn  = Color3.fromRGB(236, 80, 154),
	Accent    = Color3.fromRGB(236, 80, 154),
	Text      = Color3.fromRGB(240, 240, 240),
	TextDim   = Color3.fromRGB(140, 140, 145),
	Hover     = Color3.fromRGB(45, 46, 50),
	Divider   = Color3.fromRGB(50, 50, 55),
}

-- 모듈 상태 + 색 업데이터 등록소
local states = {}
local colorUpdaters = {}
local themedObjects = {}
local refreshAllColors

local function trackTheme(obj, key, prop)
	prop = prop or "BackgroundColor3"
	table.insert(themedObjects, {obj = obj, key = key, prop = prop})
end

refreshAllColors = function()
	for _, t in ipairs(themedObjects) do
		pcall(function()
			t.obj[t.prop] = THEME[t.key]
		end)
	end
	for _, fns in pairs(colorUpdaters) do
		for _, fn in ipairs(fns) do
			pcall(fn)
		end
	end
end

-- 프로필 저장
local function saveProfile(name)
	local theme = {}
	for k, col in pairs(THEME) do
		theme[k] = {col.R, col.G, col.B}
	end
	local data = {states = states, theme = theme}
	writefile("harumavape/profiles/"..name..".json", HttpService:JSONEncode(data))
end

-- 프로필 불러오기
local function loadProfile(name)
	local path = "harumavape/profiles/"..name..".json"
	if not isfile(path) then return false end
	local ok, data = pcall(function()
		return HttpService:JSONDecode(readfile(path))
	end)
	if not ok then return false end
	if data.states then
		for k, v in pairs(data.states) do states[k] = v end
	end
	if data.theme then
		for k, rgb in pairs(data.theme) do
			if THEME[k] then
				THEME[k] = Color3.new(rgb[1], rgb[2], rgb[3])
			end
		end
	end
	refreshAllColors()
	return true
end

-- 프로필 목록
local function listProfiles()
	if not isfolder("harumavape/profiles") then return {} end
	local out = {}
	for _, path in listfiles("harumavape/profiles") do
		local name = path:match("profiles[/\\](.+)%.json$")
		if name and name ~= "_autosave" then
			table.insert(out, name)
		end
	end
	return out
end

-- 프로필 삭제
local function deleteProfile(name)
	local path = "harumavape/profiles/"..name..".json"
	if isfile(path) then
		if delfile then delfile(path) else writefile(path, "") end
		return true
	end
	return false
end

-- 자동 저장 (모듈 토글할 때마다)
local function autoSave()
	local theme = {}
	for k, col in pairs(THEME) do
		theme[k] = {col.R, col.G, col.B}
	end
	local data = {states = states, theme = theme}
	writefile("harumavape/profiles/_autosave.json", HttpService:JSONEncode(data))
end

-- 자동 복구 (시작할 때)
local function autoLoad()
	local path = "harumavape/profiles/_autosave.json"
	if not isfile(path) then return end
	local ok, data = pcall(function()
		return HttpService:JSONDecode(readfile(path))
	end)
	if not ok then return end
	if data.states then
		for k, v in pairs(data.states) do states[k] = v end
	end
	if data.theme then
		for k, rgb in pairs(data.theme) do
			if THEME[k] then
				THEME[k] = Color3.new(rgb[1], rgb[2], rgb[3])
			end
		end
	end
end

-- 테마 따로 저장/복구
local function saveTheme()
	local t = {}
	for k, col in pairs(THEME) do
		t[k] = {col.R, col.G, col.B}
	end
	writefile("harumavape/theme.json", HttpService:JSONEncode(t))
end

local function loadTheme()
	local path = "harumavape/theme.json"
	if not isfile(path) then return end
	local ok, data = pcall(function()
		return HttpService:JSONDecode(readfile(path))
	end)
	if not ok then return end
	for k, rgb in pairs(data) do
		if THEME[k] then
			THEME[k] = Color3.new(rgb[1], rgb[2], rgb[3])
		end
	end
end

loadTheme()
autoLoad()


-- 색상 프리셋
local PRESETS = {
	{name = "Vape", bg = Color3.fromRGB(24,25,26), accent = Color3.fromRGB(236,80,154)},
	{name = "하늘", bg = Color3.fromRGB(20,25,30), accent = Color3.fromRGB(80,170,255)},
	{name = "민트", bg = Color3.fromRGB(20,28,24), accent = Color3.fromRGB(80,230,160)},
	{name = "보라", bg = Color3.fromRGB(24,20,30), accent = Color3.fromRGB(170,100,255)},
	{name = "빨강", bg = Color3.fromRGB(28,20,20), accent = Color3.fromRGB(255,80,80)},
	{name = "노랑", bg = Color3.fromRGB(30,28,20), accent = Color3.fromRGB(255,200,60)},
}

-- 카테고리 + 모듈 데이터
local DATA = {
	{name = "전투", icon = "⚔", modules = {"AimAssist","오토클리커","HitregAdjuster","Reach","SilentAim","SilentAura","Sprint","TriggerBot","Velocity"}},
	{name = "Blatant", icon = "☠", modules = {"AntiFall","AntiVoidFlag","CannonSpeed","FastBreak","HighJump","HitBoxes","InfiniteFly","InfiniteJump","KeepSprint","Killaura","LongJump","NoFall","NoSlow"}},
	{name = "Render", icon = "👁", modules = {"BedESP","BedPlates","Chams","CropESP","ESP","FPSBooster","아이템ESP","KitDisplay","KitESP","Shaders","SkinChanger","StorageESP"}},
	{name = "유틸리티", icon = "🔧", modules = {"AntiSuffocate","AutoMatchDodge","AutoPearl","AutoQueue","AutoShoot","AutoVoidDrop","CheatDetector","DeviceSpoofer","FakeLag","InfiniteKrystal","MatchHistoryViewer","NickHider","Nuker"}},
	{name = "World", icon = "🌍", modules = {"Anti-AFK","AutoTool","BedProtector","Block-In","ChestSteal","FastPlace","Freecam","KitSpy","PhaseMine"}},
	{name = "인벤토리", icon = "📦", modules = {"ArmorSwitch","AutoBuy","AutoChestSplit","AutoConsume","AutoFish","AutoHotbar","AutoSteal","FastConsume"}},
	{name = "키트", icon = "👤", modules = {"AutoAbaddon","AutoAgni","AutoArachne","AutoBeekeeper","AutoBountyHunter","AutoBuilder","AutoCaitlyn","AutoCard","AutoCobalt","AutoCogsworth","AutoConqueror","AutoCrowowolf","AutoCyber"}},
}
local MISC = {"Friends", "Profiles", "Targets"}

-- ScreenGui
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "HARUMAVAPE"
screenGui.IgnoreGuiInset = true
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

-- 메인 프레임 (사이드바)
local mainFrame = Instance.new("Frame")
mainFrame.Size = UDim2.new(0, 200, 0, 420)
mainFrame.Position = UDim2.new(0, 15, 0.5, -210)
mainFrame.BackgroundColor3 = THEME.Sidebar
mainFrame.BorderSizePixel = 0
mainFrame.Parent = screenGui
trackTheme(mainFrame, "Sidebar")

local mc = Instance.new("UICorner")
mc.CornerRadius = UDim.new(0, 8)
mc.Parent = mainFrame

local mainStroke = Instance.new("UIStroke")
mainStroke.Color = THEME.Divider
mainStroke.Thickness = 1
mainStroke.Parent = mainFrame
trackTheme(mainStroke, "Divider", "Color")

-- 로고
local logo = Instance.new("TextLabel")
logo.Size = UDim2.new(1, -60, 0, 36)
logo.Position = UDim2.new(0, 10, 0, 4)
logo.BackgroundTransparency = 1
logo.Text = "HARUMA"
logo.TextColor3 = THEME.Text
logo.TextSize = 18
logo.Font = Enum.Font.GothamBlack
logo.TextXAlignment = Enum.TextXAlignment.Left
logo.Parent = mainFrame
trackTheme(logo, "Text", "TextColor3")

local logoBadge = Instance.new("TextLabel")
logoBadge.Size = UDim2.new(0, 28, 0, 16)
logoBadge.Position = UDim2.new(0, 92, 0, 14)
logoBadge.BackgroundColor3 = THEME.Accent
logoBadge.Text = "v1"
logoBadge.TextColor3 = Color3.new(1,1,1)
logoBadge.TextSize = 10
logoBadge.Font = Enum.Font.GothamBold
logoBadge.Parent = mainFrame
trackTheme(logoBadge, "Accent")

local bc = Instance.new("UICorner")
bc.CornerRadius = UDim.new(0, 4)
bc.Parent = logoBadge

-- ⚙ 설정 버튼
local settingsBtn = Instance.new("TextButton")
settingsBtn.Size = UDim2.new(0, 26, 0, 26)
settingsBtn.Position = UDim2.new(1, -34, 0, 8)
settingsBtn.BackgroundTransparency = 1
settingsBtn.Text = "⚙"
settingsBtn.TextColor3 = THEME.TextDim
settingsBtn.TextSize = 16
settingsBtn.Parent = mainFrame
trackTheme(settingsBtn, "TextDim", "TextColor3")


-- 카테고리 리스트
local listFrame = Instance.new("ScrollingFrame")
listFrame.Size = UDim2.new(1, -16, 1, -90)
listFrame.Position = UDim2.new(0, 8, 0, 44)
listFrame.BackgroundTransparency = 1
listFrame.BorderSizePixel = 0
listFrame.ScrollBarThickness = 2
listFrame.ScrollBarImageColor3 = THEME.Divider
listFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
listFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
listFrame.Parent = mainFrame

local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 4)
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Parent = listFrame

local listPad = Instance.new("UIPadding")
listPad.PaddingTop = UDim.new(0, 4)
listPad.Parent = listFrame

-- 모듈 컬럼 홀더 (오른쪽)
local columnsHolder = Instance.new("Frame")
columnsHolder.Size = UDim2.new(0, 900, 1, 0)
columnsHolder.Position = UDim2.new(0, 215, 0, 0)
columnsHolder.BackgroundTransparency = 1
columnsHolder.Parent = screenGui

-- 열려있는 컬럼 관리
local openColumns = {}

local function closeAllColumns()
	for _, frame in pairs(openColumns) do
		frame:Destroy()
	end
	openColumns = {}
end

-- createCategory 함수
local function createCategory(data, order)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 34)
	btn.BackgroundColor3 = THEME.Section
	btn.BorderSizePixel = 0
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.LayoutOrder = order
	btn.Parent = listFrame
	trackTheme(btn, "Section")

	local c1 = Instance.new("UICorner")
	c1.CornerRadius = UDim.new(0, 6)
	c1.Parent = btn

	local icon = Instance.new("TextLabel")
	icon.Size = UDim2.new(0, 22, 1, 0)
	icon.Position = UDim2.new(0, 8, 0, 0)
	icon.BackgroundTransparency = 1
	icon.Text = data.icon
	icon.TextColor3 = THEME.TextDim
	icon.TextSize = 14
	icon.Parent = btn
	trackTheme(icon, "TextDim", "TextColor3")

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -40, 1, 0)
	label.Position = UDim2.new(0, 34, 0, 0)
	label.BackgroundTransparency = 1
	label.Text = data.name
	label.TextColor3 = THEME.Text
	label.TextSize = 13
	label.Font = Enum.Font.Gotham
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = btn
	trackTheme(label, "Text", "TextColor3")

	local arrow = Instance.new("TextLabel")
	arrow.Size = UDim2.new(0, 16, 1, 0)
	arrow.Position = UDim2.new(1, -20, 0, 0)
	arrow.BackgroundTransparency = 1
	arrow.Text = "›"
	arrow.TextColor3 = THEME.TextDim
	arrow.TextSize = 14
	arrow.Parent = btn
	trackTheme(arrow, "TextDim", "TextColor3")

	btn.MouseEnter:Connect(function()
		TweenService:Create(btn, TweenInfo.new(0.15), {BackgroundColor3 = THEME.Hover}):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(btn, TweenInfo.new(0.15), {BackgroundColor3 = THEME.Section}):Play()
	end)

	return btn
end


-- createColumn 함수 (카테고리 클릭하면 오른쪽에 뜨는 모듈 컬럼)
local function createColumn(catData, xOffset)
	local col = Instance.new("Frame")
	col.Size = UDim2.new(0, 210, 0, 0)
	col.Position = UDim2.new(0, xOffset, 0, 0)
	col.BackgroundColor3 = THEME.Background
	col.BorderSizePixel = 0
	col.Parent = columnsHolder
	trackTheme(col, "Background")

	local cc = Instance.new("UICorner")
	cc.CornerRadius = UDim.new(0, 8)
	cc.Parent = col

	local colStroke = Instance.new("UIStroke")
	colStroke.Color = THEME.Divider
	colStroke.Thickness = 1
	colStroke.Parent = col
	trackTheme(colStroke, "Divider", "Color")

	-- 헤더
	local header = Instance.new("TextLabel")
	header.Size = UDim2.new(1, -16, 0, 32)
	header.Position = UDim2.new(0, 8, 0, 6)
	header.BackgroundTransparency = 1
	header.Text = catData.icon .. "  " .. catData.name
	header.TextColor3 = THEME.Text
	header.TextSize = 14
	header.Font = Enum.Font.GothamBold
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.Parent = col
	trackTheme(header, "Text", "TextColor3")

	-- 모듈 리스트
	local moduleList = Instance.new("Frame")
	moduleList.Size = UDim2.new(1, -12, 0, #catData.modules * 30 + 8)
	moduleList.Position = UDim2.new(0, 6, 0, 40)
	moduleList.BackgroundTransparency = 1
	moduleList.Parent = col

	local mLayout = Instance.new("UIListLayout")
	mLayout.Padding = UDim.new(0, 3)
	mLayout.Parent = moduleList

	for i, modName in ipairs(catData.modules) do
		local mBtn = Instance.new("TextButton")
		mBtn.Name = modName
		mBtn.Size = UDim2.new(1, 0, 0, 27)
		mBtn.BackgroundColor3 = THEME.Module
		mBtn.BorderSizePixel = 0
		mBtn.Text = ""
		mBtn.AutoButtonColor = false
		mBtn.LayoutOrder = i
		mBtn.Parent = moduleList
		trackTheme(mBtn, "Module")

		local mc2 = Instance.new("UICorner")
		mc2.CornerRadius = UDim.new(0, 5)
		mc2.Parent = mBtn

		local mLabel = Instance.new("TextLabel")
		mLabel.Size = UDim2.new(1, -30, 1, 0)
		mLabel.Position = UDim2.new(0, 8, 0, 0)
		mLabel.BackgroundTransparency = 1
		mLabel.Text = modName
		mLabel.TextColor3 = THEME.Text
		mLabel.TextSize = 12
		mLabel.Font = Enum.Font.Gotham
		mLabel.TextXAlignment = Enum.TextXAlignment.Left
		mLabel.Parent = mBtn

		local kebab = Instance.new("TextButton")
		kebab.Size = UDim2.new(0, 20, 1, 0)
		kebab.Position = UDim2.new(1, -24, 0, 0)
		kebab.BackgroundTransparency = 1
		kebab.Text = "⋮"
		kebab.TextColor3 = THEME.TextDim
		kebab.TextSize = 14
		kebab.Font = Enum.Font.GothamBold
		kebab.Parent = mBtn
		kebab.MouseButton1Click:Connect(function()
			print("[HARUMAVAPE] 설정 열기: " .. modName)
		end)

		-- 토글 상태에 따라 색 업데이트하는 함수
		local function updateColor()
			if states[modName] then
				mBtn.BackgroundColor3 = THEME.ModuleOn
				mLabel.TextColor3 = Color3.new(1,1,1)
				kebab.TextColor3 = Color3.new(1,1,1)
			else
				mBtn.BackgroundColor3 = THEME.Module
				mLabel.TextColor3 = THEME.Text
				kebab.TextColor3 = THEME.TextDim
			end
		end

		-- 테마 바뀔 때도 색 갱신되게 등록
		if not colorUpdaters[modName] then colorUpdaters[modName] = {} end
		table.insert(colorUpdaters[modName], updateColor)

		mBtn.MouseEnter:Connect(function()
			if not states[modName] then
				TweenService:Create(mBtn, TweenInfo.new(0.1), {BackgroundColor3 = THEME.Hover}):Play()
			end
		end)
		mBtn.MouseLeave:Connect(function()
			updateColor()
		end)

		mBtn.MouseButton1Click:Connect(function()
			states[modName] = not states[modName]
			updateColor()
			print("[HARUMAVAPE] " .. modName .. " = " .. tostring(states[modName]))
			autoSave()
		end)

		updateColor()
	end

	local height = 40 + #catData.modules * 30 + 10
	col.Size = UDim2.new(0, 210, 0, height)
	return col
end


-- ═══════════════════════════════════
-- 테마 편집 창
-- ═══════════════════════════════════
local themeWindow = Instance.new("Frame")
themeWindow.Size = UDim2.new(0, 260, 0, 300)
themeWindow.Position = UDim2.new(0, 220, 0, 0)
themeWindow.BackgroundColor3 = THEME.Background
themeWindow.BorderSizePixel = 0
themeWindow.Visible = false
themeWindow.Parent = screenGui
trackTheme(themeWindow, "Background")

local twCorner = Instance.new("UICorner")
twCorner.CornerRadius = UDim.new(0, 8)
twCorner.Parent = themeWindow

local twStroke = Instance.new("UIStroke")
twStroke.Color = THEME.Divider
twStroke.Thickness = 1
twStroke.Parent = themeWindow
trackTheme(twStroke, "Divider", "Color")

local twTitle = Instance.new("TextLabel")
twTitle.Size = UDim2.new(1, -20, 0, 30)
twTitle.Position = UDim2.new(0, 10, 0, 6)
twTitle.BackgroundTransparency = 1
twTitle.Text = "🎨 테마 설정"
twTitle.TextColor3 = THEME.Text
twTitle.TextSize = 14
twTitle.Font = Enum.Font.GothamBold
twTitle.TextXAlignment = Enum.TextXAlignment.Left
twTitle.Parent = themeWindow
trackTheme(twTitle, "Text", "TextColor3")

-- 프리셋 색상 버튼들
local presetRow = Instance.new("Frame")
presetRow.Size = UDim2.new(1, -20, 0, 28)
presetRow.Position = UDim2.new(0, 10, 0, 40)
presetRow.BackgroundTransparency = 1
presetRow.Parent = themeWindow

local presetLayout = Instance.new("UIListLayout")
presetLayout.FillDirection = Enum.FillDirection.Horizontal
presetLayout.Padding = UDim.new(0, 6)
presetLayout.Parent = presetRow

-- RGB 값 (슬라이더와 동기화)
local RGB = {R = 236, G = 80, B = 154}

-- 프리셋 클릭 → 색 적용
for i, preset in ipairs(PRESETS) do
	local pBtn = Instance.new("TextButton")
	pBtn.Size = UDim2.new(0, 34, 0, 28)
	pBtn.BackgroundColor3 = preset.accent
	pBtn.Text = ""
	pBtn.Parent = presetRow

	local pc = Instance.new("UICorner")
	pc.CornerRadius = UDim.new(0, 4)
	pc.Parent = pBtn

	pBtn.MouseButton1Click:Connect(function()
		THEME.Background = preset.bg
		THEME.Accent = preset.accent
		THEME.ModuleOn = preset.accent
		RGB.R = math.floor(preset.accent.R * 255)
		RGB.G = math.floor(preset.accent.G * 255)
		RGB.B = math.floor(preset.accent.B * 255)
		refreshAllColors()
		saveTheme()
	end)
end

-- RGB 슬라이더 3개 (R, G, B)
local sliderRefs = {}
for i, channel in ipairs({"R", "G", "B"}) do
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, -20, 0, 26)
	row.Position = UDim2.new(0, 10, 0, 78 + (i-1) * 32)
	row.BackgroundColor3 = THEME.Section
	row.Parent = themeWindow
	trackTheme(row, "Section")

	local rc = Instance.new("UICorner")
	rc.CornerRadius = UDim.new(0, 4)
	rc.Parent = row

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0, 18, 1, 0)
	lbl.Position = UDim2.new(0, 6, 0, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = channel
	lbl.TextColor3 = THEME.Text
	lbl.TextSize = 12
	lbl.Font = Enum.Font.GothamBold
	lbl.Parent = row
	trackTheme(lbl, "Text", "TextColor3")

	local track = Instance.new("TextButton")
	track.Size = UDim2.new(1, -80, 0, 6)
	track.Position = UDim2.new(0, 30, 0.5, -3)
	track.BackgroundColor3 = Color3.fromRGB(60, 60, 65)
	track.Text = ""
	track.AutoButtonColor = false
	track.Parent = row

	local fill = Instance.new("Frame")
	fill.Size = UDim2.new(0.5, 0, 1, 0)
	fill.BackgroundColor3 = THEME.Accent
	fill.BorderSizePixel = 0
	fill.Parent = track

	local fc = Instance.new("UICorner")
	fc.CornerRadius = UDim.new(0, 3)
	fc.Parent = fill

	local valLabel = Instance.new("TextLabel")
	valLabel.Size = UDim2.new(0, 34, 1, 0)
	valLabel.Position = UDim2.new(1, -38, 0, 0)
	valLabel.BackgroundTransparency = 1
	valLabel.Text = "128"
	valLabel.TextColor3 = THEME.TextDim
	valLabel.TextSize = 11
	valLabel.Font = Enum.Font.Gotham
	valLabel.Parent = row
	trackTheme(valLabel, "TextDim", "TextColor3")

	sliderRefs[channel] = {track = track, fill = fill, valLabel = valLabel}
end

-- 슬라이더 드래그 로직
for channel, s in pairs(sliderRefs) do
	local draggingSlider = false

	local function update(pos)
		local mouse = UserInputService:GetMouseLocation()
		local absPos = s.track.AbsolutePosition
		local absSize = s.track.AbsoluteSize.X
		if absSize <= 0 then return end
		local rel = math.clamp((mouse.X - absPos.X) / absSize, 0, 1)
		RGB[channel] = math.floor(rel * 255)
		s.fill.Size = UDim2.new(rel, 0, 1, 0)
		s.valLabel.Text = tostring(RGB[channel])
		THEME.Accent = Color3.fromRGB(RGB.R, RGB.G, RGB.B)
		THEME.ModuleOn = THEME.Accent
		refreshAllColors()
	end

	s.track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			draggingSlider = true
			update(input.Position)
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if draggingSlider and input.UserInputType == Enum.UserInputType.MouseMovement then
			update(input.Position)
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			draggingSlider = false
			saveTheme()
		end
	end)
end

-- RGB 슬라이더 초기값 설정 (저장된 테마 반영)
RGB.R = math.floor(THEME.Accent.R * 255)
RGB.G = math.floor(THEME.Accent.G * 255)
RGB.B = math.floor(THEME.Accent.B * 255)
for channel, s in pairs(sliderRefs) do
	local v = RGB[channel] / 255
	s.fill.Size = UDim2.new(v, 0, 1, 0)
	s.valLabel.Text = tostring(RGB[channel])
end

-- 색 저장 버튼
local saveThemeBtn = Instance.new("TextButton")
saveThemeBtn.Size = UDim2.new(1, -20, 0, 30)
saveThemeBtn.Position = UDim2.new(0, 10, 0, 182)
saveThemeBtn.BackgroundColor3 = THEME.Accent
saveThemeBtn.Text = "💾  이 색으로 저장"
saveThemeBtn.TextColor3 = Color3.new(1,1,1)
saveThemeBtn.TextSize = 12
saveThemeBtn.Font = Enum.Font.GothamBold
saveThemeBtn.Parent = themeWindow
trackTheme(saveThemeBtn, "Accent")

local sc = Instance.new("UICorner")
sc.CornerRadius = UDim.new(0, 5)
sc.Parent = saveThemeBtn

saveThemeBtn.MouseButton1Click:Connect(function()
	saveTheme()
	print("[HARUMAVAPE] 테마 저장됨")
end)


-- ═══════════════════════════════════
-- 프로필 창
-- ═══════════════════════════════════
local profileWindow = Instance.new("Frame")
profileWindow.Size = UDim2.new(0, 240, 0, 340)
profileWindow.Position = UDim2.new(0, 220, 0, 0)
profileWindow.BackgroundColor3 = THEME.Background
profileWindow.BorderSizePixel = 0
profileWindow.Visible = false
profileWindow.Parent = screenGui
trackTheme(profileWindow, "Background")

local pwCorner = Instance.new("UICorner")
pwCorner.CornerRadius = UDim.new(0, 8)
pwCorner.Parent = profileWindow

local pwStroke = Instance.new("UIStroke")
pwStroke.Color = THEME.Divider
pwStroke.Thickness = 1
pwStroke.Parent = profileWindow
trackTheme(pwStroke, "Divider", "Color")

local pwTitle = Instance.new("TextLabel")
pwTitle.Size = UDim2.new(1, -20, 0, 30)
pwTitle.Position = UDim2.new(0, 10, 0, 6)
pwTitle.BackgroundTransparency = 1
pwTitle.Text = "📁 프로필 관리"
pwTitle.TextColor3 = THEME.Text
pwTitle.TextSize = 14
pwTitle.Font = Enum.Font.GothamBold
pwTitle.TextXAlignment = Enum.TextXAlignment.Left
pwTitle.Parent = profileWindow
trackTheme(pwTitle, "Text", "TextColor3")

-- 이름 입력창
local nameBox = Instance.new("TextBox")
nameBox.Size = UDim2.new(1, -20, 0, 28)
nameBox.Position = UDim2.new(0, 10, 0, 40)
nameBox.BackgroundColor3 = THEME.Section
nameBox.PlaceholderText = "프로필 이름 입력..."
nameBox.Text = ""
nameBox.TextColor3 = THEME.Text
nameBox.TextSize = 12
nameBox.Font = Enum.Font.Gotham
nameBox.ClearTextOnFocus = false
nameBox.Parent = profileWindow
trackTheme(nameBox, "Section")

local nbCorner = Instance.new("UICorner")
nbCorner.CornerRadius = UDim.new(0, 5)
nbCorner.Parent = nameBox

-- 저장 버튼
local saveProfileBtn = Instance.new("TextButton")
saveProfileBtn.Size = UDim2.new(1, -20, 0, 28)
saveProfileBtn.Position = UDim2.new(0, 10, 0, 74)
saveProfileBtn.BackgroundColor3 = THEME.Accent
saveProfileBtn.Text = "💾  현재 상태 저장"
saveProfileBtn.TextColor3 = Color3.new(1,1,1)
saveProfileBtn.TextSize = 12
saveProfileBtn.Font = Enum.Font.GothamBold
saveProfileBtn.Parent = profileWindow
trackTheme(saveProfileBtn, "Accent")

local spc = Instance.new("UICorner")
spc.CornerRadius = UDim.new(0, 5)
spc.Parent = saveProfileBtn

-- 프로필 목록 (스크롤)
local profileList = Instance.new("ScrollingFrame")
profileList.Size = UDim2.new(1, -20, 1, -150)
profileList.Position = UDim2.new(0, 10, 0, 110)
profileList.BackgroundTransparency = 1
profileList.BorderSizePixel = 0
profileList.ScrollBarThickness = 2
profileList.AutomaticCanvasSize = Enum.AutomaticSize.Y
profileList.CanvasSize = UDim2.new(0, 0, 0, 0)
profileList.Parent = profileWindow

local plLayout = Instance.new("UIListLayout")
plLayout.Padding = UDim.new(0, 4)
plLayout.Parent = profileList

-- 프로필 목록 새로 그리기
local function refreshProfileList()
	for _, child in ipairs(profileList:GetChildren()) do
		if child:IsA("Frame") or child:IsA("TextButton") then
			child:Destroy()
		end
	end

	local profiles = listProfiles()
	for i, name in ipairs(profiles) do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 28)
		row.BackgroundColor3 = THEME.Section
		row.Parent = profileList
		trackTheme(row, "Section")
		row.LayoutOrder = i

		local rc = Instance.new("UICorner")
		rc.CornerRadius = UDim.new(0, 4)
		rc.Parent = row

		local rowLabel = Instance.new("TextButton")
		rowLabel.Size = UDim2.new(1, -30, 1, 0)
		rowLabel.BackgroundTransparency = 1
		rowLabel.Text = name
		rowLabel.TextColor3 = THEME.Text
		rowLabel.TextSize = 12
		rowLabel.Font = Enum.Font.Gotham
		rowLabel.TextXAlignment = Enum.TextXAlignment.Left
		rowLabel.Parent = row
		trackTheme(rowLabel, "Text", "TextColor3")

		rowLabel.MouseButton1Click:Connect(function()
			if loadProfile(name) then
				print("[HARUMAVAPE] 프로필 로드: " .. name)
			end
		end)

		local delBtn = Instance.new("TextButton")
		delBtn.Size = UDim2.new(0, 24, 1, 0)
		delBtn.Position = UDim2.new(1, -26, 0, 0)
		delBtn.BackgroundTransparency = 1
		delBtn.Text = "🗑"
		delBtn.TextColor3 = Color3.fromRGB(220, 90, 90)
		delBtn.TextSize = 12
		delBtn.Parent = row
		delBtn.MouseButton1Click:Connect(function()
			deleteProfile(name)
			refreshProfileList()
			print("[HARUMAVAPE] 프로필 삭제: " .. name)
		end)
	end
end

-- 저장 버튼 클릭
saveProfileBtn.MouseButton1Click:Connect(function()
	local name = nameBox.Text
	if name == "" then
		print("[HARUMAVAPE] 프로필 이름을 입력해")
		return
	end
	saveProfile(name)
	refreshProfileList()
	nameBox.Text = ""
	print("[HARUMAVAPE] 프로필 저장: " .. name)
end)


-- ═══════════════════════════════════
-- 카테고리 버튼 생성 + 클릭 연결
-- ═══════════════════════════════════
local function toggleCategory(catData)
	if openColumns[catData.name] then
		openColumns[catData.name]:Destroy()
		openColumns[catData.name] = nil
		return
	end

	closeAllColumns()

	local col = createColumn(catData, 0)
	openColumns[catData.name] = col
end

for i, catData in ipairs(DATA) do
	local btn = createCategory(catData, i)
	btn.MouseButton1Click:Connect(function()
		toggleCategory(catData)
	end)
end

-- MISC 라벨
local miscLabel = Instance.new("TextLabel")
miscLabel.Size = UDim2.new(1, 0, 0, 20)
miscLabel.BackgroundTransparency = 1
miscLabel.Text = "MISC"
miscLabel.TextColor3 = THEME.TextDim
miscLabel.TextSize = 10
miscLabel.Font = Enum.Font.GothamBold
miscLabel.TextXAlignment = Enum.TextXAlignment.Left
miscLabel.LayoutOrder = 50
miscLabel.Parent = listFrame
trackTheme(miscLabel, "TextDim", "TextColor3")

-- MISC 카테고리 (Friends, Profiles, Targets)
for i, name in ipairs(MISC) do
	local data = {name = name, icon = "·", modules = {}}
	local btn = createCategory(data, 50 + i)

	btn.MouseButton1Click:Connect(function()
		if name == "Profiles" then
			themeWindow.Visible = false
			profileWindow.Visible = not profileWindow.Visible
			if profileWindow.Visible then
				refreshProfileList()
			end
		else
			print("[HARUMAVAPE] " .. name .. " 클릭")
		end
	end)

	if name == "Profiles" then
		local badge = Instance.new("TextLabel")
		badge.Size = UDim2.new(0, 46, 0, 16)
		badge.Position = UDim2.new(1, -58, 0.5, -8)
		badge.BackgroundColor3 = Color3.fromRGB(40, 40, 46)
		badge.Text = "default"
		badge.TextColor3 = THEME.TextDim
		badge.TextSize = 9
		badge.Font = Enum.Font.Gotham
		badge.Parent = btn

		local bCorner = Instance.new("UICorner")
		bCorner.CornerRadius = UDim.new(0, 4)
		bCorner.Parent = badge
	end
end

-- ⚙ 버튼 → 테마 창 토글
settingsBtn.MouseButton1Click:Connect(function()
	profileWindow.Visible = false
	themeWindow.Visible = not themeWindow.Visible
end)

-- ═══════════════════════════════════
-- 우측 Shift로 메뉴 토글
-- ═══════════════════════════════════
UserInputService.InputBegan:Connect(function(input, gp)
	if gp then return end
	if input.KeyCode == Enum.KeyCode.RightShift then
		local vis = not mainFrame.Visible
		mainFrame.Visible = vis
		columnsHolder.Visible = vis
		if not vis then
			themeWindow.Visible = false
			profileWindow.Visible = false
		end
	end
end)

-- ═══════════════════════════════════
-- 드래그
-- ═══════════════════════════════════
local dragging = false
local dragStart, startPos

mainFrame.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		dragging = true
		dragStart = input.Position
		startPos = mainFrame.Position
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
		local delta = input.Position - dragStart
		mainFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		local baseX = mainFrame.Position.X.Offset
		local baseY = mainFrame.Position.Y.Offset
		columnsHolder.Position = UDim2.new(0, baseX + 215, 0, baseY)
		themeWindow.Position = UDim2.new(0, baseX + 220, 0, baseY)
		profileWindow.Position = UDim2.new(0, baseX + 220, 0, baseY)
	end
end)

UserInputService.InputEnded:Connect(function()
	dragging = false
end)

-- 시작 시 저장된 색 적용
refreshAllColors()

print("[HARUMAVAPE] 로드 완료. 우측 Shift로 토글")
