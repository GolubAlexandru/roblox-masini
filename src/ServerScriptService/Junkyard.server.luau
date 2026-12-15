-- Junkyard (Script) – pus în ServerScriptService
-- Ține locurile de parcare, mașinile și proprietarii, răspunde la cererile clientului
-- și schimbă harta la fiecare TimpReset secunde.
-- TOATĂ logica de cumpărare, reparații și vânzare e aici, pe server. Clientul doar cere.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ConfigMasini = require(ReplicatedStorage:WaitForChild("ConfigMasini"))
local ConstructorMasini = require(ServerScriptService:WaitForChild("ConstructorMasini"))
local DateJucator = require(ServerScriptService:WaitForChild("DateJucator"))
local Economie = require(ServerScriptService:WaitForChild("Economie"))
local ManagerHarti = require(ServerScriptService:WaitForChild("ManagerHarti"))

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
	Loc: BasePart, -- pe ce loc din harta curentă stă (un Part LocParcare)
	Piese: Economie.Piese,
	PretCumparare: number, -- fixat când apare mașina
	Proprietar: Player?, -- nil = de vânzare
	AparutLa: number,
	Model: Model,
	Prompt: ProximityPrompt,
	Eticheta: ConstructorMasini.Eticheta,
}

-- Mașinile stau separat de hartă, ca să nu dispară odată cu ea.
local folderMasini = Instance.new("Folder")
folderMasini.Name = "Masini"
folderMasini.Parent = workspace

local semneLocLiber: { [BasePart]: BillboardGui } = {} -- textele „Vine o mașină nouă...”
local nrHarta = 0 -- crește la fiecare reset; așa recunoaștem așteptările rămase de pe harta veche
local masiniAsteptate = 0 -- câte locuri goale așteaptă acum o mașină nouă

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

-- Arată-i proprietarului (și doar lui) unde e mașina: clientul pune acolo semnul „Mașina ta”.
local function actualizeazaPozitia(player: Player, masina: Masina?)
	player:SetAttribute("PozitieMasina", if masina then masina.Model:GetPivot().Position else nil)
end

local function creeazaMasina(loc: BasePart)
	local tip = Economie.AlegeTip()
	local piese = Economie.GenereazaPiese(tip)
	local id = urmatorulId
	urmatorulId += 1

	local model, prompt, eticheta = ConstructorMasini.ConstruiesteMasina(tip, id, loc, folderMasini)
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

local function cateDeVanzare(): number
	local nr = 0
	for _, masina in masini do
		if not masina.Proprietar then
			nr += 1
		end
	end
	return nr
end

-- Pune o mașină nouă pe un loc golit, după `pauza` secunde.
-- Nu pune nimic dacă sunt deja MasiniPeHarta de vânzare (după un reset, mașinile
-- cumpărate sunt în plus față de ele).
local function umpleLocul(loc: BasePart, pauza: number)
	if cateDeVanzare() + masiniAsteptate >= ConfigMasini.MasiniPeHarta then
		return
	end
	if pauza <= 0 then
		creeazaMasina(loc)
		return
	end
	masiniAsteptate += 1
	semneLocLiber[loc].Enabled = true
	local hartaDeAcum = nrHarta
	task.delay(pauza, function()
		if hartaDeAcum == nrHarta then -- altfel harta s-a schimbat și locul nu mai există
			masiniAsteptate -= 1
			creeazaMasina(loc)
		end
	end)
end

-- Scoate mașina din joc și pune alta în locul ei după `pauza` secunde.
local function scoateMasina(masina: Masina, pauza: number, autor: Player?, mesaj: string?)
	masini[masina.Id] = nil
	local proprietar = masina.Proprietar
	if proprietar then
		masinaLui[proprietar] = nil
		proprietar:SetAttribute("MasinaMea", nil)
		actualizeazaPozitia(proprietar, nil)
	end
	masina.Model:Destroy()

	-- Cine are meniul acestei mașini deschis află că nu mai există.
	for _, player in Players:GetPlayers() do
		ActualizareMasina:FireClient(player, masina.Id, nil, if player == autor then mesaj else nil)
	end

	umpleLocul(masina.Loc, pauza)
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
	actualizeazaPozitia(player, masina)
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

-- ===== Schimbarea hărții =====

-- Pune mașinile pe locuri alese la întâmplare din harta dată: întâi cele cumpărate, apoi altele noi.
local function punePeHarta(harta: Model)
	local locuri = ManagerHarti.Locuri(harta)
	Random.new():Shuffle(locuri)
	table.clear(semneLocLiber)
	for _, loc in locuri do
		semneLocLiber[loc] = ConstructorMasini.CreeazaSemn(loc)
	end

	local urmatorul = 1
	for player, masina in masinaLui do
		local locNou = locuri[urmatorul]
		urmatorul += 1
		ConstructorMasini.MutaMasina(masina.Model, masina.Loc, locNou)
		masina.Loc = locNou
		actualizeazaPozitia(player, masina)
	end
	for _ = 1, ConfigMasini.MasiniPeHarta do
		local loc = locuri[urmatorul]
		if not loc then
			break -- nu mai încap
		end
		urmatorul += 1
		creeazaMasina(loc)
	end
end

-- Jucătorii vii aflați acum în junkyard-ul dat (cei din oraș, garaj sau de pe pistă nu).
local function jucatoriiDin(harta: Model): { Player }
	local gasiti = {}
	for _, player in Players:GetPlayers() do
		local personaj = player.Character
		local umanoid = personaj and personaj:FindFirstChildOfClass("Humanoid")
		-- Cine e mort sau încă nu are personaj apare singur la spawn, după ConfigMasini.LocSpawn.
		if personaj and umanoid and umanoid.Health > 0 and ManagerHarti.EInauntru(harta, personaj:GetPivot().Position) then
			table.insert(gasiti, player)
		end
	end
	return gasiti
end

-- Duce jucătorii din junkyard-ul vechi la poarta celui nou, unul lângă altul.
local function mutaJucatorii(harta: Model, veche: Model?)
	if not veche then
		return -- prima hartă: nu e nimeni de mutat
	end
	local spawn = ManagerHarti.PunctSpawn(harta)
	local i = 0
	for _, player in jucatoriiDin(veche) do
		local personaj = player.Character
		local umanoid = personaj and personaj:FindFirstChildOfClass("Humanoid")
		if personaj and umanoid then
			local coloana, rand = i % 4, math.floor(i / 4) % 3
			i += 1
			umanoid.Sit = false
			personaj:PivotTo(spawn * CFrame.new((coloana - 1.5) * 4, 3.5, (rand - 1) * 3.5))
		end
	end
end

-- Trece tot jocul pe harta dată. Nu face nicio pauză (yield), deci nicio cerere de
-- cumpărare, reparare sau vânzare nu se poate strecura la jumătatea schimbării.
local function schimbaHarta(harta: Model)
	nrHarta += 1
	masiniAsteptate = 0
	for id, masina in table.clone(masini) do
		if not masina.Proprietar then
			masini[id] = nil
			masina.Model:Destroy()
		end
	end
	local veche = ManagerHarti.Activeaza(harta)
	punePeHarta(harta)
	mutaJucatorii(harta, veche)
	if veche then
		ManagerHarti.Sterge(veche)
	end
	workspace:SetAttribute("NrHarta", nrHarta) -- clientul închide meniul mașinii
end

-- Cere încărcarea zonei noi pe dispozitivul fiecărui jucător din junkyard, înainte să îl mutăm acolo.
local function pregatesteJucatorii(harta: Model)
	local curenta = ManagerHarti.Curenta()
	if not curenta then
		return
	end
	local pozitie = ManagerHarti.PunctSpawn(harta).Position
	for _, player in jucatoriiDin(curenta) do
		task.spawn(function()
			local ok, eroare = pcall(function()
				player:RequestStreamAroundAsync(pozitie, ConfigMasini.TimpPregatire)
			end)
			if not ok then
				warn("[Junkyard] Harta nouă nu s-a putut încărca din timp pentru " .. player.Name .. ": " .. tostring(eroare))
			end
		end)
	end
end

local function ruleazaReseturile()
	while true do
		local resetLa = workspace:GetServerTimeNow() + ConfigMasini.TimpReset
		workspace:SetAttribute("ResetLa", resetLa) -- din el își calculează clientul numărătoarea
		task.wait(math.max(ConfigMasini.TimpReset - ConfigMasini.TimpPregatire, 0))

		local sablon = ManagerHarti.AlegeSablon()
		local harta = if sablon then ManagerHarti.Incarca(sablon) else nil
		if harta then
			pregatesteJucatorii(harta)
		end
		task.wait(math.max(resetLa - workspace:GetServerTimeNow(), 0))
		if harta then
			schimbaHarta(harta)
		else
			warn("[Junkyard] Nicio hartă bună în ServerStorage/Harti. Rămânem pe cea de acum.")
		end
	end
end

-- ===== Pornire =====

ManagerHarti.CurataPrevizualizarea()
local primaHarta = ManagerHarti.AlegeSablon()
if not primaHarta then
	error("[Junkyard] Nu există nicio hartă bună în ServerStorage/Harti, deci jocul nu poate porni.")
end
schimbaHarta(ManagerHarti.Incarca(primaHarta))
task.spawn(ruleazaReseturile)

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
