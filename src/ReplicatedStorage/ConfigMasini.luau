-- ConfigMasini (ModuleScript) – pus în ReplicatedStorage
-- Toate datele despre mașini și piese. Ca să adaugi o mașină sau o piesă nouă,
-- modifici doar acest fișier. Nu pune aici nimic secret: clientul îl poate citi.

-- Îngheață tabelul și toate sub-tabelele, ca o scriere greșită să dea eroare imediat.
local function ingheata<T>(tabel: T): T
	for _, valoare in tabel :: any do
		if type(valoare) == "table" and not table.isfrozen(valoare) then
			ingheata(valoare)
		end
	end
	return table.freeze(tabel :: any) :: any
end

local ConfigMasini = {
	-- Banii cu care începe un jucător nou.
	BaniStart = 500,

	-- Cât de aproape (în studs) trebuie să fie jucătorul de mașină ca serverul să accepte cererea.
	DistantaMaxima = 12,

	-- De la ce distanță apare ProximityPrompt-ul „Inspectează” (trebuie să fie mai mic decât DistantaMaxima).
	DistantaPrompt = 10,

	-- O piesă sub acest procent e „stricată”. Fiecare mașină nouă are cel puțin o piesă stricată.
	PragStricat = 50,

	-- Starea minimă cu care poate fi generată o piesă.
	StareMinima = 10,

	-- Pauza minimă (în secunde) între două cereri ale aceluiași jucător.
	PauzaIntreCereri = 0.3,

	-- Unde stă junkyard-ul în lume (centrul podelei).
	PozitieJunkyard = Vector3.new(0, 0, -40),

	-- Piesele posibile. Cheia (ex. "Motor") e id-ul folosit în cod; NumeAfisat apare în meniu.
	-- Costul reparării = CostPeProcent × procentul lipsă (ex. Motor la 20% → 80 × 3 = 240$).
	Piese = {
		Motor = { NumeAfisat = "Motor", CostPeProcent = 3 },
		Roti = { NumeAfisat = "Roți", CostPeProcent = 2 },
		Baterie = { NumeAfisat = "Baterie", CostPeProcent = 2 },
	},

	-- Mașinile posibile. Prețul de vânzare = PretBaza × media stării pieselor / 100.
	-- Piese = lista de piese a mașinii, în ordinea în care apar în meniu.
	Masini = {
		Rabla = {
			NumeAfisat = "Rablă",
			PretBaza = 1000,
			Culoare = Color3.fromRGB(150, 90, 60),
			Piese = { "Motor", "Roti", "Baterie" },
		},
	},
}

return ingheata(ConfigMasini)
