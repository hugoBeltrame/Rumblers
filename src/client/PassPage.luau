--!strict
-- La page « PASSE » du menu des niveaux : les récompenses gratuites en haut, celles du passe payant en bas.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattlePass = require(ReplicatedStorage.Shared.BattlePass)
local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local Progress = require(ReplicatedStorage.Shared.Progress)
local Progression = require(script.Parent.Progression)
local ShopMenu = require(script.Parent.ShopMenu)
local SkinCards = require(script.Parent.SkinCards)
local Sounds = require(script.Parent.Sounds)
local Ui = require(script.Parent.Ui)

local COLUMN = 124
local CARD = 124 -- hauteur
local LINE = 34 -- la ligne des paliers, entre les deux rangées
local LABELS = 34 -- la place de « GRATUIT » et « PASSE », à gauche

local PassPage = {}
local scrolled: number? = nil -- où la piste était
local looked: string? = nil -- l'objet qu'on regarde en grand

-- Combien de récompenses attendent.
function PassPage.ready(state: Progression.State?): number
	local count = 0
	for tier = 1, if state then BattlePass.tierOf(state.PassXp) else 0 do
		for _, side in { "F", "P" } do
			local current = state :: Progression.State
			if Progress.canClaimPass(current.PassXp, current.PassPremium, current.PassClaimed, side .. tier) then
				count += 1
			end
		end
	end
	return count
end

function PassPage.reset()
	scrolled, looked = nil, nil
end

local function claim(key: string)
	if Progression.request("ClaimPass", key) then
		Sounds.play("Countdown", 0.7)
	end
end

local function drawCard(parent: Instance, menu: Ui.Menu, state: Progression.State, key: string, x: number, y: number)
	local reward, tier, premium = BattlePass.reward(key)
	if not reward then
		return
	end
	local item = if reward.Item then Cosmetics.BY_ID[reward.Item] else nil
	local claimed = state.PassClaimed[key] == true
	local ready = Progress.canClaimPass(state.PassXp, state.PassPremium, state.PassClaimed, key)
	local reached = tier <= BattlePass.tierOf(state.PassXp)
	local color = if ready
		then Ui.GREEN
		elseif item then Cosmetics.RARITIES[item.Rarity].Color
		elseif premium then SkinCards.GOLD
		else Ui.BLUE
	local card = Ui.button(parent, "", UDim2.fromOffset(x, y), UDim2.fromOffset(COLUMN - 10, CARD), color, function()
		if ready then
			claim(key)
		elseif item then
			looked = item.Id
			menu.refresh()
		end
	end)
	if item then
		local top = if premium and item.Kind == "Titre" and not state.PassPremium then 24 else 4 -- sous le cadenas
		SkinCards.still(card, item, UDim2.fromOffset(4, top), UDim2.new(1, -8, 1, -32 - top))
	else
		Ui.icon(card, "Piece", UDim2.new(0.5, -22, 0, 24), 44, SkinCards.GOLD)
	end
	local text = if claimed then "Récupéré" elseif ready then "RÉCUPÉRER" elseif item then item.Name else `{reward.Coins} pièces`
	local label = Ui.label(card, text, UDim2.new(0, 4, 1, -30), UDim2.new(1, -8, 0, 24), 14)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextColor3 = if ready then Ui.GREEN elseif claimed then Ui.GREY else Color3.new(1, 1, 1)
	if premium and not state.PassPremium then
		Ui.icon(card, "Cadenas", UDim2.new(1, -26, 0, 6), 20, SkinCards.GOLD)
	end
	if claimed or (not reached and not item) then
		local veil = Instance.new("Frame")
		veil.Size = UDim2.fromScale(1, 1)
		veil.BackgroundColor3 = Ui.INK
		veil.BackgroundTransparency = if claimed then 0.45 else 0.7
		veil.ZIndex = 3
		Ui.round(veil, 5)
		veil.Parent = card
	end
end

local function drawItem(menu: Ui.Menu, state: Progression.State, item: Cosmetics.Item)
	menu.title.Text = Ui.upper(item.Name)
	local top = menu.slot(0, 58)
	top.BackgroundTransparency = 1
	Ui.button(top, "Retour", UDim2.fromOffset(0, 4), UDim2.fromOffset(120, 48), Ui.BLUE, function()
		looked = nil
		menu.refresh()
	end)
	local note = Ui.label(top, "Exclusif au passe de combat : il n'est dans aucune caisse", UDim2.fromOffset(140, 4), UDim2.new(1, -146, 0, 48), 18)
	note.TextColor3 = SkinCards.GOLD
	local grid = SkinCards.grid(menu, 1, 1, 1, 320)
	local owned = state.Owned[item.Id] ~= nil
	SkinCards.item(grid, 1, item, {
		Caption = if owned then "À toi" else Cosmetics.RARITIES[item.Rarity].Name,
		CaptionColor = if owned then Ui.GREEN else nil,
	})
end

function PassPage.draw(menu: Ui.Menu, state: Progression.State)
	local item = if looked then Cosmetics.BY_ID[looked] else nil
	if item then
		drawItem(menu, state, item)
		return
	end
	menu.title.Text = BattlePass.NAME
	local tier = BattlePass.tierOf(state.PassXp)
	local done = tier >= BattlePass.TIERS
	local inside = if done then BattlePass.TIER_XP else state.PassXp % BattlePass.TIER_XP

	local top = menu.slot(0, 74)
	top.BackgroundTransparency = 1
	local waiting = PassPage.ready(state)
	local right = if waiting > 1 and not state.PassPremium then 440 elseif waiting > 1 or not state.PassPremium then 250 else 10
	local heading = Ui.title(top, if done then "PASSE TERMINÉ !" else `PALIER {tier}`, UDim2.fromOffset(4, 0), UDim2.fromOffset(240, 36), 26)
	heading.TextXAlignment = Enum.TextXAlignment.Left
	local xp = Ui.label(top, `{inside} / {BattlePass.TIER_XP} XP`, UDim2.fromOffset(4, 0), UDim2.new(1, -right - 14, 0, 36), 17)
	xp.TextXAlignment = Enum.TextXAlignment.Right
	xp.TextColor3 = Ui.SKY
	Ui.bar(top, UDim2.fromOffset(4, 44), UDim2.new(1, -right - 10, 0, 16), inside / BattlePass.TIER_XP, SkinCards.GOLD)
	if not state.PassPremium then
		Ui.mainButton(top, `LE PASSE : {ShopMenu.priceOf("Passe")}`, UDim2.new(1, -240, 0, 6), UDim2.fromOffset(232, 54), 16, function()
			ShopMenu.buy("Passe")
		end)
	end
	if waiting > 1 then
		local all = Ui.button(top, "TOUT PRENDRE", UDim2.new(1, if state.PassPremium then -240 else -430, 0, 6), UDim2.fromOffset(if state.PassPremium then 232 else 176, 54), Ui.GREEN, function()
			claim("Tout")
		end)
		all.FontFace = Ui.TITLE_FONT
		all.TextSize = 16
	end

	local zone = menu.slot(1, CARD * 2 + LINE + 34)
	zone.BackgroundTransparency = 1
	for index, name in { "GRATUIT", if state.PassPremium then "PASSE" else "PAYANT" } do
		local label = Ui.title(zone, name, UDim2.new(0, LABELS / 2 - 4, 0, 6 + (index - 1) * (CARD + LINE) + CARD / 2), UDim2.fromOffset(CARD, 24), 15)
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Rotation = -90
		label.TextColor3 = if index == 1 then Ui.SKY else SkinCards.GOLD
	end
	local track = Instance.new("ScrollingFrame")
	track.Name = "Piste"
	track.Position = UDim2.fromOffset(LABELS, 0)
	track.Size = UDim2.new(1, -LABELS, 1, 0)
	track.BackgroundTransparency = 1
	track.BorderSizePixel = 0
	track.ScrollBarThickness = 8
	track.ScrollBarImageColor3 = SkinCards.GOLD
	track.ScrollingDirection = Enum.ScrollingDirection.X
	track.CanvasSize = UDim2.fromOffset(BattlePass.TIERS * COLUMN + 10, 0)
	track.Parent = zone
	-- La ligne qui avance d'un palier à l'autre
	local length = BattlePass.TIERS * COLUMN
	local share = if done then 1 else (math.max(0, tier - 0.5 + inside / BattlePass.TIER_XP)) / BattlePass.TIERS
	Ui.bar(track, UDim2.fromOffset(4, 6 + CARD + LINE / 2 - 4), UDim2.fromOffset(length, 8), share, SkinCards.GOLD)
	for index = 1, BattlePass.TIERS do
		local x = 4 + (index - 1) * COLUMN
		drawCard(track, menu, state, "F" .. index, x, 6)
		drawCard(track, menu, state, "P" .. index, x, 6 + CARD + LINE)
		local badge = Ui.title(track, tostring(index), UDim2.fromOffset(x + COLUMN / 2 - 21, 6 + CARD + LINE / 2 - 12), UDim2.fromOffset(32, 24), 15)
		badge.FontFace = Ui.NUMBER_FONT
		badge.BackgroundTransparency = 0
		badge.BackgroundColor3 = if index <= tier then SkinCards.GOLD else Ui.ROW
		badge.TextColor3 = if index <= tier then Ui.INK else Ui.SKY
		badge.ZIndex = 2
		Ui.round(badge, 6)
	end
	track.CanvasPosition = Vector2.new(scrolled or math.max(0, (tier - 2) * COLUMN), 0)
	track:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		scrolled = track.CanvasPosition.X
	end)
	if not state.CanSave then
		menu.row(2, "La sauvegarde ne répond pas : ce que tu gagnes maintenant sera perdu.", true)
	end
end

return PassPage
