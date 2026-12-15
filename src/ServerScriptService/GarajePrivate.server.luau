-- GarajePrivate (Script) – pus în ServerScriptService
-- Fiecare jucător are garajul lui: o copie a șablonului ServerStorage → Sabloane → GarajInterior,
-- pusă departe de lume, în jurul (-8000, 0, 0), la 2500 de studs una de alta. La distanța asta
-- streaming-ul nu trimite unui jucător garajul altuia, deci fiecare îl vede doar pe al lui.
--
-- Atingi IntrareGaraj (ușa principală a fațadei din oraș) → ajungi în garajul tău.
-- Atingi IesireGaraj (ușa dinăuntru) → ajungi înapoi în curte, la IesireOras.
-- Garajul se face la prima intrare și se șterge când jucătorul iese din joc.

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local SABLON = ServerStorage:WaitForChild("Sabloane"):WaitForChild("GarajInterior")
local ORIGINE = Vector3.new(-8000, 0, 0)
local DISTANTA = 2500
local PAUZA = 1.5 -- secunde între două mutări ale aceluiași jucător
local INALTIME = Vector3.new(0, 3, 0) -- de la marcaj (podea) la mijlocul personajului

local folder = Instance.new("Folder")
folder.Name = "GarajePrivate"
folder.Parent = workspace

local garaje: { [Player]: Model } = {}
local sloturi: { [number]: Player } = {}
local ultimaMutare: { [Player]: number } = {}

local function jucatorDin(atins: BasePart): Player?
	local personaj = atins.Parent
	local umanoid = personaj and personaj:FindFirstChildOfClass("Humanoid")
	if not umanoid or umanoid.Health <= 0 then
		return nil
	end
	return Players:GetPlayerFromCharacter(personaj)
end

-- Mută personajul la un marcaj. Întoarce false dacă jucătorul a fost mutat de prea curând.
local function muta(jucator: Player, marcaj: BasePart): boolean
	local acum = os.clock()
	if ultimaMutare[jucator] and acum - ultimaMutare[jucator] < PAUZA then
		return false
	end
	ultimaMutare[jucator] = acum -- înainte de așteptare, ca o a doua atingere să nu mai treacă
	local tinta = marcaj.CFrame + INALTIME
	-- Cu streaming, clientul trebuie să aibă locul încărcat înainte să ajungă acolo.
	pcall(function()
		jucator:RequestStreamAroundAsync(tinta.Position, 5)
	end)
	local personaj = jucator.Character
	if personaj and personaj.Parent and personaj:FindFirstChild("HumanoidRootPart") then
		personaj:PivotTo(tinta)
		-- Clientul ascunde numărătoarea resetului cât timp ești în garaj.
		jucator:SetAttribute("InGaraj", marcaj.Name == "SpawnGaraj")
		return true
	end
	return false
end

local function iesireOras(): BasePart?
	local oras = workspace:FindFirstChild("Oras")
	local garaj = oras and oras:FindFirstChild("Garaj")
	return garaj and garaj:FindFirstChild("IesireOras") :: BasePart?
end

local function garajul(jucator: Player): Model
	local existent = garaje[jucator]
	if existent and existent.Parent then
		return existent
	end
	local slot = 1
	while sloturi[slot] do
		slot += 1
	end
	sloturi[slot] = jucator

	local garaj = SABLON:Clone()
	garaj.Name = "Garaj_" .. jucator.UserId
	garaj:SetAttribute("Proprietar", jucator.UserId)
	garaj:SetAttribute("Slot", slot)
	garaj:PivotTo(CFrame.new(ORIGINE + Vector3.new(0, 0, (slot - 1) * DISTANTA)))
	local iesire = garaj:FindFirstChild("IesireGaraj", true) :: BasePart
	iesire.Touched:Connect(function(atins: BasePart)
		local cine = jucatorDin(atins)
		local tinta = iesireOras()
		if cine and tinta then
			muta(cine, tinta)
		end
	end)
	garaj.Parent = folder
	garaje[jucator] = garaj
	return garaj
end

local function legaIntrarea(intrare: BasePart)
	intrare.Touched:Connect(function(atins: BasePart)
		local jucator = jucatorDin(atins)
		if not jucator then
			return
		end
		local garaj = garajul(jucator)
		muta(jucator, garaj:FindFirstChild("SpawnGaraj", true) :: BasePart)
	end)
end

local oras = workspace:WaitForChild("Oras")
local intrare = oras:WaitForChild("Garaj"):WaitForChild("IntrareGaraj") :: BasePart
legaIntrarea(intrare)

-- Dacă personajul reapare (resetat sau mort), nu mai e în garaj.
local function laJucator(jucator: Player)
	jucator.CharacterAdded:Connect(function()
		jucator:SetAttribute("InGaraj", false)
	end)
end
Players.PlayerAdded:Connect(laJucator)
for _, jucator in Players:GetPlayers() do
	laJucator(jucator)
end

Players.PlayerRemoving:Connect(function(jucator: Player)
	local garaj = garaje[jucator]
	if garaj then
		sloturi[garaj:GetAttribute("Slot") :: number] = nil
		garaj:Destroy()
	end
	garaje[jucator] = nil
	ultimaMutare[jucator] = nil
end)
