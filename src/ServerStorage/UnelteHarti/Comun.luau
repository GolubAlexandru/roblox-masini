-- Comun (ModuleScript) – pus în ServerStorage → UnelteHarti
-- Uneltele cu care construim hărțile: teren, gard, poartă, stive de epave, grămezi, macara etc.
-- Se folosește DOAR în Studio, când construim o hartă. Jocul nu îl încarcă.
-- Modelele vin din ServerStorage → PieseHarti (vezi Piese) și sunt refolosite de multe ori.
--
-- Ordinea: Nou → Teren → piesele (se așază singure pe pământ) → Gata.

local ServerStorage = game:GetService("ServerStorage")

local Sprijin = require(script.Parent.Sprijin)

local Comun = {}
Comun.__index = Comun

local ZONE = { "Teren", "Gard", "Intrare", "Locuri", "Gramezi", "Epave", "Decor", "Utilaje", "Lumini" }

local M = Enum.Material
local NEGRU = Color3.fromRGB(34, 32, 31)
local GRI = Color3.fromRGB(96, 92, 88)
local RUGINA = Color3.fromRGB(116, 74, 50)
local FIARE = Color3.fromRGB(176, 156, 138)

-- Nuanțe pentru epave: aceeași mașină, altă vopsea decolorată.
local NUANTE = {
	Color3.fromRGB(206, 204, 194),
	Color3.fromRGB(162, 158, 146),
	Color3.fromRGB(132, 120, 106),
	Color3.fromRGB(150, 164, 166),
	Color3.fromRGB(176, 160, 128),
}
-- Cele ușoare (Epava5, Duba) apar mai des: au de două ori mai puține triunghiuri.
local EPAVE = { "Epava1", "Epava2", "Epava3", "Epava4", "Epava5", "Epava1", "Epava2", "Epava3", "Epava5", "Duba", "Duba" }

local PLASA = "rbxassetid://27149256" -- din Creator Store: 14272193945
local TABLA = "rbxassetid://5077372118" -- din Creator Store: 13832768371

-- Terenul e scris în celule de 4 studs. Aceleași margini ca în ManagerHarti.
local CELULE = 64 -- de la centru până la marginea terenului, pe X și Z
local CELULE_JOS, CELULE_SUS = -6, 13

-- Mic = piesă de decor: fără coliziune și fără umbră.
export type Optiuni = {
	Forma: Enum.PartType?,
	Transparenta: number?,
	Mic: boolean?,
	FaraUmbra: boolean?,
}

-- Începe o hartă goală. Aceeași sămânță dă mereu aceeași hartă.
function Comun.Nou(nume: string, samanta: number)
	local model = Instance.new("Model")
	model.Name = nume
	model.WorldPivot = CFrame.new() -- după acest punct mută jocul harta
	local zone = {}
	for _, numeZona in ZONE do
		local folder = Instance.new("Folder")
		folder.Name = numeZona
		folder.Parent = model
		zone[numeZona] = folder
	end
	return setmetatable({
		Model = model,
		Zone = zone,
		Rng = Random.new(samanta),
		Samanta = samanta,
		Cercuri = {}, -- zone deja ocupate, ca decorul să nu se suprapună
		Dreptunghiuri = {},
		NrLocuri = 0,
		NrGramezi = 0,
	}, Comun)
end

-- ===== Unelte de bază =====

function Comun:Parinte(parinte: any): Instance
	return if type(parinte) == "string" then self.Zone[parinte] else parinte
end

function Comun:Part(parinte: any, nume: string, marime: Vector3, cf: CFrame, culoare: Color3, material: Enum.Material, opt: Optiuni?): any
	local o: Optiuni = opt or {}
	local part: any = Instance.new("Part")
	part.Name = nume
	part.Size = marime
	part.CFrame = cf
	part.Color = culoare
	part.Material = material
	part.Anchored = true
	part.CanTouch = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Transparency = o.Transparenta or 0
	if o.Forma then
		part.Shape = o.Forma
	end
	if o.Mic then
		part.CanCollide = false
		part.CanQuery = false
		part.CastShadow = false
	elseif o.FaraUmbra then
		part.CastShadow = false
	end
	part.Parent = self:Parinte(parinte)
	return part
end

-- Cilindru în picioare; cf e centrul lui.
function Comun:Cilindru(parinte: any, nume: string, inaltime: number, diametru: number, cf: CFrame, culoare: Color3, material: Enum.Material, opt: Optiuni?): any
	local o = if opt then table.clone(opt) else {}
	o.Forma = Enum.PartType.Cylinder
	return self:Part(parinte, nume, Vector3.new(inaltime, diametru, diametru), cf * CFrame.Angles(0, 0, math.pi / 2), culoare, material, o)
end

-- Bloc invizibil de care se lovește jucătorul.
function Comun:Coliziune(parinte: any, marime: Vector3, cf: CFrame)
	self:Part(parinte, "Coliziune", marime, cf, GRI, M.SmoothPlastic, { Transparenta = 1, FaraUmbra = true })
end

-- Copie a unui model din bibliotecă. cf = mijlocul bazei lui. Fața = -Z.
function Comun:Piesa(parinte: any, nume: string, cf: CFrame, scara: Vector3?, nuanta: Color3?): any
	local piesa: any = ServerStorage.PieseHarti[nume]:Clone()
	if scara then
		piesa.Size *= scara
	end
	piesa.CFrame = cf * CFrame.new(0, piesa.Size.Y / 2, 0)
	if nuanta then
		local suprafata = piesa:FindFirstChildOfClass("SurfaceAppearance")
		if suprafata then
			suprafata.Color = nuanta
		else
			piesa.Color = nuanta
		end
	end
	piesa.Parent = self:Parinte(parinte)
	return piesa
end

function Comun:Grup(nume: string, zona: string): Model
	local model = Instance.new("Model")
	model.Name = nume
	model.Parent = self.Zone[zona]
	return model
end

function Comun:Nuanta(): Color3
	return NUANTE[self.Rng:NextInteger(1, #NUANTE)]
end

-- Pentru modelele cu vopsea prea roșie: o nuanță care o face maronie.
function Comun:NuantaMaro(): Color3
	local n = self:Nuanta()
	return Color3.new(n.R * 0.68, n.G * 0.92, n.B * 0.9)
end

-- Text pe o față a unui Part.
function Comun:Text(part: BasePart, fata: Enum.NormalId, text: string, culoare: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face = fata
	gui.LightInfluence = 0.6
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	local eticheta = Instance.new("TextLabel")
	eticheta.Size = UDim2.fromScale(1, 1)
	eticheta.BackgroundTransparency = 1
	eticheta.Font = Enum.Font.Bangers
	eticheta.TextScaled = true
	eticheta.TextColor3 = culoare
	eticheta.Text = text
	eticheta.Parent = gui
	gui.Parent = part
end

-- Punct invizibil pe care îl caută jocul (loc de mașină, magazin, grămadă).
-- Atributul „Punct” îl face vizibil doar în previzualizare.
function Comun:Punct(parinte: any, nume: string, marime: Vector3, cf: CFrame, culoare: Color3): BasePart
	local part = self:Part(parinte, nume, marime, cf, culoare, M.SmoothPlastic, { Mic = true, Transparenta = 1 })
	part:SetAttribute("Punct", true)
	return part
end

-- ===== Spațiu ocupat =====

function Comun:Ocupa(x: number, z: number, raza: number)
	table.insert(self.Cercuri, { x, z, raza })
end

function Comun:OcupaZona(x1: number, z1: number, x2: number, z2: number)
	table.insert(self.Dreptunghiuri, { x1, z1, x2, z2 })
end

-- `pesteZone` = ne uităm doar la cercuri (mașini, clădiri), nu și la rândurile de epave.
function Comun:Liber(x: number, z: number, raza: number, pesteZone: boolean?): boolean
	for _, c in self.Cercuri do
		if (c[1] - x) ^ 2 + (c[2] - z) ^ 2 < (c[3] + raza) ^ 2 then
			return false
		end
	end
	for _, d in if pesteZone then {} else self.Dreptunghiuri do
		if x > d[1] - raza and x < d[3] + raza and z > d[2] - raza and z < d[4] + raza then
			return false
		end
	end
	return true
end

-- Caută `cate` puncte libere în interiorul gardului și cheamă `pune(x, z)` pentru fiecare.
function Comun:Imprastie(cate: number, raza: number, margine: number, pune: (number, number) -> ())
	local puse = 0
	for _ = 1, cate * 60 do
		if puse >= cate then
			break
		end
		local x = self.Rng:NextNumber(-margine, margine)
		local z = self.Rng:NextNumber(-margine, margine)
		if self:Liber(x, z, raza) then
			self:Ocupa(x, z, raza)
			pune(x, z)
			puse += 1
		end
	end
end

-- ===== Teren =====

export type ReliefHarta = {
	Drumuri: { { number } }, -- x1, z1, x2, z2, lățime
	Netede: { { number } }, -- x, z, rază: pământ drept (locuri de mașini, clădiri)
	Balti: { { number } }, -- x, z, rază
	Relief: ((number, number) -> number)?, -- înălțime în plus, pentru hărțile cu dealuri
	CuloareApa: Color3?, -- culoarea bălților (implicit: apă cu noroi)
	Plat: number?, -- cât de denivelat e pământul în interiorul gardului (1 = normal, 0 = drept)
	-- Alege singură materialul în interiorul gardului (x, z, zgomot1, zgomot2); nil = cel obișnuit.
	Material: ((number, number, number, number) -> Enum.Material?)?,
}

local function distantaLaDrum(x: number, z: number, d: { number }): number
	local a, b, p = Vector2.new(d[1], d[2]), Vector2.new(d[3], d[4]), Vector2.new(x, z)
	local ab = b - a
	local t = math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1)
	return (p - (a + ab * t)).Magnitude - d[5] / 2
end

-- Scrie terenul hărții în jurul originii: noroi, drum de pietriș, gropi pentru bălți, iarbă
-- uscată pe margini și dealuri în jur. Spre marginea pătratului coboară lin până la nivelul
-- lumii (0), ca harta să se lege de lumea din jur oriunde ar fi pusă.
-- Terenul lumii care era aici (orașul) e păstrat și pus la loc de Gata().
function Comun:Teren(r: ReliefHarta)
	local ManagerHarti = require(game:GetService("ServerScriptService").ManagerHarti)
	self.TerenLume = ManagerHarti.CopieTeren(Vector3.zero)
	local s = self.Samanta * 17.3
	local straturi = CELULE_SUS - CELULE_JOS
	-- Drumul de la poartă merge până la marginea terenului, unde se leagă de drumul lumii.
	local drumuri = table.clone(r.Drumuri)
	table.insert(drumuri, { 0, 100, 0, CELULE * 4 + 8, 15 })
	local drumPoarta = drumuri[#drumuri]
	local function inaltime(x: number, z: number): (number, Enum.Material)
		local margine = math.max(math.abs(x), math.abs(z))
		local drum = math.huge
		for _, d in drumuri do
			drum = math.min(drum, distantaLaDrum(x, z, d))
		end
		local n1, n2 = math.noise(x / 34, z / 34, s), math.noise(x / 11, z / 11, s + 9)
		local h = n1 * 1.1 + n2 * 0.5
		-- Drept pe drum, lângă gard și pe locurile de mașini.
		h *= math.clamp(drum / 8, 0.15, 1) * math.clamp(math.abs(margine - 98) / 10, 0, 1)
		for _, n in r.Netede do
			local d = math.sqrt((x - n[1]) ^ 2 + (z - n[2]) ^ 2)
			h *= math.clamp((d - n[3]) / 6, 0, 1)
		end
		if r.Plat and margine < 98 then
			h *= r.Plat
		end
		if r.Relief then
			h += r.Relief(x, z)
		end
		for _, b in r.Balti do
			local t = ((x - b[1]) ^ 2 + (z - b[2]) ^ 2) / (b[3] + 2) ^ 2
			if t < 1 then
				h -= 3 * (1 - t)
			end
		end
		-- Dealurile din afara gardului.
		if margine > 112 then
			local t = math.clamp((margine - 112) / 90, 0, 1)
			h += t * t * (3 - 2 * t) * (20 + 14 * math.noise(x / 55, z / 55, s + 4)) * math.clamp((drum + 4) / 30, 0.25, 1)
		end
		-- Drumul de la poartă e din Part-uri (DrumulPoartei): pământul de sub el e drept, la nivelul lumii.
		local dp = distantaLaDrum(x, z, drumPoarta)
		-- Dealurile se dau la o parte lin, ca drumul să nu treacă printr-un șanț.
		if margine > 99 then
			local t = math.clamp((dp - 3) / 34, 0, 1)
			h *= t * t * (3 - 2 * t)
		end
		-- Ultimii 34 de studs coboară lin la 0, nivelul lumii.
		local f = math.clamp((CELULE * 4 - margine) / 34, 0, 1)
		h *= f * f * (3 - 2 * f)

		local material = M.Mud
		if margine > 100 and dp < 5 then
			material = M.Ground -- sub drumul de la poartă (acoperit de Part-uri)
		elseif drum < n2 * 2.5 then
			material = M.Asphalt
		elseif margine > 100 then
			material = if n2 > 0.28 then M.Ground else M.Grass
		elseif margine > 91 + n2 * 8 then
			material = if n1 + n2 > -0.1 then M.Grass else M.Ground
		elseif n1 + n2 * 0.6 > 0.18 then
			material = M.Ground
		end
		if r.Material and margine < 100 then
			material = r.Material(x, z, n1, n2) or material
		end
		return h, material
	end

	local T = workspace.Terrain
	local PAS = 16 -- scriem fâșii, ca Studio să nu înghețe
	for inceput = -CELULE, CELULE - 1, PAS do
		local materiale, ocupare = table.create(PAS), table.create(PAS)
		for ix = 1, PAS do
			local matX, ocX = table.create(straturi), table.create(straturi)
			for iy = 1, straturi do
				matX[iy], ocX[iy] = table.create(CELULE * 2, M.Air), table.create(CELULE * 2, 0)
			end
			for iz = 1, CELULE * 2 do
				local h, material = inaltime((inceput + ix - 0.5) * 4, (iz - CELULE - 0.5) * 4)
				for iy = 1, straturi do
					local plin = math.clamp((h - (CELULE_JOS + iy - 1) * 4) / 4, 0, 1)
					if plin > 0 then
						matX[iy][iz], ocX[iy][iz] = material, plin
					end
				end
			end
			materiale[ix], ocupare[ix] = matX, ocX
		end
		local jos = Vector3.new(inceput, CELULE_JOS, -CELULE) * 4
		local sus = Vector3.new(inceput + PAS, CELULE_SUS, CELULE) * 4
		T:WriteVoxels(Region3.new(jos, sus), 4, materiale, ocupare)
		task.wait()
	end
	-- ManagerHarti copiază cu un rând de celule în plus pe +X și +Z (de la 256 la 260). Îl facem
	-- pământ drept, la nivelul lumii, ca să nu rămână acolo iarba dealurilor de lângă oraș.
	local L = CELULE * 4
	for _, zona in { { Vector3.new(L, 0, -L), Vector3.new(L + 4, 0, L + 4) }, { Vector3.new(-L, 0, L), Vector3.new(L + 4, 0, L + 4) } } do
		local a, b = zona[1], zona[2]
		T:FillRegion(Region3.new(Vector3.new(a.X, CELULE_JOS * 4, a.Z), Vector3.new(b.X, 0, b.Z)), 4, M.Ground)
		T:FillRegion(Region3.new(Vector3.new(a.X, 0, a.Z), Vector3.new(b.X, CELULE_SUS * 4, b.Z)), 4, M.Air)
	end
	task.wait(0.5) -- coliziunea terenului e gata abia după câteva cadre

	for _, b in r.Balti do
		local rim = math.huge
		for i = 0, 7 do
			local u = i * math.pi / 4
			rim = math.min(rim, self:Sol(b[1] + math.cos(u) * b[3], b[2] + math.sin(u) * b[3]))
		end
		-- O placă netedă care taie groapa: marginea bălții iese neregulată, ca în realitate.
		local apa = self:Cilindru("Teren", "Balta", 0.1, (b[3] + 2) * 2, CFrame.new(b[1], rim - 0.3, b[2]), r.CuloareApa or Color3.fromRGB(78, 66, 48), M.SmoothPlastic, { Mic = true, Transparenta = 0.12 })
		apa.Reflectance = 0.08
		self:Ocupa(b[1], b[2], b[3] - 1)
	end
	-- Plasă de siguranță sub pământ, dacă terenul se încarcă mai greu pe un telefon.
	self:Part("Teren", "Siguranta", Vector3.new(220, 2, 220), CFrame.new(0, -9, 0), GRI, M.SmoothPlastic, { Transparenta = 1, FaraUmbra = true })
end

-- Înălțimea pământului într-un punct.
function Comun:Sol(x: number, z: number): number
	local filtru = RaycastParams.new()
	filtru.FilterType = Enum.RaycastFilterType.Include
	filtru.FilterDescendantsInstances = { workspace.Terrain }
	local lovit = workspace:Raycast(Vector3.new(x, 80, z), Vector3.new(0, -120, 0), filtru)
	return if lovit then lovit.Position.Y else 0
end

-- Un loc pe pământ, rotit cu `grade`.
function Comun:Pe(x: number, z: number, grade: number?): CFrame
	return CFrame.new(x, self:Sol(x, z), z) * CFrame.Angles(0, math.rad(grade or 0), 0)
end

-- Ca Pe, dar pe o pantă piesa se culcă pe pământ (doar pe hărțile cu `Inclina`, pentru decorul mărunt).
function Comun:PeInclinat(x: number, z: number, grade: number?): CFrame
	local cf = self:Pe(x, z, grade)
	if not self.Inclina then
		return cf
	end
	local d = 1.5
	local panta = Vector3.new(self:Sol(x - d, z) - self:Sol(x + d, z), 2 * d, self:Sol(x, z - d) - self:Sol(x, z + d)).Unit
	local axa = Vector3.yAxis:Cross(panta)
	if axa.Magnitude < 1e-3 then
		return cf
	end
	local unghi = math.min(math.acos(math.clamp(panta.Y, -1, 1)), math.rad(35))
	return CFrame.new(cf.Position) * CFrame.fromAxisAngle(axa.Unit, unghi) * cf.Rotation
end

-- ===== Gard și intrare =====

local function textura(part: BasePart, id: string, latime: number, inaltime: number)
	for _, fata in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local t = Instance.new("Texture")
		t.Texture = id
		t.Face = fata
		t.StudsPerTileU = latime
		t.StudsPerTileV = inaltime
		if id == TABLA then
			t.Color3 = Color3.fromRGB(158, 140, 120)
		end
		t.Parent = part
	end
end

-- Gard de plasă și tablă cu sârmă ghimpată, plus un perete invizibil înalt, ca să nu se poată sări.
-- `jumatate` = distanța de la centru la gard. Poarta e pe latura +Z, la x = 0.
-- `urmeaza` = gardul urcă și coboară odată cu pământul (pe dealuri). Altfel stă drept pe fiecare latură.
function Comun:Gard(jumatate: number, latimePoarta: number, urmeaza: boolean?)
	local PANOURI = 14
	local pas = jumatate * 2 / PANOURI
	for latura = 0, 3 do
		local centru = CFrame.Angles(0, latura * math.pi / 2, 0) * CFrame.new(0, 0, jumatate)
		local cadru = centru + Vector3.yAxis * self:Sol(centru.X, centru.Z)
		local arePoarta = latura == 0
		-- Înălțimea pământului la x (de-a lungul laturii), față de mijlocul ei.
		local function sol(x: number): number
			if not urmeaza then
				return 0
			end
			local p = (cadru * CFrame.new(x, 0, 0)).Position
			return self:Sol(p.X, p.Z) - cadru.Y
		end
		local cel_jos, cel_sus = 0, 0
		-- Doar laturile care chiar urcă au sârma pusă bucată cu bucată (mai multe piese).
		local pante = false
		for i = 0, PANOURI do
			if math.abs(sol(-jumatate + i * pas)) > 0.75 then
				pante = true
			end
		end
		for i = 0, PANOURI do
			local x = -jumatate + i * pas
			local hx = sol(x)
			cel_jos, cel_sus = math.min(cel_jos, hx), math.max(cel_sus, hx)
			if not (arePoarta and math.abs(x) < latimePoarta / 2) then
				self:Cilindru("Gard", "Stalp", 10, 0.5, cadru * CFrame.new(x, hx + 4.5, 0), GRI, M.CorrodedMetal, { FaraUmbra = true })
				-- Brațul înclinat spre interior care ține sârma.
				self:Part("Gard", "Brat", Vector3.new(0.25, 2, 0.25), cadru * CFrame.new(x, hx + 10.1, -0.6) * CFrame.Angles(-0.7, 0, 0), GRI, M.CorrodedMetal, { Mic = true })
			end
			-- Panoul de la stâlpul acesta la următorul; lângă poartă e mai scurt.
			local a, b = x, x + pas
			if arePoarta and a < 0 and b > -latimePoarta / 2 then
				b = -latimePoarta / 2
			elseif arePoarta and a >= 0 and a < latimePoarta / 2 then
				a = latimePoarta / 2
			end
			local lat = b - a
			if i < PANOURI and lat > 0.5 then
				local ha, hb = sol(a), sol(b)
				-- Pe pantă panoul e lungit și înclinat ca să meargă de la un stâlp la celălalt.
				local lung = math.sqrt(lat ^ 2 + (hb - ha) ^ 2)
				local function mijloc(y: number): CFrame
					return cadru * CFrame.new((a + b) / 2, (ha + hb) / 2 + y, 0) * CFrame.Angles(0, 0, math.atan2(hb - ha, lat))
				end
				if math.abs(hb - ha) < 1 and self.Rng:NextNumber() < 0.35 then
					local h = self.Rng:NextNumber(7.5, 9.5)
					local panou = self:Part("Gard", "Tabla", Vector3.new(lung, h, 0.2), mijloc(h / 2 - 0.6) * CFrame.new(0, 0, -0.2), Color3.fromRGB(150, 128, 108), M.CorrodedMetal)
					textura(panou, TABLA, 4.6, h)
				else
					local panou = self:Part("Gard", "Plasa", Vector3.new(lung, 9.2, 0.1), mijloc(4.2), GRI, M.SmoothPlastic, { Transparenta = 1, FaraUmbra = true })
					textura(panou, PLASA, 3, 3)
					self:Part("Gard", "Teava", Vector3.new(lung, 0.2, 0.2), mijloc(8.8), GRI, M.CorrodedMetal, { Mic = true })
				end
				if pante then
					for fir = 1, 3 do
						self:Part("Gard", "Sarma", Vector3.new(lung + 0.1, 0.08, 0.08), mijloc(9.4 + fir * 0.45) * CFrame.new(0, 0, -fir * 0.4), NEGRU, M.Metal, { Mic = true })
					end
				end
			end
		end
		-- Sârma: trei fire lungi pe toată latura (pe dealuri e pusă pe fiecare panou, mai sus).
		if not pante then
			for fir = 1, 3 do
				self:Part("Gard", "Sarma", Vector3.new(jumatate * 2, 0.08, 0.08), cadru * CFrame.new(0, 9.4 + fir * 0.45, -fir * 0.4), NEGRU, M.Metal, { Mic = true })
			end
		end
		-- Peretele invizibil acoperă tot, de sub cel mai jos punct până mult peste cel mai înalt.
		-- Pe latura cu poarta lasă liber golul dintre stâlpii porții: pe acolo se intră din lume.
		local inalt = 170 + cel_sus - cel_jos
		local bucati = { { -jumatate - 4, jumatate + 4 } }
		if arePoarta then
			local gol = latimePoarta / 2 - 2 -- până la mijlocul stâlpilor porții
			bucati = { { -jumatate - 4, -gol }, { gol, jumatate + 4 } }
		end
		for _, b in bucati do
			local perete = self:Part("Gard", "PereteInvizibil", Vector3.new(b[2] - b[1], inalt, 4), cadru * CFrame.new((b[1] + b[2]) / 2, cel_jos - 11 + inalt / 2, 2.6), GRI, M.SmoothPlastic, { Transparenta = 1, FaraUmbra = true })
			perete.CanQuery = false
		end
	end
end

-- Pentru zidurile din tablă: stâlpul și tabla. cf: la sol.
function Comun:StalpZid(parinte: any, cf: CFrame)
	self:Cilindru(parinte, "Stalp", 12.5, 0.6, cf * CFrame.new(0, 5.4, 0), GRI, M.CorrodedMetal, { FaraUmbra = true })
end

function Comun:TablaZid(parinte: any, cf: CFrame, latime: number, inaltime: number)
	local panou = self:Part(parinte, "Tabla", Vector3.new(latime, inaltime, 0.2), cf * CFrame.new(0, inaltime / 2 - 0.6, 0), Color3.fromRGB(150, 128, 108), M.CorrodedMetal)
	textura(panou, TABLA, 4.6, inaltime)
end

-- Panou de tablă ondulată, de orice mărime (materialul TablaOndulata din MaterialService,
-- făcut de noi cu generate_material). `pana` = colț teșit (WedgePart), pentru marginea arcuită.
function Comun:Tabla(parinte: any, marime: Vector3, cf: CFrame, culoare: Color3?, opt: Optiuni?, pana: boolean?): BasePart
	local panou: any
	if pana then
		panou = Instance.new("WedgePart")
		panou.Parent = self:Parinte(parinte)
		local model = self:Part(parinte, "Tabla", marime, cf, culoare or Color3.fromRGB(150, 128, 108), M.CorrodedMetal, opt)
		for _, nume in { "Size", "CFrame", "Color", "Material", "Anchored", "CanTouch", "CanCollide", "CanQuery", "CastShadow" } do
			panou[nume] = model[nume]
		end
		panou.Name = "Tabla"
		model:Destroy()
	else
		panou = self:Part(parinte, "Tabla", marime, cf, culoare or Color3.fromRGB(150, 128, 108), M.CorrodedMetal, opt)
	end
	panou.MaterialVariant = "TablaOndulata"
	return panou
end

-- Poarta cu panoul „JUNKYARD”. cf: pe linia gardului, cu fața (-Z) spre interior.
-- Porțile stau deschise spre afară, lipite de marginea drumului: pe aici se intră din lume.
function Comun:Poarta(cf: CFrame)
	local poarta = self:Grup("Poarta", "Intrare")
	local stalpi = self:Piesa(poarta, "Poarta", cf * CFrame.new(0, -0.3, 0))
	local l, h = stalpi.Size.X, stalpi.Size.Y
	for _, s in { -1, 1 } do
		self:Coliziune(poarta, Vector3.new(4, h, 4), cf * CFrame.new(s * (l / 2 - 2), h / 2, 0))
		-- O jumătate de poartă: ramă, plasă și tablă jos. Balamaua e lângă stâlp; o rotim cu 95°.
		local lat = l / 2 - 4.2
		local balama = cf * CFrame.new(s * (lat + 0.1), 0, 0)
		local c = balama * CFrame.Angles(0, s * math.rad(95), 0) * CFrame.new(-s * lat / 2, 0, 0)
		local plasa = self:Part(poarta, "Plasa", Vector3.new(lat, 8, 0.1), c * CFrame.new(0, 4.4, 0), GRI, M.SmoothPlastic, { Transparenta = 1, FaraUmbra = true })
		textura(plasa, PLASA, 3, 3)
		self:Part(poarta, "Tabla", Vector3.new(lat, 2.6, 0.2), c * CFrame.new(0, 1.7, 0), RUGINA, M.CorrodedMetal)
		for _, y in { 0.4, 3, 8.5 } do
			self:Part(poarta, "Rama", Vector3.new(lat, 0.35, 0.35), c * CFrame.new(0, y, 0), GRI, M.CorrodedMetal, { FaraUmbra = true })
		end
		for _, x in { -lat / 2 + 0.2, lat / 2 - 0.2 } do
			self:Part(poarta, "Rama", Vector3.new(0.3, 8.4, 0.3), c * CFrame.new(x, 4.5, 0), GRI, M.CorrodedMetal, { FaraUmbra = true })
		end
	end
	local panou = self:Part(poarta, "Panou", Vector3.new(17, 4, 5.4), cf * CFrame.new(0, h * 0.825 - 0.3, -0.5), RUGINA, M.SmoothPlastic, { Mic = true, Transparenta = 1 })
	for _, fata in { Enum.NormalId.Front, Enum.NormalId.Back } do
		self:Text(panou, fata, "JUNKYARD", Color3.fromRGB(242, 206, 128))
	end
	self:DrumulPoartei()
end

-- Drumul vechi de țară de la poartă până la marginea terenului hărții, unde începe asfaltul lumii.
-- E din Part-uri (asfalt peticit cu acostament de pietriș), ca marginile să fie drepte. Pe lângă el:
-- stâlpi de curent cu fire, un panou publicitar vechi, o cabină părăsită și câteva epave aruncate.
local ASFALT_DRUM = Color3.fromRGB(150, 145, 138)
local PETIC_DRUM = Color3.fromRGB(112, 108, 103)
local PIETRIS = Color3.fromRGB(150, 134, 112)
local FIR = Color3.fromRGB(38, 34, 31)

function Comun:DrumulPoartei()
	local r = self.Rng
	local drum = self:Grup("DrumPoarta", "Intrare")
	local z, capat = 100, CELULE * 4
	while z < capat - 0.1 do
		local z2 = math.min(z + 13, capat)
		local a = Vector3.new(0, self:Sol(0, z) + 0.2, z)
		local b = Vector3.new(0, self:Sol(0, z2) + 0.2, z2)
		local cf = CFrame.lookAt((a + b) / 2, b) -- urmează panta, dacă e
		local lung = (b - a).Magnitude + 0.6
		self:Part(drum, "Asfalt", Vector3.new(16, 1, lung), cf * CFrame.new(0, -0.5, 0), ASFALT_DRUM, M.Basalt, { FaraUmbra = true })
		for _, s in { -1, 1 } do
			self:Part(drum, "Pietris", Vector3.new(3, 1, lung), cf * CFrame.new(s * 9.4, -0.62, 0), PIETRIS, M.Asphalt, { FaraUmbra = true })
		end
		if r:NextNumber() < 0.7 then
			local lx, lz = r:NextNumber(3, 8), r:NextNumber(3, 7)
			local p = cf * CFrame.new(r:NextNumber(-7 + lx / 2, 7 - lx / 2), 0.03, r:NextNumber(-lung / 2 + lz / 2, lung / 2 - lz / 2))
			self:Part(drum, "Petic", Vector3.new(lx, 0.06, lz), p, PETIC_DRUM, M.Basalt, { Mic = true, Transparenta = 0.25 })
		end
		z = z2
	end
	self:OcupaZona(-11, 98, 11, capat)

	-- Stâlpi de curent pe partea stângă, cu fire care atârnă între ei.
	local capete = {}
	for _, zp in { 116, 160, 204, 248 } do
		local cf = self:Pe(-14, zp, 0) * CFrame.new(0, -0.5, 0)
		local stalp = self:Piesa(drum, "StalpCurent", cf, Vector3.one * 1.5)
		self:Coliziune(drum, Vector3.new(1.2, stalp.Size.Y, 1.2), cf * CFrame.new(0, stalp.Size.Y / 2, 0))
		self:Ocupa(-14, zp, 2)
		local fire = {}
		for _, s in { -1, 1 } do
			local a = Instance.new("Attachment")
			-- Axa X în jos: firul se curbează spre pământ.
			a.CFrame = CFrame.fromMatrix(Vector3.new(s * (stalp.Size.X / 2 - 0.6), stalp.Size.Y / 2 - 0.5, 0), Vector3.new(0, -1, 0), Vector3.new(1, 0, 0))
			a.Parent = stalp
			table.insert(fire, a)
		end
		table.insert(capete, fire)
	end
	for i = 1, #capete - 1 do
		for k = 1, 2 do
			local fir = Instance.new("Beam")
			fir.Name = "Fir"
			fir.Attachment0 = capete[i][k]
			fir.Attachment1 = capete[i + 1][k]
			fir.CurveSize0 = 4
			fir.CurveSize1 = -4
			fir.Width0, fir.Width1 = 0.12, 0.12
			fir.Color = ColorSequence.new(FIR)
			fir.Texture = ""
			fir.FaceCamera = true
			fir.Segments = 12
			fir.Parent = capete[i][k].Parent
		end
	end

	-- Panoul publicitar, întors spre cine vine din oraș.
	local p = Vector3.new(26, self:Sol(26, 150) - 0.4, 150)
	self:Piesa(drum, "PanouReclama", CFrame.lookAt(p, p + Vector3.new(-0.4, 0, 1)), Vector3.one * 1.3)
	self:Ocupa(26, 150, 9)
	-- Cabina părăsită, cu ușa spre drum.
	p = Vector3.new(-28, self:Sol(-28, 196) - 0.4, 196)
	self:Piesa(drum, "Cabina", CFrame.lookAt(p, p + Vector3.new(1, 0, 0.25)), Vector3.one * 1.1)
	self:Ocupa(-28, 196, 9)
	-- Epave aruncate pe marginea drumului.
	for _, e in { { 17, 124, 70 }, { -21, 232, 160 }, { 19, 214, 20 } } do
		self:Epava(drum, self:Pe(e[1], e[2], e[3] + r:NextNumber(-15, 15)) * CFrame.new(0, -0.4, 0) * CFrame.Angles(0, 0, math.rad(r:NextNumber(-4, 4))))
		self:Ocupa(e[1], e[2], 8)
	end
	self:Piesa(drum, "Cauciucuri", self:Pe(23, 136, r:NextNumber(0, 360)) * CFrame.new(0, -0.2, 0))
end

function Comun:Spawn(cf: CFrame)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "SpawnLocation"
	spawn.Size = Vector3.new(16, 1, 12)
	spawn.CFrame = cf * CFrame.new(0, -0.4, 0)
	spawn.Color = Color3.fromRGB(120, 112, 100)
	spawn.Material = M.Concrete
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = self.Zone.Intrare
	self:Ocupa(cf.X, cf.Z, 11)
end

-- Baraca de tablă (viitorul magazin). cf: la sol, cu tejgheaua spre -Z.
function Comun:Baraca(cf: CFrame)
	local baraca = self:Grup("Baraca", "Intrare")
	self:Piesa(baraca, "Baraca", cf * CFrame.new(0, -0.3, 0), nil, Color3.fromRGB(214, 200, 184))
	local firma = self:Part(baraca, "Firma", Vector3.new(9, 2, 0.3), cf * CFrame.new(0, 12.6, -5.2), Color3.fromRGB(70, 54, 42), M.WoodPlanks, { Mic = true })
	for _, x in { -3.5, 3.5 } do
		self:Part(baraca, "Picior", Vector3.new(0.3, 2.4, 0.3), cf * CFrame.new(x, 11.4, -5), GRI, M.CorrodedMetal, { Mic = true })
	end
	self:Text(firma, Enum.NormalId.Front, "MAGAZIN", Color3.fromRGB(246, 220, 156))
	local punct = cf * CFrame.new(0, 0, -9)
	self:Punct("Intrare", "PunctMagazin", Vector3.new(8, 5, 5), punct * CFrame.new(0, 2.5, 0), Color3.fromRGB(80, 160, 255))
	self:Ocupa(cf.X, cf.Z, 11)
	self:Ocupa(punct.X, punct.Z, 5)
end

-- ===== Locuri, epave și grămezi =====

-- Loc de mașină; fața mașinii e spre -Z. Partea de jos a Part-ului stă pe pământ.
function Comun:Loc(x: number, z: number, grade: number)
	self.NrLocuri += 1
	self:Punct("Locuri", "LocParcare" .. self.NrLocuri, Vector3.new(9, 1, 15), self:Pe(x, z, grade) * CFrame.new(0, 0.5, 0), Color3.fromRGB(80, 220, 110))
	self:Ocupa(x, z, 8.5)
end

-- O epavă. cf: pe ce stă. Turtită = strivită de presă. Întoarce înălțimea ei.
function Comun:Epava(parinte: any, cf: CFrame, turtita: boolean?): number
	local r = self.Rng
	local nume = if turtita then "Turtita" else EPAVE[r:NextInteger(1, #EPAVE)]
	local scara = Vector3.new(r:NextNumber(0.96, 1.04), if turtita then r:NextNumber(0.85, 1.3) else 1, r:NextNumber(0.96, 1.04))
	local nuanta = if nume == "Epava4" or turtita then self:NuantaMaro() else self:Nuanta()
	if nume == "Duba" then -- vopseaua ei albă e prea curată
		nuanta = nuanta:Lerp(Color3.fromRGB(120, 104, 84), 0.45)
	end
	local epava = self:Piesa(parinte, nume, cf, scara, nuanta)
	epava.Name = "Epava"
	epava.CastShadow = not turtita
	return epava.Size.Y
end

-- Stivă de `cate` epave; cele de jos sunt, de obicei, turtite.
function Comun:Stiva(x: number, z: number, grade: number, cate: number)
	local r = self.Rng
	local stiva = self:Grup("Stiva", "Epave")
	local cf = self:Pe(x, z, grade) * CFrame.new(0, -0.7, 0)
	local y = 0
	for i = 1, cate do
		local intors = if r:NextNumber() < 0.5 then math.pi else 0
		local c = cf * CFrame.new(r:NextNumber(-0.35, 0.35), y, r:NextNumber(-0.7, 0.7))
			* CFrame.Angles(r:NextNumber(-0.035, 0.035), intors + r:NextNumber(-0.1, 0.1), r:NextNumber(-0.05, 0.05))
		-- Se scufundă puțin una în alta, ca fierul îndoit sub greutate.
		y += self:Epava(stiva, c, i < cate and r:NextNumber() < 0.7) - 0.55
	end
end

-- Baloturi de fier presat, unul peste altul.
function Comun:Baloturi(x: number, z: number, cate: number)
	local r = self.Rng
	local grup = self:Grup("Baloturi", "Epave")
	local cf = self:Pe(x, z)
	for i = 0, cate - 1 do
		local rotit = r:NextInteger(0, 3) * math.pi / 2 + r:NextNumber(-0.1, 0.1)
		local c = cf * CFrame.new(r:NextNumber(-0.3, 0.3), i * 4.25 - 0.3, r:NextNumber(-0.3, 0.3)) * CFrame.Angles(0, rotit, 0)
		self:Piesa(grup, "Cub", c, nil, self:NuantaMaro())
	end
end

function Comun:Resturi(parinte: any, cf: CFrame)
	self:Piesa(parinte, "Resturi", cf * CFrame.new(0, -0.5, 0), nil, FIARE)
end

-- Grămadă mare de fiare, cu resturi în jurul ei.
function Comun:Gramada(x: number, z: number, scara: number)
	self.NrGramezi += 1
	local r = self.Rng
	local gramada = self:Grup("Gramada" .. self.NrGramezi, "Gramezi")
	local cf = self:Pe(x, z, r:NextNumber(0, 360))
	local piesa = self:Piesa(gramada, "Gramada", cf * CFrame.new(0, -1, 0), Vector3.one * scara, Color3.fromRGB(146, 158, 146))
	local raza = piesa.Size.X / 2
	for i = 1, 2 do
		local c = cf * CFrame.Angles(0, i * 3.1 + r:NextNumber(-0.3, 0.3), 0) * CFrame.new(0, 0, raza * 0.82)
		self:Resturi(gramada, c * CFrame.Angles(0, r:NextNumber(0, 6), 0))
	end
	self:Punct(gramada, "GramadaFiare" .. self.NrGramezi, Vector3.new(raza * 2, 4, raza * 2), cf * CFrame.new(0, 2, 0), Color3.fromRGB(255, 150, 60))
	self:Ocupa(x, z, raza + 1)
end

-- ===== Decor mărunt =====

function Comun:Cauciucuri(x: number, z: number)
	local r = self.Rng
	self:Piesa("Decor", "Cauciucuri", self:PeInclinat(x, z, r:NextNumber(0, 360)) * CFrame.new(0, -0.2, 0), Vector3.one * r:NextNumber(0.8, 1.05), Color3.fromRGB(150, 146, 140))
end

function Comun:Butoi(x: number, z: number, cazut: boolean?)
	local cf = self:PeInclinat(x, z, self.Rng:NextNumber(0, 360))
	if cazut then
		cf *= CFrame.new(0, 1, 1.6) * CFrame.Angles(-math.pi / 2, 0, 0)
	end
	self:Piesa("Decor", "Butoi", cf * CFrame.new(0, -0.15, 0), nil, if self.Rng:NextNumber() < 0.5 then Color3.fromRGB(240, 176, 120) else self:Nuanta())
end

function Comun:Paleti(x: number, z: number, cati: number)
	local cf = self:PeInclinat(x, z, self.Rng:NextNumber(0, 360))
	for n = 0, cati - 1 do
		self:Piesa("Decor", "Palet", cf * CFrame.new(0, n * 0.74 - 0.1, 0) * CFrame.Angles(0, self.Rng:NextNumber(-0.12, 0.12), 0))
	end
end

function Comun:Container(x: number, z: number, grade: number, nuanta: Color3?)
	self:Piesa("Decor", "Container", self:Pe(x, z, grade) * CFrame.new(0, -0.3, 0), nil, nuanta or Color3.fromRGB(190, 166, 146))
end

-- Copaci uscați pe dealurile din afara gardului.
function Comun:Copaci(cati: number)
	local r = self.Rng
	for i = 1, cati do
		local unghi = i / cati * math.pi * 2 + r:NextNumber(-0.1, 0.1)
		local raza = r:NextNumber(150, 205)
		local x, z = math.cos(unghi) * raza, math.sin(unghi) * raza
		if math.abs(x) > 32 or z < 0 then -- drumul care vine spre poartă (și ce e lângă el) rămâne liber
			local copac = self:Piesa("Decor", "Copac", self:Pe(x, z, r:NextNumber(0, 360)) * CFrame.new(0, -0.8, 0), Vector3.one * r:NextNumber(0.7, 1.25))
			copac.CastShadow = false
		end
	end
end

-- Stâlp de iluminat cu două lămpi.
function Comun:Lumina(x: number, z: number, grade: number)
	local stalp = self:Grup("StalpIluminat", "Lumini")
	local cf = self:Pe(x, z, grade)
	self:Piesa(stalp, "StalpLampa", cf)
	self:Part(stalp, "Baza", Vector3.new(1.6, 1, 1.6), cf * CFrame.new(0, 0.2, 0), Color3.fromRGB(126, 120, 110), M.Concrete, { FaraUmbra = true })
	self:Part(stalp, "Brat", Vector3.new(7.6, 0.25, 0.25), cf * CFrame.new(0, 20.8, 0), GRI, M.Metal, { Mic = true })
	for _, s in { -1, 1 } do
		self:Piesa(stalp, "Lampa", cf * CFrame.new(s * 4.2, 20.65, 0))
	end
	self:Ocupa(x, z, 1.5)
end

-- ===== Utilaje (doar decor) =====

-- Macara cu electromagnet, care ține o epavă. cf: la sol, brațul spre -Z.
function Comun:Macara(cf: CFrame)
	local macara = self:Grup("Macara", "Utilaje")
	local corp = self:Piesa(macara, "Macara", cf * CFrame.new(0, -0.5, 0), nil, Color3.fromRGB(206, 182, 150))
	self:Coliziune(macara, Vector3.new(corp.Size.X * 0.95, 16, 27), cf * CFrame.new(0, 8, 4))
	-- Electromagnetul atârnă de cârlig.
	local magnet = cf * CFrame.new(0, 22, -17.2)
	self:Cilindru(macara, "Cablu", 3, 0.25, magnet * CFrame.new(0, -0.5, 0), NEGRU, M.Metal, { Mic = true })
	self:Cilindru(macara, "Magnet", 1.3, 7, magnet * CFrame.new(0, -2.6, 0), Color3.fromRGB(58, 55, 53), M.Metal)
	self:Cilindru(macara, "MiezMagnet", 1, 3.4, magnet * CFrame.new(0, -1.6, 0), RUGINA, M.CorrodedMetal, { Mic = true })
	self:Piesa(macara, "Epava4", magnet * CFrame.new(0, -7.7, 0) * CFrame.Angles(0.05, 0.5, 0.04), nil, NUANTE[1])
	self:Ocupa(cf.X, cf.Z, 16)
end

-- Presa de mașini. cf: la sol, cu fața spre -Z.
function Comun:Presa(cf: CFrame)
	local presa = self:Grup("Presa", "Utilaje")
	local corp = self:Piesa(presa, "Presa", cf * CFrame.new(0, -0.5, 0), nil, Color3.fromRGB(176, 158, 140))
	self:Coliziune(presa, Vector3.new(corp.Size.X, 12, corp.Size.Z * 0.8), cf * CFrame.new(0, 6, 0))
	self:Ocupa(cf.X, cf.Z, 12)
end

-- Piesele care stau una peste alta: mașini, baloturi, cauciucuri.
local STIVUITE = { Epava = true, Cub = true, Cauciucuri = true }

-- Așază fiecare piesă din stive exact pe cea de sub ea (după forma adevărată a modelului),
-- de jos în sus: nimic nu plutește și nimic nu intră în piesa de dedesubt.
function Comun:AseazaStivele()
	for nr, grup in self.Zone.Epave:GetChildren() do
		local piese = {}
		for _, p in grup:GetDescendants() do
			if p:IsA("MeshPart") and STIVUITE[p.Name] then
				table.insert(piese, p)
			end
		end
		local function jos(p: BasePart): number
			return p.Position.Y - p.Size.Y / 2
		end
		-- O piesă mutată poate muta și ce e peste ea, așa că repetăm până nu se mai mișcă nimic.
		for _ = 1, 5 do
			table.sort(piese, function(a, b)
				return jos(a) < jos(b)
			end)
			local mutat = false
			for _, piesa in piese do
				-- Doar piesele care încep clar mai jos; cele de alături (la același nivel) nu o țin.
				local dedesubt = {}
				for _, alta in piese do
					if jos(alta) < jos(piesa) - 1 then
						table.insert(dedesubt, alta)
					end
				end
				if #dedesubt > 0 and math.abs(Sprijin.Aseaza(piesa, dedesubt, 0.25)) > 0.02 then
					mutat = true
				end
			end
			if not mutat then
				break
			end
		end
		if nr % 10 == 0 then
			task.wait()
		end
	end
end

-- Pune harta terminată în ServerStorage/Harti, în locul versiunii vechi. Terenul e păstrat în ea
-- ca TerrainRegion, apoi șters din Workspace. Întoarce câte piese are harta.
function Comun:Gata(): number
	self:AseazaStivele()
	require(script.Parent.FaraIarba).SubDrumuri(self.Model) -- fără iarbă prin drumul porții
	local ManagerHarti = require(game:GetService("ServerScriptService").ManagerHarti)
	ManagerHarti.CopiazaTerenul(self.Model, Vector3.zero)
	if self.TerenLume then
		ManagerHarti.LipesteTeren(self.TerenLume, Vector3.zero) -- orașul de la origine, înapoi cum era
	else
		ManagerHarti.StergeTerenul(Vector3.zero)
	end
	local nr = 0
	for _, obiect in self.Model:GetDescendants() do
		if obiect:IsA("BasePart") then
			nr += 1
		end
	end
	local folder = ServerStorage.Harti
	local veche = folder:FindFirstChild(self.Model.Name)
	if veche then
		veche:Destroy()
	end
	self.Model.Parent = folder
	return nr
end

return Comun
