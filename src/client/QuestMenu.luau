--!strict
-- Les quêtes du jour, le passe de combat et les récompenses de niveau. Affiche aussi les niveaux et les paliers gagnés.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local BattlePass = require(ReplicatedStorage.Shared.BattlePass)
local Cosmetics = require(ReplicatedStorage.Shared.Cosmetics)
local Progress = require(ReplicatedStorage.Shared.Progress)
local PassPage = require(script.Parent.PassPage)
local Progression = require(script.Parent.Progression)
local ShopMenu = require(script.Parent.ShopMenu)
local SkinCards = require(script.Parent.SkinCards)
local Sounds = require(script.Parent.Sounds)
local Ui = require(script.Parent.Ui)

local PAGES: { Ui.Page } = {
	{ Id = "Quetes", Title = "DU JOUR", Icon = "Quetes" },
	{ Id = "Passe", Title = "PASSE", Icon = "Chef" },
	{ Id = "Niveaux", Title = "NIVEAUX", Icon = "Victoires" },
}
local TOAST_TIME = 4

local QuestMenu = {}

function QuestMenu.toggle() end
function QuestMenu.close() end
function QuestMenu.openPass() end

-- Combien de quêtes sont finies mais pas encore récupérées.
function QuestMenu.ready(): number
	local count = 0
	local state = Progression.state
	for _, quest in if state then state.Quests else {} do
		local info = Progress.questInfo(quest.Id)
		if info and not quest.Claimed and quest.Progress >= info.Goal then
			count += 1
		end
	end
	return count
end

function QuestMenu.passReady(): number
	return PassPage.ready(Progression.state)
end

function QuestMenu.start(gui: ScreenGui)
	local menu: Ui.Menu
	local function drawQuests(state: Progression.State)
		menu.row(0, `De nouvelles quêtes dans {ShopMenu.timeLeft()}`, true)
		for order, quest in state.Quests do
			local info = Progress.questInfo(quest.Id)
			if not info then
				continue
			end
			local done = quest.Progress >= info.Goal
			local color = if quest.Claimed then Ui.GREY elseif done then Ui.GREEN else Ui.BLUE
			local frame = menu.slot(order, 92)
			Ui.neon(frame, color, 5)
			local text = Ui.label(frame, info.Text, UDim2.fromOffset(18, 10), UDim2.new(1, -200, 0, 28), 19)
			text.TextColor3 = if quest.Claimed then Ui.GREY else Ui.TEXT
			Ui.bar(frame, UDim2.fromOffset(18, 48), UDim2.new(1, -220, 0, 12), quest.Progress / info.Goal, color)
			local count = Ui.label(frame, `{math.floor(quest.Progress)} / {info.Goal}`, UDim2.fromOffset(18, 64), UDim2.new(1, -220, 0, 22), 15)
			count.TextColor3 = Ui.SKY
			if quest.Claimed then
				local label = Ui.title(frame, "FAIT", UDim2.new(1, -170, 0, 0), UDim2.new(0, 150, 1, 0), 20)
				label.TextColor3 = Ui.GREY
			elseif done then
				local button = Ui.button(frame, "RÉCUPÉRER", UDim2.new(1, -170, 0, 22), UDim2.fromOffset(150, 48), Ui.GREEN, function()
					if Progression.request("Claim", quest.Id) then
						Sounds.play("Countdown", 0.7)
					end
				end)
				button.FontFace = Ui.TITLE_FONT
				button.TextSize = 16
			else
				local prize = Instance.new("Frame")
				prize.Position = UDim2.new(1, -170, 0, 16)
				prize.Size = UDim2.fromOffset(150, 60)
				prize.BackgroundTransparency = 1
				prize.Parent = frame
				SkinCards.price(prize, tostring(info.Coins), UDim.new(0, 0), 20)
				local xp = Ui.label(prize, `+{info.Xp} XP`, UDim2.fromOffset(0, 32), UDim2.new(1, 0, 0, 22), 16)
				xp.TextXAlignment = Enum.TextXAlignment.Center
				xp.TextColor3 = Ui.SKY
			end
		end
	end

	local function drawLevels(state: Progression.State)
		local needed = Progress.xpNeeded(state.Level)
		local top = menu.slot(0, 70)
		top.BackgroundTransparency = 1
		local level = Ui.title(top, `NIVEAU {state.Level}`, UDim2.fromOffset(4, 0), UDim2.new(0.5, 0, 0, 36), 26)
		level.TextXAlignment = Enum.TextXAlignment.Left
		local xp = Ui.label(top, `{state.Xp} / {needed} XP`, UDim2.fromScale(0.5, 0), UDim2.new(0.5, -6, 0, 36), 18)
		xp.TextXAlignment = Enum.TextXAlignment.Right
		xp.TextColor3 = Ui.SKY
		Ui.bar(top, UDim2.fromOffset(4, 42), UDim2.new(1, -10, 0, 16), state.Xp / needed, Ui.PINK)
		menu.row(1, "Les gants à gagner en montant de niveau", true)
		local prizes = {}
		for _, item in Cosmetics.LIST do
			if item.Level then
				table.insert(prizes, item)
			end
		end
		local grid = SkinCards.grid(menu, 2, #prizes, 3)
		for order, item in prizes do
			local won = state.Owned[item.Id] ~= nil
			SkinCards.item(grid, order, item, {
				Caption = if won then "Gagné" else `Niveau {item.Level}`,
				CaptionColor = if won then Ui.GREEN else SkinCards.GOLD,
				Dark = not won,
			})
		end
		menu.row(3, "Chaque niveau donne aussi des pièces : 500 tous les 10 niveaux.", true)
	end

	menu = Ui.menu(gui, { Height = 510, Width = 800, Pages = PAGES, Color = Ui.BLUE, OnToggle = PassPage.reset }, function()
		local state = Progression.state
		menu.title.Text = if menu.page == "Quetes" then "QUÊTES DU JOUR" else "TON NIVEAU"
		if not state then
			menu.row(1, "Chargement...", true)
		elseif menu.page == "Quetes" then
			drawQuests(state)
		elseif menu.page == "Passe" then
			PassPage.draw(menu, state)
		else
			drawLevels(state)
		end
	end)
	-- S'ouvre là où il y a quelque chose à récupérer.
	function QuestMenu.toggle()
		if menu.isOpen() then
			menu.setOpen(false)
		elseif QuestMenu.ready() > 0 then
			menu.openPage("Quetes")
		elseif QuestMenu.passReady() > 0 then
			menu.openPage("Passe")
		else
			menu.setOpen(true)
		end
	end
	function QuestMenu.openPass()
		menu.openPage("Passe")
	end
	function QuestMenu.close()
		menu.setOpen(false)
	end
	Progression.onChanged(menu.refresh)

	-- Le bandeau « NIVEAU 5 ! » ou « PALIER 3 ! », en haut de l'écran
	local toasts = Ui.screen("RumblersNiveau", 8)
	local queue = 0
	local function announce(heading: string, text: string)
		queue += 1
		task.wait((queue - 1) * TOAST_TIME)
		local toast = Ui.panel(toasts, UDim2.new(0.5, 0, 0, -140), UDim2.fromOffset(460, 104), SkinCards.GOLD)
		toast.AnchorPoint = Vector2.new(0.5, 0)
		Ui.autoScale(toast)
		local title = Ui.title(toast, heading, UDim2.fromOffset(0, 10), UDim2.new(1, 0, 0, 44), 36)
		Ui.glowText(title, SkinCards.GOLD, 3)
		title.TextColor3 = Ui.INK
		local prize = Ui.label(toast, text, UDim2.fromOffset(10, 62), UDim2.new(1, -20, 0, 28), 20)
		prize.TextXAlignment = Enum.TextXAlignment.Center
		prize.TextColor3 = SkinCards.GOLD
		Sounds.play("RoundStart", 0.6)
		TweenService:Create(toast, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Position = UDim2.new(0.5, 0, 0, 90),
		}):Play()
		task.wait(TOAST_TIME - 0.5)
		TweenService:Create(toast, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.new(0.5, 0, 0, -140),
		}):Play()
		task.wait(0.4)
		toast:Destroy()
		queue -= 1
	end
	Progression.onTier(function(tiers)
		local tier = tiers[#tiers]
		local free = BattlePass.FREE[tier]
		local item = free and free.Item and Cosmetics.BY_ID[free.Item]
		announce(`PALIER {tier} !`, if item then `Passe de combat : « {item.Name} » est à toi` else "Ta récompense t'attend dans le passe de combat")
	end)
	Progression.onLevel(function(levels)
		local level = levels[#levels]
		local coins = 0
		local won: Cosmetics.Item? = nil
		for _, passed in levels do
			coins += Progress.levelCoins(passed)
			won = Progress.levelItem(passed) or won
		end
		announce(`NIVEAU {level} !`, `+{coins} pièces` .. (if won then `   et les gants « {won.Name} »` else ""))
	end)
	toasts.Parent = gui.Parent or game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
end

return QuestMenu
