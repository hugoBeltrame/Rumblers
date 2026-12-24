--!strict
-- La caisse offerte aux membres du groupe Roblox : sa carte dans la boutique, et la fenêtre qui propose de rejoindre.
-- Le serveur vérifie tout et ne la donne qu'une fois (requests.GroupGift dans ProgressService).

local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local Models = require(ReplicatedStorage.Shared.Models)
local Progression = require(script.Parent.Progression)
local SkinCards = require(script.Parent.SkinCards)
local Skins = require(script.Parent.Skins)
local Ui = require(script.Parent.Ui)

local gift = Config.GroupGift
local crate = Cosmetics.CRATE_BY_ID[gift.Crate]
local WHITE = Color3.new(1, 1, 1)

local GroupGift = {}

local popup: Frame? = nil
local working = false -- une seule vérification à la fois

function GroupGift.closePopup()
	working = false
	if popup then
		popup:Destroy()
		popup = nil
	end
end

function GroupGift.isWaiting(state: Progression.State): boolean
	return gift.Enabled and not state.GroupGift
end

-- Demande la récompense au serveur. Renvoie de quoi répondre au joueur s'il ne l'a pas eue.
local function claim(onGiven: (crate: boolean) -> ()): string?
	local result = Progression.request("GroupGift", "")
	if result and result.Given then
		GroupGift.closePopup()
		task.spawn(onGiven, result.Crate == true)
		return nil
	end
	return if result then result.Message else "Ça n'a pas marché, réessaie dans quelques secondes"
end

local function openPopup(gui: ScreenGui, prize: string, onGiven: (crate: boolean) -> ())
	GroupGift.closePopup()
	local shade = Instance.new("Frame")
	Ui.cover(shade)
	shade.Name = "PopupGroupe"
	shade.BackgroundColor3 = Color3.fromRGB(4, 5, 18)
	shade.BackgroundTransparency = 0.35
	shade.Active = true -- les clics ne traversent pas jusqu'à la boutique
	shade.ZIndex = 20
	shade.Parent = gui
	popup = shade

	local panel = Ui.panel(shade, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(500, 330), SkinCards.GOLD)
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.BackgroundTransparency = 0
	Ui.autoScale(panel, Vector2.new(540, 350))
	local title = Ui.title(panel, "REJOINS LE GROUPE", UDim2.fromOffset(20, 18), UDim2.new(1, -40, 0, 36), 28)
	title.TextColor3 = WHITE
	Skins.viewport(panel, Models.crate(crate), UDim2.new(0.5, -75, 0, 54), UDim2.fromOffset(150, 110), Skins.CRATE_TURN)
	local text = Ui.label(
		panel,
		`Rejoins le groupe {gift.Name} pour récupérer {prize}. C'est gratuit !`,
		UDim2.fromOffset(30, 166),
		UDim2.new(1, -60, 0, 48),
		18
	)
	text.TextXAlignment = Enum.TextXAlignment.Center
	text.TextWrapped = true
	Ui.button(panel, "Plus tard", UDim2.new(0, 24, 1, -82), UDim2.fromOffset(130, 58), Ui.BLUE, GroupGift.closePopup)
	Ui.mainButton(panel, "REJOINDRE", UDim2.new(0, 170, 1, -82), UDim2.new(1, -194, 0, 58), 24, function()
		if working then
			return
		end
		working = true
		-- La fenêtre officielle de Roblox : elle seule peut faire entrer un joueur dans un groupe.
		local ok, status = pcall(GroupService.PromptJoinAsync, GroupService, gift.GroupId)
		local message: string?
		if not ok then
			message = "La fenêtre de Roblox ne s'est pas ouverte, réessaie"
		elseif status == Enum.GroupMembershipStatus.Joined or status == Enum.GroupMembershipStatus.AlreadyMember then
			message = claim(onGiven)
		elseif status == Enum.GroupMembershipStatus.JoinRequestPending then
			message = "Demande envoyée ! Reviens quand elle sera acceptée"
		else
			message = `Tu n'as pas encore rejoint le groupe {gift.Name}`
		end
		working = false
		if message and text.Parent then
			text.Text = message
			text.TextColor3 = SkinCards.GOLD
		end
	end)
end

-- La carte de la boutique. `onGiven` reçoit vrai si c'est une caisse à ouvrir, faux si ce sont des pièces.
function GroupGift.card(menu: Ui.Menu, gui: ScreenGui, order: number, state: Progression.State, onGiven: (crate: boolean) -> ())
	local prize = if state.Restricted then `{gift.Coins} pièces` else "une caisse premium"
	local slot = menu.slot(order, 104)
	slot.BackgroundTransparency = 1
	local card = Ui.panel(slot, UDim2.new(), UDim2.fromScale(1, 1), SkinCards.GOLD)
	if state.Restricted then
		Ui.icon(card, "Piece", UDim2.fromOffset(36, 22), 60, SkinCards.GOLD)
	else
		Skins.viewport(card, Models.crate(crate), UDim2.fromOffset(6, 4), UDim2.new(0, 120, 1, -8), Skins.CRATE_TURN)
	end
	local badge = Ui.title(card, "GRATUIT", UDim2.fromOffset(136, 12), UDim2.fromOffset(92, 24), 16)
	badge.BackgroundTransparency = 0
	badge.BackgroundColor3 = Ui.GREEN
	badge.TextColor3 = Ui.INK
	Ui.round(badge, 4)
	local name = Ui.title(card, if state.Restricted then Ui.upper(prize) else crate.Name, UDim2.fromOffset(136, 40), UDim2.new(1, -346, 0, 28), 21)
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.TextColor3 = WHITE
	local info = Ui.label(card, `Pour les membres du groupe {gift.Name}`, UDim2.fromOffset(136, 69), UDim2.new(1, -346, 0, 22), 15)
	info.TextColor3 = Ui.SKY
	Ui.mainButton(card, "RÉCUPÉRER", UDim2.new(1, -200, 0.5, -28), UDim2.fromOffset(184, 56), 20, function()
		if working then
			return
		end
		working = true
		local ok, member = pcall(Players.LocalPlayer.IsInGroupAsync, Players.LocalPlayer, gift.GroupId)
		local message = if ok and member then claim(onGiven) else nil
		working = false
		if not (ok and member) then
			openPopup(gui, prize, onGiven)
		elseif message and info.Parent then
			info.Text = message
			info.TextColor3 = SkinCards.GOLD
		end
	end)
end

return GroupGift
