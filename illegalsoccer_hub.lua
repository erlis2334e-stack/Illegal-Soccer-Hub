local function __EzeBoot()
-- Eze Hub · Illegal Soccer · v1.1.0
-- Archivo principal. Se actualiza aquí; el loader no se toca.
-- Configuración en illegalsoccer_hub_cfg.json · Registro en illegalsoccer_shotlog.txt
local VERSION = "1.1.0"
local CFG_FILE = "illegalsoccer_hub_cfg.json"
local LOG_FILE = "illegalsoccer_shotlog.txt"

local G = getgenv()
local TOKEN = {}
G.EzeISToken = TOKEN
if G.EzeIS and G.EzeIS.Unload then pcall(G.EzeIS.Unload) end
if not game:IsLoaded() then game.Loaded:Wait() end
if G.EzeISToken ~= TOKEN then return end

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
	autoGK = false, gkDive = 12, gkLead = 0.12, gkRange = 70, gkHold = true,
	antiLag = false, alEffects = true, alLight = true, alCrowd = false,
	adapt = true, debug = false,
}
local cfg = table.clone(DEFAULTS)
pcall(function() for k, v in pairs(Http:JSONDecode(readfile(CFG_FILE))) do if cfg[k] ~= nil then cfg[k] = v end end end)
cfg.speed, cfg.gkSpeed = math.clamp(cfg.speed, 1, 3), math.clamp(cfg.gkSpeed, 1, 3)
cfg.reachDist = math.clamp(cfg.reachDist, 3, 5)
cfg.gkDive = math.clamp(cfg.gkDive == 9 and 12 or cfg.gkDive, 3, 24)
cfg.gkLead = math.clamp(cfg.gkLead, 0, 0.4)
cfg.gkRange = math.clamp(cfg.gkRange, 30, 120)
local function saveCfg() pcall(writefile, CFG_FILE, Http:JSONEncode(cfg)) end

local S = {
	conns = {}, restore = {}, cfg = cfg, aimed = 0, dribbles = 0, reaches = 0, tackles = 0,
	flicks = 0, saves = 0, lastShot = "-", curveSign = 1, charging = false,
	gkMove = nil, gkDiveMove = nil, gkDiveMoveUntil = 0,
	gkSnap = false, flickSnap = false, fps = 60, corrections = 0,
}
G.EzeIS = S
local function alive() return G.EzeIS == S end
local function traceError(err)
	local message = tostring(err)
	local dbg = debug
	if type(dbg) == "table" and type(dbg.traceback) == "function" then
		return dbg.traceback(message, 2)
	end
	return message
end
local function conn(c) table.insert(S.conns, c) return c end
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
			msg = string.format("%s, más cerca a %.1f studs (lado %.1f, altura %.1f), curva %s",
				short > 1 and string.format("se detuvo %.0f studs antes (atajada o poste)", short) or "llegó a la profundidad del objetivo",
				bestD, off:Dot(right), off.Y, curve and string.format("%.2f", curve) or "ninguna")
		else
			msg = "sin datos del balón"
		end
		S.lastShot = msg
		logLine(os.date("%H:%M:%S ") .. msg)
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
			warn("[Illegal Soccer Hub] hookCharge: " .. tostring(result))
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
local AIMBOT_BIND = "EzeISAimbot"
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

local FLICK_BIND = "EzeISFlickAssist"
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
				local flickKind = Cmds.Kinds and Cmds.Kinds.RainbowFlick
				local flick = type(cmd) == "table" and flickKind ~= nil and cmd.Kind == flickKind
				-- RainbowFlick puede no estar clasificado como Kick/Tackle.
				-- Detectarlo por separado evita que isShotCommand bloquee la asistencia.
				if shot or flick then
					if name == "Start" then
						if shot then
							S.charging = true
							if cfg.aimbot then setAimbotBind(true) end
							if cfg.curve and cfg.curveMode == "Random" then S.curveSign = math.random(0, 1) == 1 and 1 or -1 end
						end
						if flick then
							S.flickUntil, S.flickSnapped = os.clock() + 2.2, false
							if cfg.flickAssist then setFlickBind(true) end
							logLine("flick detectado")
						end
					elseif name == "Release" then
						if shot then
							S.charging = false
							setAimbotBind(false)
						end
					end
					if shot then pcall(rewrite, cmd, name) end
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
	pcall(SprintC.SetUnlimitedStamina, "EzeHub", cfg.infStamina and alive())
end
table.insert(S.restore, function() pcall(SprintC.SetUnlimitedStamina, "EzeHub", false) end)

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
		if S.forceMove and char == LP.Character then return S.forceMove end
		return orig(char, ...)
	end
end)
patch(CharCtl, "GetMoveCommand", function(orig)
	return function(char, ...)
		if char == LP.Character and S.gkDiveMove and os.clock() < S.gkDiveMoveUntil then
			return S.gkDiveMove
		end
		if S.gkMove and char == LP.Character and not S.forceMove then return S.gkMove end
		return orig(char, ...)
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
	local target, tContact = nil, nil
	-- Cada consulta parte del mismo estado actual; GetStateAtTime recibe
	-- un timestamp absoluto y no debe encadenarse desde el estado anterior.
	for i = 1, 45 do
		local okState, predicted = pcall(Physics.GetStateAtTime, st, now + i * 0.04, bw)
		if not okState or type(predicted) ~= "table" or not predicted.Position or not predicted.Velocity then break end
		if predicted.Velocity.Y < 0 and predicted.Position.Y <= root.Position.Y + 1.5 then
			target, tContact = predicted.Position, i * 0.04
			break
		end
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
-- AUTO PORTERO · CEREBRO PREDICTIVO
-- ==========================================================
local UIS = game:GetService("UserInputService")

local GK = {
	lastDive = 0, owned = false, info = "-", diveUntil = 0,
	lastTarget = nil, confidence = 0, guardOn = false,
	manualTouches = {}, manualKeys = {},
}
S.gk = GK

local function goalFrame(g, fromPos)
	local cf, sz = g.CFrame, g.Size
	local wAxis, wHalf, dAxis, dHalf
	if sz.X >= sz.Z then
		wAxis, wHalf, dAxis, dHalf = cf.RightVector, sz.X / 2, cf.LookVector, sz.Z / 2
	else
		wAxis, wHalf, dAxis, dHalf = cf.LookVector, sz.Z / 2, cf.RightVector, sz.X / 2
	end
	local n = (fromPos - cf.Position):Dot(dAxis) >= 0 and dAxis or -dAxis
	return {
		mouth = cf.Position + n * dHalf, n = n, wAxis = wAxis, wHalf = wHalf,
		bottom = cf.Position.Y - sz.Y / 2, top = cf.Position.Y + sz.Y / 2,
	}
end

-- ---------- detección conservadora de entrada manual ----------
-- No consume entradas ni simula pulsaciones. Solo detecta el joystick táctil
-- habitual de la zona inferior izquierda y las teclas de movimiento.
local function touchInMoveZone(input)
	local cam = workspace.CurrentCamera
	if not cam then return false end
	local vp, p = cam.ViewportSize, input.Position
	return p.X <= vp.X * 0.46 and p.Y >= vp.Y * 0.38
end

conn(UIS.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		if touchInMoveZone(input) then GK.manualTouches[input] = true end
	elseif input.UserInputType == Enum.UserInputType.Keyboard then
		local k = input.KeyCode
		if k == Enum.KeyCode.W or k == Enum.KeyCode.A or k == Enum.KeyCode.S or k == Enum.KeyCode.D
			or k == Enum.KeyCode.Up or k == Enum.KeyCode.Down
			or k == Enum.KeyCode.Left or k == Enum.KeyCode.Right then
			GK.manualKeys[k] = true
		end
	end
end))
conn(UIS.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch then
		GK.manualTouches[input] = nil
	elseif input.UserInputType == Enum.UserInputType.Keyboard then
		GK.manualKeys[input.KeyCode] = nil
	end
end))

local function manualNow()
	return next(GK.manualTouches) ~= nil or next(GK.manualKeys) ~= nil
end

-- ---------- inspección segura del mecanismo de estirada ----------
-- No ejecuta handlers ni pulsa controles. Recoge las exportaciones reales
-- del módulo y la estructura del control visible para identificar la firma.
local Dive = { ready = false, mode = "mecanismo pendiente de inspección", fires = 0, inspected = false }

local function inspectDiveRuntime()
	local function emit(s) warn("[EzeGK-DIAG] " .. tostring(s)) end
	local function keysOf(t, label)
		local keys = {}
		for k, v in pairs(t) do
			if type(k) == "string" then
				table.insert(keys, k .. (type(v) == "function" and "()" or ""))
			end
		end
		table.sort(keys)
		emit(label .. " exports: " .. (#keys > 0 and table.concat(keys, ", ") or "(vacío)"))
		for k, v in pairs(t) do
			if type(k) == "string" and type(v) == "function"
				and (k:lower():find("dive", 1, true) or k:lower():find("input", 1, true)
				or k:lower():find("goal", 1, true) or k:lower():find("keeper", 1, true)) then
				local sig = "firma no disponible"
				if debug and type(debug.info) == "function" then
					local ok, n, variadic = pcall(debug.info, v, "a")
					if ok then sig = "parámetros=" .. tostring(n) .. ", variadic=" .. tostring(variadic) end
				end
				emit(label .. "." .. k .. " " .. sig)
			end
		end
	end

	emit("inicio de inspección; no se ejecutará ninguna acción")
	keysOf(GKRole, "GKRole")
	keysOf(Controls, "Controls")

	local pg = LP:FindFirstChildOfClass("PlayerGui")
	if not pg then emit("PlayerGui no disponible") return end
	local found = 0
	for _, d in ipairs(pg:GetDescendants()) do
		if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("ImageButton") then
			local txt = (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text or ""
			if type(txt) == "string" then
				local low = txt:lower()
				if low:find("estirada", 1, true) or low:find("dive", 1, true) then
					found += 1
					emit("etiqueta " .. d:GetFullName() .. " class=" .. d.ClassName
						.. " text=" .. txt .. " pos=" .. tostring(d.AbsolutePosition)
						.. " size=" .. tostring(d.AbsoluteSize))
					local parent = d.Parent
					if parent then
						for _, b in ipairs(parent:GetDescendants()) do
							if b:IsA("GuiButton") then
								emit("botón relacionado " .. b:GetFullName() .. " class=" .. b.ClassName
									.. " visible=" .. tostring(b.Visible) .. " active=" .. tostring(b.Active)
									.. " text=" .. tostring(b:IsA("TextButton") and b.Text or ""))
							end
						end
					end
				end
			end
		end
	end
	emit("etiquetas coincidentes: " .. tostring(found))
	emit("fin de inspección; no se pulsó ningún botón")
end

local function gkDive(target, gf, ballLateral)
	if not isGoalkeeper() or type(GKRole.Dive) ~= "function" then return false end
	-- Prioriza el desplazamiento lateral hacia el punto de intercepción.
	-- Nunca añade impulso hacia dentro del arco: la componente de profundidad
	-- solo puede empujar hacia fuera y queda limitada para no robar fuerza lateral.
	local root = myRoot()
	local off = root and target and Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z)
	if off and off.Magnitude > 0.05 and gf and gf.wAxis and gf.n then
		-- La dirección lateral de la estirada sale del impacto respecto al centro del arco,
		-- no de la posición del portero. Así un tiro central no provoca una estirada al costado
		-- solo porque el portero esté desplazado de su posición ideal.
		local side = tonumber(ballLateral) or 0
		local depth = math.max(0, off:Dot(gf.n))
		local outward = math.min(depth, math.max(math.abs(side) * 0.25, 0.20))
		local diveDir = gf.wAxis * side + gf.n * outward
		S.gkDiveMove = diveDir.Magnitude > 0.05 and diveDir.Unit or nil
		S.gkDiveMoveUntil = os.clock() + 0.38
	else
		S.gkDiveMove = nil
		S.gkDiveMoveUntil = 0
	end
	local ok, result = pcall(GKRole.Dive)
	if not ok then
		S.gkDiveMove, S.gkDiveMoveUntil = nil, 0
		GK.info = "falló GKRole.Dive(): " .. tostring(result)
		return false
	end
	GK.lastDive = os.clock()
	GK.diveUntil = GK.lastDive + 0.42
	S.gkMove = nil
	Dive.fires += 1
	return true
end

-- ---------- predicción ----------
-- GetStateAtTime recibe tiempo absoluto para estados de Renderer.
-- Si la consulta física falla, se conserva la solución balística analítica.
local function predictIntercept(gf)
	if Renderer.IsHidden() then return nil, nil, nil, "balón oculto" end
	local p0 = Renderer.GetPosition()
	local st = Renderer.GetMovementState()
	if typeof(p0) ~= "Vector3" or type(st) ~= "table" then
		return nil, nil, nil, "sin estado del balón"
	end
	local vel = st.Velocity
	if typeof(vel) ~= "Vector3" then return nil, nil, nil, "sin velocidad" end

	local depth = (p0 - gf.mouth):Dot(gf.n)
	if depth <= 0.35 then return nil, nil, nil, "balón detrás del plano" end
	local vn = vel:Dot(gf.n)
	if vn >= -0.05 then return nil, nil, nil, "sin trayectoria hacia la portería" end

	local horizon = math.clamp(1.15 + cfg.gkLead, 0.55, 1.8)
	local tHit = depth / -vn
	if tHit <= 0 or tHit > horizon then return nil, nil, nil, "fuera del horizonte" end

	local gravity = Vector3.new(0, -workspace.Gravity, 0)
	local hit = p0 + vel * tHit + gravity * (0.5 * tHit * tHit)

	local okBoundary, bw = pcall(ChargePathPreview.GetChargeBoundaryWorld, LP)
	if okBoundary and bw then
		local okState, state = pcall(
			Physics.GetStateAtTime,
			st,
			workspace:GetServerTimeNow() + tHit,
			bw
		)
		if okState and type(state) == "table" and typeof(state.Position) == "Vector3" then
			hit = state.Position
		end
	end

	local lateral = (hit - gf.mouth):Dot(gf.wAxis)
	local outside = math.abs(lateral) > gf.wHalf + 1.4
		or hit.Y < gf.bottom - 1.2 or hit.Y > gf.top + 1.6
	return hit, tHit, lateral, outside and "fuera del arco" or nil
end

-- ---------- movimiento y protección ----------
local function gkSetMove(root, target, deadzone)
	if manualNow() then
		S.gkMove = nil
		return 0
	end
	local off = Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z)
	local dist = off.Magnitude
	if dist > (deadzone or 0.45) then
		S.gkMove = off.Unit
	else
		S.gkMove = nil
	end
	return dist
end

local function gkGuard(on)
	if on == GK.guardOn then return end
	GK.guardOn = on
	S.gkSnap = on
	refreshGuard()
end

local function gkStop()
	S.gkMove, S.gkDiveMove, S.gkDiveMoveUntil = nil, nil, 0
	GK.diveUntil = 0
	gkGuard(false)
end

local function gkTick()
	if not cfg.autoGK then
		GK.info = "desactivado"
		gkStop()
		return
	end

	local root, char = myRoot()
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not Dive.inspected then
		Dive.inspected = true
		task.delay(1.5, function()
			if alive() then pcall(inspectDiveRuntime) end
		end)
	end
	if not root or not hum or hum.Health <= 0 or not isGoalkeeper()
		or char:GetAttribute("Ragdolled") or char:GetAttribute("Stunned") then
		GK.info = "esperando portero activo"
		gkStop()
		return
	end

	local ball = Renderer.GetPosition()
	local goal = ownGoal()
	if not ball or not goal then
		GK.info = "esperando balón/portería"
		S.gkMove = nil
		gkGuard(false)
		return
	end

	local gf = goalFrame(goal, ball)
	local owned = Renderer.GetOwnedUserId() == LP.UserId
	if owned and not GK.owned and (ball - gf.mouth).Magnitude < 14 then
		S.saves += 1
	end
	GK.owned = owned
	if owned then
		S.gkMove = nil
		GK.info = "balón en posesión"
		gkGuard(false)
		return
	end

	-- El movimiento manual no debe cancelar la lectura del tiro ni la estirada.
	-- Solo desactiva el desplazamiento automático mientras el usuario mueve el joystick.
	local manual = manualNow()
	if manual then S.gkMove = nil end

	local now = os.clock()
	local diving = now < GK.diveUntil
	local depth = (ball - gf.mouth):Dot(gf.n)
	local lateralBall = (ball - gf.mouth):Dot(gf.wAxis)
	local margin = cfg.gkHold and 0.9 or 2.2
	local halfSafe = math.max(0.5, gf.wHalf - margin)
	local keeperDepth = math.clamp(2.2 + math.abs(depth) / 26, 2.2, 4.2)
	local ratio = math.clamp(keeperDepth / math.max(math.abs(depth), keeperDepth), 0, 1)
	local coverLateral = math.clamp(lateralBall * ratio, -halfSafe, halfSafe)
	local cover = gf.mouth + gf.n * keeperDepth + gf.wAxis * coverLateral
	cover = Vector3.new(cover.X, root.Position.Y, cover.Z)

	local hit, tHit, lateral, note
	if (ball - gf.mouth).Magnitude <= cfg.gkRange then
		local ok, h, t, l, nt = pcall(predictIntercept, gf)
		if ok then
			hit, tHit, lateral, note = h, t, l, nt
		else
			GK.info = "error de predicción: " .. tostring(h)
		end
	end

	gkGuard(not diving)
	if hit and tHit and not note then
		local hitLateral = math.clamp(lateral or 0, -gf.wHalf - 0.8, gf.wHalf + 0.8)
		local hitTarget = gf.mouth + gf.n * 1.9 + gf.wAxis * hitLateral
		hitTarget = Vector3.new(hitTarget.X, root.Position.Y, hitTarget.Z)

		if diving then
			S.gkMove = nil
		else
			local dist
			if manual then
				dist = (root.Position - hitTarget).Magnitude
				S.gkMove = nil
			else
				dist = gkSetMove(root, hitTarget, 0.45)
			end
			local needDist = math.abs(lateral or 0)
			local high = (hit.Y - gf.bottom) > 2.1
			-- Evita estiradas laterales por pequeñas desviaciones: el centro se cubre con la posición/guardia.
			local needsDive = needDist > 2.5 or (high and needDist > 1.25)
			if needsDive and needDist <= math.max(cfg.gkDive, 3)
				and tHit <= math.clamp(needDist / 16 + 0.10, 0.10, 0.55) + cfg.gkLead
				and now - GK.lastDive > 0.55 then
				if gkDive(hitTarget, gf, lateral) then
					GK.info = string.format("¡estirada automática! %.2fs", tHit)
				else
					GK.info = "tiro peligroso · " .. tostring(GK.info)
				end
			else
				GK.info = string.format("intercepción %.2fs · %.1f studs", tHit, dist)
			end
		end
		GK.lastTarget = hitTarget
		GK.confidence = math.clamp(1 - tHit / 1.5, 0, 1)
		return
	end

	if diving or manual then
		S.gkMove = nil
	else
		gkSetMove(root, cover, 0.45)
	end
	GK.lastTarget = cover
	GK.confidence = 0
	if note then
		GK.info = "sin peligro · " .. note
	elseif GK.info:sub(1, 16) ~= "error de predic" then
		GK.info = "cubriendo ángulo · estirada no verificada"
	end
end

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
	local t = { dt = dt, next = 0, fn = fn, name = name or "tarea programada", lastError = nil }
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
				warn("[Illegal Soccer Hub] Error en " .. t.name .. ": " .. t.lastError)
			end
		end
	end
end
conn(RunService.Heartbeat:Connect(heartbeat))

local gkTask
gkTask = every(0.05, function()
	if not cfg.autoGK then return end
	gkTick()
	if cfg.adapt then
		local bp = Renderer.GetPosition()
		local root = myRoot()
		gkTask.dt = (bp and root and (bp - root.Position).Magnitude < 35) and 0.03 or 0.06
	else
		gkTask.dt = 0.04
	end
end, "Auto GK")
every(0.05, function() if cfg.autoDribble then tryDribble(nil) end end, "Auto Dribble")
every(1, function() if cfg.reach then reachTick() end end, "Reach")

conn(RS.Remotes.Characters.MovementCorrection.OnClientEvent:Connect(function()
	S.corrections += 1
	logLine(string.format("corrección del servidor (reach %s, gk %s)", tostring(cfg.reach), tostring(cfg.autoGK)))
end))

-- ==========================================================
-- INTERFAZ
-- ==========================================================
local __uiDownloadOk, __uiSource = pcall(function()
	return game:HttpGet("https://raw.githubusercontent.com/mechupacristopher-creator/lua/main/lib/eze_ui.lua")
end)
assert(__uiDownloadOk, "No se pudo descargar eze_ui.lua: " .. tostring(__uiSource))
assert(type(__uiSource) == "string" and #__uiSource > 1000, "La biblioteca de interfaz llegó vacía o incompleta")
local __uiCompileOk, __uiChunk, __uiCompileError = pcall(loadstring, __uiSource)
assert(__uiCompileOk, "Falló la llamada a loadstring para eze_ui.lua: " .. tostring(__uiChunk))
assert(type(__uiChunk) == "function", "No se pudo compilar eze_ui.lua: " .. tostring(__uiCompileError or __uiChunk or "sin detalle del ejecutor"))
local __uiRunOk, Library = xpcall(__uiChunk, traceError)
assert(__uiRunOk, "Falló la inicialización de eze_ui.lua: " .. tostring(Library))
assert(type(Library) == "table" and type(Library.window) == "function", "eze_ui.lua no devolvió una biblioteca válida")
if not alive() then pcall(function() Library:Unload() end) return end
S.lib = Library

local function refreshSpeed()
	pcall(MovementC.SetMultiplier, "EzeHubRefresh", { WalkSpeed = 1 })
	pcall(MovementC.ClearMultiplier, "EzeHubRefresh")
end
local function setCfg(key, after)
	return function(v)
		if cfg[key] ~= v then cfg[key] = v saveCfg() end
		if after then after() end
	end
end
local function toggle(sec, name, key, after)
	return sec:Toggle({ name = name, default = cfg[key], Callback = setCfg(key, after) })
end
local function liveLabel(sec, getText)
	local l = sec:Label({ name = getText() })
	task.spawn(function()
		while alive() do
			pcall(l.set, getText())
			task.wait(0.4)
		end
	end)
end

local CORNER = { ["Away From Keeper"] = "Lejos del portero", ["Far Corner"] = "Esquina lejana", ["Near Corner"] = "Esquina cercana" }
local HEIGHT = { ["Top"] = "Arriba", ["Low"] = "Abajo" }
local STYLE = { ["Into Corner"] = "Hacia la esquina", ["Around Post"] = "Alrededor del poste" }
local MODE = { ["Auto"] = "Automática (esquina)", ["Left"] = "Izquierda", ["Right"] = "Derecha", ["Random"] = "Aleatoria" }
local function rev(map) local r = {} for k, v in pairs(map) do r[v] = k end return r end
local CORNER_R, HEIGHT_R, STYLE_R, MODE_R = rev(CORNER), rev(HEIGHT), rev(STYLE), rev(MODE)

-- Migra valores traducidos guardados por versiones anteriores.
cfg.corner = CORNER_R[cfg.corner] or (CORNER[cfg.corner] and cfg.corner) or DEFAULTS.corner
cfg.height = HEIGHT_R[cfg.height] or (HEIGHT[cfg.height] and cfg.height) or DEFAULTS.height
cfg.curveStyle = STYLE_R[cfg.curveStyle] or (STYLE[cfg.curveStyle] and cfg.curveStyle) or DEFAULTS.curveStyle
cfg.curveMode = MODE_R[cfg.curveMode] or (MODE[cfg.curveMode] and cfg.curveMode) or DEFAULTS.curveMode

local function dropFor(map)
	local list = {}
	for _, v in pairs(map) do table.insert(list, v) end
	table.sort(list)
	return list
end
local function mapDrop(sec, name, items, current, key, reverseMap)
	sec:Dropdown({
		name = name,
		items = items,
		default = current,
		Callback = function(v)
			cfg[key] = reverseMap and reverseMap[v] or v
			saveCfg()
		end,
	})
end

local win = Library:window({ name = "Eze Hub" })
assert(type(win) == "table" and type(win.Tab) == "function", "La biblioteca no pudo crear la ventana")

local asist = win:Tab({ name = "Asistencia", icon = "lucide:crosshair" })
local sa = asist:Section({ name = "Puntería", side = "left" })
toggle(sa, "Aim silencioso", "silentAim")
mapDrop(sa, "Esquina", dropFor(CORNER), CORNER[cfg.corner], "corner", CORNER_R)
mapDrop(sa, "Altura", dropFor(HEIGHT), HEIGHT[cfg.height], "height", HEIGHT_R)
sa:Slider({ name = "Margen interior de la esquina", min = 1, max = 8, default = cfg.inset, decimals = 1, Callback = setCfg("inset") })
sa:Label({ name = "Los tiros van a una esquina de la portería que miras, apuntes donde apuntes." })
toggle(sa, "Aimbot de portería (cámara)", "aimbot")
sa:Label({ name = "Mientras cargas el tiro, la cámara se fija en la esquina elegida." })

local bl = asist:Section({ name = "Balón y defensa", side = "right" })
toggle(bl, "Auto regate", "autoDribble")
bl:Slider({ name = "Rango de detección de barrida", min = 5, max = 25, default = cfg.dribbleRange, decimals = 1, Callback = setCfg("dribbleRange") })
bl:Label({ name = "Regatea en el instante en que un rival se barre hacia ti mientras tienes el balón." })
toggle(bl, "Alcance extendido del balón", "reach", setGuard)
bl:Slider({ name = "Distancia de alcance", min = 3, max = 5, default = cfg.reachDist, decimals = 1, Callback = setCfg("reachDist") })
bl:Label({ name = "Te adelanta hasta 2 studs hacia balones sueltos, una vez por segundo. Puede causar tirones." })
toggle(bl, "Asistencia de volea (flick)", "flickAssist")
bl:Slider({ name = "Alcance del flick", min = 3, max = 16, default = cfg.flickReach, decimals = 1, Callback = setCfg("flickReach") })
bl:Label({ name = "Tras un flick te lleva bajo el balón justo antes de que baje, solo si ambos estáis en el aire." })
toggle(bl, "Asistencia de barrida", "tackleAssist")
bl:Slider({ name = "Rango de barrida", min = 8, max = 23, default = cfg.tackleRange, decimals = 1, Callback = setCfg("tackleRange") })
bl:Label({ name = "Dirige tu barrida hacia donde estará el que lleva el balón." })
liveLabel(bl, function() return "Regates " .. S.dribbles .. " | Alcances " .. S.reaches .. " | Barridas " .. S.tackles .. " | Flicks " .. S.flicks end)

local mv = asist:Section({ name = "Movimiento", side = "left" })
toggle(mv, "Stamina infinita", "infStamina", applyStamina)
toggle(mv, "Velocidad (jugador de campo)", "speedOn", refreshSpeed)
mv:Slider({ name = "Multiplicador en campo", min = 1, max = 3, default = cfg.speed, decimals = 2, Callback = setCfg("speed", refreshSpeed) })
toggle(mv, "Velocidad (portero)", "gkSpeedOn", refreshSpeed)
mv:Slider({ name = "Multiplicador de portero", min = 1, max = 3, default = cfg.gkSpeed, decimals = 2, Callback = setCfg("gkSpeed", refreshSpeed) })
mv:Label({ name = "Probado por el autor: 1.5x sin tirones, 2x con uno cada 40s aprox." })

local cv = win:Tab({ name = "Curvas", icon = "lucide:wind" })
local cvs = cv:Section({ name = "Curva del balón", side = "left" })
toggle(cvs, "Curva hacia las esquinas", "curve")
cvs:Slider({ name = "Intensidad", min = 0.1, max = 1, default = cfg.curveAmount, decimals = 2, Callback = setCfg("curveAmount") })
mapDrop(cvs, "Estilo", dropFor(STYLE), STYLE[cfg.curveStyle], "curveStyle", STYLE_R)
mapDrop(cvs, "Dirección", dropFor(MODE), MODE[cfg.curveMode], "curveMode", MODE_R)
cvs:Label({ name = "Funciona sola: no necesita Aim silencioso ni Aimbot." })
liveLabel(cvs, function() return "Último tiro: " .. S.lastShot end)
liveLabel(cvs, function() return "Tiros con asistencia: " .. S.aimed end)

local gkTab = win:Tab({ name = "Portero", icon = "lucide:shield" })
local gks = gkTab:Section({ name = "Auto portero", side = "left" })
toggle(gks, "Auto portero (detener tiros)", "autoGK", function() if not cfg.autoGK then S.gkMove = nil end end)
gks:Slider({ name = "Distancia de estirada", min = 3, max = 24, default = cfg.gkDive, decimals = 1, Callback = setCfg("gkDive") })
gks:Slider({ name = "Anticipación (ping)", min = 0, max = 0.4, default = cfg.gkLead, decimals = 2, Callback = setCfg("gkLead") })
gks:Slider({ name = "Rango de detección", min = 30, max = 120, default = cfg.gkRange, decimals = 0, Callback = setCfg("gkRange") })
toggle(gks, "Mantener posición en la línea", "gkHold")
gks:Label({ name = "Inspección segura del módulo GKRole y del control Dive; no activa habilidades. Revisa la consola [EzeGK-DIAG] para completar la conexión de estirada." })
local gki = gkTab:Section({ name = "Estado", side = "right" })
liveLabel(gki, function() return "Portero: " .. (isGoalkeeper() and "sí" or "no") end)
liveLabel(gki, function() return "Balón: " .. GK.info end)
liveLabel(gki, function() return "Paradas: " .. S.saves end)

local pf = win:Tab({ name = "Rendimiento", icon = "lucide:gauge" })
local als = pf:Section({ name = "Anti-lag visual", side = "left" })
toggle(als, "Anti-lag visual", "antiLag", function() alToggle(cfg.antiLag) end)
toggle(als, "Reducir partículas y efectos", "alEffects", function() if cfg.antiLag then alToggle(false) alToggle(true) end end)
toggle(als, "Reducir luces, sombras y niebla", "alLight", function() if cfg.antiLag then alToggle(false) alToggle(true) end end)
toggle(als, "Ocultar público", "alCrowd", function() if cfg.antiLag then alToggle(false) alToggle(true) end end)
als:Label({ name = "No toca balón, jugadores ni geometría de juego. Todo se restaura al desactivar." })
local ins = pf:Section({ name = "Anti-lag interno", side = "right" })
toggle(ins, "Frecuencia adaptativa", "adapt")
toggle(ins, "Registro de depuración", "debug")
liveLabel(ins, function() return string.format("FPS medidos: %d", math.floor(S.fps + 0.5)) end)
liveLabel(ins, function() return string.format("Tareas: %d | Correcciones: %d", #tasks, S.corrections) end)

local cf = win:Tab({ name = "Configuración", icon = "lucide:settings" })
local cfs = cf:Section({ name = "Script", side = "left" })
cfs:Label({ name = "v" .. VERSION .. " - Control derecho abre y cierra la interfaz" })
cfs:Button({ name = "Guardar configuración", Callback = function() saveCfg() Library:create_notification({ name = "Configuración guardada", duration = 3 }) end })
cfs:Button({ name = "Restablecer valores", Callback = function()
	for k, v in pairs(DEFAULTS) do cfg[k] = v end
	saveCfg()
	refreshSpeed()
	applyStamina()
	setGuard()
	alToggle(false)
	if cfg.antiLag then alToggle(true) end
	Library:create_notification({ name = "Valores restablecidos, reabre la interfaz", duration = 4 })
end })
cfs:Button({ name = "Descargar script", Callback = function() S.Unload() end })

function S.Unload()
	if G.EzeIS == S then G.EzeIS = nil end
	S.gkMove, S.gkSnap, S.flickSnap = nil, false, false
	alToggle(false)
	for _, c in ipairs(S.conns) do pcall(function() c:Disconnect() end) end
	for i = #S.restore, 1, -1 do pcall(S.restore[i]) end
	pcall(function() Library:Unload() end)
end

applyStamina()
setGuard()
Library:create_notification({ name = "Eze Hub cargado - Control derecho para la interfaz", duration = 4 })
end

__EzeBoot()
