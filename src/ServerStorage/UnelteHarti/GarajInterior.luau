-- GarajInterior (ModuleScript) – pus în ServerStorage → UnelteHarti
-- Șablonul interiorului de garaj: ServerStorage → Sabloane → GarajInterior (90 x 60 x 24 studs).
-- Fiecare jucător primește o copie a lui, departe de lume (vezi ServerScriptService → GarajePrivate).
-- Același aspect vechi ca afară: beton pătat, pereți cu vopsea ștearsă, tablă ruginită.
--
-- Zonele (privind din ușă spre fundul garajului):
--   mijloc      – liftul cu 2 coloane, cu linii galbene pe jos și pete de ulei;
--   stânga-spate – cabina de vopsit, cu pereți albi ușor murdari și compresorul lângă ea;
--   spate       – masa de lucru cu menghină, panoul cu scule, dulapul roșu, calendarul;
--   dreapta-spate – rafturile cu piese și un poster;
--   dreapta-față – zona de spălare: sifon în podea, furtun pe perete, găleți, aspirator;
--   stânga-față – loc liber pentru mașină, butoaie și cauciucuri.
--
-- Construieste() se rulează doar în Studio. Originea modelului (WorldPivot) e în mijlocul podelei.

local ServerStorage = game:GetService("ServerStorage")

local M = Enum.Material

local GarajInterior = {}

local LAT, ADANC, INALT = 90, 60, 24 -- x, z, y
local HX, HZ = LAT / 2, ADANC / 2
local USA = 16 -- lățimea ușii rulante (în peretele din față, z = +HZ)
local INALT_USA = 13

local PERETE = Color3.fromRGB(176, 166, 150)
local SOCLU = Color3.fromRGB(92, 98, 90) -- banda vopsită de jos a pereților
local METAL = Color3.fromRGB(64, 62, 60)
local GALBEN = Color3.fromRGB(196, 164, 52)
local ULEI = Color3.fromRGB(28, 26, 24)
local PRAF = Color3.fromRGB(214, 204, 188)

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
local function piesa(parinte: Instance, nume: string, cf: CFrame, scara: (Vector3 | number)?, nuanta: Color3?): MeshPart
	local p = ServerStorage.PieseHarti[nume]:Clone() :: MeshPart
	if scara then
		p.Size *= if typeof(scara) == "number" then Vector3.one * scara else scara
	end
	p.CFrame = cf * CFrame.new(0, p.Size.Y / 2, 0)
	local suprafata = p:FindFirstChildOfClass("SurfaceAppearance")
	if suprafata then
		suprafata.Color = nuanta or PRAF
	end
	p.Parent = parinte
	return p
end

-- Un obiect lipit de un perete, cu fața spre interior. `normala` = direcția dinspre perete spre cameră.
local function langaPerete(pozitie: Vector3, normala: Vector3): CFrame
	return CFrame.lookAt(pozitie, pozitie + normala)
end

local function pata(parinte: Instance, x: number, z: number, r: number, rng: Random)
	local p = part(parinte, "PataUlei", Vector3.new(0.04, r * 2, r * rng:NextNumber(1.2, 1.9)), CFrame.new(x, 0.02, z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), math.pi / 2), ULEI, M.SmoothPlastic, true)
	p.Shape = Enum.PartType.Cylinder
	p.Transparency = rng:NextNumber(0.55, 0.78)
end

local function gui(placa: BasePart, ppu: number): SurfaceGui
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = ppu
	g.LightInfluence = 1
	g.Parent = placa
	return g
end

local function eticheta(parinte: Instance, text: string, pozitie: UDim2, marime: UDim2, culoare: Color3, font: Enum.Font): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = pozitie
	l.Size = marime
	l.Font = font
	l.TextScaled = true
	l.TextColor3 = culoare
	l.Text = text
	l.Parent = parinte
	return l
end

-- ===== Clădirea =====

local function cladirea(model: Model)
	local g = Instance.new("Model")
	g.Name = "Cladire"
	part(g, "Podea", Vector3.new(LAT, 1, ADANC), CFrame.new(0, -0.5, 0), Color3.fromRGB(128, 124, 118), M.Concrete)
	part(g, "Tavan", Vector3.new(LAT + 2, 1, ADANC + 2), CFrame.new(0, INALT + 0.5, 0), Color3.fromRGB(112, 100, 90), M.CorrodedMetal)
	-- Pereții (grosime 1), cel din față are golul ușii.
	part(g, "PereteSpate", Vector3.new(LAT + 2, INALT, 1), CFrame.new(0, INALT / 2, -HZ - 0.5), PERETE, M.Concrete)
	part(g, "PereteStanga", Vector3.new(1, INALT, ADANC), CFrame.new(-HX - 0.5, INALT / 2, 0), PERETE, M.Concrete)
	part(g, "PereteDreapta", Vector3.new(1, INALT, ADANC), CFrame.new(HX + 0.5, INALT / 2, 0), PERETE, M.Concrete)
	local latFata = (LAT + 2 - USA) / 2
	for _, s in { -1, 1 } do
		part(g, "PereteFata", Vector3.new(latFata, INALT, 1), CFrame.new(s * (USA / 2 + latFata / 2), INALT / 2, HZ + 0.5), PERETE, M.Concrete)
	end
	part(g, "PereteFata", Vector3.new(USA, INALT - INALT_USA, 1), CFrame.new(0, (INALT + INALT_USA) / 2, HZ + 0.5), PERETE, M.Concrete)

	-- Soclul vopsit, puțin în fața pereților (0.05), ca să nu pâlpâie.
	local h = 4
	part(g, "Soclu", Vector3.new(LAT, h, 0.1), CFrame.new(0, h / 2, -HZ + 0.05), SOCLU, M.Concrete, true)
	part(g, "Soclu", Vector3.new(0.1, h, ADANC), CFrame.new(-HX + 0.05, h / 2, 0), SOCLU, M.Concrete, true)
	part(g, "Soclu", Vector3.new(0.1, h, ADANC), CFrame.new(HX - 0.05, h / 2, 0), SOCLU, M.Concrete, true)
	for _, s in { -1, 1 } do
		part(g, "Soclu", Vector3.new(HX - USA / 2, h, 0.1), CFrame.new(s * (USA / 2 + (HX - USA / 2) / 2), h / 2, HZ - 0.05), SOCLU, M.Concrete, true)
	end

	-- Grinzile de oțel de sub tavan.
	for i = 0, 5 do
		local x = -HX + 7.5 + i * 15
		part(g, "Grinda", Vector3.new(0.8, 1.6, ADANC), CFrame.new(x, INALT - 0.8, 0), METAL, M.Metal, true)
	end

	-- Ferestre false, sus pe peretele din stânga: geam prăfuit în ramă de metal.
	for _, z in { 6, 20 } do
		local cf = CFrame.new(-HX + 0.08, 17, z)
		part(g, "Geam", Vector3.new(0.05, 4, 9), cf, Color3.fromRGB(176, 182, 168), M.Glass, true).Transparency = 0.15
		for _, d in { { 0, 2.1, 0, 9.4, 0.3 }, { 0, -2.1, 0, 9.4, 0.3 }, { 0, 0, -4.6, 0.3, 4.5 }, { 0, 0, 4.6, 0.3, 4.5 }, { 0, 0, 0, 0.2, 4.2 } } do
			part(g, "Rama", Vector3.new(0.2, d[5], d[4]), cf * CFrame.new(0.05, d[2], d[3]), METAL, M.Metal, true)
		end
	end

	-- Ușa rulantă (închisă), văzută dinăuntru.
	local zUsa = HZ - 0.25
	part(g, "Usa", Vector3.new(USA, INALT_USA, 0.4), CFrame.new(0, INALT_USA / 2, zUsa + 0.15), Color3.fromRGB(122, 118, 110), M.CorrodedMetal)
	for i = 1, 8 do
		part(g, "Nervura", Vector3.new(USA, 0.15, 0.15), CFrame.new(0, i * 1.5, zUsa - 0.1), Color3.fromRGB(96, 92, 86), M.Metal, true)
	end
	for _, s in { -1, 1 } do
		part(g, "Sina", Vector3.new(0.5, INALT_USA, 0.6), CFrame.new(s * (USA / 2 + 0.25), INALT_USA / 2, zUsa - 0.2), METAL, M.Metal, true)
	end
	part(g, "Rulou", Vector3.new(USA + 1, 1.4, 1.4), CFrame.new(0, INALT_USA + 0.7, zUsa - 0.5), METAL, M.CorrodedMetal, true)
	g.Parent = model
end

-- Lămpi de atelier: carcasă de metal pe lanțuri, tub luminos și o lumină îndreptată în jos.
local function lampi(model: Model)
	local g = Instance.new("Model")
	g.Name = "Lampi"
	for _, z in { -14, 12 } do
		for _, x in { -30, -10, 10, 30 } do
			local y = INALT - 4.5
			local carcasa = part(g, "Lampa", Vector3.new(6, 0.5, 1.4), CFrame.new(x, y, z), Color3.fromRGB(88, 86, 82), M.Metal, true)
			part(g, "Tub", Vector3.new(5.6, 0.22, 0.5), CFrame.new(x, y - 0.32, z), Color3.fromRGB(170, 172, 158), M.Neon, true)
			for _, s in { -1, 1 } do
				part(g, "Lant", Vector3.new(0.12, INALT - y - 0.25, 0.12), CFrame.new(x + s * 2.5, (INALT + y) / 2, z), METAL, M.Metal, true)
			end
			local lumina = Instance.new("SurfaceLight")
			lumina.Face = Enum.NormalId.Bottom
			lumina.Brightness = 1.3
			lumina.Range = 26
			lumina.Angle = 120
			lumina.Color = Color3.fromRGB(255, 240, 214)
			lumina.Parent = carcasa
		end
	end
	g.Parent = model
end

-- ===== Liftul cu 2 coloane =====

local function lift(model: Model, centru: Vector3, rng: Random)
	local g = Instance.new("Model")
	g.Name = "Lift"
	local albastru = Color3.fromRGB(64, 92, 116) -- vopsea albastră ștearsă
	local inaltColoana = 12
	local dx = 6.5
	for _, s in { -1, 1 } do
		local x = centru.X + s * dx
		part(g, "Placa", Vector3.new(2.8, 0.3, 3.2), CFrame.new(x, 0.15, centru.Z), Color3.fromRGB(86, 80, 74), M.CorrodedMetal)
		part(g, "Coloana", Vector3.new(1.4, inaltColoana, 1.8), CFrame.new(x, inaltColoana / 2, centru.Z), albastru, M.Metal)
		part(g, "Sanie", Vector3.new(0.8, 1.8, 2.2), CFrame.new(x - s * 1.1, 2.3, centru.Z), Color3.fromRGB(58, 80, 100), M.Metal)
		-- Câte două brațe pe fiecare coloană, deschise în V spre mijloc, cu tampoane de cauciuc.
		for _, unghi in { 28, -28 } do
			local baza = CFrame.new(x - s * 1.4, 1.7, centru.Z) * CFrame.Angles(0, math.rad(if s < 0 then unghi else 180 - unghi), 0)
			local brat = part(g, "Brat", Vector3.new(5.2, 0.45, 0.7), baza * CFrame.new(2.6, 0, 0), Color3.fromRGB(70, 96, 118), M.Metal)
			local tampon = part(g, "Tampon", Vector3.new(0.35, 1.2, 1.2), brat.CFrame * CFrame.new(2.2, 0.38, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(34, 32, 30), M.Rubber, true)
			tampon.Shape = Enum.PartType.Cylinder
		end
		-- Dungi galben-negre de avertizare pe coloană.
		for i = 0, 2 do
			part(g, "Dunga", Vector3.new(1.45, 0.35, 1.85), CFrame.new(x, 0.6 + i * 0.7, centru.Z), if i % 2 == 0 then GALBEN else Color3.fromRGB(30, 30, 30), M.SmoothPlastic, true)
		end
	end
	-- Traversa de sus și furtunul hidraulic.
	part(g, "Traversa", Vector3.new(dx * 2 + 1.4, 0.8, 0.9), CFrame.new(centru.X, inaltColoana + 0.4, centru.Z), albastru, M.Metal)
	part(g, "Furtun", Vector3.new(dx * 2, 0.15, 0.15), CFrame.new(centru.X, inaltColoana - 0.3, centru.Z + 0.6), Color3.fromRGB(24, 24, 24), M.Rubber, true)
	part(g, "Capac", Vector3.new(dx * 2 - 1.4, 0.15, 1.6), CFrame.new(centru.X, 0.075, centru.Z), Color3.fromRGB(110, 108, 104), M.DiamondPlate)
	part(g, "Pompa", Vector3.new(1, 1.6, 1), CFrame.new(centru.X - dx - 1.3, 0.8, centru.Z + 1.6), Color3.fromRGB(150, 60, 44), M.Metal)

	-- Linii galbene în jurul locului liftului (șterse pe alocuri).
	local x1, x2, z1, z2 = centru.X - 10, centru.X + 10, centru.Z - 13, centru.Z + 13
	local function linie(a: Vector3, b: Vector3)
		local d = b - a
		local l = part(g, "LinieGalbena", Vector3.new(math.max(math.abs(d.X), 0.5), 0.04, math.max(math.abs(d.Z), 0.5)), CFrame.new((a + b) / 2 + Vector3.new(0, 0.02, 0)), GALBEN, M.SmoothPlastic, true)
		l.Transparency = 0.2
	end
	linie(Vector3.new(x1, 0, z1), Vector3.new(x2, 0, z1))
	linie(Vector3.new(x1, 0, z2), Vector3.new(x2, 0, z2))
	linie(Vector3.new(x1, 0, z1), Vector3.new(x1, 0, z2))
	linie(Vector3.new(x2, 0, z1), Vector3.new(x2, 0, z2))

	-- În jurul liftului: căruciorul cu scule, motorul pe stand și lampa de lucru pe trepied,
	-- îndreptată spre lift.
	piesa(g, "CaruciorScule", CFrame.lookAt(Vector3.new(centru.X + 12, 0, centru.Z - 4), Vector3.new(centru.X, 0, centru.Z - 4)), 1.3)
	piesa(g, "MotorStand", CFrame.lookAt(Vector3.new(centru.X - 14, 0, centru.Z - 3), Vector3.new(centru.X, 0, centru.Z - 1)), 1.4)
	local lampa = piesa(g, "LampaTrepied", CFrame.lookAt(Vector3.new(centru.X - 9, 0, centru.Z + 13), Vector3.new(centru.X, 0, centru.Z)), 1.3)
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Front
	spot.Brightness = 1.6
	spot.Range = 22
	spot.Angle = 60
	spot.Color = Color3.fromRGB(255, 226, 170)
	spot.Parent = lampa

	-- Pete de ulei sub și pe lângă lift.
	for _ = 1, 9 do
		pata(g, centru.X + rng:NextNumber(-8, 8), centru.Z + rng:NextNumber(-11, 11), rng:NextNumber(0.6, 1.8), rng)
	end
	g.Parent = model
end

-- ===== Masa de lucru, sculele, dulapul, calendarul =====

local function atelier(model: Model)
	local g = Instance.new("Model")
	g.Name = "Atelier"
	local spate = -HZ
	local spreCamera = Vector3.zAxis
	local masa = piesa(g, "MasaLucru", langaPerete(Vector3.new(-12, 0, spate + 2.4), spreCamera), Vector3.new(1.55, 1.3, 1.3))
	masa.Name = "MasaLucru"
	piesa(g, "PanouScule", langaPerete(Vector3.new(-12, masa.Size.Y + 1.2, spate + 0.2), spreCamera), Vector3.new(2.7, 1.6, 0.5))
	piesa(g, "DulapScule", langaPerete(Vector3.new(-3, 0, spate + 1.4), spreCamera), 1.1, Color3.fromRGB(196, 182, 170))
	piesa(g, "Cauciucuri", CFrame.new(-21.5, 0, spate + 2.2) * CFrame.Angles(0, 0.5, 0))

	-- Calendarul de perete, cu o lună veche.
	local cal = part(g, "Calendar", Vector3.new(3, 4, 0.08), langaPerete(Vector3.new(1.5, 9, spate + 0.06), spreCamera), Color3.fromRGB(226, 220, 204), M.SmoothPlastic, true)
	local gc = gui(cal, 40)
	local sus = Instance.new("Frame")
	sus.Size = UDim2.fromScale(1, 0.42)
	sus.BackgroundColor3 = Color3.fromRGB(150, 70, 56)
	sus.BorderSizePixel = 0
	sus.Parent = gc
	eticheta(sus, "PIESE AUTO", UDim2.fromScale(0.05, 0.1), UDim2.fromScale(0.9, 0.8), Color3.fromRGB(236, 222, 196), Enum.Font.Bangers)
	eticheta(gc, "MARTIE 1994", UDim2.fromScale(0.05, 0.44), UDim2.fromScale(0.9, 0.12), Color3.fromRGB(70, 60, 54), Enum.Font.GothamBold)
	local zile = {}
	for z = 1, 31 do
		table.insert(zile, string.format("%2d", z))
		if z % 7 == 0 then
			table.insert(zile, "\n")
		end
	end
	local grila = eticheta(gc, table.concat(zile, " "), UDim2.fromScale(0.06, 0.58), UDim2.fromScale(0.88, 0.38), Color3.fromRGB(90, 82, 76), Enum.Font.Code)
	grila.TextXAlignment = Enum.TextXAlignment.Left
	g.Parent = model
end

-- ===== Rafturile cu piese și posterul =====

local function rafturi(model: Model)
	local g = Instance.new("Model")
	g.Name = "Rafturi"
	for _, x in { 15, 25.5, 36 } do
		piesa(g, "RaftPiese", langaPerete(Vector3.new(x, 0, -HZ + 1.9), Vector3.zAxis), 1.4)
	end
	piesa(g, "Cauciucuri", CFrame.new(42.5, 0, -HZ + 2.2) * CFrame.Angles(0, 1.2, 0))
	piesa(g, "Cauciucuri", CFrame.new(42.6, 0, -HZ + 5.6) * CFrame.Angles(0, 0.3, 0))

	-- Poster vechi de ulei de motor (nume inventat), decolorat de soare.
	local poster = part(g, "Poster", Vector3.new(4.4, 6.2, 0.08), langaPerete(Vector3.new(6.5, 9.5, -HZ + 0.06), Vector3.zAxis), Color3.fromRGB(214, 160, 96), M.SmoothPlastic, true)
	local gp = gui(poster, 40)
	local fundal = Instance.new("Frame")
	fundal.Size = UDim2.fromScale(1, 1)
	fundal.BackgroundColor3 = Color3.fromRGB(206, 150, 92)
	fundal.BorderSizePixel = 0
	fundal.Parent = gp
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(Color3.fromRGB(226, 186, 120), Color3.fromRGB(170, 96, 70))
	gradient.Rotation = 90
	gradient.Parent = fundal
	eticheta(fundal, "ULEI", UDim2.fromScale(0.08, 0.06), UDim2.fromScale(0.84, 0.2), Color3.fromRGB(250, 238, 214), Enum.Font.Bangers)
	eticheta(fundal, "MOTORIS", UDim2.fromScale(0.08, 0.26), UDim2.fromScale(0.84, 0.16), Color3.fromRGB(96, 44, 36), Enum.Font.Bangers)
	eticheta(fundal, "SUPER 15W-40", UDim2.fromScale(0.08, 0.46), UDim2.fromScale(0.84, 0.1), Color3.fromRGB(250, 238, 214), Enum.Font.GothamBold)
	local canistra = Instance.new("Frame")
	canistra.Position = UDim2.fromScale(0.3, 0.6)
	canistra.Size = UDim2.fromScale(0.4, 0.32)
	canistra.BackgroundColor3 = Color3.fromRGB(70, 90, 70)
	canistra.BorderSizePixel = 0
	canistra.Parent = fundal
	g.Parent = model
end

-- ===== Zona de spălare =====

local function spalare(model: Model, rng: Random)
	local g = Instance.new("Model")
	g.Name = "Spalare"
	local x1, x2, z1, z2 = 22, HX, -2, HZ - 3
	local cx, cz = (x1 + x2) / 2, (z1 + z2) / 2
	-- Podeaua udă, puțin mai închisă și lucioasă.
	local ud = part(g, "PodeaUda", Vector3.new(x2 - x1, 0.04, z2 - z1), CFrame.new(cx, 0.02, cz), Color3.fromRGB(40, 44, 48), M.SmoothPlastic, true)
	ud.Transparency = 0.45
	-- Sifonul: un canal cu grătar, de-a lungul zonei.
	part(g, "Sifon", Vector3.new(1.6, 0.06, 12), CFrame.new(cx, 0.03, cz), Color3.fromRGB(44, 44, 44), M.DiamondPlate, true)
	for i = -5, 5 do
		part(g, "Gratar", Vector3.new(1.7, 0.08, 0.12), CFrame.new(cx, 0.05, cz + i * 1.05), Color3.fromRGB(70, 70, 68), M.Metal, true)
	end
	-- Faianță pe peretele din dreapta, cu rosturi la 2 studs.
	part(g, "Faianta", Vector3.new(0.1, 8, z2 - z1), CFrame.new(HX - 0.06, 4, cz), Color3.fromRGB(150, 166, 170), M.SmoothPlastic, true)
	part(g, "Bordura", Vector3.new(0.18, 0.3, z2 - z1), CFrame.new(HX - 0.1, 8.1, cz), Color3.fromRGB(110, 118, 120), M.SmoothPlastic, true)
	local rost = Color3.fromRGB(104, 112, 112)
	for y = 2, 6, 2 do
		part(g, "Rost", Vector3.new(0.06, 0.08, z2 - z1), CFrame.new(HX - 0.13, y, cz), rost, M.SmoothPlastic, true)
	end
	for z = z1 + 2, z2 - 1, 2 do
		part(g, "Rost", Vector3.new(0.06, 8, 0.08), CFrame.new(HX - 0.13, 4, z), rost, M.SmoothPlastic, true)
	end
	-- Scris vechi cu șablonul, deasupra faianței.
	local scris = part(g, "Scris", Vector3.new(12, 2.4, 0.05), CFrame.lookAt(Vector3.new(HX - 0.1, 10.4, cz), Vector3.new(0, 10.4, cz)), Color3.new(1, 1, 1), M.SmoothPlastic, true)
	scris.Transparency = 1
	eticheta(gui(scris, 20), "SPĂLARE", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), Color3.fromRGB(150, 160, 164), Enum.Font.Bangers).TextTransparency = 0.25
	-- Furtunul pe perete, gălețile, aspiratorul și bălțile.
	piesa(g, "Furtun", langaPerete(Vector3.new(HX - 1, 3.2, cz + 6), -Vector3.xAxis), 2.6)
	piesa(g, "Galeti", CFrame.new(cx + 4, 0, cz + 4) * CFrame.Angles(0, math.rad(-60), 0), 2)
	piesa(g, "Aspirator", CFrame.new(HX - 3.5, 0, z1 + 3.5) * CFrame.Angles(0, math.rad(-120), 0), 2.2)
	piesa(g, "AparatPresiune", CFrame.new(x1 + 4, 0, z2 - 3) * CFrame.Angles(0, math.rad(-150), 0), 1.6)
	piesa(g, "RaftDetergent", langaPerete(Vector3.new(HX - 1.1, 0, z1 + 8), -Vector3.xAxis), 1.5)
	for _ = 1, 4 do
		local r = rng:NextNumber(1.2, 2.6)
		local balta = part(g, "Balta", Vector3.new(0.03, r * 2, r * 1.5), CFrame.new(cx + rng:NextNumber(-7, 7), 0.05, cz + rng:NextNumber(-10, 10)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), math.pi / 2), Color3.fromRGB(30, 34, 38), M.SmoothPlastic, true)
		balta.Shape = Enum.PartType.Cylinder
		balta.Transparency = 0.35
	end
	g.Parent = model
end

-- ===== Cabina de vopsit =====

local function cabina(model: Model)
	local g = Instance.new("Model")
	g.Name = "CabinaVopsit"
	local alb = Color3.fromRGB(194, 192, 184)
	local x1, x2, z1, z2 = -HX, -23, -HZ, -6
	local h = 14
	local cx, cz = (x1 + x2) / 2, (z1 + z2) / 2
	local gros = 0.4
	-- Pereții albi: cei de lângă pereții garajului sunt doar placaje.
	part(g, "PlacajSpate", Vector3.new(x2 - x1, h, 0.1), CFrame.new(cx, h / 2, z1 + 0.06), alb, M.SmoothPlastic, true)
	part(g, "PlacajStanga", Vector3.new(0.1, h, z2 - z1), CFrame.new(x1 + 0.06, h / 2, cz), alb, M.SmoothPlastic, true)
	part(g, "PereteDreapta", Vector3.new(gros, h, z2 - z1), CFrame.new(x2 + gros / 2, h / 2, cz), alb, M.SmoothPlastic)
	-- Fața: o deschidere de 14 studs, cu perdea din benzi de plastic.
	local gol = 14
	local latLat = (x2 - x1 - gol) / 2
	for _, s in { -1, 1 } do
		part(g, "PereteFata", Vector3.new(latLat, h, gros), CFrame.new(cx + s * (gol / 2 + latLat / 2), h / 2, z2 + gros / 2), alb, M.SmoothPlastic)
	end
	part(g, "Buiandrug", Vector3.new(gol, 2.5, gros), CFrame.new(cx, h - 1.25, z2 + gros / 2), alb, M.SmoothPlastic)
	for i = 0, 5 do
		local banda = part(g, "Perdea", Vector3.new(2.1, h - 2.6, 0.05), CFrame.new(cx - gol / 2 + 1.15 + i * 2.35, (h - 2.5) / 2 + 0.05, z2 + 0.5), Color3.fromRGB(214, 222, 226), M.SmoothPlastic, true)
		banda.Transparency = 0.65
	end
	part(g, "Acoperis", Vector3.new(x2 - x1 + gros, gros, z2 - z1 + gros), CFrame.new(cx + gros / 2, h + gros / 2, cz + gros / 2), alb, M.SmoothPlastic)
	-- Panourile de lumină din tavanul cabinei.
	for _, z in { cz - 5, cz + 5 } do
		local panou = part(g, "PanouLumina", Vector3.new(10, 0.1, 3), CFrame.new(cx, h - 0.06, z), Color3.fromRGB(112, 114, 110), M.Neon, true)
		local l = Instance.new("SurfaceLight")
		l.Face = Enum.NormalId.Bottom
		l.Brightness = 0.5
		l.Range = 16
		l.Angle = 140
		l.Color = Color3.fromRGB(244, 246, 255)
		l.Parent = panou
	end
	-- Filtrul de aspirație pe peretele din spate și grătarul din podea.
	part(g, "Filtru", Vector3.new(10, 6, 0.12), CFrame.new(cx, 6, z1 + 0.14), Color3.fromRGB(96, 100, 104), M.Fabric, true)
	for i = 0, 6 do
		part(g, "Lamela", Vector3.new(10.2, 0.14, 0.12), CFrame.new(cx, 3.1 + i * 0.97, z1 + 0.24), Color3.fromRGB(70, 72, 74), M.Metal, true)
	end
	-- Jos, pereții sunt mai murdari (praf și stropi de vopsea).
	local praf = Color3.fromRGB(140, 134, 122)
	part(g, "Praf", Vector3.new(x2 - x1, 1.6, 0.04), CFrame.new(cx, 0.8, z1 + 0.13), praf, M.SmoothPlastic, true)
	part(g, "Praf", Vector3.new(0.04, 1.6, z2 - z1), CFrame.new(x1 + 0.13, 0.8, cz), praf, M.SmoothPlastic, true)
	part(g, "Praf", Vector3.new(0.04, 1.6, z2 - z1), CFrame.new(x2 - 0.03, 0.8, cz), praf, M.SmoothPlastic, true)
	-- Raft cu cutii de vopsea pe peretele din dreapta.
	part(g, "Raft", Vector3.new(1.3, 0.15, 6), CFrame.new(x2 - 0.7, 4.5, cz + 4), Color3.fromRGB(90, 88, 84), M.Metal, true)
	for i, culoare in { Color3.fromRGB(150, 60, 50), Color3.fromRGB(60, 84, 120), Color3.fromRGB(214, 206, 180), Color3.fromRGB(70, 104, 70), Color3.fromRGB(40, 40, 40) } do
		local cutie = part(g, "Vopsea", Vector3.new(1, 0.8, 0.8), CFrame.new(x2 - 0.7, 5.08, cz + 1.6 + i * 0.95) * CFrame.Angles(0, 0, math.pi / 2), culoare, M.Metal, true)
		cutie.Shape = Enum.PartType.Cylinder
	end
	part(g, "GratarPodea", Vector3.new(x2 - x1 - 4, 0.06, 4), CFrame.new(cx, 0.03, cz), Color3.fromRGB(78, 80, 82), M.DiamondPlate, true)
	-- Murdăria: stropi de vopsea și praf pe pereții albi.
	local stropi = {
		{ "s", cx - 6, 3, Color3.fromRGB(150, 96, 80) },
		{ "s", cx + 4, 5, Color3.fromRGB(110, 124, 140) },
		{ "s", cx + 7, 2, Color3.fromRGB(150, 140, 110) },
		{ "l", cz - 4, 4, Color3.fromRGB(130, 120, 104) },
		{ "l", cz + 5, 6, Color3.fromRGB(150, 104, 90) },
	}
	for _, d in stropi do
		local cf = if d[1] == "s" then CFrame.new(d[2], d[3], z1 + 0.13) else CFrame.new(x1 + 0.13, d[3], d[2]) * CFrame.Angles(0, math.pi / 2, 0)
		local s = part(g, "Murdarie", Vector3.new(3.4, 2.6, 0.04), cf, d[4], M.SmoothPlastic, true)
		s.Transparency = 0.3
	end
	-- Compresorul cu pistolul de vopsit, în colțul cabinei.
	piesa(g, "Compresor", CFrame.new(x2 - 2, 0, z1 + 3) * CFrame.Angles(0, math.rad(-120), 0), 1.2)
	g.Parent = model
end

-- ===== Locul de lângă ușă: butoaie, cauciucuri, rampe, cric =====

local function intrare(model: Model, rng: Random)
	local g = Instance.new("Model")
	g.Name = "Diverse"
	for i, b in { { -42, 27 }, { -39.4, 27.4 }, { -42.3, 24.4 } } do
		piesa(g, "Butoi", CFrame.new(b[1], 0, b[2]) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), nil, Color3.fromRGB(150 + i * 8, 128, 104))
	end
	piesa(g, "Cauciucuri", CFrame.new(-35.5, 0, 27.6) * CFrame.Angles(0, 0.8, 0))
	piesa(g, "Cauciucuri", CFrame.new(-35.8, 3.4, 27.6) * CFrame.Angles(0, 0.1, 0))
	piesa(g, "Rampe", CFrame.new(-28, 0, 27) * CFrame.Angles(0, math.rad(180), 0), 1.8, Color3.fromRGB(150, 120, 108))
	piesa(g, "Cric", CFrame.new(-4, 0, 13.5) * CFrame.Angles(0, math.rad(30), 0), 2.2)
	for _ = 1, 4 do
		pata(g, rng:NextNumber(-38, -14), rng:NextNumber(4, 26), rng:NextNumber(0.8, 2.2), rng)
	end
	g.Parent = model
end

-- ===== Marcajele =====

local function marcaje(model: Model)
	-- Unde apare jucătorul când intră: lângă ușă, cu fața spre garaj.
	local spawn = part(model, "SpawnGaraj", Vector3.new(4, 1, 4), CFrame.new(0, 0.5, HZ - 10), Color3.fromRGB(80, 160, 255), M.SmoothPlastic, true)
	spawn.Transparency = 1
	spawn:SetAttribute("Punct", true)
	-- Atingerea ușii dinăuntru te scoate afară, în fața fațadei.
	local iesire = part(model, "IesireGaraj", Vector3.new(USA, 10, 2), CFrame.new(0, 5, HZ - 1.4), Color3.fromRGB(80, 160, 255), M.SmoothPlastic, true)
	iesire.Transparency = 1
	iesire.CanTouch = true
	iesire:SetAttribute("Punct", true)
end

-- Reface ServerStorage → Sabloane → GarajInterior. Întoarce numărul de piese.
function GarajInterior.Construieste(): number
	local model = Instance.new("Model")
	model.Name = "GarajInterior"
	local rng = Random.new(1994)
	cladirea(model)
	lampi(model)
	lift(model, Vector3.new(0, 0, -2), rng)
	atelier(model)
	rafturi(model)
	spalare(model, rng)
	cabina(model)
	intrare(model, rng)
	marcaje(model)
	model.WorldPivot = CFrame.new()

	local sabloane = ServerStorage:FindFirstChild("Sabloane")
	if not sabloane then
		sabloane = Instance.new("Folder")
		sabloane.Name = "Sabloane"
		sabloane.Parent = ServerStorage
	end
	local vechi = sabloane:FindFirstChild("GarajInterior")
	if vechi then
		vechi:Destroy()
	end
	model.Parent = sabloane

	local n = 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

return GarajInterior
