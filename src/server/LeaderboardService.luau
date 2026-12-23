--!nocheck
-- Placar da praça: 💪 Força, ⚡ Velocidade e 💰 Moedas totais (top 10).
-- Usa OrderedDataStore; se não estiver disponível (ex.: Studio sem acesso às APIs),
-- mostra só os jogadores deste servidor.
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)

local LeaderboardService = {}
local S

local BOARDS = {
	{ key = "Strength", store = "LB_Strength", title = "💪 Força", field = "Strength" },
	{ key = "Speed", store = "LB_Speed", title = "⚡ Velocidade", field = "Speed" },
	{ key = "Coins", store = "LB_Coins", title = "💰 Moedas totais", field = "TotalCoins" },
}
local MAX_VALUE = 2 ^ 52
local MEDALS = { "🥇", "🥈", "🥉" }

local stores = {} -- [key] = OrderedDataStore | nil
local storeBroken = {} -- [key] = true depois de uma falha que não adianta repetir
local nameCache = {} -- [userId] = nome
local lastPush = {} -- [Player] = os.clock()
local rows = {} -- [key] = { TextLabel, ... }

local function value(data, field)
	local v = tonumber(data and data[field]) or 0
	if v ~= v or v < 0 then
		return 0
	end
	return math.floor(math.min(v, MAX_VALUE))
end

local function nameOf(userId)
	userId = tonumber(userId)
	if not userId then
		return "?"
	end
	local player = Players:GetPlayerByUserId(userId)
	if player then
		nameCache[userId] = player.DisplayName
		return player.DisplayName
	end
	if nameCache[userId] then
		return nameCache[userId]
	end
	local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
	if not ok or not name then
		return "Jogador " .. userId -- falha passageira: não guarda, tenta na próxima atualização
	end
	nameCache[userId] = name
	return name
end

local function noApi(err)
	return string.find(tostring(err), "StudioAccessToApisNotAllowed", 1, true) ~= nil
end

----------------------------------------------------------------------
-- Painéis (SurfaceGui na frente de cada placa)
----------------------------------------------------------------------
local function buildPanel(board, part)
	local accent = part:GetAttribute("Accent") or Color3.fromRGB(255, 220, 80)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "LBGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0
	gui.MaxDistance = 160
	gui.Parent = part

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(25, 25, 40)
	bg.BackgroundTransparency = 0.1
	bg.BorderSizePixel = 0
	bg.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 8
	stroke.Color = accent
	stroke.Parent = bg

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.new(1, -20, 0.11, 0)
	title.Position = UDim2.new(0, 10, 0.015, 0)
	title.BackgroundColor3 = accent
	title.BorderSizePixel = 0
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.TextColor3 = Color3.new(1, 1, 1)
	title.Text = board.title
	title.Parent = bg
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.2, 0)
	corner.Parent = title
	local ts = Instance.new("UIStroke")
	ts.Thickness = 3
	ts.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	ts.Parent = title

	local list = {}
	local size = Config.LeaderboardSize or 10
	local top, h = 0.14, 0.84 / size
	for i = 1, size do
		local row = Instance.new("TextLabel")
		row.Name = "Row" .. i
		row.Size = UDim2.new(1, -24, h * 0.92, 0)
		row.Position = UDim2.new(0, 12, top + (i - 1) * h, 0)
		row.BackgroundColor3 = (i % 2 == 0) and Color3.fromRGB(45, 45, 65) or Color3.fromRGB(35, 35, 52)
		row.BackgroundTransparency = 0.2
		row.BorderSizePixel = 0
		row.Font = Enum.Font.FredokaOne
		row.TextScaled = true
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.RichText = true
		row.TextColor3 = i <= 3 and Color3.fromRGB(255, 230, 120) or Color3.new(1, 1, 1)
		row.Text = (MEDALS[i] or (i .. ".")) .. " —"
		row.Parent = bg
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 8)
		pad.PaddingRight = UDim.new(0, 8)
		pad.PaddingTop = UDim.new(0.12, 0)
		pad.PaddingBottom = UDim.new(0.12, 0)
		pad.Parent = row
		list[i] = row
	end
	rows[board.key] = list
end

local function render(board, entries)
	local list = rows[board.key]
	if not list then
		return
	end
	for i, row in ipairs(list) do
		local e = entries[i]
		local rank = MEDALS[i] or (i .. ".")
		if e then
			row.Text = ('%s %s  <font color="#7CFF7C">%s</font>'):format(rank, e.name, Format.Short(e.value))
		else
			row.Text = rank .. " —"
		end
	end
end

----------------------------------------------------------------------
-- OrderedDataStore
----------------------------------------------------------------------
local function pushPlayer(player)
	local data = S.Data.Get(player)
	-- progresso que não veio do DataStore (falha ao carregar) apagaria o recorde de verdade
	if not data or not S.Data.CanSave(player) then
		return
	end
	lastPush[player] = os.clock()
	for _, board in ipairs(BOARDS) do
		local store = stores[board.key]
		if store and not storeBroken[board.key] then
			local v = value(data, board.field)
			local ok, err = pcall(store.SetAsync, store, tostring(player.UserId), v)
			if not ok then
				warn("[Leaderboard] Falha ao salvar " .. board.store .. ": " .. tostring(err))
				if noApi(err) then
					storeBroken[board.key] = true
				end
			end
		end
	end
end
LeaderboardService.Push = pushPlayer

local function fetch(board)
	local merged = {} -- [userId] = value
	local store = stores[board.key]
	if store and not storeBroken[board.key] then
		local ok, pages = pcall(store.GetSortedAsync, store, false, Config.LeaderboardSize or 10)
		if ok and pages then
			local okPage, page = pcall(pages.GetCurrentPage, pages)
			if okPage and page then
				for _, item in ipairs(page) do
					local id = tonumber(item.key)
					if id then
						merged[id] = tonumber(item.value) or 0
					end
				end
			end
		else
			warn("[Leaderboard] Falha ao ler " .. board.store .. ": " .. tostring(pages))
			if noApi(pages) then
				storeBroken[board.key] = true
			end
		end
	end
	-- jogadores deste servidor sempre com o valor ao vivo
	for player, data in pairs(S.Data.All()) do
		if player.Parent then
			local v = value(data, board.field)
			if not merged[player.UserId] or v > merged[player.UserId] then
				merged[player.UserId] = v
			end
		end
	end
	local entries = {}
	for id, v in pairs(merged) do
		table.insert(entries, { id = id, value = v })
	end
	table.sort(entries, function(a, b)
		if a.value ~= b.value then
			return a.value > b.value
		end
		return a.id < b.id
	end)
	local size = Config.LeaderboardSize or 10
	for i = #entries, size + 1, -1 do
		entries[i] = nil
	end
	for _, e in ipairs(entries) do
		e.name = nameOf(e.id)
	end
	return entries
end

function LeaderboardService.Refresh()
	for _, board in ipairs(BOARDS) do
		local ok, entries = pcall(fetch, board)
		if ok then
			render(board, entries)
		else
			warn("[Leaderboard] " .. tostring(entries))
		end
	end
end

function LeaderboardService.Init(services)
	S = services
	for _, board in ipairs(BOARDS) do
		local ok, store = pcall(DataStoreService.GetOrderedDataStore, DataStoreService, board.store)
		stores[board.key] = ok and store or nil
	end

	local panels = S.MapRefs and S.MapRefs.Leaderboard
	if panels then
		for _, board in ipairs(BOARDS) do
			local part = panels[board.key]
			if part then
				buildPanel(board, part)
			end
		end
	end

	Players.PlayerAdded:Connect(function(player)
		lastPush[player] = os.clock() -- primeiro envio depois do intervalo
	end)
	Players.PlayerRemoving:Connect(function(player)
		if S.Data.Get(player) then
			pushPlayer(player)
		end
		lastPush[player] = nil
	end)

	-- envia cada jogador ao OrderedDataStore a cada LeaderboardSave segundos
	task.spawn(function()
		while true do
			task.wait(5)
			local now = os.clock()
			for player in pairs(S.Data.All()) do
				if player.Parent and now - (lastPush[player] or 0) >= (Config.LeaderboardSave or 120) then
					lastPush[player] = now
					task.spawn(pushPlayer, player)
				end
			end
		end
	end)

	-- atualiza os painéis
	task.spawn(function()
		task.wait(5)
		while true do
			LeaderboardService.Refresh()
			task.wait(Config.LeaderboardRefresh or 60)
		end
	end)
end

return LeaderboardService
