--[=[
SAMMY HELPER - STUDIO VERSION
Two menus only: CODE and RIDDLE

INTENDED FOR: A Roblox experience you own or are authorized to modify.
Place this LocalScript in StarterPlayer > StarterPlayerScripts.

IMPORTANT INTEGRATION:
1) This reads messages delivered to the local client through TextChatService.
   It cannot read private/internal notification remotes or hidden game messages.
2) To auto-fill YOUR OWN game's redeem TextBox, set the exact path below.
   Example: PlayerGui.RedeemGui.Frame.CodeBox
3) This only fills the box. It does not submit/redeem the code.
4) Riddle support captures and organizes riddle messages. It does not claim
   to solve arbitrary riddles reliably without an authorized answer service.
]=]

local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- CHANGE THESE NAMES TO MATCH YOUR OWN EXPERIENCE'S UI.
-- Leave as nil to use the helper's own code field only.
local REDEEM_GUI_NAME = "RedeemGui"
local REDEEM_FRAME_NAME = "Frame"
local REDEEM_TEXTBOX_NAME = "CodeBox"

local MAX_MESSAGES = 80
local recentMessages = {}
local lastCode = ""
local lastRiddle = ""

local function trim(s)
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function normalize(s)
    return trim((s or ""):gsub("\r", ""))
end

local function findOwnRedeemBox()
    local gui = playerGui:FindFirstChild(REDEEM_GUI_NAME)
    if not gui then return nil end
    local frame = gui:FindFirstChild(REDEEM_FRAME_NAME, true)
    if not frame then return nil end
    local box = frame:FindFirstChild(REDEEM_TEXTBOX_NAME, true)
    if box and box:IsA("TextBox") then return box end
    return nil
end

local function extractCode(message)
    local msg = normalize(message)
    local lower = msg:lower()

    -- Prefer text explicitly introduced as a code.
    local patterns = {
        "code%s*[:%-]%s*([%w%-_]+)",
        "redeem%s*[:%-]%s*([%w%-_]+)",
        "kode%s*[:%-]%s*([%w%-_]+)",
        "code%s+([%w%-_]+)",
        "redeem%s+([%w%-_]+)",
    }

    for _, pattern in ipairs(patterns) do
        local candidate = lower:match(pattern)
        if candidate then
            candidate = candidate:upper()
            if #candidate >= 4 and #candidate <= 32 then
                return candidate
            end
        end
    end

    -- Do not treat every random chat word as a redeem code.
    -- Only consider a standalone uppercase/digit token if the message mentions
    -- a redeem/code keyword somewhere.
    if lower:find("redeem", 1, true) or lower:find("code", 1, true) or lower:find("kode", 1, true) then
        for token in msg:gmatch("[%w%-_]+") do
            if #token >= 5 and #token <= 24 and token:match("[%u%d%-_]+") and token:find("%d") then
                return token:upper()
            end
        end
    end
    return nil
end

local function looksLikeRiddle(message)
    local s = normalize(message):lower()
    local markers = {
        "teka%-teki", "riddle", "what am i", "who am i", "siapakah aku",
        "apakah aku", "aku punya", "i have", "what has", "what is",
        "clue", "petunjuk", "jawab", "answer"
    }
    for _, marker in ipairs(markers) do
        if s:find(marker) then return true end
    end
    return s:find("%?") ~= nil and (#s >= 25)
end

local function pushMessage(message)
    table.insert(recentMessages, 1, message)
    while #recentMessages > MAX_MESSAGES do
        table.remove(recentMessages)
    end
end

-- UI -------------------------------------------------------------------------
local screen = Instance.new("ScreenGui")
screen.Name = "SammyHelperStudio"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = false
screen.DisplayOrder = 20
screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screen.Parent = playerGui

local main = Instance.new("Frame")
main.Name = "Main"
main.Size = UDim2.fromOffset(360, 330)
main.Position = UDim2.new(0, 18, 0.5, -150)
main.BackgroundColor3 = Color3.fromRGB(245, 245, 245)
main.BorderSizePixel = 0
main.Parent = screen
Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(190, 190, 190)
stroke.Parent = main

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -20, 0, 34)
title.Position = UDim2.fromOffset(10, 5)
title.BackgroundTransparency = 1
title.Text = "SAMMY HELPER"
title.Font = Enum.Font.GothamBold
title.TextSize = 17
title.TextColor3 = Color3.fromRGB(30, 30, 30)
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = main

local function makeButton(name, text, x)
    local b = Instance.new("TextButton")
    b.Name = name
    b.Size = UDim2.fromOffset(160, 32)
    b.Position = UDim2.fromOffset(x, 44)
    b.BackgroundColor3 = Color3.fromRGB(220, 220, 220)
    b.TextColor3 = Color3.fromRGB(25, 25, 25)
    b.Font = Enum.Font.GothamBold
    b.TextSize = 13
    b.Text = text
    b.Parent = main
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
    return b
end

local codeTab = makeButton("CodeTab", "CODE", 12)
local riddleTab = makeButton("RiddleTab", "RIDDLE", 188)

local status = Instance.new("TextLabel")
status.Name = "Status"
status.Size = UDim2.new(1, -24, 0, 24)
status.Position = UDim2.fromOffset(12, 82)
status.BackgroundTransparency = 1
status.Text = "Menunggu pesan chat..."
status.Font = Enum.Font.Gotham
status.TextSize = 11
status.TextColor3 = Color3.fromRGB(80, 80, 80)
status.TextXAlignment = Enum.TextXAlignment.Left
status.Parent = main

local codeLabel = Instance.new("TextLabel")
codeLabel.Size = UDim2.new(1, -24, 0, 20)
codeLabel.Position = UDim2.fromOffset(12, 108)
codeLabel.BackgroundTransparency = 1
codeLabel.Text = "KODE TERDETEKSI"
codeLabel.Font = Enum.Font.GothamBold
codeLabel.TextSize = 11
codeLabel.TextColor3 = Color3.fromRGB(50, 50, 50)
codeLabel.TextXAlignment = Enum.TextXAlignment.Left
codeLabel.Parent = main

local codeBox = Instance.new("TextBox")
codeBox.Name = "DetectedCode"
codeBox.Size = UDim2.new(1, -24, 0, 38)
codeBox.Position = UDim2.fromOffset(12, 130)
codeBox.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
codeBox.TextColor3 = Color3.fromRGB(20, 20, 20)
codeBox.PlaceholderText = "Belum ada kode yang terdeteksi"
codeBox.PlaceholderColor3 = Color3.fromRGB(130, 130, 130)
codeBox.Font = Enum.Font.GothamBold
codeBox.TextSize = 15
codeBox.ClearTextOnFocus = false
codeBox.Text = ""
codeBox.Parent = main
Instance.new("UICorner", codeBox).CornerRadius = UDim.new(0, 6)

local riddleLabel = Instance.new("TextLabel")
riddleLabel.Size = UDim2.new(1, -24, 0, 20)
riddleLabel.Position = UDim2.fromOffset(12, 108)
riddleLabel.BackgroundTransparency = 1
riddleLabel.Text = "TEKA-TEKI TERAKHIR"
riddleLabel.Font = Enum.Font.GothamBold
riddleLabel.TextSize = 11
riddleLabel.TextColor3 = Color3.fromRGB(50, 50, 50)
riddleLabel.TextXAlignment = Enum.TextXAlignment.Left
riddleLabel.Visible = false
riddleLabel.Parent = main

local riddleBox = Instance.new("TextLabel")
riddleBox.Name = "DetectedRiddle"
riddleBox.Size = UDim2.new(1, -24, 0, 100)
riddleBox.Position = UDim2.fromOffset(12, 130)
riddleBox.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
riddleBox.TextColor3 = Color3.fromRGB(25, 25, 25)
riddleBox.Font = Enum.Font.Gotham
riddleBox.TextSize = 13
riddleBox.TextWrapped = true
riddleBox.TextYAlignment = Enum.TextYAlignment.Top
riddleBox.TextXAlignment = Enum.TextXAlignment.Left
riddleBox.Text = "Belum ada teka-teki yang terdeteksi."
riddleBox.Visible = false
riddleBox.Parent = main
Instance.new("UICorner", riddleBox).CornerRadius = UDim.new(0, 6)

local redeemButton = Instance.new("TextButton")
redeemButton.Name = "RedeemButton"
redeemButton.Size = UDim2.new(1, -24, 0, 34)
redeemButton.Position = UDim2.fromOffset(12, 178)
redeemButton.BackgroundColor3 = Color3.fromRGB(70, 155, 105)
redeemButton.TextColor3 = Color3.fromRGB(255, 255, 255)
redeemButton.Font = Enum.Font.GothamBold
redeemButton.TextSize = 13
redeemButton.Text = "REDEEM"
redeemButton.Parent = main
Instance.new("UICorner", redeemButton).CornerRadius = UDim.new(0, 6)

local hint = Instance.new("TextLabel")
hint.Size = UDim2.new(1, -24, 0, 54)
hint.Position = UDim2.fromOffset(12, 222)
hint.BackgroundTransparency = 1
hint.Text = "Kode akan mengisi kolom redeem milik game ini jika path UI dikonfigurasi."
hint.Font = Enum.Font.Gotham
hint.TextSize = 10
hint.TextWrapped = true
hint.TextColor3 = Color3.fromRGB(95, 95, 95)
hint.TextXAlignment = Enum.TextXAlignment.Left
hint.Parent = main

local activeTab = "CODE"
local function showTab(tab)
    activeTab = tab
    local isCode = tab == "CODE"
    codeLabel.Visible = isCode
    codeBox.Visible = isCode
    redeemButton.Visible = isCode
    riddleLabel.Visible = not isCode
    riddleBox.Visible = not isCode
    hint.Visible = isCode
    codeTab.BackgroundColor3 = isCode and Color3.fromRGB(175, 215, 255) or Color3.fromRGB(220, 220, 220)
    riddleTab.BackgroundColor3 = (not isCode) and Color3.fromRGB(175, 215, 255) or Color3.fromRGB(220, 220, 220)
end
codeTab.MouseButton1Click:Connect(function() showTab("CODE") end)
riddleTab.MouseButton1Click:Connect(function() showTab("RIDDLE") end)
showTab("CODE")

-- This button only fills the explicitly configured redeem TextBox in an
-- experience the user owns or is authorized to modify. It never presses
-- the game's submit/redeem button.
redeemButton.Activated:Connect(function()
    local code = normalize(codeBox.Text)
    if code == "" then
        status.Text = "Belum ada kode. Tunggu deteksi chat atau masukkan kode."
        return
    end

    local ownBox = findOwnRedeemBox()
    if ownBox then
        ownBox.Text = code
        status.Text = "Kolom game milikmu terisi. Tekan Redeem di game secara manual."
    else
        status.Text = "Kolom redeem tidak ditemukan. Fitur ini hanya untuk UI game milikmu yang dikonfigurasi."
    end
end)

local function onIncomingMessage(text, source)

    text = normalize(text)
    if text == "" then return end
    pushMessage(text)

    local code = extractCode(text)
    if code and code ~= lastCode then
        lastCode = code
        codeBox.Text = code
        status.Text = "Kode terdeteksi dari " .. (source or "pesan") .. ": " .. code

        -- Auto-fill ONLY the explicitly configured TextBox in your own game.
        local ownBox = findOwnRedeemBox()
        if ownBox then
            ownBox.Text = code
            status.Text = "Kode terdeteksi dari " .. (source or "pesan") .. ". Kolom game milikmu terisi."
        else
            status.Text = "Kode terdeteksi. Kolom redeem game milikmu belum dikonfigurasi."
        end
    end

    if looksLikeRiddle(text) and text ~= lastRiddle then
        lastRiddle = text
        riddleBox.Text = text .. "\n\n[Pesan tertangkap otomatis. Hubungkan layanan jawaban milik game untuk solusi otomatis.]"
        if not code then status.Text = "Teka-teki terdeteksi dari " .. (source or "pesan") .. "." end
    end
end

-- Official TextChatService client event.
local chatConnected = pcall(function()
    TextChatService.MessageReceived:Connect(function(message)
        if message and message.Text then
            onIncomingMessage(message.Text, "TextChatService")
        end
    end)
end)

if not chatConnected then
    status.Text = "TextChatService tidak tersedia; mencoba chat lama Roblox."
end

-- Support the older default chat display if TextChatService is not enabled.
-- This reads only the player's visible legacy chat UI; it does not inspect remotes.
local function attachLegacyChat()
    local ok, chatEvents = pcall(function()
        return player:WaitForChild("PlayerGui"):WaitForChild("Chat", 5)
    end)
    if not ok or not chatEvents then return end
    local function watchDescendant(obj)
        if obj:IsA("TextLabel") then
            obj:GetPropertyChangedSignal("Text"):Connect(function()
                local t = obj.Text
                if t and t ~= "" then onIncomingMessage(t, "chat lama Roblox") end
            end)
            if obj.Text and obj.Text ~= "" then onIncomingMessage(obj.Text, "chat lama Roblox") end
        end
    end
    for _, obj in ipairs(chatEvents:GetDescendants()) do watchDescendant(obj) end
    chatEvents.DescendantAdded:Connect(watchDescendant)
end

task.spawn(attachLegacyChat)

-- Drag panel using the title area; supports mouse and Android touch.
title.Active = true
local dragging = false
local dragInput = nil
local dragStart = nil
local startPosition = nil

title.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragInput = input
        dragStart = input.Position
        startPosition = main.Position

        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                dragging = false
                dragInput = nil
            end
        end)
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if not dragging then return end

    local isMouseMove = input.UserInputType == Enum.UserInputType.MouseMovement
    local isTouchMove = input.UserInputType == Enum.UserInputType.Touch
    if isMouseMove or isTouchMove then
        local delta = input.Position - dragStart
        main.Position = UDim2.new(
            startPosition.X.Scale,
            startPosition.X.Offset + delta.X,
            startPosition.Y.Scale,
            startPosition.Y.Offset + delta.Y
        )
    end
end)

print("Sammy Helper Studio Fixed loaded: CODE + RIDDLE + touch drag")
