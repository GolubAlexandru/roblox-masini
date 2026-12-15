-- Lume (ModuleScript) – pus în ServerStorage → UnelteHarti
-- Construiește lumea de bază, care NU se schimbă la reset: terenul mare, câmpul din cele două
-- locuri de junkyard, drumurile de legătură, indicatorul spre junkyard-ul deschis, spawn-ul din
-- piață și marginile lumii. Rulezi în bara de comenzi, cu jocul oprit:
--
--   require(game.ServerStorage.UnelteHarti.Lume).Construieste()
--
-- ATENȚIE: rescrie tot terenul lumii și modelul Workspace.Lume (orașul și pista vin peste el).
--
-- Schița (nordul e -Z):
--   junkyard loc A (-264, -500)   junkyard loc B (264, -500)    câte 512 x 512 de teren
--   ======== centura z = -222 ========
--   oraș 400 x 400 în jurul (0, 0)      pista de drag la est, x 260 ... 1060

local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local ManagerHarti = require(ServerScriptService.ManagerHarti)

local M = Enum.Material
local T = workspace.Terrain

-- Toată lumea, în studs (x, z). Multipli de 4, ca să cadă pe celulele terenului.
local LUME_MIN, LUME_MAX = Vector2.new(-760, -980), Vector2.new(1240, 400)
local CEL_JOS, CEL_SUS = -6, 16 -- terenul merge de la -24 la 64 studs
local JUMATATE_LOC = 256 -- jumătate din pătratul de teren al unui junkyard

-- Zonele plate, unde vin orașul, pista și junkyard-urile (x1, z1, x2, z2).
local ZONE_PLATE = {
	{ -232, -232, 232, 232 }, -- orașul
	{ 232, -96, 1072, 152 }, -- pista de drag
	{ -524, -760, 524, -196 }, -- cele două locuri de junkyard și centura
}

-- Drumuri de pietriș provizorii (x1, z1, x2, z2, lățime). Orașul le va acoperi cu asfalt.
local DRUMURI = {
	{ -264, -222, 264, -222, 16 }, -- centura de sub junkyard-uri
	{ -264, -250, -264, -222, 15 }, -- intrarea în locul A (se leagă de drumul hărții)
	{ 264, -250, 264, -222, 15 }, -- intrarea în locul B
	{ 0, -222, 0, -16, 16 }, -- din piață spre centură
}

local Lume = {}

local function neted(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Cât de departe e punctul de zonele plate (0 = înăuntru).
local function distantaLaZone(x: number, z: number): number
	local cea = math.huge
	for _, r in ZONE_PLATE do
		local dx = math.max(r[1] - x, 0, x - r[3])
		local dz = math.max(r[2] - z, 0, z - r[4])
		cea = math.min(cea, math.sqrt(dx * dx + dz * dz))
	end
	return cea
end

local function distantaLaDrum(x: number, z: number): number
	local cea = math.huge
	for _, d in DRUMURI do
		local a, b, p = Vector2.new(d[1], d[2]), Vector2.new(d[3], d[4]), Vector2.new(x, z)
		local ab = b - a
		local t = math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1)
		cea = math.min(cea, (p - (a + ab * t)).Magnitude - d[5] / 2)
	end
	return cea
end

-- În ce loc de junkyard e punctul (coordonatele față de centrul lui), sau nil.
local function locJunkyard(x: number, z: number): Vector3?
	for _, p in ManagerHarti.Pozitii do
		if math.abs(x - p.X) < JUMATATE_LOC and math.abs(z - p.Z) < JUMATATE_LOC then
			return Vector3.new(x - p.X, 0, z - p.Z)
		end
	end
	return nil
end

-- Câmpul din locul gol: iarbă cu mici denivelări, la 0 pe margini (același în ambele locuri).
local function camp(lx: number, lz: number): (number, Enum.Material)
	local margine = math.max(math.abs(lx), math.abs(lz))
	local n1, n2 = math.noise(lx / 40, lz / 40, 3.1), math.noise(lx / 13, lz / 13, 5.7)
	local h = (n1 * 1.2 + n2 * 0.4) * neted((JUMATATE_LOC - margine) / 34)
	return h, if n2 > 0.3 then M.Ground else M.Grass
end

local function inaltime(x: number, z: number): (number, Enum.Material)
	local loc = locJunkyard(x, z)
	if loc then
		return camp(loc.X, loc.Z)
	end
	local n1, n2 = math.noise(x / 90, z / 90, 7.3), math.noise(x / 23, z / 23, 8.9)
	local drum = distantaLaDrum(x, z)
	local d = distantaLaZone(x, z)
	-- Pe zonele plate: mici denivelări, drept pe drumuri, în piață și lângă junkyard-uri.
	local h = n2 * 0.6
	local langaLoc = math.huge
	for _, p in ManagerHarti.Pozitii do
		local dx = math.max(math.abs(x - p.X) - JUMATATE_LOC, 0)
		local dz = math.max(math.abs(z - p.Z) - JUMATATE_LOC, 0)
		langaLoc = math.min(langaLoc, math.sqrt(dx * dx + dz * dz))
	end
	h *= neted(langaLoc / 24) * neted((Vector2.new(x, z).Magnitude - 30) / 20)
	-- În afara zonelor: dealuri care cresc spre marginea lumii, ca să nu se vadă capătul ei.
	if d > 0 then
		local t = neted(d / 160)
		h += t * (24 + 14 * n1) + t * 3 * math.noise(x / 31, z / 31, 2.2)
	end
	h *= math.clamp(drum / 6, 0, 1)
	local e = math.min(x - LUME_MIN.X, LUME_MAX.X - x, z - LUME_MIN.Y, LUME_MAX.Y - z)
	if e < 90 then
		h += (1 - e / 90) ^ 2 * 34
	end
	h = math.clamp(h, -2, (CEL_SUS - 1) * 4)

	local material = M.Grass
	if drum < n2 * 2 then
		material = M.Asphalt -- pietrișul (MaterialService îl face pietriș, ca în junkyard)
	elseif n2 > 0.32 or (d > 0 and n1 + n2 > 0.55) then
		material = M.Ground
	end
	return h, material
end

-- Scrie terenul fâșie cu fâșie, ca Studio să nu înghețe.
local function scrieTerenul()
	local straturi = CEL_SUS - CEL_JOS
	local x0, x1 = LUME_MIN.X / 4, LUME_MAX.X / 4
	local z0, z1 = LUME_MIN.Y / 4, LUME_MAX.Y / 4
	local nz = z1 - z0
	local PAS = 16
	for inceput = x0, x1 - 1, PAS do
		local lat = math.min(PAS, x1 - inceput)
		local materiale, ocupare = table.create(lat), table.create(lat)
		for ix = 1, lat do
			local matX, ocX = table.create(straturi), table.create(straturi)
			for iy = 1, straturi do
				matX[iy], ocX[iy] = table.create(nz, M.Air), table.create(nz, 0)
			end
			for iz = 1, nz do
				local h, material = inaltime((inceput + ix - 0.5) * 4, (z0 + iz - 0.5) * 4)
				for iy = 1, straturi do
					local plin = math.clamp((h - (CEL_JOS + iy - 1) * 4) / 4, 0, 1)
					if plin > 0 then
						matX[iy][iz], ocX[iy][iz] = material, plin
					end
				end
			end
			materiale[ix], ocupare[ix] = matX, ocX
		end
		local jos = Vector3.new(inceput, CEL_JOS, z0) * 4
		local sus = Vector3.new(inceput + lat, CEL_SUS, z1) * 4
		T:WriteVoxels(Region3.new(jos, sus), 4, materiale, ocupare)
		task.wait()
	end
end

-- Înălțimea pământului într-un punct (terenul scris la 0 are suprafața pe la 2 studs).
local function sol(x: number, z: number): number
	local filtru = RaycastParams.new()
	filtru.FilterType = Enum.RaycastFilterType.Include
	filtru.FilterDescendantsInstances = { T }
	local lovit = workspace:Raycast(Vector3.new(x, 200, z), Vector3.new(0, -300, 0), filtru)
	return if lovit then lovit.Position.Y else 0
end

local function part(parinte: Instance, nume: string, marime: Vector3, cf: CFrame, culoare: Color3, material: Enum.Material, invizibil: boolean?): Part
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
	if invizibil then
		p.Transparency = 1
		p.CanQuery = false
		p.CastShadow = false
	end
	p.Parent = parinte
	return p
end

-- Indicatorul de la capătul drumului din piață. Textul „Sageata” îl schimbă ManagerHarti la reset.
local function indicator(parinte: Instance)
	local model = Instance.new("Model")
	model.Name = "IndicatorJunkyard"
	local baza = CFrame.new(0, sol(0, -238), -238) -- fața spre sud, spre cine vine din oraș
	local stalp = Color3.fromRGB(96, 92, 88)
	for _, x in { -6.5, 6.5 } do
		local c = part(model, "Stalp", Vector3.new(11, 0.6, 0.6), baza * CFrame.new(x, 5, 0) * CFrame.Angles(0, 0, math.pi / 2), stalp, M.CorrodedMetal)
		c.Shape = Enum.PartType.Cylinder
	end
	local panou = part(model, "Panou", Vector3.new(15, 4.2, 0.3), baza * CFrame.new(0, 8.6, 0.4), Color3.fromRGB(116, 74, 50), M.CorrodedMetal)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back -- spre +Z (sud)
	gui.LightInfluence = 0.6
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	local text = Instance.new("TextLabel")
	text.Name = "Sageata"
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.Bangers
	text.TextScaled = true
	text.TextColor3 = Color3.fromRGB(242, 206, 128)
	text.Text = "◀  JUNKYARD"
	text.Parent = gui
	gui.Parent = panou
	model.Parent = parinte
end

function Lume.Construieste(): string
	scrieTerenul()
	task.wait(0.5)

	-- Câmpul din locul gol: îl păstrăm ca să-l punem înapoi când pleacă o hartă.
	local vechi = ServerStorage:FindFirstChild("TerenGol")
	if vechi then
		vechi:Destroy()
	end
	local gol = ManagerHarti.CopieTeren(ManagerHarti.Pozitii[1])
	gol.Name = "TerenGol"
	gol.Parent = ServerStorage

	local veche = workspace:FindFirstChild("Lume")
	if veche then
		veche:Destroy()
	end
	local lume = Instance.new("Model")
	lume.Name = "Lume"
	local margini = Instance.new("Folder")
	margini.Name = "Margini"
	margini.Parent = lume

	-- Pereți invizibili la marginea lumii, pe vârful dealurilor.
	local gri = Color3.fromRGB(96, 92, 88)
	local a, b = LUME_MIN + Vector2.new(24, 24), LUME_MAX - Vector2.new(24, 24)
	local mijloc = (a + b) / 2
	for _, l in {
		{ Vector3.new(b.X - a.X + 4, 400, 4), Vector3.new(mijloc.X, 170, a.Y) },
		{ Vector3.new(b.X - a.X + 4, 400, 4), Vector3.new(mijloc.X, 170, b.Y) },
		{ Vector3.new(4, 400, b.Y - a.Y + 4), Vector3.new(a.X, 170, mijloc.Y) },
		{ Vector3.new(4, 400, b.Y - a.Y + 4), Vector3.new(b.X, 170, mijloc.Y) },
	} do
		part(margini, "PereteInvizibil", l[1], CFrame.new(l[2]), gri, M.SmoothPlastic, true)
	end
	-- Plasă de siguranță sub toată lumea, dacă terenul se încarcă mai greu pe un telefon.
	local c = (LUME_MIN + LUME_MAX) / 2
	part(margini, "Siguranta", Vector3.new(LUME_MAX.X - LUME_MIN.X, 2, LUME_MAX.Y - LUME_MIN.Y), CFrame.new(c.X, -27, c.Y), gri, M.SmoothPlastic, true)

	-- Spawn-ul din piață. Îl pornește ManagerHarti doar când ConfigMasini.LocSpawn = "Piata".
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "SpawnPiata"
	spawn.Size = Vector3.new(16, 1, 12)
	spawn.CFrame = CFrame.new(0, sol(0, 0) - 0.4, 0)
	spawn.Color = Color3.fromRGB(120, 112, 100)
	spawn.Material = M.Concrete
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Enabled = false
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = lume

	indicator(lume)
	lume.Parent = workspace

	local nr = 0
	for _, o in lume:GetDescendants() do
		if o:IsA("BasePart") then
			nr += 1
		end
	end
	return string.format("Lumea e gata: %d piese, teren %d x %d studs.", nr, LUME_MAX.X - LUME_MIN.X, LUME_MAX.Y - LUME_MIN.Y)
end

return Lume
