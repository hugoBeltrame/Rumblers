--!strict
-- L'inventaire : on clique sur un objet pour le porter, on reclique pour l'enlever.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local ClientSettings = require(script.Parent.ClientSettings)
local Progression = require(script.Parent.Progression)
local SkinCards = require(script.Parent.SkinCards)
local Ui = require(script.Parent.Ui)

local PAGES: { Ui.Page } = {
	{ Id = "Gants", Title = "GANTS", Icon = "Gant" },
	{ Id = "Finisher", Title = "FINISHERS", Icon = "KO" },
	{ Id = "Effet", Title = "EFFETS", Icon = "Effet" },
	{ Id = "Titre", Title = "TITRES", Icon = "Chef" },
}
local NOTES: { [string]: string } = {
	Finisher = "L'effet joué sur ton adversaire quand tu le mets K.O.",
	Titre = "Les autres joueurs le voient au-dessus de ta tête au lobby.",
	Effet = "Les couleurs de tes coups et de tes traînées.",
}

local InventoryMenu = {}

function InventoryMenu.toggle() end
function InventoryMenu.close() end

local function source(item: Cosmetics.Item): string
	if item.Beta then
		return "Code bêta"
	elseif item.Level then
		return `Niveau {item.Level}`
	elseif item.Pass then
		return "Passe de combat"
	end
	return string.gsub((Cosmetics.CRATE_BY_ID[item.Crate :: string]).Name, "CAISSE", "Caisse")
end

function InventoryMenu.start(gui: ScreenGui)
	local menu: Ui.Menu
	local function draw()
		local state = Progression.state
		local kind = menu.page
		menu.title.Text = "INVENTAIRE"
		if not state then
			menu.row(1, "Chargement...", true)
			return
		end
		local owned: { Cosmetics.Item } = {}
		local missing: { Cosmetics.Item } = {}
		-- Du plus rare au plus courant
		for index = #Cosmetics.RARITY_ORDER, 1, -1 do
			for _, item in Cosmetics.LIST do
				if item.Kind == kind and item.Rarity == Cosmetics.RARITY_ORDER[index] then
					table.insert(if state.Owned[item.Id] then owned else missing, item)
				end
			end
		end
		menu.title.Text = `INVENTAIRE  /  {#owned} SUR {#owned + #missing}`
		-- Les finishers et les effets se jouent dans leur carte : il leur faut plus de place.
		local gloves = kind == "Gants"
		local columns, height = if gloves then 4 else 3, if gloves then SkinCards.HEIGHT elseif kind == "Titre" then SkinCards.TITLE_HEIGHT else SkinCards.DEMO_HEIGHT
		local note = NOTES[kind] or `Clique pour les mettre. Hors des menus, {if Ui.isTouch() then "le bouton GANTS" else ClientSettings.keyName("Inspecter")} pour les inspecter.`
		menu.row(0, note, true)
		if #owned > 0 then
			local grid = SkinCards.grid(menu, 1, #owned, columns, height)
			for order, item in owned do
				local worn = state.Equipped[kind] == item.Id
				SkinCards.item(grid, order, item, {
					Caption = if worn then "Enlever" else Cosmetics.RARITIES[item.Rarity].Name,
					Lit = worn,
					OnClick = function()
						Progression.request("Equip", item.Id)
					end,
				})
			end
		end
		if #missing > 0 then
			menu.row(2, "À gagner", true)
			local grid = SkinCards.grid(menu, 3, #missing, columns, height)
			for order, item in missing do
				SkinCards.item(grid, order, item, { Caption = source(item), CaptionColor = Ui.GREY, Dark = true })
			end
		end
	end
	menu = Ui.menu(gui, { Height = 500, Width = 740, Pages = PAGES, Color = Ui.BLUE }, draw)
	InventoryMenu.toggle = menu.toggle
	function InventoryMenu.close()
		menu.setOpen(false)
	end
	Progression.onChanged(menu.refresh)
end

return InventoryMenu
