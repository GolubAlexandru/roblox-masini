-- ManagerHarti (ModuleScript) – pus în ServerScriptService
-- Alege, verifică, copiază și șterge hărțile din ServerStorage/Harti.
-- Nu știe nimic despre bani, mașini sau proprietari.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local ConfigMasini = require(ReplicatedStorage:WaitForChild("ConfigMasini"))

-- Cele două locuri de junkyard, unul lângă altul, la nord de oraș. Harta nouă apare mereu în
-- locul gol, ca să se încarce înainte să mutăm jucătorii pe ea; cel vechi devine câmp.
-- Multipli de 4, ca terenul să cadă exact pe celulele lui.
local POZITII = { Vector3.new(-264, 0, -500), Vector3.new(264, 0, -500) }
local NUME_PREVIZUALIZARE = "PrevizualizareHarta"
local JUMATATE_GARD = 98 -- de la centrul hărții la gard (la fel în toate hărțile)

local ManagerHarti = {}

ManagerHarti.Pozitii = table.freeze(table.clone(POZITII))
-- În Studio, previzualizarea pune harta în primul loc (în oraș ar încurca clădirile).
ManagerHarti.LocPrevizualizare = POZITII[1]

local generator = Random.new()
local numeCurent: string? = nil -- ultima hartă activată
local hartaCurenta: Model? = nil
local pozitieCurenta = #POZITII

-- Cât teren ține de o hartă, în celule de 4 studs în jurul centrului ei (vezi și Comun.Teren).
local CELULE_MIN, CELULE_MAX = Vector3.new(-64, -6, -64), Vector3.new(64, 13, 64)
local NUME_TEREN = "RegiuneTeren"
-- Câmpul care rămâne în locul gol (îl face UnelteHarti.Lume). Fără el, locul ar rămâne o groapă.
local NUME_TEREN_GOL = "TerenGol"

-- ===== Teren =====
-- Terenul nu poate fi pus într-un Model ca un Part. Harta îl păstrează ca TerrainRegion, iar noi
-- îl lipim în Workspace când apare harta și îl ștergem când dispare.

local function coltTeren(pozitie: Vector3): Vector3
	return pozitie / 4 + CELULE_MIN
end

-- Copia terenului dintr-un loc de hartă (tot pătratul de 512 x 512, cu aer cu tot).
function ManagerHarti.CopieTeren(pozitie: Vector3): TerrainRegion
	local a = coltTeren(pozitie)
	local b = a + CELULE_MAX - CELULE_MIN
	return workspace.Terrain:CopyRegion(Region3int16.new(Vector3int16.new(a.X, a.Y, a.Z), Vector3int16.new(b.X, b.Y, b.Z)))
end

-- Lipește o copie făcută cu CopieTeren, peste tot ce era în acel loc.
function ManagerHarti.LipesteTeren(regiune: TerrainRegion, pozitie: Vector3)
	local c = coltTeren(pozitie)
	workspace.Terrain:PasteRegion(regiune, Vector3int16.new(c.X, c.Y, c.Z), true)
end

function ManagerHarti.PuneTerenul(harta: Instance, pozitie: Vector3)
	local regiune = harta:FindFirstChild(NUME_TEREN)
	if regiune and regiune:IsA("TerrainRegion") then
		ManagerHarti.LipesteTeren(regiune, pozitie)
	end
end

-- Locul rămas gol devine câmp, la fel ca lumea din jur.
function ManagerHarti.StergeTerenul(pozitie: Vector3)
	local gol = ServerStorage:FindFirstChild(NUME_TEREN_GOL)
	if gol and gol:IsA("TerrainRegion") then
		ManagerHarti.LipesteTeren(gol, pozitie)
		return
	end
	warn("[ManagerHarti] Lipsește ServerStorage." .. NUME_TEREN_GOL .. ", deci locul rămâne gol. Rulează UnelteHarti.Lume.")
	local marime = (CELULE_MAX - CELULE_MIN) * 4
	local centru = pozitie + (CELULE_MAX + CELULE_MIN) * 2
	workspace.Terrain:FillRegion(Region3.new(centru - marime / 2, centru + marime / 2), 4, Enum.Material.Air)
end

-- Salvează în hartă terenul din Workspace (doar când construim sau modificăm harta).
function ManagerHarti.CopiazaTerenul(harta: Instance, pozitie: Vector3)
	local veche = harta:FindFirstChild(NUME_TEREN)
	if veche then
		veche:Destroy()
	end
	local regiune = ManagerHarti.CopieTeren(pozitie)
	regiune.Name = NUME_TEREN
	regiune.Parent = harta
end

-- ===== Hărți =====

local function gasesteSpawn(harta: Instance): SpawnLocation?
	return harta:FindFirstChildWhichIsA("SpawnLocation", true)
end

-- Locurile de mașini ale hărții, în ordine: LocParcare1, LocParcare2...
function ManagerHarti.Locuri(harta: Instance): { BasePart }
	local locuri = {}
	for nr = 1, ConfigMasini.LocuriPeHarta do
		local loc = harta:FindFirstChild("LocParcare" .. nr, true)
		if loc and loc:IsA("BasePart") then
			table.insert(locuri, loc)
		end
	end
	return locuri
end

-- Are harta tot ce îi trebuie jocului? Întoarce și explicația, dacă nu.
function ManagerHarti.Verifica(harta: Instance): (boolean, string?)
	if not harta:IsA("Model") then
		return false, "nu e un Model"
	end
	if not gasesteSpawn(harta) then
		return false, "lipsește SpawnLocation"
	end
	local gasite = #ManagerHarti.Locuri(harta)
	if gasite < ConfigMasini.LocuriPeHarta then
		return false, string.format("are %d locuri de mașini din %d", gasite, ConfigMasini.LocuriPeHarta)
	end
	return true
end

-- Alege la întâmplare o hartă bună, alta decât cea de acum. Dacă e una singură, o repetă.
function ManagerHarti.AlegeSablon(): Model?
	local bune, curenta = {}, nil
	for _, harta in ServerStorage:WaitForChild("Harti"):GetChildren() do
		local ok, motiv = ManagerHarti.Verifica(harta)
		if not ok then
			warn(string.format("[ManagerHarti] Sar peste %s: %s.", harta.Name, motiv or "?"))
		elseif harta.Name == numeCurent then
			curenta = harta
		else
			table.insert(bune, harta)
		end
	end
	if #bune == 0 then
		return curenta
	end
	return bune[generator:NextInteger(1, #bune)]
end

-- Copiază harta în Workspace, departe de cea de acum. Spawn-ul ei e oprit până la Activeaza.
function ManagerHarti.Incarca(sablon: Model): Model
	local harta = sablon:Clone()
	local spawn = gasesteSpawn(harta) :: SpawnLocation
	spawn.Enabled = false
	local pozitie = POZITII[pozitieCurenta % #POZITII + 1]
	ManagerHarti.PuneTerenul(harta, pozitie)
	local regiune = harta:FindFirstChild(NUME_TEREN)
	if regiune then
		regiune:Destroy() -- copia din joc nu mai are nevoie de ea
	end
	harta:PivotTo(harta:GetPivot() + pozitie)
	harta.Parent = workspace
	return harta
end

-- Indicatorul din drum arată spre locul în care e junkyard-ul deschis.
local function actualizeazaIndicatorul()
	local lume = workspace:FindFirstChild("Lume")
	local indicator = lume and lume:FindFirstChild("IndicatorJunkyard", true)
	local text = indicator and indicator:FindFirstChild("Sageata", true)
	if text and text:IsA("TextLabel") then
		text.Text = if POZITII[pozitieCurenta].X < 0 then "◀  JUNKYARD" else "JUNKYARD  ▶"
	end
end

-- Bariera „ÎNCHIS” de la capătul drumului (o face UnelteHarti.Oras): se vede doar la locul gol.
local bariere: { Instance }? = nil
local folderBariere: Instance? = nil
local function actualizeazaBarierele()
	if not bariere then
		local oras = workspace:FindFirstChild("Oras")
		local folder = oras and oras:FindFirstChild("BariereJunkyard")
		if not folder then
			return
		end
		folderBariere = folder
		bariere = folder:GetChildren()
	end
	for _, b in bariere :: { Instance } do
		b.Parent = if b:GetAttribute("Loc") == pozitieCurenta then nil else folderBariere
	end
end

-- Pornește spawn-ul ales în ConfigMasini.LocSpawn și îl oprește pe celălalt.
local function alegeSpawnul(harta: Model)
	local oras = workspace:FindFirstChild("Oras")
	local piata = oras and oras:FindFirstChild("SpawnPiata", true)
	local inPiata = ConfigMasini.LocSpawn == "Piata"
	if inPiata and not (piata and piata:IsA("SpawnLocation")) then
		warn("[ManagerHarti] LocSpawn e „Piata”, dar lipsește Workspace.Oras.SpawnPiata. Jucătorii apar la junkyard.")
		inPiata = false
	elseif not inPiata and ConfigMasini.LocSpawn ~= "Junkyard" then
		warn("[ManagerHarti] LocSpawn trebuie să fie „Junkyard” sau „Piata”. Jucătorii apar la junkyard.")
	end
	(gasesteSpawn(harta) :: SpawnLocation).Enabled = not inPiata
	if piata and piata:IsA("SpawnLocation") then
		piata.Enabled = inPiata
	end
end

-- Harta dată devine cea curentă. Întoarce harta veche; cine cheamă funcția o șterge
-- după ce a mutat jucătorii.
function ManagerHarti.Activeaza(harta: Model): Model?
	local veche = hartaCurenta
	if veche then
		local spawnVechi = gasesteSpawn(veche)
		if spawnVechi then
			spawnVechi.Enabled = false
		end
	end
	alegeSpawnul(harta)
	hartaCurenta = harta
	numeCurent = harta.Name
	pozitieCurenta = pozitieCurenta % #POZITII + 1
	actualizeazaIndicatorul()
	actualizeazaBarierele()
	workspace:SetAttribute("JunkyardDeschis", pozitieCurenta) -- 1 = locul din vest, 2 = cel din est
	return veche
end

-- Harta pe care se joacă acum (nil înainte de prima).
function ManagerHarti.Curenta(): Model?
	return hartaCurenta
end

-- E punctul în interiorul gardului hărții (sau chiar în poartă)?
function ManagerHarti.EInauntru(harta: Model, punct: Vector3): boolean
	local fata = punct - harta:GetPivot().Position
	local limita = JUMATATE_GARD + 6
	return math.abs(fata.X) <= limita and math.abs(fata.Z) <= limita
end

-- Șterge o hartă din Workspace, cu tot cu terenul ei.
function ManagerHarti.Sterge(harta: Model)
	local pozitie = harta:GetPivot().Position
	harta:Destroy()
	ManagerHarti.StergeTerenul(pozitie)
end

-- Unde apar jucătorii pe o hartă.
function ManagerHarti.PunctSpawn(harta: Model): CFrame
	local spawn = gasesteSpawn(harta) :: SpawnLocation
	return spawn.CFrame * CFrame.new(0, spawn.Size.Y / 2, 0)
end

-- Dacă ai uitat o hartă în previzualizare și ai apăsat Play, jocul folosește versiunea din
-- ServerStorage. Copia ta din Workspace e ștearsă doar din sesiunea de Play.
function ManagerHarti.CurataPrevizualizarea()
	local previzualizare = workspace:FindFirstChild(NUME_PREVIZUALIZARE)
	if previzualizare then
		warn("[ManagerHarti] Ai o hartă în previzualizare. Jocul folosește versiunea din ServerStorage; ca să vezi modificările, pune harta înapoi cu PuneInapoi().")
		previzualizare:Destroy()
		ManagerHarti.StergeTerenul(ManagerHarti.LocPrevizualizare)
	end
end

return ManagerHarti
