-- Piese (ModuleScript) – pus în ServerStorage → UnelteHarti
-- Biblioteca de modele 3D din care sunt făcute hărțile. Fiecare hartă refolosește aceleași modele,
-- ca telefonul să le încarce o singură dată.
-- Construieste() reface folderul ServerStorage → PieseHarti. Se folosește doar în Studio.

local AssetService = game:GetService("AssetService")
local ServerStorage = game:GetService("ServerStorage")

local VOPSEA = Color3.fromRGB(104, 100, 94)

-- Mesh, Textura: ID-urile din Roblox. Marime: în studs.
-- FaraColiziune: coliziunea e făcută separat, din blocuri invizibile (vezi Comun).
local PIESE = {
	-- Făcute de noi cu generate_mesh și generate_texture.
	Epava1 = { Mesh = 70860803732691, Textura = 104503934001373, Marime = Vector3.new(6.27, 4.59, 11.7) },
	Epava2 = { Mesh = 89101001402008, Textura = 129877962769589, Marime = Vector3.new(6.26, 4.24, 11.35) },
	Epava3 = { Mesh = 108625763507023, Textura = 97111492328060, Marime = Vector3.new(6.49, 5.07, 13.73) },
	Epava4 = { Mesh = 125578413673351, Textura = 133775759309145, Marime = Vector3.new(6.15, 4.6, 11.26) },
	-- Ziduri întregi dintr-o singură bucată, pentru labirint (lungimea e pe X).
	Zid1 = { Mesh = 77365689255314, Textura = 132585784102703, Marime = Vector3.new(22.4, 12, 7.2) },
	Zid2 = { Mesh = 106902054432848, Textura = 95099478355168, Marime = Vector3.new(22.4, 11.4, 7.4) },
	ContainerUsor = { Mesh = 119672769724721, Textura = 72945722857216, Marime = Vector3.new(20.5, 8.2, 7.6) },
	Epava5 = { Mesh = 108513305263163, Textura = 117619189438979, Marime = Vector3.new(6.1, 5.1, 11.2) },
	Duba = { Mesh = 84467662843430, Textura = 102448232814978, Marime = Vector3.new(6.7, 6.2, 12.8) },
	Turtita = { Mesh = 82806135242930, Textura = 119045942175706, Marime = Vector3.new(6.2, 2.2, 11.6) },
	Cub = { Mesh = 94220458004503, Textura = 124555370769939, Marime = Vector3.new(6, 4.4, 5.45) },
	Butoi = { Mesh = 87857649246436, Textura = 106407686232440, Marime = Vector3.new(2.4, 3.38, 2.38) },
	Cauciucuri = { Mesh = 118655759454721, Textura = 136088572134593, Marime = Vector3.new(3.1, 3.46, 3.05) },
	Resturi = { Mesh = 96334619473862, Textura = 129325972043061, Marime = Vector3.new(7.41, 4.5, 6.7) },
	Gramada = { Mesh = 111649594014136, Textura = 98469907861699, Marime = Vector3.new(21.15, 10.35, 20.9), Forma = "Hull" },
	Poarta = { Mesh = 121138040822569, Textura = 124552038972707, Marime = Vector3.new(25.28, 19.8, 4.12), FaraColiziune = true },
	Presa = { Mesh = 128602269935401, Textura = 130065123825403, Marime = Vector3.new(18.78, 16.5, 12.84), FaraColiziune = true },
	Macara = { Mesh = 117080823209242, Textura = 95041173924653, Marime = Vector3.new(16.8, 39.3, 35.5), FaraColiziune = true },
	-- Pentru depozit (Harta3).
	Stivuitor = { Mesh = 93731236485916, Textura = 120828796817235, Marime = Vector3.new(4.4, 6.79, 8.24) },
	Raft = { Mesh = 94882113234921, Textura = 116328956487652, Marime = Vector3.new(8, 11.2, 4.8) },
	Bariera = { Mesh = 103233424365648, Textura = 122754405895951, Marime = Vector3.new(6.05, 2.72, 2.2) },
	Remorcare = { Mesh = 125549815189969, Textura = 123573923558364, Marime = Vector3.new(7.6, 12, 13.73) },
	PePaleti = { Mesh = 115866296966241, Textura = 75509837572256, Marime = Vector3.new(6, 4.55, 12.6) },
	Macarita = { Mesh = 133449370005192, Textura = 124472021545891, Marime = Vector3.new(2.33, 7, 5.07) },
	Baraca = { Mesh = 112478049241522, Textura = 137401783452104, Marime = Vector3.new(15.01, 12.1, 12.37) },
	-- Din Creator Store (gratuite): 91360419822547, 9271278645, 129278957629892, 2953179150.
	Container = { Mesh = 128023625329113, Textura = 90700777119233, Marime = Vector3.new(19, 8.6, 7.87) },
	Palet = { Mesh = 9194629090, Textura = 9194636456, Marime = Vector3.new(6.2, 0.74, 4.6) },
	StalpLampa = { Mesh = 100043244170387, Marime = Vector3.new(0.45, 21.15, 0.4), Culoare = VOPSEA, Material = Enum.Material.Metal },
	Lampa = { Mesh = 123243435752185, Marime = Vector3.new(2.5, 0.28, 1.2), Culoare = VOPSEA, Material = Enum.Material.Metal, FaraColiziune = true },
	-- Orașul: clădiri vechi și decor de stradă, făcute de noi cu generate_mesh. Fața = -Z.
	Bloc3 = { Mesh = 88907659855034, Textura = 125267167093701, Marime = Vector3.new(20.14, 30, 14.21) },
	Caramida2 = { Mesh = 80671433230043, Textura = 85714183912733, Marime = Vector3.new(19.84, 22, 17.03) },
	Magazin = { Mesh = 133734993141115, Textura = 128163699585896, Marime = Vector3.new(17.28, 14, 16.92) },
	Birouri4 = { Mesh = 95779469450941, Textura = 91593559929267, Marime = Vector3.new(21.93, 29.59, 20) },
	Restaurant = { Mesh = 92120681755479, Textura = 75888549323486, Marime = Vector3.new(25.67, 14, 14.58) },
	Hala = { Mesh = 82617505326074, Textura = 134821733186211, Marime = Vector3.new(23.61, 18, 18.25) },
	Casa = { Mesh = 111733550786501, Textura = 103512664392731, Marime = Vector3.new(16.94, 20, 15.78) },
	Benzinarie = { Mesh = 107704016935849, Textura = 89671669179994, Marime = Vector3.new(26.58, 16, 20.65) },
	-- Semaforul are brațul peste drum: coliziunea e doar stâlpul (vezi Oras).
	Semafor = { Mesh = 134798746043931, Textura = 127567776939457, Marime = Vector3.new(8.18, 12.51, 2), FaraColiziune = true },
	StalpOras = { Mesh = 86532824129708, Textura = 100231776267578, Marime = Vector3.new(4, 14.96, 2.55) },
	Banca = { Mesh = 75655932121448, Textura = 81193264885125, Marime = Vector3.new(5.11, 2.59, 2) },
	Hidrant = { Mesh = 90132440097188, Textura = 110931608584179, Marime = Vector3.new(1.6, 2.48, 1.37) },
	Cos = { Mesh = 140273571770782, Textura = 74561930157782, Marime = Vector3.new(2, 2.96, 1.81) },
	Fantana = { Mesh = 134012827798726, Textura = 87075222279388, Marime = Vector3.new(12.06, 10, 12.11), Forma = "Hull" },
	-- Drumul spre junkyard și periferia orașului.
	StalpCurent = { Mesh = 80693704990043, Textura = 101551920270419, Marime = Vector3.new(6, 13.9, 1.14), FaraColiziune = true },
	PanouReclama = { Mesh = 131997212176978, Textura = 127915077129009, Marime = Vector3.new(10.63, 18, 2.01) },
	Cabina = { Mesh = 138749446183371, Textura = 108139796907226, Marime = Vector3.new(10.41, 10, 8.73) },
	GardLemn = { Mesh = 106512621956625, Textura = 112791833471924, Marime = Vector3.new(4.2, 4, 0.69), FaraColiziune = true },
	-- Fațada garajului: hala de service cu 3 uși, biroul, rampe și cric (firma o face Garaj din Part-uri).
	HalaService = { Mesh = 101446690549781, Textura = 122557583688459, Marime = Vector3.new(39.88, 20, 22.58) },
	Birou = { Mesh = 70382400780921, Textura = 135916910205917, Marime = Vector3.new(9.38, 10, 8.08) },
	Rampe = { Mesh = 129297829724616, Textura = 106132583626246, Marime = Vector3.new(2, 2.5, 2.84), FaraColiziune = true },
	Cric = { Mesh = 75229513785731, Textura = 75748174260142, Marime = Vector3.new(0.89, 1.4, 1.34), FaraColiziune = true },
	-- Interiorul garajului (vezi GarajInterior). Liftul și lămpile sunt din Part-uri.
	MasaLucru = { Mesh = 126695542044206, Textura = 111345650284077, Marime = Vector3.new(6.37, 3.12, 3.5) },
	PanouScule = { Mesh = 124116047683951, Textura = 101122846975033, Marime = Vector3.new(3.18, 3.65, 0.6), FaraColiziune = true },
	DulapScule = { Mesh = 130827846213110, Textura = 88648109200961, Marime = Vector3.new(2.63, 5, 2.09) },
	RaftPiese = { Mesh = 127197925151895, Textura = 133584286076850, Marime = Vector3.new(5.31, 6.76, 2.6) },
	Compresor = { Mesh = 99853944355286, Textura = 126010988198880, Marime = Vector3.new(2.05, 4.5, 1.64) },
	Aspirator = { Mesh = 138548968413125, Textura = 89795463824354, Marime = Vector3.new(1.28, 1.92, 2), FaraColiziune = true },
	Galeti = { Mesh = 135543890450400, Textura = 117757463968082, Marime = Vector3.new(2.1, 1.6, 1.32), FaraColiziune = true },
	Furtun = { Mesh = 72666855391312, Textura = 106183817816724, Marime = Vector3.new(1.75, 1.49, 1.4), FaraColiziune = true },
	CaruciorScule = { Mesh = 112613175398939, Textura = 113968813331408, Marime = Vector3.new(2.71, 3.2, 1.49) },
	LampaTrepied = { Mesh = 74330309026066, Textura = 106306383476086, Marime = Vector3.new(2.5, 4.4, 1.86), FaraColiziune = true },
	MotorStand = { Mesh = 108058816916011, Textura = 74201730336173, Marime = Vector3.new(3, 3.87, 2.34) },
	AparatPresiune = { Mesh = 86984658120937, Textura = 104287773032519, Marime = Vector3.new(1.52, 2.6, 1.49), FaraColiziune = true },
	RaftDetergent = { Mesh = 98199622259004, Textura = 98351690178205, Marime = Vector3.new(2.67, 5, 1.41), FaraColiziune = true },
	Copac = { Mesh = 430327773, Marime = Vector3.new(23.3, 25.1, 21), Culoare = Color3.fromRGB(96, 80, 64), Material = Enum.Material.Wood, FaraColiziune = true },
}

local Piese = {}

local function uri(id: number): string
	return "rbxassetid://" .. string.format("%d", id)
end

function Piese.Construieste(): number
	local folder = Instance.new("Folder")
	folder.Name = "PieseHarti"
	local nr = 0
	for nume, p: any in PIESE do
		local mesh: any = AssetService:CreateMeshPartAsync(Content.fromUri(uri(p.Mesh)), {
			CollisionFidelity = if p.Forma then Enum.CollisionFidelity[p.Forma] else Enum.CollisionFidelity.Box,
			RenderFidelity = Enum.RenderFidelity.Automatic,
		})
		mesh.Name = nume
		mesh.Size = p.Marime
		mesh.CFrame = CFrame.new()
		mesh.Color = p.Culoare or Color3.fromRGB(163, 162, 165)
		mesh.Material = p.Material or Enum.Material.SmoothPlastic
		mesh.TextureID = if p.Textura then uri(p.Textura) else ""
		mesh.Anchored = true
		mesh.CanTouch = false
		mesh.CanCollide = not p.FaraColiziune
		mesh.CanQuery = not p.FaraColiziune
		-- SurfaceAppearance ne lasă să colorăm puțin diferit fiecare copie.
		if p.Textura then
			local suprafata: any = Instance.new("SurfaceAppearance")
			suprafata.ColorMap = uri(p.Textura)
			suprafata.Parent = mesh
		end
		mesh.Parent = folder
		nr += 1
	end
	local veche = ServerStorage:FindFirstChild("PieseHarti")
	if veche then
		veche:Destroy()
	end
	folder.Parent = ServerStorage
	return nr
end

return Piese
