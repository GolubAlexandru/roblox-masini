-- FaraIarba (ModuleScript) – pus în ServerStorage → UnelteHarti
-- Iarba terenului crește prin Part-urile subțiri puse peste ea (asfalt, pietriș, parcări,
-- trotuare). Sub fiecare astfel de Part, iarba devine pământ; înălțimea terenului rămâne aceeași.
-- Se folosește DOAR în Studio, la sfârșitul construcției (Oras, Pista și fiecare hartă).

local FaraIarba = {}

local NUME = { Asfalt = true, Pietris = true, Parcare = true, Trotuar = true }
local GRUPURI = { Strazi = true, DrumPoarta = true, Asfalt = true }

-- E un Part plat de drum, pietriș, parcare sau trotuar?
function FaraIarba.EDrum(p: Instance): boolean
	if not p:IsA("BasePart") or p.Transparency >= 0.9 then
		return false
	end
	if p.Size.Y > 1.5 or math.min(p.Size.X, p.Size.Z) < 2.5 or math.abs(p.CFrame.UpVector.Y) < 0.95 then
		return false
	end
	local grup = p.Parent and p.Parent.Name or ""
	return NUME[p.Name] == true or GRUPURI[grup] == true
end

-- Schimbă iarba în pământ sub toate drumurile din `radacina`. Întoarce câți voxeli s-au schimbat.
function FaraIarba.SubDrumuri(radacina: Instance): number
	local teren = workspace.Terrain
	local schimbati = 0
	for _, p in radacina:GetDescendants() do
		if FaraIarba.EDrum(p) then
			local part = p :: BasePart
			-- Cutia din lume a Part-ului (poate fi puțin înclinat, pe pantă).
			local c, h = part.CFrame, part.Size / 2
			local r = Vector3.new(
				math.abs(c.RightVector.X) * h.X + math.abs(c.UpVector.X) * h.Y + math.abs(c.LookVector.X) * h.Z,
				math.abs(c.RightVector.Y) * h.X + math.abs(c.UpVector.Y) * h.Y + math.abs(c.LookVector.Y) * h.Z,
				math.abs(c.RightVector.Z) * h.X + math.abs(c.UpVector.Z) * h.Y + math.abs(c.LookVector.Z) * h.Z
			)
			-- Plus o celulă (4 studs) pe margini: terenul amestecă materialul cu celula vecină.
			local a = part.Position - r - Vector3.new(4, 0, 4)
			local b = part.Position + r + Vector3.new(4, 0, 4)
			local regiune = Region3.new(Vector3.new(a.X, a.Y - 12, a.Z), Vector3.new(b.X, b.Y + 4, b.Z)):ExpandToGrid(4)
			local materiale, ocupare = teren:ReadVoxels(regiune, 4)
			local schimbat = false
			for x = 1, #materiale do
				for y = 1, #materiale[x] do
					for z = 1, #materiale[x][y] do
						if materiale[x][y][z] == Enum.Material.Grass then
							materiale[x][y][z] = Enum.Material.Ground
							schimbati += 1
							schimbat = true
						end
					end
				end
			end
			if schimbat then
				teren:WriteVoxels(regiune, 4, materiale, ocupare)
			end
		end
	end
	return schimbati
end

return FaraIarba
