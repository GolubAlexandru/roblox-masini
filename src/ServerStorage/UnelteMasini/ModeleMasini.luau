-- ModeleMasini (ModuleScript) – pus în ServerStorage → UnelteMasini
-- Modelele 3D ale celor 5 mașini, făcute cu generate_mesh (Clasica cu o nuanță aurie în plus).
-- Construieste() reface folderul ServerStorage → ModeleMasini. Se folosește doar în Studio.
--
-- Fiecare model are:
--   Caroserie                     – mesh-ul mașinii, fără coliziune (pe el stau eticheta și promptul)
--   RoataFS, RoataFD, RoataSS, RoataSD – roțile (Față/Spate, Stânga/Dreapta), fără coliziune
--   Coliziune                     – o cutie invizibilă, ca mașina să nu se agațe în colțurile mesh-ului
-- Pivotul modelului e pe sol, sub mijlocul dintre roți; fața mașinii e spre -Z.
-- Măsurile de mai jos sunt cele de la generare; SCARA le mărește la construire,
-- ca un jucător (~5,5 studs) să încapă așezat în mașină.

local AssetService = game:GetService("AssetService")
local ServerStorage = game:GetService("ServerStorage")

local V = Vector3.new

local SCARA = 1.3

type Piesa = { Mesh: number, Textura: number, Marime: Vector3, Poz: Vector3 }
type Model3D = {
	Caroserie: Piesa,
	Roti: { [string]: Piesa },
	Nuanta: Color3?, -- colorează puțin textura caroseriei
	Metal: { Metalness: number, Roughness: number }?, -- hărți care fac caroseria metalică și lucioasă
	Sclipici: boolean?, -- particule mici, ca să se vadă de departe că e Legendară
}

-- Poz = mijlocul piesei, față de pivot. Măsurate după generare.
local MODELE: { [string]: Model3D } = {
	Rabla = {
		Caroserie = { Mesh = 129352763349480, Textura = 95640196430452, Marime = V(5.6, 4.283, 10.108), Poz = V(0, 2.27, -0.007) },
		Roti = {
			RoataFS = { Mesh = 107587328173068, Textura = 71566663667082, Marime = V(0.575, 1.839, 1.756), Poz = V(-2.142, 0.919, -3.104) },
			RoataFD = { Mesh = 118314332360954, Textura = 107771714627203, Marime = V(0.588, 1.834, 1.752), Poz = V(2.142, 0.919, -3.104) },
			RoataSS = { Mesh = 128370486826216, Textura = 86348641117146, Marime = V(0.581, 1.82, 1.759), Poz = V(-2.145, 0.92, 3.104) },
			RoataSD = { Mesh = 88998798138950, Textura = 78366927324727, Marime = V(0.593, 1.82, 1.756), Poz = V(2.145, 0.92, 3.104) },
		},
	},
	Dubita = {
		Caroserie = { Mesh = 113447504801114, Textura = 132737021391132, Marime = V(6, 4.858, 10.529), Poz = V(0, 3.096, 0.042) },
		Roti = {
			RoataFS = { Mesh = 133650293991900, Textura = 84669634579112, Marime = V(0.822, 1.863, 1.854), Poz = V(-2.202, 0.932, -3.07) },
			RoataFD = { Mesh = 87989777970333, Textura = 95192784672408, Marime = V(0.825, 1.861, 1.854), Poz = V(2.202, 0.932, -3.07) },
			RoataSS = { Mesh = 136831883335836, Textura = 114235953277659, Marime = V(0.827, 1.859, 1.819), Poz = V(-2.204, 0.932, 3.07) },
			RoataSD = { Mesh = 79433409080346, Textura = 72403206769952, Marime = V(0.825, 1.863, 1.826), Poz = V(2.204, 0.932, 3.07) },
		},
	},
	Coupe = {
		Caroserie = { Mesh = 115934572707459, Textura = 108399628337222, Marime = V(5.8, 3.212, 10.689), Poz = V(0, 2.103, -0.062) },
		Roti = {
			RoataFS = { Mesh = 74039922333881, Textura = 136939623372414, Marime = V(0.702, 1.951, 1.92), Poz = V(-2.362, 0.976, -3.102) },
			RoataFD = { Mesh = 91685611241774, Textura = 94734543350654, Marime = V(0.702, 1.948, 1.923), Poz = V(2.362, 0.976, -3.102) },
			RoataSS = { Mesh = 106605301381950, Textura = 139029346213155, Marime = V(0.703, 1.946, 1.884), Poz = V(-2.363, 0.976, 3.102) },
			RoataSD = { Mesh = 77475750058946, Textura = 103786270581459, Marime = V(0.709, 1.951, 1.889), Poz = V(2.363, 0.976, 3.102) },
		},
	},
	Electrica = {
		Caroserie = { Mesh = 117067901768331, Textura = 75625288752534, Marime = V(5.4, 3.88, 9.735), Poz = V(0, 2.494, -0.067) },
		Roti = {
			RoataFS = { Mesh = 87631549693680, Textura = 94558220888166, Marime = V(0.679, 1.679, 1.624), Poz = V(-2.122, 0.84, -3.075) },
			RoataFD = { Mesh = 125327788129513, Textura = 74749485777756, Marime = V(0.676, 1.679, 1.625), Poz = V(2.122, 0.84, -3.075) },
			RoataSS = { Mesh = 77537118520522, Textura = 80030271910971, Marime = V(0.689, 1.663, 1.613), Poz = V(-2.13, 0.84, 3.075) },
			RoataSD = { Mesh = 77570446112595, Textura = 83429737694893, Marime = V(0.687, 1.662, 1.609), Poz = V(2.13, 0.84, 3.075) },
		},
	},
	Clasica = {
		Caroserie = { Mesh = 103907752376340, Textura = 80883722671870, Marime = V(6.4, 3.846, 11.111), Poz = V(0, 2.584, 0.041) },
		Roti = {
			RoataFS = { Mesh = 101130017629224, Textura = 82847464345145, Marime = V(1.164, 2.258, 2.263), Poz = V(-2.574, 1.129, -3.374) },
			RoataFD = { Mesh = 110555251584354, Textura = 88567832331585, Marime = V(1.151, 2.256, 2.267), Poz = V(2.574, 1.129, -3.374) },
			RoataSS = { Mesh = 101833126668310, Textura = 126472722531518, Marime = V(1.163, 2.262, 2.145), Poz = V(-2.578, 1.129, 3.374) },
			RoataSD = { Mesh = 123106381015982, Textura = 81764150061083, Marime = V(1.161, 2.26, 2.141), Poz = V(2.578, 1.129, 3.374) },
		},
		Nuanta = Color3.fromRGB(255, 222, 120),
		-- Metalness: harta albă (metal 100%) a materialului „AurClasica” (generate_material).
		-- Roughness: o hartă neagră (rugozitate 0, lustruit ca oglinda), luată din „AsfaltCrapat”.
		Metal = { Metalness = 129255632762685, Roughness = 110528630998154 },
		Sclipici = true,
	},
}

local ModeleMasini = {}

local function uri(id: number): string
	return "rbxassetid://" .. string.format("%d", id)
end

local function meshPart(nume: string, p: Piesa, date: Model3D?): MeshPart
	local mesh: any = AssetService:CreateMeshPartAsync(Content.fromUri(uri(p.Mesh)), {
		CollisionFidelity = Enum.CollisionFidelity.Box,
		RenderFidelity = Enum.RenderFidelity.Automatic,
	})
	mesh.Name = nume
	mesh.Size = p.Marime * SCARA
	mesh.CFrame = CFrame.new(p.Poz * SCARA)
	mesh.Material = Enum.Material.SmoothPlastic
	mesh.TextureID = uri(p.Textura)
	mesh.Anchored = true
	mesh.CanCollide = false -- coliziunea e cutia invizibilă
	mesh.CanTouch = false
	mesh.CanQuery = false
	if date and (date.Nuanta or date.Metal) then
		local suprafata: any = Instance.new("SurfaceAppearance")
		suprafata.ColorMap = uri(p.Textura)
		if date.Nuanta then
			suprafata.Color = date.Nuanta
		end
		if date.Metal then
			suprafata.MetalnessMap = uri(date.Metal.Metalness)
			suprafata.RoughnessMap = uri(date.Metal.Roughness)
		end
		suprafata.Parent = mesh
	end
	return mesh
end

-- Particule aurii, puține și mici, în jurul caroseriei.
local function sclipici(parinte: BasePart)
	local p = Instance.new("ParticleEmitter")
	p.Name = "Sclipici"
	p.Rate = 7
	p.Brightness = 3
	p.Lifetime = NumberRange.new(0.8, 1.4)
	p.Speed = NumberRange.new(0.2, 0.6)
	p.SpreadAngle = Vector2.new(180, 180)
	p.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.5), NumberSequenceKeypoint.new(1, 0) })
	p.Color = ColorSequence.new(Color3.fromRGB(255, 225, 120))
	p.LightEmission = 1
	p.Transparency = NumberSequence.new(0.2)
	p.Shape = Enum.ParticleEmitterShape.Box
	p.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	p.Parent = parinte
end

function ModeleMasini.Construieste(): number
	local folder = Instance.new("Folder")
	folder.Name = "ModeleMasini"
	local nr = 0
	for tip, date in MODELE do
		local model = Instance.new("Model")
		model.Name = tip
		local caroserie = meshPart("Caroserie", date.Caroserie, date)
		caroserie.Parent = model
		for nume, roata in date.Roti do
			local r = meshPart(nume, roata)
			r.CastShadow = false
			r.Parent = model
		end
		if date.Sclipici then
			sclipici(caroserie)
		end

		-- Cutia de coliziune: de la jumătatea roților până puțin sub acoperiș.
		local m, poz = date.Caroserie.Marime * SCARA, date.Caroserie.Poz * SCARA
		local jos = date.Roti.RoataFS.Marime.Y * SCARA / 2
		local sus = poz.Y + m.Y / 2 - 0.4
		local cutie = Instance.new("Part")
		cutie.Name = "Coliziune"
		cutie.Size = V(m.X - 0.2, sus - jos, m.Z - 0.2)
		cutie.CFrame = CFrame.new(0, (jos + sus) / 2, poz.Z)
		cutie.Transparency = 1
		cutie.Anchored = true
		cutie.CanTouch = false
		cutie.CastShadow = false
		cutie.Parent = model

		model.PrimaryPart = caroserie
		caroserie.PivotOffset = caroserie.CFrame:Inverse() -- pivotul pe sol, în originea modelului
		model.Parent = folder
		nr += 1
	end
	local veche = ServerStorage:FindFirstChild("ModeleMasini")
	if veche then
		veche:Destroy()
	end
	folder.Parent = ServerStorage
	return nr
end

return ModeleMasini
