-- Previzualizare (ModuleScript) – pus în ServerStorage → UnelteHarti
-- Pentru lucrul la hărți în Studio. Scrii în bara de comenzi (View → Command Bar):
--
--   require(game.ServerStorage.UnelteHarti.Previzualizare).Arata("Harta1")
--       copiază harta în Workspace, ca să o vezi și să o modifici
--   require(game.ServerStorage.UnelteHarti.Previzualizare).PuneInapoi()
--       salvează ce ai modificat în ServerStorage și golește Workspace
--   require(game.ServerStorage.UnelteHarti.Previzualizare).Renunta()
--       golește Workspace FĂRĂ să salveze modificările
--
-- În previzualizare, punctele invizibile (locuri de mașini, magazin, grămezi) se văd colorat.
-- Harta apare în primul loc de junkyard (la nord-vest de oraș), unde o pune și jocul.

local ChangeHistoryService = game:GetService("ChangeHistoryService")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local ManagerHarti = require(game:GetService("ServerScriptService").ManagerHarti)

local NUME_FOLDER = "PrevizualizareHarta"
local LOC = ManagerHarti.LocPrevizualizare

local Previzualizare = {}

-- „Harta1” sau numele întreg, „Harta1_Clasic”.
local function gasesteHarta(nume: string): Instance?
	for _, harta in ServerStorage.Harti:GetChildren() do
		if harta.Name == nume or string.sub(harta.Name, 1, #nume + 1) == nume .. "_" then
			return harta
		end
	end
	return nil
end

local function arataPunctele(harta: Instance, transparenta: number)
	for _, obiect in harta:GetDescendants() do
		if obiect:IsA("BasePart") and obiect:GetAttribute("Punct") then
			obiect.Transparency = transparenta
		end
	end
end

-- Face o modificare care se poate anula cu Ctrl+Z.
local function cuAnulare(nume: string, modifica: () -> ())
	local inregistrare = ChangeHistoryService:TryBeginRecording(nume)
	local ok, eroare = pcall(modifica)
	if inregistrare then
		ChangeHistoryService:FinishRecording(inregistrare, Enum.FinishRecordingOperation.Commit)
	end
	if not ok then
		error(eroare, 0)
	end
end

local function inEditor(): boolean
	if RunService:IsRunning() then
		warn("[Previzualizare] Oprește întâi jocul (Stop), apoi rulează din nou comanda.")
		return false
	end
	return true
end

function Previzualizare.Arata(nume: string)
	if not inEditor() then
		return
	end
	if workspace:FindFirstChild(NUME_FOLDER) then
		warn("[Previzualizare] Ai deja o hartă în Workspace. Rulează PuneInapoi() sau Renunta() înainte.")
		return
	end
	local sablon = gasesteHarta(nume)
	if not sablon then
		warn("[Previzualizare] Nu există harta „" .. nume .. "” în ServerStorage → Harti.")
		return
	end
	cuAnulare("Arată harta", function()
		local folder = Instance.new("Folder")
		folder.Name = NUME_FOLDER
		local copie = sablon:Clone()
		arataPunctele(copie, 0.6)
		copie:PivotTo(copie:GetPivot() + LOC)
		copie.Parent = folder
		folder.Parent = workspace
		ManagerHarti.PuneTerenul(copie, LOC)
	end)
	workspace.CurrentCamera.CFrame = CFrame.lookAt(LOC + Vector3.new(0, 130, 190), LOC + Vector3.new(0, 0, 20))
	print("[Previzualizare] " .. sablon.Name .. " e în Workspace. Când termini: PuneInapoi() sau Renunta().")
end

function Previzualizare.PuneInapoi()
	local folder = workspace:FindFirstChild(NUME_FOLDER)
	local harta = folder and folder:FindFirstChildWhichIsA("Model")
	if not inEditor() then
		return
	end
	if not folder or not harta then
		warn("[Previzualizare] Nu e nicio hartă în Workspace.")
		return
	end
	cuAnulare("Pune harta înapoi", function()
		arataPunctele(harta, 1)
		ManagerHarti.CopiazaTerenul(harta, LOC) -- și terenul poate fi modificat
		ManagerHarti.StergeTerenul(LOC)
		harta:PivotTo(harta:GetPivot() - LOC) -- în ServerStorage hărțile stau la origine
		local veche = ServerStorage.Harti:FindFirstChild(harta.Name)
		if veche then
			veche.Parent = nil -- nu Destroy, ca să meargă Ctrl+Z
		end
		harta.Parent = ServerStorage.Harti
		folder.Parent = nil
	end)
	-- Aceeași verificare pe care o face jocul înainte să folosească harta.
	local bun, motiv = ManagerHarti.Verifica(harta)
	if bun then
		print("[Previzualizare] " .. harta.Name .. " e salvată în ServerStorage. Nu uita File → Save to Roblox.")
	else
		warn("[Previzualizare] " .. harta.Name .. " e pusă înapoi, dar jocul NU o va folosi: " .. motiv .. ".")
	end
end

function Previzualizare.Renunta()
	local folder = workspace:FindFirstChild(NUME_FOLDER)
	if not inEditor() or not folder then
		return
	end
	cuAnulare("Renunță la previzualizare", function()
		folder.Parent = nil
		ManagerHarti.StergeTerenul(LOC)
	end)
	print("[Previzualizare] Harta din Workspace a fost scoasă. Versiunea din ServerStorage e neschimbată.")
end

return Previzualizare
