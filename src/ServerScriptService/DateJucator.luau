-- DateJucator (ModuleScript) – pus în ServerScriptService
-- Se ocupă de banii jucătorilor: încărcare din DataStore, leaderstats, salvare.
-- Doar serverul îl poate folosi (ServerScriptService nu ajunge la client).
--
-- Cum salvăm (după skill-ul roblox-datastores):
--   * cheia e "Player_<UserId>", valoarea e { data = { Bani = ... }, lock = { owner, at } }
--   * la intrare „revendicăm” cheia (session lock), ca un alt server să nu scrie peste noi
--   * salvăm doar cu UpdateAsync și doar dacă suntem încă proprietarii cheii
--   * salvăm la ieșire, la oprirea serverului (BindToClose) și periodic, nu la fiecare schimbare
--   * dacă încărcarea eșuează, NU salvăm nimic, ca să nu ștergem banii reali cu valoarea de start

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ConfigMasini = require(ReplicatedStorage:WaitForChild("ConfigMasini"))

local store = DataStoreService:GetDataStore("DateJucatori_v1")

-- Id unic pentru acest server (game.JobId e gol în Studio, deci nu e bun aici).
local ID_SESIUNE = HttpService:GenerateGUID(false)
-- Cât timp (secunde) rămâne valabil un lock fără reîmprospătare. Trebuie să fie mai mare
-- decât intervalul de salvare + timpul de oprire a serverului.
local DURATA_LEASE = 300
local INTERVAL_SALVARE = 90
local INCERCARI = 3

type Sesiune = {
	Cheie: string,
	Bani: number,
	ValoareBani: IntValue, -- leaderstats.Bani, doar oglindă pentru afișare
}

-- Sesiunile jucătorilor ale căror date s-au încărcat cu succes. Aici e adevărul despre bani.
local sesiuni: { [Player]: Sesiune } = {}
-- Câte salvări sunt în curs (BindToClose așteaptă să ajungă la 0).
local salvariInCurs = 0
-- Câte salvări sunt în curs pe fiecare cheie (dacă jucătorul reintră pe același server, așteptăm).
local cheiInSalvare: { [string]: number } = {}

local DateJucator = {}

-- Rulează o funcție cu pcall, de mai multe ori, cu pauze tot mai mari între încercări.
-- Folosim asta doar pentru operații sigure de repetat (UpdateAsync care scrie toată starea).
local function cuReincercari(functie: () -> ()): (boolean, any)
	local ultimaEroare
	for incercare = 1, INCERCARI do
		local ok, eroare = pcall(functie)
		if ok then
			return true, nil
		end
		ultimaEroare = eroare
		if incercare < INCERCARI then
			task.wait(2 ^ incercare + math.random())
		end
	end
	return false, ultimaEroare
end

-- Revendică cheia pentru acest server și întoarce datele salvate (nil = jucător nou).
-- Întoarce: reusit, date, motivEsec
local function revendica(cheie: string): (boolean, any, string?)
	for incercare = 1, INCERCARI do
		local revendicat, ocupat, dateIncarcate = false, false, nil

		local ok, eroare = pcall(function()
			store:UpdateAsync(cheie, function(inregistrare)
				-- Callback-ul poate rula de mai multe ori: resetăm rezultatele de fiecare dată.
				revendicat, ocupat, dateIncarcate = false, false, nil
				inregistrare = inregistrare or {}
				local lock = inregistrare.lock
				local acum = os.time()
				if lock and lock.owner ~= ID_SESIUNE and acum - (tonumber(lock.at) or 0) < DURATA_LEASE then
					ocupat = true
					return nil -- alt server are cheia: anulăm scrierea
				end
				inregistrare.lock = { owner = ID_SESIUNE, at = acum }
				revendicat = true
				dateIncarcate = inregistrare.data
				return inregistrare
			end)
		end)

		if ok and revendicat then
			return true, dateIncarcate, nil
		end
		if not ok then
			warn("[DateJucator] Încărcare eșuată pentru", cheie, eroare)
		end
		if incercare < INCERCARI then
			-- Dacă alt server încă salvează (ex. reintrare rapidă), așteptăm mai mult.
			task.wait((if ocupat then 5 else 2 ^ incercare) + math.random())
		elseif ocupat then
			return false, nil, "ocupat"
		end
	end
	return false, nil, "eroare"
end

-- Scrie datele în cheie, doar dacă acest server e încă proprietarul.
-- Dacă `elibereaza` e true, scoate și lock-ul (la ieșirea jucătorului).
-- Dacă `date` e nil, păstrează datele existente (folosit doar ca să eliberăm lock-ul).
local function scrie(cheie: string, date: { Bani: number }?, elibereaza: boolean): boolean
	cheiInSalvare[cheie] = (cheiInSalvare[cheie] or 0) + 1
	salvariInCurs += 1

	local ok, eroare = cuReincercari(function()
		store:UpdateAsync(cheie, function(inregistrare)
			if not inregistrare or not inregistrare.lock or inregistrare.lock.owner ~= ID_SESIUNE then
				return nil -- am pierdut cheia: nu scriem niciodată date vechi peste date noi
			end
			if date ~= nil then
				inregistrare.data = date
			end
			inregistrare.lock = if elibereaza then nil else { owner = ID_SESIUNE, at = os.time() }
			return inregistrare
		end)
	end)

	salvariInCurs -= 1
	local ramase = cheiInSalvare[cheie] - 1
	cheiInSalvare[cheie] = if ramase > 0 then ramase else nil
	if not ok then
		warn("[DateJucator] Salvare eșuată pentru", cheie, eroare)
	end
	return ok
end

-- Transformă ce am citit din DataStore într-o sumă validă de bani.
local function baniDinDate(date: any): number
	if type(date) == "table" and type(date.Bani) == "number" and date.Bani == date.Bani then
		return math.max(0, math.floor(date.Bani))
	end
	return ConfigMasini.BaniStart -- jucător nou
end

local function creeazaLeaderstats(player: Player, bani: number): IntValue
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats" -- exact acest nume apare pe leaderboard-ul implicit
	local valoareBani = Instance.new("IntValue")
	valoareBani.Name = "Bani"
	valoareBani.Value = bani
	valoareBani.Parent = leaderstats
	leaderstats.Parent = player -- parent la final
	return valoareBani
end

local function laIntrare(player: Player)
	local cheie = "Player_" .. player.UserId

	-- Dacă jucătorul tocmai a ieșit de pe acest server și salvarea lui e în curs, o așteptăm.
	while cheiInSalvare[cheie] do
		task.wait(0.1)
	end

	local reusit, date, motiv = revendica(cheie)

	-- Jucătorul a ieșit cât timp încărcam: eliberăm cheia fără să schimbăm datele.
	if player.Parent ~= Players then
		if reusit then
			scrie(cheie, nil, true)
		end
		return
	end

	if not reusit then
		if RunService:IsStudio() then
			warn(
				"[DateJucator] Nu pot încărca datele. În Studio: publică place-ul și activează "
					.. "File → Experience Settings → Security → Enable Studio Access to API Services."
			)
		end
		local mesaj = if motiv == "ocupat"
			then "Datele tale sunt încă folosite de alt server. Încearcă din nou peste un minut."
			else "Nu am putut încărca datele tale. Încearcă din nou peste câteva minute."
		player:Kick(mesaj)
		return
	end

	-- La intrare nimeni nu are mașină, deci completăm banii până la minim dacă e nevoie.
	local bani = math.max(baniDinDate(date), ConfigMasini.BaniMinim)
	sesiuni[player] = {
		Cheie = cheie,
		Bani = bani,
		ValoareBani = creeazaLeaderstats(player, bani),
	}
	player:SetAttribute("DateIncarcate", true)
end

local function laIesire(player: Player)
	local sesiune = sesiuni[player]
	if not sesiune then
		return -- datele nu s-au încărcat: nu salvăm nimic
	end
	sesiuni[player] = nil -- ca BindToClose să nu-l salveze a doua oară
	-- Citim valorile ÎNAINTE de orice yield (Player-ul e distrus la scurt timp după ieșire).
	local date = { Bani = sesiune.Bani }
	scrie(sesiune.Cheie, date, true)
end

local function salveazaTot(elibereaza: boolean)
	for player, sesiune in sesiuni do
		if elibereaza then
			sesiuni[player] = nil
		end
		local date = { Bani = sesiune.Bani }
		task.spawn(scrie, sesiune.Cheie, date, elibereaza)
	end
end

-- ===== Funcții publice (folosite de alte scripturi de pe server) =====

-- true dacă banii jucătorului s-au încărcat și poate face tranzacții.
function DateJucator.EsteIncarcat(player: Player): boolean
	return sesiuni[player] ~= nil
end

function DateJucator.GetBani(player: Player): number?
	local sesiune = sesiuni[player]
	return sesiune and sesiune.Bani
end

-- Scade `suma` dacă jucătorul are destui bani. Întoarce true dacă a reușit.
function DateJucator.Cheltuie(player: Player, suma: number): boolean
	local sesiune = sesiuni[player]
	if not sesiune or suma < 0 or suma ~= math.floor(suma) or sesiune.Bani < suma then
		return false
	end
	sesiune.Bani -= suma
	sesiune.ValoareBani.Value = sesiune.Bani
	return true
end

-- Adaugă `suma` la banii jucătorului. Întoarce true dacă a reușit.
function DateJucator.Adauga(player: Player, suma: number): boolean
	local sesiune = sesiuni[player]
	if not sesiune or suma < 0 or suma ~= math.floor(suma) then
		return false
	end
	sesiune.Bani += suma
	sesiune.ValoareBani.Value = sesiune.Bani
	return true
end

-- Completează banii până la BaniMinim, ca un jucător fără mașină să poată juca mai departe.
-- Întoarce true dacă a primit ajutor.
function DateJucator.AsiguraMinim(player: Player): boolean
	local sesiune = sesiuni[player]
	if not sesiune or sesiune.Bani >= ConfigMasini.BaniMinim then
		return false
	end
	return DateJucator.Adauga(player, ConfigMasini.BaniMinim - sesiune.Bani)
end

-- Pornește sistemul. Se apelează o singură dată, din scriptul Junkyard.
local pornit = false
function DateJucator.Porneste()
	if pornit then
		return
	end
	pornit = true

	Players.PlayerAdded:Connect(laIntrare)
	Players.PlayerRemoving:Connect(laIesire)
	-- Jucătorii intrați înainte să pornim (se întâmplă mai ales în Studio).
	for _, player in Players:GetPlayers() do
		task.spawn(laIntrare, player)
	end

	-- Salvare periodică: reîmprospătează și lock-ul.
	task.spawn(function()
		while true do
			task.wait(INTERVAL_SALVARE)
			salveazaTot(false)
		end
	end)

	-- La oprirea serverului salvăm pe toți și așteptăm să termine (maxim 30 s în total).
	game:BindToClose(function()
		salveazaTot(true)
		task.wait() -- lăsăm salvările pornite cu task.spawn să înceapă
		while salvariInCurs > 0 do
			task.wait()
		end
	end)
end

return DateJucator
