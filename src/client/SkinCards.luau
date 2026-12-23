--!strict
-- Les cartes des menus « Inventaire » et « Boutique » : un objet avec son image 3D, son nom et sa rareté.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local Models = require(ReplicatedStorage.Shared.Models)
local Skins = require(script.Parent.Skins)
local Ui = require(script.Parent.Ui)

local GOLD = Color3.fromRGB(255, 214, 90)

export type Options = {
	Caption: string, -- la ligne du bas
	CaptionColor: Color3?,
	Coin: boolean?, -- la ligne du bas est un prix
	Dark: boolean?, -- pas encore gagné
	Lit: boolean?, -- équipé
	OnClick: (() -> ())?,
}

local SkinCards = {}
SkinCards.GOLD = GOLD
SkinCards.HEIGHT = 178

-- Une grille de `columns` colonnes, assez haute pour `count` cartes.
function SkinCards.grid(menu: Ui.Menu, order: number, count: number, columns: number, height: number?): Frame
	local cell = height or SkinCards.HEIGHT
	local rows = math.ceil(count / columns)
	local frame = menu.slot(order, rows * (cell + 12) - 12)
	frame.BackgroundTransparency = 1
	local grid = Instance.new("UIGridLayout")
	grid.CellPadding = UDim2.fromOffset(12, 12)
	grid.CellSize = UDim2.new(1 / columns, -12 * (columns - 1) / columns, 0, cell)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = frame
	return frame
end

-- Un prix avec sa petite pièce, centré sur `y`.
function SkinCards.price(parent: Instance, text: string, y: UDim, size: number, color: Color3?): TextLabel
	local label = Ui.title(parent, text, UDim2.new(0, size * 0.7, y.Scale, y.Offset), UDim2.new(1, -size * 0.7, 0, size + 8), size)
	label.FontFace = Ui.NUMBER_FONT
	label.TextColor3 = color or GOLD
	local width = #text * size * 0.62
	Ui.icon(label, "Piece", UDim2.new(0.5, -width / 2 - size * 1.15, 0.5, -size * 0.5), math.round(size), GOLD)
	return label
end

local function picture(parent: Instance, item: Cosmetics.Item, dark: boolean?)
	if item.Kind == "Gants" then
		Skins.viewport(parent, Skins.glove(item, "D"), UDim2.new(0, 6, 0, 8), UDim2.new(1, -12, 1, -66), Skins.GLOVE_TURN, dark)
		return
	end
	local colors = Skins.colors(item)
	local halo = Instance.new("Frame")
	halo.AnchorPoint = Vector2.new(0.5, 0.5)
	halo.Position = UDim2.new(0.5, 0, 0.5, -26)
	halo.Size = UDim2.fromOffset(84, 84)
	halo.BackgroundColor3 = if dark then Ui.ROW else Color3.new(1, 1, 1)
	halo.BorderSizePixel = 0
	Ui.round(halo, UDim.new(0.5, 0))
	if not dark then
		local shade = Instance.new("UIGradient")
		shade.Color = if item.Arc
			then ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromHSV(0, 0.7, 1)),
				ColorSequenceKeypoint.new(0.33, Color3.fromHSV(0.33, 0.7, 1)),
				ColorSequenceKeypoint.new(0.66, Color3.fromHSV(0.6, 0.7, 1)),
				ColorSequenceKeypoint.new(1, Color3.fromHSV(0.85, 0.7, 1)),
			})
			else ColorSequence.new(colors[1], colors[2])
		shade.Rotation = 60
		shade.Parent = halo
	end
	Ui.icon(halo, if item.Kind == "Finisher" then "KO" else "Effet", UDim2.fromOffset(18, 18), 48, Ui.INK)
	halo.Parent = parent
end

function SkinCards.item(parent: Instance, order: number, item: Cosmetics.Item, options: Options): TextButton
	local rarity = Cosmetics.RARITIES[item.Rarity]
	local card = Ui.button(parent, "", UDim2.new(), UDim2.new(), rarity.Color, options.OnClick)
	card.LayoutOrder = order
	-- La couleur de la rareté monte du bas de la carte.
	local tint = Instance.new("Frame")
	tint.Size = UDim2.fromScale(1, 1)
	tint.BackgroundColor3 = rarity.Color
	tint.BorderSizePixel = 0
	Ui.round(tint, 5)
	local fade = Instance.new("UIGradient")
	fade.Rotation = 90
	fade.Transparency = NumberSequence.new(1, if options.Dark then 0.85 else 0.5)
	fade.Parent = tint
	tint.Parent = card
	picture(card, item, options.Dark)
	local name = Ui.label(card, item.Name, UDim2.new(0, 6, 1, -56), UDim2.new(1, -12, 0, 24), 17)
	name.TextXAlignment = Enum.TextXAlignment.Center
	name.TextColor3 = if options.Dark then Ui.SKY else Color3.new(1, 1, 1)
	if options.Coin then
		SkinCards.price(card, options.Caption, UDim.new(1, -33), 17, options.CaptionColor)
	else
		local caption = Ui.label(card, options.Caption, UDim2.new(0, 6, 1, -31), UDim2.new(1, -12, 0, 22), 15)
		caption.TextXAlignment = Enum.TextXAlignment.Center
		caption.TextColor3 = options.CaptionColor or rarity.Color:Lerp(Color3.new(1, 1, 1), 0.35)
	end
	if options.Lit then
		local badge = Ui.title(card, "PORTÉ", UDim2.fromOffset(8, 8), UDim2.fromOffset(58, 20), 12)
		badge.BackgroundTransparency = 0
		badge.BackgroundColor3 = Ui.GREEN
		badge.TextColor3 = Ui.INK
		Ui.round(badge, 4)
	end
	return card
end

function SkinCards.crate(parent: Instance, order: number, crate: Cosmetics.Crate, onClick: () -> ()): TextButton
	local card = Ui.button(parent, "", UDim2.new(), UDim2.new(), crate.Color, onClick)
	card.LayoutOrder = order
	Skins.viewport(card, Models.crate(crate), UDim2.fromOffset(4, 4), UDim2.new(1, -8, 1, -78), Skins.CRATE_TURN)
	local name = Ui.title(card, crate.Name, UDim2.new(0, 4, 1, -76), UDim2.new(1, -8, 0, 24), 16)
	name.TextColor3 = Color3.new(1, 1, 1)
	local text = Ui.label(card, crate.Text, UDim2.new(0, 6, 1, -53), UDim2.new(1, -12, 0, 20), 14)
	text.TextXAlignment = Enum.TextXAlignment.Center
	text.TextColor3 = Ui.SKY
	return card
end

return SkinCards
