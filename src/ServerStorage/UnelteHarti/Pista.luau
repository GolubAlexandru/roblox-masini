-- Pista (ModuleScript) – pus în ServerStorage → UnelteHarti
-- Pasul 4 din Etapa Lume: pista de drag de la est de oraș, în același stil vechi și uzat ca orașul.
-- Rulezi în bara de comenzi, cu jocul oprit, DUPĂ Lume (Lume rescrie terenul de sub pistă):
--
--   require(game.ServerStorage.UnelteHarti.Pista).Construieste()
--
-- ATENȚIE: rescrie modelul Workspace.Pista și terenul de sub ea.
--
-- Schița (nordul e -Z, pista merge spre +X, în continuarea bulevardului z = 0):
--   x 320...340   zona de pregătire, cu urme de burnout
--   x 340         linia de start, cu semaforul de drag între benzi
--   x 740         sosirea (400 de studs), cu portal și linie în carouri
--   x 740...1000  frânarea; apoi placa de întoarcere și drumul de întoarcere (z 34...50)
--   banda 1 la nord (z -17...-2), banda 2 la sud (z 2...17): asfalt bun, închis la culoare;
--   marginile (z ±17...±21) sunt de asfalt vechi și crăpat, apoi ziduri de beton
--   tribune de metal ruginit pe ambele părți, la start și la sosire; panoul de timp lângă sosire
-- Marcaje invizibile: StartBanda1, StartBanda2, Sosire.

local ServerStorage = game:GetService("ServerStorage")

local M = Enum.Material
local T = workspace.Terrain

local Pista = {}

local DRUM = 2.2 -- fața asfaltului, ca la bulevardul din oraș
local SOL = 2.05 -- unde stau lucrurile puse pe iarbă
local X0, START, SOSIRE, CAPAT, X1 = 320, 340, 740, 1000, 1026
local BANDA = { { -17, -2 }, { 2, 17 } } -- z1, z2 pentru banda 1 și banda 2
local MARGINE = 21 -- marginea asfaltului pistei (z)
local ZID = 22 -- mijlocul zidurilor de beton (z)
local INTOARCERE = { 34, 50 } -- drumul de întoarcere (z)
local TRIBUNE = { 368, 730 } -- mijlocul tribunelor (x), la start și la sosire

-- Culori: totul decolorat, ca în oraș.
local ASFALT_BUN = Color3.fromRGB(62, 62, 64)
local ASFALT_VECHI = Color3.fromRGB(150, 145, 138)
local PETIC = Color3.fromRGB(112, 108, 103)
local PIETRIS = Color3.fromRGB(150, 134, 112)
local CAUCIUC = Color3.fromRGB(20, 20, 20)
local ALB = Color3.fromRGB(206, 200, 184)
local ALBASTRU = Color3.fromRGB(70, 98, 128)
local BETON = Color3.fromRGB(158, 152, 142)
local RUGINA = Color3.fromRGB(116, 82, 60)
local FIER = Color3.fromRGB(88, 76, 66)
local TABLA = Color3.fromRGB(138, 132, 122)
local PANOU = Color3.fromRGB(116, 74, 50)
local CREM = Color3.fromRGB(242, 206, 128)
local AMBRA = Color3.fromRGB(255, 150, 40)
local PRAF = Color3.fromRGB(214, 204, 188)

local rng: Random
local pista: Model
local grupuri: { [string]: Folder }

local function grup(nume: string): Folder
	local g = grupuri[nume]
	if not g then
		g = Instance.new("Folder")
		g.Name = nume
		g.Parent = pista
		grupuri[nume] = g
	end
	return g
end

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

-- O placă orizontală între (x1, z1) și (x2, z2), cu fața de sus la înălțimea „sus”.
local function placa(parinte: Instance, nume: string, x1: number, z1: number, x2: number, z2: number, sus: number, grosime: number, culoare: Color3, material: Enum.Material, mic: boolean?): Part
	return part(parinte, nume, Vector3.new(x2 - x1, grosime, z2 - z1), CFrame.new((x1 + x2) / 2, sus - grosime / 2, (z1 + z2) / 2), culoare, material, mic)
end

-- Copie a unui model din ServerStorage.PieseHarti. cf = mijlocul bazei, fața = -Z.
local function piesa(parinte: Instance, nume: string, cf: CFrame, scara: any?, nuanta: Color3?): MeshPart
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

local function model(nume: string, parinte: Instance): Model
	local m = Instance.new("Model")
	m.Name = nume
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- se încarcă tot deodată
	m.Parent = parinte
	return m
end

local function gui(placa: BasePart, fata: Enum.NormalId, luminos: boolean): SurfaceGui
	local g = Instance.new("SurfaceGui")
	g.Face = fata
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 20
	g.LightInfluence = if luminos then 0 else 1
	g.Brightness = if luminos then 1.6 else 1
	g.Parent = placa
	return g
end

local function eticheta(parinte: Instance, nume: string, text: string, pozitie: UDim2, marime: UDim2, culoare: Color3, font: Enum.Font, transparenta: number): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = nume
	l.Position = pozitie
	l.Size = marime
	l.BackgroundTransparency = 1
	l.Font = font
	l.TextScaled = true
	l.TextColor3 = culoare
	l.TextTransparency = transparenta
	l.Text = text
	l.Parent = parinte
	return l
end

-- Text pe toată fața din față a unei plăci (o placă subțire, invizibilă, lipită de panou).
local function textPe(panou: BasePart, text: string, culoare: Color3, transparenta: number)
	local strat = part(panou.Parent :: Instance, "Text", Vector3.new(panou.Size.X - 1, panou.Size.Y - 0.6, 0.05), panou.CFrame * CFrame.new(0, 0, -panou.Size.Z / 2 - 0.03), Color3.new(1, 1, 1), M.SmoothPlastic, true)
	strat.Transparency = 1
	eticheta(gui(strat, Enum.NormalId.Front, false), "Text", text, UDim2.new(), UDim2.fromScale(1, 1), culoare, Enum.Font.Bangers, transparenta)
end

-- Carouri negre pe o față (fundalul alb e chiar placa), făcute din GUI, nu din Part-uri.
local function carouri(placa: BasePart, fata: Enum.NormalId, coloane: number, randuri: number)
	local g = gui(placa, fata, false)
	g.PixelsPerStud = 8
	for i = 0, coloane - 1 do
		for j = 0, randuri - 1 do
			if (i + j) % 2 == 0 then
				local f = Instance.new("Frame")
				f.BorderSizePixel = 0
				f.BackgroundColor3 = Color3.fromRGB(28, 28, 28)
				f.BackgroundTransparency = 0.12
				f.Size = UDim2.fromScale(1 / coloane, 1 / randuri)
				f.Position = UDim2.fromScale(i / coloane, j / randuri)
				f.Parent = g
			end
		end
	end
end

-- ===== Terenul =====

-- Unde e asfalt (sub el: pământ plat, fără iarbă) și unde stau tribunele (plat, cu iarbă).
local ASFALTAT = {
	{ 214, -20.5, X0, 20.5 }, -- bulevardul din oraș, ca terenul să se lege de cel din Lume
	{ X0, -MARGINE, X1, MARGINE },
	{ X0, MARGINE, START, INTOARCERE[2] },
	{ X0, INTOARCERE[1], X1, INTOARCERE[2] + 2.5 },
	{ CAPAT, -MARGINE, X1, INTOARCERE[2] },
	{ 296, -64, 348, -50 }, -- parcarea de pietriș de lângă start
}
local SUB_TRIBUNE = {}
for _, x in TRIBUNE do
	table.insert(SUB_TRIBUNE, { x - 26, -44, x + 26, -24 })
	table.insert(SUB_TRIBUNE, { x - 26, 52, x + 26, 72 })
end

local function distanta(lista: { { number } }, x: number, z: number): number
	local d = math.huge
	for _, r in lista do
		local dx = math.max(r[1] - x, 0, x - r[3])
		local dz = math.max(r[2] - z, 0, z - r[4])
		d = math.min(d, math.sqrt(dx * dx + dz * dz))
	end
	return d
end

-- Aceleași mici denivelări ca în Lume (zona plată a pistei), dar drept sub asfalt și sub tribune.
local function teren()
	local X_MIN, X_MAX, Z_MIN, Z_MAX = 296, 1044, -68, 76
	local JOS, SUS = -6, 2 -- celule: de la -24 la 8 studs
	local straturi = SUS - JOS
	local nx, nz = (X_MAX - X_MIN) / 4, (Z_MAX - Z_MIN) / 4
	for ix0 = 0, nx - 1, 16 do
		local cate = math.min(16, nx - ix0)
		local materiale, ocupare = {}, {}
		for ix = 1, cate do
			local matX, ocX = table.create(straturi), table.create(straturi)
			for iy = 1, straturi do
				matX[iy], ocX[iy] = table.create(nz, M.Air), table.create(nz, 0)
			end
			for iz = 1, nz do
				local x, z = X_MIN + (ix0 + ix - 0.5) * 4, Z_MIN + (iz - 0.5) * 4
				local n2 = math.noise(x / 23, z / 23, 8.9)
				local drum = distanta(ASFALTAT, x, z)
				local plat = math.min(drum, distanta(SUB_TRIBUNE, x, z))
				local h = n2 * 0.6 * math.clamp(plat / 6, 0, 1)
				local material = if drum < 3 or n2 > 0.32 then M.Ground else M.Grass
				for iy = 1, straturi do
					local plin = math.clamp((h - (JOS + iy - 1) * 4) / 4, 0, 1)
					if plin > 0 then
						matX[iy][iz], ocX[iy][iz] = material, plin
					end
				end
			end
			materiale[ix], ocupare[ix] = matX, ocX
		end
		local jos = Vector3.new(X_MIN + ix0 * 4, JOS * 4, Z_MIN)
		local sus = Vector3.new(X_MIN + (ix0 + cate) * 4, SUS * 4, Z_MAX)
		T:WriteVoxels(Region3.new(jos, sus), 4, materiale, ocupare)
		task.wait()
	end
end

-- ===== Asfaltul și marcajele =====

local function petice(x1: number, z1: number, x2: number, z2: number, cate: number)
	for _ = 1, cate do
		local lx = rng:NextNumber(4, 12)
		local lz = rng:NextNumber(1.5, math.min(5, z2 - z1 - 1))
		local cx = rng:NextNumber(x1 + lx / 2, x2 - lx / 2)
		local cz = rng:NextNumber(z1 + lz / 2, z2 - lz / 2)
		local p = placa(grup("Marcaje"), "Petic", cx - lx / 2, cz - lz / 2, cx + lx / 2, cz + lz / 2, DRUM + 0.06, 0.04, PETIC, M.Basalt, true)
		p.Transparency = 0.25
	end
end

local function fisuri(x1: number, z1: number, x2: number, z2: number, cate: number)
	for _ = 1, cate do
		local l = rng:NextNumber(2, 5)
		local cx = rng:NextNumber(x1 + 3, x2 - 3)
		local cz = rng:NextNumber(z1 + 1.2, z2 - 1.2)
		local cf = CFrame.new(cx, DRUM + 0.02, cz) * CFrame.Angles(0, rng:NextNumber(-0.35, 0.35), 0)
		local p = part(grup("Marcaje"), "Fisura", Vector3.new(l, 0.04, rng:NextNumber(0.12, 0.25)), cf, Color3.fromRGB(46, 44, 42), M.SmoothPlastic, true)
		p.Transparency = 0.2
	end
end

local function asfalt()
	local g = grup("Asfalt")
	-- Benzile și mijlocul dintre ele: asfalt bun și închis (Granite arată ca asfaltul neted).
	local placi = {
		placa(g, "Banda1", X0, BANDA[1][1], CAPAT, BANDA[1][2], DRUM, 1, ASFALT_BUN, M.Granite),
		placa(g, "Mijloc", X0, BANDA[1][2], CAPAT, BANDA[2][1], DRUM, 1, ASFALT_BUN, M.Granite),
		placa(g, "Banda2", X0, BANDA[2][1], CAPAT, BANDA[2][2], DRUM, 1, ASFALT_BUN, M.Granite),
		-- Marginile, întoarcerea și drumul de întoarcere: asfaltul vechi și crăpat al orașului.
		placa(g, "MargineNord", X0, -MARGINE, CAPAT, BANDA[1][1], DRUM, 1, ASFALT_VECHI, M.Basalt),
		placa(g, "MargineSud", X0, BANDA[2][2], CAPAT, MARGINE, DRUM, 1, ASFALT_VECHI, M.Basalt),
		placa(g, "Intoarcere", CAPAT, -MARGINE, X1, INTOARCERE[2], DRUM, 1, ASFALT_VECHI, M.Basalt),
		placa(g, "DrumIntoarcere", START, INTOARCERE[1], CAPAT, INTOARCERE[2], DRUM, 1, ASFALT_VECHI, M.Basalt),
		placa(g, "Legatura", X0, MARGINE, START, INTOARCERE[2], DRUM, 1, ASFALT_VECHI, M.Basalt),
		-- Pietriș pe marginile drumului de întoarcere (Asphalt = pietrișul din MaterialService).
		placa(g, "Pietris", START, INTOARCERE[1] - 2.5, CAPAT, INTOARCERE[1], DRUM - 0.12, 1, PIETRIS, M.Asphalt),
		placa(g, "Pietris", X0, INTOARCERE[2], X1, INTOARCERE[2] + 2.5, DRUM - 0.12, 1, PIETRIS, M.Asphalt),
	}
	for _, p in placi do
		p.CastShadow = false
	end
	petice(X0, -MARGINE, CAPAT, BANDA[1][1], 10)
	petice(X0, BANDA[2][2], CAPAT, MARGINE, 10)
	petice(START, INTOARCERE[1], CAPAT, INTOARCERE[2], 12)
	fisuri(X0, -MARGINE, CAPAT, BANDA[1][1], 18)
	fisuri(X0, BANDA[2][2], CAPAT, MARGINE, 18)
	fisuri(START, INTOARCERE[1], CAPAT, INTOARCERE[2], 12)
end

local function linii()
	local g = grup("Marcaje")
	local lung = CAPAT - START
	-- Linii albe șterse pe marginile benzilor, linie albastră pe mijloc.
	for _, z in { BANDA[1][1], BANDA[1][2], BANDA[2][1], BANDA[2][2] } do
		local p = part(g, "LinieAlba", Vector3.new(lung, 0.04, 0.4), CFrame.new(START + lung / 2, DRUM + 0.02, z), ALB, M.SmoothPlastic, true)
		p.Transparency = 0.35
	end
	part(g, "LinieAlbastra", Vector3.new(lung, 0.04, 0.6), CFrame.new(START + lung / 2, DRUM + 0.02, 0), ALBASTRU, M.SmoothPlastic, true).Transparency = 0.25
	for i, b in BANDA do
		local cz, lat = (b[1] + b[2]) / 2, b[2] - b[1]
		part(g, "LinieStart", Vector3.new(0.6, 0.04, lat), CFrame.new(START, DRUM + 0.03, cz), ALB, M.SmoothPlastic, true).Transparency = 0.1
		part(g, "LiniePregatire", Vector3.new(0.3, 0.04, lat), CFrame.new(START - 6, DRUM + 0.03, cz), ALB, M.SmoothPlastic, true).Transparency = 0.4
		-- Numărul benzii, vopsit pe asfalt, citit de șofer (care se uită spre +X).
		local numar = part(g, "NumarBanda", Vector3.new(7, 0.04, 7), CFrame.new(START - 13, DRUM + 0.02, cz) * CFrame.Angles(0, math.pi, 0), ALB, M.SmoothPlastic, true)
		numar.Transparency = 1
		eticheta(gui(numar, Enum.NormalId.Top, false), "Text", tostring(i), UDim2.new(), UDim2.fromScale(1, 1), ALB, Enum.Font.Bangers, 0.35)
	end
	-- Linia de sosire, în carouri de 2 x 2, peste toată pista: fundal alb și pătrate negre.
	-- Ambele opace: cu transparență, fundalul se desenează uneori peste pătratele mai îndepărtate.
	part(g, "LinieSosire", Vector3.new(4, 0.04, 2 * MARGINE), CFrame.new(SOSIRE, DRUM + 0.03, 0), ALB, M.SmoothPlastic, true)
	for i = 0, MARGINE - 1 do
		local x = SOSIRE + (if i % 2 == 0 then -1 else 1)
		part(g, "Carou", Vector3.new(2, 0.04, 2), CFrame.new(x, DRUM + 0.05, -MARGINE + 1 + i * 2), Color3.fromRGB(34, 34, 34), M.SmoothPlastic, true)
	end
end

-- Urme de cauciuc: pete de burnout în spatele liniei, apoi urme care se șterg spre sosire,
-- și câteva urme de frânare după sosire. Petele care se suprapun stau la înălțimi diferite
-- (fără pâlpâit).
local function cauciuc()
	local g = grup("Cauciuc")
	local function urma(nume: string, marime: Vector3, cf: CFrame, transparenta: number, sus: number)
		local p = part(g, nume, marime, cf + Vector3.new(0, sus, 0), CAUCIUC, M.SmoothPlastic, true)
		p.Transparency = transparenta
	end
	for _, b in BANDA do
		local cz = (b[1] + b[2]) / 2
		for k = 1, 5 do
			urma("Burnout", Vector3.new(rng:NextNumber(4, 7), 0.04, rng:NextNumber(2, 4)), CFrame.new(rng:NextNumber(X0 + 5, START - 3), DRUM, cz + rng:NextNumber(-3, 3)) * CFrame.Angles(0, rng:NextNumber(-0.8, 0.8), 0), rng:NextNumber(0.55, 0.72), 0.04 + k * 0.02)
		end
		for _, dz in { -2.6, 2.6 } do
			local x = START - 3
			for _, s in { { 40, 0.35 }, { 50, 0.5 }, { 70, 0.65 }, { 90, 0.8 } } do
				urma("Urma", Vector3.new(s[1], 0.04, 1.4), CFrame.new(x + s[1] / 2, DRUM, cz + dz + rng:NextNumber(-0.15, 0.15)), s[2], 0.15)
				x += s[1]
			end
			urma("UrmaFrana", Vector3.new(rng:NextNumber(40, 70), 0.04, 1.3), CFrame.new(rng:NextNumber(820, 880), DRUM, cz + dz) * CFrame.Angles(0, rng:NextNumber(-0.02, 0.02), 0), 0.6, 0.15)
		end
	end
end

-- ===== Ziduri, semafor, portaluri =====

-- Ziduri de beton din bucăți de 20 de studs, puțin strâmbe și pătate.
local function ziduri()
	local g = grup("Ziduri")
	for _, z in { -ZID, ZID } do
		local x = 352
		while x < CAPAT - 1 do
			local l = math.min(20, CAPAT - x)
			local nuanta = BETON:Lerp(Color3.fromRGB(120, 112, 100), rng:NextNumber(0, 0.5))
			part(g, "Zid", Vector3.new(l - 0.4, 2.8, 1.6), CFrame.new(x + l / 2, DRUM - 0.2 + 1.4, z) * CFrame.Angles(0, rng:NextNumber(-0.004, 0.004), 0), nuanta, M.Concrete)
			x += l
		end
	end
end

-- Semaforul de drag („pomul”), între benzi, cu fața spre șoferi (-X), cam la înălțimea ochilor
-- (mai sus ar acoperi panoul portalului). Becurile sunt stinse;
-- le aprinde mai târziu scriptul cursei, după nume: Banda1_Galben1, Banda2_Verde etc.
local function semafor()
	local g = model("SemaforDrag", pista)
	local x = START + 2
	local baza = CFrame.lookAt(Vector3.new(x, DRUM, 0), Vector3.new(x - 10, DRUM, 0)) -- +X local = nord = banda 1
	part(g, "Soclu", Vector3.new(1.6, 0.6, 1.6), baza * CFrame.new(0, 0.3, 0), BETON, M.Concrete)
	local stalp = part(g, "Stalp", Vector3.new(2.4, 0.5, 0.5), baza * CFrame.new(0, 1.8, 0) * CFrame.Angles(0, 0, math.pi / 2), FIER, M.CorrodedMetal)
	stalp.Shape = Enum.PartType.Cylinder
	part(g, "Carcasa", Vector3.new(1.9, 5.8, 0.7), baza * CFrame.new(0, 5.7, 0), Color3.fromRGB(38, 36, 34), M.CorrodedMetal)
	part(g, "Capac", Vector3.new(2.3, 0.2, 1.2), baza * CFrame.new(0, 8.7, -0.2), FIER, M.CorrodedMetal, true)
	local becuri = {
		{ "PreStage", 11.1, 0.45, Color3.fromRGB(170, 166, 140) },
		{ "Stage", 10.5, 0.45, Color3.fromRGB(170, 166, 140) },
		{ "Galben1", 9.75, 0.65, Color3.fromRGB(128, 90, 34) },
		{ "Galben2", 8.95, 0.65, Color3.fromRGB(128, 90, 34) },
		{ "Galben3", 8.15, 0.65, Color3.fromRGB(128, 90, 34) },
		{ "Verde", 7.35, 0.65, Color3.fromRGB(44, 96, 52) },
		{ "Rosu", 6.55, 0.65, Color3.fromRGB(112, 40, 34) },
	}
	for banda, lx in { 0.48, -0.48 } do
		for _, b in becuri do
			local bec = part(g, "Banda" .. banda .. "_" .. b[1], Vector3.new(0.2, b[3], b[3]), baza * CFrame.new(lx, b[2] - 3, -0.38) * CFrame.Angles(0, math.pi / 2, 0), b[4], M.SmoothPlastic, true)
			bec.Shape = Enum.PartType.Cylinder
			bec.Reflectance = 0.15
		end
	end
end

-- Portal de fier peste pistă, cu panou spre șoferii care vin (-X). Panoul stă sus, ca
-- semaforul de drag să nu-i acopere textul când privești de la start.
local function portal(nume: string, x: number, text: string, sosire: boolean)
	local g = model(nume, pista)
	local laturi = ZID + 1.6
	for _, z in { -laturi, laturi } do
		part(g, "Stalp", Vector3.new(0.9, 20.4, 0.9), CFrame.new(x, SOL + 9.8, z), FIER, M.CorrodedMetal)
	end
	part(g, "Grinda", Vector3.new(1, 1.04, 2 * laturi + 1), CFrame.new(x, SOL + 19.5, 0), FIER, M.CorrodedMetal)
	local fata = CFrame.lookAt(Vector3.new(x - 0.3, SOL + 16, 0), Vector3.new(x - 10, SOL + 16, 0))
	local panou = part(g, "Panou", Vector3.new(26, 5, 0.4), fata, if sosire then Color3.fromRGB(196, 190, 176) else PANOU, M.CorrodedMetal)
	if sosire then
		textPe(panou, "SOSIRE", Color3.fromRGB(34, 32, 30), 0.1)
		-- Câte un rând de carouri deasupra și dedesubt.
		for _, y in { 3, -3 } do
			local rand = part(g, "Carouri", Vector3.new(26, 1, 0.3), fata * CFrame.new(0, y, 0), Color3.fromRGB(196, 190, 176), M.SmoothPlastic, true)
			carouri(rand, Enum.NormalId.Front, 26, 1)
		end
	else
		textPe(panou, text, CREM, 0.2)
	end
end

-- Panouri cu sferturile distanței, pe partea de nord, după zid.
local function panouriDistanta()
	local g = grup("Decor")
	for i, text in { "1/4", "1/2", "3/4" } do
		local x = START + i * (SOSIRE - START) / 4
		part(g, "StalpDistanta", Vector3.new(0.4, 6, 0.4), CFrame.new(x, SOL + 2.7, -ZID - 2.2), FIER, M.CorrodedMetal)
		local panou = part(g, "PanouDistanta", Vector3.new(4, 2.6, 0.2), CFrame.lookAt(Vector3.new(x - 0.25, SOL + 5, -ZID - 2.2), Vector3.new(x - 10, SOL + 5, -ZID - 2.2)), PANOU, M.CorrodedMetal, true)
		textPe(panou, text, CREM, 0.2)
	end
end

-- ===== Tribune, panoul de timp, reflectoare =====

-- Tribună de metal ruginit. cf = mijlocul marginii din față, pe sol; fața (spre pistă) = -Z,
-- rândurile urcă spre +Z. Treptele și băncile au coliziune (se poate urca și sta pe ele).
local function tribuna(cf: CFrame, L: number)
	local g = model("Tribuna", grup("Tribune"))
	local RANDURI, TREAPTA, ADANC = 6, 1.1, 2.4
	for i = 1, RANDURI do
		local y = 0.9 + (i - 1) * TREAPTA
		local z = (i - 1) * ADANC
		part(g, "Treapta", Vector3.new(L, 0.2, 1.2), cf * CFrame.new(0, y, z + 0.6), RUGINA:Lerp(FIER, rng:NextNumber(0, 0.6)), M.CorrodedMetal)
		part(g, "Banca", Vector3.new(L, 0.25, 1.1), cf * CFrame.new(0, y + TREAPTA, z + 1.8), TABLA:Lerp(RUGINA, rng:NextNumber(0, 0.35)), M.CorrodedMetal)
		part(g, "Contratreapta", Vector3.new(L - 0.04, TREAPTA, 0.15), cf * CFrame.new(0, y + TREAPTA / 2, z + 1.25), FIER, M.CorrodedMetal, true)
	end
	local inalt = 0.9 + RANDURI * TREAPTA
	local spate = RANDURI * ADANC
	local n = math.floor(L / 12)
	for k = 0, n do
		local x = -L / 2 + 0.3 + k * (L - 0.6) / n
		part(g, "StalpSpate", Vector3.new(0.35, inalt + 3.6, 0.35), cf * CFrame.new(x, (inalt + 3.6) / 2 - 0.4, spate), FIER, M.CorrodedMetal)
		part(g, "StalpFata", Vector3.new(0.35, 1.38, 0.35), cf * CFrame.new(x, 0.29, 0.3), FIER, M.CorrodedMetal)
		local a, b = Vector3.new(x, 0.5, 0.3), Vector3.new(x, inalt - 0.3, spate)
		part(g, "Grinda", Vector3.new(0.3, 0.5, (b - a).Magnitude), cf * CFrame.lookAt((a + b) / 2, b), FIER, M.CorrodedMetal, true)
	end
	for _, y in { inalt + 1.6, inalt + 3 } do
		part(g, "Balustrada", Vector3.new(L, 0.22, 0.22), cf * CFrame.new(0, y, spate), FIER, M.CorrodedMetal, true)
	end
	for _, x in { -L / 2, L / 2 } do
		local a, b = Vector3.new(x, 3.2, 0.3), Vector3.new(x, inalt + 3, spate)
		part(g, "BalustradaLaterala", Vector3.new(0.22, 0.22, (b - a).Magnitude), cf * CFrame.lookAt((a + b) / 2, b), FIER, M.CorrodedMetal, true)
	end
end

-- Panoul mare de timp: două coloane (banda 1 și banda 2), cu timpul și viteza. Deocamdată
-- arată liniuțe; scriptul cursei va scrie în TimpBanda1/2 și VitezaBanda1/2.
local function panouTimp(p: Vector3, spre: Vector3)
	local g = model("PanouTimp", pista)
	local baza = CFrame.lookAt(p, Vector3.new(spre.X, p.Y, spre.Z))
	for _, x in { -9, 9 } do
		part(g, "Picior", Vector3.new(0.8, 10, 0.8), baza * CFrame.new(x, 4.7, 0.4), FIER, M.CorrodedMetal)
	end
	part(g, "Rama", Vector3.new(26, 11, 1), baza * CFrame.new(0, 14.5, 0.3), Color3.fromRGB(64, 58, 52), M.CorrodedMetal)
	local titlu = part(g, "Titlu", Vector3.new(12, 2.2, 0.4), baza * CFrame.new(0, 21.1, 0.3), PANOU, M.CorrodedMetal, true)
	textPe(titlu, "TIMPI", CREM, 0.2)
	local ecran = part(g, "Ecran", Vector3.new(24.6, 9.6, 0.1), baza * CFrame.new(0, 14.5, -0.25), Color3.fromRGB(18, 18, 18), M.SmoothPlastic, true)
	local s = gui(ecran, Enum.NormalId.Front, true)
	local separator = Instance.new("Frame")
	separator.BorderSizePixel = 0
	separator.BackgroundColor3 = Color3.fromRGB(60, 56, 50)
	separator.Position = UDim2.fromScale(0.497, 0.04)
	separator.Size = UDim2.fromScale(0.006, 0.92)
	separator.Parent = s
	for banda = 1, 2 do
		local x = (banda - 1) * 0.5
		eticheta(s, "Eticheta" .. banda, "BANDA " .. banda, UDim2.fromScale(x + 0.05, 0.04), UDim2.fromScale(0.4, 0.2), CREM, Enum.Font.Bangers, 0.25)
		eticheta(s, "TimpBanda" .. banda, "-.---", UDim2.fromScale(x + 0.04, 0.27), UDim2.fromScale(0.42, 0.36), AMBRA, Enum.Font.Arcade, 0.1)
		eticheta(s, "VitezaBanda" .. banda, "--- km/h", UDim2.fromScale(x + 0.08, 0.68), UDim2.fromScale(0.34, 0.24), AMBRA, Enum.Font.Arcade, 0.2)
	end
end

-- Stâlp de reflectoare (stinse, e după-amiază), cu becurile întoarse spre pistă.
local function reflector(x: number, z: number)
	local g = model("Reflector", grup("Decor"))
	local stalp = part(g, "Stalp", Vector3.new(24, 0.9, 0.9), CFrame.new(x, SOL + 11.6, z) * CFrame.Angles(0, 0, math.pi / 2), FIER, M.CorrodedMetal)
	stalp.Shape = Enum.PartType.Cylinder
	part(g, "Bara", Vector3.new(8, 0.4, 0.4), CFrame.new(x, SOL + 23, z - 0.6), FIER, M.CorrodedMetal, true)
	for _, dx in { -3, -1, 1, 3 } do
		local pos = Vector3.new(x + dx, SOL + 23.9, z - 0.9)
		local cf = CFrame.lookAt(pos, Vector3.new(x + dx, DRUM, 0))
		part(g, "Lampa", Vector3.new(1.6, 1.2, 0.8), cf, Color3.fromRGB(70, 66, 60), M.CorrodedMetal, true)
		part(g, "Geam", Vector3.new(1.3, 0.9, 0.05), cf * CFrame.new(0, 0, -0.42), Color3.fromRGB(196, 192, 178), M.Glass, true)
	end
end

local function decor()
	local g = grup("Decor")
	-- Cabina de control lângă start, epave, butoaie și cauciucuri.
	piesa(g, "Birou", CFrame.lookAt(Vector3.new(330, SOL - 0.1, -34), Vector3.new(330, SOL - 0.1, 0)))
	piesa(g, "Duba", CFrame.new(412, SOL - 0.1, 62) * CFrame.Angles(0, math.rad(-80), 0))
	for i = 1, 4 do
		piesa(g, "Butoi", CFrame.new(322 + i * 3.4, SOL - 0.05, -24.5) * CFrame.Angles(0, rng:NextNumber(0, 6), 0))
	end
	for _, p in { { 400, -28 }, { 334, 37 }, { 698, -26 }, { 762, -26 } } do
		piesa(g, "Cauciucuri", CFrame.new(p[1], SOL - 0.05, p[2]) * CFrame.Angles(0, rng:NextNumber(0, 6), 0))
	end
	-- La capătul pistei: un zid de cauciucuri, ca mașinile să nu iasă în câmp.
	for z = -19, INTOARCERE[2] - 2, 4.2 do
		piesa(g, "Cauciucuri", CFrame.new(X1 + 2.2, SOL - 0.05, z) * CFrame.Angles(0, rng:NextNumber(0, 6), 0))
	end
	-- Panouri de reclamă în spatele tribunelor și coșuri de gunoi.
	piesa(g, "PanouReclama", CFrame.lookAt(Vector3.new(680, SOL - 0.1, -50), Vector3.new(680, SOL - 0.1, 0)))
	piesa(g, "PanouReclama", CFrame.lookAt(Vector3.new(420, SOL - 0.1, 76), Vector3.new(420, SOL - 0.1, 0)))
	for _, x in TRIBUNE do
		piesa(g, "Cos", CFrame.lookAt(Vector3.new(x + 27.5, SOL - 0.05, -25), Vector3.new(x + 27.5, SOL - 0.05, 0)))
		piesa(g, "Cos", CFrame.lookAt(Vector3.new(x - 27.5, SOL - 0.05, 53), Vector3.new(x - 27.5, SOL - 0.05, 0)))
	end
	for _, x in { 440, 580, 880, 960 } do
		reflector(x, 28)
	end
end

-- Împrejurimile: un gard vechi de sârmă pe trei laturi (spre oraș rămâne deschis), parcarea
-- de pietriș cu mașini vechi lângă start și câțiva copaci uscați în afara gardului.
local function imprejurimi()
	local g = grup("Imprejurimi")
	local NORD, SUD, EST, VEST = -68, 84, 1040, 300
	local function gard(a: Vector3, b: Vector3)
		local lung = (b - a).Magnitude
		local n = math.ceil(lung / 16)
		for i = 0, n do
			local p = a:Lerp(b, i / n)
			local cf = CFrame.new(p.X, SOL + 1.7, p.Z) * CFrame.Angles(rng:NextNumber(-0.06, 0.06), 0, rng:NextNumber(-0.06, 0.06))
			part(g, "StalpGard", Vector3.new(0.3, 5, 0.3), cf, FIER, M.CorrodedMetal)
		end
		for _, y in { 1.5, 3.1, 4.0 } do
			part(g, "Sarma", Vector3.new(0.1, 0.1, lung), CFrame.lookAt((a + b) / 2 + Vector3.new(0, SOL - 0.8 + y, 0), b + Vector3.new(0, SOL - 0.8 + y, 0)), RUGINA, M.CorrodedMetal, true)
		end
	end
	gard(Vector3.new(VEST, 0, NORD), Vector3.new(EST, 0, NORD))
	gard(Vector3.new(VEST, 0, SUD), Vector3.new(EST, 0, SUD))
	gard(Vector3.new(EST, 0, NORD), Vector3.new(EST, 0, SUD))
	-- Parcarea: pietriș și mașini vechi, puțin strâmbe.
	placa(g, "Parcare", 296, -64, 348, -50, DRUM - 0.12, 1, PIETRIS, M.Asphalt).CastShadow = false
	for i, nume in { "Epava1", "Epava4", "Epava3", "Turtita", "Epava5" } do
		piesa(g, nume, CFrame.new(292 + i * 10, SOL - 0.05, -57) * CFrame.Angles(0, math.rad(rng:NextNumber(-8, 8)), 0))
	end
	-- Copaci uscați în afara gardului.
	for _ = 1, 14 do
		local x = rng:NextNumber(380, 1020)
		local z = if rng:NextNumber() < 0.5 then rng:NextNumber(-88, -74) else rng:NextNumber(92, 108)
		piesa(g, "Copac", CFrame.new(x, SOL - 0.8, z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.35, 0.55))
	end
end

-- ===== Marcaje =====

local function punct(nume: string, marime: Vector3, cf: CFrame)
	local p = part(grup("Marcaje"), nume, marime, cf, Color3.fromRGB(80, 160, 255), M.SmoothPlastic, true)
	p.Transparency = 1
	p:SetAttribute("Punct", true)
end

local function marcaje()
	for i, b in BANDA do
		local cz = (b[1] + b[2]) / 2
		-- Ca LocParcare: 9 lat, 15 lung, cu fața (-Z local) spre sosire.
		punct("StartBanda" .. i, Vector3.new(9, 1, 15), CFrame.lookAt(Vector3.new(START - 8, DRUM + 0.5, cz), Vector3.new(START, DRUM + 0.5, cz)))
	end
	punct("Sosire", Vector3.new(2 * MARGINE, 12, 1), CFrame.lookAt(Vector3.new(SOSIRE, DRUM + 6, 0), Vector3.new(SOSIRE + 10, DRUM + 6, 0)))
end

function Pista.Construieste(): string
	rng = Random.new(1320)
	grupuri = {}
	local vechi = workspace:FindFirstChild("Pista")
	if vechi then
		vechi:Destroy()
	end
	pista = Instance.new("Model")
	pista.Name = "Pista"

	teren()
	asfalt()
	linii()
	cauciuc()
	ziduri()
	semafor()
	portal("PortalStart", 352, "PISTA DE DRAG", false)
	portal("PortalSosire", SOSIRE, "SOSIRE", true)
	panouriDistanta()
	for _, x in TRIBUNE do
		tribuna(CFrame.lookAt(Vector3.new(x, SOL - 0.2, -25), Vector3.new(x, SOL - 0.2, 0)), 48)
		tribuna(CFrame.lookAt(Vector3.new(x, SOL - 0.2, 53), Vector3.new(x, SOL - 0.2, 0)), 48)
	end
	panouTimp(Vector3.new(790, SOL - 0.3, 62), Vector3.new(740, 0, 0))
	decor()
	imprejurimi()
	marcaje()
	require(script.Parent.FaraIarba).SubDrumuri(pista) -- fără iarbă prin pietriș și parcare

	pista.Parent = workspace
	local nr = 0
	for _, o in pista:GetDescendants() do
		if o:IsA("BasePart") then
			nr += 1
		end
	end
	return string.format("Pista e gata: %d piese.", nr)
end

return Pista
