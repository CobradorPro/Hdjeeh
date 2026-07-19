--[[
	═══════════════════════════════════════════════════════════════
	  MEGA RAIO + TELEPORTE — LocalScript (client-side)
	  Compatível com executores (ex: Delta) e LocalScripts comuns
	═══════════════════════════════════════════════════════════════
	• Clique esquerdo no chão  -> cai um raio gigante no ponto
	• Impacto                  -> buraco REAL no Terrain (FillBall/Air)
	                            + pedras físicas voando
	• Botão "TELEPORT" (toggle)-> quando ativo, o jogador é
	                              teleportado junto com o raio
	• Tudo client-side, sem RemoteEvents
--]]

--// ═══════════════ SERVIÇOS ═══════════════
local Players          = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Debris           = game:GetService("Debris")
local TweenService     = game:GetService("TweenService")
local RunService       = game:GetService("RunService")
local Workspace        = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
local Camera      = Workspace.CurrentCamera
local Terrain     = Workspace.Terrain

--// ═══════════════ CONFIGURAÇÕES ═══════════════
local CONFIG = {
	COOLDOWN         = 1.5,     -- segundos entre disparos
	ALTURA_RAIO      = 300,     -- de onde o raio "cai" (studs acima do impacto)
	RAIO_BURACO      = 9,       -- raio da esfera removida do terreno
	QTD_PEDRAS       = 14,      -- quantidade de detritos por impacto
	TEMPO_PEDRAS     = 6,       -- segundos até as pedras sumirem
	VELOCIDADE_QUEDA = 0.12,    -- duração da descida do raio (rápido = dramático)
	COR_RAIO         = Color3.fromRGB(120, 80, 255),   -- roxo elétrico
	COR_NUCLEO       = Color3.fromRGB(200, 180, 255),  -- núcleo quase branco
}

--// ═══════════════ ESTADO ═══════════════
local teleporteAtivo = false     -- toggle do botão
local ultimoDisparo  = 0         -- controle de cooldown

--// ═══════════════════════════════════════════════
--//  FUNÇÃO: teleportarJogador(posicao)
--//  Move o HumanoidRootPart para cima do ponto clicado,
--//  com altura ajustada para NÃO cair dentro do buraco.
--// ═══════════════════════════════════════════════
local function teleportarJogador(posicao)
	local character = LocalPlayer.Character
	if not character then return end
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not hrp then return end

	-- Altura segura: acima do buraco recém-criado + altura do personagem
	local alturaSegura = CONFIG.RAIO_BURACO + 4
	hrp.CFrame = CFrame.new(posicao + Vector3.new(0, alturaSegura, 0))
	-- Zera a velocidade pra não "voar" após o teleporte
	hrp.AssemblyLinearVelocity = Vector3.zero
end

--// ═══════════════════════════════════════════════
--//  FUNÇÃO: criarBuraco(posicao)
--//  Deforma o Terrain de verdade usando FillBall com
--//  material Air — remove o terreno (não é decal!).
--// ═══════════════════════════════════════════════
local function criarBuraco(posicao)
	-- Escava a esfera principal
	Terrain:FillBall(posicao, CONFIG.RAIO_BURACO, Enum.Material.Air)

	-- Escava uma segunda esfera menor, um pouco abaixo,
	-- pra dar formato de cratera mais funda no centro
	Terrain:FillBall(
		posicao - Vector3.new(0, CONFIG.RAIO_BURACO * 0.4, 0),
		CONFIG.RAIO_BURACO * 0.6,
		Enum.Material.Air
	)

	-- Borda chamuscada: anel fino de rocha derretida ao redor (opcional/estético)
	Terrain:FillBall(
		posicao + Vector3.new(0, CONFIG.RAIO_BURACO * 0.15, 0),
		CONFIG.RAIO_BURACO + 1.5,
		Enum.Material.CrackedLava
	)
	-- Reescava por dentro pra sobrar só a "casquinha" queimada
	Terrain:FillBall(posicao, CONFIG.RAIO_BURACO, Enum.Material.Air)
end

--// ═══════════════════════════════════════════════
--//  FUNÇÃO: criarPedras(posicao)
--//  Cria Parts irregulares (tamanho/rotação aleatórios)
--//  e as arremessa pra cima/lados com física natural.
--//  Limpeza automática via Debris:AddItem.
--// ═══════════════════════════════════════════════
local function criarPedras(posicao)
	local rng = Random.new()

	for i = 1, CONFIG.QTD_PEDRAS do
		local pedra = Instance.new("Part")

		-- Tamanho irregular (cada eixo diferente = pedra "torta")
		pedra.Size = Vector3.new(
			rng:NextNumber(0.8, 2.6),
			rng:NextNumber(0.8, 2.6),
			rng:NextNumber(0.8, 2.6)
		)

		-- Nasce na borda do buraco, com rotação aleatória
		local angulo = rng:NextNumber(0, math.pi * 2)
		local dist   = rng:NextNumber(1, CONFIG.RAIO_BURACO * 0.7)
		pedra.CFrame = CFrame.new(
			posicao + Vector3.new(math.cos(angulo) * dist, 1.5, math.sin(angulo) * dist)
		) * CFrame.Angles(
			rng:NextNumber(0, math.pi * 2),
			rng:NextNumber(0, math.pi * 2),
			rng:NextNumber(0, math.pi * 2)
		)

		pedra.Material    = Enum.Material.Slate
		pedra.Color       = Color3.fromRGB(rng:NextInteger(70, 110), rng:NextInteger(60, 95), rng:NextInteger(55, 85))
		pedra.CanCollide  = true
		pedra.Anchored    = false
		pedra.Name        = "DetritoRaio"
		pedra.Parent      = Workspace

		-- Impulso: forte pra cima + espalha pros lados
		local direcaoLateral = Vector3.new(math.cos(angulo), 0, math.sin(angulo))
		pedra.AssemblyLinearVelocity =
			direcaoLateral * rng:NextNumber(15, 45)      -- lados
			+ Vector3.new(0, rng:NextNumber(40, 90), 0)  -- pra cima
		-- Giro caótico no ar
		pedra.AssemblyAngularVelocity = Vector3.new(
			rng:NextNumber(-15, 15),
			rng:NextNumber(-15, 15),
			rng:NextNumber(-15, 15)
		)

		-- Some sozinha depois de alguns segundos (sem lixo na memória)
		Debris:AddItem(pedra, CONFIG.TEMPO_PEDRAS)

		-- Fade-out suave no último segundo (roda em paralelo)
		task.spawn(function()
			task.wait(CONFIG.TEMPO_PEDRAS - 1)
			if pedra and pedra.Parent then
				TweenService:Create(pedra, TweenInfo.new(1), { Transparency = 1 }):Play()
			end
		end)
	end
end

--// ═══════════════════════════════════════════════
--//  FUNÇÃO AUXILIAR: criarParticulasImpacto(attachPart)
--//  Faíscas elétricas + anel de energia no ponto de impacto.
--// ═══════════════════════════════════════════════
local function criarParticulasImpacto(parte)
	-- Faíscas elétricas voando
	local faiscas = Instance.new("ParticleEmitter")
	faiscas.Texture         = "rbxassetid://243098098" -- spark/glow genérico
	faiscas.Color           = ColorSequence.new(CONFIG.COR_NUCLEO, CONFIG.COR_RAIO)
	faiscas.LightEmission   = 1
	faiscas.Lifetime        = NumberRange.new(0.3, 0.8)
	faiscas.Rate            = 0
	faiscas.Speed           = NumberRange.new(30, 80)
	faiscas.SpreadAngle     = Vector2.new(180, 180)
	faiscas.Size            = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.8),
		NumberSequenceKeypoint.new(1, 0),
	})
	faiscas.Parent = parte
	faiscas:Emit(80) -- explosão única de faíscas

	-- Fumaça/energia subindo
	local energia = Instance.new("ParticleEmitter")
	energia.Texture       = "rbxassetid://241650934" -- smoke genérico
	energia.Color         = ColorSequence.new(CONFIG.COR_RAIO)
	energia.LightEmission = 0.6
	energia.Lifetime      = NumberRange.new(0.8, 1.5)
	energia.Rate          = 0
	energia.Speed         = NumberRange.new(8, 20)
	energia.SpreadAngle   = Vector2.new(60, 60)
	energia.Size          = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2),
		NumberSequenceKeypoint.new(1, 6),
	})
	energia.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.4),
		NumberSequenceKeypoint.new(1, 1),
	})
	energia.Parent = parte
	energia:Emit(25)
end

--// ═══════════════════════════════════════════════
--//  FUNÇÃO: dispararRaio(posicao)
--//  Part alongada em Neon descendo do céu rapidamente,
--//  com núcleo interno branco, flash de PointLight,
--//  partículas e onda de choque no impacto.
--// ═══════════════════════════════════════════════
local function dispararRaio(posicao)
	local origem = posicao + Vector3.new(0, CONFIG.ALTURA_RAIO, 0)

	-- ── Coluna externa do raio (roxa, grossa) ──
	local raio = Instance.new("Part")
	raio.Anchored     = true
	raio.CanCollide   = false
	raio.CanQuery     = false
	raio.Material     = Enum.Material.Neon
	raio.Color        = CONFIG.COR_RAIO
	raio.Transparency = 0.15
	raio.Size         = Vector3.new(4, 1, 4) -- começa "achatado" no céu
	raio.CFrame       = CFrame.new(origem)
	raio.Name         = "MegaRaio"
	raio.Parent       = Workspace

	-- ── Núcleo interno (quase branco, mais fino) ──
	local nucleo = raio:Clone()
	nucleo.Color        = CONFIG.COR_NUCLEO
	nucleo.Transparency = 0
	nucleo.Size         = Vector3.new(1.6, 1, 1.6)
	nucleo.Parent       = Workspace

	-- ── Animação da descida: estica do céu até o chão ──
	local alturaTotal = CONFIG.ALTURA_RAIO
	local cframeFinal = CFrame.new(posicao + Vector3.new(0, alturaTotal / 2, 0))
	local infoQueda   = TweenInfo.new(CONFIG.VELOCIDADE_QUEDA, Enum.EasingStyle.Quart, Enum.EasingDirection.In)

	TweenService:Create(raio,   infoQueda, { Size = Vector3.new(4,   alturaTotal, 4),   CFrame = cframeFinal }):Play()
	TweenService:Create(nucleo, infoQueda, { Size = Vector3.new(1.6, alturaTotal, 1.6), CFrame = cframeFinal }):Play()

	-- ── Espera a descida terminar, então: IMPACTO! ──
	task.wait(CONFIG.VELOCIDADE_QUEDA)

	-- Parte invisível no chão pra segurar luz + partículas
	local pontoImpacto = Instance.new("Part")
	pontoImpacto.Anchored     = true
	pontoImpacto.CanCollide   = false
	pontoImpacto.CanQuery     = false
	pontoImpacto.Transparency = 1
	pontoImpacto.Size         = Vector3.one
	pontoImpacto.CFrame       = CFrame.new(posicao + Vector3.new(0, 2, 0))
	pontoImpacto.Parent       = Workspace

	-- Flash divino: PointLight forte que apaga rápido
	local flash = Instance.new("PointLight")
	flash.Color      = CONFIG.COR_NUCLEO
	flash.Brightness = 30
	flash.Range      = 60
	flash.Parent     = pontoImpacto
	TweenService:Create(flash, TweenInfo.new(0.5), { Brightness = 0, Range = 0 }):Play()

	-- Faíscas e energia
	criarParticulasImpacto(pontoImpacto)

	-- ── Onda de choque: anel neon expandindo no chão ──
	task.spawn(function()
		local onda = Instance.new("Part")
		onda.Shape        = Enum.PartType.Cylinder
		onda.Anchored     = true
		onda.CanCollide   = false
		onda.CanQuery     = false
		onda.Material     = Enum.Material.Neon
		onda.Color        = CONFIG.COR_RAIO
		onda.Transparency = 0.3
		onda.Size         = Vector3.new(0.4, 2, 2)
		-- Cilindro deitado (eixo X vira vertical)
		onda.CFrame       = CFrame.new(posicao + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90))
		onda.Parent       = Workspace

		TweenService:Create(onda, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size         = Vector3.new(0.4, CONFIG.RAIO_BURACO * 5, CONFIG.RAIO_BURACO * 5),
			Transparency = 1,
		}):Play()
		Debris:AddItem(onda, 0.7)
	end)

	-- ── Fade-out do raio (permanece um instante, depois some) ──
	task.spawn(function()
		task.wait(0.15)
		local infoFade = TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		-- Afina e clareia enquanto some, efeito de "dissipar"
		TweenService:Create(raio,   infoFade, { Transparency = 1, Size = Vector3.new(1,   alturaTotal, 1)   }):Play()
		TweenService:Create(nucleo, infoFade, { Transparency = 1, Size = Vector3.new(0.4, alturaTotal, 0.4) }):Play()
	end)

	-- Limpeza garantida de tudo
	Debris:AddItem(raio,         1)
	Debris:AddItem(nucleo,       1)
	Debris:AddItem(pontoImpacto, 2)
end

--// ═══════════════════════════════════════════════
--//  FUNÇÃO: criarBotaoTeleporte()
--//  ScreenGui + TextButton toggle no canto inferior
--//  direito, com UICorner, borda e feedback visual.
--// ═══════════════════════════════════════════════
local function criarBotaoTeleporte()
	local gui = Instance.new("ScreenGui")
	gui.Name           = "MegaRaioGui"
	gui.ResetOnSpawn   = false
	gui.IgnoreGuiInset = true

	-- Em executores, gethui()/CoreGui protege o GUI; em LocalScript normal usa PlayerGui
	local pai
	local ok = pcall(function()
		pai = (gethui and gethui()) or game:GetService("CoreGui")
		gui.Parent = pai
	end)
	if not ok or not gui.Parent then
		gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
	end

	-- ── Botão ──
	local botao = Instance.new("TextButton")
	botao.Name             = "BotaoTeleporte"
	botao.AnchorPoint      = Vector2.new(1, 1)
	botao.Size             = UDim2.fromOffset(170, 58)   -- maior = mais fácil de tocar no celular
	-- Canto inferior direito, mas ACIMA do botão de pulo do celular
	-- (o botão de pulo do Roblox mobile fica no canto inferior direito)
	botao.Position         = UDim2.new(1, -16, 1, -190)
	botao.BackgroundColor3 = Color3.fromRGB(40, 40, 55)  -- estado: desativado
	botao.TextColor3       = Color3.fromRGB(220, 220, 235)
	botao.Font             = Enum.Font.GothamBold
	botao.TextSize         = 18
	botao.Text             = "⚡ TELEPORT: OFF"
	botao.AutoButtonColor  = true
	botao.Parent           = gui

	-- Cantos arredondados
	local canto = Instance.new("UICorner")
	canto.CornerRadius = UDim.new(0, 12)
	canto.Parent       = botao

	-- Borda (stroke) roxa
	local borda = Instance.new("UIStroke")
	borda.Color        = CONFIG.COR_RAIO
	borda.Thickness    = 2
	borda.Transparency = 0.4
	borda.Parent       = botao

	-- ── Lógica do toggle ──
	botao.MouseButton1Click:Connect(function()
		teleporteAtivo = not teleporteAtivo

		if teleporteAtivo then
			-- ATIVO: roxo vivo, texto ON, borda brilhante
			botao.Text             = "⚡ TELEPORT: ON"
			botao.TextColor3       = Color3.fromRGB(255, 255, 255)
			borda.Transparency     = 0
			TweenService:Create(botao, TweenInfo.new(0.2), {
				BackgroundColor3 = CONFIG.COR_RAIO,
			}):Play()
		else
			-- DESATIVADO: escuro, texto OFF, borda apagada
			botao.Text             = "⚡ TELEPORT: OFF"
			botao.TextColor3       = Color3.fromRGB(220, 220, 235)
			borda.Transparency     = 0.4
			TweenService:Create(botao, TweenInfo.new(0.2), {
				BackgroundColor3 = Color3.fromRGB(40, 40, 55),
			}):Play()
		end
	end)

	return gui
end

--// ═══════════════════════════════════════════════
--//  DETECÇÃO DE CLIQUE/TOQUE (Mouse + Touch)
--//  Raycast da câmera através da posição na tela,
--//  ignorando o próprio personagem.
--//  Funciona no PC (mouse) e no CELULAR (toque).
--// ═══════════════════════════════════════════════
local function obterPosicaoNoMundo(posTela)
	-- posTela: Vector2 da posição do clique/toque na tela.
	-- Se não for passada (clique de mouse), usa a posição atual do mouse.
	if not posTela then
		posTela = UserInputService:GetMouseLocation()
	end

	local unitRay = Camera:ViewportPointToRay(posTela.X, posTela.Y)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local filtro = {}
	if LocalPlayer.Character then
		table.insert(filtro, LocalPlayer.Character)
	end
	params.FilterDescendantsInstances = filtro

	local resultado = Workspace:Raycast(unitRay.Origin, unitRay.Direction * 5000, params)
	if resultado then
		return resultado.Position
	end
	return nil
end

--// ═══════════════════════════════════════════════
--//  FUNÇÃO: executarDisparo(posTela)
--//  Lógica central compartilhada entre mouse e toque:
--//  cooldown -> raycast -> raio + buraco + pedras (+ teleporte)
--// ═══════════════════════════════════════════════
local function executarDisparo(posTela)
	-- Cooldown anti-spam
	local agora = os.clock()
	if agora - ultimoDisparo < CONFIG.COOLDOWN then return end

	-- Descobre onde o jogador clicou/tocou no mundo
	local posicao = obterPosicaoNoMundo(posTela)
	if not posicao then return end

	ultimoDisparo = agora

	-- Dispara tudo em paralelo pra não travar o input
	task.spawn(function()
		-- 1) Raio desce (a função espera a descida internamente)
		dispararRaio(posicao)

		-- 2) No impacto: buraco real + pedras voando
		criarBuraco(posicao)
		criarPedras(posicao)

		-- 3) Se o toggle estiver ativo, teleporta o jogador junto
		if teleporteAtivo then
			teleportarJogador(posicao)
		end
	end)
end

--// ═══════════════ EVENTOS DE INPUT ═══════════════

-- ── PC: clique esquerdo do mouse ──
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	-- Ignora cliques em GUIs (inclusive o próprio botão de teleporte)
	if gameProcessed then return end
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end

	executarDisparo(nil) -- nil = usa posição atual do mouse
end)

-- ── CELULAR: toque na tela (tap) ──
-- TouchTapInWorld só dispara em TAP rápido no mundo do jogo,
-- então NÃO conflita com arrastar a câmera, joystick de andar,
-- pinça de zoom nem toques em botões da GUI.
UserInputService.TouchTapInWorld:Connect(function(posicaoToque, processadoPelaUI)
	-- Ignora toques que caíram em GUIs (botão de teleporte, joystick, etc.)
	if processadoPelaUI then return end

	executarDisparo(posicaoToque) -- Vector2 exato de onde o dedo tocou
end)

--// ═══════════════ INICIALIZAÇÃO ═══════════════
criarBotaoTeleporte()
print("[MegaRaio] Carregado! Clique no chão pra invocar o raio. ⚡")
