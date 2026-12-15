-- Garaj (ModuleScript) – pus în ServerStorage → UnelteHarti
-- Garajul jucătorilor. Pasul 2: fațada din oraș, un service auto vechi și mare: hală lungă cu 3
-- uși rulante și acoperiș de tablă, lângă ea un birou mic cu geam, firmă „GARAJ” decolorată și
-- un neon stricat „SERVICE AUTO”. Curtea de beton merge până la bordură (trotuarul e tăiat în
-- dreptul ei); pe ea: pete de ulei, butoaie, cauciucuri, un cric, rampe și o mașină veche parcată.
-- În fața ușii principale e marcajul invizibil IntrareGaraj (îl atinge jucătorul ca să intre).
-- Interiorul vine în pasul 3.
--
-- Fațada o construiește Oras.Construieste(), ca să nu se piardă când refaci orașul.

local ServerStorage = game:GetService("ServerStorage")

local M = Enum.Material

local Garaj = {}

-- Lotul păstrat de Oras (x1, z1, x2, z2); fațada stă cu fața spre strada x = 120.
-- Clădirile ocupă z de la -100 la -46 (între trotuarul de nord și blocul vecin).
Garaj.Lot = table.freeze({ 64, -102, 102, -44 })

local SOL = 2.35 -- baza clădirilor din cvartal (curtea e puțin mai sus decât drumul)
local TROTUAR = 2.7 -- fața trotuarului
local MARGINE_TROTUAR = 100 -- unde începe trotuarul dinspre lot (x)
local BORDURA = 106 -- unde se termină trotuarul spre stradă (x)
local SCARA_HALA = Vector3.new(1.12, 1.1, 0.78) -- hala generată, mai lungă și mai puțin adâncă
local SCARA_BIROU = Vector3.new(0.92, 0.95, 0.9)
local PRAF = Color3.fromRGB(214, 204, 188) -- tot ce e în curte, puțin prăfuit

-- Ușile halei, din model: mijlocul (fracție din lățime, spre +X local) și lățimea.
-- Prima e ușa principală (cea mai lată); a treia e lângă locul mașinii parcate.
local USI = {
	{ Mijloc = 0.268, Latime = 0.346 },
	{ Mijloc = -0.058, Latime = 0.19 },
	{ Mijloc = -0.349, Latime = 0.29 },
}
local INALTIME_USA = 0.44 -- din înălțimea halei
local ACOPERIS = 0.69 -- marginea din față a acoperișului, din înălțimea halei

local function part(parinte: Instance, nume: string, marime: Vector3, cf: CFrame, culoare: Color3, material: Enum.Material, mic: boolean?): Part
	local p = Instance.new("Part")
	p.Name = nume
	p.Size = marime
	p.CFrame = cf
	p.Color = culoare
	p.Material = material
	p.Anchored = true
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if mic then -- decor: fără coliziune și fără umbră
		p.CanCollide = false
		p.CanQuery = false
		p.CastShadow = false
	end
	p.Parent = parinte
	return p
end

-- Copie a unui model din ServerStorage.PieseHarti. cf = mijlocul bazei, fața = -Z.
local function piesa(parinte: Instance, nume: string, cf: CFrame, scara: Vector3?, nuanta: Color3?): MeshPart
	local p = ServerStorage.PieseHarti[nume]:Clone() :: MeshPart
	if scara then
		p.Size *= scara
	end
	p.CFrame = cf * CFrame.new(0, p.Size.Y / 2, 0)
	local suprafata = p:FindFirstChildOfClass("SurfaceAppearance")
	if suprafata then
		suprafata.Color = nuanta or PRAF
	end
	p.Parent = parinte
	return p
end

local function textPe(placa: BasePart, text: string, culoare: Color3, transparenta: number, luminos: boolean)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20 -- TextScaled merge până la 100 px: așa literele pot avea 5 studs
	gui.LightInfluence = if luminos then 0 else 1
	gui.Brightness = if luminos then 2.5 else 1
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.Bangers
	l.TextScaled = true
	l.RichText = true
	l.TextColor3 = culoare
	l.TextTransparency = transparenta
	l.Text = text
	l.Parent = gui
	gui.Parent = placa
end

-- Firma de pe acoperiș: panou de tablă ruginit pe doi stâlpi, cu „GARAJ” cu vopsea ștearsă, și
-- dedesubt un neon „SERVICE AUTO” cu câteva litere arse.
local function firma(parinte: Instance, cf: CFrame)
	local panou = part(parinte, "Panou", Vector3.new(22, 5, 0.4), cf * CFrame.new(0, 5.6, 0), Color3.fromRGB(104, 92, 80), M.CorrodedMetal)
	for _, x in { -8, 8 } do
		part(parinte, "Stalp", Vector3.new(0.5, 3.6, 0.5), cf * CFrame.new(x, 1.8, 0.4), Color3.fromRGB(86, 74, 64), M.CorrodedMetal, true)
	end
	local text = part(parinte, "Text", Vector3.new(19, 4, 0.05), panou.CFrame * CFrame.new(0, 0, -0.23), Color3.new(1, 1, 1), M.SmoothPlastic, true)
	text.Transparency = 1
	textPe(text, "GARAJ", Color3.fromRGB(206, 192, 164), 0.3, false)
	-- Neonul atârnă de panou: trei bare de metal coboară din marginea de jos a panoului și țin
	-- două șine pe care sunt prinse literele.
	local metal = Color3.fromRGB(70, 62, 56)
	for _, x in { -7.5, 0, 7.5 } do
		part(parinte, "SuportNeon", Vector3.new(0.2, 3.1, 0.2), cf * CFrame.new(x, 1.55, -0.45), metal, M.CorrodedMetal, true)
	end
	for _, y in { 0.55, 2.85 } do
		part(parinte, "SinaNeon", Vector3.new(17, 0.18, 0.18), cf * CFrame.new(0, y, -0.45), metal, M.CorrodedMetal, true)
	end
	-- Tubul de neon, pe o bară subțire în fața șinelor.
	local bara = part(parinte, "Neon", Vector3.new(18, 2.6, 0.05), cf * CFrame.new(0, 1.7, -0.6), Color3.new(1, 1, 1), M.SmoothPlastic, true)
	bara.Transparency = 1
	local aprins, ars = "#ff7a5a", "#4a3e38"
	local litere = { "S", "E", "R", "V", "I", "C", "E", " ", "A", "U", "T", "O" }
	local stinse = { [4] = true, [10] = true } -- „V” și „U” s-au ars
	local bucati = {}
	for i, c in litere do
		table.insert(bucati, string.format('<font color="%s">%s</font>', if stinse[i] then ars else aprins, c))
	end
	textPe(bara, table.concat(bucati), Color3.new(1, 1, 1), 0.05, true)
end

-- Taie trotuarul (și decorul de pe el) în dreptul curții, ca betonul să ajungă până la bordură.
local function taieTrotuarul(parinte: Instance, z1: number, z2: number)
	local trotuare = parinte:FindFirstChild("Trotuare")
	if trotuare then
		for _, p in trotuare:GetChildren() do
			if not p:IsA("BasePart") then
				continue
			end
			local a, b = p.Position.X - p.Size.X / 2, p.Position.X + p.Size.X / 2
			local c, d = p.Position.Z - p.Size.Z / 2, p.Position.Z + p.Size.Z / 2
			if a >= MARGINE_TROTUAR - 0.5 and b <= BORDURA + 0.5 and c < z2 and d > z1 then
				-- Păstrez bucățile din afara curții.
				for _, bucata in { { c, z1 }, { z2, d } } do
					if bucata[2] - bucata[1] > 0.5 then
						local q = p:Clone()
						q.Size = Vector3.new(p.Size.X, p.Size.Y, bucata[2] - bucata[1])
						q.Position = Vector3.new(p.Position.X, p.Position.Y, (bucata[1] + bucata[2]) / 2)
						q.Parent = trotuare
					end
				end
				p:Destroy()
			end
		end
	end
	local decor = parinte:FindFirstChild("Decor")
	if decor then
		for _, d in decor:GetChildren() do
			local poz = if d:IsA("Model") then d:GetPivot().Position elseif d:IsA("BasePart") then d.Position else nil
			if poz and poz.X > MARGINE_TROTUAR - 1 and poz.X < BORDURA + 1 and poz.Z > z1 and poz.Z < z2 then
				d:Destroy()
			end
		end
	end
end

-- Construiește fațada în `parinte` (modelul orașului). Întoarce modelul Garaj.
function Garaj.Fatada(parinte: Instance): Model
	local model = Instance.new("Model")
	model.Name = "Garaj"
	local lot = Garaj.Lot
	local zSud, zNord = lot[4] - 2, lot[2] + 2 -- capetele curții (sud = spre blocul vecin)
	local zMijloc = (zSud + zNord) / 2

	-- Hala, lipită de capătul de sud; fața (-Z a modelului) spre +X, adică spre stradă.
	-- +X local = +Z în lume, deci fracțiile ușilor cresc spre sud.
	local marime = ServerStorage.PieseHarti.HalaService.Size * SCARA_HALA
	local fata = lot[1] + 0.5 + marime.Z
	local zHala = zSud - 0.5 - marime.X / 2
	local baza = Vector3.new(fata - marime.Z / 2, SOL, zHala)
	piesa(model, "HalaService", CFrame.lookAt(baza, baza + Vector3.xAxis), SCARA_HALA, Color3.fromRGB(226, 218, 204))

	-- Biroul, în capătul de nord, cu fața aliniată cu hala.
	local marimeBirou = ServerStorage.PieseHarti.Birou.Size * SCARA_BIROU
	local bazaBirou = Vector3.new(fata - marimeBirou.Z / 2, SOL, zNord + 0.3 + marimeBirou.X / 2)
	piesa(model, "Birou", CFrame.lookAt(bazaBirou, bazaBirou + Vector3.xAxis), SCARA_BIROU, Color3.fromRGB(222, 214, 200))

	-- Firma pe marginea acoperișului, deasupra ușii principale și a celei din mijloc.
	local zFirma = zHala + marime.X * (USI[1].Mijloc + USI[2].Mijloc) / 2
	local yFirma = SOL + marime.Y * ACOPERIS
	firma(model, CFrame.lookAt(Vector3.new(fata - 1.5, yFirma, zFirma), Vector3.new(fata + 10, yFirma, zFirma)))

	-- Curtea de beton, de la clădiri până la bordură, la nivelul trotuarului.
	taieTrotuarul(parinte, zNord, zSud)
	local adanc = BORDURA - fata
	local curte = part(model, "Curte", Vector3.new(adanc + 0.6, 1, zSud - zNord), CFrame.new(fata + adanc / 2 - 0.3, TROTUAR - 0.5, zMijloc), Color3.fromRGB(150, 144, 134), M.Concrete)
	curte.CastShadow = false

	-- Pete de ulei pe beton (discuri subțiri, închise la culoare).
	local rng = Random.new(77)
	for _ = 1, 11 do
		local r = rng:NextNumber(1.2, 3.2)
		local pata = part(model, "PataUlei", Vector3.new(0.04, r * 2, r * rng:NextNumber(1.2, 1.9)), CFrame.new(rng:NextNumber(fata + 2, BORDURA - 3), TROTUAR + 0.02, zMijloc + rng:NextNumber(-24, 24)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), math.pi / 2), Color3.fromRGB(28, 26, 24), M.SmoothPlastic, true)
		pata.Shape = Enum.PartType.Cylinder
		pata.Transparency = rng:NextNumber(0.35, 0.55)
	end

	-- Intrarea: la ușa principală, cât ușa de lată.
	local usa = USI[1]
	local zUsa = zHala + marime.X * usa.Mijloc
	local intrare = part(model, "IntrareGaraj", Vector3.new(3.5, marime.Y * INALTIME_USA, marime.X * usa.Latime), CFrame.new(fata + 1.75, TROTUAR + marime.Y * INALTIME_USA / 2, zUsa), Color3.fromRGB(80, 160, 255), M.SmoothPlastic, true)
	intrare.Transparency = 1
	intrare.CanTouch = true -- pasul 3: atingerea te duce în garajul tău
	intrare:SetAttribute("Punct", true)
	-- Unde ajungi când ieși din garaj: în curte, cu spatele la ușă, cu fața spre stradă.
	local iesire = part(model, "IesireOras", Vector3.new(4, 1, 4), CFrame.lookAt(Vector3.new(fata + 9, TROTUAR + 0.5, zUsa), Vector3.new(fata + 20, TROTUAR + 0.5, zUsa)), Color3.fromRGB(80, 160, 255), M.SmoothPlastic, true)
	iesire.Transparency = 1
	iesire:SetAttribute("Punct", true)

	-- Mașina veche parcată în fața ușii a treia, cu botul spre stradă.
	local zUsa3 = zHala + marime.X * USI[3].Mijloc
	local masina = piesa(model, "Epava2", CFrame.new(fata + 8, TROTUAR - 0.1, zUsa3) * CFrame.Angles(0, math.rad(-92), 0), nil, Color3.fromRGB(150, 140, 128))
	masina.Name = "MasinaParcata"

	-- Butoaie de ulei în fața biroului, cauciucuri între uși, cricul și rampele.
	for i, b in { { 2.2, 2.5, false }, { 4.8, 2.2, false }, { 2.6, 5.1, false }, { 6.5, 4.4, true } } do
		local cfB = CFrame.new(fata + b[1], TROTUAR, zNord + b[2]) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
		if b[3] then -- unul e culcat
			cfB = CFrame.new(fata + b[1], TROTUAR + 1.2, zNord + b[2]) * CFrame.Angles(0, 0.6, math.pi / 2) * CFrame.new(0, -1.7, 0)
		end
		piesa(model, "Butoi", cfB, nil, Color3.fromRGB(150 + i * 8, 128, 104))
	end
	local zIntre = zHala + marime.X * (USI[2].Mijloc + USI[3].Mijloc) / 2
	piesa(model, "Cauciucuri", CFrame.new(fata + 1.8, TROTUAR, zIntre - 1.8) * CFrame.Angles(0, 0.4, 0))
	piesa(model, "Cauciucuri", CFrame.new(fata + 1.9, TROTUAR, zIntre + 1.6) * CFrame.Angles(0, -0.7, 0))
	piesa(model, "Cauciucuri", CFrame.new(fata + 2, TROTUAR, zSud - 2.5) * CFrame.Angles(0, 1.1, 0))
	local zIntre12 = zHala + marime.X * (USI[1].Mijloc + USI[2].Mijloc) / 2
	piesa(model, "Cric", CFrame.new(fata + 3.5, TROTUAR, zIntre12) * CFrame.Angles(0, math.rad(70), 0), Vector3.one * 2.2)
	local rampe = piesa(model, "Rampe", CFrame.new(fata + 2.5, TROTUAR, zSud - 7) * CFrame.Angles(0, math.rad(-90), 0), Vector3.one * 1.8, Color3.fromRGB(150, 120, 108))
	rampe.CastShadow = false

	-- Pe stradă, în fața garajului, nu mai stă nicio mașină parcată: pe aici intră mașinile.
	local masini = parinte:FindFirstChild("Masini")
	if masini then
		for _, m in masini:GetChildren() do
			if m:IsA("BasePart") and m.Position.X > MARGINE_TROTUAR and m.Position.X < 120 and m.Position.Z > lot[2] - 6 and m.Position.Z < lot[4] + 6 then
				m:Destroy()
			end
		end
	end

	model.Parent = parinte
	return model
end

return Garaj
