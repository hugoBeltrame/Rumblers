--!strict
-- La boutique : skins du jour, caisses et pièces en Robux.

local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local Products = require(ReplicatedStorage.Shared.Products)
local CrateOpening = require(script.Parent.CrateOpening)
local GroupGift = require(script.Parent.GroupGift)
local InventoryMenu = require(script.Parent.InventoryMenu)
local Progression = require(script.Parent.Progression)
local SkinCards = require(script.Parent.SkinCards)
local Ui = require(script.Parent.Ui)

local PAGES: { Ui.Page } = {
	{ Id = "Jour", Title = "DU JOUR", Icon = "Boutique" },
	{ Id = "Caisses", Title = "CAISSES", Icon = "Caisse" },
	{ Id = "Pieces", Title = "PIÈCES", Icon = "Piece" },
	{ Id = "Inventaire", Title = "INVENTAIRE", Icon = "Inventaire" }, -- ouvre l'autre menu
}
local PREMIUM: Products.Product
for _, product in Products do
	if product.PremiumCrates then
		PREMIUM = product
	end
end

local ShopMenu = {}

function ShopMenu.toggle() end
function ShopMenu.close() end
function ShopMenu.openPage(_id: string) end

-- Le temps avant le changement de boutique et de quêtes, « 5 h 12 min ».
function ShopMenu.timeLeft(): string
	local state = Progression.state
	local left = if state then math.max(0, state.DayEndsAt - Workspace:GetServerTimeNow()) else 0
	return `{left // 3600} h {string.format("%02d", left % 3600 // 60)} min`
end

local prices: { [string]: string } = {}

local function robuxPrice(product: Products.Product): string
	if product.Id == 0 then
		return if RunService:IsStudio() then "TEST GRATUIT" else "BIENTÔT"
	end
	return prices[product.Key] or "..."
end

local function buyRobux(product: Products.Product)
	if product.Id ~= 0 or RunService:IsStudio() then
		Progression.request("Buy", product.Key)
	end
end

-- Pour les produits vendus ailleurs que dans la boutique, comme le passe de combat.
function ShopMenu.priceOf(key: string): string
	for _, product in Products do
		if product.Key == key then
			return robuxPrice(product)
		end
	end
	return ""
end

function ShopMenu.buy(key: string)
	for _, product in Products do
		if product.Key == key then
			buyRobux(product)
		end
	end
end

function ShopMenu.start(gui: ScreenGui)
	local menu: Ui.Menu
	local chosen: Cosmetics.Crate? = nil -- la caisse dont on regarde le contenu
	local confirm: string? = nil -- le skin sur lequel on a cliqué une première fois

	local function openCrate(crate: Cosmetics.Crate)
		local function canPay(): boolean
			local state = Progression.state
			if not state then
				return false
			end
			return if crate.Price then state.Coins >= crate.Price else state.PremiumCrates > 0
		end
		if not canPay() then
			if not crate.Price then
				buyRobux(PREMIUM)
			else
				menu.openPage("Pieces")
			end
			return
		end
		local result = Progression.request("Open", crate.Id)
		if not result then
			return
		end
		menu.setOpen(false)
		while result and CrateOpening.play(crate, result, canPay) do
			result = Progression.request("Open", crate.Id)
		end
		menu.openPage("Caisses")
	end

	local function drawGift(state: Progression.State)
		if GroupGift.isWaiting(state) then
			GroupGift.card(menu, gui, -1, state, function(hasCrate)
				if hasCrate then
					openCrate(Cosmetics.CRATE_BY_ID.Premium)
				else
					menu.openPage("Pieces")
				end
			end)
		end
	end

	local function drawDay(state: Progression.State)
		drawGift(state)
		menu.row(0, `De nouveaux skins dans {ShopMenu.timeLeft()}`, true)
		local grid = SkinCards.grid(menu, 1, #state.Shop, 3, 190)
		for order, id in state.Shop do
			local item = Cosmetics.BY_ID[id]
			local price = Cosmetics.RARITIES[item.Rarity].Price
			local owned = state.Owned[id] ~= nil
			local sure = confirm == id
			SkinCards.item(grid, order, item, {
				Caption = if owned then "Déjà à toi" elseif sure then `Confirmer : {price} pièces` else tostring(price),
				CaptionColor = if owned
					then Ui.GREEN
					elseif state.Coins < price then Ui.ROSE
					else SkinCards.GOLD,
				Coin = not owned and not sure,
				Lit = state.Equipped[item.Kind] == id,
				OnClick = function()
					if owned then
						Progression.request("Equip", id)
					elseif state.Coins < price then
						menu.openPage("Pieces")
					elseif sure then
						confirm = nil
						if Progression.request("BuyItem", id) then
							Progression.request("Equip", id)
						end
					else
						confirm = id
						menu.refresh()
					end
				end,
			})
		end
	end

	local function drawCrates(state: Progression.State)
		drawGift(state)
		local grid = SkinCards.grid(menu, 1, #Cosmetics.CRATES, 3, 190)
		for order, crate in Cosmetics.CRATES do
			local card = SkinCards.crate(grid, order, crate, function()
				chosen = crate
				menu.refresh()
			end)
			if crate.Price then
				local color = if state.Coins >= crate.Price then SkinCards.GOLD else Ui.ROSE
				SkinCards.price(card, tostring(crate.Price), UDim.new(1, -31), 17, color)
			else
				local text = if state.PremiumCrates > 0 then `{state.PremiumCrates} À OUVRIR` else robuxPrice(PREMIUM)
				local label = Ui.title(card, text, UDim2.new(0, 0, 1, -30), UDim2.new(1, 0, 0, 24), 16)
				label.TextColor3 = Ui.GREEN
			end
		end
	end

	local function drawCrate(state: Progression.State, crate: Cosmetics.Crate)
		menu.title.Text = "BOUTIQUE  /  " .. crate.Name
		local top = menu.slot(0, 62)
		top.BackgroundTransparency = 1
		Ui.button(top, "Retour", UDim2.fromOffset(0, 6), UDim2.fromOffset(120, 50), Ui.BLUE, function()
			chosen = nil
			menu.refresh()
		end)
		local ready = if crate.Price then state.Coins >= crate.Price else state.PremiumCrates > 0
		local text = if crate.Price
			then (if ready then `OUVRIR  -  {crate.Price} PIÈCES` else `IL MANQUE {crate.Price - state.Coins} PIÈCES`)
			elseif ready then "OUVRIR"
			else `ACHETER  -  {robuxPrice(PREMIUM)}`
		Ui.mainButton(top, text, UDim2.fromOffset(140, 4), UDim2.new(1, -146, 0, 54), 22, function()
			openCrate(crate)
		end)

		-- Les chances, toujours affichées avant l'achat
		local odds = menu.slot(1, 46)
		odds.BackgroundTransparency = 1
		local names = {}
		for _, name in Cosmetics.RARITY_ORDER do
			if crate.Odds[name] then
				table.insert(names, name)
			end
		end
		for index, name in names do
			local rarity = Cosmetics.RARITIES[name]
			local box = Instance.new("Frame")
			box.Position = UDim2.new((index - 1) / #names, 3, 0, 0)
			box.Size = UDim2.new(1 / #names, -6, 1, 0)
			box.BackgroundColor3 = Ui.INK:Lerp(rarity.Color, 0.28)
			Ui.round(box, 4)
			box.Parent = odds
			local title = Ui.title(box, rarity.Name, UDim2.fromOffset(0, 3), UDim2.new(1, 0, 0, 18), 13)
			title.TextColor3 = rarity.Color:Lerp(Color3.new(1, 1, 1), 0.4)
			local chance = Ui.title(box, `{crate.Odds[name]} %`, UDim2.fromOffset(0, 20), UDim2.new(1, 0, 0, 22), 18)
			chance.FontFace = Ui.NUMBER_FONT
		end
		local content = Cosmetics.contentOf(crate.Id)
		menu.row(2, "Dedans, un de ces objets au hasard. Un double te rend des pièces.", true)
		local kind = content[1].Kind
		local demo = kind ~= "Gants"
		local height = if kind == "Titre" then SkinCards.TITLE_HEIGHT elseif demo then SkinCards.DEMO_HEIGHT else nil
		local grid = SkinCards.grid(menu, 3, #content, if demo then 3 else 4, height)
		for order, item in content do
			local owned = state.Owned[item.Id] ~= nil
			SkinCards.item(grid, order, item, {
				Caption = if owned then "Déjà à toi" else Cosmetics.RARITIES[item.Rarity].Name,
				CaptionColor = if owned then Ui.GREEN else nil,
			})
		end
	end

	local function drawCoins(state: Progression.State)
		menu.row(0, "Tu gagnes aussi des pièces avec les matchs, les niveaux et les quêtes.", true)
		local count = 0
		for _, product in Products do
			count += if product.Coins then 1 else 0
		end
		local grid = SkinCards.grid(menu, 1, count, 2, 150)
		for order, product in Products do
			if product.Coins then
				local card = Ui.button(grid, "", UDim2.new(), UDim2.new(), SkinCards.GOLD, function()
					buyRobux(product)
				end)
				card.LayoutOrder = order
				for index = 1, order do
					Ui.icon(card, "Piece", UDim2.new(1, -24 - index * 34, 0, 18), 38, SkinCards.GOLD)
				end
				local amount = Ui.title(card, tostring(product.Coins), UDim2.fromOffset(18, 14), UDim2.new(0, 160, 0, 44), 38)
				amount.FontFace = Ui.NUMBER_FONT
				amount.TextXAlignment = Enum.TextXAlignment.Left
				amount.TextColor3 = SkinCards.GOLD
				Ui.label(card, product.Name, UDim2.fromOffset(18, 62), UDim2.new(1, -36, 0, 26), 18)
				local price = Ui.title(card, robuxPrice(product), UDim2.new(0, 18, 1, -44), UDim2.new(1, -36, 0, 30), 20)
				price.TextXAlignment = Enum.TextXAlignment.Left
				price.TextColor3 = Ui.GREEN
			end
		end
		if not state.CanSave then
			menu.row(2, "La sauvegarde ne répond pas : ce que tu gagnes maintenant sera perdu.", true)
		end
	end

	local function draw()
		local state = Progression.state
		menu.title.Text = "BOUTIQUE"
		if not state then
			menu.row(1, "Chargement...", true)
			return
		end
		menu.title.Text = `BOUTIQUE  /  {state.Coins} PIÈCES`
		if menu.page == "Jour" then
			drawDay(state)
		elseif menu.page == "Pieces" then
			drawCoins(state)
		elseif state.Restricted then
			menu.row(1, "Les caisses ne sont pas disponibles dans ton pays. Les skins du jour, si !", true)
		elseif chosen then
			drawCrate(state, chosen)
		else
			drawCrates(state)
		end
	end
	menu = Ui.menu(gui, {
		Height = 500,
		Width = 740,
		Pages = PAGES,
		Color = Ui.PINK,
		OnToggle = function()
			chosen, confirm = nil, nil
			GroupGift.closePopup()
		end,
	}, draw)
	local openPage = menu.openPage
	function menu.openPage(id)
		if id == "Inventaire" then
			InventoryMenu.toggle()
		else
			openPage(id)
		end
	end
	ShopMenu.toggle = menu.toggle
	function ShopMenu.close()
		menu.setOpen(false)
	end
	ShopMenu.openPage = menu.openPage
	Progression.onChanged(menu.refresh)

	task.spawn(function()
		for _, product in Products do
			if product.Id ~= 0 then
				local ok, info = pcall(function()
					return MarketplaceService:GetProductInfoAsync(product.Id, Enum.InfoType.Product)
				end)
				if ok and info.PriceInRobux then
					prices[product.Key] = `{info.PriceInRobux} ROBUX`
				end
			end
		end
	end)
end

return ShopMenu
