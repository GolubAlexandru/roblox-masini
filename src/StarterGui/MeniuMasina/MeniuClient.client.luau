-- MeniuClient (LocalScript) – pus în StarterGui → MeniuMasina (ScreenGui, ResetOnSpawn = false)
-- Construiește meniul mașinii din cod și îl afișează când serverul spune.
-- Clientul NU calculează nimic: doar afișează ce trimite serverul și trimite cereri.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local DeschideMeniu = remotes:WaitForChild("DeschideMeniu") :: RemoteEvent
local CerereReparare = remotes:WaitForChild("CerereReparare") :: RemoteEvent
local CerereVanzare = remotes:WaitForChild("CerereVanzare") :: RemoteEvent
local ActualizareMasina = remotes:WaitForChild("ActualizareMasina") :: RemoteEvent

local ecran = script.Parent :: ScreenGui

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

-- ===== Fereastra =====
local fereastra = creeaza("Frame", {
	Name = "Fereastra",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(340, 290),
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

local titlu = creeaza("TextLabel", {
	Size = UDim2.new(1, -36, 0, 28),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 20,
	TextColor3 = Color3.new(1, 1, 1),
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "",
}, fereastra)

local butonInchide = creeaza("TextButton", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.fromScale(1, 0),
	Size = UDim2.fromOffset(28, 28),
	BackgroundColor3 = Color3.fromRGB(170, 60, 60),
	Font = Enum.Font.GothamBold,
	TextSize = 16,
	TextColor3 = Color3.new(1, 1, 1),
	Text = "X",
}, fereastra)
rotunjeste(butonInchide, 6)

local lista = creeaza("Frame", {
	Position = UDim2.fromOffset(0, 40),
	Size = UDim2.new(1, 0, 0, 132),
	BackgroundTransparency = 1,
}, fereastra)
creeaza("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, lista)

local etichetaPret = creeaza("TextLabel", {
	Position = UDim2.fromOffset(0, 178),
	Size = UDim2.new(1, 0, 0, 22),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	TextSize = 16,
	TextColor3 = Color3.fromRGB(220, 220, 220),
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "",
}, fereastra)

local butonVinde = creeaza("TextButton", {
	Position = UDim2.fromOffset(0, 204),
	Size = UDim2.new(1, 0, 0, 34),
	BackgroundColor3 = Color3.fromRGB(60, 140, 80),
	Font = Enum.Font.GothamBold,
	TextSize = 16,
	TextColor3 = Color3.new(1, 1, 1),
	Text = "Vinde mașina",
}, fereastra)
rotunjeste(butonVinde, 6)

local etichetaMesaj = creeaza("TextLabel", {
	Position = UDim2.fromOffset(0, 244),
	Size = UDim2.new(1, 0, 0, 22),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	TextSize = 14,
	TextColor3 = Color3.fromRGB(255, 210, 120),
	TextWrapped = true,
	Text = "",
}, fereastra)

-- ===== Starea afișată =====
-- Ultima stare primită de la server (doar pentru afișare și pentru id-ul mașinii).
local stareCurenta = nil

local function culoarePentru(stare: number): Color3
	if stare >= 100 then
		return Color3.fromRGB(80, 190, 90) -- verde: perfectă
	elseif stare >= 50 then
		return Color3.fromRGB(230, 170, 50) -- portocaliu: uzată
	end
	return Color3.fromRGB(210, 60, 60) -- roșu: stricată
end

-- Un rând din meniu: nume, bară de stare, procent, buton „Repară”.
local function creeazaRand(piesa, ordine: number)
	local rand = creeaza("Frame", {
		Name = piesa.Id,
		LayoutOrder = ordine,
		Size = UDim2.new(1, 0, 0, 40),
		BackgroundColor3 = Color3.fromRGB(50, 50, 58),
	}, lista)
	rotunjeste(rand, 6)

	creeaza("TextLabel", {
		Position = UDim2.fromOffset(8, 0),
		Size = UDim2.new(0, 70, 1, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 15,
		TextColor3 = Color3.new(1, 1, 1),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = piesa.Nume,
	}, rand)

	local fundalBara = creeaza("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 80, 0.5, 0),
		Size = UDim2.fromOffset(90, 10),
		BackgroundColor3 = Color3.fromRGB(25, 25, 28),
	}, rand)
	rotunjeste(fundalBara, 5)
	local umplere = creeaza("Frame", {
		Size = UDim2.fromScale(math.clamp(piesa.Stare / 100, 0, 1), 1),
		BackgroundColor3 = culoarePentru(piesa.Stare),
	}, fundalBara)
	rotunjeste(umplere, 5)

	creeaza("TextLabel", {
		Position = UDim2.fromOffset(174, 0),
		Size = UDim2.new(0, 40, 1, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		TextSize = 14,
		TextColor3 = Color3.fromRGB(220, 220, 220),
		Text = piesa.Stare .. "%",
	}, rand)

	-- Butonul apare la orice piesă sub 100%. Serverul verifică oricum totul.
	if piesa.Stare < 100 then
		local butonRepara = creeaza("TextButton", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -6, 0.5, 0),
			Size = UDim2.fromOffset(94, 28),
			BackgroundColor3 = Color3.fromRGB(70, 110, 180),
			Font = Enum.Font.GothamBold,
			TextSize = 13,
			TextColor3 = Color3.new(1, 1, 1),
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
end

local function afiseaza(stare)
	stareCurenta = stare
	titlu.Text = stare.Nume
	for _, copil in lista:GetChildren() do
		if copil:IsA("Frame") then
			copil:Destroy()
		end
	end
	for i, piesa in stare.Piese do
		creeazaRand(piesa, i)
	end
	etichetaPret.Text = "Preț de vânzare: " .. stare.PretVanzare .. "$"
end

-- ===== Evenimente =====

DeschideMeniu.OnClientEvent:Connect(function(stare)
	afiseaza(stare)
	etichetaMesaj.Text = ""
	fereastra.Visible = true
end)

ActualizareMasina.OnClientEvent:Connect(function(stare, mesaj: string?)
	if not fereastra.Visible then
		stareCurenta = stare
		return -- meniul e închis: doar ținem minte starea
	end
	afiseaza(stare)
	if mesaj then
		etichetaMesaj.Text = mesaj
	end
end)

butonVinde.Activated:Connect(function()
	if stareCurenta then
		CerereVanzare:FireServer(stareCurenta.Id)
	end
end)

butonInchide.Activated:Connect(function()
	fereastra.Visible = false
end)
