-- MeniuClient (LocalScript) – pus în StarterGui → MeniuMasina (ScreenGui, ResetOnSpawn = false)
-- Construiește meniul mașinii și avertizările din cod și le afișează când serverul spune.
-- Clientul NU calculează nimic: doar afișează ce trimite serverul și trimite cereri.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigMasini = require(ReplicatedStorage:WaitForChild("ConfigMasini"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local DeschideMeniu = remotes:WaitForChild("DeschideMeniu") :: RemoteEvent
local CerereCumparare = remotes:WaitForChild("CerereCumparare") :: RemoteEvent
local CerereReparare = remotes:WaitForChild("CerereReparare") :: RemoteEvent
local CerereVanzare = remotes:WaitForChild("CerereVanzare") :: RemoteEvent
local ActualizareMasina = remotes:WaitForChild("ActualizareMasina") :: RemoteEvent

local jucator = Players.LocalPlayer
local ecran = script.Parent :: ScreenGui

local ALB = Color3.new(1, 1, 1)
local GRI = Color3.fromRGB(220, 220, 220)

-- Creează un Instance, îi setează proprietățile și îl pune în părinte la final.
local function creeaza(clasa: string, proprietati: { [string]: any }, parinte: Instance?): any
	local obiect = Instance.new(clasa)
	for nume, valoare in proprietati do
		(obiect :: any)[nume] = valoare
	end
	obiect.Parent = parinte
	return obiect
end

local function rotunjeste(obiect: Instance, raza: number)
	creeaza("UICorner", { CornerRadius = UDim.new(0, raza) }, obiect)
end

-- Un TextLabel simplu, aliniat la stânga.
local function creeazaText(nume: string, pozitie: UDim2, marime: UDim2, textSize: number, culoare: Color3, parinte: Instance): TextLabel
	return creeaza("TextLabel", {
		Name = nume,
		Position = pozitie,
		Size = marime,
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = textSize,
		TextColor3 = culoare,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
		Text = "",
	}, parinte)
end

-- ===== Fereastra =====
local fereastra = creeaza("Frame", {
	Name = "Fereastra",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(350, 346),
	BackgroundColor3 = Color3.fromRGB(35, 35, 40),
	Visible = false,
}, ecran)
rotunjeste(fereastra, 10)
creeaza("UIPadding", {
	PaddingTop = UDim.new(0, 12),
	PaddingBottom = UDim.new(0, 12),
	PaddingLeft = UDim.new(0, 12),
	PaddingRight = UDim.new(0, 12),
}, fereastra)

local titlu = creeazaText("Titlu", UDim2.fromOffset(0, 0), UDim2.new(1, -36, 0, 24), 20, ALB, fereastra)
titlu.Font = Enum.Font.GothamBold
local etichetaRaritate = creeazaText("Raritate", UDim2.fromOffset(0, 24), UDim2.new(1, -36, 0, 18), 14, GRI, fereastra)

local butonInchide = creeaza("TextButton", {
	Name = "Inchide",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.fromScale(1, 0),
	Size = UDim2.fromOffset(28, 28),
	BackgroundColor3 = Color3.fromRGB(170, 60, 60),
	Font = Enum.Font.GothamBold,
	TextSize = 16,
	TextColor3 = ALB,
	Text = "X",
}, fereastra)
rotunjeste(butonInchide, 6)

local lista = creeaza("Frame", {
	Name = "Lista",
	Position = UDim2.fromOffset(0, 50),
	Size = UDim2.new(1, 0, 0, 132),
	BackgroundTransparency = 1,
}, fereastra)
creeaza("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, lista)

local etichetaPret = creeazaText("Pret", UDim2.fromOffset(0, 188), UDim2.new(1, 0, 0, 40), 15, GRI, fereastra)

-- Același buton cumpără sau vinde, după cine e proprietarul.
local butonActiune = creeaza("TextButton", {
	Name = "Actiune",
	Position = UDim2.fromOffset(0, 234),
	Size = UDim2.new(1, 0, 0, 36),
	BackgroundColor3 = Color3.fromRGB(60, 140, 80),
	Font = Enum.Font.GothamBold,
	TextSize = 16,
	TextColor3 = ALB,
	Text = "",
}, fereastra)
rotunjeste(butonActiune, 6)

local etichetaMesaj =
	creeazaText("Mesaj", UDim2.fromOffset(0, 276), UDim2.new(1, 0, 0, 46), 14, Color3.fromRGB(255, 210, 120), fereastra)
etichetaMesaj.TextXAlignment = Enum.TextXAlignment.Center

-- ===== Starea afișată =====
-- Ultima stare primită de la server pentru mașina din meniu (nil = mașina nu mai există).
local stareCurenta: any = nil
-- Butonul de jos e blocat scurt după ce își schimbă rolul, ca un dublu-click
-- pe „Cumpără” să nu vândă imediat mașina.
local actiuneBlocataPana = 0

local function culoarePentru(stare: number): Color3
	if stare >= 100 then
		return Color3.fromRGB(80, 190, 90) -- verde: perfectă
	elseif stare >= 50 then
		return Color3.fromRGB(230, 170, 50) -- portocaliu: uzată
	end
	return Color3.fromRGB(210, 60, 60) -- roșu: stricată
end

-- Un rând din meniu: nume, bară de stare, procent și costul reparației (buton dacă mașina e a mea).
local function creeazaRand(piesa, ordine: number, esteAMea: boolean)
	local rand = creeaza("Frame", {
		Name = piesa.Id,
		LayoutOrder = ordine,
		Size = UDim2.new(1, 0, 0, 40),
		BackgroundColor3 = Color3.fromRGB(50, 50, 58),
	}, lista)
	rotunjeste(rand, 6)

	creeazaText("Nume", UDim2.fromOffset(8, 0), UDim2.new(0, 70, 1, 0), 15, ALB, rand).Text = piesa.Nume

	local fundalBara = creeaza("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 80, 0.5, 0),
		Size = UDim2.fromOffset(80, 10),
		BackgroundColor3 = Color3.fromRGB(25, 25, 28),
	}, rand)
	rotunjeste(fundalBara, 5)
	local umplere = creeaza("Frame", {
		Size = UDim2.fromScale(math.clamp(piesa.Stare / 100, 0, 1), 1),
		BackgroundColor3 = culoarePentru(piesa.Stare),
	}, fundalBara)
	rotunjeste(umplere, 5)

	creeazaText("Stare", UDim2.fromOffset(168, 0), UDim2.new(0, 44, 1, 0), 14, GRI, rand).Text = piesa.Stare .. "%"

	if piesa.Stare >= 100 then
		return
	end
	if not esteAMea then
		local cost = creeazaText("Cost", UDim2.new(1, -116, 0, 0), UDim2.new(0, 108, 1, 0), 13, GRI, rand)
		cost.TextXAlignment = Enum.TextXAlignment.Right
		cost.Text = "Reparație: " .. piesa.CostReparare .. "$"
		return
	end

	local butonRepara = creeaza("TextButton", {
		Name = "Repara",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.fromOffset(106, 28),
		BackgroundColor3 = Color3.fromRGB(70, 110, 180),
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = ALB,
		Text = "Repară " .. piesa.CostReparare .. "$",
	}, rand)
	rotunjeste(butonRepara, 6)
	-- Conexiunea dispare când rândul e distrus la următoarea actualizare.
	butonRepara.Activated:Connect(function()
		if stareCurenta then
			CerereReparare:FireServer(stareCurenta.Id, piesa.Id)
		end
	end)
end

local function golesteLista()
	for _, copil in lista:GetChildren() do
		if copil:IsA("Frame") then
			copil:Destroy()
		end
	end
end

local function afiseaza(stare)
	if stareCurenta and stareCurenta.Id == stare.Id and stareCurenta.EsteAMea ~= stare.EsteAMea then
		actiuneBlocataPana = os.clock() + 1
	end
	stareCurenta = stare

	titlu.Text = stare.Nume
	etichetaRaritate.Text = stare.Raritate
	etichetaRaritate.TextColor3 = stare.CuloareRaritate
	golesteLista()
	for i, piesa in stare.Piese do
		creeazaRand(piesa, i, stare.EsteAMea)
	end

	butonActiune.Visible = stare.EsteAMea or stare.Proprietar == nil
	if stare.EsteAMea then
		etichetaPret.Text = string.format("Mașina ta\nReparată complet se vinde cu %d$", stare.PretReparata)
		butonActiune.Text = "Vinde cu " .. stare.PretVanzare .. "$"
		butonActiune.BackgroundColor3 = Color3.fromRGB(190, 120, 40)
	elseif stare.Proprietar then
		etichetaPret.Text = "Mașina lui " .. stare.Proprietar
	else
		etichetaPret.Text = string.format(
			"Preț de cumpărare: %d$\nReparată complet se vinde cu %d$",
			stare.PretCumparare,
			stare.PretReparata
		)
		butonActiune.Text = "Cumpără cu " .. stare.PretCumparare .. "$"
		butonActiune.BackgroundColor3 = Color3.fromRGB(60, 140, 80)
	end
end

-- Mașina din meniu a dispărut (vândută sau schimbată): rămâne doar mesajul.
local function afiseazaDisparuta(mesaj: string?)
	stareCurenta = nil
	golesteLista()
	etichetaPret.Text = ""
	butonActiune.Visible = false
	etichetaMesaj.Text = mesaj or "Mașina nu mai e aici."
end

-- ===== Evenimente =====

DeschideMeniu.OnClientEvent:Connect(function(stare)
	afiseaza(stare)
	etichetaMesaj.Text = ""
	fereastra.Visible = true
end)

ActualizareMasina.OnClientEvent:Connect(function(idMasina: number, stare, mesaj: string?)
	-- Ignorăm actualizările pentru alte mașini decât cea din meniu.
	if not fereastra.Visible or not stareCurenta or stareCurenta.Id ~= idMasina then
		return
	end
	if not stare then
		afiseazaDisparuta(mesaj)
		return
	end
	afiseaza(stare)
	if mesaj then
		etichetaMesaj.Text = mesaj
	end
end)

butonActiune.Activated:Connect(function()
	if not stareCurenta or os.clock() < actiuneBlocataPana then
		return
	end
	if stareCurenta.EsteAMea then
		CerereVanzare:FireServer(stareCurenta.Id)
	else
		CerereCumparare:FireServer(stareCurenta.Id)
	end
end)

butonInchide.Activated:Connect(function()
	fereastra.Visible = false
end)

-- Harta s-a schimbat: mașina din meniu a dispărut sau e în altă parte.
workspace:GetAttributeChangedSignal("NrHarta"):Connect(function()
	fereastra.Visible = false
end)

-- ===== Mesajele de sus =====
-- Stau unul sub altul, ca să nu se acopere.
local mesajeSus = creeaza("Frame", {
	Name = "MesajeSus",
	Position = UDim2.fromOffset(0, 4),
	Size = UDim2.new(1, 0, 0, 120),
	BackgroundTransparency = 1,
}, ecran)
creeaza("UIListLayout", {
	Padding = UDim.new(0, 4),
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	SortOrder = Enum.SortOrder.LayoutOrder,
}, mesajeSus)

-- Numărătoarea inversă până se schimbă harta. Serverul spune doar ora resetului.
local mesajReset = creeaza("TextLabel", {
	Name = "MesajReset",
	LayoutOrder = 1,
	Size = UDim2.fromOffset(300, 32),
	BackgroundColor3 = Color3.fromRGB(35, 35, 40),
	BackgroundTransparency = 0.2,
	Font = Enum.Font.GothamBold,
	TextSize = 16,
	TextColor3 = Color3.fromRGB(255, 210, 120),
	Visible = false,
}, mesajeSus)
rotunjeste(mesajReset, 8)

task.spawn(function()
	while true do
		local resetLa = workspace:GetAttribute("ResetLa")
		local ramase = if resetLa then math.ceil(resetLa - workspace:GetServerTimeNow()) else 0
		-- În garaj resetul nu te privește: mesajul apare doar afară (atributul îl pune GarajePrivate).
		mesajReset.Visible = ramase > 0 and ramase <= ConfigMasini.TimpAvertizare and not jucator:GetAttribute("InGaraj")
		mesajReset.Text = "Junkyard-ul se schimbă în " .. ramase .. "s"
		task.wait(0.2)
	end
end)

-- ===== Semnul „Mașina ta” =====
-- Se vede de oriunde, doar pentru proprietar. Serverul trimite poziția mașinii.
local punctMasina = creeaza("Attachment", { Name = "PunctMasinaMea" }, workspace.Terrain)
local semnMasina = creeaza("BillboardGui", {
	Name = "SemnMasinaMea",
	Adornee = punctMasina,
	AlwaysOnTop = true,
	Enabled = false,
	ResetOnSpawn = false,
	Size = UDim2.fromOffset(120, 44),
}, jucator:WaitForChild("PlayerGui"))
creeaza("TextLabel", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 16,
	TextColor3 = Color3.fromRGB(255, 200, 120),
	TextStrokeTransparency = 0.2,
	Text = "Mașina ta\n▼",
}, semnMasina)

local function actualizeazaSemnul()
	local pozitie = jucator:GetAttribute("PozitieMasina")
	semnMasina.Enabled = pozitie ~= nil
	if pozitie then
		punctMasina.WorldPosition = pozitie + Vector3.new(0, 11, 0) -- deasupra etichetei mașinii
	end
end
jucator:GetAttributeChangedSignal("PozitieMasina"):Connect(actualizeazaSemnul)
actualizeazaSemnul()

-- ===== Avertizarea pentru mașina nevândută =====
-- Roblox nu ne lasă să oprim ieșirea din joc, deci avertizăm din timp: un mesaj mic
-- cât timp ai o mașină și unul mare când se deschide meniul Esc.
local avertizare = creeaza("TextLabel", {
	Name = "Avertizare",
	LayoutOrder = 2,
	Font = Enum.Font.GothamBold,
	TextColor3 = ALB,
	TextWrapped = true,
	Visible = false,
}, mesajeSus)
rotunjeste(avertizare, 8)

local meniuEscDeschis = false

local function actualizeazaAvertizarea()
	local masinaMea = jucator:GetAttribute("MasinaMea")
	avertizare.Visible = masinaMea ~= nil
	if not masinaMea then
		return
	end
	if meniuEscDeschis then
		avertizare.Text = "ATENȚIE! Dacă ieși acum, pierzi mașina: " .. masinaMea .. ". Vinde-o întâi!"
		avertizare.TextSize = 24
		avertizare.Size = UDim2.new(0.9, 0, 0, 64)
		avertizare.BackgroundColor3 = Color3.fromRGB(200, 30, 30)
		avertizare.BackgroundTransparency = 0
	else
		avertizare.Text = "Ai o mașină nevândută: " .. masinaMea .. "\nDacă ieși, o pierzi."
		avertizare.TextSize = 14
		avertizare.Size = UDim2.new(0, 300, 0, 40)
		avertizare.BackgroundColor3 = Color3.fromRGB(150, 60, 30)
		avertizare.BackgroundTransparency = 0.2
	end
end

jucator:GetAttributeChangedSignal("MasinaMea"):Connect(actualizeazaAvertizarea)
GuiService.MenuOpened:Connect(function()
	meniuEscDeschis = true
	actualizeazaAvertizarea()
end)
GuiService.MenuClosed:Connect(function()
	meniuEscDeschis = false
	actualizeazaAvertizarea()
end)
actualizeazaAvertizarea()
