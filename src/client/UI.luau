--!nocheck
-- Interface do jogador: moedas, botões laterais, loja, pets, índice, renascer e animação de chocar.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Format = require(Shared.Format)
local Remotes = require(Shared.Remotes)
local Widgets = require(script.Parent.Widgets)

local new = Widgets.new
local corner = Widgets.corner
local border = Widgets.border
local label = Widgets.label
local button = Widgets.button

local player = Players.LocalPlayer

local UI = {}

local GREEN = Color3.fromRGB(80, 205, 90)
local RED = Color3.fromRGB(235, 80, 80)
local GRAY = Color3.fromRGB(140, 140, 150)
local ORANGE = Color3.fromRGB(255, 160, 40)
local BLUE = Color3.fromRGB(70, 150, 255)
local PINK = Color3.fromRGB(255, 90, 160)
local PURPLE = Color3.fromRGB(165, 85, 255)
local PANEL_BG = Color3.fromRGB(255, 248, 235)

local data = nil
local gui
local refs = {}
local currentPanel = nil
local panels = {}
local shopTab = "Axes"
local deleteMode = false
local giftReadyAt = 0

----------------------------------------------------------------------
-- Ações
----------------------------------------------------------------------
local busy = false
local function action(name, arg)
	if busy then
		return
	end
	busy = true
	task.spawn(function()
		pcall(function()
			Remotes.Action:InvokeServer(name, arg)
		end)
		busy = false
	end)
end

----------------------------------------------------------------------
-- Notificações
----------------------------------------------------------------------
function UI.Toast(text, color)
	if not refs.toasts then
		return
	end
	local toast = label({
		Size = UDim2.new(1, 0, 0, 34),
		Text = text,
		TextColor3 = color or Color3.new(1, 1, 1),
		TextTransparency = 1,
		Parent = refs.toasts,
	})
	TweenService:Create(toast, TweenInfo.new(0.2), { TextTransparency = 0 }):Play()
	task.delay(3.2, function()
		-- o toast pode já ter sido removido (limite de 5 na tela)
		if not toast.Parent then
			return
		end
		local t = TweenService:Create(toast, TweenInfo.new(0.4), { TextTransparency = 1 })
		t:Play()
		local stroke = toast:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Transparency = 1
		end
		t.Completed:Wait()
		toast:Destroy()
	end)
	local children = {}
	for _, c in ipairs(refs.toasts:GetChildren()) do
		if c:IsA("TextLabel") then
			table.insert(children, c)
		end
	end
	if #children > 4 then
		children[1]:Destroy()
	end
end

function UI.CoinPopup(amount)
	if not refs.coinFrame then
		return
	end
	local popup = label({
		Size = UDim2.fromOffset(220, 40),
		Position = UDim2.new(0.5, math.random(-60, 60), 1, 6),
		AnchorPoint = Vector2.new(0.5, 0),
		Text = "+$" .. Format.Short(amount),
		TextColor3 = Color3.fromRGB(255, 230, 80),
		Parent = refs.coinFrame,
	})
	local t = TweenService:Create(popup, TweenInfo.new(1, Enum.EasingStyle.Quad), { Position = popup.Position + UDim2.fromOffset(0, 40), TextTransparency = 1 })
	t:Play()
	popup.UIStroke.Transparency = 0.3
	t.Completed:Connect(function()
		popup:Destroy()
	end)
	-- "pulo" do contador
	local scale = refs.coinFrame:FindFirstChild("Bounce")
	if scale then
		scale.Scale = 1.12
		TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
end

----------------------------------------------------------------------
-- Painéis
----------------------------------------------------------------------
local function makePanel(name, title, color)
	local frame = new("Frame", {
		Name = name,
		Size = UDim2.fromOffset(660, 440),
		Position = UDim2.fromScale(0.5, 0.52),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = PANEL_BG,
		Visible = false,
		ZIndex = 5,
		Parent = gui,
	}, { corner(18), border(4) })
	local header = new("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, 56),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Parent = frame,
	}, { corner(18), border(4), Widgets.gradient(color:Lerp(Color3.new(1, 1, 1), 0.2), color:Lerp(Color3.new(0, 0, 0), 0.15)) })
	label({
		Name = "Title",
		Size = UDim2.new(1, -120, 0, 42),
		Position = UDim2.fromOffset(20, 7),
		Text = title,
		TextXAlignment = Enum.TextXAlignment.Left,
		StrokeThickness = 3,
		Parent = header,
	})
	local close = button({ Name = "Close", Text = "X", Color = RED, Size = UDim2.fromOffset(46, 46), Position = UDim2.new(1, 12, 0, -12), AnchorPoint = Vector2.new(1, 0), Parent = frame })
	close.MouseButton1Click:Connect(function()
		UI.Close()
	end)
	local body = new("Frame", {
		Name = "Body",
		Size = UDim2.new(1, -24, 1, -72),
		Position = UDim2.fromOffset(12, 64),
		BackgroundTransparency = 1,
		Parent = frame,
	})
	panels[name] = { frame = frame, body = body, header = header }
	return panels[name]
end

local function scroller(parent, props)
	local s = new("ScrollingFrame", {
		Name = "List",
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position or UDim2.new(),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = Color3.fromRGB(120, 100, 80),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Parent = parent,
	})
	return s
end

local function clear(container)
	for _, child in ipairs(container:GetChildren()) do
		if not child:IsA("UIListLayout") and not child:IsA("UIGridLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
end

----------------------------------------------------------------------
-- Loja
----------------------------------------------------------------------
local function shopRow(list, order, swatch, title, subtitle, buttonText, buttonColor, onClick)
	local row = new("Frame", {
		Size = UDim2.new(1, -12, 0, 74),
		BackgroundColor3 = Color3.new(1, 1, 1),
		LayoutOrder = order,
		Parent = list,
	}, { corner(14), border(3) })
	local icon = new("Frame", {
		Size = UDim2.fromOffset(56, 56),
		Position = UDim2.fromOffset(9, 9),
		BackgroundColor3 = swatch.color or Color3.new(1, 1, 1),
		Parent = row,
	}, { corner(12), border(3) })
	if swatch.egg then
		icon.BackgroundColor3 = Color3.fromRGB(230, 240, 255)
		Widgets.eggViewport(swatch.egg, { Parent = icon })
	elseif swatch.emoji then
		label({ Size = UDim2.fromScale(0.85, 0.85), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Text = swatch.emoji, Parent = icon })
	end
	label({
		Size = UDim2.new(1, -260, 0, 32),
		Position = UDim2.fromOffset(78, 8),
		Text = title,
		TextColor3 = Color3.fromRGB(255, 255, 255),
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = row,
	})
	label({
		Size = UDim2.new(1, -260, 0, 24),
		Position = UDim2.fromOffset(78, 42),
		Text = subtitle,
		TextColor3 = Color3.fromRGB(255, 230, 140),
		TextXAlignment = Enum.TextXAlignment.Left,
		StrokeThickness = 1.5,
		Parent = row,
	})
	local b = button({ Text = buttonText, Color = buttonColor, Size = UDim2.fromOffset(160, 50), Position = UDim2.new(1, -12, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), Parent = row })
	if onClick then
		b.MouseButton1Click:Connect(onClick)
	else
		b.AutoButtonColor = false
	end
	return row, b
end

local function buildShop()
	local panel = panels.Shop
	local list = panel.list
	clear(list)
	panel.prices = {}
	for name, tab in pairs(panel.tabs) do
		Widgets.setButtonColor(tab, name == shopTab and ORANGE or GRAY)
	end
	if not data then
		return
	end
	local coins = player:GetAttribute("Coins") or data.Coins
	if shopTab == "Axes" then
		for i, axe in ipairs(Config.Axes) do
			local text, color, click
			if i <= data.Axe then
				text, color = (i == data.Axe) and "Equipado" or "✔ Tem", GRAY
			elseif i == data.Axe + 1 then
				text = "$" .. Format.Short(axe.price)
				color = coins >= axe.price and GREEN or RED
				click = function()
					action("BuyAxe", i)
				end
			else
				text, color = "🔒", GRAY
			end
			local _, b = shopRow(list, i, { color = axe.color, emoji = "🪓" }, axe.name, "Dano: " .. Format.Short(axe.damage) .. " por golpe", text, color, click)
			if i == data.Axe + 1 then
				table.insert(panel.prices, { button = b, price = axe.price })
			end
		end
	elseif shopTab == "Eggs" then
		for i, egg in ipairs(Config.Eggs) do
			local key = tostring(i)
			local text, color, click
			local buyable = false
			if data.Eggs[key] then
				if data.Egg == i then
					text, color = "No ninho", GRAY
				else
					text, color = "Usar", BLUE
					click = function()
						action("BuyEgg", i)
					end
				end
			elseif data.Eggs[tostring(i - 1)] then
				buyable = true
				text = "$" .. Format.Short(egg.price)
				color = coins >= egg.price and GREEN or RED
				click = function()
					action("BuyEgg", i)
				end
			else
				text, color = "🔒", GRAY
			end
			local names = {}
			for _, entry in ipairs(egg.pets) do
				table.insert(names, Config.Pets[entry[1]].name)
			end
			local _, b = shopRow(list, i, { egg = egg }, egg.name, "Comida: " .. Format.Short(egg.growth) .. " • " .. table.concat(names, ", "), text, color, click)
			if buyable then
				table.insert(panel.prices, { button = b, price = egg.price })
			end
		end
	else
		for i, zone in ipairs(Config.Zones) do
			local key = tostring(i)
			local text, color, click
			local buyable = false
			if data.Zones[key] then
				text, color = "✔ Liberada", GRAY
			elseif data.Zones[tostring(i - 1)] then
				buyable = true
				text = "$" .. Format.Short(zone.price)
				color = coins >= zone.price and GREEN or RED
				click = function()
					action("BuyZone", i)
				end
			else
				text, color = "🔒", GRAY
			end
			local _, b = shopRow(list, i, { color = zone.ground, emoji = "🌲" }, zone.name, ("%s: +%s • Vida da árvore: %s"):format(zone.fruit, Format.Short(zone.fruitValue), Format.Short(zone.treeHP)), text, color, click)
			if buyable then
				table.insert(panel.prices, { button = b, price = zone.price })
			end
		end
	end
end

-- Só recolore os preços (verde/vermelho) quando as moedas mudam, sem recriar a lista
-- (recriar a cada segundo refazia todos os ViewportFrames dos ovos).
local function refreshShopPrices()
	local panel = panels.Shop
	if not panel or not panel.prices then
		return
	end
	local coins = player:GetAttribute("Coins") or (data and data.Coins) or 0
	for _, entry in ipairs(panel.prices) do
		Widgets.setButtonColor(entry.button, coins >= entry.price and GREEN or RED)
	end
end

local function createShop()
	local panel = makePanel("Shop", "🛒 Loja", GREEN)
	local tabs = {}
	local tabDefs = { { "Axes", "🪓 Machados" }, { "Eggs", "🥚 Ovos" }, { "Zones", "🌲 Zonas" } }
	for i, def in ipairs(tabDefs) do
		local tab = button({ Text = def[2], Color = GRAY, Size = UDim2.fromOffset(170, 44), Position = UDim2.fromOffset((i - 1) * 182, 0), Parent = panel.body })
		tab.MouseButton1Click:Connect(function()
			shopTab = def[1]
			buildShop()
		end)
		tabs[def[1]] = tab
	end
	panel.tabs = tabs
	local list = scroller(panel.body, { Size = UDim2.new(1, 0, 1, -56), Position = UDim2.fromOffset(0, 56) })
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
	new("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), Parent = list })
	panel.list = list
	panel.build = buildShop
end

----------------------------------------------------------------------
-- Pets
----------------------------------------------------------------------
local function isEquipped(uid)
	for _, u in ipairs(data.Equipped) do
		if u == uid then
			return true
		end
	end
	return false
end

local function petCard(parent, def, order, opts)
	local rarity = Config.Rarities[def.rarity]
	local card = new("TextButton", {
		Text = "",
		AutoButtonColor = true,
		BackgroundColor3 = Color3.new(1, 1, 1),
		LayoutOrder = order,
		Parent = parent,
	}, {
		corner(14),
		new("UIStroke", { Thickness = 4, Color = rarity.color, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }),
		Widgets.gradient(Color3.fromRGB(255, 255, 255), rarity.color:Lerp(Color3.new(1, 1, 1), 0.55)),
	})
	local vf = Widgets.petViewport(def, { Size = UDim2.new(1, -10, 0, 82), Position = UDim2.fromOffset(5, 4), Parent = card })
	if opts.hidden then
		vf.ImageColor3 = Color3.new(0, 0, 0)
	end
	label({ Size = UDim2.new(1, -8, 0, 20), Position = UDim2.fromOffset(4, 86), Text = opts.hidden and "???" or def.name, Parent = card })
	label({ Size = UDim2.new(1, -8, 0, 18), Position = UDim2.fromOffset(4, 106), Text = opts.subtitle or "", TextColor3 = rarity.color, StrokeThickness = 1.5, Parent = card })
	if opts.badge then
		label({ Size = UDim2.fromOffset(30, 30), Position = UDim2.fromOffset(4, 2), Text = opts.badge, Parent = card })
	end
	return card
end

local function buildPets()
	local panel = panels.Pets
	clear(panel.grid)
	if not data then
		return
	end
	panel.info.Text = ("Pets: %d/%d   •   Equipados: %d/%d   •   Bônus de dano: +%d%%"):format(#data.Pets, Config.MaxPets, #data.Equipped, Config.MaxEquipped, math.floor(data.PetPower * 100 + 0.5))
	Widgets.setButtonColor(panel.deleteButton, deleteMode and RED or GRAY)
	panel.deleteButton.Label.Text = deleteMode and "🗑 Liberando..." or "🗑 Liberar"

	local list = table.clone(data.Pets)
	table.sort(list, function(a, b)
		local ea, eb = isEquipped(a.u), isEquipped(b.u)
		if ea ~= eb then
			return ea
		end
		local da, db = Config.Pets[a.k], Config.Pets[b.k]
		if da.cps ~= db.cps then
			return da.cps > db.cps
		end
		return a.u < b.u
	end)
	if #list == 0 then
		label({ Size = UDim2.new(1, 0, 0, 40), Text = "Nenhum pet ainda! Alimente o ovo no seu ninho 🥚", TextColor3 = Color3.fromRGB(255, 220, 120), Parent = panel.grid })
		return
	end
	for i, pet in ipairs(list) do
		local def = Config.Pets[pet.k]
		local equipped = isEquipped(pet.u)
		local card = petCard(panel.grid, def, i, {
			subtitle = "$" .. Format.Short(def.cps * data.Mult) .. "/s",
			badge = equipped and "✅" or nil,
		})
		card.MouseButton1Click:Connect(function()
			if deleteMode then
				action("DeletePet", pet.u)
			elseif equipped then
				action("Unequip", pet.u)
			else
				action("Equip", pet.u)
			end
		end)
	end
end

local function createPets()
	local panel = makePanel("Pets", "🐾 Seus Pets", ORANGE)
	panel.info = label({ Size = UDim2.new(1, -330, 0, 26), Position = UDim2.fromOffset(0, 10), Text = "", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(255, 255, 255), Parent = panel.body })
	local best = button({ Text = "⭐ Equipar melhores", Color = GREEN, Size = UDim2.fromOffset(180, 44), Position = UDim2.new(1, -150, 0, 0), AnchorPoint = Vector2.new(1, 0), Parent = panel.body })
	best.MouseButton1Click:Connect(function()
		action("EquipBest")
	end)
	local del = button({ Text = "🗑 Liberar", Color = GRAY, Size = UDim2.fromOffset(140, 44), Position = UDim2.new(1, 0, 0, 0), AnchorPoint = Vector2.new(1, 0), Parent = panel.body })
	del.MouseButton1Click:Connect(function()
		deleteMode = not deleteMode
		buildPets()
		if deleteMode then
			UI.Toast("Modo liberar: clique num pet para trocá-lo por moedas.", Color3.fromRGB(255, 160, 160))
		end
	end)
	panel.deleteButton = del
	local grid = scroller(panel.body, { Size = UDim2.new(1, 0, 1, -56), Position = UDim2.fromOffset(0, 56) })
	new("UIGridLayout", { CellSize = UDim2.fromOffset(112, 128), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
	new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), Parent = grid })
	panel.grid = grid
	panel.build = buildPets
end

----------------------------------------------------------------------
-- Índice
----------------------------------------------------------------------
local INDEX_PER_ROW = 5

local function buildIndex()
	local panel = panels.Index
	clear(panel.list)
	if not data then
		return
	end
	local found, total = 0, 0
	for key in pairs(Config.Pets) do
		total += 1
		if data.Index[key] then
			found += 1
		end
	end
	panel.header.Title.Text = ("📖 Índice (%d/%d)"):format(found, total)
	for eggIndex, egg in ipairs(Config.Eggs) do
		-- altura calculada (5 por linha) em vez de AutomaticSize aninhado com UIGridLayout,
		-- que pode medir 0 no primeiro frame dentro do ScrollingFrame
		local rows = math.max(1, math.ceil(#egg.pets / INDEX_PER_ROW))
		local gridHeight = rows * 128 + (rows - 1) * 10
		local section = new("Frame", {
			Size = UDim2.new(1, -12, 0, 36 + gridHeight + 16),
			BackgroundTransparency = 1,
			LayoutOrder = eggIndex,
			Parent = panel.list,
		})
		label({ Size = UDim2.new(1, 0, 0, 32), Text = egg.name, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = egg.spots:Lerp(Color3.new(1, 1, 1), 0.3), Parent = section })
		local grid = new("Frame", {
			Size = UDim2.new(1, 0, 0, gridHeight),
			Position = UDim2.fromOffset(0, 36),
			BackgroundTransparency = 1,
			Parent = section,
		})
		new("UIGridLayout", { CellSize = UDim2.fromOffset(112, 128), CellPadding = UDim2.fromOffset(10, 10), FillDirectionMaxCells = INDEX_PER_ROW, SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
		for i, entry in ipairs(egg.pets) do
			local def = Config.Pets[entry[1]]
			local known = data.Index[entry[1]]
			petCard(grid, def, i, {
				hidden = not known,
				subtitle = def.rarity .. " • " .. Format.Percent(def.chance),
			})
		end
	end
end

local function createIndex()
	local panel = makePanel("Index", "📖 Índice", BLUE)
	local list = scroller(panel.body, {})
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = list })
	new("UIPadding", { PaddingLeft = UDim.new(0, 6), Parent = list })
	panel.list = list
	panel.build = buildIndex
end

----------------------------------------------------------------------
-- Renascer
----------------------------------------------------------------------
local function buildRebirth()
	local panel = panels.Rebirth
	if not data then
		return
	end
	local coins = player:GetAttribute("Coins") or data.Coins
	local nextMult = 1 + (data.Rebirths + 1) * Config.RebirthBonus
	panel.text.Text = ("Renascimentos: %d\nBônus atual: x%s  →  Próximo: x%s\n\nVocê PERDE: moedas, machado e zonas.\nVocê MANTÉM: pets, ovos e índice.\n\nCusto: $%s"):format(
		data.Rebirths,
		tostring(data.Mult),
		tostring(nextMult),
		Format.Short(data.RebirthCost)
	)
	Widgets.setButtonColor(panel.confirm, coins >= data.RebirthCost and PURPLE or RED)
end

local function createRebirth()
	local panel = makePanel("Rebirth", "♻️ Renascer", PURPLE)
	panel.frame.Size = UDim2.fromOffset(520, 400)
	panel.text = label({ Size = UDim2.new(1, -20, 0, 230), Position = UDim2.fromOffset(10, 10), Text = "", TextScaled = true, Parent = panel.body })
	panel.confirm = button({ Text = "♻️ RENASCER", Color = PURPLE, Size = UDim2.fromOffset(240, 60), Position = UDim2.new(0.5, 0, 1, -10), AnchorPoint = Vector2.new(0.5, 1), Parent = panel.body })
	panel.confirm.MouseButton1Click:Connect(function()
		action("Rebirth")
	end)
	panel.build = buildRebirth
end

----------------------------------------------------------------------
-- Abrir / fechar
----------------------------------------------------------------------
function UI.Open(name)
	if currentPanel == name then
		UI.Close()
		return
	end
	UI.Close()
	local panel = panels[name]
	if not panel then
		return
	end
	currentPanel = name
	deleteMode = false
	panel.frame.Visible = true
	local scale = panel.frame:FindFirstChild("PopScale") or new("UIScale", { Name = "PopScale", Parent = panel.frame })
	scale.Scale = 0.7
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	panel.build()
end

function UI.Close()
	if currentPanel and panels[currentPanel] then
		panels[currentPanel].frame.Visible = false
	end
	currentPanel = nil
end

----------------------------------------------------------------------
-- HUD
----------------------------------------------------------------------
local function createHud()
	-- Moedas
	local coinFrame = new("Frame", {
		Name = "Coins",
		Size = UDim2.fromOffset(290, 64),
		Position = UDim2.new(0.5, 0, 0, 8),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Parent = gui,
	}, { corner(16), border(4), Widgets.gradient(Color3.fromRGB(255, 225, 80), Color3.fromRGB(240, 160, 20)), new("UIScale", { Name = "Bounce" }) })
	refs.coinFrame = coinFrame
	refs.coins = label({ Size = UDim2.new(1, -16, 0, 40), Position = UDim2.fromOffset(8, 2), Text = "💰 0", StrokeThickness = 3, Parent = coinFrame })
	refs.cps = label({ Size = UDim2.new(1, -16, 0, 20), Position = UDim2.fromOffset(8, 41), Text = "+$0/s", TextColor3 = Color3.fromRGB(220, 255, 200), Parent = coinFrame })

	-- Notificações
	refs.toasts = new("Frame", {
		Name = "Toasts",
		Size = UDim2.fromOffset(560, 200),
		Position = UDim2.new(0.5, 0, 0, 110),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		ZIndex = 10,
		Parent = gui,
	}, { new("UIListLayout", { Padding = UDim.new(0, 2), HorizontalAlignment = Enum.HorizontalAlignment.Center }) })

	-- Botões laterais
	local side = new("Frame", {
		Name = "Side",
		Size = UDim2.fromOffset(150, 330),
		Position = UDim2.new(0, 12, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundTransparency = 1,
		Parent = gui,
	}, { new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }) })
	local defs = {
		{ "Shop", "🛒 Loja", GREEN },
		{ "Pets", "🐾 Pets", ORANGE },
		{ "Index", "📖 Índice", BLUE },
		{ "Gift", "🎁 Presente", PINK },
		{ "Rebirth", "♻️ Renascer", PURPLE },
	}
	for i, def in ipairs(defs) do
		local b = button({ Name = def[1], Text = def[2], Color = def[3], Size = UDim2.fromOffset(150, 54), LayoutOrder = i, Parent = side })
		b.MouseButton1Click:Connect(function()
			if def[1] == "Gift" then
				action("ClaimGift")
			else
				UI.Open(def[1])
			end
		end)
		refs["side" .. def[1]] = b
	end

	-- Status (machado e dano)
	refs.stats = label({
		Size = UDim2.fromOffset(340, 26),
		Position = UDim2.new(0, 12, 1, -12),
		AnchorPoint = Vector2.new(0, 1),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = gui,
	})

	-- Fruta carregada
	refs.carry = new("Frame", {
		Name = "Carry",
		Size = UDim2.fromOffset(520, 50),
		Position = UDim2.new(0.5, 0, 1, -150),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundColor3 = Color3.fromRGB(40, 40, 55),
		BackgroundTransparency = 0.2,
		Visible = false,
		Parent = gui,
	}, { corner(14), border(3) })
	refs.carryText = label({ Size = UDim2.new(1, -16, 1, -8), Position = UDim2.fromOffset(8, 4), Text = "", Parent = refs.carry })

	-- Progresso do ovo
	local egg = new("Frame", {
		Name = "EggProgress",
		Size = UDim2.fromOffset(420, 64),
		Position = UDim2.new(0.5, 0, 1, -84),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	refs.eggTitle = label({ Size = UDim2.new(1, 0, 0, 26), Text = "🥚 Ovo", Parent = egg })
	local bar = new("Frame", {
		Size = UDim2.new(1, 0, 0, 30),
		Position = UDim2.fromOffset(0, 30),
		BackgroundColor3 = Color3.fromRGB(40, 40, 55),
		Parent = egg,
	}, { corner(12), border(3) })
	refs.eggFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(255, 200, 50), Parent = bar }, { corner(12) })
	refs.eggText = label({ Size = UDim2.new(1, -10, 1, -6), Position = UDim2.fromOffset(5, 3), Text = "", ZIndex = 2, Parent = bar })
end

----------------------------------------------------------------------
-- Chocar (animação)
----------------------------------------------------------------------
local hatching = false
function UI.PlayHatch(petKey, isNew, eggIndex)
	local def = Config.Pets[petKey]
	local eggDef = Config.Eggs[eggIndex] or Config.Eggs[1]
	if not def or hatching then
		return
	end
	hatching = true
	UI.Close()
	local overlay = new("Frame", {
		Name = "Hatch",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		ZIndex = 50,
		Parent = gui,
	})
	TweenService:Create(overlay, TweenInfo.new(0.3), { BackgroundTransparency = 0.35 }):Play()
	local holder = new("Frame", {
		Size = UDim2.fromOffset(320, 320),
		Position = UDim2.fromScale(0.5, 0.45),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ZIndex = 51,
		Parent = overlay,
	})
	local eggVf = Widgets.eggViewport(eggDef, { Parent = holder })
	eggVf.ZIndex = 52
	-- tremedeira crescente
	for i = 1, 14 do
		eggVf.Rotation = (i % 2 == 0 and 1 or -1) * (4 + i * 1.2)
		task.wait(0.09 - i * 0.003)
	end
	eggVf:Destroy()
	local flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 60, Parent = overlay })
	TweenService:Create(flash, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()

	local rarity = Config.Rarities[def.rarity]
	local rays = new("Frame", {
		Size = UDim2.fromOffset(420, 420),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = rarity.color,
		BackgroundTransparency = 0.6,
		ZIndex = 51,
		Parent = holder,
	}, { corner(210) })
	local petVf, model = Widgets.petViewport(def, { Parent = holder })
	petVf.ZIndex = 53
	Widgets.spin(model, 1.5)
	local scale = new("UIScale", { Scale = 0.2, Parent = holder })
	TweenService:Create(scale, TweenInfo.new(0.5, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	local spinConn = RunService.RenderStepped:Connect(function(dt)
		rays.Rotation += dt * 40
	end)

	label({ Size = UDim2.fromOffset(600, 56), Position = UDim2.new(0.5, 0, 0.45, 180), AnchorPoint = Vector2.new(0.5, 0), Text = def.name, StrokeThickness = 3, ZIndex = 55, Parent = overlay })
	label({ Size = UDim2.fromOffset(600, 36), Position = UDim2.new(0.5, 0, 0.45, 236), AnchorPoint = Vector2.new(0.5, 0), Text = def.rarity .. " • " .. Format.Percent(def.chance) .. " • $" .. Format.Short(def.cps) .. "/s", TextColor3 = rarity.color, ZIndex = 55, Parent = overlay })
	if isNew then
		label({ Size = UDim2.fromOffset(220, 46), Position = UDim2.new(0.5, 0, 0.45, -200), AnchorPoint = Vector2.new(0.5, 0), Text = "✨ NOVO! ✨", TextColor3 = Color3.fromRGB(255, 230, 80), ZIndex = 55, Parent = overlay })
	end

	local closed = false
	local function close()
		if closed then
			return
		end
		closed = true
		spinConn:Disconnect()
		overlay:Destroy()
		hatching = false
	end
	local catcher = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 70, Parent = overlay })
	task.delay(0.8, function()
		catcher.MouseButton1Click:Connect(close)
	end)
	task.delay(3.5, close)
end

----------------------------------------------------------------------
-- Atualização
----------------------------------------------------------------------
local function refreshCoins()
	local coins = player:GetAttribute("Coins") or 0
	local cps = player:GetAttribute("CPS") or 0
	refs.coins.Text = "💰 " .. Format.Short(coins)
	refs.cps.Text = "+$" .. Format.Short(cps) .. "/s"
end

local function refreshCarry()
	local carrying = player:GetAttribute("Carrying")
	if carrying then
		local name, value = string.match(carrying, "^(.-)|(.*)$")
		refs.carryText.Text = ("🍎 %s (+%s) → leve ao 🥚 ninho ou 💰 venda"):format(name or carrying, value or "?")
		refs.carry.Visible = true
	else
		refs.carry.Visible = false
	end
end

function UI.Update(newData)
	data = newData
	giftReadyAt = os.clock() + (data.GiftReadyIn or 0)
	local egg = Config.Eggs[data.Egg]
	local ratio = math.clamp(data.Growth / data.EggRequired, 0, 1)
	refs.eggTitle.Text = "🥚 " .. egg.name
	refs.eggFill.Size = UDim2.fromScale(ratio, 1)
	refs.eggFill.BackgroundColor3 = ratio >= 1 and Color3.fromRGB(90, 230, 90) or Color3.fromRGB(255, 200, 50)
	refs.eggText.Text = ratio >= 1 and "PRONTO! Vá ao ninho e choque!" or (Format.Short(data.Growth) .. " / " .. Format.Short(data.EggRequired))
	refs.stats.Text = ("🪓 %s  •  ⚔ Dano %s  •  ♻️ x%s"):format(Config.Axes[data.Axe].name, Format.Short(data.Damage), tostring(data.Mult))
	refreshCoins()
	if currentPanel and panels[currentPanel] then
		panels[currentPanel].build()
	end
end

function UI.GetData()
	return data
end

function UI.Init()
	gui = new("ScreenGui", {
		Name = "MachadoEOvoUI",
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
	})
	-- escala para telas pequenas (celular)
	local uiScale = new("UIScale", { Parent = gui })
	local function rescale()
		local camera = Workspace.CurrentCamera
		if camera then
			local size = camera.ViewportSize
			uiScale.Scale = math.clamp(math.min(size.X / 1100, size.Y / 720), 0.55, 1.15)
		end
	end
	rescale()
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	end

	createHud()
	createShop()
	createPets()
	createIndex()
	createRebirth()

	player:GetAttributeChangedSignal("Coins"):Connect(function()
		refreshCoins()
		-- atualiza só as cores dos preços (as moedas mudam todo segundo)
		if currentPanel == "Shop" then
			refreshShopPrices()
		elseif currentPanel == "Rebirth" then
			buildRebirth()
		end
	end)
	player:GetAttributeChangedSignal("CPS"):Connect(refreshCoins)
	player:GetAttributeChangedSignal("Carrying"):Connect(refreshCarry)
	refreshCoins()
	refreshCarry()

	-- timer do presente
	task.spawn(function()
		while gui.Parent do
			local remaining = giftReadyAt - os.clock()
			local b = refs.sideGift
			if b then
				if data and remaining <= 0 then
					b.Label.Text = "🎁 PRONTO!"
				elseif data then
					b.Label.Text = "🎁 " .. Format.Time(remaining)
				end
			end
			task.wait(0.5)
		end
	end)
end

return UI
