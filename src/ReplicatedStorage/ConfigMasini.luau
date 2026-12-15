-- ConfigMasini (ModuleScript) – pus în ReplicatedStorage
-- Toate datele despre mașini, piese și economie. Ca să adaugi o mașină nouă,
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

-- În Studio harta se schimbă mai des, ca să testezi repede. Jocul publicat alege singur cealaltă valoare.
local IN_STUDIO = game:GetService("RunService"):IsStudio()

local ConfigMasini = {
	-- ===== Bani =====
	BaniStart = 1000, -- cu cât începe un jucător nou
	BaniMinim = 300, -- dacă n-are mașină și are mai puțin, serverul îi completează până aici

	-- ===== Distanțe (în studs) și timpi (în secunde) =====
	DistantaMaxima = 12, -- cât de aproape trebuie să fie jucătorul ca serverul să accepte cererea
	DistantaPrompt = 10, -- de unde apare „Inspectează” (mai mic decât DistantaMaxima)
	PauzaIntreCereri = 0.3, -- pauza minimă între două cereri ale aceluiași jucător
	TimpLocGol = 30, -- cât stă gol locul după vânzare
	TimpSchimbare = 180, -- după cât timp se schimbă o mașină necumpărată
	DistantaSchimbare = 15, -- mașina nu se schimbă cât timp e cineva mai aproape de atât

	-- ===== Hărți (modelele stau în ServerStorage/Harti) =====
	TimpReset = if IN_STUDIO then 60 else 300, -- la câte secunde se schimbă harta
	TimpAvertizare = if IN_STUDIO then 10 else 30, -- cu câte secunde înainte apare numărătoarea inversă
	TimpPregatire = 10, -- cu câte secunde înainte se încarcă harta nouă, departe de cea veche
	LocuriPeHarta = 14, -- fiecare hartă trebuie să aibă LocParcare1 ... LocParcare14
	MasiniPeHarta = 10, -- câte mașini de vânzare apar (cele cumpărate sunt în plus, dacă încap)

	-- ===== Lumea =====
	-- Unde apar jucătorii când intră în joc sau după ce mor:
	--   "Junkyard" = la poarta junkyard-ului deschis acum (se mută la fiecare reset)
	--   "Piata"    = în piața din centrul orașului (după ce mașinile se pot conduce)
	LocSpawn = "Junkyard",

	-- ===== Rarități =====
	-- Sansa e o pondere: cu cât e mai mare, cu atât raritatea apare mai des.
	Raritati = {
		Comuna = { NumeAfisat = "Comună", Sansa = 60, Culoare = Color3.fromRGB(190, 190, 190) },
		Rara = { NumeAfisat = "Rară", Sansa = 25, Culoare = Color3.fromRGB(80, 150, 255) },
		Epica = { NumeAfisat = "Epică", Sansa = 12, Culoare = Color3.fromRGB(190, 100, 255) },
		Legendara = { NumeAfisat = "Legendară", Sansa = 3, Culoare = Color3.fromRGB(255, 190, 40) },
	},

	-- ===== Profiluri de stare =====
	-- Serverul alege un profil, apoi starea fiecărei piese la întâmplare între cele două limite.
	ProfileStare = {
		AlegereBuna = { Sansa = 35, PiesaScumpa = { 80, 100 }, PieseIeftine = { 10, 35 } },
		Capcana = { Sansa = 20, PiesaScumpa = { 10, 30 }, PieseIeftine = { 75, 100 } },
		Epava = { Sansa = 20, PiesaScumpa = { 10, 30 }, PieseIeftine = { 10, 30 } },
		StareBuna = { Sansa = 10, PiesaScumpa = { 75, 100 }, PieseIeftine = { 75, 100 } },
		Mixta = { Sansa = 15, PiesaScumpa = { 10, 100 }, PieseIeftine = { 10, 100 } },
	},

	-- ===== Piese =====
	-- Cheia (ex. "Motor") e id-ul folosit în cod; NumeAfisat apare în meniu.
	Piese = {
		Motor = { NumeAfisat = "Motor" },
		Roti = { NumeAfisat = "Roți" },
		Baterie = { NumeAfisat = "Baterie" },
	},

	-- ===== Mașini =====
	-- PretCumparare: cât costă la stare 100%.   PretBaza: cu cât se vinde la stare 100%.
	-- Piese, în ordinea din meniu:
	--   CostPeProcent = cât costă repararea unui procent
	--   ScaderePret   = cu câte procente scade prețul de cumpărare când piesa e la 0%
	-- Reguli ca economia să rămână echilibrată:
	--   * PretCumparare >= PretBaza și ScaderePret <= 33, altfel merită revândută fără reparații
	--   * CostPeProcent < PretBaza / 300, altfel repararea piesei aduce pierdere
	Masini = {
		Rabla = {
			NumeAfisat = "Rablă",
			Raritate = "Comuna",
			PretCumparare = 410,
			PretBaza = 400,
			PiesaScumpa = "Motor",
			Piese = {
				{ Id = "Motor", CostPeProcent = 1.25, ScaderePret = 0 },
				{ Id = "Roti", CostPeProcent = 0.6, ScaderePret = 33 },
				{ Id = "Baterie", CostPeProcent = 0.55, ScaderePret = 33 },
			},
			Culoare = Color3.fromRGB(150, 90, 60),
			Material = Enum.Material.CorrodedMetal,
			Forma = {
				Caroserie = Vector3.new(5, 1.5, 10),
				Cabina = Vector3.new(4.4, 1.6, 5),
				CabinaZ = 1,
				Roata = 2,
			},
		},
		Dubita = {
			NumeAfisat = "Dubiță",
			Raritate = "Comuna",
			PretCumparare = 815,
			PretBaza = 800,
			PiesaScumpa = "Roti",
			Piese = {
				{ Id = "Motor", CostPeProcent = 1.25, ScaderePret = 33 },
				{ Id = "Roti", CostPeProcent = 2.5, ScaderePret = 0 },
				{ Id = "Baterie", CostPeProcent = 1.1, ScaderePret = 33 },
			},
			Culoare = Color3.fromRGB(225, 225, 215),
			Material = Enum.Material.SmoothPlastic,
			Forma = {
				Caroserie = Vector3.new(5.4, 1.8, 11),
				Cabina = Vector3.new(5.2, 3.2, 7.6),
				CabinaZ = 1.6,
				Roata = 2.2,
			},
		},
		Coupe = {
			NumeAfisat = "Coupé",
			Raritate = "Rara",
			PretCumparare = 1625,
			PretBaza = 1600,
			PiesaScumpa = "Motor",
			Piese = {
				{ Id = "Motor", CostPeProcent = 5, ScaderePret = 4 },
				{ Id = "Roti", CostPeProcent = 3.5, ScaderePret = 33 },
				{ Id = "Baterie", CostPeProcent = 2.9, ScaderePret = 33 },
			},
			Culoare = Color3.fromRGB(45, 95, 190),
			Material = Enum.Material.SmoothPlastic,
			Forma = {
				Caroserie = Vector3.new(5.2, 1.2, 10.5),
				Cabina = Vector3.new(4.2, 1.2, 3.8),
				CabinaZ = 1.4,
				Roata = 2.2,
				Eleron = true,
			},
		},
		Electrica = {
			NumeAfisat = "Electrica",
			Raritate = "Epica",
			PretCumparare = 4050,
			PretBaza = 4000,
			PiesaScumpa = "Baterie",
			Piese = {
				{ Id = "Motor", CostPeProcent = 8.5, ScaderePret = 33 },
				{ Id = "Roti", CostPeProcent = 7.5, ScaderePret = 33 },
				{ Id = "Baterie", CostPeProcent = 12.5, ScaderePret = 4 },
			},
			Culoare = Color3.fromRGB(130, 60, 190),
			Material = Enum.Material.Glass,
			Forma = {
				Caroserie = Vector3.new(5.2, 1.4, 10),
				Cabina = Vector3.new(4.6, 1.3, 6.4),
				CabinaZ = 0.4,
				Roata = 2.2,
				Dunga = Color3.fromRGB(90, 240, 255),
			},
		},
		Clasica = {
			NumeAfisat = "Clasica de Aur",
			Raritate = "Legendara",
			PretCumparare = 10100,
			PretBaza = 10000,
			PiesaScumpa = "Motor",
			Piese = {
				{ Id = "Motor", CostPeProcent = 31, ScaderePret = 4 },
				{ Id = "Roti", CostPeProcent = 21, ScaderePret = 33 },
				{ Id = "Baterie", CostPeProcent = 19, ScaderePret = 33 },
			},
			Culoare = Color3.fromRGB(235, 180, 40),
			Material = Enum.Material.Metal,
			Forma = {
				Caroserie = Vector3.new(5, 1.4, 12),
				Cabina = Vector3.new(4.2, 1.8, 4),
				CabinaZ = 2.4,
				Roata = 2.6,
				Eleron = true,
				Dunga = Color3.fromRGB(120, 20, 30),
			},
		},
	},
}

return ingheata(ConfigMasini)
