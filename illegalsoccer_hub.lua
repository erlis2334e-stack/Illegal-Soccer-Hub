-- Coxter Hub · Illegal Soccer · v1.4.1
-- Archivo principal de Coxter Hub. El loader apunta a esta versión.
-- Configuración en illegalsoccer_hub_cfg.json · Registro en illegalsoccer_shotlog.txt

-- ==========================================================
-- CONFIGURACIÓN DEL SCRIPT
-- ==========================================================
local VERSION = "1.4.1"
local CFG_FILE = "illegalsoccer_hub_cfg.json"
local LOG_FILE = "illegalsoccer_shotlog.txt"
local UI_URL = "https://raw.githubusercontent.com/erlis2334e-stack/Illegal-Soccer-Hub/main/coxter_ui.lua?v=20261206-0110"
local GK_URL = "https://raw.githubusercontent.com/erlis2334e-stack/Illegal-Soccer-Hub/main/coxter_gk.lua?v=20261206-0110"
local CONTROL_CHECK_DELAY = 1
local DEFAULT_LANGUAGE = "es"
local AIMBOT_BIND = "CoxterHubAimbot"
local FLICK_BIND = "CoxterHubFlickAssist"
local STAMINA_TAG = "CoxterHub"
local LABEL_INTERVAL = 0.4
-- Nombre de estado de la versión anterior: solo se usa para cerrarla antes de cargar.
local LEGACY_STATE = "EzeIS"

-- Volver a ejecutar recarga el hub: primero se cierra la instancia anterior.
local TOKEN = {}

local S -- estado de esta ejecución; lo usa el cleanup

local function __CoxterBoot()
local G = getgenv()
G.CoxterHubToken = TOKEN
for _, key in ipairs({ "CoxterHubState", LEGACY_STATE }) do
	local previous = G[key]
	if type(previous) == "table" and type(previous.Unload) == "function" then pcall(previous.Unload) end
	G[key] = nil
end
G.CoxterHub = true
if not game:IsLoaded() then game.Loaded:Wait() end
if G.CoxterHubToken ~= TOKEN then return end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Http = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local LP = Players.LocalPlayer

local Mods = RS:WaitForChild("Modules", 15)
assert(Mods, "No existe ReplicatedStorage.Modules en esta experiencia")
local Cli = RS:WaitForChild("Client", 15)
assert(Cli, "No existe ReplicatedStorage.Client en esta experiencia")
local Proto = require(Mods.Actions.ActionRemoteProtocol)
local Cmds = require(Mods.Actions.ActionCommands)
local AM = require(Mods.Actions.ActionMovement)
local Controls = require(Mods.Gameplay.Controls)
local CurvedKicks = require(Mods.CurvedKicks)
local Renderer = require(Cli.Gameplay.Ball.Renderer)
local SprintC = require(Cli.Gameplay.Player.Sprint)
local GKRole = require(Cli.Gameplay.Player.GoalkeeperRole)
local DodgeC = require(Cli.Gameplay.Actions.Dodge)
local Teams = require(Cli.Gameplay.ActorTeams)
local AEScript = Mods.Characters.AntiExploitSettings
local Physics = require(Mods.Ball.Physics)
local ChargePathVelocity = require(Mods.Actions.ChargePathVelocity)
local ShootShared = require(Mods.Actions.Shoot)
local ChargePathPreview = require(Cli.Gameplay.Actions.ChargePathPreview)
local SlideTackle = require(Mods.Actions.SlideTackle)
local SlideInput = require(Cli.Gameplay.Actions.SlideTackleInput)
local CharCtl = require(Mods.Characters.CharacterControllers)
local Actors = require(Mods.Characters.Actors)
local MovementC = require(Cli.Gameplay.Player.Movement)
if G.CoxterHubToken ~= TOKEN then return end -- otra ejecución tomó el relevo
if setthreadidentity then pcall(setthreadidentity, 8) end

-- ==========================================================
-- CONFIGURACIÓN
-- ==========================================================
local DEFAULTS = {
	silentAim = false, corner = "Away From Keeper", height = "Top", inset = 3,
	aimbot = false,
	curve = false, curveAmount = 1, curveStyle = "Into Corner", curveMode = "Auto",
	infStamina = false, speedOn = false, speed = 1.5, gkSpeedOn = false, gkSpeed = 1.5,
	autoDribble = false, dribbleRange = 14,
	reach = false, reachDist = 4.5,
	tackleAssist = false, tackleRange = 20,
	flickAssist = false, flickReach = 10,
	autoGK = false, gkDive = 12, gkLead = 0.12, gkRange = 90, gkHold = true,
	gkSensitivity = 0.5, gkReaction = 0.07, gkHorizon = 2, gkPrecision = 2, gkMargin = 0.75,
	gkRate = 30, gkDepth = 4.5, gkManualPause = 0.5, gkUseDive = true, gkJump = true, gkClaim = true,
	language = DEFAULT_LANGUAGE,
	antiLag = false, alEffects = true, alLight = true, alCrowd = false,
	adapt = true, debug = false,
}
local cfg = table.clone(DEFAULTS)
pcall(function() for k, v in pairs(Http:JSONDecode(readfile(CFG_FILE))) do if cfg[k] ~= nil and type(v) == type(cfg[k]) then cfg[k] = v end end end)
cfg.speed, cfg.gkSpeed = math.clamp(cfg.speed, 1, 3), math.clamp(cfg.gkSpeed, 1, 3)
cfg.reachDist = math.clamp(cfg.reachDist, 3, 5)
cfg.gkDive = math.clamp(cfg.gkDive, 3, 24)
cfg.gkLead = math.clamp(cfg.gkLead, 0, 0.4)
cfg.gkRange = math.clamp(cfg.gkRange, 30, 140)
for key, range in pairs({
	gkSensitivity = { 0, 1 }, gkReaction = { 0, 0.25 }, gkHorizon = { 1, 3 }, gkPrecision = { 1, 3 },
	gkMargin = { 0, 2 }, gkRate = { 15, 60 }, gkDepth = { 2.5, 8 }, gkManualPause = { 0.2, 1.5 },
}) do
	cfg[key] = math.clamp(cfg[key], range[1], range[2])
end
cfg.language = cfg.language == "en" and "en" or "es"
local function saveCfg() pcall(writefile, CFG_FILE, Http:JSONEncode(cfg)) end

S = {
	conns = {}, restore = {}, cfg = cfg, aimed = 0, dribbles = 0, reaches = 0, tackles = 0,
	flicks = 0, saves = 0, lastShot = "-", curveSign = 1, charging = false,
	gkSnap = false, flickSnap = false, fps = 60, corrections = 0,
}
G.CoxterHubState = S
local function alive() return G.CoxterHubState == S end
local function traceError(err)
	local message = tostring(err)
	local dbg = debug
	if type(dbg) == "table" and type(dbg.traceback) == "function" then
		return dbg.traceback(message, 2)
	end
	return message
end
local function conn(c) table.insert(S.conns, c) return c end

-- Cleanup: sirve tanto para "Descargar script" como para un arranque fallido.
function S.Unload()
	if G.CoxterHubState == S then
		G.CoxterHubState = nil
		G.CoxterHub = nil
	end
	S.gkSnap, S.flickSnap = false, false
	if S.gkAI then pcall(S.gkAI.reset) end
	for _, c in ipairs(S.conns) do pcall(function() c:Disconnect() end) end
	table.clear(S.conns)
	for i = #S.restore, 1, -1 do pcall(S.restore[i]) end
	table.clear(S.restore)
	if S.lib then pcall(function() S.lib:Unload() end) end
end
local function patch(tbl, key, make)
	assert(type(tbl) == "table", "No se puede aplicar hook: el modulo " .. tostring(key) .. " no es una tabla")
	local orig = tbl[key]
	assert(type(orig) == "function", "No existe el metodo requerido para hook: " .. tostring(key))
	local replacement = make(orig)
	assert(type(replacement) == "function", "El hook de " .. tostring(key) .. " no devolvio una funcion")
	tbl[key] = replacement
	table.insert(S.restore, function() tbl[key] = orig end)
end

local function myRoot()
	local c = LP.Character
	return c and c:FindFirstChild("HumanoidRootPart"), c
end
local function flat(v)
	local f = Vector3.new(v.X, 0, v.Z)
	return f.Magnitude > 1e-4 and f.Unit or nil
end
local function isGoalkeeper()
	local c = LP.Character
	if c and c:GetAttribute("ActiveGoalkeeper") == true then return true end
	local ok, r = pcall(GKRole.IsGoalkeeper)
	return ok and r == true
end
local function myTeam()
	local ok, t = pcall(Teams.GetCharacterTeamName, LP.Character)
	return ok and t or nil
end

-- ==========================================================
-- BIBLIOTECA DE INTERFAZ E IDIOMA
-- Se carga antes de instalar hooks: sin ella no se toca el juego.
-- ==========================================================
local downloadOk, uiSource = pcall(function() return game:HttpGet(UI_URL) end)
assert(downloadOk, "No se pudo descargar coxter_ui.lua: " .. tostring(uiSource))
assert(type(uiSource) == "string" and #uiSource > 1000, "La biblioteca de interfaz llegó vacía o incompleta")
local compileOk, uiChunk, compileError = pcall(loadstring, uiSource)
assert(compileOk, "Falló la llamada a loadstring para coxter_ui.lua: " .. tostring(uiChunk))
assert(type(uiChunk) == "function", "No se pudo compilar coxter_ui.lua: " .. tostring(compileError or uiChunk or "sin detalle del ejecutor"))
local runOk, Library = xpcall(uiChunk, traceError)
assert(runOk, "Falló la inicialización de coxter_ui.lua: " .. tostring(Library))
assert(type(Library) == "table" and type(Library.window) == "function", "coxter_ui.lua no devolvió una biblioteca válida")
S.lib = Library
local gkOk, gkSource = pcall(function() return game:HttpGet(GK_URL) end)
assert(gkOk and type(gkSource) == "string" and #gkSource > 1000, "No se pudo descargar coxter_gk.lua: " .. tostring(gkSource))
local gkChunk, gkError = loadstring(gkSource)
assert(type(gkChunk) == "function", "No se pudo compilar coxter_gk.lua: " .. tostring(gkError))
local newKeeperAI = gkChunk()
assert(type(newKeeperAI) == "function", "coxter_gk.lua no devolvió la IA de portero")
if not alive() then pcall(function() Library:Unload() end) return end
Library:set_language(cfg.language)
local function T(key, ...) return Library:T(key, ...) end
local function text(value) return Library:Resolve(value) end

-- ==========================================================
-- CACHÉS
-- ==========================================================
local charCache, charAt = nil, 0
local function otherCharacters()
	local now = os.clock()
	if charCache and now - charAt < 0.2 then return charCache end
	charAt = now
	local list = {}
	local chars = workspace:FindFirstChild("Characters")
	if not chars then charCache = list return list end
	local mine, team = LP.Character, myTeam()
	for _, folder in ipairs(chars:GetChildren()) do
		for _, m in ipairs(folder:GetChildren()) do
			local r = m ~= mine and m:IsA("Model") and m:FindFirstChild("HumanoidRootPart")
			if r then
				local ok, t = pcall(Teams.GetCharacterTeamName, m)
				table.insert(list, { model = m, root = r, enemy = not (team and ok and t and t == team) })
			end
		end
	end
	charCache = list
	return list
end

local goalCache, goalAt = nil, 0
local function goalParts()
	local now = os.clock()
	if goalCache and now - goalAt < 0.5 then return goalCache end
	goalAt = now
	local list = {}
	local map = workspace:FindFirstChild("Map")
	local data = map and map:FindFirstChild("Data")
	if data then
		for _, t in ipairs(data:GetChildren()) do
			local g = t:FindFirstChild("Goal")
			if g and g:IsA("BasePart") then table.insert(list, g) end
		end
	end
	local lobby = workspace:FindFirstChild("Lobby")
	local pr = lobby and lobby:FindFirstChild("Practice")
	local pg = pr and pr:FindFirstChild("Goals")
	if pg then
		for _, d in ipairs(pg:GetDescendants()) do
			if d.Name == "Goal" and d:IsA("BasePart") then table.insert(list, d) end
		end
	end
	goalCache = list
	return list
end

local function ownGoal()
	local team = myTeam()
	local list = goalParts()
	if team then
		for _, g in ipairs(list) do
			if g.Parent and g.Parent.Name == team then return g end
		end
	end
	local root = myRoot()
	local best, bestD
	for _, g in ipairs(list) do
		local d = root and (g.Position - root.Position).Magnitude or 0
		if not bestD or d < bestD then best, bestD = g, d end
	end
	return best
end

local function pickGoal(origin)
	local look = flat(workspace.CurrentCamera.CFrame.LookVector)
	if not look then return end
	local team = myTeam()
	local best, bestDot
	for _, g in ipairs(goalParts()) do
		local to = g.Position - origin
		local d = flat(to)
		if d and to.Magnitude < 260 and not (team and g.Parent and g.Parent.Name == team) then
			local dot = d:Dot(look)
			if dot > 0.3 and (not bestDot or dot > bestDot) then best, bestDot = g, dot end
		end
	end
	return best
end

local function aimTarget(origin)
	local g = pickGoal(origin)
	if not g then return end
	local cf, sz = g.CFrame, g.Size
	local wAxis, wHalf, dAxis, dHalf
	if sz.X >= sz.Z then
		wAxis, wHalf, dAxis, dHalf = cf.RightVector, sz.X / 2, cf.LookVector, sz.Z / 2
	else
		wAxis, wHalf, dAxis, dHalf = cf.LookVector, sz.Z / 2, cf.RightVector, sz.X / 2
	end
	local toO = origin - cf.Position
	local n = toO:Dot(dAxis) >= 0 and dAxis or -dAxis
	local mouth = cf.Position + n * dHalf
	local inset = math.clamp(cfg.inset, 0.5, wHalf - 1)
	local y = cfg.height == "Top" and (cf.Position.Y + sz.Y / 2 - inset) or (cf.Position.Y - sz.Y / 2 + 1.5)
	local lateral = toO:Dot(wAxis)
	local s = lateral >= 0 and -1 or 1
	if cfg.corner == "Near Corner" then
		s = -s
	elseif cfg.corner == "Away From Keeper" then
		for _, o in ipairs(otherCharacters()) do
			local rel = o.root.Position - mouth
			if o.enemy and math.abs(rel:Dot(n)) < 14 and math.abs(rel:Dot(wAxis)) < wHalf + 4 then
				s = rel:Dot(wAxis) >= 0 and -1 or 1
				break
			end
		end
	end
	local inner = mouth - n * math.min(3, dHalf)
	local p = Vector3.new(inner.X, y, inner.Z) + wAxis * s * (wHalf - inset)
	return p, wAxis * s, n
end

local function shotOrigin()
	local bp = Renderer.GetPosition()
	local root = myRoot()
	if bp and root and (bp - root.Position).Magnitude < 12 then return bp end
	return root and (root.Position - Vector3.new(0, 2, 0) + root.CFrame.LookVector * 2)
end

-- ==========================================================
-- CURVA
-- ==========================================================
local function curveFor(origin, target, cornerVec)
	if not cfg.curve or not CurvedKicks.IsEnabled() then return 0 end
	local d = flat(target - origin)
	if not d then return 0 end
	local right = d:Cross(Vector3.yAxis)
	if right.Magnitude < 1e-3 then return 0 end
	local side
	if cfg.curveMode == "Left" then
		side = -1
	elseif cfg.curveMode == "Right" then
		side = 1
	elseif cfg.curveMode == "Random" then
		side = S.curveSign
	else
		side = cornerVec:Dot(right.Unit) >= 0 and 1 or -1
	end
	local style = cfg.curveStyle == "Into Corner" and 1 or -1
	return math.clamp(cfg.curveAmount, 0, 1) * side * style
end

local curveCache, curveAt = nil, 0
local function curveOnly()
	local now = os.clock()
	if curveCache and now - curveAt < 0.2 then return curveCache end
	curveAt = now
	local origin = shotOrigin()
	if not origin then curveCache = 0 return 0 end
	local target, cornerVec = aimTarget(origin)
	if not target then curveCache = 0 return 0 end
	curveCache = curveFor(origin, target, cornerVec)
	return curveCache
end

local function chargeSeconds()
	local o = S.chargeObj
	if o then
		local ok, s = pcall(function() return o.GetChargeSecondsFromPower(o.GetCurrentPower()) end)
		if ok and type(s) == "number" and s > 0 then return s end
	end
	return 0.4
end

local function reportedVelocity()
	local o = S.chargeObj
	if o and o.GetReportedVelocity then
		local ok, v = pcall(o.GetReportedVelocity)
		if ok and typeof(v) == "Vector3" then return v end
	end
	local root = myRoot()
	local v = root and root.AssemblyLinearVelocity or Vector3.zero
	return Vector3.new(v.X, 0, v.Z)
end

local function q(f, ...)
	if not f then return false end
	local ok, r = pcall(f, ...)
	return ok and r == true
end

local function shotKind()
	local o = S.chargeObj
	if o and q(o.IsHeadbuttCharge) then return "header" end
	if o and q(o.IsBicycleKickCharge) then return "bicycle" end
	if S.shootClient and q(S.shootClient.IsVolleyCharging) then return "volley" end
	return "ground"
end

local function launchVelocity(char, secs, ray, start, vel0, curve, bw)
	if S.velFn then
		if S.setClientCurve then S.setClientCurve(curve) end
		local ok, v = pcall(S.velFn, char, secs, ray, start, vel0)
		if ok and typeof(v) == "Vector3" then return v end
	end
	return ChargePathVelocity.GetLaunchVelocity(char, secs, Cmds.PassTypes.Shot, ray, start, vel0, flat(ray.Direction), nil, nil, bw, nil, curve)
end

local function simCross(char, start, cam, aim, curve, secs, vel0, bw, target, n, baseRay)
	local ray = baseRay and table.clone(baseRay) or { IsAirborne = false }
	ray.Origin, ray.Direction, ray.CameraCFrame = cam, (aim - cam).Unit, CFrame.lookAt(cam, aim)
	ray.TargetPosition, ray.ClientHit = nil, nil
	local vel = launchVelocity(char, secs, ray, start, vel0, curve, bw)
	if typeof(vel) ~= "Vector3" then return end
	local spin = ShootShared.GetSpin(char, vel, vel0, curve, secs)
	local st = Physics.NewState(start, vel, Physics.BallRadius, 0, spin)
	local prev, pd = start, (start - target):Dot(n)
	local closest, closestD = start, pd
	for i = 1, 55 do
		local s = Physics.GetStateAtTime(st, i * 0.08, bw)
		local p = s and s.Position
		if not p then break end
		local d = (p - target):Dot(n)
		if d <= 0 then return prev:Lerp(p, pd / (pd - d)), true, vel end
		if d < closestD then closest, closestD = p, d end
		prev, pd = p, d
	end
	return closest, false, vel
end

local function shotStart(origin)
	local char = LP.Character
	local start = origin
	if S.startFn and S.charging then
		local ok, p = pcall(S.startFn, char)
		if ok and typeof(p) == "Vector3" then start = p end
	end
	local kind = shotKind()
	if kind == "volley" or kind == "bicycle" then
		local okV, contact = pcall(function()
			local st = Renderer.GetMovementState()
			if type(st) ~= "table" then return nil end
			local arr = S.chargeObj and S.chargeObj.GetVolleyArrivalTime and S.chargeObj.GetVolleyArrivalTime()
			arr = arr or st.VolleyArriveAt
			local now = workspace:GetServerTimeNow()
			if type(arr) ~= "number" or arr - now < 0.05 then return Renderer.GetPosition() end
			local at = Physics.GetStateAtTime(st, arr, ChargePathPreview.GetChargeBoundaryWorld(LP))
			return at and at.Position
		end)
		if okV and typeof(contact) == "Vector3" then start = contact end
	end
	return start, kind
end

local function solvePlan(secsOverride, startOverride)
	local origin = shotOrigin()
	if not origin then return end
	local target, cornerVec, n = aimTarget(origin)
	if not target then return end
	local start = startOverride or shotStart(origin)
	local baseRay = S.lastRay
	local cam = baseRay and typeof(baseRay.Origin) == "Vector3" and baseRay.Origin or workspace.CurrentCamera.CFrame.Position
	local secs, vel0 = secsOverride or chargeSeconds(), reportedVelocity()
	local bw = ChargePathPreview.GetChargeBoundaryWorld(LP)
	local kind = shotKind()
	local base = kind == "header" and 0 or curveFor(start, target, cornerVec)
	local warm = S.warm
	if warm and ((warm.target - target).Magnitude > 3 or warm.base ~= base) then warm = nil end
	local scales = { 1, 0.6, 0.3, 0 }
	local first = warm and table.find(scales, warm.scale) or 1
	local u = n:Cross(Vector3.yAxis)
	u = u.Magnitude > 1e-3 and u.Unit or Vector3.xAxis
	local function toPlane(v) return Vector2.new(v:Dot(u), v.Y) end
	local budget = 18
	local best
	for si = first, #scales do
		local scale = scales[si]
		local curve = base * scale
		if si == first or base ~= 0 then
			local aim = (warm and si == first) and (target + warm.offset) or target
			local J = { 1.4, 0, 0, 1.4 }
			local prevAim, prevE
			for _ = 1, 8 do
				if budget <= 0 then break end
				budget -= 1
				local hit, crossed, launchVel = simCross(LP.Character, start, cam, aim, curve, secs, vel0, bw, target, n, baseRay)
				if not hit then break end
				local e3 = target - hit
				e3 = e3 - n * e3:Dot(n)
				local e = toPlane(e3)
				local err = crossed and e.Magnitude or math.huge
				if not best or err < best.err then
					best = { aim = aim, curve = curve, target = target, n = n, origin = start, err = err, cam = cam, kind = kind, scale = scale, vel = launchVel, secs = secs }
				end
				if err < 0.4 then break end
				if prevAim and crossed then
					local da = toPlane(aim - prevAim)
					local dh = prevE - e
					local predicted = Vector2.new(J[1] * dh.X + J[2] * dh.Y, J[3] * dh.X + J[4] * dh.Y)
					local denom = dh:Dot(dh)
					if denom > 1e-4 then
						local corr = (da - predicted) / denom
						J = { J[1] + corr.X * dh.X, J[2] + corr.X * dh.Y, J[3] + corr.Y * dh.X, J[4] + corr.Y * dh.Y }
					end
				end
				prevAim, prevE = aim, e
				local step = Vector2.new(J[1] * e.X + J[2] * e.Y, J[3] * e.X + J[4] * e.Y)
				if step.Magnitude > 30 then step = step.Unit * 30 end
				aim = aim + u * step.X + Vector3.yAxis * step.Y
			end
			if best and best.err < 1.5 and best.scale == scale then
				S.warm = { target = target, base = base, scale = scale, offset = best.aim - target }
				return best
			end
		end
		if base == 0 or budget <= 0 then break end
	end
	S.warm = nil
	if best and best.err < 5 then return best end
	if best then best.aim, best.curve = target, 0 end
	return best
end

local planCache, planAt = nil, 0
local function getPlan(fresh, secs)
	if not (cfg.silentAim or cfg.aimbot) then return nil end
	local curSecs = secs or chargeSeconds()
	local need = fresh or not planCache or os.clock() - planAt > 0.1
	if not need and planCache.secs and math.abs(planCache.secs - curSecs) > 0.015 then need = true end
	local curStart
	if not need and not secs then
		local origin = shotOrigin()
		curStart = origin and shotStart(origin)
		if curStart and planCache.origin and (curStart - planCache.origin).Magnitude > 0.5 then need = true end
	end
	if need then
		local ok, p = pcall(solvePlan, curSecs, curStart)
		planCache, planAt = ok and p or nil, os.clock()
		if S.setClientCurve then S.setClientCurve(planCache and planCache.curve or 0) end
	end
	return planCache
end
S.getPlan = getPlan

local function desiredCurve()
	if not cfg.curve then return 0 end
	local plan = getPlan()
	if plan then return plan.curve end
	return curveOnly()
end
local function activeCurve()
	local c = desiredCurve()
	return c ~= 0 and c or nil
end

local function logLine(s)
	if not cfg.debug then return end
	pcall(function()
		if appendfile and isfile and isfile(LOG_FILE) then appendfile(LOG_FILE, s .. "\n") else writefile(LOG_FILE, s .. "\n") end
	end)
end

local function watchShot(origin, target, n, curve)
	task.spawn(function()
		local t0 = os.clock()
		local best, bestD
		local d = flat(target - origin)
		local right = d and d:Cross(Vector3.yAxis)
		while os.clock() - t0 < 2.5 and alive() do
			local p = Renderer.GetPosition()
			if p and d then
				local dist = (p - target).Magnitude
				if not bestD or dist < bestD then best, bestD = p, dist end
			end
			task.wait(0.05)
		end
		local msg
		if best then
			local off = best - target
			local short = (best - target):Dot(n)
			msg = T("shot.summary",
				short > 1 and T("shot.short", short) or T("shot.reached"),
				bestD, off:Dot(right), off.Y, curve and string.format("%.2f", curve) or T("shot.nocurve"))
		else
			msg = T("shot.nodata")
		end
		S.lastShot = msg
		logLine(os.date("%H:%M:%S ") .. text(msg))
	end)
end

local function aimedRay(ray, plan)
	if not cfg.silentAim or type(ray) ~= "table" or not plan then return ray end
	local cam = typeof(ray.Origin) == "Vector3" and ray.Origin or workspace.CurrentCamera.CFrame.Position
	local new = table.clone(ray)
	new.Direction = (plan.aim - cam).Unit
	new.CameraCFrame = CFrame.lookAt(cam, plan.aim)
	new.TargetPosition, new.ClientHit = nil, nil
	return new
end

S.shootClient = require(Cli.Gameplay.Actions.Shoot)

local function hookCharge()
	local chargeObj, curveFn, velFn, startFn
	for _, f in ipairs(getgc(false)) do
		if type(f) == "function" and islclosure(f) and debug.info(f, "s") == "ReplicatedStorage.Client.Gameplay.Actions.Shoot" then
			local n = debug.info(f, "n")
			if n == "IsCharging" then chargeObj = debug.getupvalue(f, 1) end
			if n == "GetCurve" then curveFn = f end
			if n == "GetVelocity" then velFn = f end
			if n == "getReleaseStartPosition" then startFn = f end
		end
	end
	if type(chargeObj) ~= "table" or not rawget(chargeObj, "GetChargeAimRay") or not curveFn then return false end
	S.chargeObj, S.velFn, S.startFn = chargeObj, velFn, startFn
	S.setClientCurve = function(c) if c then pcall(debug.setupvalue, curveFn, 1, c) end end
	patch(chargeObj, "GetChargeAimRay", function(orig)
		return function(...)
			local ray = orig(...)
			if not alive() or type(ray) ~= "table" then return ray end
			if not cfg.silentAim and not cfg.curve then return ray end
			S.lastRay = ray
			if not cfg.silentAim then return ray end
			local ok2, r = pcall(aimedRay, ray, getPlan())
			return ok2 and r or ray
		end
	end)
	patch(chargeObj, "GetLockedCurve", function(orig)
		return function(...)
			if alive() then
				local ok, c = pcall(activeCurve)
				if ok and c then return c end
			end
			return orig(...)
		end
	end)
	return true
end
task.spawn(function()
	while alive() and not S.chargeHooked do
		local ok, result = xpcall(hookCharge, traceError)
		if not ok then
			warn("[Coxter Hub] hookCharge: " .. tostring(result))
		end
		S.chargeHooked = ok and result == true
		if not S.chargeHooked then task.wait(3) end
	end
end)

local function isShotCommand(cmd)
	if type(cmd) ~= "table" or cmd.PassType ~= Cmds.PassTypes.Shot then return false end
	return cmd.Kind == Cmds.Kinds.Kick or (cmd.Kind == Cmds.Kinds.Tackle and cmd.Mode == Cmds.Modes.Volley)
end

-- ==========================================================
-- BINDS DINÁMICOS
-- ==========================================================
local aimbotBound = false
local function aimbotStep()
	if not cfg.aimbot or not S.charging then return end
	local plan = getPlan()
	if not plan then return end
	if S.setClientCurve then S.setClientCurve(plan.curve) end
	local cam = workspace.CurrentCamera
	cam.CFrame = CFrame.lookAt(cam.CFrame.Position, plan.aim)
end
local function setAimbotBind(on)
	if on == aimbotBound then return end
	aimbotBound = on
	if on then
		RunService:BindToRenderStep(AIMBOT_BIND, Enum.RenderPriority.Camera.Value + 2, aimbotStep)
	else
		pcall(RunService.UnbindFromRenderStep, RunService, AIMBOT_BIND)
	end
end

local flickBound = false
local flickStep
local function setFlickBind(on)
	if on == flickBound then return end
	flickBound = on
	if on then
		RunService:BindToRenderStep(FLICK_BIND, Enum.RenderPriority.Input.Value + 1, flickStep)
	else
		pcall(RunService.UnbindFromRenderStep, RunService, FLICK_BIND)
	end
end
table.insert(S.restore, function()
	setAimbotBind(false)
	setFlickBind(false)
end)

local function rewrite(cmd, phase)
	if not isShotCommand(cmd) then return end
	local plan = getPlan(phase == "Release", phase == "Release" and type(cmd.ChargeSeconds) == "number" and cmd.ChargeSeconds or nil)
	if cfg.silentAim and plan then
		if type(cmd.AimDirection) == "table" then cmd.AimDirection = aimedRay(cmd.AimDirection, plan) end
		local kd = flat(plan.aim - plan.origin)
		if kd and typeof(cmd.KickDirection) == "Vector3" then cmd.KickDirection = kd end
	end
	local curve = cfg.curve and desiredCurve() or 0
	cmd.Curve = curve ~= 0 and curve or nil
	if phase == "Release" and (cfg.silentAim or cfg.aimbot) and plan then
		S.aimed += 1
		watchShot(plan.origin, plan.target, plan.n, cmd.Curve)
	end
end

for _, name in ipairs({ "Start", "Update", "LockAim", "Release", "Send" }) do
	patch(Proto, name, function(orig)
		return function(cmd, ...)
			if alive() then
				local shot = isShotCommand(cmd)
				if shot then
					if name == "Start" then
						S.charging = true
						if cfg.aimbot then setAimbotBind(true) end
						if cfg.curve and cfg.curveMode == "Random" then S.curveSign = math.random(0, 1) == 1 and 1 or -1 end
						if type(cmd) == "table" and cmd.Kind == Cmds.Kinds.RainbowFlick then
							S.flickUntil, S.flickSnapped = os.clock() + 2.2, false
							if cfg.flickAssist then setFlickBind(true) end
							logLine(text(T("log.flick")))
						end
					elseif name == "Release" then
						S.charging = false
						setAimbotBind(false)
					end
					pcall(rewrite, cmd, name)
				end
			end
			return orig(cmd, ...)
		end
	end)
end
patch(Proto, "Cancel", function(orig)
	return function(...)
		S.charging = false
		setAimbotBind(false)
		return orig(...)
	end
end)

local function applyStamina()
	pcall(SprintC.SetUnlimitedStamina, STAMINA_TAG, cfg.infStamina and alive())
end
table.insert(S.restore, function() pcall(SprintC.SetUnlimitedStamina, STAMINA_TAG, false) end)

patch(AM, "GetBaseWalkSpeed", function(orig)
	return function(char, ...)
		local v = orig(char, ...)
		if alive() and char == LP.Character then
			if isGoalkeeper() then
				if cfg.gkSpeedOn then return v * cfg.gkSpeed end
			elseif cfg.speedOn then
				return v * cfg.speed
			end
		end
		return v
	end
end)

local FAKE_DRIBBLE = { KeyCode = Enum.KeyCode.Unknown, UserInputType = Enum.UserInputType.Keyboard, UserInputState = Enum.UserInputState.Change, Position = Vector3.zero }
patch(Controls, "IsInput", function(orig)
	return function(name, input, ...)
		if input == FAKE_DRIBBLE then return name == "Dribble" end
		return orig(name, input, ...)
	end
end)

-- ==========================================================
-- AUTO REGATE
-- ==========================================================
local lastDribbleTry = 0
local function tryDribble(force)
	if os.clock() - lastDribbleTry < 0.1 then return end
	if Renderer.GetOwnedUserId() ~= LP.UserId then return end
	local root = myRoot()
	if not root then return end
	for _, o in ipairs(otherCharacters()) do
		if (force == nil or force == o.model) and o.enemy and SlideTackle.GetSlidingUntil(o.model) then
			local rel = root.Position - o.root.Position
			local flatRel = Vector3.new(rel.X, 0, rel.Z)
			local dist = flatRel.Magnitude
			local threat = false
			if dist <= cfg.dribbleRange then
				if dist < 3 then
					threat = true
				else
					local v = o.root.AssemblyLinearVelocity
					local dir = flat(v.Magnitude > 4 and v or o.root.CFrame.LookVector)
					threat = dir ~= nil and dir:Dot(flatRel.Unit) > 0.5
				end
			end
			if threat then
				lastDribbleTry = os.clock()
				local before = LP.Character and LP.Character:GetAttribute("Dribbling")
				pcall(DodgeC.HandleInputBegan, FAKE_DRIBBLE, false)
				task.defer(function()
					if LP.Character and LP.Character:GetAttribute("Dribbling") and not before then S.dribbles += 1 end
				end)
				return
			end
		end
	end
end
conn(SlideTackle.SlidingUntilChanged.Event:Connect(function(char)
	if cfg.autoDribble and typeof(char) == "Instance" and char ~= LP.Character then tryDribble(char) end
end))

-- ==========================================================
-- ASISTENCIA DE BARRIDA
-- ==========================================================
local function tackleAimDir()
	local uid = Renderer.GetOwnedUserId()
	if not uid or uid == LP.UserId then return end
	local ok, ch = pcall(function() return Actors.GetCharacter(Actors.GetByUserId(uid)) end)
	local r = ok and ch and ch:FindFirstChild("HumanoidRootPart")
	local root = myRoot()
	if not r or not root then return end
	local team = myTeam()
	local okT, theirs = pcall(Teams.GetCharacterTeamName, ch)
	if team and okT and theirs == team then return end
	local rel = r.Position - root.Position
	if Vector3.new(rel.X, 0, rel.Z).Magnitude > cfg.tackleRange then return end
	local v = r.AssemblyLinearVelocity
	return flat(r.Position + Vector3.new(v.X, 0, v.Z) * 0.4 - root.Position)
end

patch(CharCtl, "GetMoveCommand", function(orig)
	return function(char, ...)
		local command = orig(char, ...)
		if char ~= LP.Character then return command end
		local assist = S.forceMove
		if typeof(assist) ~= "Vector3" or assist.Magnitude < 1e-3 then
			-- La IA de portero solo actúa cuando el joystick o las teclas están sueltos.
			if S.gkAI and alive() then
				local ok, result = pcall(S.gkAI.command, command)
				if ok then return result end
			end
			return command
		end
		if typeof(command) ~= "Vector3" then return assist end
		local combined = command + assist
		return combined.Magnitude > 1 and combined.Unit or combined
	end
end)
patch(SlideInput, "HandleInputBegan", function(orig)
	return function(input, gp, ...)
		if alive() and cfg.tackleAssist and not gp and Controls.IsInput("Tackle", input) then
			local okD, dir = pcall(tackleAimDir)
			S.forceMove = okD and dir or nil
			if S.forceMove then S.tackles += 1 end
		end
		local res = table.pack(pcall(orig, input, gp, ...))
		S.forceMove = nil
		if not res[1] then error(res[2], 0) end
		return table.unpack(res, 2, res.n)
	end
end)

-- ==========================================================
-- ANTI-EXPLOIT COMPARTIDO
-- ==========================================================
local function refreshGuard()
	local hold = (cfg.reach and alive()) or (S.gkSnap and alive()) or (S.flickSnap and alive())
	pcall(AEScript.SetAttribute, AEScript, "LocalAntiExploitEnabled", not hold)
end
local function setGuard() refreshGuard() end
table.insert(S.restore, function() pcall(AEScript.SetAttribute, AEScript, "LocalAntiExploitEnabled", true) end)

-- ==========================================================
-- ASISTENCIA DE VOLEA
-- ==========================================================
S.flickUntil = 0
S.flickSnapped = false
flickStep = function()
	if os.clock() > S.flickUntil then setFlickBind(false) return end
	local owner = Renderer.GetOwnedUserId()
	if owner ~= nil and owner ~= LP.UserId then S.flickUntil = 0 return end
	local root, char = myRoot()
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum then return end
	local st = Renderer.GetMovementState()
	if type(st) ~= "table" or st.Mode ~= "Airborne" then return end
	local bw = ChargePathPreview.GetChargeBoundaryWorld(LP)
	local now = workspace:GetServerTimeNow()
	local s, target, tContact = st, nil, nil
	for i = 1, 45 do
		s = Physics.GetStateAtTime(s, now + i * 0.04, bw)
		if not s then break end
		if s.Velocity.Y < 0 and s.Position.Y <= root.Position.Y + 1.5 then target, tContact = s.Position, i * 0.04 break end
	end
	if not target then return end
	local d = Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z)
	local dist = d.Magnitude
	if dist > 1 then hum:Move(d.Unit, false) end
	local hs = hum:GetState()
	local airborne = hum.FloorMaterial == Enum.Material.Air or hs == Enum.HumanoidStateType.Jumping or hs == Enum.HumanoidStateType.Freefall
	if airborne and not S.flickSnapped and tContact <= 0.35 and dist > 2 and dist <= cfg.flickReach then
		S.flickSnapped = true
		S.flicks += 1
		S.flickSnap = true
		refreshGuard()
		root.CFrame = CFrame.new(Vector3.new(target.X, root.Position.Y, target.Z) - d.Unit * 1.5) * root.CFrame.Rotation
		task.delay(0.6, function()
			if alive() then S.flickSnap = false refreshGuard() end
		end)
	end
end

-- ==========================================================
-- ALCANCE EXTENDIDO
-- ==========================================================
local lastReach = 0
local function reachTick()
	if os.clock() - lastReach < 1 then return end
	if cfg.autoGK and isGoalkeeper() then return end
	if Renderer.GetOwnedUserId() ~= nil or Renderer.IsHidden() then return end
	local root, char = myRoot()
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local bp = Renderer.GetPosition()
	if not root or not hum or not bp or hum.Health <= 0 then return end
	if char:GetAttribute("Ragdolled") or char:GetAttribute("Stunned") then return end
	local rel = bp - root.Position
	local f = Vector3.new(rel.X, 0, rel.Z)
	local dist = f.Magnitude
	local feetY = root.Position.Y - hum.HipHeight - root.Size.Y / 2
	if dist <= 2.4 or dist > cfg.reachDist or bp.Y - feetY > 5 or bp.Y < feetY - 2 then return end
	lastReach = os.clock()
	root.CFrame = root.CFrame + f.Unit * math.min(dist - 1.5, 2)
	S.reaches += 1
end

-- ==========================================================
-- AUTO PORTERO: adaptador entre la IA (coxter_gk.lua) y el juego
-- ==========================================================
local UIS = game:GetService("UserInputService")
local goalSide = setmetatable({}, { __mode = "k" })

-- El frente de la portería apunta al campo (hacia la portería contraria), no al balón.
local function goalFrame(ball)
	local g = ownGoal()
	if not g then return nil end
	local cf, sz = g.CFrame, g.Size
	local wAxis, wHalf, dAxis, dHalf
	if sz.X >= sz.Z then
		wAxis, wHalf, dAxis, dHalf = cf.RightVector, sz.X / 2, cf.LookVector, sz.Z / 2
	else
		wAxis, wHalf, dAxis, dHalf = cf.LookVector, sz.Z / 2, cf.RightVector, sz.X / 2
	end
	local side = goalSide[g]
	if not side then
		local container = g.Parent and g.Parent.Parent
		for _, other in ipairs(goalParts()) do
			if other ~= g and other.Parent and other.Parent.Parent == container then
				local toward = (other.Position - cf.Position):Dot(dAxis)
				if math.abs(toward) > 40 then side = toward > 0 and 1 or -1 break end
			end
		end
		if not side then
			local reference = ball
			if not reference then
				local root = myRoot()
				reference = root and root.Position
			end
			if not reference then return nil end
			side = (reference - cf.Position):Dot(dAxis) >= 0 and 1 or -1
		end
		goalSide[g] = side
	end
	local n = dAxis * side
	return {
		mouth = cf.Position + n * dHalf, n = n, wAxis = wAxis, wHalf = wHalf,
		bottom = cf.Position.Y - sz.Y / 2, top = cf.Position.Y + sz.Y / 2,
	}
end

-- En táctil: si la estirada ocultara los controles móviles, se devuelven a su estado previo.
local function guardTouchControls()
	if not UIS.TouchEnabled then return end
	local ok, restore = pcall(function()
		local gui = game:GetService("GuiService")
		local playerGui = LP:FindFirstChildOfClass("PlayerGui")
		local touchGui = playerGui and playerGui:FindFirstChild("TouchGui")
		local controls, visible = gui.TouchControlsEnabled, touchGui and touchGui.Enabled
		return function()
			if controls == true and gui.TouchControlsEnabled == false then
				gui.TouchControlsEnabled = true
				logLine("TouchControlsEnabled restaurado")
			end
			if visible == true and touchGui.Parent and touchGui.Enabled == false then
				touchGui.Enabled = true
				logLine("TouchGui restaurado")
			end
		end
	end)
	if ok then task.delay(CONTROL_CHECK_DELAY, function() pcall(restore) end) end
end

local function inputName()
	local ok, value = pcall(function() return UIS:GetLastInputType() end)
	return ok and tostring(value) or "?"
end

local boundary, boundaryAt = nil, -1
local function ballBoundary()
	local now = os.clock()
	if now - boundaryAt > 0.2 then
		local ok, value = pcall(ChargePathPreview.GetChargeBoundaryWorld, LP)
		boundary, boundaryAt = ok and value or nil, now
	end
	return boundary
end

local function safe(fn, ...)
	local ok, value = pcall(fn, ...)
	if ok then return value end
	return nil
end

local GKAI = newKeeperAI({
	cfg = cfg,
	localUserId = LP.UserId,
	ballRadius = Physics.BallRadius,
	now = os.clock,
	serverNow = function() return workspace:GetServerTimeNow() end,
	getBall = function() return safe(Renderer.GetPosition) end,
	getState = function() return safe(Renderer.GetMovementState) end,
	getOwner = function() return safe(Renderer.GetOwnedUserId) end,
	isHidden = function() return safe(Renderer.IsHidden) == true end,
	predict = function(state, at)
		local result = safe(Physics.GetStateAtTime, state, at, ballBoundary())
		return result and result.Position
	end,
	goal = goalFrame,
	keeper = function()
		local root, char = myRoot()
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not root or not hum then return nil end
		local speed = safe(AM.GetBaseWalkSpeed, char)
		if type(speed) ~= "number" or speed <= 0 then speed = hum.WalkSpeed end
		if type(speed) ~= "number" or speed <= 0 then speed = 16 end
		return {
			pos = root.Position, speed = speed, isKeeper = isGoalkeeper(),
			blocked = hum.Health <= 0 or char:GetAttribute("Ragdolled") == true or char:GetAttribute("Stunned") == true,
		}
	end,
	carrier = function(userId)
		local character = safe(function() return Actors.GetCharacter(Actors.GetByUserId(userId)) end)
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root then return nil end
		local team, theirs = myTeam(), safe(Teams.GetCharacterTeamName, character)
		return { pos = root.Position, look = root.CFrame.LookVector, enemy = not (team and theirs == team) }
	end,
	nearestEnemy = function(point)
		local best
		for _, other in ipairs(otherCharacters()) do
			if other.enemy and other.root.Parent then
				local d = Vector3.new(other.root.Position.X - point.X, 0, other.root.Position.Z - point.Z).Magnitude
				if not best or d < best then best = d end
			end
		end
		return best
	end,
	-- Estirada nativa del juego: no se simulan teclas ni toques.
	dive = function()
		guardTouchControls()
		local before = inputName()
		local ok, err = pcall(GKRole.Dive)
		logLine(string.format("dive ok=%s %s input %s -> %s", tostring(ok), tostring(err), before, inputName()))
	end,
	jump = function()
		local _, char = myRoot()
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then pcall(function() hum.Jump = true end) end
	end,
	onSave = function() S.saves += 1 end,
})
S.gkAI = GKAI

-- ==========================================================
-- ANTI-LAG VISUAL
-- ==========================================================
local AL = { on = false, saved = setmetatable({}, { __mode = "k" }), conn = nil, light = {}, crowd = {} }
local AL_EFFECT = {
	ParticleEmitter = true, Trail = true, Beam = true, Smoke = true, Fire = true,
	Sparkles = true, PointLight = true, SpotLight = true, SurfaceLight = true,
}
local function alKeep(inst)
	local p = inst
	for _ = 1, 8 do
		if not p or p == workspace then return false end
		if p == workspace:FindFirstChild("Characters") then return true end
		if p.Name:lower():find("ball", 1, true) then return true end
		p = p.Parent
	end
	return false
end
local function alApply(inst)
	if not AL.on or not AL_EFFECT[inst.ClassName] or AL.saved[inst] ~= nil then return end
	if alKeep(inst) then return end
	AL.saved[inst] = inst.Enabled
	inst.Enabled = false
end
local function alRestore()
	for inst, was in pairs(AL.saved) do
		if inst.Parent then pcall(function() inst.Enabled = was end) end
	end
	AL.saved = setmetatable({}, { __mode = "k" })
	for obj, val in pairs(AL.light) do
		if obj.Parent then pcall(function() obj[val[1]] = val[2] end) end
	end
	AL.light = {}
	for part, t in pairs(AL.crowd) do
		if part.Parent then pcall(function() part.Transparency = t end) end
	end
	AL.crowd = {}
	if AL.conn then AL.conn:Disconnect() AL.conn = nil end
end
local function alToggle(on)
	if on == AL.on then return end
	AL.on = on
	if not on then alRestore() return end
	local Lighting = game:GetService("Lighting")
	local function grab(obj, prop)
		AL.light[obj] = { prop, obj[prop] }
	end
	if cfg.alLight then
		grab(Lighting, "GlobalShadows")
		grab(Lighting, "FogEnd")
		Lighting.GlobalShadows = false
		Lighting.FogEnd = 100000
		for _, e in ipairs(Lighting:GetChildren()) do
			if e:IsA("Atmosphere") then
				AL.light[e] = { "Density", e.Density }
				e.Density = 0
			elseif e:IsA("PostEffect") and e.Enabled then
				AL.light[e] = { "Enabled", true }
				e.Enabled = false
			end
		end
	end
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if terrain and terrain.Decoration then
		AL.light[terrain] = { "Decoration", true }
		terrain.Decoration = false
	end
	if cfg.alCrowd then
		local n = 0
		for _, d in ipairs(workspace:GetDescendants()) do
			local name = d.Name:lower()
			if d:IsA("BasePart") and (name:find("crowd", 1, true) or name:find("spectator", 1, true) or name:find("public", 1, true)) then
				AL.crowd[d] = d.Transparency
				d.Transparency = 1
			end
			n += 1
			if n % 400 == 0 then task.wait() end
		end
	end
	if cfg.alEffects then
		task.spawn(function()
			local n = 0
			for _, d in ipairs(workspace:GetDescendants()) do
				alApply(d)
				n += 1
				if n % 400 == 0 then task.wait() end
			end
		end)
		AL.conn = workspace.DescendantAdded:Connect(function(d)
			if AL.on and cfg.alEffects then alApply(d) end
		end)
	end
end
table.insert(S.restore, function() alToggle(false) end)

-- ==========================================================
-- PLANIFICADOR ÚNICO
-- ==========================================================
local tasks = {}
local function every(dt, fn, name)
	local t = { dt = dt, next = 0, fn = fn, name = name or "task", lastError = nil }
	table.insert(tasks, t)
	return t
end
local hbDt = 0
local function heartbeat(dt)
	hbDt = hbDt == 0 and dt or (hbDt * 0.9 + dt * 0.1)
	S.fps = 1 / math.max(hbDt, 1e-3)
	local now = os.clock()
	for _, t in ipairs(tasks) do
		if now >= t.next then
			t.next = now + t.dt
			local ok, err = xpcall(t.fn, traceError)
			if not ok and t.lastError ~= tostring(err) then
				t.lastError = tostring(err)
				warn("[Coxter Hub] " .. text(T("err.task", t.name, t.lastError)))
			end
		end
	end
end
conn(RunService.Heartbeat:Connect(heartbeat))

local gkTask
gkTask = every(0.05, function()
	if not cfg.autoGK then
		if GKAI.state ~= "idle" then GKAI.reset() end
		gkTask.dt = 0.25
		return
	end
	GKAI.step()
	gkTask.dt = GKAI.nextInterval()
end, "Auto GK")
every(0.05, function() if cfg.autoDribble then tryDribble(nil) end end, "Auto Dribble")
every(1, function() if cfg.reach then reachTick() end end, "Reach")

pcall(function()
	conn(RS.Remotes.Characters.MovementCorrection.OnClientEvent:Connect(function()
		S.corrections += 1
		logLine(text(T("log.correction", tostring(cfg.reach), tostring(cfg.autoGK))))
	end))
end)

-- ==========================================================
-- INTERFAZ
-- ==========================================================
local function refreshSpeed()
	pcall(MovementC.SetMultiplier, "CoxterHubRefresh", { WalkSpeed = 1 })
	pcall(MovementC.ClearMultiplier, "CoxterHubRefresh")
end
local controls = {} -- clave de cfg -> control, para sincronizar al restablecer
local function setCfg(key, after)
	return function(v)
		if cfg[key] ~= v then cfg[key] = v saveCfg() end
		if after then after() end
	end
end
local function toggle(sec, textKey, key, after)
	controls[key] = sec:Toggle({ name = T(textKey), default = cfg[key], Callback = setCfg(key, after) })
end
local function slider(sec, textKey, key, min, max, decimals, after)
	controls[key] = sec:Slider({ name = T(textKey), min = min, max = max, default = cfg[key], decimals = decimals, Callback = setCfg(key, after) })
end
local function note(sec, textKey) sec:Label({ name = T(textKey) }) end
local function liveLabel(sec, getText)
	local l = sec:Label({ name = Library:Dynamic(getText) })
	task.spawn(function()
		while alive() do
			pcall(l.set, Library:Dynamic(getText))
			task.wait(LABEL_INTERVAL)
		end
	end)
end

-- Valores internos de las listas (no cambian con el idioma).
local CHOICES = {
	corner = { prefix = "corner.", items = { "Away From Keeper", "Far Corner", "Near Corner" } },
	height = { prefix = "height.", items = { "Top", "Low" } },
	curveStyle = { prefix = "style.", items = { "Into Corner", "Around Post" } },
	curveMode = { prefix = "mode.", items = { "Auto", "Left", "Right", "Random" } },
}
-- Migra valores guardados como texto traducido por versiones anteriores.
for key, choice in pairs(CHOICES) do
	if not table.find(choice.items, cfg[key]) then
		local found
		for _, item in ipairs(choice.items) do
			local entry = Library.Strings[choice.prefix .. item]
			if entry and (entry[1] == cfg[key] or entry[2] == cfg[key]) then found = item break end
		end
		cfg[key] = found or DEFAULTS[key]
	end
end
local function choiceDrop(sec, textKey, key)
	local choice = CHOICES[key]
	controls[key] = sec:Dropdown({
		name = T(textKey),
		items = choice.items,
		default = cfg[key],
		format = function(item) return T(choice.prefix .. item) end,
		Callback = setCfg(key),
	})
end

if type(Library.Splash) == "function" then pcall(Library.Splash, Library, { name = "COXTER HUB", subtitle = "PURPLE  /  SILVER", status = T("ui.initializing") }) end
if not alive() then return end
local win = Library:window({ name = "Coxter Hub", badge = "CH", watermark = "PURPLE × SILVER" })
assert(type(win) == "table" and type(win.Tab) == "function", "La biblioteca no pudo crear la ventana")

local asist = win:Tab({ name = T("tab.assist"), icon = "lucide:crosshair" })
local sa = asist:Section({ name = T("sec.aim"), side = "left" })
toggle(sa, "aim.silent", "silentAim")
choiceDrop(sa, "aim.corner", "corner")
choiceDrop(sa, "aim.height", "height")
slider(sa, "aim.inset", "inset", 1, 8, 1)
note(sa, "aim.help")
toggle(sa, "aim.aimbot", "aimbot")
note(sa, "aim.aimbot_help")

local bl = asist:Section({ name = T("sec.ball"), side = "right" })
toggle(bl, "ball.dribble", "autoDribble")
slider(bl, "ball.dribble_range", "dribbleRange", 5, 25, 1)
note(bl, "ball.dribble_help")
toggle(bl, "ball.reach", "reach", setGuard)
slider(bl, "ball.reach_dist", "reachDist", 3, 5, 1)
note(bl, "ball.reach_help")
toggle(bl, "ball.flick", "flickAssist")
slider(bl, "ball.flick_reach", "flickReach", 3, 16, 1)
note(bl, "ball.flick_help")
toggle(bl, "ball.tackle", "tackleAssist")
slider(bl, "ball.tackle_range", "tackleRange", 8, 23, 1)
note(bl, "ball.tackle_help")
liveLabel(bl, function() return T("ball.counters", S.dribbles, S.reaches, S.tackles, S.flicks) end)

local mv = asist:Section({ name = T("sec.movement"), side = "left" })
toggle(mv, "mv.stamina", "infStamina", applyStamina)
toggle(mv, "mv.speed", "speedOn", refreshSpeed)
slider(mv, "mv.speed_mult", "speed", 1, 3, 2, refreshSpeed)
toggle(mv, "mv.gk_speed", "gkSpeedOn", refreshSpeed)
slider(mv, "mv.gk_mult", "gkSpeed", 1, 3, 2, refreshSpeed)
note(mv, "mv.help")

local cv = win:Tab({ name = T("tab.curve"), icon = "lucide:wind" })
local cvs = cv:Section({ name = T("sec.curve"), side = "left" })
toggle(cvs, "curve.enable", "curve")
slider(cvs, "curve.strength", "curveAmount", 0.1, 1, 2)
choiceDrop(cvs, "curve.style", "curveStyle")
choiceDrop(cvs, "curve.direction", "curveMode")
note(cvs, "curve.help")
liveLabel(cvs, function() return T("curve.last", S.lastShot) end)
liveLabel(cvs, function() return T("curve.assisted", S.aimed) end)

local gkTab = win:Tab({ name = T("tab.gk"), icon = "lucide:shield" })
local gks = gkTab:Section({ name = T("sec.autogk"), side = "left" })
toggle(gks, "gk.enable", "autoGK", function() GKAI.reset() end)
toggle(gks, "gk.hold", "gkHold")
toggle(gks, "gk.use_dive", "gkUseDive")
toggle(gks, "gk.jump", "gkJump")
toggle(gks, "gk.claim", "gkClaim")
slider(gks, "gk.depth", "gkDepth", 2.5, 8, 1)
slider(gks, "gk.dive", "gkDive", 3, 24, 1)
slider(gks, "gk.manual", "gkManualPause", 0.2, 1.5, 2)
note(gks, "gk.help")
local gka = gkTab:Section({ name = T("sec.gk_tuning"), side = "right" })
slider(gka, "gk.sensitivity", "gkSensitivity", 0, 1, 2)
slider(gka, "gk.reaction", "gkReaction", 0, 0.25, 2)
slider(gka, "gk.lead", "gkLead", 0, 0.4, 2)
slider(gka, "gk.range", "gkRange", 30, 140, 0)
slider(gka, "gk.horizon", "gkHorizon", 1, 3, 1)
slider(gka, "gk.precision", "gkPrecision", 1, 3, 0)
slider(gka, "gk.margin", "gkMargin", 0, 2, 2)
slider(gka, "gk.rate", "gkRate", 15, 60, 0)
local gki = gkTab:Section({ name = T("sec.gk_status"), side = "right" })
liveLabel(gki, function() return T("gk.is", isGoalkeeper() and T("common.yes") or T("common.no")) end)
liveLabel(gki, function() return T("gk.state", T("gk.st." .. (cfg.autoGK and GKAI.state or "idle"))) end)
liveLabel(gki, function() return T("gk.play", T("gk.kind." .. GKAI.kind)) end)
liveLabel(gki, function()
	if GKAI.time then return T("gk.ball", T("gk.eta", GKAI.time)) end
	if cfg.autoGK and GKAI.distance then return T("gk.ball", T("gk.distance", GKAI.distance)) end
	return T("gk.ball", "-")
end)
liveLabel(gki, function() return T("gk.saves", S.saves) end)
liveLabel(gki, function() return T("gk.dives", GKAI.dives or 0) end)

local function restartAntiLag() if cfg.antiLag then alToggle(false) alToggle(true) end end
local pf = win:Tab({ name = T("tab.performance"), icon = "lucide:gauge" })
local als = pf:Section({ name = T("sec.antilag"), side = "left" })
toggle(als, "pf.antilag", "antiLag", function() alToggle(cfg.antiLag) end)
toggle(als, "pf.effects", "alEffects", restartAntiLag)
toggle(als, "pf.lights", "alLight", restartAntiLag)
toggle(als, "pf.crowd", "alCrowd", restartAntiLag)
note(als, "pf.help")
local ins = pf:Section({ name = T("sec.internal"), side = "right" })
toggle(ins, "pf.adaptive", "adapt")
toggle(ins, "pf.debug", "debug")
liveLabel(ins, function() return T("pf.fps", math.floor(S.fps + 0.5)) end)
liveLabel(ins, function() return T("pf.tasks", #tasks, S.corrections) end)

local settingsTab = win:Tab({ name = T("tab.settings"), icon = "lucide:settings" })
local cfs = settingsTab:Section({ name = T("sec.script"), side = "left" })
cfs:Label({ name = T("set.version", VERSION) })
local function applyLanguage(lang)
	cfg.language = lang == "en" and "en" or "es"
	Library:set_language(cfg.language)
	saveCfg()
end
controls.language = cfs:Dropdown({
	name = T("set.language"),
	items = { "es", "en" },
	default = cfg.language,
	format = function(item) return T("lang." .. item) end,
	Callback = function(value)
		if value == cfg.language then return end
		applyLanguage(value)
		Library:create_notification({ name = T("set.language_changed"), duration = 3 })
	end,
})
cfs:Button({ name = T("set.save"), Callback = function() saveCfg() Library:create_notification({ name = T("set.saved"), duration = 3 }) end })
cfs:Button({ name = T("set.reset"), Callback = function()
	for k, v in pairs(DEFAULTS) do cfg[k] = v end
	saveCfg()
	applyLanguage(cfg.language)
	for key, control in pairs(controls) do pcall(function() control:set(DEFAULTS[key]) end) end
	refreshSpeed()
	applyStamina()
	setGuard()
	alToggle(cfg.antiLag)
	Library:create_notification({ name = T("set.reset_done"), duration = 4 })
end })
cfs:Button({ name = T("set.unload"), Callback = function() S.Unload() end })

applyStamina()
setGuard()
Library:create_notification({ name = T("set.loaded"), duration = 4 })
end

-- ==========================================================
-- ARRANQUE Y CLEANUP ANTE FALLOS
-- ==========================================================
local booted, bootError = xpcall(__CoxterBoot, function(err)
	return debug and debug.traceback and debug.traceback(tostring(err), 2) or tostring(err)
end)
if not booted then
	if S and S.Unload then pcall(S.Unload) end
	if getgenv().CoxterHubToken == TOKEN then getgenv().CoxterHub = nil end
	warn("[Coxter Hub] " .. tostring(bootError))
end
