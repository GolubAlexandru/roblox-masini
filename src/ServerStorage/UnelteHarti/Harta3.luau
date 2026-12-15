-- Harta3 (ModuleScript) – pus în ServerStorage → UnelteHarti
-- Construiește „Harta3_Depozit”: un hangar mare, ruginit și deschis, pe o curte de asfalt crăpat
-- și beton. 5 mașini de cumpărat stau în hangar, 9 afară, pe o parcare cu linii vopsite.
-- ATENȚIE: reconstruirea șterge modificările făcute de mână pe hartă.

local Comun = require(script.Parent.Comun)

local M = Enum.Material
local JUMATATE = 98 -- de la centru la gard

-- Hangarul: centrul podelei, lățimea (x), adâncimea (z), înălțimea la streașină și la creastă.
-- Gura hangarului e spre poartă (+Z).
local HANGAR_X, HANGAR_Z = 0, -40
local LATIME, ADANCIME, STREASINA, CREASTA = 64, 46, 15, 23

-- x, z, direcție (grade). În hangar: cu botul spre peretele din spate.
local LOCURI_HANGAR = { { -24, -40, 0 }, { -12, -40, 0 }, { 0, -40, 0 }, { 12, -40, 0 }, { 24, -40, 0 } }
-- Afară, în parcare: cu botul spre gard, cu spatele spre culoarul din mijloc.
local LOCURI_AFARA = {
	{ -78, 40, 180 }, { -67, 40, 180 }, { -56, 40, 180 }, { -45, 40, 180 }, { -34, 40, 180 },
	{ 34, 40, 180 }, { 45, 40, 180 }, { 56, 40, 180 }, { 67, 40, 180 },
}

-- x, z, mărime
local GRAMEZI = { { -80, 4, 0.9 }, { 78, 12, 0.9 }, { -68, 72, 0.85 }, { 68, 72, 0.85 }, { -78, -74, 1 }, { 74, -62, 0.9 } }

-- x, z, rază
local BALTI = { { 8, 60, 5 }, { -14, 22, 4 }, { 24, -6, 4 }, { -60, 14, 3.5 }, { 52, 22, 4 }, { -30, 64, 3 }, { -4, -80, 4 } }

local OTEL = Color3.fromRGB(70, 64, 60)
local RUGINA = Color3.fromRGB(150, 112, 88)
local LINIE = Color3.fromRGB(196, 178, 112)
local BETON = Color3.fromRGB(118, 114, 106) -- barierele (modelul e prea alb)

-- Înălțimea acoperișului (arc de cerc) la distanța x de mijloc.
local RAZA = ((LATIME / 2) ^ 2 + (CREASTA - STREASINA) ^ 2) / (2 * (CREASTA - STREASINA))
local CENTRU_ARC = CREASTA - RAZA
local function acoperis(x: number): number
	return CENTRU_ARC + math.sqrt(RAZA ^ 2 - x ^ 2)
end

-- Pământul: beton în hangar și în fața lui, asfalt crăpat în rest, cu pete de pământ și buruieni.
local function material(x: number, z: number, n1: number, n2: number): Enum.Material?
	if math.abs(x) <= LATIME / 2 + 4 and z >= HANGAR_Z - ADANCIME / 2 - 3 and z <= HANGAR_Z + ADANCIME / 2 + 3 then
		return M.Concrete
	end
	if math.abs(x) <= 44 and z > HANGAR_Z + ADANCIME / 2 and z <= 4 then
		return M.Concrete
	end
	-- Plăci de beton sub locurile de afară: asfaltul crăpat (Basalt) are suprafața puțin
	-- denivelată și roțile mașinilor ar pluti sau ar intra în pământ.
	if math.abs(x) >= 28 and math.abs(x) <= 84 and z >= 31 and z <= 49 then
		return M.Concrete
	end
	local margine = math.max(math.abs(x), math.abs(z))
	if margine > 90 + n2 * 6 then
		return if n1 + n2 > -0.1 then M.Grass else M.Ground
	end
	-- Doar câteva pete mici de pământ: fiecare margine între două materiale se vede ca un triunghi.
	if n1 + n2 * 0.7 > 0.85 then
		return M.Ground
	end
	return M.Basalt -- asfaltul crăpat (vezi Atmosfera)
end

-- ===== Hangarul =====

local function hangar(h, cf: CFrame)
	local r = h.Rng
	local grup = h:Grup("Hangar", "Utilaje")
	local unghi = math.asin((LATIME / 2) / RAZA) -- jumătate din arcul acoperișului
	local SEGMENTE = 12
	local pas = unghi * 2 / SEGMENTE
	local coarda = 2 * RAZA * math.sin(pas / 2)
	local linii = { -ADANCIME / 2, -ADANCIME / 4, 0, ADANCIME / 4, ADANCIME / 2 }

	-- Stâlpii și arcele de oțel.
	for _, z in linii do
		for _, s in { -1, 1 } do
			h:Part(grup, "Stalp", Vector3.new(1.1, STREASINA, 1.1), cf * CFrame.new(s * LATIME / 2, STREASINA / 2, z), OTEL, M.Metal)
			h:Part(grup, "Placa", Vector3.new(2, 0.3, 2), cf * CFrame.new(s * LATIME / 2, 0.1, z), OTEL, M.Metal, { Mic = true })
		end
		for i = 0, SEGMENTE - 1 do
			local u = -unghi + (i + 0.5) * pas
			local c = cf * CFrame.new(RAZA * math.sin(u), CENTRU_ARC + RAZA * math.cos(u) - 0.75, z) * CFrame.Angles(0, 0, -u)
			h:Part(grup, "Arc", Vector3.new(coarda + 0.1, 0.9, 0.6), c, OTEL, M.Metal, { Mic = true })
		end
	end
	for _, s in { -1, 1 } do
		h:Part(grup, "Grinda", Vector3.new(0.8, 0.8, ADANCIME + 1), cf * CFrame.new(s * LATIME / 2, STREASINA - 0.2, 0), OTEL, M.Metal, { Mic = true })
	end

	-- Acoperișul: table ondulate, câteva lipsă (se vede cerul prin ele) și câteva strâmbe.
	local BUCATI = 4
	local lung = ADANCIME / BUCATI
	for i = 0, SEGMENTE - 1 do
		local u = -unghi + (i + 0.5) * pas
		for k = 0, BUCATI - 1 do
			if r:NextNumber() < 0.09 then
				continue
			end
			local z = -ADANCIME / 2 + (k + 0.5) * lung
			local strimb = if r:NextNumber() < 0.15 then r:NextNumber(-0.06, 0.06) else 0
			local c = cf * CFrame.new(RAZA * math.sin(u), CENTRU_ARC + RAZA * math.cos(u) + 0.05, z) * CFrame.Angles(strimb, 0, -u + strimb)
			local nuanta = RUGINA:Lerp(Color3.fromRGB(120, 110, 100), r:NextNumber(0, 0.6))
			h:Tabla(grup, Vector3.new(coarda + 0.3, 0.25, lung + 0.4), c, nuanta)
		end
	end

	-- Pereții din lateral: între doi stâlpi, plini, pe jumătate sau aproape lipsă.
	for _, s in { -1, 1 } do
		for b = 1, 4 do
			local z = -ADANCIME / 2 + (b - 0.5) * ADANCIME / 4
			local c = cf * CFrame.new(s * (LATIME / 2 + 0.35), 0, z) * CFrame.Angles(0, math.pi / 2, 0)
			local fel = r:NextNumber()
			local inaltime = if fel < 0.55 then STREASINA - 0.4 elseif fel < 0.85 then r:NextNumber(6, 9) else 2.6
			h:Tabla(grup, Vector3.new(ADANCIME / 4 + 0.2, inaltime, 0.2), c * CFrame.new(0, inaltime / 2, 0), RUGINA:Lerp(OTEL, r:NextNumber(0, 0.4)))
			if fel >= 0.55 and fel < 0.85 and r:NextNumber() < 0.6 then
				-- O tablă căzută, sprijinită de perete.
				h:Tabla(grup, Vector3.new(5, 7, 0.2), c * CFrame.new(r:NextNumber(-3, 3), 3.2, 1.6) * CFrame.Angles(0.28, 0, r:NextNumber(-0.1, 0.1)), RUGINA)
			end
		end
	end

	-- Peretele din spate și frontonul de deasupra gurii hangarului.
	local LAT = 8
	for j = 0, LATIME / LAT - 1 do
		local xa, xb = -LATIME / 2 + j * LAT, -LATIME / 2 + (j + 1) * LAT
		local x = (xa + xb) / 2
		local sus = acoperis(math.max(math.abs(xa), math.abs(xb))) - 0.2
		-- Colțul teșit de deasupra urmează arcul acoperișului (partea înaltă e spre mijloc).
		local colt = acoperis(math.min(math.abs(xa), math.abs(xb))) - 0.2 - sus
		local intors = CFrame.Angles(0, if x < 0 then math.pi / 2 else -math.pi / 2, 0)
		for _, z in { -ADANCIME / 2 - 0.35, ADANCIME / 2 + 0.35 } do
			local spate = z < 0
			local jos = if spate then 0 else 13.4
			local inalt = sus - jos
			if spate and r:NextNumber() < 0.2 then
				inalt *= 0.72 -- tablă lipsă sus: intră lumina
			elseif colt > 0.05 then
				h:Tabla(grup, Vector3.new(0.2, colt, LAT + 0.1), cf * CFrame.new(x, sus + colt / 2, z) * intors, RUGINA:Lerp(OTEL, r:NextNumber(0, 0.5)), { Mic = true }, true)
			end
			if inalt > 0.5 then
				h:Tabla(grup, Vector3.new(LAT + 0.1, inalt, 0.2), cf * CFrame.new(x, jos + inalt / 2, z), RUGINA:Lerp(OTEL, r:NextNumber(0, 0.5)), if spate then nil else { Mic = true })
			end
		end
	end
	h:Part(grup, "Grinda", Vector3.new(LATIME + 1, 0.9, 0.9), cf * CFrame.new(0, 13.4, ADANCIME / 2), OTEL, M.Metal, { FaraUmbra = true })

	-- Firma „DEPOZIT” și ușa glisantă, trasă într-o parte.
	local firma = h:Part(grup, "Firma", Vector3.new(16, 3.2, 0.3), cf * CFrame.new(0, 17.6, ADANCIME / 2 + 0.7), Color3.fromRGB(78, 60, 48), M.CorrodedMetal, { Mic = true })
	h:Text(firma, Enum.NormalId.Back, "DEPOZIT", Color3.fromRGB(226, 204, 160))
	h:Part(grup, "Sina", Vector3.new(LATIME / 2 + 15, 0.4, 0.4), cf * CFrame.new(-LATIME / 4 - 7.5, 13.2, ADANCIME / 2 + 1.1), OTEL, M.Metal, { Mic = true })
	h:Tabla(grup, Vector3.new(14, 12.8, 0.25), cf * CFrame.new(-LATIME / 2 - 7.2, 6.5, ADANCIME / 2 + 1.1) * CFrame.Angles(0, 0, 0.015), Color3.fromRGB(140, 104, 80))

	-- Lămpile atârnate.
	for _, x in { -16, 0, 16 } do
		local c = cf * CFrame.new(x, 12.5, 0)
		local inalt = acoperis(math.abs(x)) - 13
		h:Part(grup, "Cablu", Vector3.new(0.12, inalt, 0.12), c * CFrame.new(0, inalt / 2 + 0.2, 0), Color3.fromRGB(34, 32, 31), M.Metal, { Mic = true })
		local lampa = h:Piesa(grup, "Lampa", c)
		lampa.CastShadow = false
		local lumina = Instance.new("PointLight")
		lumina.Brightness = 0.7
		lumina.Range = 26
		lumina.Color = Color3.fromRGB(255, 214, 160)
		lumina.Shadows = false
		lumina.Parent = lampa
	end

	-- Înăuntru: rafturi lângă peretele din spate, stivuitorul, macaraua de motoare, cauciucuri.
	for _, x in { -25, -15, 15, 25 } do
		h:Piesa(grup, "Raft", cf * CFrame.new(x + r:NextNumber(-0.3, 0.3), -0.1, -ADANCIME / 2 + 3) * CFrame.Angles(0, r:NextNumber(-0.03, 0.03), 0), nil, Color3.fromRGB(210, 196, 182))
	end
	h:Piesa(grup, "Stivuitor", cf * CFrame.new(7, -0.1, -13) * CFrame.Angles(0, math.rad(80), 0), nil, Color3.fromRGB(196, 176, 150))
	h:Piesa(grup, "Macarita", cf * CFrame.new(-7, -0.1, -14) * CFrame.Angles(0, math.rad(-25), 0), nil, Color3.fromRGB(200, 170, 150))
	for i, p in { { -3, -19 }, { 2, -19.5 }, { -29, 19 }, { 29, -16 } } do
		local c = cf * CFrame.new(p[1], -0.15, p[2]) * CFrame.Angles(0, i, 0)
		h:Piesa(grup, "Cauciucuri", c)
		if i <= 2 then
			h:Piesa(grup, "Cauciucuri", c * CFrame.new(0, 3.2, 0) * CFrame.Angles(0, 0.7, 0))
		end
	end
	for _, p in { { -29.5, -19 }, { -28.5, -16.5 }, { 29.5, 16 }, { 29.3, 13.6 } } do
		h:Piesa(grup, "Butoi", cf * CFrame.new(p[1], -0.15, p[2]) * CFrame.Angles(0, r:NextNumber(0, 6), 0), nil, Color3.fromRGB(240, 176, 120))
	end
	for n = 0, 2 do
		h:Piesa(grup, "Palet", cf * CFrame.new(-28, n * 0.74 - 0.1, 14) * CFrame.Angles(0, math.pi / 2 + r:NextNumber(-0.1, 0.1), 0))
	end
	-- Pete de ulei pe beton.
	for _ = 1, 7 do
		local c = cf * CFrame.new(r:NextNumber(-28, 28), 0.06, r:NextNumber(-18, 18))
		h:Cilindru(grup, "Pata", 0.05, r:NextNumber(2, 5), c, Color3.fromRGB(46, 42, 38), M.SmoothPlastic, { Mic = true, Transparenta = 0.35 })
	end
end

-- ===== Harta =====

local Harta3 = {}

function Harta3.Construieste(): number
	local h = Comun.Nou("Harta3_Depozit", 3)
	local r = h.Rng

	local drumuri = { { 0, 200, 0, HANGAR_Z + ADANCIME / 2, 16 }, { -86, 26, 86, 26, 12 } }
	local netede = {
		{ HANGAR_X, HANGAR_Z, 40 }, { 0, -6, 30 }, { 0, 84, 12 }, { -26, 86, 12 },
		{ 40, -82, 12 }, { -60, -40, 12 },
	}
	for _, l in LOCURI_AFARA do
		table.insert(netede, { l[1], l[2], 10 })
	end
	h:Teren({ Drumuri = drumuri, Netede = netede, Balti = BALTI, Plat = 0, Material = material, CuloareApa = Color3.fromRGB(44, 44, 42) })

	-- Gardul, poarta, spawn-ul și baraca (de data asta în stânga drumului).
	h:Gard(JUMATATE, 25)
	h:Poarta(h:Pe(0, JUMATATE))
	h:Spawn(h:Pe(0, 84))
	h:Baraca(h:Pe(-26, 86, -90))

	hangar(h, h:Pe(HANGAR_X, HANGAR_Z))
	for _, l in LOCURI_HANGAR do
		h:Loc(l[1], l[2], l[3])
	end
	h:OcupaZona(-LATIME / 2 - 4, HANGAR_Z - ADANCIME / 2 - 3, LATIME / 2 + 4, HANGAR_Z + ADANCIME / 2 + 1)
	h:OcupaZona(-LATIME / 2 - 16, HANGAR_Z + ADANCIME / 2 - 1, -LATIME / 2 + 1, HANGAR_Z + ADANCIME / 2 + 3) -- ușa

	-- Parcarea de afară: linii vopsite și câte o barieră de beton în fața fiecărei mașini.
	local parcare = h:Grup("Parcare", "Locuri")
	for _, l in LOCURI_AFARA do
		h:Loc(l[1], l[2], l[3])
		for _, s in { -1, 1 } do
			local x = l[1] + s * 5.5
			h:Part(parcare, "Linie", Vector3.new(0.3, 0.05, 15), CFrame.new(x, h:Sol(x, l[2]) + 0.03, l[2]), LINIE, M.SmoothPlastic, { Mic = true, Transparenta = 0.3 })
		end
		local b = h:Piesa(parcare, "Bariera", h:Pe(l[1] + r:NextNumber(-0.4, 0.4), l[2] + 10, r:NextNumber(-4, 4)) * CFrame.new(0, -0.15, 0), nil, BETON)
		b.Name = "Bariera"
		h:Ocupa(l[1], l[2] + 10, 3.5)
	end

	h:Presa(h:Pe(40, -82, 180))
	h:Macara(h:Pe(-60, -40, 45))
	for _, g in GRAMEZI do
		h:Gramada(g[1], g[2], g[3])
	end

	-- Containere stivuite lângă gardul din dreapta și în spatele hangarului.
	local CULORI = { Color3.fromRGB(196, 150, 128), Color3.fromRGB(235, 130, 84), Color3.fromRGB(150, 140, 122), Color3.fromRGB(140, 160, 170) }
	local function container(x: number, z: number, grade: number, cate: number)
		local grup = h:Grup("Containere", "Decor")
		for i = 0, cate - 1 do
			local c = h:Pe(x, z, grade + r:NextNumber(-2, 2)) * CFrame.new(r:NextNumber(-0.4, 0.4), i * 8.15 - 0.4, r:NextNumber(-0.4, 0.4))
			h:Piesa(grup, "ContainerUsor", c, nil, CULORI[r:NextInteger(1, #CULORI)])
		end
	end
	container(87, -12, 90, 2)
	container(87, -34, 90, 2)
	container(78, -23, 90, 1)
	container(-30, -89, 0, 2)
	h:OcupaZona(73, -46, 94, 0)
	h:OcupaZona(-42, -94, -18, -84)

	-- Stive de epave de-a lungul gardului.
	local function stive(lista: { { number } }, grade: number)
		for _, p in lista do
			h:Stiva(p[1], p[2], grade + r:NextNumber(-6, 6), r:NextInteger(2, 3))
			h:Ocupa(p[1], p[2], 6.5)
		end
	end
	local vest, spate, fata, est = {}, {}, {}, {}
	for _, z in { -56, -49, -42, -35, -28, -21, -14, 20, 27, 34, 41, 48, 55 } do
		table.insert(vest, { -90, z })
	end
	for _, x in { -60, -53, -12, -5, 2, 9, 58, 65 } do
		table.insert(spate, { x, -90 })
	end
	for _, x in { -90, -83, 83, 90 } do
		table.insert(fata, { x, 89 })
	end
	for _, z in { 30, 37, 44, 51, 58 } do
		table.insert(est, { 90, z })
	end
	stive(vest, 0)
	stive(est, 0)
	stive(spate, 90)
	stive(fata, 90)
	for _, x in { 48, 56, 64 } do
		h:Baloturi(x, -92, r:NextInteger(1, 3))
		h:Ocupa(x, -92, 4)
	end
	-- Rânduri de epave în spatele parcărilor și lângă hangar.
	for _, parte in { -1, 1 } do
		local x = 30
		while x < 79 do
			h:Stiva(parte * x, 58 + r:NextNumber(-0.6, 0.6), 90 + r:NextNumber(-5, 5), r:NextInteger(1, 3))
			x += r:NextNumber(6.8, 7.4)
		end
		h:OcupaZona(parte < 0 and -88 or 26, 52, parte < 0 and -26 or 88, 64)
		-- Un rând scurt între grămadă și culoar.
		for x2 = 41, 62, 7 do
			h:Stiva(parte * x2, 12 + r:NextNumber(-0.5, 0.5), 90 + r:NextNumber(-5, 5), r:NextInteger(1, 3))
		end
		h:OcupaZona(parte < 0 and -66 or 36, 7, parte < 0 and -36 or 66, 17)
	end
	for _, x in { 56 } do
		for z = -47, -12, 7 do
			if h:Liber(x, z, 3) then
				h:Stiva(x + r:NextNumber(-0.5, 0.5), z, 90 + r:NextNumber(-5, 5), r:NextInteger(1, 3))
				h:Ocupa(x, z, 3.5)
			end
		end
	end

	-- Bariere de beton pe marginea drumului, câteva mutate sau răsturnate.
	for i, p in { { -11, 64 }, { -11, 56 }, { 11, 66 }, { 11, 50 }, { -31, 4 }, { 30, 4 }, { -48, 60 } } do
		local grade = if i <= 4 then 90 else r:NextNumber(0, 180)
		local c = h:Pe(p[1], p[2], grade + r:NextNumber(-8, 8)) * CFrame.new(0, -0.15, 0)
		if i == 7 then
			c *= CFrame.new(0, 1, 0) * CFrame.Angles(0, 0, math.pi / 2) * CFrame.new(-1, 0, 0)
		end
		local b = h:Piesa("Decor", "Bariera", c, nil, BETON)
		b.Name = "Bariera"
		h:Ocupa(p[1], p[2], 3.5)
	end

	for _, l in { { -12, 62, 0 }, { 12, 30, 0 }, { -44, 2, 0 }, { 44, 2, 0 }, { -4, -72, 0 } } do
		h:Lumina(l[1], l[2], l[3])
	end

	-- Mijlocul curții, de o parte și de alta a drumului (drumul rămâne liber).
	local curte = h:Grup("Curte", "Decor")
	-- Camionul de tractare, tras lângă drum.
	h:Piesa(curte, "Remorcare", h:Pe(20, 42, 184) * CFrame.new(0, -0.2, 0), nil, Color3.fromRGB(205, 190, 176))
	h:Ocupa(20, 42, 8.5)
	-- Mașini fără roți, puse pe paleți.
	for _, p in { { -20, 42, 4 }, { -20, 11, 88 }, { 21, 11, 94 } } do
		h:Piesa(curte, "PePaleti", h:Pe(p[1], p[2], p[3] + r:NextNumber(-4, 4)) * CFrame.new(0, -0.1, 0), nil, h:Nuanta())
		h:Ocupa(p[1], p[2], 7)
	end
	-- Grămadă de piese aruncate: fiare, resturi, cauciucuri și butoaie.
	local gr = h:Pe(-21, 70, 30)
	h:Piesa(curte, "Gramada", gr * CFrame.new(0, -0.6, 0), Vector3.one * 0.42, Color3.fromRGB(146, 158, 146))
	h:Resturi(curte, gr * CFrame.new(4.8, 0, 2.5) * CFrame.Angles(0, 1.2, 0))
	h:Resturi(curte, gr * CFrame.new(-4.2, 0, -3.5) * CFrame.Angles(0, 2.5, 0))
	h:Piesa(curte, "Cauciucuri", gr * CFrame.new(5.5, -0.15, -4))
	h:Piesa(curte, "Butoi", gr * CFrame.new(-5.8, 1, 2.6) * CFrame.Angles(math.pi / 2, 0.4, 0) * CFrame.new(0, -1.2, 0), nil, Color3.fromRGB(240, 176, 120))
	h:Piesa(curte, "Butoi", gr * CFrame.new(-1.5, -0.15, 6), nil, h:Nuanta())
	h:Ocupa(-21, 70, 9)
	-- Stâlp de iluminat căzut: ciotul rămas în picioare, stâlpul și lămpile pe jos.
	local st = h:Pe(13, 72, r:NextNumber(-6, 6))
	h:Part(curte, "Baza", Vector3.new(1.6, 1, 1.6), st * CFrame.new(0, 0.2, 0), Color3.fromRGB(126, 120, 110), M.Concrete, { FaraUmbra = true })
	h:Part(curte, "Ciot", Vector3.new(0.45, 1.6, 0.4), st * CFrame.new(0, 1.4, 0) * CFrame.Angles(0, 0, -0.25), Color3.fromRGB(104, 100, 94), M.Metal, { Mic = true })
	h:Piesa(curte, "StalpLampa", st * CFrame.new(1.2, 0.45, 0) * CFrame.Angles(0, 0, -math.pi / 2 + 0.02))
	h:Part(curte, "Brat", Vector3.new(0.25, 0.25, 7.6), st * CFrame.new(22, 0.45, 0) * CFrame.Angles(0.15, 0, 0), Color3.fromRGB(96, 92, 88), M.Metal, { Mic = true })
	for _, s in { -1, 1 } do
		h:Piesa(curte, "Lampa", st * CFrame.new(22.3, 0.05, s * 4.2) * CFrame.Angles(0.1 * s, 0.3 * s, math.pi / 2.3))
	end
	h:Paleti(30, 66, 2)
	h:Ocupa(24, 72, 12)
	h:Ocupa(30, 66, 3)

	-- Drumul, culoarul din fața parcării și fâșia de lângă gard rămân libere.
	h:OcupaZona(-10, HANGAR_Z + ADANCIME / 2, 10, 98)
	h:OcupaZona(-86, 18, 86, 32)
	h:Imprastie(14, 2, 92, function(x, z)
		h:Cauciucuri(x, z)
	end)
	h:Imprastie(16, 1.6, 92, function(x, z)
		h:Butoi(x, z, r:NextNumber() < 0.3)
	end)
	h:Imprastie(10, 3, 92, function(x, z)
		h:Paleti(x, z, r:NextInteger(1, 4))
	end)
	h:Imprastie(8, 3.6, 92, function(x, z)
		h:Resturi("Decor", h:Pe(x, z, r:NextNumber(0, 360)))
	end)
	h:Copaci(22)

	return h:Gata()
end

return Harta3
