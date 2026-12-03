--[[ HARUMAVAPE MODULE: AutoClicker
     홀드형 — activation(마우스 사이드 버튼) 홀드 중 가상 좌클릭 반복
     XButton1 = MouseButton4, XButton2 = MouseButton5
     타이밍: os.clock() 절대 앵커 — 누적 드리프트 0
     CPS>FPS 대응: 프레임당 미지불 클릭 정산 방식 ]]
local UserInputService = game:GetService("UserInputService")
local clock = os.clock
local floor = math.floor
local clamp = math.clamp

-- 실행자 가상 클릭: 로드 시점 1회 바인딩 (핫 패스 전역 조회 없음)
local m1press, m1release
do
  local p, r = mouse1press, mouse1release
  if type(p) == "function" and type(r) == "function" then
    m1press, m1release = p, r
  end
end
local hasClick = m1press ~= nil

-- 프레임당 정산 상한 (비정상 CPS 런어웨이 → 프리즈 차단)
local MAX_PER_FRAME = 200

-- 활성화로 허용되는 버튼 (좌클릭 제외 — 가상클릭 피드백 루프 방지)
local MOUSE_OK = {
  MouseButton2 = true,
  MouseButton3 = true,
  MouseButton4 = true,
  MouseButton5 = true,
}

-- 모듈 로컬 상태
local pressed    = false   -- 가상 좌클릭 현재 상태
local holdStart  = 0       -- os.clock() 절대 앵커
local lastWraps  = 0       -- 정산 완료 사이클 수
local wasHolding = false
local mouseDown  = {}      -- 버튼 이름 → 물리 홀드 상태 (이벤트 추적)

-- 설정 캐시 (변경 시에만 재계산)
local interval, pressTime = 1 / 15, (1 / 15) * 0.5
local lastCps, lastCdc = nil, nil

return {
    settings = {
        { id = "cps", type = "input", name = "cps",   num = true, min = 1,  max = 100, default = 15 },
        { id = "cdc", type = "input", name = "cdc %", num = true, min = 10, max = 90,  default = 50 },
        { id = "key", type = "key",   name = "activation", default = "MouseButton4" },
    },
    onEnable = function(ctx, state)
        if not hasClick then
            warn("[HARUMAVAPE/AutoClicker] 실행자에 mouse1press/mouse1release 없음 - 클릭 동작 불가")
            return nil
        end
        -- 사이드 버튼 물리 상태를 이벤트로 추적
        -- (IsMouseButtonPressed는 MB4/5를 버전에 따라 미지원 → 이벤트가 확실)
        ctx:track(UserInputService.InputBegan:Connect(function(inp)
            local n = inp.UserInputType.Name
            if MOUSE_OK[n] then mouseDown[n] = true end
        end))
        ctx:track(UserInputService.InputEnded:Connect(function(inp)
            local n = inp.UserInputType.Name
            if MOUSE_OK[n] then mouseDown[n] = false end
        end))
        ctx.notify("AutoClicker - " .. tostring(ctx.opts.key or "MouseButton4")
            .. " 홀드 중 " .. tostring(ctx.opts.cps or 15) .. " cps")
        return function()
            -- OFF / 패닉 / GUI 종료 어느 경로든 잔여 press + 추적 상태 제거
            pressed, wasHolding = false, false
            for k in pairs(mouseDown) do mouseDown[k] = nil end
            pcall(m1release)
        end
    end,
    onUpdate = function(dt, state, ctx)
        if not hasClick then return end
        local opts = ctx.opts

        -- 설정 dirty-check (프레임 비용 = 숫자 비교 2회)
        local cps = tonumber(opts.cps) or 15
        if cps ~= lastCps then
            lastCps = cps
            interval = 1 / (cps > 0 and cps or 1)
            -- 홀드 중 CPS 변경 시 앵커 재설정 (구간 역산 클릭 폭발 방지)
            if wasHolding then
                holdStart = clock()
                lastWraps = 0
            end
        end
        local cdc = tonumber(opts.cdc) or 50
        if cdc ~= lastCdc then
            lastCdc = cdc
            pressTime = interval * (clamp(cdc, 5, 95) / 100)
        end

        -- 활성화 버튼: MOUSE_OK 등록분만 유효
        local keyName = tostring(opts.key or "MouseButton4")
        if not MOUSE_OK[keyName] then return end
        local holding = mouseDown[keyName] == true
        if UserInputService:GetFocusedTextBox() then holding = false end

        if not holding then
            if pressed then
                m1release()
                pressed = false
            end
            wasHolding = false
            return
        end

        if not wasHolding then
            -- 홀드 시작: 절대 앵커 + 첫 클릭 즉시
            wasHolding = true
            holdStart = clock()
            lastWraps = 0
            m1press()
            pressed = true
            return
        end

        -- 절대 경과시간 → 사이클/페이즈 직산 (덧셈 누적 없음 = 드리프트 0)
        local elapsed = clock() - holdStart
        local wraps = floor(elapsed / interval)
        local phase = elapsed - wraps * interval

        -- 미지불 클릭 전부 정산 (CPS>FPS여도 CPS 손실 없음)
        local due = wraps - lastWraps
        if due > 0 then
            lastWraps = wraps
            if due > MAX_PER_FRAME then due = MAX_PER_FRAME end
            for _ = 1, due do
                if pressed then
                    m1release()
                    m1press()
                else
                    m1press()
                    pressed = true
                end
            end
        end

        -- duty cycle 정합: 사이클 내 pressTime 경과 시 release
        if pressed and phase >= pressTime then
            m1release()
            pressed = false
        end
    end,
}
