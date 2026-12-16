-- Harta2 (ModuleScript) – pus în ServerStorage → UnelteHarti
-- Construiește „Harta2_Labirint”: ziduri înalte de epave, baloturi, containere și tablă, cu multe
-- drumuri între ele. Mașinile de cumpărat sunt ascunse în nișe și pe culoare.
-- ATENȚIE: reconstruirea șterge modificările făcute de mână pe hartă.
--
-- Harta e o tablă de 9x9 celule de aproape 22 de studs. Între două celule vecine e ori un zid, ori o trecere.
-- Trecerile sunt alese la întâmplare, dar cu aceeași sămânță iese mereu același labirint.

local Comun = require(script.Parent.Comun)

local JUMATATE = 98 -- de la centru la gard
local N = 9 -- celule pe latură
local CELULA = JUMATATE * 2 / N -- studs
local NR_LOCURI = 14
local NR_NISE = 16 -- fundături scurte care rămân; restul primesc încă o ieșire
local BUCLE = 0 -- treceri în plus, ca să fie mai multe drumuri

-- Piețe fără ziduri: coloana și rândul din care încep, coloana și rândul în care se termină.
-- Rândul 1 e lângă poartă, coloana 1 e la stânga (x mic).
local PIETE = {
	{ 4, 1, 6, 1 }, -- intrarea: spawn și magazin
	{ 4, 5, 6, 5 }, -- centrul: macaraua, care se vede de peste tot
	{ 5, 9, 5, 9 }, -- în spate: presa
}
-- Celulele umplute cu grămezi de fiare (coloană, rând).
local GRAMEZI = { { 1, 1 }, { 9, 1 }, { 1, 9 }, { 9, 9 }, { 1, 5 }, { 9, 6 }, { 7, 7 } }

local VECINI = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

-- Locurile unde mașinile mari (mărite la Conducere, pasul 1) atingeau zidurile:
-- [număr loc] = { cât se mută înainte/înapoi (studs, -Z = înainte), cu câte grade se rotește }.
local CORECTII_LOCURI = {
	[1] = { -0.6, -3 },
	[2] = { -0.6, 2 },
	[4] = { -0.4, 2 },
	[6] = { -0.3, 4 },
	[7] = { -0.1, 5 },
	[8] = { -0.1, -3 },
	[11] = { -2, 1 },
	[12] = { -0.5, -2 },
}

local function centru(c: number, r: number): (number, number)
	return (c - (N + 1) / 2) * CELULA, ((N + 1) / 2 - r) * CELULA
end

local function id(c: number, r: number): number
	return (r - 1) * N + c
end

local function cheie(a: number, b: number): string
	return math.min(a, b) .. "-" .. math.max(a, b)
end

-- ===== Labirintul =====

-- Întoarce trecerile deschise și tipul fiecărei celule („Piata1”..., „Gramada” sau nil).
local function faLabirint(rng: Random)
	local tip: { [number]: string } = {}
	for i, p in PIETE do
		for c = p[1], p[3] do
			for r = p[2], p[4] do
				tip[id(c, r)] = "Piata" .. i
			end
		end
	end
	for _, g in GRAMEZI do
		tip[id(g[1], g[2])] = "Gramada"
	end

	local deschis: { [string]: boolean } = {}
	local margini = {}
	local grup = {}
	for i = 1, N * N do
		grup[i] = i
	end
	local function radacina(i: number): number
		while grup[i] ~= i do
			i = grup[i]
		end
		return i
	end
	local function deschide(a: number, b: number)
		deschis[cheie(a, b)] = true
		grup[radacina(a)] = radacina(b)
	end
	for r = 1, N do
		for c = 1, N do
			for _, v in { { 1, 0 }, { 0, 1 } } do
				local c2, r2 = c + v[1], r + v[2]
				if c2 <= N and r2 <= N then
					local a, b = id(c, r), id(c2, r2)
					if tip[a] and tip[a] == tip[b] and tip[a] ~= "Gramada" then
						deschide(a, b)
					elseif tip[a] ~= "Gramada" and tip[b] ~= "Gramada" then
						table.insert(margini, { a, b })
					end
				end
			end
		end
	end

	local function vecini(i: number): { number }
		local c, r = (i - 1) % N + 1, (i - 1) // N + 1
		local lista = {}
		for _, v in VECINI do
			local c2, r2 = c + v[1], r + v[2]
			if c2 >= 1 and c2 <= N and r2 >= 1 and r2 <= N then
				table.insert(lista, id(c2, r2))
			end
		end
		return lista
	end
	local function iesiri(i: number): { number }
		local lista = {}
		for _, j in vecini(i) do
			if deschis[cheie(i, j)] then
				table.insert(lista, j)
			end
		end
		return lista
	end

	-- Deschidem ziduri până când se poate ajunge oriunde (Kruskal).
	rng:Shuffle(margini)
	for _, m in margini do
		if radacina(m[1]) ~= radacina(m[2]) then
			deschide(m[1], m[2])
		end
	end

	-- Fiecare grămadă are o singură deschidere, spre un culoar.
	for i = 1, N * N do
		if tip[i] == "Gramada" then
			local bune = {}
			for _, j in vecini(i) do
				if tip[j] ~= "Gramada" then
					table.insert(bune, j)
				end
			end
			deschis[cheie(i, bune[rng:NextInteger(1, #bune)])] = true
		end
	end

	-- Păstrăm câteva fundături de o singură celulă (nișe). Celelalte primesc încă o ieșire.
	local nise: { number } = {}
	local function eNisa(i: number): boolean
		return table.find(nise, i) ~= nil
	end
	local celule = {}
	for i = 1, N * N do
		table.insert(celule, i)
	end
	rng:Shuffle(celule)
	for _, i in celule do
		local e = iesiri(i)
		if not tip[i] and #e == 1 then
			if #nise < NR_NISE and (tip[e[1]] or #iesiri(e[1]) >= 3) then
				table.insert(nise, i)
			else
				local bune = {}
				for _, j in vecini(i) do
					if not deschis[cheie(i, j)] and tip[j] ~= "Gramada" and not eNisa(j) then
						table.insert(bune, j)
					end
				end
				if #bune > 0 then
					deschide(i, bune[rng:NextInteger(1, #bune)])
				end
			end
		end
	end
	local puse = 0
	for _, m in margini do
		if puse < BUCLE and not deschis[cheie(m[1], m[2])] and not eNisa(m[1]) and not eNisa(m[2]) then
			deschide(m[1], m[2])
			puse += 1
		end
	end
	return deschis, tip, nise, iesiri
end

-- Alege locurile de mașini: întâi nișele, apoi celulele de culoar cele mai depărtate de cele alese.
local function alegeLocuri(tip, nise): { number }
	local alese = {}
	for _, i in nise do
		table.insert(alese, i)
	end
	local function distanta(a: number, b: number): number
		local dc, dr = (a - 1) % N - (b - 1) % N, (a - 1) // N - (b - 1) // N
		return math.sqrt(dc * dc + dr * dr)
	end
	while #alese < NR_LOCURI do
		local bun, departe = 0, -1
		for i = 1, N * N do
			if not tip[i] and not table.find(alese, i) then
				local d = math.huge
				for _, j in alese do
					d = math.min(d, distanta(i, j))
				end
				if d > departe then
					bun, departe = i, d
				end
			end
		end
		table.insert(alese, bun)
	end
	return alese
end

-- ===== Zidurile =====
-- Toate au lungimea unei celule, în lungul axei Z a lui `cf` (care e la sol, în mijlocul zidului).

-- Zid gata făcut din zeci de mașini strivite: un singur model, deci ușor pentru telefon.
local function zidMasini(h, grup, cf)
	local r = h.Rng
	local intors = if r:NextNumber() < 0.5 then math.pi / 2 else -math.pi / 2
	local nume = if r:NextNumber() < 0.5 then "Zid1" else "Zid2"
	local c = cf * CFrame.new(r:NextNumber(-0.3, 0.3), -0.5, 0) * CFrame.Angles(0, intors + r:NextNumber(-0.02, 0.02), 0)
	local nuanta = h:Nuanta():Lerp(if nume == "Zid1" then Color3.fromRGB(176, 112, 88) else Color3.fromRGB(150, 130, 112), 0.65)
	h:Piesa(grup, nume, c, Vector3.new(1, r:NextNumber(0.92, 1.12), 1), nuanta)
end

-- Două stive de epave cap la cap; cele turtite și cele întregi alternează.
local function zidEpave(h, grup, cf)
	local r = h.Rng
	for _, s in { -1, 1 } do
		local y = -0.7
		for _, turtita in { true, r:NextNumber() < 0.5, true, false } do
			local intors = if r:NextNumber() < 0.5 then math.pi else 0
			local c = cf * CFrame.new(r:NextNumber(-0.4, 0.4), y, s * 5.5 + r:NextNumber(-0.4, 0.4))
				* CFrame.Angles(r:NextNumber(-0.03, 0.03), intors + r:NextNumber(-0.08, 0.08), r:NextNumber(-0.05, 0.05))
			y += h:Epava(grup, c, turtita) - 0.5
		end
	end
end

local function coloanaBaloturi(h, grup, cf, cate: number)
	local r = h.Rng
	for i = 0, cate - 1 do
		local intors = if r:NextNumber() < 0.5 then math.pi else 0
		h:Piesa(grup, "Cub", cf * CFrame.new(r:NextNumber(-0.3, 0.3), i * 4.25 - 0.3, 0) * CFrame.Angles(0, intors + r:NextNumber(-0.08, 0.08), 0), nil, h:NuantaMaro())
	end
end

-- Două containere suprapuse.
local CULORI_CONTAINER = { Color3.fromRGB(196, 150, 128), Color3.fromRGB(235, 130, 84), Color3.fromRGB(230, 150, 100), Color3.fromRGB(150, 140, 122) }
local function zidContainere(h, grup, cf)
	local r = h.Rng
	for i = 0, 1 do
		local c = cf * CFrame.new(r:NextNumber(-0.4, 0.4), i * 8.15 - 0.4, r:NextNumber(-0.8, 0.8)) * CFrame.Angles(0, math.pi / 2 + r:NextNumber(-0.03, 0.03), 0)
		h:Piesa(grup, "ContainerUsor", c, nil, CULORI_CONTAINER[r:NextInteger(1, #CULORI_CONTAINER)])
	end
end

-- Baloturi în trepte, cu o epavă deasupra.
local function zidBaloturi(h, grup, cf)
	local r = h.Rng
	for i = 1, 4 do
		coloanaBaloturi(h, grup, cf * CFrame.new(0, 0, (i - 2.5) * 5.4), if i == 2 or i == 3 then 2 else r:NextInteger(2, 3))
	end
	h:Epava(grup, cf * CFrame.new(0, 7.8, 0) * CFrame.Angles(0, r:NextNumber(-0.1, 0.1), 0.04), false)
end

-- Perete înalt din table ruginite prinse pe stâlpi, cu resturi sprijinite de el.
local function zidTabla(h, grup, cf)
	local r = h.Rng
	for i = -2, 2 do
		h:StalpZid(grup, cf * CFrame.new(0, 0, i * CELULA / 4))
	end
	for i = 0, 3 do
		h:TablaZid(grup, cf * CFrame.new(r:NextNumber(-0.25, 0.25), 0, (i - 1.5) * CELULA / 4) * CFrame.Angles(0, math.pi / 2, r:NextNumber(-0.03, 0.03)), 5.8, r:NextNumber(9.5, 12))
	end
	for _, s in { -1, 1 } do
		local c = cf * CFrame.new(s * 2.4, 0, r:NextNumber(-7, 7))
		if r:NextNumber() < 0.5 then
			h:Epava(grup, c * CFrame.new(0, -0.6, 0) * CFrame.Angles(0, 0, s * 0.12), true)
		else
			h:Piesa(grup, "Cauciucuri", c * CFrame.new(-s * 0.3, -0.2, 0), nil, Color3.fromRGB(150, 146, 140))
			h:Piesa(grup, "Cauciucuri", c * CFrame.new(-s * 0.2, -0.4, 3.2), Vector3.one * 0.85, Color3.fromRGB(150, 146, 140))
		end
	end
end

-- Umple colțul dintre patru celule, unde se întâlnesc zidurile.
local function nod(h, cf)
	local r = h.Rng
	local grup = h:Grup("Nod", "Epave")
	local fel = r:NextNumber()
	if fel < 0.4 then
		coloanaBaloturi(h, grup, cf, r:NextInteger(2, 3))
	elseif fel < 0.75 then
		local y = -0.6
		for _ = 1, r:NextInteger(3, 4) do
			y += h:Epava(grup, cf * CFrame.new(0, y, 0) * CFrame.Angles(0, r:NextNumber(-0.25, 0.25), r:NextNumber(-0.04, 0.04)), true) - 0.45
		end
	else
		for i = 1, 3 do
			local c = cf * CFrame.Angles(0, i * 2.1, 0) * CFrame.new(0, -0.3, 1.9)
			h:Piesa(grup, "Cauciucuri", c, nil, Color3.fromRGB(150, 146, 140))
			if i < 3 then
				h:Piesa(grup, "Cauciucuri", c * CFrame.new(0, 4.1, 0) * CFrame.Angles(0.04, i, 0), nil, Color3.fromRGB(130, 126, 120))
			end
		end
	end
	h:Coliziune(grup, Vector3.new(5.4, 40, 5.4), cf * CFrame.new(0, 18, 0))
end

-- ===== Harta =====

local Harta2 = {}

function Harta2.Construieste(): number
	local h = Comun.Nou("Harta2_Labirint", 2)
	local r = h.Rng
	local deschis, tip, nise, iesiri = faLabirint(r)
	local locuri = alegeLocuri(tip, nise)

	-- Pietriș pe unde se trece, pământ drept la mașini și clădiri.
	local drumuri = { { 0, 200, 0, 84, 15 } }
	local netede = { { 0, 80, 14 }, { 25, 86, 10 }, { -12, 0, 10 }, { 10, 0, 12 }, { 0, -87, 11 } }
	for i = 1, N * N do
		local x, z = centru((i - 1) % N + 1, (i - 1) // N + 1)
		for _, j in iesiri(i) do
			if j > i and tip[i] ~= "Gramada" and tip[j] ~= "Gramada" then
				local x2, z2 = centru((j - 1) % N + 1, (j - 1) // N + 1)
				table.insert(drumuri, { x, z, x2, z2, 6 })
			end
		end
	end
	local balti = { { -23, 84, 4 } }
	local libere = {}
	for i = 1, N * N do
		local x, z = centru((i - 1) % N + 1, (i - 1) // N + 1)
		if table.find(locuri, i) then
			table.insert(netede, { x, z, 10 })
		elseif not tip[i] then
			table.insert(libere, i)
			if #libere % 3 == 0 and #balti < 11 then
				table.insert(balti, { x + r:NextNumber(-3, 3), z + r:NextNumber(-3, 3), r:NextNumber(3.5, 5) })
			end
		end
	end
	h:Teren({ Drumuri = drumuri, Netede = netede, Balti = balti })

	h:Gard(JUMATATE, 25)
	h:Poarta(h:Pe(0, JUMATATE))
	h:Spawn(h:Pe(0, 84))
	h:Baraca(h:Pe(25, 87, 90)) -- cu fața spre drum
	h:Presa(h:Pe(0, -88, 180))
	h:Macara(h:Pe(8, 0, 90))

	-- Mașinile: în lungul culoarului, puțin într-o parte, ca să se poată trece pe lângă ele.
	for _, i in locuri do
		local c, rand = (i - 1) % N + 1, (i - 1) // N + 1
		local x, z = centru(c, rand)
		local e = iesiri(i)
		local c2, r2 = (e[1] - 1) % N + 1, (e[1] - 1) // N + 1
		local dx, dz = c2 - c, rand - r2 -- spre prima ieșire
		local grade = math.deg(math.atan2(-dx, -dz)) + r:NextNumber(-7, 7)
		local lateral = if table.find(nise, i) then 0 else 1.2
		x, z = x + math.abs(dz) * lateral, z + math.abs(dx) * lateral
		local corectie = CORECTII_LOCURI[h.NrLocuri + 1]
		if corectie then
			local a = math.rad(grade)
			x, z = x + corectie[1] * math.sin(a), z + corectie[1] * math.cos(a)
			grade += corectie[2]
		end
		h:Loc(x, z, grade)
	end

	for _, g in GRAMEZI do
		local x, z = centru(g[1], g[2])
		h:Gramada(x, z, r:NextNumber(0.7, 0.76))
	end

	-- Zidurile dintre celulele care nu comunică.
	local ziduri = {}
	for rand = 1, N do
		for c = 1, N do
			local x, z = centru(c, rand)
			if c < N and not deschis[cheie(id(c, rand), id(c + 1, rand))] then
				table.insert(ziduri, { x + CELULA / 2, z, 0 })
			end
			if rand < N and not deschis[cheie(id(c, rand), id(c, rand + 1))] then
				table.insert(ziduri, { x, z - CELULA / 2, 90 })
			end
		end
	end
	r:Shuffle(ziduri)
	for nr, zid in ziduri do
		local grup = h:Grup("Zid", "Epave")
		local cf = h:Pe(zid[1], zid[2], zid[3])
		-- Din 10 ziduri: 5 de mașini strivite, 2 de containere, 1 de tablă, 1 de epave, 1 de baloturi.
		local fel = nr % 10
		local jumatate = CELULA / 2
		if fel < 5 then
			zidMasini(h, grup, cf)
		elseif fel < 7 then
			zidContainere(h, grup, cf)
		elseif fel == 7 then
			zidTabla(h, grup, cf)
		elseif fel == 8 then
			zidEpave(h, grup, cf)
		else
			zidBaloturi(h, grup, cf)
		end
		-- Bloc invizibil, ca jucătorii să nu sară peste zid și să nu se blocheze între epave.
		h:Coliziune(grup, Vector3.new(5.6, 40, CELULA - 0.5), cf * CFrame.new(0, 18, 0))
		if zid[3] == 0 then
			h:OcupaZona(zid[1] - 3.5, zid[2] - jumatate, zid[1] + 3.5, zid[2] + jumatate)
		else
			h:OcupaZona(zid[1] - jumatate, zid[2] - 3.5, zid[1] + jumatate, zid[2] + 3.5)
		end
	end

	-- Nodurile: unde niciun zid nu acoperă colțul dintre celule, plus câteva la întâmplare.
	for rand = 1, N - 1 do
		for c = 1, N - 1 do
			local t = tip[id(c, rand)]
			local inPiata = t and t ~= "Gramada" and t == tip[id(c + 1, rand)] and t == tip[id(c, rand + 1)] and t == tip[id(c + 1, rand + 1)]
			local x, z = centru(c, rand)
			x, z = x + CELULA / 2, z - CELULA / 2
			local acoperit = not h:Liber(x, z, 0.5)
			if not inPiata and (not acoperit or r:NextNumber() < 0.25) and h:Liber(x, z, 1, true) then
				nod(h, h:Pe(x, z, if r:NextNumber() < 0.5 then 0 else 90))
				h:OcupaZona(x - 3.5, z - 3.5, x + 3.5, z + 3.5)
			end
		end
	end

	for _, l in { { -15, 92, 0 }, { 28, 7, 0 }, { -28, -7, 0 }, { 6, -71, 0 } } do
		h:Lumina(l[1], l[2], l[3])
	end

	-- Stive de epave de-a lungul gardului, în celulele de la margine.
	for _, i in libere do
		local c, rand = (i - 1) % N + 1, (i - 1) // N + 1
		local x, z = centru(c, rand)
		local gx = if c == 1 then -1 elseif c == N then 1 else 0
		local gz = if rand == 1 then 1 elseif rand == N then -1 else 0
		if (gx == 0) ~= (gz == 0) and r:NextNumber() < 0.8 then
			local sx, sz = x + gx * 6.6, z + gz * 6.6
			if h:Liber(sx, sz, 3, true) then
				h:Stiva(sx, sz, (if gx ~= 0 then 0 else 90) + r:NextNumber(-4, 4), r:NextInteger(2, 3))
				local lx, lz = if gx ~= 0 then 3.5 else 6.5, if gx ~= 0 then 6.5 else 3.5
				h:OcupaZona(sx - lx, sz - lz, sx + lx, sz + lz)
			end
		end
	end

	-- Decor lipit de marginea culoarelor; mijlocul rămâne liber.
	for _, i in libere do
		local x, z = centru((i - 1) % N + 1, (i - 1) // N + 1)
		for _ = 1, 2 do
			local sx = if r:NextNumber() < 0.5 then -1 else 1
			local sz = if r:NextNumber() < 0.5 then -1 else 1
			local px, pz = x + sx * 5.7, z + sz * r:NextNumber(4.2, 5.7)
			if h:Liber(px, pz, 1.6) then
				h:Ocupa(px, pz, 1.6)
				if r:NextNumber() < 0.6 then
					h:Butoi(px, pz, r:NextNumber() < 0.25)
				else
					h:Cauciucuri(px, pz)
				end
			end
		end
	end
	-- Piețele și fâșia de lângă gard. Drumul dintre celule rămâne liber.
	for _, d in drumuri do
		h:OcupaZona(math.min(d[1], d[3]) - 5, math.min(d[2], d[4]) - 5, math.max(d[1], d[3]) + 5, math.max(d[2], d[4]) + 5)
	end
	h:Imprastie(14, 2, 93, function(x, z)
		h:Cauciucuri(x, z)
	end)
	h:Imprastie(12, 1.6, 93, function(x, z)
		h:Butoi(x, z, r:NextNumber() < 0.3)
	end)
	h:Imprastie(6, 2.8, 93, function(x, z)
		h:Paleti(x, z, r:NextInteger(1, 4))
	end)
	h:Copaci(22)

	return h:Gata()
end

return Harta2
