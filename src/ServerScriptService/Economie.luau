-- Economie (ModuleScript) – pus în ServerScriptService
-- Alege mașinile la întâmplare și calculează toate prețurile. Doar calcule: nu schimbă
-- nimic în joc, deci poate fi testat separat. Cifrele sunt în ConfigMasini.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigMasini = require(ReplicatedStorage:WaitForChild("ConfigMasini"))

local zar = Random.new()

local Economie = {}

-- numePiesa → stare 0..100
export type Piese = { [string]: number }

-- Alege o cheie din tabel ținând cont de câmpul Sansa al fiecărei valori.
local function alegePonderat(tabel): string
	local total = 0
	for _, valoare in tabel do
		total += valoare.Sansa
	end
	local rest = zar:NextNumber() * total
	local ultima
	for cheie, valoare in tabel do
		ultima = cheie
		rest -= valoare.Sansa
		if rest < 0 then
			return cheie
		end
	end
	return ultima
end

-- Mașinile grupate după raritate, calculate o singură dată.
local tipuriDupaRaritate: { [string]: { string } } = {}
for tip, configMasina in ConfigMasini.Masini do
	assert(ConfigMasini.Raritati[configMasina.Raritate], "Raritate necunoscută la mașina " .. tip)
	local lista = tipuriDupaRaritate[configMasina.Raritate] or {}
	table.insert(lista, tip)
	tipuriDupaRaritate[configMasina.Raritate] = lista
end

-- Doar raritățile care au cel puțin o mașină pot fi alese.
local raritatiFolosite = {}
for raritate in tipuriDupaRaritate do
	raritatiFolosite[raritate] = ConfigMasini.Raritati[raritate]
end

-- Alege întâi raritatea, apoi una dintre mașinile cu raritatea aceea.
function Economie.AlegeTip(): string
	local lista = tipuriDupaRaritate[alegePonderat(raritatiFolosite)]
	return lista[zar:NextInteger(1, #lista)]
end

-- Alege un profil de stare și generează starea fiecărei piese.
function Economie.GenereazaPiese(tip: string): Piese
	local configMasina = ConfigMasini.Masini[tip]
	local profil = ConfigMasini.ProfileStare[alegePonderat(ConfigMasini.ProfileStare)]
	local piese: Piese = {}
	for _, piesa in configMasina.Piese do
		local limite = if piesa.Id == configMasina.PiesaScumpa then profil.PiesaScumpa else profil.PieseIeftine
		piese[piesa.Id] = zar:NextInteger(limite[1], limite[2])
	end
	return piese
end

-- Cât costă să aduci o piesă la 100%. Întoarce nil dacă mașina nu are piesa.
function Economie.CostReparare(tip: string, numePiesa: string, stare: number): number?
	for _, piesa in ConfigMasini.Masini[tip].Piese do
		if piesa.Id == numePiesa then
			-- Scădem o valoare infimă, ca erorile de calcul cu zecimale să nu adauge 1$.
			return math.ceil(piesa.CostPeProcent * (100 - stare) - 1e-6)
		end
	end
	return nil
end

-- Prețul de cumpărare: scade pentru fiecare piesă stricată, dar foarte puțin pentru cea scumpă.
function Economie.PretCumparare(tip: string, piese: Piese): number
	local configMasina = ConfigMasini.Masini[tip]
	local reducere = 0
	for _, piesa in configMasina.Piese do
		reducere += piesa.ScaderePret * (100 - piese[piesa.Id]) / 10000
	end
	return math.floor(configMasina.PretCumparare * (1 - reducere) + 0.5)
end

-- Prețul de vânzare = PretBaza × media stării pieselor.
function Economie.PretVanzare(tip: string, piese: Piese): number
	local configMasina = ConfigMasini.Masini[tip]
	local suma = 0
	for _, piesa in configMasina.Piese do
		suma += piese[piesa.Id]
	end
	return math.floor(configMasina.PretBaza * suma / (#configMasina.Piese * 100) + 0.5)
end

return Economie
