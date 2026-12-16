-- ConstructorMasini (ModuleScript) – pus în ServerScriptService
-- Pune modelele 3D ale mașinilor pe locurile din hartă. Nu știe nimic despre bani.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local ConfigMasini = require(ReplicatedStorage:WaitForChild("ConfigMasini"))

local ConstructorMasini = {}

-- Textul de deasupra mașinii.
export type Eticheta = { Nume: TextLabel, Raritate: TextLabel, Stare: TextLabel }

local function creeazaBillboard(parinte: BasePart, inaltime: number): BillboardGui
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "Eticheta"
	billboard.Size = UDim2.fromOffset(200, 60)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, inaltime, 0)
	billboard.MaxDistance = 90
	billboard.Parent = parinte
	return billboard
end

local function creeazaText(parinte: BillboardGui, rand: number, randuri: number, culoare: Color3): TextLabel
	local text = Instance.new("TextLabel")
	text.Position = UDim2.fromScale(0, (rand - 1) / randuri)
	text.Size = UDim2.fromScale(1, 1 / randuri)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.GothamBold
	text.TextSize = 16
	text.TextColor3 = culoare
	text.TextStrokeTransparency = 0.3
	text.Text = ""
	text.Parent = parinte
	return text
end

-- Punctul de pe sol unde stă mașina: mijlocul feței de jos a Part-ului LocParcare.
-- Păstrează și înclinarea lui, deci merge și pe pantă.
local function bazaLoc(loc: BasePart): CFrame
	return loc.CFrame * CFrame.new(0, -loc.Size.Y / 2, 0)
end

-- Textul „Vine o mașină nouă...” de deasupra unui loc gol. Dispare odată cu harta.
function ConstructorMasini.CreeazaSemn(loc: BasePart): BillboardGui
	local semn = creeazaBillboard(loc, 3)
	creeazaText(semn, 1, 1, Color3.new(1, 1, 1)).Text = "Vine o mașină nouă..."
	semn.Enabled = false
	return semn
end

-- Mută o mașină deja construită de pe un loc pe altul, fără să o refacă.
function ConstructorMasini.MutaMasina(model: Model, locVechi: BasePart, locNou: BasePart)
	local fataDeLoc = bazaLoc(locVechi):ToObjectSpace(model:GetPivot())
	model:PivotTo(bazaLoc(locNou) * fataDeLoc)
end

-- Construiește o mașină din modelul ei 3D (ServerStorage → ModeleMasini, făcut de UnelteMasini.ModeleMasini).
function ConstructorMasini.ConstruiesteMasina(
	tip: string,
	id: number,
	loc: BasePart,
	parinte: Instance
): (Model, ProximityPrompt, Eticheta)
	local configMasina = ConfigMasini.Masini[tip]
	local raritate = ConfigMasini.Raritati[configMasina.Raritate]

	local model = ServerStorage.ModeleMasini[tip]:Clone()
	model.Name = "Masina_" .. id
	model:PivotTo(bazaLoc(loc))
	local caroserie = model.PrimaryPart :: BasePart

	local billboard = creeazaBillboard(caroserie, caroserie.Size.Y / 2 + 2)
	local eticheta: Eticheta = {
		Nume = creeazaText(billboard, 1, 3, Color3.new(1, 1, 1)),
		Raritate = creeazaText(billboard, 2, 3, raritate.Culoare),
		Stare = creeazaText(billboard, 3, 3, Color3.fromRGB(150, 255, 150)),
	}
	eticheta.Nume.Text = configMasina.NumeAfisat
	eticheta.Raritate.Text = raritate.NumeAfisat

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Inspectează"
	prompt.ObjectText = configMasina.NumeAfisat
	prompt.MaxActivationDistance = ConfigMasini.DistantaPrompt
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.Parent = caroserie

	model.Parent = parinte
	return model, prompt, eticheta
end

return ConstructorMasini
