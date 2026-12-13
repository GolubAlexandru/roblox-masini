-- Junkyard (Script) – pus în ServerScriptService
-- Ține cele 4 locuri de parcare, mașinile și proprietarii, și răspunde la cererile clientului.
-- TOATĂ logica de cumpărare, reparații și vânzare e aici, pe server. Clientul doar cere.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ConfigMasini = require(ReplicatedStorage:WaitForChild("ConfigMasini"))
local ConstructorMasini = require(ServerScriptService:WaitForChild("ConstructorMasini"))
local DateJucator = require(ServerScriptService:WaitForChild("DateJucator"))
local Economie = require(ServerScriptService:WaitForChild("Economie"))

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

local DeschideMeniu = creeazaRemote("DeschideMeniu") -- server → client: (stare)
local CerereCumparare = creeazaRemote("CerereCumparare") -- client → server: (idMasina)
local CerereReparare = creeazaRemote("CerereReparare") -- client → server: (idMasina, numePiesa)
local CerereVanzare = creeazaRemote("CerereVanzare") -- client → server: (idMasina)
local ActualizareMasina = creeazaRemote("ActualizareMasina") -- server → client: (idMasina, stare?, mesaj?)
folderRemotes.Parent = ReplicatedStorage -- parent la final

-- ===== Starea (doar pe server) =====
type Masina = {
	Id: number, -- unic pentru fiecare mașină; așa recunoaștem un meniu vechi
	Tip: string, -- cheia din ConfigMasini.Masini
	Loc: number, -- pe ce loc de parcare stă
	Piese: Economie.Piese,
	PretCumparare: number, -- fixat când apare mașina
	Proprietar: Player?, -- nil = de vânzare
	AparutLa: number,
	Model: Model,
	Prompt: ProximityPrompt,
	Eticheta: ConstructorMasini.Eticheta,
}

local folderJunkyard, semneLocLiber = ConstructorMasini.ConstruiesteJunkyard()

local masini: { [number]: Masina } = {} -- toate mașinile din junkyard, după id
local masinaLui: { [Player]: Masina } = {} -- mașina cumpărată de fiecare jucător (cel mult una)
local urmatorulId = 1

-- Ce trimitem unui client: doar date de afișat, calculate aici.
local function stareaPentru(player: Player, masina: Masina)
	local configMasina = ConfigMasini.Masini[masina.Tip]
	local raritate = ConfigMasini.Raritati[configMasina.Raritate]
	local piese = {}
	for i, piesa in configMasina.Piese do
		local stare = masina.Piese[piesa.Id]
		piese[i] = {
			Id = piesa.Id,
			Nume = ConfigMasini.Piese[piesa.Id].NumeAfisat,
			Stare = stare,
			CostReparare = Economie.CostReparare(masina.Tip, piesa.Id, stare),
		}
	end
	return {
		Id = masina.Id,
		Nume = configMasina.NumeAfisat,
		Raritate = raritate.NumeAfisat,
		CuloareRaritate = raritate.Culoare,
		Piese = piese,
		PretCumparare = masina.PretCumparare,
		PretVanzare = Economie.PretVanzare(masina.Tip, masina.Piese),
		PretReparata = configMasina.PretBaza,
		Proprietar = if masina.Proprietar then masina.Proprietar.DisplayName else nil,
		EsteAMea = masina.Proprietar == player,
	}
end

-- Răspunde unui singur jucător cu un mesaj și cu starea actuală a mașinii.
local function raspunde(player: Player, masina: Masina, mesaj: string)
	ActualizareMasina:FireClient(player, masina.Id, stareaPentru(player, masina), mesaj)
end

-- Trimite tuturor starea nouă; doar `autor` primește și mesajul.
local function anuntaToti(masina: Masina, autor: Player, mesaj: string)
	for _, player in Players:GetPlayers() do
		ActualizareMasina:FireClient(
			player,
			masina.Id,
			stareaPentru(player, masina),
			if player == autor then mesaj else nil
		)
	end
end

-- ===== Apariția și dispariția mașinilor =====

local function actualizeazaEticheta(masina: Masina)
	local proprietar = masina.Proprietar
	if proprietar then
		local text = "Mașina lui " .. proprietar.DisplayName
		masina.Eticheta.Stare.Text = text
		masina.Eticheta.Stare.TextColor3 = Color3.fromRGB(255, 200, 120)
		masina.Prompt.ObjectText = text
	else
		masina.Eticheta.Stare.Text = "De vânzare: " .. masina.PretCumparare .. "$"
	end
end

local function creeazaMasina(loc: number)
	local tip = Economie.AlegeTip()
	local piese = Economie.GenereazaPiese(tip)
	local id = urmatorulId
	urmatorulId += 1

	local model, prompt, eticheta = ConstructorMasini.ConstruiesteMasina(tip, id, loc, folderJunkyard)
	local masina: Masina = {
		Id = id,
		Tip = tip,
		Loc = loc,
		Piese = piese,
		PretCumparare = Economie.PretCumparare(tip, piese),
		Proprietar = nil,
		AparutLa = os.clock(),
		Model = model,
		Prompt = prompt,
		Eticheta = eticheta,
	}
	masini[id] = masina
	semneLocLiber[loc].Enabled = false
	actualizeazaEticheta(masina)

	prompt.Triggered:Connect(function(player: Player)
		if masini[id] and DateJucator.EsteIncarcat(player) then
			DeschideMeniu:FireClient(player, stareaPentru(player, masina))
		end
	end)
	-- Conexiunea dispare automat când modelul (și prompt-ul) e distrus.
end

-- Scoate mașina din joc și pune alta în locul ei după `pauza` secunde.
local function scoateMasina(masina: Masina, pauza: number, autor: Player?, mesaj: string?)
	masini[masina.Id] = nil
	local proprietar = masina.Proprietar
	if proprietar then
		masinaLui[proprietar] = nil
		proprietar:SetAttribute("MasinaMea", nil)
	end
	masina.Model:Destroy()

	-- Cine are meniul acestei mașini deschis află că nu mai există.
	for _, player in Players:GetPlayers() do
		ActualizareMasina:FireClient(player, masina.Id, nil, if player == autor then mesaj else nil)
	end

	if pauza > 0 then
		semneLocLiber[masina.Loc].Enabled = true
		task.delay(pauza, creeazaMasina, masina.Loc)
	else
		creeazaMasina(masina.Loc)
	end
end

-- ===== Verificări =====

-- Distanța de la personajul jucătorului la mașină (infinit dacă nu are personaj).
local function distantaPanaLa(player: Player, masina: Masina): number
	local personaj = player.Character
	local radacina = personaj and personaj:FindFirstChild("HumanoidRootPart")
	if not radacina or not radacina:IsA("BasePart") then
		return math.huge
	end
	return (radacina.Position - masina.Model:GetPivot().Position).Magnitude
end

-- Limită simplă: o cerere la PauzaIntreCereri secunde per jucător.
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

-- Verificările comune. Întoarce mașina dacă cererea poate continua, altfel nil.
local function verificaCererea(player: Player, idMasina: unknown): Masina?
	if type(idMasina) ~= "number" or preaRepede(player) or not DateJucator.EsteIncarcat(player) then
		return nil -- cerere greșită sau prea deasă: o ignorăm
	end
	local masina = masini[idMasina]
	if not masina then
		ActualizareMasina:FireClient(player, idMasina, nil, "Mașina nu mai e aici.")
		return nil
	end
	if distantaPanaLa(player, masina) > ConfigMasini.DistantaMaxima then
		raspunde(player, masina, "Ești prea departe de mașină.")
		return nil
	end
	return masina
end

-- La fel, dar mașina trebuie să fie și a jucătorului.
local function verificaProprietarul(player: Player, idMasina: unknown): Masina?
	local masina = verificaCererea(player, idMasina)
	if masina and masina.Proprietar ~= player then
		raspunde(player, masina, "Nu e mașina ta.")
		return nil
	end
	return masina
end

-- ===== Cereri de la client =====
-- Niciun handler nu face yield între verificare și schimbare, deci două cereri
-- trimise în același timp se execută pe rând: a doua vede deja rezultatul primei.

CerereCumparare.OnServerEvent:Connect(function(player: Player, idMasina: unknown)
	local masina = verificaCererea(player, idMasina)
	if not masina then
		return
	end
	if masina.Proprietar == player then
		raspunde(player, masina, "Mașina e deja a ta.")
		return
	end
	if masina.Proprietar then
		raspunde(player, masina, "Mașina a fost deja cumpărată de " .. masina.Proprietar.DisplayName .. ".")
		return
	end
	if masinaLui[player] then
		raspunde(player, masina, "Ai deja o mașină. Vinde-o întâi pe aceea.")
		return
	end
	if not DateJucator.Cheltuie(player, masina.PretCumparare) then
		raspunde(player, masina, string.format("Nu ai destui bani. Îți trebuie %d$.", masina.PretCumparare))
		return
	end

	masina.Proprietar = player
	masinaLui[player] = masina
	local nume = ConfigMasini.Masini[masina.Tip].NumeAfisat
	player:SetAttribute("MasinaMea", nume) -- clientul afișează avertizarea cât timp există
	actualizeazaEticheta(masina)
	anuntaToti(masina, player, string.format("Ai cumpărat %s cu %d$.", nume, masina.PretCumparare))
end)

CerereReparare.OnServerEvent:Connect(function(player: Player, idMasina: unknown, numePiesa: unknown)
	if type(numePiesa) ~= "string" then
		return
	end
	local masina = verificaProprietarul(player, idMasina)
	if not masina then
		return
	end

	local stare = masina.Piese[numePiesa]
	local cost = stare and Economie.CostReparare(masina.Tip, numePiesa, stare)
	if not cost then
		return -- piesa nu există pe această mașină
	end
	if stare >= 100 then
		raspunde(player, masina, "Piesa e deja în stare perfectă.")
		return
	end
	if not DateJucator.Cheltuie(player, cost) then
		raspunde(player, masina, string.format("Nu ai destui bani. Îți trebuie %d$.", cost))
		return
	end

	masina.Piese[numePiesa] = 100
	anuntaToti(masina, player, string.format("Ai reparat %s pentru %d$.", ConfigMasini.Piese[numePiesa].NumeAfisat, cost))
end)

CerereVanzare.OnServerEvent:Connect(function(player: Player, idMasina: unknown)
	local masina = verificaProprietarul(player, idMasina)
	if not masina then
		return
	end

	local pret = Economie.PretVanzare(masina.Tip, masina.Piese)
	if not DateJucator.Adauga(player, pret) then
		return
	end
	local mesaj = string.format("Ai vândut %s cu %d$.", ConfigMasini.Masini[masina.Tip].NumeAfisat, pret)
	if DateJucator.AsiguraMinim(player) then
		mesaj ..= string.format(" Ai primit ajutor până la %d$.", ConfigMasini.BaniMinim)
	end
	scoateMasina(masina, ConfigMasini.TimpLocGol, player, mesaj)
end)

-- Cine iese pierde mașina nevândută (garajul vine mai târziu). Locul se eliberează.
Players.PlayerRemoving:Connect(function(player)
	ultimaCerere[player] = nil
	local masina = masinaLui[player]
	if masina then
		scoateMasina(masina, ConfigMasini.TimpLocGol)
	end
end)

-- ===== Pornire =====

for loc in ConfigMasini.LocuriParcare do
	creeazaMasina(loc)
end

local function eCinevaLanga(masina: Masina): boolean
	for _, player in Players:GetPlayers() do
		if distantaPanaLa(player, masina) < ConfigMasini.DistantaSchimbare then
			return true
		end
	end
	return false
end

-- Mașinile necumpărate se schimbă din când în când, ca parcarea să nu se blocheze.
while true do
	task.wait(5)
	for _, masina in table.clone(masini) do
		local vechime = os.clock() - masina.AparutLa
		if not masina.Proprietar and vechime >= ConfigMasini.TimpSchimbare and not eCinevaLanga(masina) then
			scoateMasina(masina, 0)
		end
	end
end
