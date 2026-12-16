-- Oras (ModuleScript) – pus în ServerStorage → UnelteHarti
-- Construiește orașul mic și vechi din jurul pieței: străzi de asfalt crăpat și peticit,
-- marcaje șterse, trotuare, curți, clădiri vechi, stâlpi, semafoare (doar decor), piața cu
-- sensul giratoriu și spawn-ul din piață. Rulezi în bara de comenzi, cu jocul oprit, DUPĂ Lume:
--
--   require(game.ServerStorage.UnelteHarti.Oras).Construieste()
--
-- ATENȚIE: rescrie modelul Workspace.Oras și terenul de sub oraș.
--
-- Schița (nordul e -Z): străzi nord–sud pe x = -200, -120, 0, 120, 200 și est–vest pe
-- z = -222 (centura), -120, 0, 120, 200. Bulevardele (x = 0 și z = 0) sunt mai late.
-- În mijloc: piața (64 x 64) cu sensul giratoriu în jur.

local ServerStorage = game:GetService("ServerStorage")

local M = Enum.Material
local T = workspace.Terrain
local Garaj = require(script.Parent.Garaj)

-- Înălțimi (terenul plat al orașului are suprafața la 2).
local SOL = 2
local DRUM = SOL + 0.2 -- fața asfaltului
local TROTUAR = DRUM + 0.5 -- bordura de 0.5 se urcă ușor și cu mașina
local PLATOU = TROTUAR + 0.2 -- piața e puțin mai sus decât trotuarul
local CURTE = 0.6 -- terenul din curți (scris), ajunge pe la 2.6, chiar sub trotuar

local BULEVARD, STRADA = 36, 28
local LAT_TROTUAR = 6
local PIATA = 32 -- jumătatea pieței
local SENS = 50 -- jumătatea pătratului cu sensul giratoriu
local LINII_X = { -200, -120, 0, 120, 200 } -- străzile nord–sud (x fix)
local LINII_Z = { -222, -120, 0, 120, 200 } -- străzile est–vest (z fix)

-- Culori: totul puțin decolorat.
local ASFALT = Color3.fromRGB(150, 145, 138)
local PETIC = Color3.fromRGB(112, 108, 103)
local ALB = Color3.fromRGB(206, 200, 184)
local GALBEN = Color3.fromRGB(196, 168, 92)
local PAVAJ = Color3.fromRGB(162, 156, 147)
local PAVAJ_PIATA = Color3.fromRGB(172, 160, 142)
local PIETRIS = Color3.fromRGB(150, 134, 112)

-- Clădirile și cât de des apar.
local CLADIRI = {
	{ "Bloc3", 3 },
	{ "Caramida2", 3 },
	{ "Magazin", 2 },
	{ "Birouri4", 2 },
	{ "Restaurant", 1 },
	{ "Hala", 1 },
	{ "Casa", 3 },
}
local EPAVE = { "Epava1", "Epava2", "Epava3", "Epava4", "Epava5", "Duba" }

local Oras = {}

local rng: Random
local oras: Model
local grupuri: { [string]: Folder }
local ocupat: { { number } } -- dreptunghiuri x1, z1, x2, z2 unde nu mai punem nimic
local nrCladiri = 0

local function latime(linie: number): number
	return if linie == 0 then BULEVARD else STRADA
end

local function grup(nume: string): Folder
	local g = grupuri[nume]
	if not g then
		g = Instance.new("Folder")
		g.Name = nume
		g.Parent = oras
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

-- Copie a unui model din ServerStorage.PieseHarti. cf = mijlocul bazei, fața = -Z.
local function piesa(parinte: Instance, nume: string, cf: CFrame, scara: number?): MeshPart
	local p = ServerStorage.PieseHarti[nume]:Clone() :: MeshPart
	if scara then
		p.Size *= scara
	end
	p.CFrame = cf * CFrame.new(0, p.Size.Y / 2, 0)
	p.Parent = parinte
	return p
end

-- Un dreptunghi plat (x1 < x2, z1 < z2) cu fața de sus la înălțimea dată.
local function placa(parinte: Instance, nume: string, x1: number, z1: number, x2: number, z2: number, sus: number, grosime: number, culoare: Color3, material: Enum.Material, mic: boolean?): Part
	return part(parinte, nume, Vector3.new(x2 - x1, grosime, z2 - z1), CFrame.new((x1 + x2) / 2, sus - grosime / 2, (z1 + z2) / 2), culoare, material, mic)
end

local function liber(x1: number, z1: number, x2: number, z2: number): boolean
	for _, o in ocupat do
		if x1 < o[3] and x2 > o[1] and z1 < o[4] and z2 > o[2] then
			return false
		end
	end
	return true
end

local function ocupa(x1: number, z1: number, x2: number, z2: number)
	table.insert(ocupat, { math.min(x1, x2), math.min(z1, z2), math.max(x1, x2), math.max(z1, z2) })
end

-- ===== Teren =====

-- Cvartalele: dreptunghiurile dintre străzi (x1, z1, x2, z2), fără trotuar.
local function cvartale(): { { number } }
	local lista = {}
	for i = 1, #LINII_X - 1 do
		for j = 1, #LINII_Z - 1 do
			local x1 = LINII_X[i] + latime(LINII_X[i]) / 2
			local x2 = LINII_X[i + 1] - latime(LINII_X[i + 1]) / 2
			local z1 = LINII_Z[j] + latime(LINII_Z[j]) / 2
			local z2 = LINII_Z[j + 1] - latime(LINII_Z[j + 1]) / 2
			table.insert(lista, { x1, z1, x2, z2 })
		end
	end
	return lista
end

-- E punctul în pătratul cu sensul giratoriu (plus trotuarul din jurul lui)?
local function inSens(x: number, z: number, margine: number): boolean
	return math.abs(x) < SENS + margine and math.abs(z) < SENS + margine
end

-- Curțile din interiorul cvartalelor sunt puțin mai sus decât drumul; restul e plat.
local function scrieTerenul(blocuri: { { number } })
	local MARGINE = 240
	local JOS, SUS = -6, 2 -- celule: de la -24 la 8 studs
	local straturi = SUS - JOS
	local n = MARGINE * 2 / 4
	local function inaltime(x: number, z: number): (number, Enum.Material)
		local zgomot = math.noise(x / 19, z / 19, 4.4)
		local material = if zgomot > 0.15 then M.Grass else M.Ground
		local lot = Garaj.Lot
		if x > lot[1] and x < lot[3] and z > lot[2] and z < lot[4] then
			material = M.Ground -- curtea garajului: fără iarbă care să iasă prin beton
		end
		for _, b in blocuri do
			if x > b[1] + 4 and x < b[3] - 4 and z > b[2] + 4 and z < b[4] - 4 and not inSens(x, z, 4) then
				return CURTE, material
			end
		end
		return 0, M.Ground
	end
	for ix0 = 0, n - 1, 16 do
		local materiale, ocupare = {}, {}
		for ix = 1, 16 do
			local matX, ocX = table.create(straturi), table.create(straturi)
			for iy = 1, straturi do
				matX[iy], ocX[iy] = table.create(n, M.Air), table.create(n, 0)
			end
			for iz = 1, n do
				local h, material = inaltime(-MARGINE + (ix0 + ix - 0.5) * 4, -MARGINE + (iz - 0.5) * 4)
				for iy = 1, straturi do
					local plin = math.clamp((h - (JOS + iy - 1) * 4) / 4, 0, 1)
					if plin > 0 then
						matX[iy][iz], ocX[iy][iz] = material, plin
					end
				end
			end
			materiale[ix], ocupare[ix] = matX, ocX
		end
		local jos = Vector3.new(-MARGINE + ix0 * 4, JOS * 4, -MARGINE)
		local sus = Vector3.new(-MARGINE + (ix0 + 16) * 4, SUS * 4, MARGINE)
		T:WriteVoxels(Region3.new(jos, sus), 4, materiale, ocupare)
		task.wait()
	end
end

-- ===== Străzi =====

-- Asfalt cu câteva petice mai închise, ca un drum vechi reparat de multe ori.
local function asfalt(x1: number, z1: number, x2: number, z2: number, petice: number)
	local p = placa(grup("Strazi"), "Asfalt", x1, z1, x2, z2, DRUM, 1, ASFALT, M.Basalt) -- Basalt = AsfaltCrapat
	p.CastShadow = false
	for _ = 1, petice do
		local lx = rng:NextNumber(4, 11)
		local lz = rng:NextNumber(3, 8)
		if x2 - x1 > lx + 2 and z2 - z1 > lz + 2 then
			local cx = rng:NextNumber(x1 + lx / 2 + 1, x2 - lx / 2 - 1)
			local cz = rng:NextNumber(z1 + lz / 2 + 1, z2 - lz / 2 - 1)
			local petic = placa(grup("Marcaje"), "Petic", cx - lx / 2, cz - lz / 2, cx + lx / 2, cz + lz / 2, DRUM + 0.03, 0.06, PETIC, M.Basalt, true)
			petic.Transparency = 0.25
		end
	end
end

-- Acostament de pietriș lângă un drum din afara orașului (Asphalt = pietrișul din MaterialService).
local function acostament(x1: number, z1: number, x2: number, z2: number)
	local p = placa(grup("Strazi"), "Pietris", x1, z1, x2, z2, DRUM - 0.12, 1, PIETRIS, M.Asphalt)
	p.CastShadow = false
end

-- O linie de marcaj (ștearsă). De-a lungul lui x sau z, între a și b.
local function linie(peX: boolean, fix: number, a: number, b: number, grosime: number, culoare: Color3, intrerupta: boolean)
	local pas, bucata = if intrerupta then 12 else b - a, if intrerupta then 5 else b - a
	local t = a
	while t + 0.5 < b do
		local capat = math.min(t + bucata, b)
		local m
		if peX then
			m = placa(grup("Marcaje"), "Linie", t, fix - grosime / 2, capat, fix + grosime / 2, DRUM + 0.05, 0.06, culoare, M.SmoothPlastic, true)
		else
			m = placa(grup("Marcaje"), "Linie", fix - grosime / 2, t, fix + grosime / 2, capat, DRUM + 0.05, 0.06, culoare, M.SmoothPlastic, true)
		end
		m.Transparency = 0.35
		t += pas
	end
end

-- Marcajele unui segment de stradă.
local function marcaje(peX: boolean, fix: number, a: number, b: number, lat: number)
	if lat == BULEVARD then
		linie(peX, fix - 0.4, a, b, 0.35, GALBEN, false)
		linie(peX, fix + 0.4, a, b, 0.35, GALBEN, false)
		linie(peX, fix - 9, a + 3, b, 0.4, ALB, true)
		linie(peX, fix + 9, a + 3, b, 0.4, ALB, true)
	else
		linie(peX, fix, a + 3, b, 0.4, ALB, true)
	end
end

-- Trecere de pietoni peste o stradă, chiar lângă intersecție.
local function zebra(peX: boolean, fix: number, inceput: number, sens: number, lat: number)
	local dungi = math.floor((lat - 2) / 4)
	for i = 0, dungi - 1 do
		local c = fix - (dungi - 1) * 2 + i * 4
		local a, b = inceput + sens * 1.5, inceput + sens * 5.5
		local m
		if peX then -- strada merge pe x: dungile sunt de-a lungul lui x
			m = placa(grup("Marcaje"), "Zebra", math.min(a, b), c - 1, math.max(a, b), c + 1, DRUM + 0.05, 0.06, ALB, M.SmoothPlastic, true)
		else
			m = placa(grup("Marcaje"), "Zebra", c - 1, math.min(a, b), c + 1, math.max(a, b), DRUM + 0.05, 0.06, ALB, M.SmoothPlastic, true)
		end
		m.Transparency = 0.3 + rng:NextNumber(0, 0.25) -- unele dungi sunt mai șterse
	end
end

-- Unde se termină un segment lângă intersecția cu linia `alta` (pătratul din mijloc e mai mare).
local function capat(linie: number, alta: number): number
	if linie == 0 and alta == 0 then
		return SENS
	end
	return latime(alta) / 2
end

-- Liniile nu trec peste zebre: fiecare linie se oprește cu 0.5 înainte de trecerea de pietoni.
-- O dungă de zebră contează dacă e la mai puțin de 2.1 de linie (golurile dintre dungi au 2).
local function taieLiniile()
	local marcaje = grup("Marcaje")
	local zebre = {}
	for _, z in marcaje:GetChildren() do
		if z.Name == "Zebra" then
			table.insert(zebre, z)
		end
	end
	for _, l in marcaje:GetChildren() do
		if l.Name == "Linie" and l:IsA("BasePart") then
			local peX = l.Size.X >= l.Size.Z
			local ax = if peX then Vector3.xAxis else Vector3.zAxis
			local px = if peX then Vector3.zAxis else Vector3.xAxis
			local lung = if peX then l.Size.X else l.Size.Z
			local lat = if peX then l.Size.Z else l.Size.X
			local c, p = l.Position:Dot(ax), l.Position:Dot(px)
			local bucati = { { c - lung / 2, c + lung / 2 } }
			for _, z in zebre do
				local zl = if peX then z.Size.X else z.Size.Z
				local zt = if peX then z.Size.Z else z.Size.X
				local zc, zp = z.Position:Dot(ax), z.Position:Dot(px)
				if math.abs(zp - p) - (zt + lat) / 2 < 2.1 then
					local t1, t2 = zc - zl / 2 - 0.5, zc + zl / 2 + 0.5
					local noi = {}
					for _, b in bucati do
						if b[2] <= t1 or b[1] >= t2 then
							table.insert(noi, b)
						else
							if b[1] < t1 then
								table.insert(noi, { b[1], t1 })
							end
							if b[2] > t2 then
								table.insert(noi, { t2, b[2] })
							end
						end
					end
					bucati = noi
				end
			end
			if #bucati ~= 1 or bucati[1][1] ~= c - lung / 2 or bucati[1][2] ~= c + lung / 2 then
				local prima = true
				for _, b in bucati do
					if b[2] - b[1] >= 2 then -- fără cioturi lângă zebră
						local bucata = if prima then l else l:Clone()
						local m = (b[1] + b[2]) / 2
						bucata.Size = if peX then Vector3.new(b[2] - b[1], l.Size.Y, l.Size.Z) else Vector3.new(l.Size.X, l.Size.Y, b[2] - b[1])
						bucata.Position = ax * m + px * p + Vector3.yAxis * l.Position.Y
						bucata.Parent = marcaje
						prima = false
					end
				end
				if prima then
					l:Destroy()
				end
			end
		end
	end
end

local function strazi()
	-- Străzile nord–sud.
	for _, x in LINII_X do
		local w = latime(x)
		for j = 1, #LINII_Z - 1 do
			local z1 = LINII_Z[j] + capat(x, LINII_Z[j])
			local z2 = LINII_Z[j + 1] - capat(x, LINII_Z[j + 1])
			asfalt(x - w / 2, z1, x + w / 2, z2, rng:NextInteger(1, 3))
			marcaje(false, x, z1, z2, w)
		end
	end
	-- Străzile est–vest.
	for _, z in LINII_Z do
		local w = latime(z)
		for i = 1, #LINII_X - 1 do
			local x1 = LINII_X[i] + capat(z, LINII_X[i])
			local x2 = LINII_X[i + 1] - capat(z, LINII_X[i + 1])
			asfalt(x1, z - w / 2, x2, z + w / 2, rng:NextInteger(1, 3))
			marcaje(true, z, x1, x2, w)
		end
	end
	-- Intersecțiile (fără marcaje), cu treceri de pietoni la cele din interior.
	for _, x in LINII_X do
		for _, z in LINII_Z do
			if not (x == 0 and z == 0) then
				local wx, wz = latime(x), latime(z)
				asfalt(x - wx / 2, z - wz / 2, x + wx / 2, z + wz / 2, rng:NextInteger(0, 1))
				if math.abs(x) <= 120 and z > -200 and z < 200 then
					zebra(false, x, z - wz / 2, -1, wx)
					zebra(false, x, z + wz / 2, 1, wx)
					zebra(true, z, x - wx / 2, -1, wz)
					zebra(true, z, x + wx / 2, 1, wz)
				end
			end
		end
	end
	-- Centura merge mai departe, spre cele două locuri de junkyard, apoi intră în ele.
	for _, s in { -1, 1 } do
		local x1, x2 = s * 214, s * 280
		asfalt(math.min(x1, x2), -236, math.max(x1, x2), -208, 2)
		marcaje(true, -222, math.min(x1, x2), math.max(x1, x2), STRADA)
		asfalt(s * 264 - 8, -244, s * 264 + 8, -236, 0)
		acostament(math.min(x1, x2), -238.5, math.max(x1, x2), -236)
		acostament(math.min(x1, x2), -208, math.max(x1, x2), -205.5)
		acostament(s * 264 - 10.5, -244, s * 264 - 8, -238.5)
		acostament(s * 264 + 8, -244, s * 264 + 10.5, -238.5)
	end
	-- Bulevardul spre pista de drag (pista vine în pasul 4).
	asfalt(214, -18, 320, 18, 3)
	marcaje(true, 0, 214, 320, BULEVARD)
	acostament(214, -20.5, 320, -18)
	acostament(214, 18, 320, 20.5)
	-- Pătratul cu sensul giratoriu din jurul pieței.
	asfalt(-SENS, -SENS, SENS, SENS, 4)
	for _, s in { -1, 1 } do
		zebra(true, 0, s * SENS, s, BULEVARD)
		zebra(false, 0, s * SENS, s, BULEVARD)
	end
	taieLiniile()
end

-- ===== Trotuare și clădiri =====

-- Fâșiile de trotuar ale unui cvartal și liniile din fața lor, unde vin clădirile.
-- Fiecare front: punctul de început, direcția de-a lungul, normala spre stradă și lungimea.
type Front = { Start: Vector3, Lungime: Vector3, Normala: Vector3, L: number }

local function trotuar(x1: number, z1: number, x2: number, z2: number)
	if x2 - x1 > 0.5 and z2 - z1 > 0.5 then
		local p = placa(grup("Trotuare"), "Trotuar", x1, z1, x2, z2, TROTUAR, 0.9, PAVAJ, M.Pavement)
		p.MaterialVariant = "TrotuarVechi"
		p.CastShadow = false
	end
end

local function front(lista: { Front }, x1: number, z1: number, x2: number, z2: number, normala: Vector3)
	-- Linia (x1, z1) → (x2, z2) e marginea interioară a trotuarului.
	local a, b = Vector3.new(x1, 0, z1), Vector3.new(x2, 0, z2)
	local d = b - a
	if d.Magnitude > 8 then
		table.insert(lista, { Start = a, Lungime = d.Unit, Normala = normala, L = d.Magnitude })
	end
end

local function cvartal(b: { number }, fronturi: { Front })
	local x1, z1, x2, z2 = b[1], b[2], b[3], b[4]
	local t = LAT_TROTUAR
	-- Cvartalele de lângă piață au colțul tăiat de sensul giratoriu.
	if math.min(math.abs(x1), math.abs(x2)) < SENS and math.min(math.abs(z1), math.abs(z2)) < SENS then
		local sx, sz = math.sign(x1 + x2), math.sign(z1 + z2)
		-- Coordonate „pozitive” (cadranul din dreapta-jos), apoi oglindite.
		local ax, bx = math.min(math.abs(x1), math.abs(x2)), math.max(math.abs(x1), math.abs(x2))
		local az, bz = math.min(math.abs(z1), math.abs(z2)), math.max(math.abs(z1), math.abs(z2))
		local function r(px1: number, pz1: number, px2: number, pz2: number)
			local qx1, qx2 = px1 * sx, px2 * sx
			local qz1, qz2 = pz1 * sz, pz2 * sz
			trotuar(math.min(qx1, qx2), math.min(qz1, qz2), math.max(qx1, qx2), math.max(qz1, qz2))
		end
		local function f(px1: number, pz1: number, px2: number, pz2: number, nx: number, nz: number)
			front(fronturi, px1 * sx, pz1 * sz, px2 * sx, pz2 * sz, Vector3.new(nx * sx, 0, nz * sz))
		end
		r(bx - t, az, bx, bz) -- spre strada din afară (x)
		r(ax, bz - t, bx - t, bz) -- spre strada din afară (z)
		r(ax, SENS + t, ax + t, bz - t) -- spre bulevardul x = 0
		r(SENS + t, az, bx - t, az + t) -- spre bulevardul z = 0
		r(ax, SENS, SENS + t, SENS + t) -- spre sensul giratoriu
		r(SENS, az, SENS + t, SENS)
		f(bx - t, bz - t, bx - t, az + t, 1, 0)
		f(bx - t, bz - t, ax + t, bz - t, 0, 1)
		f(ax + t, SENS + t, ax + t, bz - t, -1, 0)
		f(SENS + t, az + t, bx - t, az + t, 0, -1)
		f(ax + t, SENS + t, SENS + t, SENS + t, 0, -1)
		f(SENS + t, az + t, SENS + t, SENS + t, -1, 0)
		return
	end
	trotuar(x1, z1, x1 + t, z2)
	trotuar(x2 - t, z1, x2, z2)
	trotuar(x1 + t, z1, x2 - t, z1 + t)
	trotuar(x1 + t, z2 - t, x2 - t, z2)
	front(fronturi, x1 + t, z1 + t, x2 - t, z1 + t, Vector3.new(0, 0, -1))
	front(fronturi, x1 + t, z2 - t, x2 - t, z2 - t, Vector3.new(0, 0, 1))
	front(fronturi, x1 + t, z1 + t, x1 + t, z2 - t, Vector3.new(-1, 0, 0))
	front(fronturi, x2 - t, z1 + t, x2 - t, z2 - t, Vector3.new(1, 0, 0))
end

local function alegeCladirea(): string
	local total = 0
	for _, c in CLADIRI do
		total += c[2]
	end
	local r = rng:NextNumber(0, total)
	for _, c in CLADIRI do
		r -= c[2]
		if r <= 0 then
			return c[1]
		end
	end
	return CLADIRI[1][1]
end

-- Pune o clădire cu fața spre stradă. `centru` e pe linia trotuarului, în mijlocul fațadei.
local function cladire(nume: string, centru: Vector3, normala: Vector3, scara: number): boolean
	local marime = ServerStorage.PieseHarti[nume].Size * scara
	local lat, adanc = marime.X, marime.Z
	local mijloc = centru - normala * (adanc / 2 + 0.5)
	local hx = if math.abs(normala.X) > 0.5 then adanc / 2 else lat / 2
	local hz = if math.abs(normala.X) > 0.5 then lat / 2 else adanc / 2
	if not liber(mijloc.X - hx, mijloc.Z - hz, mijloc.X + hx, mijloc.Z + hz) then
		return false
	end
	ocupa(mijloc.X - hx - 1, mijloc.Z - hz - 1, mijloc.X + hx + 1, mijloc.Z + hz + 1)
	local baza = Vector3.new(mijloc.X, SOL + CURTE - 0.25, mijloc.Z)
	local c = piesa(grup("Cladiri"), nume, CFrame.lookAt(baza, baza + normala), scara)
	c.Name = nume
	nrCladiri += 1
	return true
end

local function umpleFront(f: Front)
	local t = rng:NextNumber(0, 4)
	while t < f.L - 8 do
		if rng:NextNumber() < 0.06 then
			t += rng:NextNumber(8, 14) -- un loc gol, ca să nu fie totul lipit
		else
			local nume = alegeCladirea()
			local scara = rng:NextNumber(1.15, 1.35)
			local lat = ServerStorage.PieseHarti[nume].Size.X * scara
			if t + lat > f.L then
				nume, scara = "Casa", 1.1
				lat = ServerStorage.PieseHarti[nume].Size.X * scara
			end
			if t + lat <= f.L and cladire(nume, f.Start + f.Lungime * (t + lat / 2), f.Normala, scara) then
				t += lat + rng:NextNumber(1, 5)
			else
				t += 2
			end
		end
	end
end

-- ===== Decor de stradă =====

-- Stâlpi, coșuri, hidranți și bănci pe marginea trotuarului dinspre stradă.
local function decorFront(f: Front)
	local margine = f.Start + f.Normala * (LAT_TROTUAR - 1.2) -- lângă bordură
	local t = rng:NextNumber(6, 20)
	while t < f.L - 4 do
		local p = margine + f.Lungime * t
		local cf = CFrame.lookAt(Vector3.new(p.X, TROTUAR, p.Z), Vector3.new(p.X, TROTUAR, p.Z) + f.Normala)
		piesa(grup("Decor"), "StalpOras", cf * CFrame.Angles(0, math.pi / 2, 0))
		local alt = rng:NextNumber()
		if alt < 0.25 then
			piesa(grup("Decor"), "Cos", cf * CFrame.new(2.5, 0, 0))
		elseif alt < 0.4 then
			piesa(grup("Decor"), "Hidrant", cf * CFrame.new(-2.5, 0, 0))
		elseif alt < 0.5 then
			piesa(grup("Decor"), "Banca", cf * CFrame.new(4, 0, 1.8) * CFrame.Angles(0, math.pi, 0)) -- pe trotuar, nu pe stradă
		end
		t += rng:NextNumber(44, 60)
	end
end

-- Semafor la colț, cu brațul peste strada nord–sud. sx, sz: colțul (sz = -sx).
local function semafor(x: number, z: number, sx: number, sz: number)
	local hx, hz = latime(x) / 2, latime(z) / 2
	local p = Vector3.new(x + sx * (hx + 1.6), TROTUAR, z + sz * (hz + 1.6))
	local cf = CFrame.lookAt(p, p + Vector3.new(0, 0, sz)) -- lămpile spre mașinile care vin
	local scara = 1.5
	local s = piesa(grup("Decor"), "Semafor", cf, scara)
	-- Coliziune doar pentru stâlp (brațul e deasupra drumului).
	local stalp = part(grup("Decor"), "Coliziune", Vector3.new(0.9, s.Size.Y, 0.9), cf * CFrame.new(-0.8 * scara, s.Size.Y / 2, 0), ASFALT, M.SmoothPlastic)
	stalp.Transparency = 1
	stalp.CastShadow = false
end

-- Indicator cu text (stâlpi + panou), cu fața spre `spre`.
local function indicator(p: Vector3, spre: Vector3, text: string)
	local model = Instance.new("Model")
	model.Name = "Indicator"
	local baza = CFrame.lookAt(p, p + spre)
	for _, x in { -4.5, 4.5 } do
		local c = part(model, "Stalp", Vector3.new(9, 0.5, 0.5), baza * CFrame.new(x, 4.5, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(96, 92, 88), M.CorrodedMetal)
		c.Shape = Enum.PartType.Cylinder
	end
	local panou = part(model, "Panou", Vector3.new(11, 3, 0.3), baza * CFrame.new(0, 7.4, -0.3), Color3.fromRGB(116, 74, 50), M.CorrodedMetal)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0.6
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.Bangers
	l.TextScaled = true
	l.TextColor3 = Color3.fromRGB(242, 206, 128)
	l.Text = text
	l.Parent = gui
	gui.Parent = panou
	model.Parent = grup("Decor")
end

-- Bariera „ÎNCHIS” de la capătul drumului spre fiecare loc de junkyard. ManagerHarti o ascunde
-- pe cea din locul în care e junkyard-ul deschis (atributul Loc: 1 = vest, 2 = est).
local function bariereJunkyard()
	local folder = grup("BariereJunkyard")
	for loc, s in { -1, 1 } do
		local x = s * 264
		local baza = CFrame.lookAt(Vector3.new(x, DRUM, -241), Vector3.new(x, DRUM, 0)) -- fața spre oraș
		local model = Instance.new("Model")
		model.Name = "Bariera" .. loc
		model:SetAttribute("Loc", loc)
		for _, bx in { -9, -3, 3, 9 } do
			piesa(model, "Bariera", baza * CFrame.new(bx, 0, 0))
		end
		for _, px in { -5, 5 } do
			part(model, "Stalp", Vector3.new(0.4, 7.6, 0.4), baza * CFrame.new(px, 3.8, 1.8), Color3.fromRGB(96, 92, 88), M.CorrodedMetal)
		end
		local panou = part(model, "Panou", Vector3.new(12, 3.2, 0.3), baza * CFrame.new(0, 6.4, 1.5), Color3.fromRGB(150, 36, 30), M.CorrodedMetal)
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.LightInfluence = 0.6
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 30
		local l = Instance.new("TextLabel")
		l.Size = UDim2.fromScale(1, 1)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.Bangers
		l.TextScaled = true
		l.TextColor3 = Color3.fromRGB(246, 236, 220)
		l.Text = "ÎNCHIS"
		l.Parent = gui
		gui.Parent = panou
		model.Parent = folder
	end
end

-- Pavajul pieței: aceeași textură ca trotuarul (TrotuarVechi), cu dale de 2,5 ori mai mici.
local function pavajPiata(): string
	local MS = game:GetService("MaterialService")
	if not MS:FindFirstChild("PavajPiata") then
		local trotuar = MS:FindFirstChild("TrotuarVechi", true)
		if trotuar then
			local pavaj = trotuar:Clone()
			pavaj.Name = "PavajPiata"
			pavaj.StudsPerTile = 4
			pavaj.Parent = MS
		end
	end
	return "PavajPiata"
end

local function piata()
	local g = grup("Piata")
	local p = placa(g, "Platou", -PIATA, -PIATA, PIATA, PIATA, PLATOU, 1.4, PAVAJ_PIATA, M.Pavement)
	p.MaterialVariant = pavajPiata()
	piesa(g, "Fantana", CFrame.new(0, PLATOU - 0.2, -8), 1.3)
	for _, c in { { -24, -24 }, { 24, -24 }, { -24, 24 }, { 24, 24 } } do
		piesa(g, "StalpOras", CFrame.new(c[1], PLATOU, c[2]))
		local copac = piesa(g, "Copac", CFrame.new(c[1] * 0.62, PLATOU - 0.6, c[2] * 0.62) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), 0.42)
		copac.CastShadow = false
	end
	-- Bănci în jurul fântânii, cu fața spre ea.
	for i = 0, 5 do
		local u = i / 6 * math.pi * 2 + 0.3
		local pos = Vector3.new(math.cos(u) * 15, PLATOU, -8 + math.sin(u) * 15)
		piesa(g, "Banca", CFrame.lookAt(pos, Vector3.new(0, PLATOU, -8)) * CFrame.Angles(0, math.pi, 0))
	end
	piesa(g, "Cos", CFrame.new(10, PLATOU, 26))
	piesa(g, "Cos", CFrame.new(-10, PLATOU, 26))
	-- Spawn-ul din piață. Îl pornește ManagerHarti doar când ConfigMasini.LocSpawn = "Piata".
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "SpawnPiata"
	spawn.Size = Vector3.new(16, 1, 12)
	spawn.CFrame = CFrame.new(0, PLATOU - 0.48, 20)
	spawn.Color = PAVAJ_PIATA
	spawn.Material = M.Pavement
	spawn.MaterialVariant = "PavajPiata"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Enabled = false
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = g
	indicator(Vector3.new(14, PLATOU, -30), Vector3.new(0, 0, 1), "JUNKYARD  ▲")
	indicator(Vector3.new(30, PLATOU, 12), Vector3.new(-1, 0, 0), "PISTA DE DRAG  ▶")
end

-- Mașini vechi parcate pe marginea străzilor mici.
local function parcate(cate: number)
	local puse, incercari = 0, 0
	while puse < cate and incercari < cate * 20 do
		incercari += 1
		local peX = rng:NextNumber() < 0.5
		local linii = if peX then { -120, 120, 200 } else { -200, -120, 120, 200 }
		local fix = linii[rng:NextInteger(1, #linii)]
		local a = rng:NextNumber(-180, 180)
		local partea = if rng:NextNumber() < 0.5 then -1 else 1
		local x, z
		if peX then
			x, z = a, fix + partea * (STRADA / 2 - 3.6)
		else
			x, z = fix + partea * (STRADA / 2 - 3.6), a
		end
		-- Nu în intersecții și nu peste altă mașină.
		local inIntersectie = false
		for _, lx in LINII_X do
			for _, lz in LINII_Z do
				if math.abs(x - lx) < latime(lx) / 2 + 10 and math.abs(z - lz) < latime(lz) / 2 + 10 then
					inIntersectie = true
				end
			end
		end
		if not inIntersectie and liber(x - 4, z - 4, x + 4, z + 4) then
			ocupa(x - 4, z - 7, x + 4, z + 7)
			local unghi = (if peX then math.pi / 2 else 0) + (if rng:NextNumber() < 0.5 then 0 else math.pi)
			local m = piesa(grup("Masini"), EPAVE[rng:NextInteger(1, #EPAVE)], CFrame.new(x, DRUM - 0.1, z) * CFrame.Angles(0, unghi + rng:NextNumber(-0.05, 0.05), 0))
			m.Name = "MasinaParcata"
			puse += 1
		end
	end
end

-- Copaci uscați în curți.
local function copaci(blocuri: { { number } })
	for _, b in blocuri do
		for _ = 1, 3 do
			local x = rng:NextNumber(b[1] + 10, b[3] - 10)
			local z = rng:NextNumber(b[2] + 10, b[4] - 10)
			if not inSens(x, z, 8) and liber(x - 3, z - 3, x + 3, z + 3) then
				ocupa(x - 3, z - 3, x + 3, z + 3)
				local c = piesa(grup("Decor"), "Copac", CFrame.new(x, SOL + CURTE - 0.6, z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.35, 0.55))
				c.CastShadow = false
			end
		end
	end
end

-- ===== Periferia =====

-- Înălțimea terenului (fără Part-uri).
local function sol(x: number, z: number): number
	local f = RaycastParams.new()
	f.FilterType = Enum.RaycastFilterType.Include
	f.FilterDescendantsInstances = { T }
	local r = workspace:Raycast(Vector3.new(x, 200, z), Vector3.new(0, -300, 0), f)
	return if r then r.Position.Y else SOL
end

-- Locurile din jurul orașului: nu în oraș, nu spre junkyard-uri și centură (nord), nu spre pistă (est).
local function inPeriferie(x: number, z: number, raza: number): boolean
	local m = math.max(math.abs(x), math.abs(z))
	if m - raza < 238 or m + raza > 400 or z + raza > 368 then
		return false
	end
	if z - raza < -200 then
		return false
	end
	return not (x + raza > 214 and z - raza < 164)
end

-- Case răzlețe cu gard de lemn în față și copaci uscați spre dealuri.
local function periferie(case: number, copaci: number)
	local g = grup("Periferie")
	local puse, incercari = 0, 0
	while puse < case and incercari < 600 do
		incercari += 1
		local x, z = rng:NextNumber(-400, 400), rng:NextNumber(-200, 368)
		if inPeriferie(x, z, 18) and liber(x - 18, z - 18, x + 18, z + 18) then
			local scara = rng:NextNumber(0.95, 1.15)
			local m = ServerStorage.PieseHarti.Casa.Size * scara
			local r = math.max(m.X, m.Z) / 2
			local h = { sol(x, z), sol(x - r, z - r), sol(x + r, z - r), sol(x - r, z + r), sol(x + r, z + r) }
			local jos, sus = math.min(table.unpack(h)), math.max(table.unpack(h))
			if sus - jos < 3.5 then
				ocupa(x - 18, z - 18, x + 18, z + 18)
				-- Cu fața spre oraș.
				local spre = if math.abs(x) > math.abs(z) then Vector3.new(-math.sign(x), 0, 0) else Vector3.new(0, 0, -math.sign(z))
				local baza = Vector3.new(x, sus - 0.2, z)
				local cf = CFrame.lookAt(baza, baza + spre)
				piesa(g, "Casa", cf, scara)
				-- Fundație de beton sub partea care ar rămâne în aer.
				if sus - jos > 0.4 then
					local inalt = sus - jos + 1
					part(g, "Fundatie", Vector3.new(m.X + 0.6, inalt, m.Z + 0.6), cf * CFrame.new(0, -inalt / 2 + 0.1, 0), Color3.fromRGB(150, 142, 130), M.Concrete)
				end
				-- Gard de lemn în fața curții, cu un gol la mijloc și câteva bucăți lipsă.
				for i = -3, 3 do
					if i ~= 0 and rng:NextNumber() > 0.15 then
						local p = cf * CFrame.new(i * 4.2, 0, -(m.Z / 2 + 6))
						piesa(g, "GardLemn", CFrame.new(p.X, sol(p.X, p.Z) - 0.3, p.Z) * cf.Rotation * CFrame.Angles(0, 0, rng:NextNumber(-0.07, 0.07)))
					end
				end
				puse += 1
			end
		end
	end
	local nr = 0
	incercari = 0
	while nr < copaci and incercari < 1500 do
		incercari += 1
		local x, z = rng:NextNumber(-400, 400), rng:NextNumber(-200, 368)
		if inPeriferie(x, z, 3) and liber(x - 3, z - 3, x + 3, z + 3) then
			ocupa(x - 3, z - 3, x + 3, z + 3)
			local c = piesa(g, "Copac", CFrame.new(x, sol(x, z) - 0.8, z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.35, 0.6))
			c.CastShadow = false
			nr += 1
		end
	end
end

function Oras.Construieste(): string
	rng = Random.new(2026)
	ocupat = {}
	grupuri = {}
	nrCladiri = 0
	local vechi = workspace:FindFirstChild("Oras")
	if vechi then
		vechi:Destroy()
	end
	oras = Instance.new("Model")
	oras.Name = "Oras"

	local blocuri = cvartale()
	scrieTerenul(blocuri)

	-- Lotul garajului (fațada vine la sfârșit, din modulul Garaj), cu fața spre strada x = 120.
	ocupa(table.unpack(Garaj.Lot))
	-- Benzinăria, la colțul bulevardului spre pistă.
	ocupa(140, 24, 186, 60)
	piesa(grup("Cladiri"), "Benzinarie", CFrame.lookAt(Vector3.new(160, SOL + CURTE - 0.25, 38), Vector3.new(160, SOL + CURTE - 0.25, 0)), 1.25)

	strazi()
	bariereJunkyard()
	task.wait()
	piata()

	local fronturi: { Front } = {}
	for _, b in blocuri do
		cvartal(b, fronturi)
	end
	for _, f in fronturi do
		umpleFront(f)
	end
	task.wait()
	for _, f in fronturi do
		decorFront(f)
	end
	-- Semafoare la cele 4 intersecții ale bulevardelor.
	for _, c in { { 0, -120 }, { 0, 120 }, { -120, 0 }, { 120, 0 } } do
		semafor(c[1], c[2], 1, -1)
		semafor(c[1], c[2], -1, 1)
	end
	parcate(12)
	copaci(blocuri)
	periferie(10, 45)
	Garaj.Fatada(oras)
	require(script.Parent.FaraIarba).SubDrumuri(oras) -- fără iarbă prin străzi și trotuare

	oras.Parent = workspace
	local nr = 0
	for _, o in oras:GetDescendants() do
		if o:IsA("BasePart") then
			nr += 1
		end
	end
	return string.format("Orașul e gata: %d piese, %d clădiri.", nr, nrCladiri)
end

return Oras
