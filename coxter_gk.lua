-- Coxter Hub · IA de portero
-- Módulo de decisión puro: recibe el mundo a través de "deps" y no toca servicios del juego.

-- ==========================================================
-- CONFIGURACIÓN INTERNA (los ajustes del usuario llegan en deps.cfg)
-- ==========================================================
local TUNE = {
	standReach = 2.4,       -- alcance lateral sin estirarse (studs)
	standHeight = 6.5,      -- altura sobre la base de la portería cubierta de pie
	jumpHeight = 10,        -- altura máxima que se intenta alcanzar saltando
	minDepth = 1.8,         -- distancia mínima a la línea de gol
	boxDepth = 30,          -- profundidad del área propia
	boxExtraWidth = 14,     -- ancho del área a cada lado de los postes
	diveBase = 0.16,        -- antelación mínima de la estirada (s)
	diveSpan = 0.26,        -- antelación extra para la estirada más larga (s)
	diveCooldown = 0.9,
	diveHold = 0.5,         -- tiempo que se mantiene la dirección tras estirarse
	recover = 0.3,
	jumpCooldown = 0.8,
	lostGrace = 0.35,       -- se conserva la última amenaza si el balón desaparece
	threatGrace = 0.15,
	teleport = 45,          -- salto de posición que indica reinicio de jugada (studs)
	deflectCos = 0.95,      -- cambio de dirección que cuenta como desvío
	deflectSpeed = 12,      -- velocidad mínima para detectar desvíos
	historyTime = 0.25,
	assistTTL = 0.25,       -- la orden de movimiento caduca si la IA deja de actualizarse
	manualDeadzone = 0.15,
	moveStart = 1.1,        -- histéresis de posicionamiento (studs)
	moveStop = 0.45,
	slowFull = 3,           -- distancia a partir de la cual se corre a velocidad plena
	claimSpeed = 14,        -- balón lo bastante lento como para ir a recogerlo
	rebound = 0.6,          -- ventana tras un desvío en la que un tiro es rebote
}
local STEPS = { 0.065, 0.045, 0.03 } -- precisión baja, media y alta

local function flat(v) return Vector3.new(v.X, 0, v.Z) end
local function unit(v)
	local m = v.Magnitude
	if m < 1e-4 then return nil end
	return v / m
end
local function clamp(v, a, b)
	if b < a then return (a + b) / 2 end
	return math.min(math.max(v, a), b)
end

return function(deps)
	local cfg = deps.cfg
	local ai = { tune = TUNE }
	local mem

	local function fresh()
		return {
			history = {}, trajectory = 1, dived = nil, lastDive = -10, lastJump = -10,
			diveUntil = 0, recoverUntil = 0, diveDir = nil, manualUntil = 0,
			move = nil, moveUntil = 0, moving = false, seenAt = -10, lastDeflect = -10,
			owner = nil, owned = false, threat = nil, threatAt = -10, candidate = nil,
		}
	end

	function ai.reset()
		mem = fresh()
		ai.state, ai.kind, ai.time, ai.distance, ai.target, ai.interval = "idle", "none", nil, nil, nil, 0.1
	end
	ai.reset()

	local function setMove(now, vector)
		mem.move = vector
		mem.moveUntil = now + TUNE.assistTTL
	end
	local function stop() mem.move, mem.moving = nil, false end

	-- Dirección y magnitud hacia un punto; con histéresis para no temblar.
	local function steer(now, from, to, urgent)
		local offset = flat(to - from)
		local dist = offset.Magnitude
		if urgent then
			if dist <= 0.35 then stop() return end
			mem.moving = true
			setMove(now, offset / dist)
			return
		end
		if mem.moving then
			if dist <= TUNE.moveStop then stop() return end
		elseif dist <= TUNE.moveStart then
			stop()
			return
		end
		mem.moving = true
		local wanted = offset / dist
		local previous = mem.move and unit(mem.move)
		if previous and previous:Dot(wanted) > 0 then
			wanted = unit(previous:Lerp(wanted, 0.55)) or wanted
		end
		setMove(now, wanted * clamp(dist / TUNE.slowFull, 0.35, 1))
	end

	-- Coordenadas respecto a la portería: profundidad, lateral y altura.
	local function localize(gf, p)
		local rel = p - gf.mouth
		return rel:Dot(gf.n), rel:Dot(gf.wAxis), p.Y - gf.bottom
	end
	local function world(gf, depth, lateral, y)
		local p = gf.mouth + gf.n * depth + gf.wAxis * lateral
		return Vector3.new(p.X, y, p.Z)
	end
	local function inBox(gf, p)
		local depth, lateral = localize(gf, p)
		return depth >= -1 and depth <= TUNE.boxDepth and math.abs(lateral) <= gf.wHalf + TUNE.boxExtraWidth
	end

	-- Posición base: bisectriz del ángulo balón-postes, adelantada según la distancia.
	local function guardPoint(gf, ball, keeperY, carrier)
		local depth, lateral = localize(gf, ball)
		depth = math.max(depth, 0.5)
		local left = math.sqrt((lateral + gf.wHalf) ^ 2 + depth ^ 2)
		local right = math.sqrt((lateral - gf.wHalf) ^ 2 + depth ^ 2)
		local onLine = -gf.wHalf + 2 * gf.wHalf * left / math.max(left + right, 1e-3)
		if carrier and carrier.look then
			local look = unit(flat(carrier.look))
			local toward = look and -look:Dot(gf.n) or 0
			if look and toward > 0.25 then
				local aimed = clamp(lateral + look:Dot(gf.wAxis) * depth / toward, -gf.wHalf, gf.wHalf)
				onLine = onLine * 0.7 + aimed * 0.3
			end
		end
		local distance = math.sqrt(depth ^ 2 + lateral ^ 2)
		local maxDepth = cfg.gkDepth
		local out
		if distance > 90 then
			out = maxDepth * 0.75
		elseif distance > 22 then
			out = maxDepth
		else
			out = TUNE.minDepth + (maxDepth - TUNE.minDepth) * clamp((distance - 6) / 16, 0, 1)
		end
		-- Con ángulo muy cerrado se protege el poste desde la línea.
		local openness = depth / math.max(distance, 1e-3)
		if openness < 0.45 then out = TUNE.minDepth + (out - TUNE.minDepth) * openness / 0.45 end
		out = math.min(out, math.max(depth - 1, TUNE.minDepth))
		local share = clamp(out / depth, 0, 1)
		local at = onLine + (lateral - onLine) * share
		return world(gf, out, clamp(at, -(gf.wHalf - 0.8), gf.wHalf - 0.8), keeperY)
	end

	-- Muestrea la trayectoria futura con las físicas del juego (incluye rebotes).
	local function sample(now, ball, velocity)
		local state = deps.getState()
		local serverNow = deps.serverNow()
		local step = STEPS[math.floor(clamp(cfg.gkPrecision, 1, 3) + 0.5)]
		local points = { { t = 0, p = ball } }
		local physics = type(state) == "table"
		local count = math.ceil(cfg.gkHorizon / step)
		for i = 1, count do
			local t = i * step
			local p
			if physics then
				p = deps.predict(state, serverNow + t)
				if typeof(p) ~= "Vector3" then
					if i == 1 then physics = false else break end
				end
			end
			if not physics then
				if not velocity then break end
				p = ball + velocity * t
				if p.Y < ball.Y then p = Vector3.new(p.X, ball.Y, p.Z) end
			end
			table.insert(points, { t = t, p = p })
		end
		return points
	end

	-- Velocidad observada (varias lecturas) y detección de desvíos o reinicios.
	local function observe(now, ball)
		local h = mem.history
		local last = h[#h]
		if last and (ball - last.p).Magnitude > TUNE.teleport and now - last.t < 0.5 then
			table.clear(h)
			mem.trajectory += 1
			mem.threat, mem.candidate = nil, nil
			last = nil
		end
		if last and now - last.t > 0.5 then table.clear(h) last = nil end
		if last and now - last.t < 1e-3 then return mem.velocity end
		local instant = last and (ball - last.p) / (now - last.t)
		if instant and mem.velocity then
			local a, b = flat(mem.velocity), flat(instant)
			if a.Magnitude > TUNE.deflectSpeed and b.Magnitude > TUNE.deflectSpeed * 0.5 and a.Unit:Dot(b.Unit) < TUNE.deflectCos then
				table.clear(h)
				table.insert(h, last)
				mem.trajectory += 1
				mem.lastDeflect = now
				mem.candidate, mem.velocity = nil, nil
			end
		end
		table.insert(h, { t = now, p = ball })
		while #h > 2 and now - h[1].t > TUNE.historyTime do table.remove(h, 1) end
		local first = h[1]
		if now - first.t > 1e-3 then
			local average = (ball - first.p) / (now - first.t)
			mem.velocity = instant and average:Lerp(instant, 0.5) or average
		else
			mem.velocity = nil
		end
		return mem.velocity
	end

	-- Clasifica la jugada: shot, rebound, cross, pass, loose o harmless.
	local function analyse(now, gf, points, velocity)
		local ball = points[1].p
		local radius = deps.ballRadius or 1
		local margin = radius + cfg.gkMargin
		local speed = velocity and flat(velocity).Magnitude or 0
		local result = { kind = "harmless", points = points, speed = speed }
		local previous = points[1]
		for i = 2, #points do
			local current = points[i]
			local before = (previous.p - gf.mouth):Dot(gf.n)
			local after = (current.p - gf.mouth):Dot(gf.n)
			if before > 0 and after <= 0 then
				local a = before / math.max(before - after, 1e-4)
				local hit = previous.p:Lerp(current.p, a)
				local _, lateral, height = localize(gf, hit)
				if math.abs(lateral) <= gf.wHalf + margin and height <= gf.top - gf.bottom + margin then
					result.kind = (now - mem.lastDeflect < TUNE.rebound) and "rebound" or "shot"
					result.hit, result.time, result.lateral, result.height = hit, previous.t + (current.t - previous.t) * a, lateral, height
					result.lastIndex = i
				end
				break
			end
			previous = current
		end
		local minSpeed = 22 - 16 * clamp(cfg.gkSensitivity, 0, 1)
		if result.hit then
			-- Un balón que apenas se mueve no es un disparo: se recoge o se vigila.
			if speed < minSpeed * 0.5 and result.time > 0.8 then result.kind = "loose" end
			return result
		end
		if speed < TUNE.claimSpeed then
			if inBox(gf, ball) then result.kind = "loose" end
			return result
		end
		local _, startLateral = localize(gf, ball)
		for i = 2, #points do
			if inBox(gf, points[i].p) then
				local _, lateral = localize(gf, points[i].p)
				local sideways = math.abs(velocity and velocity:Dot(gf.wAxis) or 0)
				local forward = velocity and -velocity:Dot(gf.n) or 0
				if sideways > math.max(forward, 8) and math.abs(lateral - startLateral) > 2 then
					result.kind, result.entry = "cross", i
				else
					result.kind = "pass"
				end
				return result
			end
		end
		if velocity and -velocity:Dot(gf.n) > 6 then result.kind = "pass" end
		return result
	end

	-- Primer punto de la trayectoria que el portero puede alcanzar a tiempo.
	local function reachable(gf, points, first, last, keeper, extra)
		for i = first, last do
			local s = points[i]
			local depth, _, height = localize(gf, s.p)
			if inBox(gf, s.p) and depth >= 0.3 and depth <= cfg.gkDepth + 9 and height <= TUNE.jumpHeight then
				local gap = flat(s.p - keeper.pos).Magnitude
				if gap <= TUNE.standReach + extra + keeper.speed * math.max(s.t - cfg.gkReaction, 0) then
					return s
				end
			end
		end
		return nil
	end

	local function dive(now, direction, target)
		mem.dived, mem.lastDive = mem.trajectory, now
		mem.diveUntil = now + TUNE.diveHold
		mem.recoverUntil = mem.diveUntil + TUNE.recover
		mem.diveDir, mem.diveTarget = direction, target
		setMove(now, direction)
		deps.dive()
		ai.dives = (ai.dives or 0) + 1
	end

	local function defendShot(now, gf, play, keeper)
		local points, last = play.points, play.lastIndex
		local keeperDepth, keeperLateral = localize(gf, keeper.pos)
		-- Plano de atajada: donde el balón cruza la profundidad actual del portero.
		local plane = math.max(keeperDepth, 0.6)
		local meet, previous = nil, points[1]
		for i = 2, last do
			local a, b = (previous.p - gf.mouth):Dot(gf.n), (points[i].p - gf.mouth):Dot(gf.n)
			if a >= plane and b < plane then
				local k = (a - plane) / math.max(a - b, 1e-4)
				meet = { p = previous.p:Lerp(points[i].p, k), t = previous.t + (points[i].t - previous.t) * k }
				break
			end
			previous = points[i]
		end
		meet = meet or { p = play.hit, t = play.time }
		local _, meetLateral, meetHeight = localize(gf, meet.p)
		local gap = math.abs(meetLateral - keeperLateral)
		-- Se corta en la profundidad de guardia, sin salir de entre los postes
		-- ni adelantarse hacia el tirador.
		local goDepth, goLateral = localize(gf, meet.p)
		local goTo = world(gf, clamp(goDepth, 0.6, cfg.gkDepth), clamp(goLateral, -gf.wHalf, gf.wHalf), keeper.pos.Y)
		ai.target, ai.time, ai.state = goTo, meet.t, "intercept"

		local runTime = math.max(meet.t - cfg.gkReaction, 0)
		local canRun = keeper.speed * runTime + TUNE.standReach * 0.6 >= gap
		local lead = TUNE.diveBase + TUNE.diveSpan * clamp(gap / math.max(cfg.gkDive, 1), 0, 1) + cfg.gkLead
		if gap > TUNE.standReach and not canRun and gap <= cfg.gkDive + TUNE.standReach
			and meet.t <= lead and meet.t > 0.02 and meetHeight <= TUNE.jumpHeight
			and cfg.gkUseDive and mem.dived ~= mem.trajectory and now - mem.lastDive > TUNE.diveCooldown then
			local direction = unit(flat(meet.p - keeper.pos)) or gf.wAxis
			ai.state = "dive"
			dive(now, direction, meet.p)
			return
		end
		if cfg.gkJump and meetHeight > TUNE.standHeight and meetHeight <= TUNE.jumpHeight
			and gap <= TUNE.standReach + 1 and meet.t <= 0.3 + cfg.gkLead and now - mem.lastJump > TUNE.jumpCooldown then
			mem.lastJump = now
			deps.jump()
		end
		steer(now, keeper.pos, goTo, true)
	end

	local function idleState(now, state)
		ai.state, ai.kind, ai.time, ai.target = state, "none", nil, nil
		stop()
	end

	function ai.step()
		local now = deps.now()
		if not cfg.autoGK then
			if ai.state ~= "idle" then ai.reset() end
			ai.interval = 0.25
			return
		end
		ai.interval = 0.1
		local keeper = deps.keeper()
		if not keeper or not keeper.isKeeper then
			ai.reset()
			ai.state = "notkeeper"
			return
		end
		if keeper.blocked then
			mem.diveUntil = 0
			idleState(now, "blocked")
			return
		end
		local ball = not deps.isHidden() and deps.getBall() or nil
		local owner = deps.getOwner()
		if typeof(ball) ~= "Vector3" then
			-- Pérdida breve: se mantiene la última orden; después se vuelve al centro.
			if now - mem.seenAt <= TUNE.lostGrace then
				if mem.move then setMove(now, mem.move) end
				ai.state = "lost"
				return
			end
			local gf = deps.goal(nil)
			table.clear(mem.history)
			mem.threat, mem.candidate, mem.velocity = nil, nil, nil
			if not gf then idleState(now, "nogoal") return end
			ai.state, ai.kind, ai.time = "return", "none", nil
			steer(now, keeper.pos, world(gf, cfg.gkDepth * 0.75, 0, keeper.pos.Y), false)
			return
		end
		local gf = deps.goal(ball)
		if not gf then idleState(now, "nogoal") return end
		mem.seenAt = now
		if owner ~= mem.owner then
			mem.trajectory += 1
			mem.owner = owner
			mem.candidate = nil
			table.clear(mem.history)
			mem.velocity = nil
		end
		local velocity = observe(now, ball)
		local distance = flat(ball - gf.mouth).Magnitude
		ai.distance = distance

		if owner == deps.localUserId then
			if not mem.owned and (distance < TUNE.boxDepth or now - mem.threatAt < 1) then
				if deps.onSave then deps.onSave() end
			end
			mem.owned, mem.threat, mem.diveUntil = true, nil, 0
			idleState(now, "possession")
			return
		end
		mem.owned = false

		if now < mem.manualUntil then
			idleState(now, "manual")
			return
		end
		if now < mem.diveUntil then
			ai.state, ai.interval = "dive", 0.03
			-- Se deja de empujar al llegar al punto de impacto para no pasarse.
			if mem.diveTarget and flat(mem.diveTarget - keeper.pos):Dot(mem.diveDir) > 0.3 then
				setMove(now, mem.diveDir)
			else
				stop()
			end
			return
		end

		local carrier = owner and deps.carrier(owner) or nil
		local play
		if not owner and distance <= cfg.gkRange then
			if not velocity then
				local state = deps.getState()
				velocity = type(state) == "table" and typeof(state.Velocity) == "Vector3" and state.Velocity or nil
			end
			play = analyse(now, gf, sample(now, ball, velocity), velocity)
		end

		-- Confirmación: un tiro no urgente debe repetirse en dos lecturas coherentes.
		if play and (play.kind == "shot" or play.kind == "rebound") then
			local previous = mem.candidate
			-- Con las físicas del juego el cruce previsto es estable: si salta, hubo desvío.
			if previous and previous.trajectory == mem.trajectory and (previous.hit - play.hit).Magnitude >= 4
				and type(deps.getState()) == "table" then
				mem.trajectory += 1
				mem.lastDeflect = now
				play.kind = "rebound"
			end
			local same = previous and previous.trajectory == mem.trajectory and (previous.hit - play.hit).Magnitude < 4
			local since = same and previous.since or now
			mem.candidate = { hit = play.hit, since = since, trajectory = mem.trajectory }
			local urgent = play.time <= 0.45 + cfg.gkLead
			if not urgent and not (same and now - since >= cfg.gkReaction) then
				play.pending = true
			else
				mem.threat, mem.threatAt = play, now
			end
		else
			mem.candidate = nil
		end

		if play and (play.kind == "shot" or play.kind == "rebound") and not play.pending then
			ai.kind, ai.interval = play.kind, 0.02
			defendShot(now, gf, play, keeper)
			return
		end

		if play and play.kind == "cross" then
			local cut = reachable(gf, play.points, math.max(play.entry, 2), #play.points, keeper, 0)
			if cut and cut.t <= 1.4 then
				local depth, lateral, height = localize(gf, cut.p)
				if depth <= cfg.gkDepth + 6 and math.abs(lateral) <= gf.wHalf + 3 then
					ai.kind, ai.state, ai.time, ai.target, ai.interval = "cross", "cross", cut.t, cut.p, 0.02
					if cfg.gkJump and height > TUNE.standHeight and cut.t <= 0.3 + cfg.gkLead
						and flat(cut.p - keeper.pos).Magnitude <= TUNE.standReach + 1 and now - mem.lastJump > TUNE.jumpCooldown then
						mem.lastJump = now
						deps.jump()
					end
					steer(now, keeper.pos, cut.p, true)
					return
				end
			end
		end

		if play and play.kind == "loose" and cfg.gkClaim and inBox(gf, ball) then
			local depth, lateral = localize(gf, ball)
			local mine = flat(ball - keeper.pos).Magnitude
			local rival = deps.nearestEnemy(ball)
			if depth <= TUNE.boxDepth * 0.7 and math.abs(lateral) <= gf.wHalf + 6 and (not rival or mine + 1.5 < rival) then
				ai.kind, ai.state, ai.time, ai.target, ai.interval = "loose", "claim", nil, ball, 0.03
				steer(now, keeper.pos, Vector3.new(ball.X, keeper.pos.Y, ball.Z), true)
				return
			end
		end

		-- Un tiro recién perdido de vista se mantiene un instante para no dudar.
		if mem.threat and now - mem.threatAt <= TUNE.threatGrace and mem.threat.points and ai.target then
			ai.state = "intercept"
			steer(now, keeper.pos, ai.target, true)
			return
		end
		mem.threat = nil

		-- Posicionamiento: recuperación, ataque rival o juego lejano.
		local enemyBall = carrier and carrier.enemy
		ai.kind = enemyBall and "carried" or (play and play.kind or "none")
		ai.time = nil
		if not cfg.gkHold and distance > cfg.gkRange then idleState(now, "watch") return end
		local reference = ball
		if carrier and not carrier.enemy then
			reference = world(gf, math.max((ball - gf.mouth):Dot(gf.n), 40), (ball - gf.mouth):Dot(gf.wAxis) * 0.5, ball.Y)
		end
		local target = guardPoint(gf, reference, keeper.pos.Y, enemyBall and carrier or nil)
		ai.target = target
		local keeperDepth = (keeper.pos - gf.mouth):Dot(gf.n)
		if now < mem.recoverUntil then
			ai.state = "recover"
		elseif keeperDepth > cfg.gkDepth + 6 then
			ai.state = "return"
		elseif enemyBall and distance <= cfg.gkRange then
			ai.state = "alert"
		elseif ai.kind == "pass" then
			ai.state = "watch"
		else
			ai.state = "position"
		end
		ai.interval = distance <= cfg.gkRange and 0.03 or 0.1
		steer(now, keeper.pos, target, false)
	end

	-- Combina la orden de la IA con la del jugador. El control manual siempre gana.
	function ai.command(manual)
		if not cfg.autoGK then return manual end
		if manual ~= nil and typeof(manual) ~= "Vector3" then return manual end
		local now = deps.now()
		if manual and manual.Magnitude > TUNE.manualDeadzone then
			mem.manualUntil = now + cfg.gkManualPause
			mem.diveUntil = 0
			stop()
			return manual
		end
		if mem.move and now <= mem.moveUntil then return mem.move end
		return manual
	end

	-- Intervalo de actualización deseado, limitado por la frecuencia configurada.
	function ai.nextInterval()
		local base = 1 / clamp(cfg.gkRate, 10, 60)
		if not cfg.autoGK then return 0.25 end
		if not cfg.adapt then return base end
		return math.max(base, ai.interval or base)
	end

	return ai
end
