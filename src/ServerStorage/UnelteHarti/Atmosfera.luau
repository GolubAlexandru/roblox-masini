-- Atmosfera (ModuleScript) – pus în ServerStorage → UnelteHarti
-- Lumina jocului: după-amiază târzie, cer înnorat, praf în aer. E aceeași pentru toate hărțile.
-- Aplica() scrie setările în Lighting și Terrain; se salvează cu locul. Doar în Studio.

local Lighting = game:GetService("Lighting")

local Atmosfera = {}

local function obiect(clasa: string, parinte: Instance, proprietati: { [string]: any })
	local o: any = parinte:FindFirstChildOfClass(clasa)
	if not o then
		o = Instance.new(clasa)
		o.Name = clasa
	end
	for nume, valoare in proprietati do
		o[nume] = valoare
	end
	o.Parent = parinte
end

function Atmosfera.Aplica()
	local rgb = Color3.fromRGB
	Lighting.ClockTime = 16
	Lighting.GeographicLatitude = 38
	Lighting.Brightness = 3.2
	Lighting.ExposureCompensation = 0.45
	Lighting.Ambient = rgb(104, 96, 84)
	Lighting.OutdoorAmbient = rgb(150, 140, 124)
	Lighting.ColorShift_Top = rgb(120, 92, 56)
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.7
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.3
	obiect("Atmosphere", Lighting, {
		Density = 0.34,
		Offset = 0.2,
		Haze = 2.4,
		Glare = 0.2,
		Color = rgb(214, 198, 168),
		Decay = rgb(178, 150, 112),
	})
	obiect("ColorCorrectionEffect", Lighting, {
		TintColor = rgb(255, 243, 220),
		Saturation = -0.2,
		Contrast = 0.1,
		Brightness = 0.02,
	})
	obiect("BloomEffect", Lighting, { Intensity = 0.25, Size = 24, Threshold = 1.8 })
	obiect("SunRaysEffect", Lighting, { Intensity = 0.04, Spread = 0.6 })
	obiect("Clouds", workspace.Terrain, { Cover = 0.74, Density = 0.5, Color = rgb(226, 218, 204) })

	-- Culorile pământului.
	local t = workspace.Terrain
	t:SetMaterialColor(Enum.Material.Mud, rgb(112, 91, 68))
	t:SetMaterialColor(Enum.Material.Ground, rgb(134, 112, 84))
	-- Drumul: materialul PietrisJunkyard (Creator Store 11160002114), pus peste Asphalt.
	game:GetService("MaterialService"):SetBaseMaterialOverride(Enum.Material.Asphalt, "PietrisJunkyard")
	t:SetMaterialColor(Enum.Material.Asphalt, rgb(128, 114, 96))
	t:SetMaterialColor(Enum.Material.Grass, rgb(128, 116, 72)) -- iarbă uscată
end

return Atmosfera
