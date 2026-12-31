-- YURI AI HUB | loader.lua
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then return end

local REPO_BASE = "https://raw.githubusercontent.com/garitogameslive-ui/Yuri-AI-Hub/main/"
local ICON_ID = "rbxassetid://81069588413317"

local function notify(text)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = "Yuri AI Hub",
			Text = text,
			Duration = 4,
			Icon = ICON_ID,
		})
	end)
end

-- Splash rápida
pcall(function()
	local pg = LocalPlayer:WaitForChild("PlayerGui", 10)
	if not pg then return end
	local old = pg:FindFirstChild("YuriAIHub_Splash")
	if old then old:Destroy() end

	local gui = Instance.new("ScreenGui")
	gui.Name = "YuriAIHub_Splash"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 500
	gui.Parent = pg

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromOffset(300, 92)
	frame.Position = UDim2.new(0.5, -150, 0.5, -46)
	frame.BackgroundColor3 = Color3.fromRGB(16, 13, 27)
	frame.Parent = gui
	Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 12)
	local stroke = Instance.new("UIStroke", frame)
	stroke.Color = Color3.fromRGB(168, 85, 247)
	stroke.Thickness = 1.6

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -16, 1, 0)
	lbl.Position = UDim2.fromOffset(8, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 14
	lbl.RichText = true
	lbl.Text = '<font color="#FFFFFF">YURI AI HUB</font> <font color="#C084FC">• giselecorreglian</font>'
	lbl.Parent = frame

	task.delay(1.4, function()
		if gui.Parent then gui:Destroy() end
	end)
end)

local url = REPO_BASE .. "ai_hub.lua?cb=" .. tostring(os.time()) .. "_" .. tostring(math.random(1000, 9999))
local ok, src = pcall(function() return game:HttpGet(url, true) end)
if not ok or type(src) ~= "string" or #src < 20 then
	notify("Falha ao baixar ai_hub.lua do GitHub.")
	return
end

local fn, err = loadstring(src)
if type(fn) ~= "function" then
	notify("Erro de sintaxe no ai_hub.lua: " .. tostring(err))
	return
end

local runOk, runErr = pcall(fn)
if not runOk then
	notify("Falha ao iniciar Yuri AI Hub: " .. tostring(runErr))
end
