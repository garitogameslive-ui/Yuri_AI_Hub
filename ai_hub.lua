-- YURI AI HUB | ai_hub.lua
local Players = game:GetService("Players")
local PathfindingService = game:GetService("PathfindingService")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then return end

-- Opcional: coloque aqui o URL do seu proxy/backend que chama a IA (nunca coloque API key no script)
local AI_ENDPOINT_URL = ""
local ICON_ID = "rbxassetid://81069588413317"

local State = {
	ChatHistory = {}, -- [Name] = { { text = ..., time = ... } }
	SelectedPlayer = "scardog233",
	FollowEnabled = false,
	PatrolEnabled = false,
	AutoReplyEnabled = false,
	LastRepliedStamp = {},
	SoloHistory = {},
	Destroyed = false,
}

local function notifyRoblox(title, text, duration)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = title or "Yuri AI Hub",
			Text = text or "",
			Duration = duration or 4,
			Icon = ICON_ID,
		})
	end)
end

local function recordMessage(playerName, text)
	if not playerName or not text or text == "" then return end
	State.ChatHistory[playerName] = State.ChatHistory[playerName] or {}
	table.insert(State.ChatHistory[playerName], { text = text, time = os.clock() })
end

local function sendChat(msg)
	if not msg or msg == "" then return end
	local sent = false
	pcall(function()
		if TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
			local channels = TextChatService:FindFirstChild("TextChannels")
			local general = channels and (channels:FindFirstChild("RBXGeneral") or channels:FindFirstChild("General"))
			if general and general.SendAsync then
				general:SendAsync(msg)
				sent = true
			end
		end
	end)
	if not sent then
		pcall(function()
			local ev = ReplicatedStorage:FindFirstChild("DefaultChatSystemChatEvents")
			local req = ev and ev:FindFirstChild("SayMessageRequest")
			if req then req:FireServer(msg, "All") end
		end)
	end
end

-- Escuta TextChatService
pcall(function()
	TextChatService.MessageReceived:Connect(function(msg)
		if msg and msg.TextSource then
			local plr = Players:GetPlayerByUserId(msg.TextSource.UserId)
			local name = plr and plr.Name or tostring(msg.TextSource.UserId)
			recordMessage(name, msg.Text)
		end
	end)
end)

-- Escuta chat legado (quando existir)
task.spawn(function()
	local function hookPlayer(plr)
		plr.Chatted:Connect(function(msg)
			recordMessage(plr.Name, msg)
		end)
	end
	for _, p in ipairs(Players:GetPlayers()) do hookPlayer(p) end
	Players.PlayerAdded:Connect(hookPlayer)
end)

local function askAI(promptText, mode)
	if AI_ENDPOINT_URL ~= "" and type(request) == "function" then
		local ok, res = pcall(function()
			return request({
				Url = AI_ENDPOINT_URL,
				Method = "POST",
				Headers = { ["Content-Type"] = "application/json" },
				Body = HttpService:JSONEncode({ prompt = promptText, mode = mode or "solo" }),
			})
		end)
		if ok and res and res.Body then
			local decodedOk, data = pcall(function() return HttpService:JSONDecode(res.Body) end)
			if decodedOk and type(data) == "table" and type(data.reply) == "string" then
				return data.reply
			end
			return tostring(res.Body)
		end
	end

	local low = string.lower(tostring(promptText or ""))
	if string.find(low, "oi", 1, true) or string.find(low, "ola", 1, true) or string.find(low, "olá", 1, true) then
		return "Opa! Tô on no Yuri AI Hub."
	elseif string.find(low, "segue", 1, true) or string.find(low, "vem", 1, true) then
		State.FollowEnabled = true
		return "Ativando modo seguir!"
	elseif string.find(low, "parar", 1, true) or string.find(low, "fica", 1, true) then
		State.FollowEnabled = false
		State.PatrolEnabled = false
		return "Parando movimento."
	end
	return "Entendi: " .. tostring(promptText)
end

local function moveToPosition(targetPos)
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or not root then return end

	local path = PathfindingService:CreatePath({
		AgentRadius = 2,
		AgentHeight = 5,
		AgentCanJump = true,
	})
	local ok = pcall(function() path:ComputeAsync(root.Position, targetPos) end)
	if ok and path.Status == Enum.PathStatus.Success then
		for _, wp in ipairs(path:GetWaypoints()) do
			if State.Destroyed then return end
			if wp.Action == Enum.PathWaypointAction.Jump then
				hum.Jump = true
			end
			hum:MoveTo(wp.Position)
			hum.MoveToFinished:Wait()
		end
	else
		hum:MoveTo(targetPos)
	end
end

local function replyToPlayer(playerName, sendToChat)
	playerName = (playerName and playerName ~= "") and playerName or State.SelectedPlayer
	if not playerName or playerName == "" then
		notifyRoblox("Yuri AI Hub", "Escolha uma pessoa no seletor primeiro.")
		return
	end

	local hist = State.ChatHistory[playerName]
	if not hist or #hist == 0 then
		notifyRoblox("Yuri AI Hub", playerName .. " não disse nada no chat.")
		return
	end

	local last = hist[#hist]
	local reply = askAI(last.text, "reply:" .. playerName)
	local line = "@" .. playerName .. " " .. reply
	if sendToChat then
		sendChat(line)
	end
	notifyRoblox("Yuri AI Hub", "Respondeu " .. playerName .. ": " .. reply, 3.5)
end

-- UI principal
local playerGui = LocalPlayer:WaitForChild("PlayerGui")
local old = playerGui:FindFirstChild("YuriAIHub_Main")
if old then old:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "YuriAIHub_Main"
gui.ResetOnSpawn = false
gui.Parent = playerGui

local main = Instance.new("Frame")
main.Size = UDim2.fromOffset(420, 360)
main.Position = UDim2.new(0.5, -210, 0.5, -180)
main.BackgroundColor3 = Color3.fromRGB(16, 13, 27)
main.Active = true
main.Draggable = true
main.Parent = gui
Instance.new("UICorner", main).CornerRadius = UDim.new(0, 12)
local stroke = Instance.new("UIStroke", main)
stroke.Color = Color3.fromRGB(168, 85, 247)
stroke.Thickness = 1.5

local top = Instance.new("Frame")
top.Size = UDim2.new(1, 0, 0, 38)
top.BackgroundColor3 = Color3.fromRGB(25, 20, 40)
top.Parent = main
Instance.new("UICorner", top).CornerRadius = UDim.new(0, 12)

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -80, 1, 0)
title.Position = UDim2.fromOffset(10, 0)
title.BackgroundTransparency = 1
title.Text = "YURI AI HUB  •  giselecorreglian"
title.TextColor3 = Color3.fromRGB(216, 180, 254)
title.Font = Enum.Font.GothamBold
title.TextSize = 13
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = top

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.fromOffset(28, 26)
closeBtn.Position = UDim2.new(1, -36, 0.5, -13)
closeBtn.BackgroundColor3 = Color3.fromRGB(220, 38, 38)
closeBtn.Text = "X"
closeBtn.TextColor3 = Color3.new(1, 1, 1)
closeBtn.Font = Enum.Font.GothamBold
closeBtn.Parent = top
Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 6)

-- Abas
local tabsBar = Instance.new("Frame")
tabsBar.Size = UDim2.new(1, -16, 0, 30)
tabsBar.Position = UDim2.fromOffset(8, 44)
tabsBar.BackgroundTransparency = 1
tabsBar.Parent = main
local tabsLayout = Instance.new("UIListLayout", tabsBar)
tabsLayout.FillDirection = Enum.FillDirection.Horizontal
tabsLayout.Padding = UDim.new(0, 6)

local pages = {}
local function makePage(name)
	local p = Instance.new("Frame")
	p.Name = name
	p.Size = UDim2.new(1, -16, 1, -84)
	p.Position = UDim2.fromOffset(8, 78)
	p.BackgroundTransparency = 1
	p.Visible = false
	p.Parent = main
	pages[name] = p
	return p
end

local function showPage(name)
	for k, p in pairs(pages) do p.Visible = (k == name) end
end

local function makeTabBtn(text, pageName)
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(128, 28)
	b.BackgroundColor3 = Color3.fromRGB(36, 30, 58)
	b.Text = text
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 11
	b.Parent = tabsBar
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
	b.MouseButton1Click:Connect(function() showPage(pageName) end)
end

local pPlayers = makePage("Players")
local pSolo = makePage("Solo")
local pMove = makePage("Move")
makeTabBtn("Seletor / Chat", "Players")
makeTabBtn("Chat Solo IA", "Solo")
makeTabBtn("Movimento IA", "Move")

-- Página 1: Seletor de pessoas + responder
local targetBox = Instance.new("TextBox")
targetBox.Size = UDim2.new(1, -104, 0, 28)
targetBox.Position = UDim2.fromOffset(0, 0)
targetBox.PlaceholderText = "Digite ou escolha (ex.: scardog233)"
targetBox.Text = State.SelectedPlayer
targetBox.TextColor3 = Color3.new(1, 1, 1)
targetBox.BackgroundColor3 = Color3.fromRGB(30, 25, 48)
targetBox.Font = Enum.Font.Gotham
targetBox.TextSize = 12
targetBox.Parent = pPlayers
Instance.new("UICorner", targetBox).CornerRadius = UDim.new(0, 6)

local refreshBtn = Instance.new("TextButton")
refreshBtn.Size = UDim2.fromOffset(96, 28)
refreshBtn.Position = UDim2.new(1, -96, 0, 0)
refreshBtn.BackgroundColor3 = Color3.fromRGB(59, 130, 246)
refreshBtn.Text = "Atualizar"
refreshBtn.TextColor3 = Color3.new(1, 1, 1)
refreshBtn.Font = Enum.Font.GothamBold
refreshBtn.TextSize = 11
refreshBtn.Parent = pPlayers
Instance.new("UICorner", refreshBtn).CornerRadius = UDim.new(0, 6)

local replyChatBtn = Instance.new("TextButton")
replyChatBtn.Size = UDim2.new(0.5, -4, 0, 32)
replyChatBtn.Position = UDim2.fromOffset(0, 34)
replyChatBtn.BackgroundColor3 = Color3.fromRGB(147, 51, 234)
replyChatBtn.Text = "Ver & Responder"
replyChatBtn.TextColor3 = Color3.new(1, 1, 1)
replyChatBtn.Font = Enum.Font.GothamBold
replyChatBtn.TextSize = 12
replyChatBtn.Parent = pPlayers
Instance.new("UICorner", replyChatBtn).CornerRadius = UDim.new(0, 6)

local autoBtn = Instance.new("TextButton")
autoBtn.Size = UDim2.new(0.5, -4, 0, 32)
autoBtn.Position = UDim2.new(0.5, 4, 0, 34)
autoBtn.BackgroundColor3 = Color3.fromRGB(55, 65, 81)
autoBtn.Text = "Auto-Reply: OFF"
autoBtn.TextColor3 = Color3.new(1, 1, 1)
autoBtn.Font = Enum.Font.GothamBold
autoBtn.TextSize = 12
autoBtn.Parent = pPlayers
Instance.new("UICorner", autoBtn).CornerRadius = UDim.new(0, 6)

local listFrame = Instance.new("ScrollingFrame")
listFrame.Size = UDim2.new(1, 0, 1, -74)
listFrame.Position = UDim2.fromOffset(0, 74)
listFrame.BackgroundColor3 = Color3.fromRGB(12, 10, 20)
listFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
listFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
listFrame.Parent = pPlayers
Instance.new("UICorner", listFrame).CornerRadius = UDim.new(0, 6)
local listLayout = Instance.new("UIListLayout", listFrame)
listLayout.Padding = UDim.new(0, 4)

local function rebuildPlayerList()
	for _, ch in ipairs(listFrame:GetChildren()) do
		if ch:IsA("TextButton") then ch:Destroy() end
	end
	local filter = string.lower(targetBox.Text or "")
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer then
			if filter == "" or string.find(string.lower(plr.Name), filter, 1, true) or string.find(string.lower(plr.DisplayName), filter, 1, true) then
				local b = Instance.new("TextButton")
				b.Size = UDim2.new(1, -8, 0, 28)
				local count = State.ChatHistory[plr.Name] and #State.ChatHistory[plr.Name] or 0
				b.Text = string.format("%s (@%s) • %d msgs", plr.DisplayName, plr.Name, count)
				b.BackgroundColor3 = (State.SelectedPlayer == plr.Name) and Color3.fromRGB(126, 34, 206) or Color3.fromRGB(28, 24, 44)
				b.TextColor3 = Color3.new(1, 1, 1)
				b.Font = Enum.Font.GothamSemibold
				b.TextSize = 11
				b.Parent = listFrame
				Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
				b.MouseButton1Click:Connect(function()
					State.SelectedPlayer = plr.Name
					targetBox.Text = plr.Name
					rebuildPlayerList()
				end)
			end
		end
	end
end

refreshBtn.MouseButton1Click:Connect(rebuildPlayerList)
targetBox:GetPropertyChangedSignal("Text"):Connect(function()
	State.SelectedPlayer = targetBox.Text
	rebuildPlayerList()
end)
replyChatBtn.MouseButton1Click:Connect(function()
	State.SelectedPlayer = targetBox.Text
	replyToPlayer(State.SelectedPlayer, true)
end)
autoBtn.MouseButton1Click:Connect(function()
	State.AutoReplyEnabled = not State.AutoReplyEnabled
	autoBtn.Text = State.AutoReplyEnabled and "Auto-Reply: ON" or "Auto-Reply: OFF"
	autoBtn.BackgroundColor3 = State.AutoReplyEnabled and Color3.fromRGB(16, 185, 129) or Color3.fromRGB(55, 65, 81)
end)

-- Página 2: Chat Solo com a IA
local soloScroll = Instance.new("ScrollingFrame")
soloScroll.Size = UDim2.new(1, 0, 1, -40)
soloScroll.BackgroundColor3 = Color3.fromRGB(12, 10, 20)
soloScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
soloScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
soloScroll.Parent = pSolo
Instance.new("UICorner", soloScroll).CornerRadius = UDim.new(0, 6)
local soloLayout = Instance.new("UIListLayout", soloScroll)
soloLayout.Padding = UDim.new(0, 4)

local function addSoloLine(txt)
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(1, -8, 0, 0)
	l.AutomaticSize = Enum.AutomaticSize.Y
	l.TextWrapped = true
	l.BackgroundTransparency = 1
	l.TextColor3 = Color3.new(1, 1, 1)
	l.Font = Enum.Font.Gotham
	l.TextSize = 11
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Text = txt
	l.Parent = soloScroll
end

local soloBox = Instance.new("TextBox")
soloBox.Size = UDim2.new(1, -84, 0, 32)
soloBox.Position = UDim2.new(0, 0, 1, -32)
soloBox.PlaceholderText = "Conversar só com a IA..."
soloBox.Text = ""
soloBox.TextColor3 = Color3.new(1, 1, 1)
soloBox.BackgroundColor3 = Color3.fromRGB(30, 25, 48)
soloBox.Font = Enum.Font.Gotham
soloBox.TextSize = 12
soloBox.Parent = pSolo
Instance.new("UICorner", soloBox).CornerRadius = UDim.new(0, 6)

local soloSend = Instance.new("TextButton")
soloSend.Size = UDim2.fromOffset(76, 32)
soloSend.Position = UDim2.new(1, -76, 1, -32)
soloSend.BackgroundColor3 = Color3.fromRGB(16, 185, 129)
soloSend.Text = "Enviar"
soloSend.TextColor3 = Color3.new(1, 1, 1)
soloSend.Font = Enum.Font.GothamBold
soloSend.TextSize = 12
soloSend.Parent = pSolo
Instance.new("UICorner", soloSend).CornerRadius = UDim.new(0, 6)

soloSend.MouseButton1Click:Connect(function()
	local txt = soloBox.Text
	if txt == "" then return end
	soloBox.Text = ""
	addSoloLine("Você: " .. txt)
	task.spawn(function()
		local r = askAI(txt, "solo")
		addSoloLine("Yuri AI: " .. r)
	end)
end)

-- Página 3: Movimento IA
local function makeMoveBtn(y, text, col, fn)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, 0, 0, 36)
	b.Position = UDim2.fromOffset(0, y)
	b.BackgroundColor3 = col
	b.Text = text
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 12
	b.Parent = pMove
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 7)
	b.MouseButton1Click:Connect(function() pcall(fn, b) end)
	return b
end

makeMoveBtn(0, "Seguir Alvo (Pathfinding): OFF", Color3.fromRGB(147, 51, 234), function(b)
	State.FollowEnabled = not State.FollowEnabled
	b.Text = State.FollowEnabled and "Seguir Alvo (Pathfinding): ON" or "Seguir Alvo (Pathfinding): OFF"
end)
makeMoveBtn(44, "Patrulhar Área (Pathfinding): OFF", Color3.fromRGB(59, 130, 246), function(b)
	State.PatrolEnabled = not State.PatrolEnabled
	b.Text = State.PatrolEnabled and "Patrulhar Área (Pathfinding): ON" or "Patrulhar Área (Pathfinding): OFF"
end)
makeMoveBtn(88, "Ir até o Alvo Agora", Color3.fromRGB(16, 185, 129), function()
	local plr = Players:FindFirstChild(targetBox.Text)
	local root = plr and plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
	if root then moveToPosition(root.Position) else notifyRoblox("Yuri AI Hub", "Alvo não encontrado.") end
end)
makeMoveBtn(132, "Parar Todos os Movimentos", Color3.fromRGB(220, 38, 38), function()
	State.FollowEnabled = false
	State.PatrolEnabled = false
	local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
	local root = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	if hum and root then hum:MoveTo(root.Position) end
end)

closeBtn.MouseButton1Click:Connect(function()
	State.Destroyed = true
	State.FollowEnabled = false
	State.PatrolEnabled = false
	gui:Destroy()
end)

-- Loops de movimento e auto-reply
task.spawn(function()
	local angles = { 0, 90, 180, 270 }
	local idx = 1
	while not State.Destroyed do
		if State.FollowEnabled then
			local plr = Players:FindFirstChild(targetBox.Text)
			local root = plr and plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
			if root then
				moveToPosition(root.Position - root.CFrame.LookVector * 4)
			end
		elseif State.PatrolEnabled then
			local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
			if myRoot then
				local rad = math.rad(angles[idx])
				idx = (idx % #angles) + 1
				moveToPosition(myRoot.Position + Vector3.new(math.cos(rad) * 18, 0, math.sin(rad) * 18))
			end
		end

		if State.AutoReplyEnabled and State.SelectedPlayer ~= "" then
			local hist = State.ChatHistory[State.SelectedPlayer]
			if hist and #hist > 0 then
				local last = hist[#hist]
				if State.LastRepliedStamp[State.SelectedPlayer] ~= last.time then
					State.LastRepliedStamp[State.SelectedPlayer] = last.time
					replyToPlayer(State.SelectedPlayer, true)
				end
			end
		end
		task.wait(1.2)
	end
end)

rebuildPlayerList()
showPage("Players")
notifyRoblox("Yuri AI Hub", "Carregado! Seletor, Chat Solo e Movimento ativos.", 3)
