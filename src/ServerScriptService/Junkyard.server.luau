-- Junkyard (Script) – pus în ServerScriptService
-- Construiește junkyard-ul și mașina, ține starea pieselor și răspunde la cererile clientului.
-- TOATĂ logica de bani, reparații și prețuri e aici, pe server. Clientul doar cere.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ConfigMasini = require(ReplicatedStorage:WaitForChild("ConfigMasini"))
local DateJucator = require(ServerScriptService:WaitForChild("DateJucator"))

DateJucator.Porneste()

-- ===== RemoteEvent-uri =====
-- Le creăm din cod, ca să nu le faci manual în Studio.
local folderRemotes = Instance.new("Folder")
folderRemotes.Name = "Remotes"

local function creeazaRemote(nume: string): RemoteEvent
	local remote = Instance.new("RemoteEvent")
	remote.Name = nume
	remote.Parent = folderRemotes
	return remote
end

local DeschideMeniu = creeazaRemote("DeschideMeniu") -- server → client: deschide meniul cu starea mașinii
local CerereReparare = creeazaRemote("CerereReparare") -- client → server: (idMasina, numePiesa)
local CerereVanzare = creeazaRemote("CerereVanzare") -- client → server: (idMasina)
local ActualizareMasina = creeazaRemote("ActualizareMasina") -- server → client: (stare, mesaj?)
folderRemotes.Parent = ReplicatedStorage -- parent la final

-- ===== Junkyard-ul =====
local INALTIME_PODEA = 0.2 -- partea de sus a podelei

local folderJunkyard = Instance.new("Folder")
folderJunkyard.Name = "Junkyard"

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

local podea = creeazaPart(
	"Podea",
	Vector3.new(60, 0.4, 60),
	CFrame.new(ConfigMasini.PozitieJunkyard + Vector3.new(0, INALTIME_PODEA - 0.2, 0)),
	Color3.fromRGB(110, 95, 75),
	folderJunkyard
)
podea.Material = Enum.Material.Ground
folderJunkyard.Parent = workspace

-- ===== Starea mașinii (doar pe server) =====
type Masina = {
	Id: number, -- crește la fiecare mașină nouă; așa recunoaștem un meniu vechi
	Tip: string, -- cheia din ConfigMasini.Masini
	Piese: { [string]: number }, -- numePiesa → stare 0..100
	Model: Model,
}

local masinaCurenta: Masina
local urmatorulId = 1

-- Lista tipurilor de mașini, sortată ca să fie mereu aceeași ordine.
local tipuriMasini = {}
for tip in ConfigMasini.Masini do
	table.insert(tipuriMasini, tip)
end
table.sort(tipuriMasini)

local function costReparare(numePiesa: string, stare: number): number
	local configPiesa = ConfigMasini.Piese[numePiesa]
	return math.ceil(configPiesa.CostPeProcent * (100 - stare))
end

local function pretVanzare(masina: Masina): number
	local configMasina = ConfigMasini.Masini[masina.Tip]
	local suma = 0
	for _, numePiesa in configMasina.Piese do
		suma += masina.Piese[numePiesa]
	end
	local medie = suma / #configMasina.Piese
	return math.floor(configMasina.PretBaza * medie / 100 + 0.5)
end

-- Ce trimitem clientului: doar date de afișat, calculate aici.
local function stareaPentruClient(masina: Masina)
	local configMasina = ConfigMasini.Masini[masina.Tip]
	local piese = {}
	for i, numePiesa in configMasina.Piese do
		local stare = masina.Piese[numePiesa]
		piese[i] = {
			Id = numePiesa,
			Nume = ConfigMasini.Piese[numePiesa].NumeAfisat,
			Stare = stare,
			CostReparare = costReparare(numePiesa, stare),
		}
	end
	return {
		Id = masina.Id,
		Nume = configMasina.NumeAfisat,
		Piese = piese,
		PretVanzare = pretVanzare(masina),
	}
end

-- Generează stări la întâmplare; cel puțin o piesă e sub PragStricat.
local function genereazaPiese(tip: string): { [string]: number }
	local listaPiese = ConfigMasini.Masini[tip].Piese
	local piese = {}
	for _, numePiesa in listaPiese do
		piese[numePiesa] = math.random(ConfigMasini.StareMinima, 100)
	end
	local piesaStricata = listaPiese[math.random(1, #listaPiese)]
	piese[piesaStricata] = math.random(ConfigMasini.StareMinima, ConfigMasini.PragStricat - 1)
	return piese
end

-- Construiește modelul mașinii din Part-uri (simplu, nu trebuie să arate frumos).
local function construiesteModel(tip: string, id: number): Model
	local configMasina = ConfigMasini.Masini[tip]
	local baza = CFrame.new(ConfigMasini.PozitieJunkyard + Vector3.new(0, INALTIME_PODEA, 0))

	local model = Instance.new("Model")
	model.Name = "Masina_" .. id

	local caroserie = creeazaPart("Caroserie", Vector3.new(5, 1.5, 10), baza * CFrame.new(0, 1.75, 0), configMasina.Culoare, model)
	creeazaPart("Cabina", Vector3.new(4.4, 1.6, 5), baza * CFrame.new(0, 3.3, 1), configMasina.Culoare, model)
	creeazaPart("Motor", Vector3.new(2, 0.6, 2.5), baza * CFrame.new(-0.5, 2.8, -3.2), Color3.fromRGB(60, 60, 60), model)
	creeazaPart("Baterie", Vector3.new(0.8, 0.6, 1), baza * CFrame.new(1.4, 2.8, -3.2), Color3.fromRGB(20, 20, 20), model)

	-- Roțile: cilindrii au axa pe X, deci stau deja ca niște roți.
	for _, x in { -2.6, 2.6 } do
		for _, z in { -3.2, 3.2 } do
			local roata = creeazaPart("Roata", Vector3.new(1, 2, 2), baza * CFrame.new(x, 1, z), Color3.fromRGB(30, 30, 30), model)
			roata.Shape = Enum.PartType.Cylinder
		end
	end

	model.PrimaryPart = caroserie

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Inspectează"
	prompt.ObjectText = configMasina.NumeAfisat
	prompt.MaxActivationDistance = ConfigMasini.DistantaPrompt
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.Parent = caroserie

	model.Parent = folderJunkyard
	return model
end

-- ===== Verificări =====

-- true dacă personajul jucătorului e suficient de aproape de mașina curentă.
local function esteAproape(player: Player): boolean
	local personaj = player.Character
	local radacina = personaj and personaj:FindFirstChild("HumanoidRootPart")
	if not radacina or not radacina:IsA("BasePart") then
		return false
	end
	local distanta = (radacina.Position - masinaCurenta.Model:GetPivot().Position).Magnitude
	return distanta <= ConfigMasini.DistantaMaxima
end

-- Limită simplă de cereri: o cerere la PauzaIntreCereri secunde per jucător.
local ultimaCerere: { [Player]: number } = {}
local function preaRepede(player: Player): boolean
	local acum = os.clock()
	local ultima = ultimaCerere[player]
	if ultima and acum - ultima < ConfigMasini.PauzaIntreCereri then
		return true
	end
	ultimaCerere[player] = acum
	return false
end
Players.PlayerRemoving:Connect(function(player)
	ultimaCerere[player] = nil
end)

-- Verificările comune pentru reparare și vânzare. Întoarce true dacă cererea poate continua.
local function verificaCererea(player: Player, idMasina: unknown): boolean
	if type(idMasina) ~= "number" then
		return false -- argument greșit: ignorăm în liniște
	end
	if preaRepede(player) then
		return false
	end
	if not DateJucator.EsteIncarcat(player) then
		return false
	end
	if idMasina ~= masinaCurenta.Id then
		-- Meniul jucătorului arată o mașină care nu mai există: îi trimitem starea actuală.
		ActualizareMasina:FireClient(player, stareaPentruClient(masinaCurenta), "Mașina a fost deja vândută.")
		return false
	end
	if not esteAproape(player) then
		ActualizareMasina:FireClient(player, stareaPentruClient(masinaCurenta), "Ești prea departe de mașină.")
		return false
	end
	return true
end

-- Trimite starea nouă tuturor; doar jucătorul care a acționat primește și mesajul.
local function anuntaToti(autor: Player, mesaj: string)
	local stare = stareaPentruClient(masinaCurenta)
	for _, player in Players:GetPlayers() do
		ActualizareMasina:FireClient(player, stare, if player == autor then mesaj else nil)
	end
end

-- ===== Mașina =====

local function creeazaMasinaNoua()
	local tip = tipuriMasini[math.random(1, #tipuriMasini)]
	local id = urmatorulId
	urmatorulId += 1

	local masina: Masina = {
		Id = id,
		Tip = tip,
		Piese = genereazaPiese(tip),
		Model = construiesteModel(tip, id),
	}
	masinaCurenta = masina

	-- Când jucătorul apasă „Inspectează”, serverul îi trimite meniul.
	local prompt = masina.Model.PrimaryPart:FindFirstChildOfClass("ProximityPrompt")
	prompt.Triggered:Connect(function(player: Player)
		if masinaCurenta ~= masina or not DateJucator.EsteIncarcat(player) or not esteAproape(player) then
			return
		end
		DeschideMeniu:FireClient(player, stareaPentruClient(masina))
	end)
	-- Conexiunea dispare automat când modelul (și prompt-ul) e distrus.
end

-- ===== Cereri de la client =====

CerereReparare.OnServerEvent:Connect(function(player: Player, idMasina: unknown, numePiesa: unknown)
	if type(numePiesa) ~= "string" then
		return
	end
	if not verificaCererea(player, idMasina) then
		return
	end

	local stare = masinaCurenta.Piese[numePiesa]
	if stare == nil then
		return -- piesa nu există pe această mașină
	end
	if stare >= 100 then
		ActualizareMasina:FireClient(player, stareaPentruClient(masinaCurenta), "Piesa e deja în stare perfectă.")
		return
	end

	local cost = costReparare(numePiesa, stare)
	if not DateJucator.Cheltuie(player, cost) then
		ActualizareMasina:FireClient(
			player,
			stareaPentruClient(masinaCurenta),
			string.format("Nu ai destui bani. Îți trebuie %d$.", cost)
		)
		return
	end

	masinaCurenta.Piese[numePiesa] = 100
	local numeAfisat = ConfigMasini.Piese[numePiesa].NumeAfisat
	anuntaToti(player, string.format("Ai reparat %s pentru %d$.", numeAfisat, cost))
end)

CerereVanzare.OnServerEvent:Connect(function(player: Player, idMasina: unknown)
	if not verificaCererea(player, idMasina) then
		return
	end

	local pret = pretVanzare(masinaCurenta)
	local numeMasina = ConfigMasini.Masini[masinaCurenta.Tip].NumeAfisat
	if not DateJucator.Adauga(player, pret) then
		return
	end

	-- Fără yield între verificare și schimbare, deci doi jucători nu pot vinde aceeași mașină.
	masinaCurenta.Model:Destroy()
	creeazaMasinaNoua()
	anuntaToti(player, string.format("Ai vândut %s cu %d$. A apărut o mașină nouă.", numeMasina, pret))
end)

creeazaMasinaNoua()
