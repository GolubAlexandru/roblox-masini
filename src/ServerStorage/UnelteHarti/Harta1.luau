-- Harta1 (ModuleScript) – pus în ServerStorage → UnelteHarti
-- Construiește „Harta1_Clasic”: drum de pietriș prin mijloc și rânduri dese de epave stivuite,
-- cu culoare între ele. Mașinile de cumpărat sunt pe culoare.
-- ATENȚIE: reconstruirea șterge modificările făcute de mână pe hartă.

local Comun = require(script.Parent.Comun)

local JUMATATE = 98 -- de la centru la gard

-- Rândurile de epave merg de la drum spre gard, pe ambele părți; aici e mijlocul lor (z).
local RANDURI = { 58, 25, -8, -41 }
-- Culoarele dintre rânduri (z).
local CULOARE = { 41.5, 8.5, -24.5, -58 }

-- x, z și direcția (în grade) pentru cele 14 locuri de mașini: pe culoare, în lungul lor.
local LOCURI = {
	{ -23, 43, 96 }, { -56, 40, 78 }, { -30, 10, -84 }, { -58, 7, 100 }, { -23, -23, 88 }, { -56, -26, -98 }, { -30, -58, 80 },
	{ 31, 40, -82 }, { 59, 43, 94 }, { 22, 7, 99 }, { 55, 10, -80 }, { 28, -26, 84 }, { 59, -24, -92 }, { 27, -58, -78 },
}

-- x, z, mărime
local GRAMEZI = {
	{ -82, 41, 0.95 }, { 82, 41, 0.95 }, { -82, 8, 1 }, { 82, 8, 1 }, { -82, -25, 0.95 }, { 82, -25, 0.95 }, { -62, -78, 1.15 },
}

-- x, z, rază
local BALTI = {
	{ 4, 51, 7 }, { -5, 20, 6 }, { 3, -15, 8 }, { -4, -46, 6 }, { -39, 42, 4 },
	{ 38, 9, 4 }, { -39, -25, 4 }, { 44, -25, 4 }, { -12, -70, 5 }, { -24, 74, 5 },
}

local Harta1 = {}

function Harta1.Construieste(): number
	local h = Comun.Nou("Harta1_Clasic", 1)
	local r = h.Rng

	local drumuri = { { 0, 200, 0, -62, 17 } }
	local netede = { { 0, 80, 14 }, { 27, 82, 12 }, { 0, -82, 12 }, { 46, -78, 14 } }
	for _, z in CULOARE do
		table.insert(drumuri, { -70, z, 70, z, 9 })
	end
	for _, l in LOCURI do
		table.insert(netede, { l[1], l[2], 10 })
	end
	h:Teren({ Drumuri = drumuri, Netede = netede, Balti = BALTI })

	-- Gardul, poarta, spawn-ul și baraca.
	h:Gard(JUMATATE, 25)
	h:Poarta(h:Pe(0, JUMATATE))
	h:Spawn(h:Pe(0, 80))
	h:Baraca(h:Pe(28, 82, 90)) -- cu fața spre drum

	-- Presa și macaraua, în spate.
	h:Presa(h:Pe(0, -82, 180))
	h:Macara(h:Pe(50, -80, 70))

	for _, l in LOCURI do
		h:Loc(l[1], l[2], l[3])
	end
	for _, g in GRAMEZI do
		h:Gramada(g[1], g[2], g[3])
	end
	for _, l in { { -10.5, 66, 0 }, { 10.5, 33, 0 }, { -10.5, 0, 0 }, { 10.5, -33, 0 } } do
		h:Lumina(l[1], l[2], l[3])
	end

	-- Rândurile dese de epave.
	for _, z in RANDURI do
		for _, parte in { -1, 1 } do
			local x = 16
			while x < 93 do
				local sansa = r:NextNumber()
				if sansa < 0.08 then
					h:Baloturi(parte * x, z - 3.2, r:NextInteger(2, 3))
					h:Baloturi(parte * x, z + 3.2, r:NextInteger(1, 3))
				else
					local cate = if sansa < 0.22 then 1 elseif sansa < 0.5 then 2 else 3
					h:Stiva(parte * x, z + r:NextNumber(-0.8, 0.8), r:NextNumber(-5, 5), cate)
				end
				x += r:NextNumber(6.7, 7.4)
			end
			local a, b = parte * 12, parte * 96
			h:OcupaZona(math.min(a, b), z - 7.5, math.max(a, b), z + 7.5)
		end
	end
	-- În spate și la intrare, de-a lungul gardului.
	for _, x in { -90, -40, -33, -26, 72, 79, 86 } do
		h:Stiva(x, -89, r:NextNumber(-6, 6), r:NextInteger(2, 3))
		h:Ocupa(x, -89, 7)
	end
	for _, x in { -90, -83, -76, -69, -62, 58, 65, 72, 79, 86 } do
		h:Stiva(x, 88, r:NextNumber(-6, 6), r:NextInteger(1, 3))
		h:Ocupa(x, 88, 7)
	end
	for _, x in { -92, -85, -78, -71, -64, 56, 63, 70, 77, 84, 91 } do
		h:Stiva(x, 74.5, r:NextNumber(-5, 5), r:NextInteger(2, 3))
		h:Ocupa(x, 74.5, 6)
	end
	h:Container(-42, 90, 4)
	h:Container(-43, 79, -8, Color3.fromRGB(150, 140, 128))
	h:Ocupa(-43, 85, 13)
	h:Container(86, -64, 86)
	h:Ocupa(86, -64, 10)

	-- Butoaie și resturi lipite de rânduri, pe marginea culoarelor.
	for _ = 1, 50 do
		local x = (if r:NextNumber() < 0.5 then -1 else 1) * r:NextNumber(15, 70)
		local z = CULOARE[r:NextInteger(1, 3)] + (if r:NextNumber() < 0.5 then -1 else 1) * r:NextNumber(8, 8.8)
		if not h:Liber(x, z, 1.5, true) then
			continue -- ar sta în drumul unei mașini de cumpărat
		end
		h:Ocupa(x, z, 1.5)
		if r:NextNumber() < 0.55 then
			h:Butoi(x, z, r:NextNumber() < 0.3)
		else
			h:Cauciucuri(x, z)
		end
	end
	-- Pe culoare și pe drum rămâne loc de trecere; restul decorului merge în colțurile libere.
	h:OcupaZona(-9, -64, 9, 98)
	for _, z in CULOARE do
		h:OcupaZona(-71, z - 6, 71, z + 6)
	end
	h:Imprastie(14, 2.4, 92, function(x, z)
		h:Cauciucuri(x, z)
	end)
	h:Imprastie(8, 3.6, 92, function(x, z)
		h:Resturi("Decor", h:Pe(x, z, r:NextNumber(0, 360)))
	end)
	h:Imprastie(8, 3, 92, function(x, z)
		h:Paleti(x, z, r:NextInteger(1, 4))
	end)
	h:Imprastie(14, 1.6, 94, function(x, z)
		h:Butoi(x, z, r:NextNumber() < 0.3)
	end)
	h:Copaci(22)

	return h:Gata()
end

return Harta1
