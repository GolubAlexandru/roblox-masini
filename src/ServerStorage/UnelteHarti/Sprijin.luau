-- Sprijin (ModuleScript) – pus în ServerStorage → UnelteHarti
-- Așază o mașină (sau un balot) exact pe ce e sub ea, ca să nu plutească și să nu intre în ea.
-- Citește forma adevărată a modelului (nu cutia din jurul lui): pentru fiecare punct de pe
-- „podea” știm cât de sus e acoperișul și cât de jos sunt roțile.
-- Se folosește DOAR în Studio, când construim o hartă.

local AssetService = game:GetService("AssetService")
local ServerStorage = game:GetService("ServerStorage")

local NX, NZ = 24, 48 -- câte puncte măsurăm pe lățime și pe lungime

type Forma = { Sus: { number }, Jos: { number } } -- înălțimi între 0 și 1, câte una pe punct

local Sprijin = {}
local forme: { [string]: Forma | false } = {}

-- Ce model din bibliotecă e piesa (copiile sunt redenumite, de exemplu „Epava”).
local function numeModel(piesa: any): string?
	for _, model: any in ServerStorage.PieseHarti:GetChildren() do
		if model:IsA("MeshPart") and model.MeshId == piesa.MeshId then
			return model.Name
		end
	end
	return nil
end

local function citesteForma(piesa: any): Forma | false
	local nume = numeModel(piesa)
	if not nume then
		return false
	end
	if forme[nume] ~= nil then
		return forme[nume] :: any
	end
	local ok, mesh: any = pcall(function()
		return AssetService:CreateEditableMeshAsync(Content.fromUri(piesa.MeshId))
	end)
	if not ok then
		warn("Sprijin: nu pot citi " .. nume, mesh)
		forme[nume] = false
		return false
	end
	local mn, mx = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, v in mesh:GetVertices() do
		local p = mesh:GetPosition(v)
		mn, mx = mn:Min(p), mx:Max(p)
	end
	local marime = mx - mn
	local sus, jos = table.create(NX * NZ, -1), table.create(NX * NZ, 2)
	local function pune(p: Vector3)
		local u = (p - mn) / marime
		local i = math.clamp(math.floor(u.X * NX), 0, NX - 1)
		local k = math.clamp(math.floor(u.Z * NZ), 0, NZ - 1)
		local idx = k * NX + i + 1
		sus[idx] = math.max(sus[idx], u.Y)
		jos[idx] = math.min(jos[idx], u.Y)
	end
	-- Fiecare triunghi e împărțit în puncte destul de dese cât să atingă toate căsuțele.
	for _, fata in mesh:GetFaces() do
		local v = mesh:GetFaceVertices(fata)
		local a, b, c = mesh:GetPosition(v[1]), mesh:GetPosition(v[2]), mesh:GetPosition(v[3])
		local function inCasute(d: Vector3): number
			local u = d / marime
			return math.max(math.abs(u.X) * NX, math.abs(u.Z) * NZ)
		end
		local n = math.ceil(math.max(inCasute(b - a), inCasute(c - a), inCasute(c - b)) * 2) + 1
		for i = 0, n do
			for j = 0, n - i do
				pune(a + (b - a) * (i / n) + (c - a) * (j / n))
			end
		end
	end
	mesh:Destroy()
	local forma = { Sus = sus, Jos = jos }
	forme[nume] = forma
	return forma
end

-- Cât de sus stă `sus` față de piesele `dedesubt`, separat pentru jumătatea din față și cea
-- din spate: distanța cea mai mică (negativ = intră în ele) și unde e (z, în piesă).
-- nil pentru o jumătate care nu are nimic sub ea.
local function distante(sus: any, dedesubt: { any }): (number?, number, number?, number)
	local fs = citesteForma(sus)
	if not fs then
		return nil, 0, nil, 0
	end
	local ms = sus.Size
	local minF: number?, zF = nil, 0
	local minS: number?, zS = nil, 0
	for _, jos in dedesubt do
		local fj = citesteForma(jos)
		if not fj then
			continue
		end
		local mj = jos.Size
		for k = 0, NZ - 1 do
			local z = ((k + 0.5) / NZ - 0.5) * ms.Z
			for i = 0, NX - 1 do
				local hs = fs.Jos[k * NX + i + 1]
				if hs <= 1 then
					local punct = sus.CFrame * Vector3.new(((i + 0.5) / NX - 0.5) * ms.X, (hs - 0.5) * ms.Y, z)
					local l = jos.CFrame:PointToObjectSpace(punct)
					local i2 = math.floor((l.X / mj.X + 0.5) * NX)
					local k2 = math.floor((l.Z / mj.Z + 0.5) * NZ)
					if i2 >= 0 and i2 < NX and k2 >= 0 and k2 < NZ then
						local hj = fj.Sus[k2 * NX + i2 + 1]
						if hj >= 0 then
							local d = punct.Y - (jos.CFrame * Vector3.new(l.X, (hj - 0.5) * mj.Y, l.Z)).Y
							if z < 0 then
								if not minF or d < minF then
									minF, zF = d, z
								end
							elseif not minS or d < minS then
								minS, zS = d, z
							end
						end
					end
				end
			end
		end
	end
	return minF, zF, minS, zS
end

-- Cât de sus stă `sus` față de `jos`, în cel mai apropiat punct (negativ = intră în ea).
-- nil dacă nu e deasupra ei.
function Sprijin.Distanta(sus: any, jos: any): number?
	local f, _, s = distante(sus, { jos })
	if f and s then
		return math.min(f, s)
	end
	return f or s
end

-- Pentru verificări: distanța sub față și sub spate.
Sprijin.Distante = distante

local INCLINARE_MAXIMA = math.rad(12)

-- Așază `piesa` pe piesele `dedesubt`, intrând în ele doar `adancime` studs (fierul se îndoaie
-- puțin sub greutate). Dacă sub față și sub spate e altă înălțime, o înclină puțin, ca să se
-- sprijine la ambele capete. Întoarce cât a mutat-o pe verticală (0 dacă nu e nimic sub ea).
function Sprijin.Aseaza(piesa: any, dedesubt: { any }, adancime: number): number
	local total = 0
	for _ = 1, 4 do
		local dF, zF, dS, zS = distante(piesa, dedesubt)
		if not dF and not dS then
			break
		end
		local urcaF = if dF then -dF - adancime else nil
		local urcaS = if dS then -dS - adancime else nil
		local urca, panta = 0, 0
		if urcaF and urcaS and zS - zF > 1 then
			-- Ridicăm cu `urca` la mijloc și cu `panta` pe fiecare stud spre spate.
			panta = math.clamp((urcaS - urcaF) / (zS - zF), -math.tan(INCLINARE_MAXIMA), math.tan(INCLINARE_MAXIMA))
			urca = math.max(urcaF - panta * zF, urcaS - panta * zS)
		else
			urca = (urcaF or urcaS) :: number
		end
		if math.abs(urca) < 0.01 and math.abs(panta) < 0.002 then
			break
		end
		piesa.CFrame = (piesa.CFrame + Vector3.yAxis * urca) * CFrame.Angles(-math.atan(panta), 0, 0)
		total += urca
	end
	return total
end

return Sprijin
