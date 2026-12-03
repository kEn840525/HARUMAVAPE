--[[ HARUMAVAPE MODULE: AutoClicker ]]

local UserInputService = game:GetService("UserInputService")

-- 설정 (kebab 설정 메뉴는 4단계에서 추가 - 그때까지는 이 숫자만 바꾸면 됨)
local CPS = 15 -- 초당 클릭 수
local interval = 1 / CPS

-- 실행기 가상 클릭 함수 존재 확인 (없으면 기능 꺼짐 + 경고)
local hasClick = (type(mouse1press) == "function") and (type(mouse1release) == "function") or false

local acc = 0
local wasActive = false

return {
    onEnable = function(ctx, state)
        if not hasClick then
            warn("[HARUMAVAPE/AutoClicker] 실행기에 mouse1press/mouse1release 없음 - 클릭 동작 불가")
            return nil
        end
        warn("[HARUMAVAPE/AutoClicker] 켜짐 - 좌클릭 홀드 중 " .. CPS .. " CPS 자동 클릭")
        -- 끌 때 잔여 가상 클릭 해제 (정리 보증 시연용)
        return function()
            pcall(mouse1release)
        end
    end,

    onUpdate = function(dt, state)
        if not hasClick then return end

        -- 좌클릭 홀드 중에만 작동 (안 누르면 절대 클릭 안 함 = 티 관리)
        local holding = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
        if UserInputService:GetFocusedTextBox() then holding = false end -- 채팅/검색창 입력 중엔 정지

        if holding then
            acc += dt
            if acc >= interval then
                acc = 0
                mouse1release()
                mouse1press()
                wasActive = true
            end
        else
            acc = interval -- 홀드 시작하면 첫 클릭 즉시
            if wasActive then
                pcall(mouse1release)
                wasActive = false
            end
        end
    end,
}
