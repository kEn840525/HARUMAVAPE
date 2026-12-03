--═══════════════════════════════════════════════════════════
-- HARUMAVAPE v4.8 — 버그픽스 통합본 (4조각 합침)
--   PART 1   : 유틸 · 아이콘 · GUI 뼈대
--   PART 2   : UI 빌드 (패널/행/검색)
--   PART 3-1 : 엔진 (스캐너/모듈로더/토글/프로필 로직)
--   PART 3-2 : 프로필창 / 설정창 / 메인 루프 / 정리
-- ⚠ main.lua 내용 전부 지우고 4조각 순서대로 붙인 후 커밋
--═══════════════════════════════════════════════════════════

local VERSION = "4.8"

----------------------------------------------------------------
-- 서비스 / 환경
----------------------------------------------------------------
local RunService = game:GetService("RunService")
local UIS  = game:GetService("UserInputService")
local TSvc = game:GetService("TweenService")
local HS   = game:GetService("HttpService")
local Players = game:GetService("Players")
local LP = Players.LocalPlayer

if not loadstring then
  warn("[HARUMAVAPE] 이 실행자는 loadstring 미지원 - 모듈 로드 불가 (GUI만 표시됨)")
end

local guiParent
do
  local ok, h = pcall(function() return gethui and gethui() end)
  if ok and h then
    guiParent = h
  else
    local ok2, cg = pcall(function() return game:GetService("CoreGui") end)
    guiParent = (ok2 and cg) or LP:WaitForChild("PlayerGui")
  end
end

-- 파일시스템 테스트 (루트에 임시파일 → 폴더 유무 무관 판정)
local fsOK, wf, rf, isf, mkf = false, nil, nil, nil, nil
do
  local ok = pcall(function()
    writefile("harumavape_fs.tmp", "1")
    delfile("harumavape_fs.tmp")
  end)
  if ok then
    fsOK = true
    wf, rf, isf, mkf = writefile, readfile, isfile, makefolder
    pcall(mkf, "harumavape")
  end
end

local URL        = "https://raw.githubusercontent.com/kEn840525/HARUMAVAPE/main/"
local MODULE_URL = URL .. "modules/"

local function httpGet(url)
  local ok, res = pcall(function() return game:HttpGet(url) end)
  if ok and type(res) == "string" and #res > 0 then return res end
  return nil
end

-- 연결 정리소 (GUI 파괴 시 전부 disconnect)
local ALL_CONNS = {}
local function conn(c)
  ALL_CONNS[#ALL_CONNS + 1] = c
  return c
end

----------------------------------------------------------------
-- 색 / 헬퍼
----------------------------------------------------------------
local C = {
  BG     = Color3.fromRGB(15, 15, 18),
  Panel  = Color3.fromRGB(10, 10, 10),
  Row    = Color3.fromRGB(17, 17, 17),
  RowOn  = Color3.fromRGB(34, 34, 34),
  CatRow = Color3.fromRGB(12, 12, 12),
  Div    = Color3.fromRGB(30, 30, 30),
  White  = Color3.fromRGB(255, 255, 255),
  Text   = Color3.fromRGB(218, 218, 224),
  Dim    = Color3.fromRGB(128, 128, 128),
  Faint  = Color3.fromRGB(92, 92, 100),
  Mid    = Color3.fromRGB(135, 135, 135),
}

local function new(class, props, par)
  local o = Instance.new(class)
  for k, v in pairs(props) do o[k] = v end
  if par then o.Parent = par end
  return o
end

local function round(o, r)
  new("UICorner", { CornerRadius = UDim.new(0, r) }, o)
end

local function stroke(o, col, tr, th)
  return new("UIStroke", {
    Color = col or C.White,
    Transparency = tr or 0.93,
    Thickness = th or 1,
  }, o)
end

local GOTHAM = "rbxasset://fonts/families/GothamSSm.json"
local F  = Font.new(GOTHAM, Enum.FontWeight.Bold)
local FM = Font.new(GOTHAM, Enum.FontWeight.Medium)
local FMONO = (function()
  local ok, f = pcall(Font.new, "rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Bold)
  return ok and f or F
end)()

-- 텍스트 (align: nil=좌, "c"=중앙, "r"=오른쪽 / weight: "semi","mono")
local function T(par, str, x, cy, size, col, weight, align)
  local ax = (align == "c" and 0.5) or (align == "r" and 1) or 0
  local w = (align == "r") and math.max(x - 2, 10) or 260
  return new("TextLabel", {
    BackgroundTransparency = 1,
    Text = str,
    FontFace = (weight == "semi" and FM) or (weight == "mono" and FMONO) or F,
    TextSize = size or 13,
    TextColor3 = col or C.Text,
    AnchorPoint = Vector2.new(ax, 0.5),
    Position = UDim2.new(0, x, 0, cy),
    Size = UDim2.new(0, w, 0, (size or 13) + 6),
    TextXAlignment = (align == "c" and Enum.TextXAlignment.Center)
      or (align == "r" and Enum.TextXAlignment.Right)
      or Enum.TextXAlignment.Left,
  }, par)
end

-- 작은 글리프 (× › ··· 등)
local function glyph(par, str, x, cy, size, col, rot)
  return new("TextLabel", {
    BackgroundTransparency = 1, Text = str, FontFace = F,
    TextSize = size or 13, TextColor3 = col or C.Dim,
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.new(0, x, 0, cy),
    Size = UDim2.new(0, (size or 13) + 8, 0, (size or 13) + 8),
    Rotation = rot or 0,
  }, par)
end

----------------------------------------------------------------
-- 아이콘 (프레임 심볼 조합)
----------------------------------------------------------------
local function icon(par, kind, x, cy, s, col)
  s = s or 14
  col = col or C.Dim
  local h = new("Frame", {
    BackgroundTransparency = 1,
    Position = UDim2.new(0, x, 0, cy),
    AnchorPoint = Vector2.new(0, 0.5),
    Size = UDim2.new(0, s, 0, s),
  }, par)
  local function fr(w, hh, rot, ox, oy, fill, r)
    local f = new("Frame", {
      BackgroundColor3 = col, BorderSizePixel = 0,
      BackgroundTransparency = fill and 0 or 1,
      Size = UDim2.new(0, math.max(w, 1), 0, math.max(hh, 1)),
      Position = UDim2.new(0.5, ox or 0, 0.5, oy or 0),
      AnchorPoint = Vector2.new(0.5, 0.5),
      Rotation = rot or 0,
    }, h)
    if r then round(f, r) end
    if not fill then stroke(f, col, 0) end
    return f
  end
  local m = s / 2
  if kind == "sword" then
    fr(2, s * 0.95, 45)
    fr(s * 0.5, 2, 135, 0, -m * 0.3)
    fr(3, 3, 0, 0, m * 0.42, true, 1)
  elseif kind == "gem" then
    fr(s * 0.62, s * 0.62, 45, 0, 0, true, 1)
  elseif kind == "eye" then
    fr(s * 0.82, s * 0.82, 0, 0, 0, false)
    fr(s * 0.28, s * 0.28, 0, 0, 0, true, 99)
  elseif kind == "bed" then
    fr(s * 0.9, s * 0.34, 0, 0, m * 0.1, true, 1)
    fr(2, s * 0.5, 0, -s * 0.42, -m * 0.08, true)
    fr(2, s * 0.5, 0,  s * 0.42, -m * 0.08, true)
  elseif kind == "drop" then
    fr(2, s * 0.9, 45)
    fr(s * 0.26, s * 0.26, 45, s * 0.3, s * 0.3, true, 1)
  elseif kind == "bolt" then
    fr(s * 0.26, s * 0.6,  30, -s * 0.14, -m * 0.18, true, 1)
    fr(s * 0.26, s * 0.6, -30,  s * 0.14,  m * 0.18, true, 1)
  elseif kind == "users" then
    fr(s * 0.44, s * 0.44, 0, 0, -m * 0.2, false)
    local sh = fr(s * 0.66, s * 0.34, 0, 0, m * 0.32, false)
    round(sh, math.max(2, s * 0.16))
  elseif kind == "target" then
    fr(s * 0.85, s * 0.85, 0, 0, 0, false)
    fr(s * 0.26, s * 0.26, 0, 0, 0, true, 99)
  elseif kind == "logo" then
    fr(s * 0.72, s * 0.72, 45, 0, 0, false)
    fr(s * 0.22, s * 0.22, 45, 0, 0, true, 1)
  end
  return h
end

----------------------------------------------------------------
-- GUI 뼈대 — 좀비 GUI 정리 (gethui/CoreGui/PlayerGui 전부 훑음)
----------------------------------------------------------------
do
  local parents = {}
  local okH, h = pcall(function() return gethui and gethui() end)
  if okH and h then parents[#parents + 1] = h end
  pcall(function() parents[#parents + 1] = game:GetService("CoreGui") end)
  parents[#parents + 1] = LP:WaitForChild("PlayerGui")
  for _, par in ipairs(parents) do
    for _, g in ipairs(par:GetChildren()) do
      if g:IsA("ScreenGui") and g.Name == "HARUMAVAPE" then
        pcall(function() g:Destroy() end)
      end
    end
  end
end

local gui = new("ScreenGui", {
  Name = "HARUMAVAPE", ResetOnSpawn = false,
  IgnoreGuiInset = true, DisplayOrder = 999,
  ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
do
  local ok = pcall(function() gui.Parent = guiParent end)
  if not ok then gui.Parent = LP:WaitForChild("PlayerGui") end
end

local VW, VH = 1840, 540
local root = new("Frame", {
  BackgroundTransparency = 1,
  AnchorPoint = Vector2.new(0.5, 0.5),
  Position = UDim2.new(0.5, 0, 0.5, 0),
  Size = UDim2.new(0, VW, 0, VH),
}, gui)
local scale = new("UIScale", {}, root)

local function fit()
  local v = gui.AbsoluteSize
  if v.X <= 1 or v.Y <= 1 then return end
  local f = math.min(v.X / VW, v.Y / VH)
  scale.Scale = math.clamp(math.min(f, f ^ 0.75), 0.2, 1.6)
end
fit()
conn(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit))

local function clampPos(p)
  p.Position = UDim2.new(0,
    math.clamp(p.Position.X.Offset, 8, VW - 256),
    0, math.clamp(p.Position.Y.Offset, 8, VH - 50))
end

-- 드래그 (PC + 모바일 터치)
local function draggable(handle, frame)
  handle.InputBegan:Connect(function(inp)
    if inp.UserInputType ~= Enum.UserInputType.MouseButton1
      and inp.UserInputType ~= Enum.UserInputType.Touch then return end
    local start = Vector2.new(inp.Position.X, inp.Position.Y)
    local sp = frame.Position
    local mv
    mv = UIS.InputChanged:Connect(function(e)
      if e.UserInputType == Enum.UserInputType.MouseMovement
        or e.UserInputType == Enum.UserInputType.Touch then
        local d = Vector2.new(e.Position.X, e.Position.Y) - start
        frame.Position = UDim2.new(0,
          sp.X.Offset + d.X / scale.Scale,
          0, sp.Y.Offset + d.Y / scale.Scale)
        clampPos(frame)
      end
    end)
    local up
    up = UIS.InputEnded:Connect(function(e)
      if e.UserInputType == Enum.UserInputType.MouseButton1
        or e.UserInputType == Enum.UserInputType.Touch then
        mv:Disconnect()
        up:Disconnect()
      end
    end)
    ALL_CONNS[#ALL_CONNS + 1] = mv
    ALL_CONNS[#ALL_CONNS + 1] = up
  end)
end

local uiVisible = true
local function toggleUI()
  uiVisible = not uiVisible
  root.Visible = uiVisible
end

conn(UIS.InputBegan:Connect(function(inp, gp)
  if inp.KeyCode == Enum.KeyCode.RightShift and not gp then
    toggleUI()
  end
end))

----------------------------------------------------------------
-- UI↔엔진 공용 상태
----------------------------------------------------------------
local App = {}  -- toggleModule/setOpen/search/openProfiles/openSettings/restoreProfile/panicAll
local UI = {
  panels       = {},  -- key → panel Frame
  catRows      = {},  -- key → {row, chev, c1, c2}
  rowPaint     = {},  -- "cat/Name" → paint fn
  rows         = {},  -- "cat/Name" → row TextButton
  open         = {},  -- key → bool
  panelContent = {},  -- key → content Frame
  folded       = {},  -- key → bool
  searchBox    = nil,
}

--═══════════════════════════════════════════════════════════
-- [PART 1 끝] — 바로 아래에 PART 2를 이어서 붙여넣기
--═══════════════════════════════════════════════════════════
----------------------------------------------------------------
-- [PART 2/4] UI 빌드 — 카테고리 / 모듈 패널 / 검색
----------------------------------------------------------------
local MR, RH = 40, 36

local CATS = {
  { key = "combat",      icon = "sword",  items = {
    "AutoClicker","KillAura","AimAssist","SmartAim","GuaranteedShoot",
    "AutoShoot","Reach","Hitbox","LegitAntiHit","DamageBoost" } },
  { key = "blatant",     icon = "target", items = {
    "Nuker","FastBreak","FastPlace","ShopTierBypass","PhaseMine",
    "FireballClutch","AutoClutch","AutoPearl","CannonBreaker" } },
  { key = "render",      icon = "eye",    items = {
    "ESP","TargetHUD","KitRender","Minimap","BdScanner",
    "MiningHighlight","CrosshairCustomizer","FontChanger","OutlineColor" } },
  { key = "bed",         icon = "bed",    items = {
    "AutoPatch","AutoBedProtect","BridgeAssist" } },
  { key = "utility",     icon = "drop",   items = {
    "BackTrackAlert","PearlAlert","AutoTool","AutoSteal","StaffDetector",
    "PurchaseTracker","SafeFall","StreamProof" } },
  { key = "performance", icon = "bolt",   items = {
    "FPSBooster","AntiGhostHit","Panic","DebugPanel" } },
}

-- 클램프 교체: 패널별 실제 높이 반영 (파트1 clampPos를 upvalue로 공유)
local PANELOFF = setmetatable({}, { __mode = "k" })
clampPos = function(p)
  local h = PANELOFF[p] or 41
  p.Position = UDim2.new(0,
    math.clamp(p.Position.X.Offset, 8, VW - 256),
    0, math.clamp(p.Position.Y.Offset, 8, VH - h - 4))
end

-- 패널 크기 재계산 (검색 필터/접기 모두 이걸 경유 — 보이는 행 수 기준)
local function resizePanel(key)
  local p = UI.panels[key]
  if not p then return end
  local d
  for _, dd in ipairs(CATS) do
    if dd.key == key then d = dd break end
  end
  if not d then return end
  local n = 0
  for _, nm in ipairs(d.items) do
    local r = UI.rows[key .. "/" .. nm]
    if r and r.Visible then n = n + 1 end
  end
  p.Size = UDim2.new(0, 246, 0, UI.folded[key] and 41 or (41 + 9 + n * MR))
  local c = UI.panelContent[key]
  if c then c.Size = UDim2.new(0, 246, 0, 9 + n * MR) end
end

----------------------------------------------------------------
-- 메인 패널
----------------------------------------------------------------
local MAINH = 493
local main = new("Frame", {
  BackgroundColor3 = C.Panel, BorderSizePixel = 0,
  Position = UDim2.new(0, 17, 0, 17), Size = UDim2.new(0, 246, 0, MAINH),
  ClipsDescendants = true,
}, root)
round(main, 8)
stroke(main, C.White, 0.93)
PANELOFF[main] = MAINH

local mhd = new("Frame", { BackgroundColor3 = C.Panel, BorderSizePixel = 0, Size = UDim2.new(0, 246, 0, 40) }, main)
icon(mhd, "logo", 22, 21, 20, Color3.fromRGB(215, 215, 215))
T(mhd, "harumavape", 40, 21, 14, C.White)
local mChev = glyph(mhd, "›", 228, 20, 15, C.Mid, -90)
new("Frame", { BackgroundColor3 = C.Div, BorderSizePixel = 0, Position = UDim2.new(0, 0, 0, 40), Size = UDim2.new(0, 246, 0, 1) }, main)
draggable(mhd, main)

local mFolded = false
local mBtn = new("TextButton", { BackgroundTransparency = 1, Text = "", Position = UDim2.new(0, 210, 0, 0), Size = UDim2.new(0, 36, 0, 40) }, mhd)
mBtn.MouseButton1Click:Connect(function()
  mFolded = not mFolded
  TSvc:Create(main, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
    { Size = UDim2.new(0, 246, 0, mFolded and 41 or MAINH) }):Play()
  mChev.Rotation = mFolded and 90 or -90
end)
mBtn.MouseEnter:Connect(function() mChev.TextColor3 = C.White end)
mBtn.MouseLeave:Connect(function() mChev.TextColor3 = C.Mid end)

----------------------------------------------------------------
-- 검색창 (진짜 TextBox)
----------------------------------------------------------------
local sf = new("Frame", { BackgroundColor3 = C.Panel, BorderSizePixel = 0, Position = UDim2.new(0, 6, 0, 49), Size = UDim2.new(0, 234, 0, 29) }, main)
round(sf, 6)
stroke(sf, C.Div, 0.6)
local searchBox = new("TextBox", {
  BackgroundTransparency = 1, ClearTextOnFocus = false, Text = "",
  PlaceholderText = "search modules", PlaceholderColor3 = C.Faint,
  FontFace = FM, TextSize = 12, TextColor3 = C.White,
  TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
  ClipsDescendants = true,
  Position = UDim2.new(0, 10, 0, 0), Size = UDim2.new(0, 190, 0, 29),
}, sf)
UI.searchBox = searchBox
local sbg = new("Frame", { BackgroundColor3 = Color3.fromRGB(20, 20, 20), BorderSizePixel = 0, Position = UDim2.new(0, 208, 0, 6), Size = UDim2.new(0, 17, 0, 17) }, sf)
round(sbg, 4)
T(sbg, "/", 8.5, 9, 10, C.Mid, nil, "c")

----------------------------------------------------------------
-- 카테고리 행 (클릭 → 패널 open/close)
----------------------------------------------------------------
T(main, "categories", 8, 98, 10, C.Mid)
local catTop = 113

local function paintCat(key, on)
  local cr = UI.catRows[key]
  if not cr then return end
  cr.row.BackgroundColor3 = on and C.RowOn or C.CatRow
  cr.chev.Rotation = on and 90 or 0
  cr.chev.TextColor3 = on and Color3.fromRGB(215, 215, 215) or Color3.fromRGB(95, 95, 95)
  cr.c1.Visible = on
  cr.c2.Visible = on
end
UI.paintCat = paintCat

for i, def in ipairs(CATS) do
  local row = new("TextButton", {
    BackgroundColor3 = C.CatRow, BorderSizePixel = 0, AutoButtonColor = false, Text = "",
    Position = UDim2.new(0, 6, 0, catTop + (i - 1) * RH), Size = UDim2.new(0, 234, 0, RH),
  }, main)
  round(row, 6)
  local c1 = new("Frame", { BackgroundColor3 = C.RowOn, BorderSizePixel = 0, Visible = false, Position = UDim2.new(0, 0, 0, -8), Size = UDim2.new(1, 0, 0, 8) }, row)
  local c2 = new("Frame", { BackgroundColor3 = C.RowOn, BorderSizePixel = 0, Visible = false, Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 8) }, row)
  icon(row, def.icon, 17, RH / 2, 14, C.Mid)
  T(row, def.key, 34, RH / 2, 14, C.White)
  local chev = glyph(row, "›", 222, RH / 2, 13, Color3.fromRGB(95, 95, 95))
  UI.catRows[def.key] = { row = row, chev = chev, c1 = c1, c2 = c2 }
  row.MouseEnter:Connect(function()
    if not UI.open[def.key] then row.BackgroundColor3 = Color3.fromRGB(19, 19, 19) end
  end)
  row.MouseLeave:Connect(function()
    if not UI.open[def.key] then row.BackgroundColor3 = C.CatRow end
  end)
  row.MouseButton1Click:Connect(function()
    if App.setOpen then App.setOpen(def.key, not UI.open[def.key]) end
  end)
end

----------------------------------------------------------------
-- lists (profiles 행) / settings 영역
----------------------------------------------------------------
local L = catTop + #CATS * RH + 16
T(main, "lists", 8, L, 10, C.Mid)

local prow = new("TextButton", {
  BackgroundColor3 = C.CatRow, BorderSizePixel = 0, AutoButtonColor = false, Text = "",
  Position = UDim2.new(0, 6, 0, L + 12), Size = UDim2.new(0, 234, 0, RH),
}, main)
round(prow, 6)
icon(prow, "users", 17, RH / 2, 14, C.Mid)
T(prow, "profiles", 34, RH / 2, 14, C.White)
glyph(prow, "›", 222, RH / 2, 13, Color3.fromRGB(95, 95, 95))
prow.MouseEnter:Connect(function() prow.BackgroundColor3 = Color3.fromRGB(19, 19, 19) end)
prow.MouseLeave:Connect(function() prow.BackgroundColor3 = C.CatRow end)
prow.MouseButton1Click:Connect(function()
  if App.openProfiles then App.openProfiles() end
end)

local S = L + 28 + RH
T(main, "settings", 8, S, 10, C.Mid)
glyph(main, "·", 18, S + 28, 14, Color3.fromRGB(110, 110, 110))
T(main, "autosave", 31, S + 28, 12, C.Dim)
local rBtn = new("TextButton", {
  BackgroundTransparency = 1, Text = "restore", FontFace = FM, TextSize = 11,
  TextColor3 = C.Mid, TextXAlignment = Enum.TextXAlignment.Right, AutoButtonColor = false,
  Position = UDim2.new(0, 198, 0, S + 16), Size = UDim2.new(0, 42, 0, 24),
}, main)
rBtn.MouseEnter:Connect(function() rBtn.TextColor3 = C.White end)
rBtn.MouseLeave:Connect(function() rBtn.TextColor3 = C.Mid end)
rBtn.MouseButton1Click:Connect(function()
  if App.restoreProfile then App.restoreProfile() end
end)
T(main, "native ·", 15, S + 64, 10, C.Mid)
local kb = new("Frame", { BackgroundColor3 = Color3.fromRGB(20, 20, 20), BorderSizePixel = 0, Position = UDim2.new(0, 58, 0, S + 56), Size = UDim2.new(0, 49, 0, 17) }, main)
round(kb, 4)
T(kb, "rshift", 24, 8, 9, C.Mid, "mono", "c")

function App.setOpen(key, on)
  on = on == true
  UI.open[key] = on
  UI.paintCat(key, on)
  local p = UI.panels[key]
  if p then
    p.Visible = on
    if on then clampPos(p) end
  end
end

----------------------------------------------------------------
-- 모듈 패널 6개 (행 = 실제 모듈 토글, 케밥 = 설정창)
----------------------------------------------------------------
local XPOS = { 277, 537, 797, 1057, 1317, 1577 }
for i, def in ipairs(CATS) do
  local items = def.items
  local contentH = 5 + #items * MR + 4
  local fullH = 41 + contentH
  local p = new("Frame", {
    BackgroundColor3 = C.Panel, BorderSizePixel = 0, Visible = false,
    Position = UDim2.new(0, XPOS[i], 0, 17), Size = UDim2.new(0, 246, 0, fullH),
    ClipsDescendants = true,
  }, root)
  round(p, 8)
  stroke(p, C.White, 0.93)
  PANELOFF[p] = fullH
  UI.panels[def.key] = p

  local hd = new("Frame", { BackgroundColor3 = C.Panel, BorderSizePixel = 0, Size = UDim2.new(0, 246, 0, 40) }, p)
  icon(hd, def.icon, 21, 21, 15, Color3.fromRGB(226, 226, 226))
  T(hd, def.key, 34, 20, 14, C.White)
  T(hd, tostring(#items), 186, 20, 11, C.Faint, nil, "r")
  local chev = glyph(hd, "›", 200, 20, 15, C.Mid, -90)
  local xg = glyph(hd, "×", 230, 20, 14, C.Dim)
  new("Frame", { BackgroundColor3 = C.Div, BorderSizePixel = 0, Position = UDim2.new(0, 0, 0, 40), Size = UDim2.new(0, 246, 0, 1) }, p)
  draggable(hd, p)

  local folded = false
  local foldBtn = new("TextButton", { BackgroundTransparency = 1, Text = "", Position = UDim2.new(0, 186, 0, 0), Size = UDim2.new(0, 28, 0, 40) }, hd)
  local closeBtn = new("TextButton", { BackgroundTransparency = 1, Text = "", Position = UDim2.new(0, 216, 0, 0), Size = UDim2.new(0, 28, 0, 40) }, hd)
  closeBtn.MouseButton1Click:Connect(function()
    if App.setOpen then App.setOpen(def.key, false) end
  end)
  closeBtn.MouseEnter:Connect(function() xg.TextColor3 = C.White end)
  closeBtn.MouseLeave:Connect(function() xg.TextColor3 = C.Dim end)
  foldBtn.MouseButton1Click:Connect(function()
    folded = not folded
    UI.folded[def.key] = folded
    local n = 0
    for _, nm in ipairs(items) do
      local r = UI.rows[def.key .. "/" .. nm]
      if r and r.Visible then n = n + 1 end
    end
    local target = folded and 41 or (41 + 9 + n * MR)
    TSvc:Create(p, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
      { Size = UDim2.new(0, 246, 0, target) }):Play()
    chev.Rotation = folded and 90 or -90
  end)
  foldBtn.MouseEnter:Connect(function() chev.TextColor3 = C.White end)
  foldBtn.MouseLeave:Connect(function() chev.TextColor3 = C.Mid end)

  local content = new("Frame", { BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.new(0, 0, 0, 41), Size = UDim2.new(0, 246, 0, contentH) }, p)
  UI.panelContent[def.key] = content
  UI.folded[def.key] = false

  for j, name in ipairs(items) do
    local key = def.key .. "/" .. name
    local row = new("TextButton", {
      BackgroundColor3 = C.Row, BorderSizePixel = 0, AutoButtonColor = false, Text = "",
      Position = UDim2.new(0, 0, 0, 5 + (j - 1) * MR), Size = UDim2.new(0, 246, 0, MR),
    }, content)
    row.LayoutOrder = j
    local ov = new("Frame", { BackgroundColor3 = C.RowOn, BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, 0, 1, 0) }, row)
    local bar = new("Frame", { BackgroundColor3 = C.White, BorderSizePixel = 0, Visible = false, Position = UDim2.new(0, 0, 0, (MR - 18) / 2), Size = UDim2.new(0, 2, 0, 18) }, row)
    round(bar, 1)
    local pin = glyph(row, "·", 21, MR / 2, 13, Color3.fromRGB(122, 122, 122))
    T(row, name, 36, MR / 2, 13, C.White, "semi")
    local kebab = new("TextButton", {
      BackgroundTransparency = 1, Text = "···", FontFace = F, TextSize = 16,
      TextColor3 = Color3.fromRGB(190, 190, 190), AutoButtonColor = false,
      Position = UDim2.new(0, 212, 0, (MR - 24) / 2), Size = UDim2.new(0, 26, 0, 24),
    }, row)
    kebab.ZIndex = 3
    kebab.MouseEnter:Connect(function() kebab.TextColor3 = C.White end)
    kebab.MouseLeave:Connect(function() kebab.TextColor3 = Color3.fromRGB(190, 190, 190) end)

    local on, hov = false, false
    local function paint(v)
      on = v == true
      bar.Visible = on
      pin.TextColor3 = on and C.White or Color3.fromRGB(122, 122, 122)
      ov.BackgroundTransparency = (on or hov) and 0 or 1
    end
    UI.rowPaint[key] = paint
    UI.rows[key] = row
    paint(false)

    row.MouseEnter:Connect(function()
      hov = true
      if not on then TSvc:Create(ov, TweenInfo.new(0.12), { BackgroundTransparency = 0 }):Play() end
    end)
    row.MouseLeave:Connect(function()
      hov = false
      if not on then TSvc:Create(ov, TweenInfo.new(0.12), { BackgroundTransparency = 1 }):Play() end
    end)
    row.MouseButton1Click:Connect(function()
      if App.toggleModule then App.toggleModule(def.key, name) end
    end)
    kebab.MouseButton1Click:Connect(function()
      if App.openSettings then App.openSettings(def.key, name) end
    end)
  end
end

----------------------------------------------------------------
-- 검색 필터 (6개 컬럼 전체, 지우면 원래 열림상태 복구, / 키 포커스)
----------------------------------------------------------------
local snapOpen = nil
local function applySearch(txt)
  txt = (txt or ""):lower()
  if txt ~= "" then
    if not snapOpen then
      snapOpen = {}
      for k, v in pairs(UI.open) do snapOpen[k] = v end
      for _, d in ipairs(CATS) do
        if not UI.open[d.key] then App.setOpen(d.key, true) end
      end
    end
  elseif snapOpen then
    for _, d in ipairs(CATS) do
      App.setOpen(d.key, snapOpen[d.key] == true)
    end
    snapOpen = nil
  end
  for key, row in pairs(UI.rows) do
    local nm = key:match("/(.+)$")
    row.Visible = (txt == "") or (nm ~= nil and nm:lower():find(txt, 1, true) ~= nil)
  end
  for _, d in ipairs(CATS) do
    resizePanel(d.key)
  end
end
App.search = applySearch

searchBox:GetPropertyChangedSignal("Text"):Connect(function()
  applySearch(searchBox.Text)
end)
conn(UIS.InputBegan:Connect(function(inp, gp)
  if gp then return end
  if inp.KeyCode == Enum.KeyCode.Slash and not UIS:GetFocusedTextBox() then
    searchBox:CaptureFocus()
  end
end))

--═══════════════════════════════════════════════════════════
-- [PART 2 끝] — 바로 아래에 PART 3-1을 이어서 붙여넣기
--═══════════════════════════════════════════════════════════
----------------------------------------------------------------
-- [PART 3-1/4] 엔진 — 스캐너 / 모듈 로더 / 토글 / 프로필 로직
----------------------------------------------------------------
C.Accent = Color3.fromRGB(236, 80, 154)

----------------------------------------------------------------
-- 스캐너 (공유 state — 모듈들이 소비)
----------------------------------------------------------------
local Scanner = {}
local ST = { players = {}, enemies = {}, nearest = nil, beds = {}, pickups = {}, myPos = Vector3.zero, tick = 0 }
Scanner.state = ST

local bedsDirty = false
local slowAcc = 0

-- 베드 이름 정밀 필터 ("Bedrock" 오탐 제거)
local function bedName(nm)
  if nm:find("bedrock") then return false end
  return nm == "bed"
    or nm:match("^bed%d") ~= nil
    or nm:match("^bed_") ~= nil
    or nm:find("%f[%w]bed%f[%W]") ~= nil
end

local function rebuildBeds()
  local list = {}
  pcall(function()
    for _, d in ipairs(workspace:GetDescendants()) do
      local n = d.Name:lower()
      if bedName(n) and (d:IsA("BasePart") or d:IsA("Model")) then
        local pos = nil
        if d:IsA("BasePart") then
          pos = d.Position
        else
          local pp = d.PrimaryPart or d:FindFirstChildWhichIsA("BasePart")
          pos = pp and pp.Position or nil
        end
        if pos then list[#list + 1] = { inst = d, pos = pos } end
      end
    end
  end)
  ST.beds = list
end

conn(workspace.DescendantAdded:Connect(function(d)
  local n = (d.Name or ""):lower()
  if bedName(n) then
    bedsDirty = true
  elseif n:find("pickup") then
    ST.pickups[#ST.pickups + 1] = d
  end
end))
conn(workspace.DescendantRemoving:Connect(function(d)
  if (d.Name or ""):lower():find("pickup") then
    for i = #ST.pickups, 1, -1 do
      if ST.pickups[i] == d then table.remove(ST.pickups, i) end
    end
  end
end))

function Scanner.scan(dt)
  ST.tick = ST.tick + 1
  local ch = LP.Character
  local myRoot = ch and ch:FindFirstChild("HumanoidRootPart")
  if myRoot then ST.myPos = myRoot.Position end
  local list = {}
  for _, p in ipairs(Players:GetPlayers()) do
    if p ~= LP then
      local c = p.Character
      local r = c and c:FindFirstChild("HumanoidRootPart")
      local h = c and c:FindFirstChildOfClass("Humanoid")
      if r and h and h.Health > 0 then
        list[#list + 1] = {
          player = p, char = c, root = r, hum = h,
          pos = r.Position, dist = (r.Position - ST.myPos).Magnitude,
          sameTeam = (LP.Team ~= nil and p.Team == LP.Team),
        }
      end
    end
  end
  table.sort(list, function(a, b) return a.dist < b.dist end)
  ST.players = list
  local en = {}
  for _, e in ipairs(list) do
    if not e.sameTeam then en[#en + 1] = e end
  end
  ST.enemies = en
  ST.nearest = en[1]
  slowAcc = slowAcc + dt
  if slowAcc >= 5 or bedsDirty then
    slowAcc = 0
    bedsDirty = false
    rebuildBeds()
  end
end

----------------------------------------------------------------
-- 엔진 상태 + 모듈 로더
----------------------------------------------------------------
local Tick = { modules = {}, scanCount = 0 }
local desired, loading, modFailReason = {}, {}, {}
local loadQueue, modOpts = {}, {}
local dirty = false
local function autoSave() dirty = true end

-- [패치 A] 캐시 V2 + 1시간 TTL — 모듈 수정 시 최대 1시간 내 자동 갱신,
-- 즉시 반영 원하면 V숫자만 +1 (기존 V1 캐시는 마크 불일치로 자동 폐기)
local MARK = "--HARUMAVAPE_CACHE_MARK_V2"
local CACHE_TTL = 3600
local CACHE_DIR = "harumavape/modules"
local PROFILE_DIR = "harumavape/profiles"
if fsOK then
  pcall(mkf, CACHE_DIR)
  pcall(mkf, PROFILE_DIR)
end

-- 같은 경고 반복 스팸 방지 (모듈당 5초에 1회)
local warnLog = {}
local function warnThrottled(tag, msg)
  local now = os.clock()
  local t = warnLog[tag]
  if not t or now - t > 5 then
    warnLog[tag] = now
    warn(msg)
  end
end

-- [패치 B] AutoClicker 항목 삭제 — 모듈이 자체 settings(cps 1~100, cdc, key) 정의
local BUILTIN_OPTS = {
  ["combat/Reach"] = { { id = "dist", type = "slider", name = "distance", min = 5, max = 30, default = 12 } },
  ["combat/Hitbox"] = { { id = "size", type = "slider", name = "size", min = 2, max = 20, default = 6 } },
  ["bed/AutoBedProtect"] = { { id = "mode", type = "drop", name = "mode", opts = { "legit", "blatant" }, default = "legit" } },
  ["blatant/Nuker"] = { { id = "tnt", type = "toggle", name = "use tnt", default = true } },
  ["utility/AutoSteal"] = { { id = "team", type = "toggle", name = "team check", default = true } },
}

local function specFor(key, def)
  if def and type(def.settings) == "table" then return def.settings end
  return BUILTIN_OPTS[key]
end

local function ensureOpts(key, def)
  local o = modOpts[key]
  if type(o) ~= "table" then o = {}; modOpts[key] = o end
  local spec = specFor(key, def)
  if spec then
    for _, s in ipairs(spec) do
      if o[s.id] == nil then o[s.id] = s.default end
    end
  end
  return o
end

local function validate(code)
  if type(code) == "string" and #code >= 30 and code:find("onEnable", 1, true) then
    return code
  end
  return nil
end

local function getModuleDef(cat, name)
  if not loadstring then return nil, "loadstring 미지원" end
  local file = CACHE_DIR .. "/" .. cat .. "_" .. name .. ".lua"
  local code = nil
  if fsOK then
    local ok, c = pcall(rf, file)
    if ok and type(c) == "string" and c:sub(1, #MARK) == MARK then
      -- [패치 A] 캐시 첫 줄 = 저장 시각(TTL 체크), 만료면 재다운로드
      local rest = c:sub(#MARK + 2)
      local tStr = rest:match("^(%d+)\n")
      if tStr and (os.time() - (tonumber(tStr) or 0)) < CACHE_TTL then
        code = validate(rest:sub(#tStr + 2))
      end
    end
  end
  if not code then
    local raw = httpGet(MODULE_URL .. cat .. "/" .. name .. ".lua")
    code = validate(raw)
    if not code then
      if type(raw) == "string" and #raw > 0 then
        return nil, "내용 비정상 (404 추정)"
      end
      return nil, "다운로드/캐시 실패"
    end
    -- [패치 A] 저장 시각 포함 형식: MARK \n timestamp \n code
    if fsOK then pcall(wf, file, MARK .. "\n" .. tostring(os.time()) .. "\n" .. code) end
  end
  local chunk, lerr = loadstring(code)
  if not chunk then return nil, "컴파일 오류: " .. tostring(lerr) end
  local ok, def = pcall(chunk)
  if not ok then return nil, "실행 오류: " .. tostring(def) end
  if type(def) ~= "table" or type(def.onEnable) ~= "function" then
    return nil, "형식 오류 (onEnable 필요)"
  end
  return def
end

----------------------------------------------------------------
-- 모듈 on/off (클린업 보장)
----------------------------------------------------------------
local function enableModule(key, def)
  local name = key:match("/(.+)$") or "?"
  local ctx = { state = ST, opts = ensureOpts(key, def) }
  local conns, objs = {}, {}
  function ctx:track(c, fn)
    if typeof(c) == "RBXScriptConnection" then
      conns[#conns + 1] = c
    elseif type(fn) == "function" and c and typeof(c.Connect) == "function" then
      conns[#conns + 1] = c:Connect(fn)
    end
  end
  function ctx:trackObj(o)
    if o then objs[#objs + 1] = o end
    return o
  end
  ctx.notify = function(msg) print("[HARUMAVAPE] " .. tostring(msg)) end
  ctx.draw = function() return nil end
  ctx.panicAll = function() App.panicAll() end
  local ok, res = pcall(def.onEnable, ctx, ST)
  if not ok then
    warnThrottled(key, "[HARUMAVAPE/" .. name .. "] onEnable 오류: " .. tostring(res))
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    for _, o in ipairs(objs) do pcall(function() o:Destroy() end) end
    return false
  end
  Tick.modules[key] = {
    name = name, def = def, ctx = ctx,
    cleanup = (type(res) == "function") and res or nil,
    conns = conns, objs = objs,
  }
  Tick.scanCount = Tick.scanCount + 1
  modFailReason[key] = nil
  if UI.rowPaint[key] then UI.rowPaint[key](true) end
  print("[HARUMAVAPE/" .. name .. "] 켜짐")
  return true
end

local function disableModule(key)
  local entry = Tick.modules[key]
  if not entry then return end
  Tick.modules[key] = nil
  Tick.scanCount = math.max(0, Tick.scanCount - 1)
  if entry.def.onDisable then pcall(entry.def.onDisable, entry.ctx, ST) end
  if entry.cleanup then pcall(entry.cleanup) end
  for _, c in ipairs(entry.conns) do pcall(function() c:Disconnect() end) end
  for i = #entry.objs, 1, -1 do pcall(function() entry.objs[i]:Destroy() end) end
  if UI.rowPaint[key] then UI.rowPaint[key](false) end
  print("[HARUMAVAPE/" .. entry.name .. "] 꺼짐")
end

----------------------------------------------------------------
-- 프로필 (자동저장 / 이름 저장 / 불러오기) — 한글/이모지 이름 보존
----------------------------------------------------------------
local function sanitizeName(s)
  s = tostring(s or ""):gsub("%s+", "")
  s = s:gsub("[^%w\128-\255]", "")
  if #s == 0 then s = "default" end
  local okU = pcall(function()
    local n = utf8.len(s)
    if n and n > 12 then
      local cut = utf8.offset(s, 13)
      if cut then s = s:sub(1, cut - 1) end
    end
  end)
  if not okU and #s > 24 then s = s:sub(1, 24) end
  return s:lower()
end

local function saveProfile(name)
  if not fsOK then return false end
  name = sanitizeName(name)
  local data = { v = "4", modules = {}, opts = modOpts }
  for key in pairs(Tick.modules) do data.modules[key] = true end
  for key, want in pairs(desired) do
    if want then data.modules[key] = true end
  end
  local okE, json = pcall(function() return HS:JSONEncode(data) end)
  if not okE or type(json) ~= "string" then
    warn("[HARUMAVAPE] 프로필 인코딩 실패 - 저장 안 됨")
    return false
  end
  local ok, err = pcall(wf, PROFILE_DIR .. "/" .. name .. ".json", json)
  if not ok then
    warn("[HARUMAVAPE] 프로필 저장 실패: " .. tostring(err))
  end
  return ok
end

local function loadProfile(name)
  if not fsOK then
    warn("[HARUMAVAPE] 파일시스템 없음 - 프로필 사용 불가")
    return
  end
  name = sanitizeName(name)
  local ok, raw = pcall(rf, PROFILE_DIR .. "/" .. name .. ".json")
  if not ok or type(raw) ~= "string" then
    warn("[HARUMAVAPE] 프로필 없음: " .. name)
    return
  end
  local okD, data = pcall(function() return HS:JSONDecode(raw) end)
  if not okD or type(data) ~= "table" or data.v ~= "4" then
    warn("[HARUMAVAPE] 프로필 버전 비호환 - 무시함 (" .. name .. ")")
    return
  end
  local want = (type(data.modules) == "table") and data.modules or {}
  if type(data.opts) == "table" then
    for k, o in pairs(data.opts) do
      if type(o) == "table" then modOpts[k] = o end
    end
  end
  local keys = {}
  for k in pairs(Tick.modules) do keys[#keys + 1] = k end
  for _, k in ipairs(keys) do
    if not want[k] then
      desired[k] = nil
      disableModule(k)
    end
  end
  -- 대기열 재구성 — 새 프로필에 없는 예약은 loading 플래그까지 완전 해제
  local keep = {}
  for _, k in ipairs(loadQueue) do
    if want[k] == true and not Tick.modules[k] then
      keep[#keep + 1] = k
    else
      loading[k] = nil
      desired[k] = nil
    end
  end
  loadQueue = keep
  local queuedN = 0
  for k, w in pairs(want) do
    if w and not Tick.modules[k] and not loading[k] then
      desired[k] = true
      loading[k] = true
      loadQueue[#loadQueue + 1] = k
      queuedN = queuedN + 1
    end
  end
  print("[HARUMAVAPE] 프로필 적용: " .. name .. " (" .. queuedN .. "개 로드 대기)")
end

----------------------------------------------------------------
-- 로드 큐 (프레임당 1개 — 안티프리즈/레이트리밋)
----------------------------------------------------------------
local function processQueue()
  local key = table.remove(loadQueue, 1)
  if not key then return end
  loading[key] = nil
  if not desired[key] then return end
  local cat, name = key:match("^(.+)/(.+)$")
  if not cat or not name then
    desired[key] = nil
    return
  end
  local def, reason = getModuleDef(cat, name)
  if not def then
    if modFailReason[key] ~= reason then
      modFailReason[key] = reason
      warn("[HARUMAVAPE/" .. tostring(name) .. "] 모듈 로드 실패 - " .. tostring(reason))
    end
    desired[key] = nil
    return
  end
  if not enableModule(key, def) then
    desired[key] = nil
  end
end

function App.toggleModule(cat, name)
  local key = cat .. "/" .. name
  if Tick.modules[key] then
    desired[key] = nil
    disableModule(key)
    autoSave()
    return
  end
  if loading[key] then
    desired[key] = not desired[key]
    return
  end
  desired[key] = true
  loading[key] = true
  loadQueue[#loadQueue + 1] = key
end

function App.panicAll()
  for _, k in ipairs(loadQueue) do
    loading[k] = nil
    desired[k] = nil
  end
  loadQueue = {}
  local keys = {}
  for k in pairs(Tick.modules) do keys[#keys + 1] = k end
  for _, k in ipairs(keys) do
    desired[k] = nil
    disableModule(k)
  end
  modFailReason = {}
  warn("[HARUMAVAPE] PANIC - 전 모듈 해제")
  autoSave()
end

function App.restoreProfile()
  loadProfile("autosave")
end

----------------------------------------------------------------
-- 행 재정렬 (ListLayout + 상하 패딩 — 검색 시 상단 여백 유지)
----------------------------------------------------------------
do
  local seen = {}
  for _, row in pairs(UI.rows) do
    local content = row.Parent
    if content and not seen[content] then
      seen[content] = true
      new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, content)
      new("UIPadding", { PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 4) }, content)
    end
  end
end

--═══════════════════════════════════════════════════════════
-- [PART 3-1 끝] — 바로 아래에 PART 3-2를 이어서 붙여넣기
--═══════════════════════════════════════════════════════════
----------------------------------------------------------------
-- [PART 3-2/4] 프로필창 / 케밥 설정창 / 메인 루프 / 정리
----------------------------------------------------------------

----------------------------------------------------------------
-- 설정창 공용 상태 (프로필창에서도 닫을 수 있게 맨 위에 선언)
----------------------------------------------------------------
local setPanel = nil
local setConns = {}
local function closeSettings()
  if setPanel then
    setPanel:Destroy()
    setPanel = nil
  end
  for _, c in ipairs(setConns) do pcall(function() c:Disconnect() end) end
  setConns = {}
end

----------------------------------------------------------------
-- 프로필 창 (스크롤 / 삭제 2단 확인 / 이름 잘림 표시 / no fs 복구)
----------------------------------------------------------------
local profPanel, profList, profPending = nil, nil, nil
local function closeProfiles()
  if profPanel then
    profPanel:Destroy()
    profPanel = nil
    profList = nil
    profPending = nil
  end
end

local function resetProfLabels()
  if not profList then return end
  for _, b in ipairs(profList:GetChildren()) do
    if b:IsA("TextButton") then
      local l = b:FindFirstChildWhichIsA("TextLabel")
      local nm = b:GetAttribute("pname")
      if l and nm then
        l.Text = nm
        l.TextColor3 = C.White
      end
    end
  end
end

local function buildProfList()
  if not profList then return end
  profPending = nil
  for _, ch in ipairs(profList:GetChildren()) do
    if ch:IsA("TextButton") or ch:IsA("TextLabel") then ch:Destroy() end
  end
  if not fsOK then
    T(profList, "파일시스템 없음 - 프로필 불가", 0, 16, 11, C.Dim, nil, "c")
    return
  end
  if not isf(PROFILE_DIR .. "/autosave.json") then saveProfile("autosave") end
  local files = {}
  local okL, list = pcall(function() return listfiles(PROFILE_DIR) end)
  if okL and type(list) == "table" then
    for _, f in ipairs(list) do
      local nm = tostring(f):match("([^/\\]+)%.json$")
      if nm then files[#files + 1] = nm end
    end
  end
  table.sort(files)
  if #files == 0 then
    T(profList, "프로필 없음", 0, 16, 11, C.Dim, nil, "c")
    return
  end
  for _, nm in ipairs(files) do
    local rowB = new("TextButton", {
      BackgroundColor3 = C.CatRow, BorderSizePixel = 0, AutoButtonColor = false, Text = "",
      Size = UDim2.new(1, -4, 0, 30),
    }, profList)
    rowB:SetAttribute("pname", nm)
    round(rowB, 6)
    local nl = T(rowB, nm, 12, 15, 12, C.White, "semi")
    nl.TextTruncate = Enum.TextTruncate.AtEnd
    nl.Size = UDim2.new(1, -44, 0, 18)
    if nm ~= "autosave" then
      local del = new("TextButton", {
        BackgroundTransparency = 1, Text = "×", FontFace = F, TextSize = 14,
        TextColor3 = C.Dim, AutoButtonColor = false,
        Position = UDim2.new(1, -28, 0, 3), Size = UDim2.new(0, 24, 0, 24),
      }, rowB)
      del.ZIndex = 3
      del.MouseEnter:Connect(function() del.TextColor3 = C.White end)
      del.MouseLeave:Connect(function() del.TextColor3 = C.Dim end)
      -- 삭제 2단 확인 (2.5초 안에 다시 눌러야 진짜 삭제)
      local confirmed = false
      del.MouseButton1Click:Connect(function()
        if not confirmed then
          confirmed = true
          del.Text = "?"
          del.TextColor3 = C.White
          task.delay(2.5, function()
            if del.Parent then
              confirmed = false
              del.Text = "×"
              del.TextColor3 = C.Dim
            end
          end)
          return
        end
        pcall(function() delfile(PROFILE_DIR .. "/" .. nm .. ".json") end)
        buildProfList()
      end)
    end
    rowB.MouseButton1Click:Connect(function()
      loadProfile(nm)
      local l = rowB:FindFirstChildWhichIsA("TextLabel")
      if l then l.Text = nm .. " 적용됨" end
      task.delay(1.5, resetProfLabels)
    end)
  end
end

local function openProfiles()
  if profPanel then closeProfiles() return end
  closeSettings()
  profPanel = new("Frame", {
    BackgroundColor3 = C.Panel, BorderSizePixel = 0,
    Position = UDim2.new(0, 277, 0, 17), Size = UDim2.new(0, 246, 0, 278),
    ClipsDescendants = true,
  }, root)
  round(profPanel, 8)
  stroke(profPanel, C.White, 0.93)
  PANELOFF[profPanel] = 278
  local hd = new("Frame", { BackgroundColor3 = C.Panel, BorderSizePixel = 0, Size = UDim2.new(0, 246, 0, 40) }, profPanel)
  icon(hd, "users", 21, 21, 15, Color3.fromRGB(226, 226, 226))
  T(hd, "profiles", 34, 20, 14, C.White)
  local xg = glyph(hd, "×", 230, 20, 14, C.Dim)
  new("Frame", { BackgroundColor3 = C.Div, BorderSizePixel = 0, Position = UDim2.new(0, 0, 0, 40), Size = UDim2.new(0, 246, 0, 1) }, profPanel)
  draggable(hd, profPanel)
  local closeB = new("TextButton", { BackgroundTransparency = 1, Text = "", Position = UDim2.new(0, 216, 0, 0), Size = UDim2.new(0, 28, 0, 40) }, hd)
  closeB.MouseButton1Click:Connect(closeProfiles)
  closeB.MouseEnter:Connect(function() xg.TextColor3 = C.White end)
  closeB.MouseLeave:Connect(function() xg.TextColor3 = C.Dim end)

  local nb = new("TextBox", {
    BackgroundColor3 = C.CatRow, BorderSizePixel = 0, ClearTextOnFocus = false,
    Text = sanitizeName(LP.Name), PlaceholderText = "profile name",
    PlaceholderColor3 = C.Faint, FontFace = FM, TextSize = 12, TextColor3 = C.White,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
    Position = UDim2.new(0, 6, 0, 50), Size = UDim2.new(0, 156, 0, 28),
  }, profPanel)
  round(nb, 6)
  local saveB = new("TextButton", {
    BackgroundColor3 = C.CatRow, BorderSizePixel = 0, AutoButtonColor = false, Text = "save",
    FontFace = FM, TextSize = 12, TextColor3 = C.White,
    Position = UDim2.new(0, 168, 0, 50), Size = UDim2.new(0, 72, 0, 28),
  }, profPanel)
  round(saveB, 6)
  saveB.MouseButton1Click:Connect(function()
    if not fsOK then
      saveB.Text = "no fs"
      task.delay(1.5, function()
        if profPanel and profPanel.Parent then saveB.Text = "save" end
      end)
      return
    end
    local nm = sanitizeName(nb.Text)
    local exists = false
    pcall(function() exists = isf(PROFILE_DIR .. "/" .. nm .. ".json") end)
    if exists and profPending ~= nm then
      profPending = nm
      saveB.Text = "덮어쓰기? 다시 눌러"
      task.delay(3, function()
        if profPanel and profPanel.Parent and profPending == nm then
          profPending = nil
          saveB.Text = "save"
        end
      end)
      return
    end
    profPending = nil
    if saveProfile(nm) then
      nb.Text = sanitizeName(LP.Name)
      saveB.Text = "저장됨!"
      buildProfList()
    else
      saveB.Text = "실패"
    end
    task.delay(1.2, function()
      if profPanel and profPanel.Parent then saveB.Text = "save" end
    end)
  end)

  profList = new("ScrollingFrame", {
    BackgroundTransparency = 1, BorderSizePixel = 0,
    Position = UDim2.new(0, 6, 0, 86), Size = UDim2.new(0, 234, 0, 186),
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    ScrollBarThickness = 2, ScrollBarImageColor3 = C.Faint,
  }, profPanel)
  new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, profList)
  buildProfList()
end
App.openProfiles = openProfiles

----------------------------------------------------------------
-- 설정창 위젯들 (슬라이더/토글/드롭다운/키바인드 — PC+모바일)
----------------------------------------------------------------
local function addSlider(par, y, sp, get, set)
  T(par, sp.name, 12, y + 9, 12, C.Text)
  local valL = T(par, "", 234, y + 9, 12, C.Mid, nil, "r")
  local track = new("TextButton", {
    BackgroundColor3 = C.CatRow, BorderSizePixel = 0, AutoButtonColor = false, Text = "",
    Position = UDim2.new(0, 12, 0, y + 22), Size = UDim2.new(0, 222, 0, 6),
  }, par)
  round(track, 3)
  local fill = new("Frame", { BackgroundColor3 = C.White, BorderSizePixel = 0, Size = UDim2.new(0, 0, 1, 0) }, track)
  round(fill, 3)
  local function paint()
    local r = (get() - sp.min) / math.max(sp.max - sp.min, 1)
    fill.Size = UDim2.new(math.clamp(r, 0, 1), 0, 1, 0)
    valL.Text = tostring(math.floor(get() + 0.5))
  end
  paint()
  local dragging = false
  local function apply(x)
    local a = track.AbsolutePosition.X
    local r = math.clamp((x - a) / math.max(track.AbsoluteSize.X, 1), 0, 1)
    set(math.floor(sp.min + (sp.max - sp.min) * r + 0.5))
    paint()
  end
  track.InputBegan:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseButton1
      or inp.UserInputType == Enum.UserInputType.Touch then
      dragging = true
      apply(inp.Position.X)
    end
  end)
  setConns[#setConns + 1] = UIS.InputChanged:Connect(function(inp)
    if dragging and (inp.UserInputType == Enum.UserInputType.MouseMovement
      or inp.UserInputType == Enum.UserInputType.Touch) then
      apply(inp.Position.X)
    end
  end)
  setConns[#setConns + 1] = UIS.InputEnded:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.MouseButton1
      or inp.UserInputType == Enum.UserInputType.Touch then
      dragging = false
    end
  end)
  return 34
end

local function addToggle(par, y, sp, o)
  local b = new("TextButton", {
    BackgroundColor3 = C.CatRow, BorderSizePixel = 0, AutoButtonColor = false, Text = "",
    Position = UDim2.new(0, 6, 0, y), Size = UDim2.new(0, 234, 0, 26),
  }, par)
  round(b, 6)
  T(b, sp.name, 12, 13, 12, C.Text)
  local st = T(b, "", 222, 13, 11, C.Mid, nil, "r")
  local function paint()
    local v = o[sp.id] == true
    st.Text = v and "on" or "off"
    st.TextColor3 = v and C.White or C.Faint
  end
  paint()
  b.MouseButton1Click:Connect(function()
    o[sp.id] = not (o[sp.id] == true)
    paint()
    autoSave()
  end)
  return 30
end

local function addDrop(par, y, sp, o)
  local b = new("TextButton", {
    BackgroundColor3 = C.CatRow, BorderSizePixel = 0, AutoButtonColor = false, Text = "",
    Position = UDim2.new(0, 6, 0, y), Size = UDim2.new(0, 234, 0, 26),
  }, par)
  round(b, 6)
  T(b, sp.name, 12, 13, 12, C.Text)
  local st = T(b, "", 222, 13, 11, C.Mid, nil, "r")
  local idx = 1
  for i, v in ipairs(sp.opts) do
    if v == tostring(o[sp.id]) then idx = i break end
  end
  local function paint()
    st.Text = tostring(sp.opts[idx] or "?")
    st.TextColor3 = C.White
  end
  paint()
  b.MouseButton1Click:Connect(function()
    idx = (idx % #sp.opts) + 1
    o[sp.id] = sp.opts[idx]
    paint()
    autoSave()
  end)
  return 30
end

-- [패치 C] 마우스 버튼 전용 키바인드 위젯
local function addKeybind(par, y, sp, o)
  local b = new("TextButton", {
    BackgroundColor3 = C.CatRow, BorderSizePixel = 0, AutoButtonColor = false, Text = "",
    Position = UDim2.new(0, 6, 0, y), Size = UDim2.new(0, 234, 0, 26),
  }, par)
  round(b, 6)
  T(b, sp.name, 12, 13, 12, C.Text)
  local st = T(b, "", 222, 13, 11, C.Mid, nil, "r")
  local KEY_LABEL = {
    MouseButton2 = "우클릭",
    MouseButton3 = "휠 클릭",
    MouseButton4 = "XButton1",
    MouseButton5 = "XButton2",
  }
  local function paint()
    local n = tostring(o[sp.id] or "?")
    st.Text = KEY_LABEL[n] or n
    st.TextColor3 = C.White
  end
  paint()
  local cap = nil
  b.MouseButton1Click:Connect(function()
    if cap then cap:Disconnect() cap = nil end
    st.Text = "마우스 버튼 누르기..."
    st.TextColor3 = C.Accent
    cap = UIS.InputBegan:Connect(function(inp, gp)
      if inp.KeyCode == Enum.KeyCode.Escape then
        cap:Disconnect() cap = nil
        paint()
        return
      end
      local it = inp.UserInputType
      -- 사이드 마우스 버튼만 (좌클릭 제외 — 피드백 루프 방지)
      -- gp 무시: 게임이 우클릭 선점해도 바인딩 받게
      if it ~= Enum.UserInputType.MouseButton2
        and it ~= Enum.UserInputType.MouseButton3
        and it ~= Enum.UserInputType.MouseButton4
        and it ~= Enum.UserInputType.MouseButton5 then return end
      o[sp.id] = it.Name
      autoSave()
      if cap then cap:Disconnect() cap = nil end
      paint()
    end)
    setConns[#setConns + 1] = cap
  end)
  return 30
end
-- 직접 입력 위젯 (숫자는 자동 반올림+최소/최대 클램프, 텍스트는 공백 트림)
local function addInput(par, y, sp, o)
  T(par, sp.name, 12, y + 15, 12, C.Text)
  local cur = tostring(o[sp.id] == nil and "" or o[sp.id])
  local box = new("TextBox", {
    BackgroundColor3 = C.CatRow, BorderSizePixel = 0, ClearTextOnFocus = false,
    Text = cur, PlaceholderText = tostring(sp.default or ""),
    PlaceholderColor3 = C.Faint, FontFace = FM, TextSize = 12, TextColor3 = C.White,
    TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center,
    Position = UDim2.new(0, 162, 0, y + 3), Size = UDim2.new(0, 74, 0, 24),
  }, par)
  round(box, 6)
  box.FocusLost:Connect(function()
    local v = box.Text
    if sp.num then
      local n = tonumber(v)
      if not n then
        box.Text = tostring(o[sp.id] == nil and "" or o[sp.id])
        return
      end
      n = math.floor(n + 0.5)
      if sp.min then n = math.max(sp.min, n) end
      if sp.max then n = math.min(sp.max, n) end
      o[sp.id] = n
      box.Text = tostring(n)
    else
      local t = tostring(v):gsub("^%s+", ""):gsub("%s+$", "")
      if #t == 0 then
        box.Text = tostring(o[sp.id] == nil and "" or o[sp.id])
        return
      end
      o[sp.id] = t
      box.Text = t
    end
    autoSave()
  end)
  return 30
end

function App.openSettings(cat, name)
  closeSettings()
  local key = cat .. "/" .. name
  local entry = Tick.modules[key]
  local o = ensureOpts(key, entry and entry.def or nil)
  local spec = specFor(key, entry and entry.def or nil)
  local contentH = 0
  if spec and #spec > 0 then
    for _, sp in ipairs(spec) do
      contentH = contentH + ((sp.type == "slider") and 34 or 30)
    end
  else
    contentH = 24
  end
  local fullH = 41 + contentH + 4
  setPanel = new("Frame", {
    BackgroundColor3 = C.Panel, BorderSizePixel = 0,
    Size = UDim2.new(0, 246, 0, fullH), ClipsDescendants = true,
  }, root)
  -- 오른쪽 끝 카테고리는 왼쪽에 배치 — 부모 패널/화면 밖 겹침 방지
  local base = UI.panels[cat]
  local bx = base and base.Position.X.Offset or 277
  local px = (bx + 256 > VW - 256) and (bx - 256) or (bx + 256)
  setPanel.Position = UDim2.new(0, math.clamp(px, 8, VW - 256), 0, 17)
  round(setPanel, 8)
  stroke(setPanel, C.White, 0.93)
  PANELOFF[setPanel] = fullH
  local hd = new("Frame", { BackgroundColor3 = C.Panel, BorderSizePixel = 0, Size = UDim2.new(0, 246, 0, 40) }, setPanel)
  icon(hd, "gem", 21, 21, 15, Color3.fromRGB(226, 226, 226))
  T(hd, name, 34, 20, 14, C.White)
  local xg = glyph(hd, "×", 230, 20, 14, C.Dim)
  new("Frame", { BackgroundColor3 = C.Div, BorderSizePixel = 0, Position = UDim2.new(0, 0, 0, 40), Size = UDim2.new(0, 246, 0, 1) }, setPanel)
  draggable(hd, setPanel)
  local closeB = new("TextButton", { BackgroundTransparency = 1, Text = "", Position = UDim2.new(0, 216, 0, 0), Size = UDim2.new(0, 28, 0, 40) }, hd)
  closeB.MouseButton1Click:Connect(closeSettings)
  closeB.MouseEnter:Connect(function() xg.TextColor3 = C.White end)
  closeB.MouseLeave:Connect(function() xg.TextColor3 = C.Dim end)

  if not spec or #spec == 0 then
    T(setPanel, "설정 없음", 0, 41 + contentH / 2, 11, C.Dim, nil, "c")
  else
    local y = 46
    for _, sp in ipairs(spec) do
      if sp.type == "slider" then
        y = y + addSlider(setPanel, y, sp,
          function() return o[sp.id] or sp.min end,
          function(v) o[sp.id] = v; autoSave() end)
      elseif sp.type == "drop" then
        y = y + addDrop(setPanel, y, sp, o)
          elseif sp.type == "key" then
        y = y + addKeybind(setPanel, y, sp, o)
      elseif sp.type == "input" then
        y = y + addInput(setPanel, y, sp, o)
      else
        y = y + addToggle(setPanel, y, sp, o)
      end
    end
  end
end

----------------------------------------------------------------
-- 메인 루프 (큐 1개/프레임 + 스캔 + onUpdate + 8초 자동저장)
----------------------------------------------------------------
local saveAcc = 0
conn(RunService.Heartbeat:Connect(function(dt)
  pcall(processQueue)
  if Tick.scanCount > 0 then
    pcall(Scanner.scan, dt)
    local snap = {}
    for k, e in pairs(Tick.modules) do snap[#snap + 1] = { k, e } end
    for _, se in ipairs(snap) do
      local k, e = se[1], se[2]
      if Tick.modules[k] == e and e.def.onUpdate then
        local ok, err = pcall(e.def.onUpdate, dt, ST, e.ctx)
        if not ok then
          warnThrottled(k, "[HARUMAVAPE/" .. e.name .. "] onUpdate 오류: " .. tostring(err))
        end
      end
    end
  end
  if dirty then
    saveAcc = saveAcc + dt
    if saveAcc >= 8 then
      saveAcc = 0
      dirty = false
      if fsOK then pcall(saveProfile, "autosave") end
    end
  else
    saveAcc = 0
  end
end))

----------------------------------------------------------------
-- 종료 정리 (마지막 변경 즉시 저장) + 시작 복구 + 완료 로그
----------------------------------------------------------------
gui.Destroying:Connect(function()
  if dirty and fsOK then pcall(saveProfile, "autosave") end
  for _, e in pairs(Tick.modules) do
    pcall(function()
      if e.def.onDisable then e.def.onDisable(e.ctx, ST) end
      if e.cleanup then e.cleanup() end
      for _, c in ipairs(e.conns) do c:Disconnect() end
      for i = #e.objs, 1, -1 do e.objs[i]:Destroy() end
    end)
  end
  Tick.modules = {}
  Tick.scanCount = 0
  closeSettings()
  closeProfiles()
  for _, c in ipairs(ALL_CONNS) do pcall(function() c:Disconnect() end) end
end)

task.spawn(function()
  task.wait(1)
  if fsOK and isf(PROFILE_DIR .. "/autosave.json") then
    loadProfile("autosave")
  end
end)

print("[HARUMAVAPE] v" .. VERSION .. " 로드 완료 - 모듈 43개")
--═══════════════════════════════════════════════════════════
-- [PART 3-2 끝] — 여기까지가 main.lua 전체. 이제 커밋.
--═══════════════════════════════════════════════════════════
