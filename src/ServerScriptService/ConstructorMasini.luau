-- ConstructorMasini (ModuleScript) – pus în ServerScriptService
-- Construiește din Part-uri podeaua, locurile de parcare și mașinile. Nu știe nimic despre bani.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigMasini = require(ReplicatedStorage:WaitForChild("ConfigMasini"))

local INALTIME_PODEA = 0.2 -- partea de sus a podelei
local NEGRU = Color3.fromRGB(30, 30, 30)

local ConstructorMasini = {}

-- Textul de deasupra mașinii.
export type Eticheta = { Nume: TextLabel, Raritate: TextLabel, Stare: TextLabel }

local function creeazaPart(nume: string, marime: Vector3, cframe: CFrame, culoare: Color3, parinte: Instance): Part
	local part = Instance.new("Part")
	part.Name = nume
	part.Size = marime
	part.CFrame = cframe
	part.Color = culoare
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parinte -- parent la final
	return part
end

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

-- Centrul unui loc de parcare, la nivelul podelei.
function ConstructorMasini.PozitieLoc(loc: number): CFrame
	return CFrame.new(ConfigMasini.PozitieJunkyard + ConfigMasini.LocuriParcare[loc] + Vector3.new(0, INALTIME_PODEA, 0))
end

-- Podeaua și locurile de parcare. Întoarce folderul și textele „loc liber”, în ordinea locurilor.
function ConstructorMasini.ConstruiesteJunkyard(): (Folder, { BillboardGui })
	local folder = Instance.new("Folder")
	folder.Name = "Junkyard"

	local podea = creeazaPart(
		"Podea",
		ConfigMasini.MarimePodea,
		CFrame.new(ConfigMasini.PozitieJunkyard),
		Color3.fromRGB(110, 95, 75),
		folder
	)
	podea.Material = Enum.Material.Ground

	local semne = {}
	for loc in ConfigMasini.LocuriParcare do
		local marcaj = creeazaPart(
			"Loc_" .. loc,
			Vector3.new(9, 0.1, 15),
			ConstructorMasini.PozitieLoc(loc),
			Color3.fromRGB(85, 85, 90),
			folder
		)
		marcaj.Material = Enum.Material.Concrete
		local semn = creeazaBillboard(marcaj, 3)
		creeazaText(semn, 1, 1, Color3.new(1, 1, 1)).Text = "Vine o mașină nouă..."
		semn.Enabled = false
		semne[loc] = semn
	end

	folder.Parent = workspace
	return folder, semne
end

-- Construiește o mașină după câmpurile Forma, Culoare și Material din config.
function ConstructorMasini.ConstruiesteMasina(
	tip: string,
	id: number,
	loc: number,
	parinte: Instance
): (Model, ProximityPrompt, Eticheta)
	local configMasina = ConfigMasini.Masini[tip]
	local raritate = ConfigMasini.Raritati[configMasina.Raritate]
	local forma = configMasina.Forma
	local baza = ConstructorMasini.PozitieLoc(loc)

	local model = Instance.new("Model")
	model.Name = "Masina_" .. id

	-- Caroseria stă puțin deasupra centrului roților; restul se așază pe ea.
	local marime = forma.Caroserie
	local centruY = forma.Roata / 2 + marime.Y / 2
	local sus = centruY + marime.Y / 2
	local caroserie = creeazaPart("Caroserie", marime, baza * CFrame.new(0, centruY, 0), configMasina.Culoare, model)
	caroserie.Material = configMasina.Material
	local cabina = creeazaPart(
		"Cabina",
		forma.Cabina,
		baza * CFrame.new(0, sus + forma.Cabina.Y / 2, forma.CabinaZ),
		configMasina.Culoare:Lerp(Color3.new(0, 0, 0), 0.25),
		model
	)
	cabina.Material = configMasina.Material

	-- Motorul și bateria, în față (fața mașinii e spre -Z).
	local fata = -marime.Z / 2
	creeazaPart("Motor", Vector3.new(2, 0.5, 1.8), baza * CFrame.new(-0.6, sus + 0.2, fata + 1.4), Color3.fromRGB(70, 70, 70), model)
	creeazaPart("Baterie", Vector3.new(0.8, 0.5, 1), baza * CFrame.new(1.3, sus + 0.2, fata + 1.4), NEGRU, model)

	-- Roțile: cilindrii au axa pe X, deci stau deja ca niște roți.
	for _, x in { -marime.X / 2, marime.X / 2 } do
		for _, z in { fata + 2, -fata - 2 } do
			local roata = creeazaPart(
				"Roata",
				Vector3.new(0.9, forma.Roata, forma.Roata),
				baza * CFrame.new(x, forma.Roata / 2, z),
				NEGRU,
				model
			)
			roata.Shape = Enum.PartType.Cylinder
		end
	end

	if forma.Eleron then
		creeazaPart("Eleron", Vector3.new(marime.X, 0.2, 1), baza * CFrame.new(0, sus + 0.8, -fata - 0.6), configMasina.Culoare, model)
		for _, x in { -1.6, 1.6 } do
			creeazaPart("Suport", Vector3.new(0.2, 0.8, 0.4), baza * CFrame.new(x, sus + 0.4, -fata - 0.6), NEGRU, model)
		end
	end
	if forma.Dunga then
		local dunga = creeazaPart("Dunga", Vector3.new(marime.X + 0.1, 0.25, marime.Z + 0.1), baza * CFrame.new(0, centruY, 0), forma.Dunga, model)
		dunga.Material = Enum.Material.Neon
	end

	model.PrimaryPart = caroserie

	local billboard = creeazaBillboard(caroserie, forma.Cabina.Y + 3)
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
