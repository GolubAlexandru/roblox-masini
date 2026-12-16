-- Harta4 (ModuleScript) – pus în ServerStorage → UnelteHarti
-- Construiește „Harta4_Deal”: un junkyard pe un deal, pe 3 niveluri (terase) cu 18 studs între ele,
-- legate de pante înierbate pline de epave aruncate și de un drum de pietriș care urcă pieziș.
-- Poarta e jos, presa și macaraua sus. Mașinile de cumpărat stau pe toate nivelurile; cele de
-- pe pantă au câte o platformă dreaptă, ținută de un zid din traverse de lemn.
-- ATENȚIE: reconstruirea șterge modificările făcute de mână pe hartă.

local Comun = require(script.Parent.Comun)

local M = Enum.Material
local JUMATATE = 98 -- de la centru la gard

-- Fiecare nivel e cu NIVEL studs mai sus decât cel de dinainte. Pantele dintre ele au LATIME_PANTA
-- studs pe Z, așa că nu trec de ~40° nicăieri: jucătorul poate urca pe oriunde, nu doar pe drum.
local NIVEL = 18
local LATIME_PANTA = 34
local PANTA1, PANTA2 = 34, -42 -- mijlocul pantelor (Z); nivelul 1 e spre poartă (+Z)

-- Platforme drepte în prima pantă: x1, z1, x2, z2 (înălțimea se calculează singură).
local POLITE = { { -76, 24, -48, 46 }, { 46, 24, 74, 46 } }

-- x, z, direcție (grade). Botul mașinii e spre -Z la 0 grade (spre deal).
local LOCURI = {
	-- Nivelul 1 (jos, lângă poartă)
	{ -72, 68, 0 }, { -60, 70, 0 }, { 46, 76, 0 }, { 58, 76, 0 }, { 70, 76, 0 },
	-- (primul loc e cu 2 studs mai în față, ca mașinile mari să nu atingă grămada din spate)
	-- Pe platformele din pantă
	{ -67, 34, 0 }, { -57, 34, 0 }, { 55, 34, 0 }, { 65, 34, 0 },
	-- Nivelul 2 (mijloc)
	{ 30, -8, 0 }, { 42, -8, 0 }, { -50, -4, 90 },
	-- Nivelul 3 (sus)
	{ -18.5, -78, 0 }, { -8, -78, 0 }, -- primul, puțin spre dreapta: în stânga e stiva de epave
}

-- x, z, mărime
local GRAMEZI = { { -78, 87, 0.8 }, { 26, 64, 0.85 }, { -74, -4, 0.9 }, { 72, -4, 0.9 }, { -78, -84, 0.9 }, { 64, -86, 0.9 } }

-- x, z, rază
local BALTI = { { 12, 74, 4 }, { -40, 62, 3.5 }, { 12, -4, 3.5 }, { 28, -70, 3.5 }, { -36, 86, 3 } }

-- Drumul de pietriș: drept de la poartă, apoi urcă pieziș pe fiecare pantă.
local DRUMURI = {
	{ 0, 200, 0, 58, 15 },
	{ 0, 58, -24, 4, 14 },
	{ -24, 4, -24, -16, 14 },
	{ -24, -16, 14, -70, 14 },
	{ 14, -70, 14, -88, 14 },
}

local function neted(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Mijlocul fiecărei pante la x: se unduiesc puțin, ca să nu fie perfect drepte.
local function muchie1(x: number): number
	return PANTA1 + 4 * math.noise(x / 45, 1.3, 4.1)
end
local function muchie2(x: number): number
	return PANTA2 + 4 * math.noise(x / 45, 7.7, 4.1)
end

-- O treaptă a dealului: 0 sub pantă, 1 deasupra ei.
local function treapta(z: number, centru: number): number
	return neted((centru + LATIME_PANTA / 2 - z) / LATIME_PANTA)
end

local function dealul(x: number, z: number): number
	return NIVEL * treapta(z, muchie1(x)) + NIVEL * treapta(z, muchie2(x))
end

-- Înălțimea fiecărei platforme: cât are dealul în mijlocul ei.
for _, p in POLITE do
	p[5] = math.floor(dealul((p[1] + p[3]) / 2, (p[2] + p[4]) / 2) + 0.5)
end

local function inaltime(x: number, z: number): number
	local h = dealul(x, z)
	for _, p in POLITE do
		-- Spre vale (+Z) marginea e un zid de traverse (coboară pe 4 studs); în rest coboară lin.
		local dx = math.max(p[1] - x, 0, x - p[3]) / 22
		local sus = math.max(p[2] - z, 0) / 22
		local jos = math.max(z - p[4], 0) / 4
		local w = 1 - neted(math.sqrt(dx * dx + sus * sus + jos * jos))
		h += (p[5] - h) * w
	end
	return h
end

-- Ce adăugăm noi peste terenul obișnuit. Dincolo de gard dealul se domolește încet.
local function relief(x: number, z: number): number
	local margine = math.max(math.abs(x), math.abs(z))
	return inaltime(x, z) * math.clamp(1 - (margine - 100) / 70, 0.3, 1)
end

-- Cât de înclinat e dealul într-un punct (1 = 45°).
local function panta(x: number, z: number): number
	local d = 2
	local gx = (inaltime(x + d, z) - inaltime(x - d, z)) / (2 * d)
	local gz = (inaltime(x, z + d) - inaltime(x, z - d)) / (2 * d)
	return math.sqrt(gx * gx + gz * gz)
end

-- Locurile drepte (unde pot sta stive, utilaje etc.): fără pantă pe o rază de `raza` studs.
local function plat(x: number, z: number, raza: number): boolean
	for _, p in { { 0, 0 }, { raza, 0 }, { -raza, 0 }, { 0, raza }, { 0, -raza } } do
		if panta(x + p[1], z + p[2]) > 0.06 then
			return false
		end
	end
	return true
end

local function laDrum(x: number, z: number): number
	local p = Vector2.new(x, z)
	local cel = math.huge
	for _, d in DRUMURI do
		local a, b = Vector2.new(d[1], d[2]), Vector2.new(d[3], d[4])
		local ab = b - a
		local t = math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1)
		cel = math.min(cel, (p - (a + ab * t)).Magnitude - d[5] / 2)
	end
	return cel
end

-- Pământul: pantele înierbate, terasele de pământ bătătorit, drumul de pietriș.
local function material(x: number, z: number, n1: number, n2: number): Enum.Material?
	if laDrum(x, z) < n2 * 2.5 then
		return nil -- drumul (pietrișul obișnuit)
	end
	local margine = math.max(math.abs(x), math.abs(z))
	if margine > 90 + n2 * 6 then
		return if n1 + n2 > -0.1 then M.Grass else M.Ground
	end
	if panta(x, z) > 0.14 then
		return if n1 + n2 * 0.8 > -0.2 then M.Grass else M.Ground
	end
	return nil
end

-- ===== Harta =====

local Harta4 = {}

function Harta4.Construieste(): number
	local h = Comun.Nou("Harta4_Deal", 4)
	h.Inclina = true -- decorul mărunt se culcă pe pante
	local r = h.Rng

	local netede = { { 0, 84, 12 }, { 26, 86, 12 }, { 46, -78, 12 }, { -48, -80, 14 } }
	for _, l in LOCURI do
		table.insert(netede, { l[1], l[2], 10 })
	end
	for _, g in GRAMEZI do
		table.insert(netede, { g[1], g[2], 10 })
	end
	h:Teren({ Drumuri = DRUMURI, Netede = netede, Balti = BALTI, Plat = 0.5, Relief = relief, Material = material })

	-- Drumul rămâne liber.
	for _, d in DRUMURI do
		local a, b = Vector2.new(d[1], math.min(d[2], 96)), Vector2.new(d[3], d[4])
		local n = math.ceil((b - a).Magnitude / 5)
		for i = 0, n do
			local p = a:Lerp(b, i / n)
			h:Ocupa(p.X, p.Y, d[5] / 2 + 1)
		end
	end

	-- Gardul urcă pe deal odată cu pământul.
	h:Gard(JUMATATE, 25, true)
	h:Poarta(h:Pe(0, JUMATATE))
	h:Spawn(h:Pe(0, 84))
	h:Baraca(h:Pe(26, 86, 90))

	-- Locurile de mașini. Sub platformele din pantă, câte un zid de sprijin din traverse de lemn.
	for _, l in LOCURI do
		h:Loc(l[1], l[2], l[3])
	end
	local SPRIJIN = Color3.fromRGB(92, 72, 56)
	for _, p in POLITE do
		local zid = h:Grup("ZidSprijin", "Decor")
		-- Zidul ține și „aripile” platformei, cât timp marginea e mai înaltă de 1 stud.
		local x = p[1] - 16
		while x < p[3] + 16 do
			local lung = 5
			local sus = h:Sol(x + lung / 2, p[4] - 0.5)
			local jos = h:Sol(x + lung / 2, p[4] + 4.5)
			local inalt = sus + 0.4 - (jos - 0.6)
			if sus - jos > 1 then
				h:Part(zid, "Traversa", Vector3.new(lung - 0.1, inalt, 0.8), CFrame.new(x + lung / 2, jos - 0.6 + inalt / 2, p[4] + 2) * CFrame.Angles(r:NextNumber(-0.03, 0.03), 0, 0), SPRIJIN, M.WoodPlanks)
			end
			x += lung
		end
		h:OcupaZona(p[1] - 16, p[2] - 3, p[3] + 16, p[4] + 6)
	end

	-- Utilajele stau sus, pe nivelul 3.
	h:Presa(h:Pe(46, -78, 180))
	h:Macara(h:Pe(-48, -80, 40))
	for _, g in GRAMEZI do
		h:Gramada(g[1], g[2], g[3])
	end
	local curte = h:Grup("Curte", "Decor")
	h:Piesa(curte, "Remorcare", h:Pe(30, -90, 4) * CFrame.new(0, -0.2, 0), nil, Color3.fromRGB(205, 190, 176))
	h:Ocupa(30, -90, 8.5)
	h:Piesa(curte, "Stivuitor", h:Pe(80, -72, 200))
	h:Ocupa(80, -72, 5)
	-- Mașini fără roți pe paleți.
	for _, p in { { 4, 8, 84 }, { 56, 6, 8 }, { -40, 80, 92 }, { -84, 64, 4 } } do
		if h:Liber(p[1], p[2], 6) then
			h:Piesa(curte, "PePaleti", h:Pe(p[1], p[2], p[3] + r:NextNumber(-4, 4)) * CFrame.new(0, -0.1, 0), nil, h:Nuanta())
			h:Ocupa(p[1], p[2], 7)
		end
	end

	-- Containere: pe nivelul 2 lângă gardul din dreapta și sus, în spate.
	local CULORI = { Color3.fromRGB(196, 150, 128), Color3.fromRGB(235, 130, 84), Color3.fromRGB(150, 140, 122), Color3.fromRGB(140, 160, 170) }
	local function container(x: number, z: number, grade: number, cate: number)
		local grup = h:Grup("Containere", "Decor")
		for i = 0, cate - 1 do
			local c = h:Pe(x, z, grade + r:NextNumber(-2, 2)) * CFrame.new(r:NextNumber(-0.4, 0.4), i * 8.15 - 0.4, r:NextNumber(-0.4, 0.4))
			h:Piesa(grup, "ContainerUsor", c, nil, CULORI[r:NextInteger(1, #CULORI)])
		end
	end
	container(88, -4, 90, 2)
	container(-30, -92, 0, 2)
	h:OcupaZona(81, -16, 95, 8)
	h:OcupaZona(-42, -96, -18, -86)

	-- Stive de epave: doar pe locurile drepte, ca să nu stea strâmb pe pantă. Stivele dintr-un
	-- rând stau lipite (verificăm doar cercurile), iar decorul nu intră în dreptunghiul lor.
	local function stiva(x: number, z: number, grade: number)
		if plat(x, z, 6) and h:Liber(x, z, 5, true) then
			h:Stiva(x, z, grade + r:NextNumber(-6, 6), r:NextInteger(2, 3))
			local lung = if grade == 90 then 3.5 else 7
			local lat = if grade == 90 then 7 else 3.5
			h:OcupaZona(x - lat, z - lung, x + lat, z + lung)
		end
	end
	-- Lângă gard, de jur împrejur.
	for z = -88, 88, 7 do
		stiva(-90, z, 0)
		stiva(90, z, 0)
	end
	for x = -88, 88, 7 do
		stiva(x, -90, 90)
	end
	for _, x in { -90, -83, -60, -53, -46, 48, 55, 62, 69, 76, 83, 90 } do
		stiva(x, 89, 90)
	end
	-- Rânduri de-a lungul teraselor: la piciorul și în vârful fiecărei pante, urmând curba ei.
	-- Din 7 în 7 lăsăm un gol, ca să se poată urca pe pantă și printre rânduri.
	local DEPARTE = LATIME_PANTA / 2 + 9
	local randuri = { { muchie1, DEPARTE }, { muchie1, -DEPARTE - 4 }, { muchie2, DEPARTE }, { muchie2, -DEPARTE }, { muchie2, -DEPARTE - 9 } }
	for _, muchie in randuri do
		local k = 0
		for x = -86, 86, 7 do
			if k % 7 < 5 then
				stiva(x, muchie[1](x) + muchie[2] + r:NextNumber(-0.6, 0.6), 90)
			end
			k += 1
		end
	end
	-- Un rând în plus în spatele parcării de jos și unul pe mijlocul nivelului 3.
	for z = 58, 88, 7.5 do
		stiva(-32, z, 0)
		stiva(34, z - 4, 0)
	end
	for x = -6, 30, 7.5 do
		stiva(x, -82, 90)
	end
	for _, x in { 60, 68, 76 } do
		if plat(x, -92, 4) and h:Liber(x, -92, 3) then
			h:Baloturi(x, -92, r:NextInteger(1, 3))
			h:Ocupa(x, -92, 4)
		end
	end

	-- Pe pante: epave aruncate, culcate pe iarbă, și grămăjoare de fiare.
	local aruncate = h:Grup("EpavePanta", "Decor")
	local puse, gramezi = 0, 0
	for _ = 1, 3000 do
		if puse >= 45 and gramezi >= 14 then
			break
		end
		local x, z = r:NextNumber(-88, 88), r:NextNumber(-88, 88)
		local p = panta(x, z)
		if p > 0.12 and p < 0.9 and h:Liber(x, z, 6) then
			if puse < 45 then
				h:Epava(aruncate, h:PeInclinat(x, z, r:NextNumber(0, 360)) * CFrame.new(0, -0.5, 0), r:NextNumber() < 0.3)
				puse += 1
			else
				local cf = h:PeInclinat(x, z, r:NextNumber(0, 360))
				h:Piesa(aruncate, "Gramada", cf * CFrame.new(0, -0.7, 0), Vector3.one * r:NextNumber(0.35, 0.5), Color3.fromRGB(146, 158, 146))
				h:Resturi(aruncate, cf * CFrame.new(3.5, 0, 1) * CFrame.Angles(0, r:NextNumber(0, 6), 0))
				gramezi += 1
			end
			h:Ocupa(x, z, 6.5)
		end
	end

	-- Bariere vechi de beton pe marginea de sus a pantelor.
	local BETON = Color3.fromRGB(118, 114, 106)
	for _, p in { { -10, 13 }, { 12, 13 }, { 32, 13 }, { -40, -63 }, { -4, -63 }, { 30, -63 } } do
		if h:Liber(p[1], p[2], 3) then
			local b = h:Piesa("Decor", "Bariera", h:PeInclinat(p[1], p[2], r:NextNumber(-10, 10)) * CFrame.new(0, -0.15, 0), nil, BETON)
			b.Name = "Bariera"
			h:Ocupa(p[1], p[2], 3.5)
		end
	end

	for _, l in { { 12, 66, 0 }, { -40, 58, 0 }, { -12, -4, 0 }, { 60, -66, 0 }, { 0, -84, 0 } } do
		h:Lumina(l[1], l[2], l[3])
	end

	-- Decor mărunt, pe tot dealul (pe pante se culcă pe pământ).
	h:Imprastie(26, 2, 92, function(x, z)
		h:Cauciucuri(x, z)
	end)
	h:Imprastie(22, 1.6, 92, function(x, z)
		h:Butoi(x, z, r:NextNumber() < 0.35)
	end)
	h:Imprastie(10, 3, 92, function(x, z)
		h:Paleti(x, z, r:NextInteger(1, 3))
	end)
	h:Imprastie(14, 3.6, 92, function(x, z)
		h:Resturi("Decor", h:PeInclinat(x, z, r:NextNumber(0, 360)))
	end)
	h:Copaci(24)

	return h:Gata()
end

return Harta4
