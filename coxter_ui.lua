-- Coxter Hub · biblioteca de interfaz y sistema bilingüe
-- ==========================================================
-- CONFIGURACIÓN
-- ==========================================================
local DEFAULT_LANGUAGE = "es"
local SETTINGS_FILE = "coxter_ui.json"
local DEFAULT_TOGGLE_KEY = "RightControl"
local DISCORD_INVITE = "" -- vacío = sin ventana de invitación
local DISCORD_INTERVAL = 900
local OPEN_DRAG_THRESHOLD = 30 -- píxeles reales (no dp): un toque en móvil se desliza 10-25 px sin querer
local TAP_FALLBACK_DELAY = 0.12 -- segundos de espera a Activated antes de abrir por el toque directo
-- Nombres de la versión anterior: solo se usan para cerrarla y migrar sus ajustes.
local LEGACY = { global = "EzeUI", settings = "eze_ui.json" }

local uis = game:GetService("UserInputService")
local tween_service = game:GetService("TweenService")
local http_service = game:GetService("HttpService")
local run_service = game:GetService("RunService")
local lighting = game:GetService("Lighting")

local genv = getgenv and getgenv() or _G
-- Una sola instancia: si ya hay una biblioteca cargada (actual o anterior) se cierra antes.
for _, key in ipairs({ "CoxterUI", LEGACY.global }) do
	local previous = genv[key]
	if type(previous) == "table" and type(previous.Unload) == "function" then
		pcall(previous.Unload, previous)
	end
	genv[key] = nil
end

local function get_ui_parent()
	local ok, p = pcall(function() return gethui and gethui() end)
	if ok and p then return p end
	ok, p = pcall(function() return game:GetService("CoreGui") end)
	if ok and p then return p end
	return game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
end
local ui_parent = get_ui_parent()

local library = {
	font = Font.fromEnum(Enum.Font.Gotham),
	semibold = Font.fromEnum(Enum.Font.GothamMedium),
	bold = Font.fromEnum(Enum.Font.GothamBold),
	discord = DISCORD_INVITE,
	language = DEFAULT_LANGUAGE,
}
library.__index = library
genv.CoxterUI = library

local connections = {}
local function track(c)
	if c then table.insert(connections, c) end
	return c
end

-- ==========================================================
-- TRADUCCIONES: única fuente de texto. Cada clave = { español, english }
-- ==========================================================
local STRINGS = {
	["ui.initializing"] = { "INICIANDO", "INITIALIZING" },
	["ui.notification"] = { "Notificación", "Notification" },
	["ui.search_features"] = { "Buscar funciones…", "Search features…" },
	["ui.search"] = { "Buscar…", "Search…" },
	["ui.hint_hide"] = { "⌨  %s para ocultar", "⌨  %s to hide" },
	["ui.hidden_touch"] = { "Menú oculto. Toca el botón CH para abrirlo.", "Menu hidden. Tap the CH button to open it again." },
	["ui.hidden_key"] = { "Menú oculto. Pulsa %s para abrirlo.", "Menu hidden. Press %s to open it again." },
	["ui.premium"] = { "🔒  Premium", "🔒  Premium" },
	["ui.tab"] = { "Pestaña", "Tab" },
	["ui.label"] = { "Etiqueta", "Label" },
	["ui.button"] = { "Botón", "Button" },
	["ui.toggle"] = { "Interruptor", "Toggle" },
	["ui.slider"] = { "Deslizador", "Slider" },
	["ui.textbox"] = { "Campo de texto", "Textbox" },
	["ui.dropdown"] = { "Lista", "Dropdown" },
	["ui.colorpicker"] = { "Selector de color", "Color picker" },
	["ui.keybind"] = { "Tecla", "Keybind" },
	["ui.status"] = { "Estado", "Status" },
	["ui.list"] = { "Lista", "List" },
	["ui.section"] = { "Sección", "Section" },
	["ui.viewport"] = { "Vista 3D", "Viewport" },
	["ui.no_objects"] = { "Sin objetos", "No objects" },
	["ui.none"] = { "Ninguno", "None" },
	["ui.press_key"] = { "pulsa una tecla…", "press a key…" },
	["ui.settings_tab"] = { "Interfaz", "UI Settings" },
	["ui.look"] = { "Apariencia", "Look" },
	["ui.accent"] = { "Color de acento", "Accent" },
	["ui.custom_accent"] = { "Acento personalizado", "Custom accent" },
	["ui.opacity"] = { "Opacidad del cristal", "Glass opacity" },
	["ui.blur"] = { "Desenfocar el juego tras el menú", "Blur game behind menu" },
	["ui.controls"] = { "Controles", "Controls" },
	["ui.toggle_menu"] = { "Abrir o cerrar menú", "Toggle menu" },
	["ui.scale"] = { "Escala de interfaz %", "UI scale %" },
	["ui.open_button"] = { "Mostrar botón CH", "Show CH button" },
	["ui.mobile"] = { "Botones móviles", "Mobile buttons" },
	["ui.mobile_help"] = { "Elige funciones para crear un botón flotante de cada una. Arrástralos donde quieras.", "Pick toggles to get a floating button for each. Drag them anywhere." },
	["ui.floating"] = { "Botones flotantes", "Floating toggles" },
	["ui.misc"] = { "Varios", "Misc" },
	["ui.reset"] = { "Restablecer interfaz", "Reset UI settings" },
	["ui.reset_done"] = { "Interfaz restablecida. Vuelve a cargar el hub para refrescar todos los controles.", "UI settings reset. Reload the hub to refresh every control." },
	["ui.close_menu"] = { "Cerrar menú", "Close menu" },
	["ui.discord_title"] = { "Discord de Coxter Hub", "Coxter Hub Discord" },
	["ui.discord_body"] = { "Novedades y ayuda cuando algo falle.", "Updates and help when something breaks." },
	["ui.copy_invite"] = { "Copiar invitación", "Copy invite" },
	["ui.later"] = { "Más tarde", "Later" },
	["ui.copied"] = { "Copiado ✓", "Copied ✓" },
	["ui.invite_copied"] = { "Invitación de Discord copiada", "Discord invite copied" },
	["ui.copy_failed"] = { "No se pudo copiar", "Copy failed" },
	["preset.Coxter"] = { "Coxter (púrpura y plata)", "Coxter (purple and silver)" },
	["preset.Ocean"] = { "Océano", "Ocean" },
	["preset.Cyan"] = { "Cian", "Cyan" },
	["preset.Indigo"] = { "Índigo", "Indigo" },
	["preset.Violet"] = { "Violeta", "Violet" },
	["preset.Emerald"] = { "Esmeralda", "Emerald" },
	["preset.Rose"] = { "Rosa", "Rose" },
	["preset.Gold"] = { "Oro", "Gold" },
	["lang.es"] = { "Español", "Español" },
	["lang.en"] = { "English", "English" },
	["tab.assist"] = { "Asistencia", "Assist" },
	["tab.curve"] = { "Curvas", "Curve" },
	["tab.gk"] = { "Portero", "Goalkeeper" },
	["tab.performance"] = { "Rendimiento", "Performance" },
	["tab.settings"] = { "Configuración", "Settings" },
	["sec.aim"] = { "Puntería", "Aiming" },
	["sec.ball"] = { "Balón y defensa", "Ball & defense" },
	["sec.movement"] = { "Movimiento", "Movement" },
	["sec.curve"] = { "Curva del balón", "Ball curve" },
	["sec.autogk"] = { "Auto portero", "Auto goalkeeper" },
	["sec.gk_status"] = { "Estado", "Status" },
	["sec.antilag"] = { "Anti-lag visual", "Visual anti-lag" },
	["sec.internal"] = { "Anti-lag interno", "Internal optimization" },
	["sec.script"] = { "Script", "Script" },
	["aim.silent"] = { "Aim silencioso", "Silent aim" },
	["aim.corner"] = { "Esquina", "Corner" },
	["aim.height"] = { "Altura", "Height" },
	["aim.inset"] = { "Margen interior de la esquina", "Corner inset" },
	["aim.help"] = { "Los tiros van a una esquina de la portería que miras, apuntes donde apuntes.", "Shots are directed to a corner of the goal you are facing, regardless of your aim." },
	["aim.aimbot"] = { "Aimbot de portería (cámara)", "Goal aimbot (camera)" },
	["aim.aimbot_help"] = { "Mientras cargas el tiro, la cámara se fija en la esquina elegida.", "While charging a shot, the camera locks onto the selected corner." },
	["corner.Away From Keeper"] = { "Lejos del portero", "Away from keeper" },
	["corner.Far Corner"] = { "Esquina lejana", "Far corner" },
	["corner.Near Corner"] = { "Esquina cercana", "Near corner" },
	["height.Top"] = { "Arriba", "High" },
	["height.Low"] = { "Abajo", "Low" },
	["style.Into Corner"] = { "Hacia la esquina", "Into corner" },
	["style.Around Post"] = { "Alrededor del poste", "Around the post" },
	["mode.Auto"] = { "Automática (esquina)", "Automatic (corner)" },
	["mode.Left"] = { "Izquierda", "Left" },
	["mode.Right"] = { "Derecha", "Right" },
	["mode.Random"] = { "Aleatoria", "Random" },
	["ball.dribble"] = { "Auto regate", "Auto dribble" },
	["ball.dribble_range"] = { "Rango de detección de barrida", "Slide detection range" },
	["ball.dribble_help"] = { "Regatea en el instante en que un rival se barre hacia ti mientras tienes el balón.", "Automatically dribbles when an opponent slides toward you while you have the ball." },
	["ball.reach"] = { "Alcance extendido del balón", "Extended ball reach" },
	["ball.reach_dist"] = { "Distancia de alcance", "Reach distance" },
	["ball.reach_help"] = { "Te adelanta hasta 2 studs hacia balones sueltos, una vez por segundo. Puede causar tirones.", "Moves you up to 2 studs toward loose balls once per second. May cause brief movement corrections." },
	["ball.flick"] = { "Asistencia de volea (flick)", "Volley assist (flick)" },
	["ball.flick_reach"] = { "Alcance del flick", "Flick reach" },
	["ball.flick_help"] = { "Tras un flick te lleva bajo el balón justo antes de que baje, solo si ambos estáis en el aire.", "After a flick, moves you under the ball just before it drops, only while both are airborne." },
	["ball.tackle"] = { "Asistencia de barrida", "Slide tackle assist" },
	["ball.tackle_range"] = { "Rango de barrida", "Slide tackle range" },
	["ball.tackle_help"] = { "Dirige tu barrida hacia donde estará el que lleva el balón.", "Aims your slide tackle toward the ball carrier's predicted position." },
	["ball.counters"] = { "Regates %d / Alcances %d / Barridas %d / Flicks %d", "Dribbles %d / Reaches %d / Tackles %d / Flicks %d" },
	["mv.stamina"] = { "Stamina infinita", "Infinite stamina" },
	["mv.speed"] = { "Velocidad (jugador de campo)", "Outfield speed" },
	["mv.speed_mult"] = { "Multiplicador en campo", "Outfield multiplier" },
	["mv.gk_speed"] = { "Velocidad (portero)", "Goalkeeper speed" },
	["mv.gk_mult"] = { "Multiplicador de portero", "Goalkeeper multiplier" },
	["mv.help"] = { "Probado por el autor: 1.5x sin tirones, 2x con uno cada 40s aprox.", "Author-tested: 1.5x with no stutters; around one correction every 40 seconds at 2x." },
	["curve.enable"] = { "Curva hacia las esquinas", "Curve toward corners" },
	["curve.strength"] = { "Intensidad", "Strength" },
	["curve.style"] = { "Estilo", "Style" },
	["curve.direction"] = { "Dirección", "Direction" },
	["curve.help"] = { "Funciona sola: no necesita Aim silencioso ni Aimbot.", "Works independently: Silent Aim and Aimbot are not required." },
	["curve.last"] = { "Último tiro: %s", "Last shot: %s" },
	["curve.assisted"] = { "Tiros con asistencia: %d", "Assisted shots: %d" },
	["shot.summary"] = { "%s, más cerca a %.1f studs (lado %.1f, altura %.1f), curva %s", "%s, closest at %.1f studs (side %.1f, height %.1f), curve %s" },
	["shot.short"] = { "se detuvo %.0f studs antes (atajada o poste)", "stopped %.0f studs short (save or post)" },
	["shot.reached"] = { "llegó a la profundidad del objetivo", "reached the target depth" },
	["shot.nocurve"] = { "ninguna", "none" },
	["shot.nodata"] = { "sin datos del balón", "no ball data" },
	["gk.enable"] = { "Auto portero (detener tiros)", "Auto goalkeeper (save shots)" },
	["gk.dive"] = { "Distancia de estirada", "Dive reach" },
	["gk.lead"] = { "Anticipación (ping)", "Lead time (ping)" },
	["gk.range"] = { "Rango de detección", "Detection range" },
	["gk.hold"] = { "Mantener posición en la línea", "Hold goal-line position" },
	["gk.help"] = { "Juega solo cuando tu personaje es el portero. Usa el movimiento y la estirada del juego; si mueves el joystick, mandas tú.", "Plays only while your character is the goalkeeper. Uses the game's movement and dive; moving the joystick puts you in control." },
	["gk.is"] = { "Portero: %s", "Goalkeeper: %s" },
	["gk.ball"] = { "Balón: %s", "Ball: %s" },
	["gk.saves"] = { "Paradas: %d", "Saves: %d" },
	["gk.distance"] = { "a %.0f studs", "%.0f studs away" },
	["sec.gk_tuning"] = { "Ajustes de la IA", "AI tuning" },
	["gk.use_dive"] = { "Usar estirada nativa", "Use native dive" },
	["gk.jump"] = { "Saltar en balones altos", "Jump for high balls" },
	["gk.claim"] = { "Recoger balones sueltos en el área", "Claim loose balls in the box" },
	["gk.depth"] = { "Distancia de posicionamiento", "Positioning distance" },
	["gk.manual"] = { "Pausa tras control manual (s)", "Pause after manual input (s)" },
	["gk.sensitivity"] = { "Sensibilidad de detección", "Detection sensitivity" },
	["gk.reaction"] = { "Tiempo de reacción (s)", "Reaction time (s)" },
	["gk.horizon"] = { "Distancia de predicción (s)", "Prediction horizon (s)" },
	["gk.precision"] = { "Precisión de trayectoria (1-3)", "Trajectory precision (1-3)" },
	["gk.margin"] = { "Margen de seguridad en postes", "Post safety margin" },
	["gk.rate"] = { "Frecuencia máxima (Hz)", "Max update rate (Hz)" },
	["gk.state"] = { "Estado: %s", "State: %s" },
	["gk.play"] = { "Jugada: %s", "Play: %s" },
	["gk.eta"] = { "llega en %.2fs", "arrives in %.2fs" },
	["gk.dives"] = { "Estiradas: %d", "Dives: %d" },
	["gk.st.idle"] = { "desactivado", "disabled" },
	["gk.st.notkeeper"] = { "no eres portero", "you are not goalkeeper" },
	["gk.st.blocked"] = { "incapacitado", "incapacitated" },
	["gk.st.nogoal"] = { "sin portería detectada", "no goal detected" },
	["gk.st.lost"] = { "balón perdido un instante", "ball briefly lost" },
	["gk.st.possession"] = { "con el balón", "holding the ball" },
	["gk.st.manual"] = { "control manual", "manual control" },
	["gk.st.position"] = { "posicionando", "positioning" },
	["gk.st.alert"] = { "ataque rival", "enemy attack" },
	["gk.st.watch"] = { "vigilando", "watching" },
	["gk.st.return"] = { "volviendo a portería", "returning to goal" },
	["gk.st.recover"] = { "recuperando", "recovering" },
	["gk.st.intercept"] = { "cortando el tiro", "intercepting shot" },
	["gk.st.dive"] = { "estirada", "diving" },
	["gk.st.cross"] = { "saliendo al centro", "attacking the cross" },
	["gk.st.claim"] = { "recogiendo balón", "claiming the ball" },
	["gk.kind.none"] = { "sin peligro", "no threat" },
	["gk.kind.shot"] = { "disparo", "shot" },
	["gk.kind.rebound"] = { "rebote o desvío", "rebound or deflection" },
	["gk.kind.cross"] = { "centro", "cross" },
	["gk.kind.pass"] = { "pase", "pass" },
	["gk.kind.loose"] = { "balón suelto", "loose ball" },
	["gk.kind.harmless"] = { "sin peligro", "harmless" },
	["gk.kind.carried"] = { "rival con balón", "enemy with the ball" },
	["common.yes"] = { "sí", "yes" },
	["common.no"] = { "no", "no" },
	["pf.antilag"] = { "Anti-lag visual", "Visual anti-lag" },
	["pf.effects"] = { "Reducir partículas y efectos", "Reduce particles and effects" },
	["pf.lights"] = { "Reducir luces, sombras y niebla", "Reduce lights, shadows and fog" },
	["pf.crowd"] = { "Ocultar público", "Hide crowd" },
	["pf.help"] = { "No toca balón, jugadores ni geometría de juego. Todo se restaura al desactivar.", "Does not modify the ball, players, or map geometry. Everything is restored when disabled." },
	["pf.adaptive"] = { "Frecuencia adaptativa", "Adaptive update rate" },
	["pf.debug"] = { "Registro de depuración", "Debug logging" },
	["pf.fps"] = { "FPS medidos: %d", "Measured FPS: %d" },
	["pf.tasks"] = { "Tareas: %d / Correcciones: %d", "Tasks: %d / Corrections: %d" },
	["set.version"] = { "v%s - Control derecho abre y cierra la interfaz", "v%s - Right Control opens and closes the interface" },
	["set.language"] = { "Idioma", "Language" },
	["set.language_changed"] = { "Idioma cambiado a Español", "Language changed to English" },
	["set.save"] = { "Guardar configuración", "Save settings" },
	["set.saved"] = { "Configuración guardada", "Settings saved" },
	["set.reset"] = { "Restablecer valores", "Reset settings" },
	["set.reset_done"] = { "Valores restablecidos", "Settings reset" },
	["set.unload"] = { "Descargar script", "Unload script" },
	["set.loaded"] = { "Coxter Hub cargado - Control derecho o botón CH para la interfaz", "Coxter Hub loaded - Right Control or the CH button for the interface" },
	["log.flick"] = { "flick detectado", "flick detected" },
	["log.correction"] = { "corrección del servidor (reach %s, gk %s)", "server correction (reach %s, gk %s)" },
	["err.task"] = { "Error en %s: %s", "Error in %s: %s" },
}

local TextSpec = {}
local bindings = {} -- [Instance] = { [propiedad] = especificación }
local language_hooks = {}

local function is_text(v) return type(v) == "table" and getmetatable(v) == TextSpec end
local function T(key, ...) return setmetatable({ key = key, args = table.pack(...) }, TextSpec) end
local function dynamic(fn) return setmetatable({ fn = fn }, TextSpec) end

local function resolve(v)
	if not is_text(v) then return v end
	if v.fn then
		local ok, result = pcall(v.fn)
		return ok and tostring(resolve(result)) or ""
	end
	local entry = STRINGS[v.key]
	if not entry then
		warn("[Coxter Hub] Falta la traducción: " .. tostring(v.key))
		return v.key
	end
	local text = entry[library.language == "en" and 2 or 1]
	if v.args.n == 0 then return text end
	local args = {}
	for i = 1, v.args.n do args[i] = resolve(v.args[i]) end
	local ok, formatted = pcall(string.format, text, table.unpack(args, 1, v.args.n))
	return ok and formatted or text
end

local function as_text(v) if is_text(v) then return v end return tostring(v) end
local function text_id(v) if is_text(v) and v.key then return v.key end return tostring(resolve(v)) end

-- Asigna texto a una instancia; si es traducible queda enlazado al idioma activo.
local function set_text(inst, prop, value)
	local bound = bindings[inst]
	if is_text(value) then
		if not bound then
			bound = {}
			bindings[inst] = bound
			inst.Destroying:Connect(function() bindings[inst] = nil end)
		end
		bound[prop] = value
		inst[prop] = resolve(value)
	else
		if bound then bound[prop] = nil end
		inst[prop] = value
	end
end

library.Strings = STRINGS
function library:T(key, ...) return T(key, ...) end
function library:Dynamic(fn) return dynamic(fn) end
function library:Resolve(value) return resolve(value) end
function library:get_language() return library.language end
function library:set_language(lang)
	library.language = lang == "en" and "en" or "es"
	for inst, props in pairs(bindings) do
		for prop, spec in pairs(props) do
			pcall(function() inst[prop] = resolve(spec) end)
		end
	end
	for _, hook in ipairs(language_hooks) do pcall(hook) end
end

local function cleanup_gui()
	for _, n in ipairs({ "CoxterUI", "CoxterNotifs", "CoxterDiscord", "CoxterSplash", "MonolithNotifs" }) do
		local g = ui_parent:FindFirstChild(n)
		if g then g:Destroy() end
	end
	for _, n in ipairs({ "CoxterBlur", "CoxterSplashBlur" }) do
		local b = lighting:FindFirstChild(n)
		if b then b:Destroy() end
	end
end
cleanup_gui()

function library:Unload()
	for _, c in ipairs(connections) do pcall(function() c:Disconnect() end) end
	table.clear(connections)
	cleanup_gui()
	table.clear(bindings)
	table.clear(language_hooks)
	if genv.CoxterUI == library then genv.CoxterUI = nil end
end

local settings = { opacity = 90, blur = false, key = DEFAULT_TOGGLE_KEY, scale = 100 }
pcall(function()
	if not isfile then return end
	local legacy = not isfile(SETTINGS_FILE)
	local file = legacy and LEGACY.settings or SETTINGS_FILE
	if isfile(file) then
		for k, v in pairs(http_service:JSONDecode(readfile(file))) do settings[k] = v end
		-- La paleta antigua no se hereda: Coxter arranca en Purple × Silver.
		if legacy then settings.accent = nil end
	end
end)
local function save_settings()
	pcall(function() if writefile then writefile(SETTINGS_FILE, http_service:JSONEncode(settings)) end end)
end

local rgb = Color3.fromRGB
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local Theme = {
	-- Coxter: violeta profundo + plata fría.
	Accent = rgb(142, 101, 214), Accent2 = rgb(211, 207, 222),
	Window = rgb(19, 16, 29), Panel = rgb(34, 29, 45),
	Text = rgb(245, 242, 250), Muted = rgb(169, 162, 184), Ink = rgb(25, 21, 35),
	Danger = rgb(239, 92, 112),
}

local theme_hooks = {}
local function on_theme(fn)
	table.insert(theme_hooks, fn)
	pcall(fn)
end
local function apply_theme()
	for _, fn in ipairs(theme_hooks) do pcall(fn) end
end

local dim2, dim = UDim2.new, UDim.new
local function kp(t, v) return NumberSequenceKeypoint.new(t, v) end

local function new(class, props)
	local inst = Instance.new(class)
	local parent
	for k, v in pairs(props or {}) do
		if k == "Parent" then parent = v
		elseif is_text(v) then set_text(inst, k, v)
		else inst[k] = v end
	end
	if parent then inst.Parent = parent end
	return inst
end

function library:create(class, props) return new(class, props) end

function library:tween(obj, props, time, style, dir)
	local t = tween_service:Create(obj, TweenInfo.new(time or 0.2, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end
local function tw(...) return library:tween(...) end

local function is_press(i)
	return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
end
local function is_move(i)
	return i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch
end

-- En táctil solo cuenta el dedo que inició el gesto (el del joystick no arrastra botones).
local function same_pointer(press, input)
	if press and press.UserInputType == Enum.UserInputType.Touch then return input == press end
	return true
end

function library:draggify(frame, handle)
	local dragging, start, startPos, press
	track((handle or frame).InputBegan:Connect(function(i)
		if is_press(i) and not frame:GetAttribute("PositionLocked") then
			press, dragging, start, startPos = i, true, i.Position, frame.Position
		end
	end))
	track(uis.InputChanged:Connect(function(i)
		if dragging and is_move(i) and same_pointer(press, i) then
			local d = i.Position - start
			frame.Position = dim2(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end))
	track(uis.InputEnded:Connect(function(i) if is_press(i) and same_pointer(press, i) then dragging = false end end))
end

local function corner(p, r) return new("UICorner", { Parent = p, CornerRadius = r or dim(0, 9) }) end
local function pill(p) return corner(p, dim(1, 0)) end
local function pad(p, t, r, b, l)
	return new("UIPadding", { Parent = p, PaddingTop = dim(0, t), PaddingRight = dim(0, r or t), PaddingBottom = dim(0, b or t), PaddingLeft = dim(0, l or r or t) })
end
local function list(p, gap, horizontal)
	return new("UIListLayout", { Parent = p, Padding = dim(0, gap or 8), SortOrder = Enum.SortOrder.LayoutOrder,
		FillDirection = horizontal and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical })
end
local function edge(p, top, bottom)
	local s = new("UIStroke", { Parent = p, Color = WHITE, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	new("UIGradient", { Parent = s, Rotation = 90, Transparency = NumberSequence.new({ kp(0, top or 0.72), kp(0.5, 0.93), kp(1, bottom or 0.86) }) })
	return s
end
local function accent_gradient(p, rot)
	local g = new("UIGradient", { Parent = p, Rotation = rot or 0 })
	on_theme(function() g.Color = ColorSequence.new(Theme.Accent, Theme.Accent2) end)
	return g
end
local function label(parent, props)
	props.Parent = parent
	props.BackgroundTransparency = 1
	props.FontFace = props.FontFace or library.font
	props.TextColor3 = props.TextColor3 or Theme.Text
	props.TextSize = props.TextSize or 13
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	return new("TextLabel", props)
end


-- Coxter branded animated intro. Built with native Roblox UI; no remote images.
function library:Splash(props)
	props = props or {}
	local sg = new("ScreenGui", { Parent = ui_parent, Name = "CoxterSplash", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 1001, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local root = new("Frame", { Parent = sg, Size = dim2(1, 0, 1, 0), BackgroundColor3 = rgb(13, 10, 20), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 1 })
	local card = new("Frame", { Parent = root, AnchorPoint = Vector2.new(0.5, 0.5), Position = dim2(0.5, 0, 0.5, 0), Size = dim2(0, 330, 0, 218), BackgroundColor3 = rgb(27, 22, 37), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 2 })
	corner(card, dim(0, 20))
	local stroke = new("UIStroke", { Parent = card, Color = rgb(142, 101, 214), Transparency = 1, Thickness = 1.2 })
	local topLine = new("Frame", { Parent = card, Size = dim2(1, 0, 0, 4), BackgroundColor3 = rgb(142, 101, 214), BorderSizePixel = 0, ZIndex = 3 })
	corner(topLine, dim(0, 4))
	local mark = new("Frame", { Parent = card, AnchorPoint = Vector2.new(0.5, 0), Position = dim2(0.5, 0, 0, 25), Size = dim2(0, 58, 0, 58), BackgroundColor3 = rgb(142, 101, 214), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 3 })
	corner(mark, dim(0, 17))
	new("UIGradient", { Parent = mark, Rotation = 35, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(167, 130, 230)), ColorSequenceKeypoint.new(1, rgb(190, 187, 203)) }) })
	label(mark, { Size = dim2(1, 0, 1, 0), Text = "CH", FontFace = library.bold, TextSize = 22, TextColor3 = rgb(28, 22, 39), TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 4 })
	label(card, { AnchorPoint = Vector2.new(0.5, 0), Position = dim2(0.5, 0, 0, 94), Size = dim2(1, -30, 0, 28), Text = props.name or "COXTER HUB", FontFace = library.bold, TextSize = 21, TextColor3 = rgb(245, 242, 250), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3 })
	label(card, { AnchorPoint = Vector2.new(0.5, 0), Position = dim2(0.5, 0, 0, 123), Size = dim2(1, -30, 0, 16), Text = props.subtitle or "PURPLE  /  SILVER", FontFace = library.semibold, TextSize = 10, TextColor3 = rgb(177, 168, 194), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3 })
	local bar = new("Frame", { Parent = card, AnchorPoint = Vector2.new(0.5, 0), Position = dim2(0.5, 0, 0, 165), Size = dim2(1, -66, 0, 3), BackgroundColor3 = rgb(72, 63, 86), BorderSizePixel = 0, ZIndex = 3 })
	corner(bar, dim(1, 0))
	local fill = new("Frame", { Parent = bar, Size = dim2(0, 0, 1, 0), BackgroundColor3 = rgb(190, 187, 203), BorderSizePixel = 0, ZIndex = 4 })
	corner(fill, dim(1, 0))
	label(card, { AnchorPoint = Vector2.new(0.5, 0), Position = dim2(0.5, 0, 0, 178), Size = dim2(1, -30, 0, 16), Text = props.status or T("ui.initializing"), FontFace = library.font, TextSize = 10, TextColor3 = rgb(169, 162, 184), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3 })
	local blur = new("BlurEffect", { Parent = lighting, Name = "CoxterSplashBlur", Size = 0, Enabled = true })
	local function play(obj, goal, duration, style)
		local tween = tween_service:Create(obj, TweenInfo.new(duration, style or Enum.EasingStyle.Quint, Enum.EasingDirection.Out), goal)
		tween:Play()
		return tween
	end
	play(root, { BackgroundTransparency = 0 }, 0.22)
	play(card, { BackgroundTransparency = 0.04 }, 0.38)
	play(stroke, { Transparency = 0.18 }, 0.38)
	play(mark, { BackgroundTransparency = 0 }, 0.42)
	play(blur, { Size = 12 }, 0.35)
	play(fill, { Size = dim2(1, 0, 1, 0) }, 1.05, Enum.EasingStyle.Sine)
	task.wait(1.45)
	play(root, { BackgroundTransparency = 1 }, 0.28)
	play(card, { BackgroundTransparency = 1 }, 0.25)
	play(stroke, { Transparency = 1 }, 0.2)
	play(blur, { Size = 0 }, 0.25)
	task.wait(0.3)
	pcall(function() blur:Destroy() end)
	pcall(function() sg:Destroy() end)
end

local seq = 0
local function nxt() seq += 1 return seq end

local Icons, icons_state = nil, "loading"
task.spawn(function()
	local ok = pcall(function()
		Icons = loadstring(game:HttpGet("https://raw.githubusercontent.com/Footagesus/Icons/main/Main-v2.lua"))()
		Icons.SetIconsType("lucide")
	end)
	icons_state = (ok and Icons) and "ready" or "failed"
end)

local function icon_color(holder, color)
	if not holder then return end
	holder:SetAttribute("IconColor", color)
	for _, d in ipairs(holder:GetDescendants()) do
		if d:IsA("ImageLabel") or d:IsA("ImageButton") then d.ImageColor3 = color
		elseif d:IsA("TextLabel") then d.TextColor3 = color end
	end
end

local function icon(name, fallback)
	local holder = new("Frame", { BackgroundTransparency = 1, Size = dim2(0, 16, 0, 16) })
	if not name then return holder end
	if name:match("^rbxassetid://") or name:match("^%d+$") then
		new("ImageLabel", { Parent = holder, BackgroundTransparency = 1, Size = dim2(1, 0, 1, 0), Image = name:match("^%d+$") and ("rbxassetid://" .. name) or name })
		return holder
	end
	task.spawn(function()
		local waited = 0
		while icons_state == "loading" and waited < 6 do waited += task.wait(0.1) end
		if Icons then
			local ok, obj = pcall(function() return Icons.Image({ Icon = (name:gsub("^lucide:", "")), Colors = { WHITE } }) end)
			if ok and obj and obj.IconFrame then
				obj.IconFrame.BackgroundTransparency = 1
				obj.IconFrame.Size = dim2(1, 0, 1, 0)
				obj.IconFrame.Parent = holder
				icon_color(holder, holder:GetAttribute("IconColor") or WHITE)
				return
			end
		end
		if fallback then
			label(holder, { Size = dim2(1, 0, 1, 0), Text = fallback, FontFace = library.bold, TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = holder:GetAttribute("IconColor") or WHITE })
		end
	end)
	return holder
end

local notif_screen = new("ScreenGui", { Parent = ui_parent, Name = "CoxterNotifs", ResetOnSpawn = false, DisplayOrder = 1000, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
local notif_holder = new("Frame", { Parent = notif_screen, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = dim2(1, -12, 0, 12), Size = dim2(0, 300, 1, -24) })
new("UIListLayout", { Parent = notif_holder, Padding = dim(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Right })
local function fit_notifs()
	local w = notif_screen.AbsoluteSize.X
	if w > 0 then notif_holder.Size = dim2(0, math.min(300, w - 24), 1, -24) end
end
track(notif_screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit_notifs))
fit_notifs()

local notif_order = 0
function library:create_notification(p)
	p = p or {}
	local msg = as_text(p.name or p.Name or p.text or p.Text or T("ui.notification"))
	local title = as_text(p.title or p.Title or "Coxter Hub")
	local duration = tonumber(p.duration or p.Duration) or 4
	notif_order -= 1
	local card = new("CanvasGroup", { Parent = notif_holder, LayoutOrder = notif_order, Size = dim2(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.Window, BackgroundTransparency = 0.06, GroupTransparency = 1 })
	corner(card, dim(0, 12))
	edge(card, 0.6)
	local sc = new("UIScale", { Parent = card, Scale = 0.92 })
	local bar = new("Frame", { Parent = card, Size = dim2(0, 3, 1, 0), BackgroundColor3 = WHITE, BorderSizePixel = 0 })
	accent_gradient(bar, 90)
	local body = new("Frame", { Parent = card, BackgroundTransparency = 1, Size = dim2(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y })
	pad(body, 10, 12, 14, 16)
	list(body, 2)
	local t = label(body, { Size = dim2(1, 0, 0, 16), Text = title, FontFace = library.bold, TextSize = 13, LayoutOrder = 1 })
	on_theme(function() t.TextColor3 = Theme.Accent2 end)
	label(body, { Size = dim2(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = msg, TextWrapped = true, TextSize = 13, LayoutOrder = 2 })
	local prog = new("Frame", { Parent = card, AnchorPoint = Vector2.new(0, 1), Position = dim2(0, 0, 1, 0), Size = dim2(1, 0, 0, 2), BackgroundColor3 = WHITE, BorderSizePixel = 0 })
	accent_gradient(prog)
	tw(card, { GroupTransparency = 0 }, 0.3)
	tw(sc, { Scale = 1 }, 0.35, Enum.EasingStyle.Back)
	tw(prog, { Size = dim2(0, 0, 0, 2) }, duration, Enum.EasingStyle.Linear)
	task.delay(duration, function()
		if not card.Parent then return end
		tw(sc, { Scale = 0.92 }, 0.25)
		tw(card, { GroupTransparency = 1 }, 0.25).Completed:Connect(function() card:Destroy() end)
	end)
end

local PRESETS = {
	{ "Coxter", { 142, 101, 214, 211, 207, 222 } },
	{ "Ocean", { 47, 123, 255, 79, 209, 255 } },
	{ "Cyan", { 0, 170, 255, 94, 240, 255 } },
	{ "Indigo", { 79, 91, 255, 122, 162, 255 } },
	{ "Violet", { 139, 92, 246, 196, 160, 255 } },
	{ "Emerald", { 16, 185, 129, 110, 231, 183 } },
	{ "Rose", { 244, 63, 94, 251, 146, 183 } },
	{ "Gold", { 245, 158, 11, 252, 211, 77 } },
}

function library:window(props)
	props = props or {}
	local win = { items = {}, tabs = {}, _toggleRegistry = {}, _elementRegistry = {}, _legacyRegistry = {}, _tabOrder = 0 }
	local touch = uis.TouchEnabled and not uis.KeyboardEnabled
	local ROW = touch and 40 or 34
	local SIDE_W, SIDE_COMPACT = 160, 58

	local screen = new("ScreenGui", { Parent = ui_parent, Name = "CoxterUI", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 999 })
	win.screen = screen

	local blur = new("BlurEffect", { Parent = lighting, Name = "CoxterBlur", Size = 12, Enabled = false })
	track(screen.Destroying:Connect(function() pcall(function() blur:Destroy() end) end))

	local main = new("Frame", { Parent = screen, Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Size = dim2(0, 680, 0, 460),
		BackgroundColor3 = Theme.Window, BackgroundTransparency = 1 - settings.opacity / 100, ZIndex = 2 })
	corner(main, dim(0, 16))
	local scale = new("UIScale", { Parent = main, Scale = 1 })
	local rim = new("UIStroke", { Parent = main, Thickness = 1.3, Color = WHITE, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	local rimGrad = new("UIGradient", { Parent = rim, Transparency = NumberSequence.new({ kp(0, 0.25), kp(0.5, 0.88), kp(1, 0.35) }) })
	on_theme(function()
		rimGrad.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Theme.Accent), ColorSequenceKeypoint.new(0.5, WHITE), ColorSequenceKeypoint.new(1, Theme.Accent2) })
	end)
	local halo = new("Frame", { Parent = main, AnchorPoint = Vector2.new(0.5, 0.5), Position = dim2(0.5, 0, 0.5, 0), Size = dim2(1, 18, 1, 18), BackgroundTransparency = 1, ZIndex = 1 })
	corner(halo, dim(0, 24))
	local haloStroke = new("UIStroke", { Parent = halo, Thickness = 9, Transparency = 0.9 })
	on_theme(function() haloStroke.Color = Theme.Accent end)
	local gloss = new("Frame", { Parent = main, Size = dim2(1, 0, 0, 140), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 2 })
	corner(gloss, dim(0, 16))
	new("UIGradient", { Parent = gloss, Rotation = 90, Transparency = NumberSequence.new({ kp(0, 0.9), kp(1, 1) }) })
	local wash = new("Frame", { Parent = main, AnchorPoint = Vector2.new(0, 1), Position = dim2(0, 0, 1, 0), Size = dim2(1, 0, 0, 180), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 2 })
	corner(wash, dim(0, 16))
	local washGrad = accent_gradient(wash, 90)
	washGrad.Transparency = NumberSequence.new({ kp(0, 1), kp(1, 0.84) })

	local top = new("Frame", { Parent = main, Size = dim2(1, 0, 0, 52), BackgroundTransparency = 1, ZIndex = 3 })
	local badge = new("Frame", { Parent = top, AnchorPoint = Vector2.new(0, 0.5), Position = dim2(0, 14, 0.5, 0), Size = dim2(0, 30, 0, 30), BackgroundColor3 = WHITE, ZIndex = 3 })
	corner(badge, dim(0, 9))
	accent_gradient(badge, 45)
	label(badge, { Size = dim2(1, 0, 1, 0), Text = props.badge or "CH", FontFace = library.bold, TextSize = 12, TextColor3 = Theme.Ink, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4 })
	local titleBox = new("Frame", { Parent = top, BackgroundTransparency = 1, Position = dim2(0, 54, 0, 0), Size = dim2(0.5, -54, 1, 0), ZIndex = 3 })
	label(titleBox, { Position = dim2(0, 0, 0, 9), Size = dim2(1, 0, 0, 18), Text = props.name or props.Name or "Coxter Hub", FontFace = library.bold, TextSize = 15, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3 })
	local subtitle = label(titleBox, { Position = dim2(0, 0, 0, 27), Size = dim2(1, 0, 0, 14), Text = props.watermark or props.subtitle or "PURPLE × SILVER", TextSize = 11, TextColor3 = Theme.Muted, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3 })
	if not (props.watermark or props.subtitle) then
		task.spawn(function()
			local ok, gameName = pcall(function()
				return http_service:JSONDecode(game:HttpGet("https://games.roblox.com/v1/games?universeIds=" .. game.GameId)).data[1].name
			end)
			if not ok or type(gameName) ~= "string" then
				ok, gameName = pcall(function() return game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId).Name end)
			end
			if not ok or type(gameName) ~= "string" then return end
			local clean = gameName:gsub("%b[]", ""):gsub("%b()", ""):gsub("[^%w%s:'%-!&%.]", ""):gsub("%s+", " "):match("^%s*(.-)%s*$")
			if clean ~= "" and subtitle.Parent then subtitle.Text = clean end
		end)
	end

	local function top_button(txt, x, danger)
		local b = new("TextButton", { Parent = top, AnchorPoint = Vector2.new(1, 0.5), Position = dim2(1, x, 0.5, 0), Size = dim2(0, 30, 0, 30), BackgroundColor3 = WHITE, BackgroundTransparency = 0.94,
			Text = txt, TextColor3 = Theme.Muted, TextSize = 18, FontFace = library.semibold, AutoButtonColor = false, ZIndex = 3 })
		corner(b, dim(0, 9))
		edge(b, 0.8)
		b.MouseEnter:Connect(function() tw(b, { BackgroundColor3 = danger and Theme.Danger or WHITE, BackgroundTransparency = danger and 0.2 or 0.86, TextColor3 = WHITE }, 0.15) end)
		b.MouseLeave:Connect(function() tw(b, { BackgroundColor3 = WHITE, BackgroundTransparency = 0.94, TextColor3 = Theme.Muted }, 0.15) end)
		return b
	end
	local closeBtn = top_button("×", -12, true)
	local minBtn = top_button("–", -48)

	local search = new("Frame", { Parent = top, AnchorPoint = Vector2.new(1, 0.5), Position = dim2(1, -86, 0.5, 0), Size = dim2(0, 190, 0, 30), BackgroundColor3 = WHITE, BackgroundTransparency = 0.95, ZIndex = 3 })
	corner(search, dim(0, 9))
	edge(search, 0.8)
	label(search, { Position = dim2(0, 10, 0, 0), Size = dim2(0, 14, 1, 0), Text = "⌕", TextSize = 15, TextColor3 = Theme.Muted, ZIndex = 3 })
	local searchBox = new("TextBox", { Parent = search, BackgroundTransparency = 1, Position = dim2(0, 28, 0, 0), Size = dim2(1, -34, 1, 0), Text = "", PlaceholderText = T("ui.search_features"),
		PlaceholderColor3 = Theme.Muted, TextColor3 = Theme.Text, FontFace = library.font, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, ZIndex = 3 })

	new("Frame", { Parent = main, Position = dim2(0, 0, 0, 52), Size = dim2(1, 0, 0, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 0.9, BorderSizePixel = 0, ZIndex = 3 })

	local sidebar = new("ScrollingFrame", { Parent = main, Position = dim2(0, 0, 0, 53), Size = dim2(0, SIDE_W, 1, -53 - 34), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 0, CanvasSize = dim2(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 3 })
	list(sidebar, 5)
	pad(sidebar, 10, 10, 10, 10)
	local hint = label(main, { AnchorPoint = Vector2.new(0, 1), Position = dim2(0, 14, 1, -10), Size = dim2(0, SIDE_W - 20, 0, 16), TextSize = 11, TextColor3 = Theme.Muted, ZIndex = 3, TextTruncate = Enum.TextTruncate.AtEnd })
	local divider = new("Frame", { Parent = main, Position = dim2(0, SIDE_W, 0, 53), Size = dim2(0, 1, 1, -53), BackgroundColor3 = WHITE, BackgroundTransparency = 0.92, BorderSizePixel = 0, ZIndex = 3 })
	local page_holder = new("Frame", { Parent = main, Position = dim2(0, SIDE_W + 1, 0, 53), Size = dim2(1, -SIDE_W - 1, 1, -53), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 3 })

	local overlay = new("Frame", { Parent = screen, Name = "Overlay", Size = dim2(1, 0, 1, 0), BackgroundTransparency = 1, ZIndex = 50, Visible = false })
	local catcher = new("TextButton", { Parent = overlay, Size = dim2(1, 0, 1, 0), BackgroundTransparency = 1, Text = "", ZIndex = 50, AutoButtonColor = false })
	local current_popup
	local function close_popup()
		if current_popup then current_popup:Destroy() current_popup = nil end
		overlay.Visible = false
	end
	catcher.Activated:Connect(close_popup)
	local function open_popup(anchor, w, h)
		close_popup()
		overlay.Visible = true
		local s = scale.Scale
		local panel = new("Frame", { Parent = overlay, ZIndex = 51, BackgroundColor3 = Theme.Window, BackgroundTransparency = 0.03, Size = dim2(0, w, 0, h) })
		corner(panel, dim(0, 12))
		edge(panel, 0.55)
		local ps = new("UIScale", { Parent = panel, Scale = s * 0.94 })
		local ap, as, vp = anchor.AbsolutePosition, anchor.AbsoluteSize, screen.AbsoluteSize
		local x = math.clamp(ap.X + as.X - w * s, 6, math.max(6, vp.X - w * s - 6))
		local y = ap.Y + as.Y + 6
		if y + h * s > vp.Y - 6 then y = math.max(6, ap.Y - h * s - 6) end
		panel.Position = dim2(0, x, 0, y)
		tw(ps, { Scale = s }, 0.18)
		current_popup = panel
		return panel
	end

	local minimized, compact, custom_size = false, nil, nil
	local pos = nil
	local function clamp_pos()
		local vp = screen.AbsoluteSize
		local half = main.AbsoluteSize / 2
		pos = Vector2.new(math.clamp(pos.X, half.X + 4, math.max(half.X + 4, vp.X - half.X - 4)), math.clamp(pos.Y, half.Y + 4, math.max(half.Y + 4, vp.Y - half.Y - 4)))
		main.Position = dim2(0, pos.X, 0, pos.Y)
	end

	local function set_compact(c)
		compact = c
		local sw = c and SIDE_COMPACT or SIDE_W
		sidebar.Size = dim2(0, sw, 1, -53 - (c and 0 or 34))
		hint.Visible = not c and not touch
		divider.Position = dim2(0, sw, 0, 53)
		page_holder.Position = dim2(0, sw + 1, 0, 53)
		page_holder.Size = dim2(1, -sw - 1, 1, -53)
		search.Visible = not c
		titleBox.Size = c and dim2(1, -140, 1, 0) or dim2(0.5, -54, 1, 0)
		for _, t in ipairs(win.tabs) do t.layout_mode(c) end
	end

	local function relayout()
		local vp = screen.AbsoluteSize
		if vp.X < 10 then return end
		local s = (settings.scale or 100) / 100
		scale.Scale = s
		local base = custom_size or Vector2.new(680, 460)
		local W = math.max(280, math.min(base.X, vp.X / s - 16))
		local H = math.max(240, math.min(base.Y, vp.Y / s - 16))
		main.Size = dim2(0, W, 0, minimized and 52 or H)
		local c = W < 600
		if c ~= compact then set_compact(c) end
		pos = pos or vp / 2
		clamp_pos()
	end
	track(screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(relayout))
	function win:SetSize(w, h)
		custom_size = Vector2.new(tonumber(w) or 680, tonumber(h) or 460)
		relayout()
	end

	do
		local dragging, start, startPos, press
		track(top.InputBegan:Connect(function(i)
			if is_press(i) and not main:GetAttribute("PositionLocked") then press, dragging, start, startPos = i, true, i.Position, pos end
		end))
		track(uis.InputChanged:Connect(function(i)
			if dragging and is_move(i) and same_pointer(press, i) then
				local d = i.Position - start
				pos = startPos + Vector2.new(d.X, d.Y)
				clamp_pos()
			end
		end))
		track(uis.InputEnded:Connect(function(i) if is_press(i) and same_pointer(press, i) then dragging = false end end))
	end

	local grip = new("TextButton", { Parent = main, AnchorPoint = Vector2.new(1, 1), Position = dim2(1, -4, 1, -4), Size = dim2(0, 18, 0, 18), BackgroundTransparency = 1, Text = "◢", TextSize = 11,
		TextColor3 = Theme.Muted, TextTransparency = 0.4, FontFace = library.font, ZIndex = 6, Visible = not touch, AutoButtonColor = false })
	do
		local resizing, start, startSize, press
		track(grip.InputBegan:Connect(function(i) if is_press(i) then press, resizing, start, startSize = i, true, i.Position, main.AbsoluteSize / scale.Scale end end))
		track(uis.InputChanged:Connect(function(i)
			if resizing and is_move(i) and same_pointer(press, i) then
				local d = (i.Position - start) / scale.Scale
				custom_size = Vector2.new(math.max(420, startSize.X + d.X), math.max(300, startSize.Y + d.Y))
				relayout()
			end
		end))
		track(uis.InputEnded:Connect(function(i) if is_press(i) and same_pointer(press, i) then resizing = false end end))
	end

	local toggleKey = Enum.KeyCode[settings.key] or Enum.KeyCode.RightControl
	local function update_hint()
		set_text(hint, "Text", T("ui.hint_hide", toggleKey.Name))
	end
	update_hint()

	local wanted = true -- estado pedido; no depende de que termine una animación
	local sync_open_button
	local function sync_blur() blur.Enabled = settings.blur and main.Visible end
	win.toggle_menu = function(a, b)
		local state
		if type(a) == "boolean" then state = a elseif type(b) == "boolean" then state = b else state = not wanted end
		wanted = state
		close_popup()
		main.Visible = state
		if state then
			scale.Scale = (settings.scale / 100) * 0.94
			tw(scale, { Scale = settings.scale / 100 }, 0.28, Enum.EasingStyle.Back)
		end
		sync_blur()
		if sync_open_button then sync_open_button() end
	end
	win.toggle_lock = function(state)
		win._isLocked = (state == nil) and not win._isLocked or state
		main:SetAttribute("PositionLocked", win._isLocked)
		return win._isLocked
	end

	local told_hidden = false
	closeBtn.Activated:Connect(function()
		win.toggle_menu(false)
		if not told_hidden then
			told_hidden = true
			library:create_notification({ name = touch and T("ui.hidden_touch") or T("ui.hidden_key", toggleKey.Name), duration = 4 })
		end
	end)


	track(uis.InputBegan:Connect(function(i, gpe)
		if not gpe and i.KeyCode == toggleKey and not win._pickingKey then win.toggle_menu() end
	end))

	local openBtn = new("TextButton", { Parent = screen, Size = dim2(0, 50, 0, 50), BackgroundColor3 = WHITE, Text = "", AutoButtonColor = false, ZIndex = 40,
		Position = settings.openPos and dim2(0, settings.openPos[1], 0, settings.openPos[2]) or dim2(0, 16, 0.5, -25) })
	pill(openBtn)
	accent_gradient(openBtn, 45)
	edge(openBtn, 0.4, 0.7)
	label(openBtn, { Size = dim2(1, 0, 1, 0), Text = "CH", FontFace = library.bold, TextSize = 14, TextColor3 = Theme.Ink, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 41 })
	do
		local dragging, moved, start, startPos
		local press
		track(openBtn.InputBegan:Connect(function(i) if is_press(i) then press, dragging, moved, start, startPos = i, true, false, i.Position, openBtn.Position end end))
		track(uis.InputChanged:Connect(function(i)
			if dragging and is_move(i) and same_pointer(press, i) then
				local d = i.Position - start
				if d.Magnitude > OPEN_DRAG_THRESHOLD then moved = true end
				if moved then openBtn.Position = dim2(0, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y) end
			end
		end))
		track(uis.InputEnded:Connect(function(i)
			if dragging and is_press(i) and same_pointer(press, i) then
				dragging = false
				if moved then
					local a = openBtn.AbsolutePosition
					openBtn.Position = dim2(0, a.X, 0, a.Y)
					settings.openPos = { a.X, a.Y }
					save_settings()
				end
			end
		end))
		-- Restauración táctil redundante: Activated y InputEnded del propio botón.
		-- No dependemos de que Delta propague el InputEnded global con el mismo InputObject.
		local pressAt = 0
		local function activate_open_button()
			if moved or not openBtn.Parent then return end
			-- El botón CH restaura una ventana oculta de forma explícita.
			-- Si está visible (porque el usuario dejó el botón activado), permite ocultarla.
			win.toggle_menu(not main.Visible)
		end
		track(openBtn.InputBegan:Connect(function(i)
			if is_press(i) then pressAt = os.clock() end
		end))
		track(openBtn.Activated:Connect(activate_open_button))
		track(openBtn.InputEnded:Connect(function(i)
			if not is_press(i) or moved or pressAt == 0 then return end
			if os.clock() - pressAt > 0.7 then pressAt = 0 return end
			pressAt = 0
			task.delay(TAP_FALLBACK_DELAY, function()
				-- Si Activated ya restauró la ventana, no volver a alternarla.
				if openBtn.Parent and not moved and not main.Visible then win.toggle_menu(true) end
			end)
		end))
	end
	-- Una posición guardada fuera de la pantalla dejaría el botón inalcanzable.
	local function clamp_open_button()
		local vp = screen.AbsoluteSize
		if not settings.openPos or vp.X < 60 or vp.Y < 60 then return end
		openBtn.Position = dim2(0, math.clamp(settings.openPos[1], 4, vp.X - 54), 0, math.clamp(settings.openPos[2], 4, vp.Y - 54))
	end
	sync_open_button = function()
		local show = settings.openButton
		if show == nil then show = uis.TouchEnabled end
		-- Con la ventana oculta el botón CH siempre está disponible para recuperarla.
		openBtn.Visible = show or not main.Visible
		if openBtn.Visible then clamp_open_button() end
	end
	track(screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(clamp_open_button))
	sync_open_button()
	minBtn.Activated:Connect(function() win.toggle_menu(false) end)
	track(main:GetPropertyChangedSignal("Visible"):Connect(sync_open_button))

	track(run_service.RenderStepped:Connect(function(dt)
		if main.Visible then rimGrad.Rotation = (rimGrad.Rotation + dt * 45) % 360 end
	end))

	function win:SetElementValue(name, value)
		local el = self._elementRegistry[name] or self._legacyRegistry[name]
		if not el then return end
		if el.set then el:set(value) elseif el.set_value then el:set_value(value) end
	end

	function win:GetConfigData()
		local data = {}
		for key, el in pairs(self._elementRegistry) do
			if not el.NoSave and type(el.get_value) == "function" then
				local ok, v = pcall(function() return el:get_value() end)
				if ok and v ~= nil then data[key] = v end
			end
		end
		return data
	end

	function win:LoadConfigData(data)
		if type(data) ~= "table" then return end
		_G.IsLoadingConfig = true
		local deferred = {}
		for name, value in pairs(data) do
			local el = self._elementRegistry[name] or self._legacyRegistry[name]
			if el and type(el.set) == "function" then
				if el._isColor then pcall(function() el:set(value) end)
				else table.insert(deferred, { el = el, value = value, name = name }) end
			end
		end
		for _, item in ipairs(deferred) do
			local ok, err = pcall(function() item.el:set(item.value) end)
			if not ok then warn("[Coxter Hub] config '" .. tostring(item.name) .. "': " .. tostring(err)) end
			if item.el.refresh then pcall(function() item.el:refresh() end) end
		end
		if self.RefreshMobileButtonStates then self:RefreshMobileButtonStates() end
		task.delay(0.2, function() _G.IsLoadingConfig = false end)
	end

	local active_tab
	local function apply_search()
		if not active_tab then return end
		local q = searchBox.Text:lower()
		local shown = {}
		for _, e in ipairs(active_tab.entries) do
			local ok = q == "" or tostring(resolve(e.name())):lower():find(q, 1, true) ~= nil
			e.root.Visible = ok
			if ok then shown[e.card] = true end
		end
		for _, card in ipairs(active_tab.cards) do card.Visible = q == "" or shown[card] == true end
	end
	searchBox:GetPropertyChangedSignal("Text"):Connect(apply_search)
	table.insert(language_hooks, apply_search)

	local function select_tab(t)
		close_popup()
		for _, o in ipairs(win.tabs) do
			local on = o == t
			o.page.Visible = on
			tw(o.fill, { BackgroundTransparency = on and 0 or 1 }, 0.2)
			tw(o.bar, { BackgroundTransparency = on and 0 or 1, Size = dim2(0, 3, on and 0.6 or 0.2, 0) }, 0.2)
			tw(o.label, { TextColor3 = on and Theme.Text or Theme.Muted }, 0.2)
			icon_color(o.icon, on and Theme.Text or Theme.Muted)
		end
		active_tab = t
		t.page.Position = dim2(0, 0, 0, 14)
		tw(t.page, { Position = dim2(0, 0, 0, 0) }, 0.3)
		apply_search()
	end

	local function make_row(parent, h, clickable)
		local r = new(clickable and "TextButton" or "Frame", { Parent = parent, Size = dim2(1, 0, 0, h or ROW), BackgroundColor3 = WHITE, BackgroundTransparency = 0.955, LayoutOrder = nxt() })
		if clickable then r.Text = "" r.AutoButtonColor = false end
		corner(r)
		new("UIStroke", { Parent = r, Color = WHITE, Transparency = 0.91, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		if clickable then
			r.MouseEnter:Connect(function() tw(r, { BackgroundTransparency = 0.91 }, 0.15) end)
			r.MouseLeave:Connect(function() tw(r, { BackgroundTransparency = 0.955 }, 0.15) end)
		end
		return r
	end

	local function premium(target)
		local o = new("Frame", { Parent = target, Size = dim2(1, 0, 1, 0), BackgroundColor3 = Theme.Window, BackgroundTransparency = 0.25, ZIndex = 20 })
		corner(o)
		label(o, { Size = dim2(1, 0, 1, 0), Text = T("ui.premium"), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Theme.Muted, ZIndex = 21 })
		new("TextButton", { Parent = o, Size = dim2(1, 0, 1, 0), BackgroundTransparency = 1, Text = "", ZIndex = 22 })
	end

	function win:Tab(tp)
		tp = tp or {}
		local tab = { name = tp.name or tp.Name or T("ui.tab"), entries = {}, cards = {} }
		tab.id = text_id(tab.name)
		win._tabOrder += 1

		local btn = new("TextButton", { Parent = sidebar, Size = dim2(1, 0, 0, ROW + 2), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, LayoutOrder = tp._layoutOrder or win._tabOrder, ZIndex = 3 })
		local fill = new("Frame", { Parent = btn, Size = dim2(1, 0, 1, 0), BackgroundColor3 = WHITE, BackgroundTransparency = 1, ZIndex = 3 })
		corner(fill, dim(0, 10))
		local fillGrad = accent_gradient(fill)
		fillGrad.Transparency = NumberSequence.new({ kp(0, 0.72), kp(1, 0.94) })
		local bar = new("Frame", { Parent = btn, AnchorPoint = Vector2.new(0, 0.5), Position = dim2(0, 0, 0.5, 0), Size = dim2(0, 3, 0.2, 0), BackgroundColor3 = Theme.Accent2, BackgroundTransparency = 1, ZIndex = 4 })
		pill(bar)
		on_theme(function() bar.BackgroundColor3 = Theme.Accent2 end)
		local ic = icon(tp.Icon or tp.icon or "lucide:folder", dynamic(function() return tostring(resolve(tab.name)):sub(1, 1):upper() end))
		ic.Parent, ic.ZIndex = btn, 4
		icon_color(ic, Theme.Muted)
		local lbl = label(btn, { Position = dim2(0, 40, 0, 0), Size = dim2(1, -44, 1, 0), Text = tab.name, TextColor3 = Theme.Muted, FontFace = library.semibold, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4 })
		btn.MouseEnter:Connect(function() if active_tab ~= tab then tw(lbl, { TextColor3 = Theme.Text }, 0.15) end end)
		btn.MouseLeave:Connect(function() if active_tab ~= tab then tw(lbl, { TextColor3 = Theme.Muted }, 0.15) end end)

		local page = new("ScrollingFrame", { Parent = page_holder, Size = dim2(1, 0, 1, 0), BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false, ScrollBarThickness = 3,
			ScrollBarImageColor3 = WHITE, ScrollBarImageTransparency = 0.75, CanvasSize = dim2(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y, ZIndex = 3 })
		local pageLayout = list(page, 12, true)
		pad(page, 12, 14, 16, 12)
		local function column(order)
			local c = new("Frame", { Parent = page, BackgroundTransparency = 1, Size = dim2(0.5, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order, ZIndex = 3 })
			list(c, 12)
			return c
		end
		local left_col, right_col = column(1), column(2)

		local entry = { btn = btn, page = page, fill = fill, bar = bar, label = lbl, icon = ic, entries = tab.entries, cards = tab.cards }
		function entry.layout_mode(narrow)
			local c = narrow or tp.wide or tp.single
			lbl.Visible = not narrow
			ic.AnchorPoint = narrow and Vector2.new(0.5, 0.5) or Vector2.new(0, 0.5)
			ic.Position = narrow and dim2(0.5, 0, 0.5, 0) or dim2(0, 14, 0.5, 0)
			pageLayout.FillDirection = c and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal
			left_col.Size = c and dim2(1, 0, 0, 0) or dim2(0.5, -6, 0, 0)
			right_col.Size = left_col.Size
		end
		entry.layout_mode(compact)
		table.insert(win.tabs, entry)
		btn.Activated:Connect(function() select_tab(entry) end)
		if not win._selected and not tp._noAutoSelect then
			win._selected = true
			select_tab(entry)
		end

		local function register_element(sec, name, api)
			-- Las claves usan el identificador estable, nunca el texto traducido.
			local id = text_id(name)
			local key = tab.id .. "::" .. ((sec and sec._id) or "Global") .. "::" .. id
			api._configKey, api._configName = key, id
			win._elementRegistry[key] = api
			if win._legacyRegistry[id] == nil then win._legacyRegistry[id] = api end
			return key
		end
		local function searchable(sec, root, name)
			local getter = type(name) == "function" and name or function() return name end
			table.insert(tab.entries, { root = root, name = getter, card = sec._card })
		end
		local function lock_scroll(on) page.ScrollingEnabled = not on end

		local section_api = {}

		function section_api:Label(p)
			local l = label(p.Parent or self.elements, { Size = dim2(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = p.name or p.Name or T("ui.label"),
				TextColor3 = Theme.Muted, TextWrapped = true, TextSize = 13, LayoutOrder = nxt(), ZIndex = 3 })
			pad(l, 2, 4, 2, 4)
			searchable(self, l, function() return l.Text end)
			return { instance = l, set = function(a, b)
				local v = b
				if type(a) ~= "table" or is_text(a) then v = a end
				set_text(l, "Text", as_text(v))
			end }
		end

		function section_api:Button(p)
			local name = p.name or p.Name or T("ui.button")
			local b = make_row(p.Parent or self.elements, ROW, true)
			label(b, { Position = dim2(0, 12, 0, 0), Size = dim2(1, -44, 1, 0), Text = name, FontFace = library.semibold, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3 })
			local arrow = label(b, { AnchorPoint = Vector2.new(1, 0.5), Position = dim2(1, -12, 0.5, 0), Size = dim2(0, 20, 0, 20), Text = "›", TextSize = 22, TextColor3 = Theme.Muted, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 3 })
			local flash = new("Frame", { Parent = b, Size = dim2(1, 0, 1, 0), BackgroundColor3 = WHITE, BackgroundTransparency = 1, ZIndex = 3 })
			corner(flash)
			accent_gradient(flash)
			b.MouseEnter:Connect(function() tw(arrow, { Position = dim2(1, -8, 0.5, 0), TextColor3 = Theme.Text }, 0.15) end)
			b.MouseLeave:Connect(function() tw(arrow, { Position = dim2(1, -12, 0.5, 0), TextColor3 = Theme.Muted }, 0.15) end)
			b.Activated:Connect(function()
				flash.BackgroundTransparency = 0.5
				tw(flash, { BackgroundTransparency = 1 }, 0.5)
				if p.Callback then task.spawn(p.Callback) end
			end)
			if p.Premium or p.premium then premium(b) end
			searchable(self, b, name)
			return {}
		end

		function section_api:Toggle(p)
			local name = p.name or p.Name or T("ui.toggle")
			local tog = { enabled = p.default and true or false, NoSave = p.NoSave or p.nosave }
			local sec, boundKey, picking = self, nil, false

			local holder = new("Frame", { Parent = p.Parent or self.elements, Size = dim2(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = nxt() })
			list(holder, 6)
			local b = make_row(holder, ROW, true)
			b.LayoutOrder = 1
			local txt = label(b, { Position = dim2(0, 12, 0, 0), Size = dim2(1, touch and -70 or -112, 1, 0), Text = name, FontFace = library.semibold, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3 })
			local trk = new("Frame", { Parent = b, AnchorPoint = Vector2.new(1, 0.5), Position = dim2(1, -12, 0.5, 0), Size = dim2(0, 38, 0, 22), BackgroundColor3 = WHITE, BackgroundTransparency = 0.86, ZIndex = 3 })
			pill(trk)
			local on_fill = new("Frame", { Parent = trk, Size = dim2(1, 0, 1, 0), BackgroundColor3 = WHITE, BackgroundTransparency = 1, ZIndex = 3 })
			pill(on_fill)
			accent_gradient(on_fill)
			local knob = new("Frame", { Parent = trk, AnchorPoint = Vector2.new(0, 0.5), Position = dim2(0, 3, 0.5, 0), Size = dim2(0, 16, 0, 16), BackgroundColor3 = WHITE, ZIndex = 4 })
			pill(knob)
			local bind = new("TextButton", { Parent = b, AnchorPoint = Vector2.new(1, 0.5), Position = dim2(1, -58, 0.5, 0), Size = dim2(0, 0, 0, 20), AutomaticSize = Enum.AutomaticSize.X,
				BackgroundColor3 = WHITE, BackgroundTransparency = 0.93, Text = "—", TextColor3 = Theme.Muted, TextSize = 11, FontFace = library.semibold, AutoButtonColor = false, Visible = not touch, ZIndex = 4 })
			corner(bind, dim(0, 6))
			pad(bind, 0, 7, 0, 7)

			local container = new("Frame", { Parent = holder, LayoutOrder = 2, Size = dim2(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Visible = tog.enabled })
			list(container, 6)
			pad(container, 0, 0, 0, 14)

			local function visual(state, instant)
				local t = instant and 0 or 0.22
				tw(knob, { Position = state and dim2(1, -19, 0.5, 0) or dim2(0, 3, 0.5, 0) }, t, Enum.EasingStyle.Back)
				tw(on_fill, { BackgroundTransparency = state and 0 or 1 }, t)
				tw(txt, { TextColor3 = state and Theme.Text or rgb(205, 214, 232) }, t)
			end
			visual(tog.enabled, true)

			bind.Activated:Connect(function()
				picking = true
				win._pickingKey = true
				bind.Text = "..."
				bind.TextColor3 = Theme.Accent2
			end)
			track(uis.InputBegan:Connect(function(i, gpe)
				if picking and i.UserInputType == Enum.UserInputType.Keyboard then
					picking = false
					task.defer(function() win._pickingKey = false end)
					if i.KeyCode == Enum.KeyCode.Backspace or i.KeyCode == Enum.KeyCode.Escape then
						boundKey, bind.Text, bind.TextColor3 = nil, "—", Theme.Muted
					else
						boundKey, bind.Text, bind.TextColor3 = i.KeyCode, i.KeyCode.Name, Theme.Text
					end
					return
				end
				if not gpe and boundKey and i.KeyCode == boundKey then tog:set(not tog.enabled) end
			end))
			b.Activated:Connect(function() tog:set(not tog.enabled) end)

			function tog:Slider(np) np = np or {} np.Parent = container return sec:Slider(np) end
			function tog:Dropdown(np) np = np or {} np.Parent = container return sec:Dropdown(np) end
			function tog:Colorpicker(np) np = np or {} np.Parent = container return sec:Colorpicker(np) end
			function tog:Keybind(np) np = np or {} np.Parent = container return sec:Keybind(np) end
			function tog:Toggle(np) np = np or {} np.Parent = container return sec:Toggle(np) end
			function tog:Button(np) np = np or {} np.Parent = container return sec:Button(np) end
			function tog:Label(np) np = np or {} np.Parent = container return sec:Label(np) end
			function tog:Textbox(np) np = np or {} np.Parent = container return sec:Textbox(np) end

			function tog:get_value() return { State = self.enabled, Key = boundKey and boundKey.Name or nil } end
			function tog:set(val)
				local state
				local t = type(val)
				if t == "boolean" then state = val
				elseif t == "number" then state = val ~= 0
				elseif t == "string" then
					local l = val:lower()
					state = (l == "true" or l == "1" or l == "on" or l == "yes")
				elseif t == "table" then
					if val.State ~= nil then state = val.State == true
					elseif val.enabled ~= nil then state = val.enabled == true
					elseif val.Value ~= nil then state = val.Value == true
					else state = self.enabled end
					if val.Key then
						local ok, k = pcall(function() return Enum.KeyCode[val.Key] end)
						if ok and k then boundKey, bind.Text, bind.TextColor3 = k, k.Name, Theme.Text end
					end
				elseif val == nil then state = self.enabled
				else state = val and true or false end
				self.enabled = state
				container.Visible = state
				visual(state)
				if self._float then self._float() end
				if p.Callback then task.spawn(p.Callback, state) end
			end
			function tog:refresh()
				container.Visible = self.enabled
				visual(self.enabled, true)
				if self._float then self._float() end
			end

			if p.Premium or p.premium then premium(b) end
			searchable(self, holder, name)
			local key = register_element(self, name, tog)
			table.insert(win._toggleRegistry, { name = name, key = key, api = tog })
			if win.RefreshMobileList then win:RefreshMobileList() end
			return tog
		end

		function section_api:Slider(p)
			local name = p.name or p.Name or T("ui.slider")
			local min, max = p.min or 0, p.max or 100
			local dec = p.decimals or 1
			local function round(v) local m = 10 ^ dec return math.floor(v * m + 0.5) / m end
			local function fmt(v) return string.format("%." .. dec .. "f", v) end
			local value = math.clamp(p.default or min, min, max)

			local f = make_row(p.Parent or self.elements, ROW + 20, false)
			label(f, { Position = dim2(0, 12, 0, 7), Size = dim2(1, -90, 0, 18), Text = name, FontFace = library.semibold, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3 })
			local valBg = new("Frame", { Parent = f, AnchorPoint = Vector2.new(1, 0), Position = dim2(1, -10, 0, 6), Size = dim2(0, 58, 0, 20), BackgroundColor3 = WHITE, BackgroundTransparency = 0.93, ZIndex = 3 })
			corner(valBg, dim(0, 6))
			local box = new("TextBox", { Parent = valBg, BackgroundTransparency = 1, Size = dim2(1, -8, 1, 0), Position = dim2(0, 4, 0, 0), Text = fmt(value), TextSize = 12,
				FontFace = library.semibold, TextXAlignment = Enum.TextXAlignment.Center, ClearTextOnFocus = false, ZIndex = 3 })
			on_theme(function() box.TextColor3 = Theme.Accent2 end)
			local barY = touch and -15 or -13
			local trk = new("Frame", { Parent = f, AnchorPoint = Vector2.new(0, 0.5), Position = dim2(0, 12, 1, barY), Size = dim2(1, -24, 0, 6), BackgroundColor3 = WHITE, BackgroundTransparency = 0.87, ZIndex = 3 })
			pill(trk)
			local pct = (value - min) / math.max(max - min, 1e-9)
			local fill = new("Frame", { Parent = trk, Size = dim2(pct, 0, 1, 0), BackgroundColor3 = WHITE, ZIndex = 3 })
			pill(fill)
			accent_gradient(fill)
			local knob = new("Frame", { Parent = trk, AnchorPoint = Vector2.new(0.5, 0.5), Position = dim2(pct, 0, 0.5, 0), Size = dim2(0, touch and 18 or 14, 0, touch and 18 or 14), BackgroundColor3 = WHITE, ZIndex = 4 })
			pill(knob)
			local ks = new("UIStroke", { Parent = knob, Thickness = 2 })
			on_theme(function() ks.Color = Theme.Accent end)
			local hit = new("TextButton", { Parent = f, BackgroundTransparency = 1, Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0, 0.5), Position = dim2(0, 4, 1, barY), Size = dim2(1, -8, 0, 26), ZIndex = 5 })

			local function show(v)
				local q = (v - min) / math.max(max - min, 1e-9)
				fill.Size = dim2(q, 0, 1, 0)
				knob.Position = dim2(q, 0, 0.5, 0)
				box.Text = fmt(v)
			end
			local dragging = false
			local function from_x(x)
				local q = math.clamp((x - trk.AbsolutePosition.X) / math.max(trk.AbsoluteSize.X, 1), 0, 1)
				local v = round(min + (max - min) * q)
				if v ~= value then
					value = v
					show(v)
					if p.Callback then p.Callback(v) end
				else
					show(v)
				end
			end
			hit.InputBegan:Connect(function(i)
				if is_press(i) then
					dragging = true
					lock_scroll(true)
					tw(knob, { Size = dim2(0, touch and 22 or 18, 0, touch and 22 or 18) }, 0.15)
					from_x(i.Position.X)
				end
			end)
			track(uis.InputChanged:Connect(function(i) if dragging and is_move(i) then from_x(i.Position.X) end end))
			track(uis.InputEnded:Connect(function(i)
				if dragging and is_press(i) then
					dragging = false
					lock_scroll(false)
					tw(knob, { Size = dim2(0, touch and 18 or 14, 0, touch and 18 or 14) }, 0.15)
				end
			end))
			box.FocusLost:Connect(function()
				local n = tonumber(box.Text)
				if n then
					value = round(math.clamp(n, min, max))
					show(value)
					if p.Callback then p.Callback(value) end
				else
					show(value)
				end
			end)

			local api = { NoSave = p.NoSave or p.nosave }
			function api:get_value() return value end
			function api:set(v)
				value = round(math.clamp(tonumber(v) or min, min, max))
				show(value)
				if p.Callback then task.spawn(p.Callback, value) end
			end
			if p.Premium or p.premium then premium(f) end
			searchable(self, f, name)
			register_element(self, name, api)
			return api
		end

		function section_api:Textbox(p)
			local name = p.name or p.Name or T("ui.textbox")
			local f = make_row(p.Parent or self.elements, ROW, false)
			local box = new("TextBox", { Parent = f, BackgroundTransparency = 1, Position = dim2(0, 12, 0, 0), Size = dim2(1, -24, 1, 0), Text = p.default or "",
				PlaceholderText = p.placeholder or p.Placeholder or name, PlaceholderColor3 = Theme.Muted, TextColor3 = Theme.Text, FontFace = library.font, TextSize = 13,
				TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, ZIndex = 3 })
			local st = f:FindFirstChildOfClass("UIStroke")
			box.Focused:Connect(function() on_theme(function() st.Color = Theme.Accent end) tw(st, { Transparency = 0.3 }, 0.15) end)
			box.FocusLost:Connect(function()
				tw(st, { Transparency = 0.91, Color = WHITE }, 0.15)
				if p.Callback then p.Callback(box.Text) end
			end)
			local api = { NoSave = p.NoSave or p.nosave }
			function api:get_value() return box.Text end
			function api:set(t)
				box.Text = tostring(t)
				if p.Callback then task.spawn(p.Callback, box.Text) end
			end
			if p.Premium or p.premium then premium(f) end
			searchable(self, f, name)
			register_element(self, name, api)
			return api
		end

		function section_api:Dropdown(p)
			local name = p.Name or p.name or T("ui.dropdown")
			local multi = p.multi or p.Multi
			local items = p.items or {}
			local selected
			if multi then selected = table.clone(p.default or {}) else selected = p.default or items[1] or "None" end
			-- p.format traduce lo que se ve; el valor guardado no cambia con el idioma.
			local function display(item)
				if item == "None" then return T("ui.none") end
				return p.format and p.format(item) or tostring(item)
			end

			local b = make_row(p.Parent or self.elements, ROW, true)
			label(b, { Position = dim2(0, 12, 0, 0), Size = dim2(0.5, -12, 1, 0), Text = name, FontFace = library.semibold, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3 })
			local valLbl = label(b, { AnchorPoint = Vector2.new(1, 0), Position = dim2(1, -32, 0, 0), Size = dim2(0.5, -36, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd, TextSize = 12, ZIndex = 3 })
			on_theme(function() valLbl.TextColor3 = Theme.Accent2 end)
			local chev = label(b, { AnchorPoint = Vector2.new(1, 0.5), Position = dim2(1, -12, 0.5, 0), Size = dim2(0, 14, 0, 14), Text = "⌄", TextSize = 14, TextColor3 = Theme.Muted, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 3 })
			local function valstr()
				if not multi then return resolve(display(selected)) end
				if #selected == 0 then return resolve(T("ui.none")) end
				local out = {}
				for _, item in ipairs(selected) do table.insert(out, tostring(resolve(display(item)))) end
				return table.concat(out, ", ")
			end
			local function refresh_row() set_text(valLbl, "Text", dynamic(valstr)) end
			refresh_row()

			local function open()
				local n = #items
				local hasSearch = n > 6
				local itemH = touch and 34 or 30
				local w = math.max(b.AbsoluteSize.X / scale.Scale * 0.6, 210)
				local h = math.min((hasSearch and 40 or 8) + n * (itemH + 4) + 6, 280)
				local panel = open_popup(b, w, math.max(h, 50))
				tw(chev, { Rotation = 180 }, 0.2)
				panel.Destroying:Connect(function() if chev.Parent then tw(chev, { Rotation = 0 }, 0.2) end end)
				local scroller = new("ScrollingFrame", { Parent = panel, BackgroundTransparency = 1, BorderSizePixel = 0, Position = dim2(0, 0, 0, hasSearch and 38 or 4), Size = dim2(1, 0, 1, hasSearch and -42 or -8),
					ScrollBarThickness = 3, ScrollBarImageColor3 = WHITE, ScrollBarImageTransparency = 0.7, CanvasSize = dim2(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 52 })
				list(scroller, 4)
				pad(scroller, 2, 6, 2, 6)
				local btns = {}
				local function paint()
					for _, e in ipairs(btns) do
						local on = multi and table.find(selected, e.item) ~= nil or (not multi and selected == e.item)
						e.check.Visible = on
						e.text.TextColor3 = on and Theme.Text or Theme.Muted
						e.btn.BackgroundTransparency = on and 0.9 or 1
					end
				end
				for i, item in ipairs(items) do
					local ib = new("TextButton", { Parent = scroller, LayoutOrder = i, Size = dim2(1, 0, 0, itemH), BackgroundColor3 = WHITE, BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 52 })
					corner(ib, dim(0, 8))
					local it = label(ib, { Position = dim2(0, 10, 0, 0), Size = dim2(1, -36, 1, 0), Text = display(item), TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 53 })
					local ck = label(ib, { AnchorPoint = Vector2.new(1, 0.5), Position = dim2(1, -10, 0.5, 0), Size = dim2(0, 14, 0, 14), Text = "✓", FontFace = library.bold, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 53 })
					on_theme(function() ck.TextColor3 = Theme.Accent2 end)
					ib.MouseEnter:Connect(function() if not ck.Visible then tw(ib, { BackgroundTransparency = 0.94 }, 0.1) end end)
					ib.MouseLeave:Connect(function() if not ck.Visible then tw(ib, { BackgroundTransparency = 1 }, 0.1) end end)
					table.insert(btns, { btn = ib, text = it, check = ck, item = item })
					ib.Activated:Connect(function()
						if multi then
							local idx = table.find(selected, item)
							if idx then table.remove(selected, idx) else table.insert(selected, item) end
							paint()
						else
							selected = item
							close_popup()
						end
						refresh_row()
						if p.Callback then task.spawn(p.Callback, selected) end
					end)
				end
				paint()
				if hasSearch then
					local sb = new("TextBox", { Parent = panel, Position = dim2(0, 8, 0, 6), Size = dim2(1, -16, 0, 28), BackgroundColor3 = WHITE, BackgroundTransparency = 0.94, Text = "", PlaceholderText = T("ui.search"),
						PlaceholderColor3 = Theme.Muted, TextColor3 = Theme.Text, FontFace = library.font, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, ZIndex = 52 })
					corner(sb, dim(0, 7))
					pad(sb, 0, 8, 0, 8)
					sb:GetPropertyChangedSignal("Text"):Connect(function()
						local q = sb.Text:lower()
						for _, e in ipairs(btns) do e.btn.Visible = q == "" or e.text.Text:lower():find(q, 1, true) ~= nil end
					end)
				end
			end
			b.Activated:Connect(open)

			local api = { NoSave = p.NoSave or p.nosave }
			function api:get_value() return selected end
			function api:set_items(new_items)
				items = new_items or {}
				if multi then
					for i = #selected, 1, -1 do if not table.find(items, selected[i]) then table.remove(selected, i) end end
				elseif not table.find(items, selected) then
					selected = items[1] or "None"
					if p.Callback then task.spawn(p.Callback, selected) end
				end
				refresh_row()
			end
			function api:set(v)
				if multi then selected = type(v) == "table" and table.clone(v) or {} else selected = v end
				refresh_row()
				if p.Callback then task.spawn(p.Callback, selected) end
			end
			if p.Premium or p.premium then premium(b) end
			searchable(self, b, name)
			register_element(self, name, api)
			return api
		end

		function section_api:Colorpicker(p)
			local name = p.Name or p.name or T("ui.colorpicker")
			local color = p.default or rgb(255, 0, 0)
			local h, s, v = color:ToHSV()
			local b = make_row(p.Parent or self.elements, ROW, true)
			label(b, { Position = dim2(0, 12, 0, 0), Size = dim2(1, -60, 1, 0), Text = name, FontFace = library.semibold, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3 })
			local sw = new("Frame", { Parent = b, AnchorPoint = Vector2.new(1, 0.5), Position = dim2(1, -12, 0.5, 0), Size = dim2(0, 30, 0, 18), BackgroundColor3 = color, ZIndex = 3 })
			corner(sw, dim(0, 6))
			new("UIStroke", { Parent = sw, Color = WHITE, Transparency = 0.7 })
			local live = {}
			local function update(fire)
				color = Color3.fromHSV(h, s, v)
				sw.BackgroundColor3 = color
				if live.refresh then live.refresh() end
				if fire and p.Callback then p.Callback(color) end
			end
			b.Activated:Connect(function()
				local panel = open_popup(b, 232, 214)
				local sv = new("TextButton", { Parent = panel, Position = dim2(0, 12, 0, 12), Size = dim2(1, -24, 0, 128), BackgroundColor3 = Color3.fromHSV(h, 1, 1), Text = "", AutoButtonColor = false, ZIndex = 52 })
				corner(sv, dim(0, 8))
				local wl = new("Frame", { Parent = sv, Size = dim2(1, 0, 1, 0), BackgroundColor3 = WHITE, ZIndex = 52 })
				corner(wl, dim(0, 8))
				new("UIGradient", { Parent = wl, Transparency = NumberSequence.new({ kp(0, 0), kp(1, 1) }) })
				local bl = new("Frame", { Parent = sv, Size = dim2(1, 0, 1, 0), BackgroundColor3 = BLACK, ZIndex = 53 })
				corner(bl, dim(0, 8))
				new("UIGradient", { Parent = bl, Rotation = 90, Transparency = NumberSequence.new({ kp(0, 1), kp(1, 0) }) })
				local dot = new("Frame", { Parent = sv, AnchorPoint = Vector2.new(0.5, 0.5), Size = dim2(0, 14, 0, 14), BackgroundTransparency = 1, ZIndex = 54 })
				pill(dot)
				new("UIStroke", { Parent = dot, Color = WHITE, Thickness = 2 })
				local hue = new("TextButton", { Parent = panel, Position = dim2(0, 12, 0, 150), Size = dim2(1, -24, 0, 14), BackgroundColor3 = WHITE, Text = "", AutoButtonColor = false, ZIndex = 52 })
				pill(hue)
				local keys = {}
				for i = 0, 6 do table.insert(keys, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6 % 1, 1, 1))) end
				new("UIGradient", { Parent = hue, Color = ColorSequence.new(keys) })
				local hk = new("Frame", { Parent = hue, AnchorPoint = Vector2.new(0.5, 0.5), Size = dim2(0, 6, 0, 18), BackgroundColor3 = WHITE, ZIndex = 53 })
				pill(hk)
				local hex = new("TextBox", { Parent = panel, Position = dim2(0, 12, 0, 176), Size = dim2(1, -24, 0, 26), BackgroundColor3 = WHITE, BackgroundTransparency = 0.94, Text = "",
					TextColor3 = Theme.Text, FontFace = library.semibold, TextSize = 12, ClearTextOnFocus = false, ZIndex = 52 })
				corner(hex, dim(0, 7))
				function live.refresh()
					if not panel.Parent then live.refresh = nil return end
					sv.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
					dot.Position = dim2(s, 0, 1 - v, 0)
					hk.Position = dim2(h, 0, 0.5, 0)
					hex.Text = "#" .. color:ToHex():upper()
				end
				live.refresh()
				local mode
				local function drag(i)
					if mode == "sv" then
						s = math.clamp((i.Position.X - sv.AbsolutePosition.X) / sv.AbsoluteSize.X, 0, 1)
						v = 1 - math.clamp((i.Position.Y - sv.AbsolutePosition.Y) / sv.AbsoluteSize.Y, 0, 1)
						update(true)
					elseif mode == "hue" then
						h = math.clamp((i.Position.X - hue.AbsolutePosition.X) / hue.AbsoluteSize.X, 0, 0.999)
						update(true)
					end
				end
				sv.InputBegan:Connect(function(i) if is_press(i) then mode = "sv" drag(i) end end)
				hue.InputBegan:Connect(function(i) if is_press(i) then mode = "hue" drag(i) end end)
				local c1 = uis.InputChanged:Connect(function(i) if mode and is_move(i) then drag(i) end end)
				local c2 = uis.InputEnded:Connect(function(i) if is_press(i) then mode = nil end end)
				panel.Destroying:Connect(function() c1:Disconnect() c2:Disconnect() end)
				hex.FocusLost:Connect(function()
					local ok, c = pcall(Color3.fromHex, (hex.Text:gsub("#", "")))
					if ok and c then h, s, v = c:ToHSV() update(true) else live.refresh() end
				end)
			end)
			local api = { _isColor = true, NoSave = p.NoSave or p.nosave }
			function api:get_value() return { R = color.R, G = color.G, B = color.B } end
			function api:set(c)
				if type(c) == "table" then c = Color3.new(c.R or 0, c.G or 0, c.B or 0) end
				if typeof(c) ~= "Color3" then return end
				h, s, v = c:ToHSV()
				update(true)
			end
			if p.Premium or p.premium then premium(b) end
			searchable(self, b, name)
			register_element(self, name, api)
			return api
		end

		function section_api:Keybind(p)
			local name = p.Name or p.name or T("ui.keybind")
			local key = p.default or Enum.KeyCode.Unknown
			local picking = false
			local b = make_row(p.Parent or self.elements, ROW, true)
			label(b, { Position = dim2(0, 12, 0, 0), Size = dim2(1, -120, 1, 0), Text = name, FontFace = library.semibold, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3 })
			local chip = label(b, { AnchorPoint = Vector2.new(1, 0.5), Position = dim2(1, -10, 0.5, 0), Size = dim2(0, 0, 0, 22), AutomaticSize = Enum.AutomaticSize.X, Text = key.Name,
				TextSize = 12, FontFace = library.semibold, TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = 0.92, BackgroundColor3 = WHITE, ZIndex = 3 })
			chip.BackgroundTransparency = 0.92
			corner(chip, dim(0, 6))
			pad(chip, 0, 8, 0, 8)
			b.Activated:Connect(function()
				picking = true
				win._pickingKey = true
				set_text(chip, "Text", T("ui.press_key"))
				chip.TextColor3 = Theme.Accent2
			end)
			track(uis.InputBegan:Connect(function(i)
				if picking and i.UserInputType == Enum.UserInputType.Keyboard then
					picking = false
					task.defer(function() win._pickingKey = false end)
					key = i.KeyCode
					set_text(chip, "Text", key.Name)
					chip.TextColor3 = Theme.Text
					if p.Callback then p.Callback(key) end
				end
			end))
			local api = { NoSave = p.NoSave or p.nosave }
			function api:get_value() return key.Name end
			function api:set(k)
				if type(k) == "string" then
					local ok, e = pcall(function() return Enum.KeyCode[k] end)
					if ok and e then key = e end
				elseif typeof(k) == "EnumItem" then key = k end
				set_text(chip, "Text", key.Name)
				if p.Callback then task.spawn(p.Callback, key) end
			end
			if p.Premium or p.premium then premium(b) end
			searchable(self, b, name)
			register_element(self, name, api)
			return api
		end

		function section_api:Status(p)
			local holder = new("Frame", { Parent = p.Parent or self.elements, Size = dim2(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = nxt() })
			list(holder, 3)
			local t = label(holder, { Size = dim2(1, 0, 0, 18), Text = p.Name or p.name or T("ui.status"), FontFace = library.bold, LayoutOrder = 0 })
			on_theme(function() t.TextColor3 = Theme.Accent2 end)
			local n = 0
			local stat_api = {}
			function stat_api:AddStatus(txt)
				n += 1
				local row = new("Frame", { Parent = holder, Size = dim2(1, 0, 0, 18), BackgroundTransparency = 1, LayoutOrder = n })
				local d = new("Frame", { Parent = row, AnchorPoint = Vector2.new(0, 0.5), Position = dim2(0, 2, 0.5, 0), Size = dim2(0, 5, 0, 5), BackgroundColor3 = WHITE })
				pill(d)
				on_theme(function() d.BackgroundColor3 = Theme.Accent end)
				local l = label(row, { Position = dim2(0, 14, 0, 0), Size = dim2(1, -14, 1, 0), Text = as_text(txt), TextColor3 = Theme.Muted, TextSize = 12, TextTruncate = Enum.TextTruncate.AtEnd })
				return { set = function(a, b2) local val = b2 if type(a) ~= "table" or is_text(a) then val = a end set_text(l, "Text", as_text(val)) end }
			end
			searchable(self, holder, p.Name or p.name or T("ui.status"))
			return stat_api
		end

		function section_api:List(p)
			local list_api = { items = {} }
			local holder = new("Frame", { Parent = p.Parent or self.elements, Size = dim2(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = nxt() })
			list(holder, 4)
			local t = label(holder, { Size = dim2(1, 0, 0, 18), Text = p.Name or p.name or T("ui.list"), FontFace = library.bold, LayoutOrder = -1 })
			on_theme(function() t.TextColor3 = Theme.Accent2 end)
			local function emit()
				if not p.Callback then return end
				local res = {}
				for _, it in ipairs(list_api.items) do table.insert(res, it:GetAttribute("Item")) end
				p.Callback(res)
			end
			function list_api:Add(name)
				local it = make_row(holder, touch and 34 or 30, false)
				it:SetAttribute("Item", name)
				it.LayoutOrder = #list_api.items
				label(it, { Position = dim2(0, 10, 0, 0), Size = dim2(1, -64, 1, 0), Text = as_text(name), TextSize = 12, TextTruncate = Enum.TextTruncate.AtEnd })
				table.insert(list_api.items, it)
				local function swap(dir)
					local idx = table.find(list_api.items, it)
					local other = idx and list_api.items[idx + dir]
					if other then
						list_api.items[idx], list_api.items[idx + dir] = other, it
						it.LayoutOrder, other.LayoutOrder = idx + dir, idx
						emit()
					end
				end
				for i, g in ipairs({ { "▲", -1, -52 }, { "▼", 1, -26 } }) do
					local a = new("TextButton", { Parent = it, AnchorPoint = Vector2.new(0, 0.5), Position = dim2(1, g[3], 0.5, 0), Size = dim2(0, 22, 0, 22), BackgroundColor3 = WHITE, BackgroundTransparency = 0.93,
						Text = g[1], TextSize = 10, TextColor3 = Theme.Muted, FontFace = library.font, AutoButtonColor = false })
					corner(a, dim(0, 6))
					a.Activated:Connect(function() swap(g[2]) end)
				end
				return it
			end
			if p.items then for _, v in ipairs(p.items) do list_api:Add(v) end end
			return list_api
		end

		local function section_shell(col_side, title, ic)
			local col = (tostring(col_side or "left"):lower() == "right") and right_col or left_col
			local card = new("Frame", { Parent = col, Size = dim2(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Theme.Panel, BackgroundTransparency = 0.4, LayoutOrder = nxt(), ZIndex = 3 })
			corner(card, dim(0, 13))
			edge(card, 0.7)
			list(card, 8)
			pad(card, 12, 12, 12, 12)
			local head = new("Frame", { Parent = card, Size = dim2(1, 0, 0, 20), BackgroundTransparency = 1, LayoutOrder = -1 })
			local x = 0
			local accentBar = new("Frame", { Parent = head, AnchorPoint = Vector2.new(0, 0.5), Position = dim2(0, 0, 0.5, 0), Size = dim2(0, 3, 0, 14), BackgroundColor3 = WHITE })
			pill(accentBar)
			accent_gradient(accentBar, 90)
			x = 10
			if ic then
				local io = icon(ic)
				io.Parent = head
				io.AnchorPoint, io.Position, io.Size = Vector2.new(0, 0.5), dim2(0, x, 0.5, 0), dim2(0, 15, 0, 15)
				on_theme(function() icon_color(io, Theme.Accent2) end)
				x += 21
			end
			label(head, { Position = dim2(0, x, 0, 0), Size = dim2(1, -x, 1, 0), Text = title, FontFace = library.bold, TextSize = 14, TextTruncate = Enum.TextTruncate.AtEnd })
			table.insert(tab.cards, card)
			return card
		end

		function tab:Section(sp)
			sp = sp or {}
			local s = setmetatable({ _name = sp.name or sp.Name or T("ui.section") }, { __index = section_api })
			s._id = text_id(s._name)
			local card = section_shell(sp.side, s._name, sp.icon or sp.Icon)
			s.elements, s._card = card, card
			return s
		end

		function tab:ViewportSection(vp_props)
			vp_props = vp_props or {}
			local v = { _name = vp_props.name or vp_props.Name or T("ui.viewport") }
			local height = math.max(tonumber(vp_props.height or vp_props.Height or vp_props.size or vp_props.Size) or 160, 40)
			local card = section_shell(vp_props.side, v._name, vp_props.icon or vp_props.Icon)
			if vp_props.hide_title or vp_props.HideTitle then card:FindFirstChildWhichIsA("Frame").Visible = false end
			local holder = new("Frame", { Parent = card, Size = dim2(1, 0, 0, height), BackgroundColor3 = vp_props.background or BLACK, BackgroundTransparency = vp_props.background and 0 or 0.6, ClipsDescendants = true, LayoutOrder = 1 })
			corner(holder, dim(0, 10))
			local vpf = new("ViewportFrame", { Parent = holder, Size = dim2(1, 0, 1, 0), BackgroundTransparency = 1, Ambient = vp_props.ambient or vp_props.Ambient or rgb(190, 190, 190),
				LightColor = vp_props.light_color or vp_props.LightColor or WHITE, LightDirection = vp_props.light_direction or vp_props.LightDirection or Vector3.new(-1, -1, -1), ZIndex = 3 })
			local world = new("WorldModel", { Parent = vpf })
			local cam = new("Camera", { Parent = vpf, FieldOfView = tonumber(vp_props.fov or vp_props.FOV or vp_props.FieldOfView) or 70 })
			vpf.CurrentCamera = cam
			local placeholder = label(holder, { Size = dim2(1, -20, 1, 0), Position = dim2(0, 10, 0, 0), Text = vp_props.placeholder or T("ui.no_objects"), TextColor3 = Theme.Muted,
				TextSize = 12, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4 })
			local objects = {}
			local orbit = { yaw = math.rad(tonumber(vp_props.yaw) or 35), pitch = math.rad(tonumber(vp_props.pitch) or 20), dist = tonumber(vp_props.distance or vp_props.Distance) or 12, center = vp_props.center or Vector3.zero }
			local function apply_orbit()
				local cp = math.cos(orbit.pitch)
				local dir = Vector3.new(cp * math.sin(orbit.yaw), math.sin(orbit.pitch), cp * math.cos(orbit.yaw))
				cam.CFrame = CFrame.new(orbit.center + dir * orbit.dist, orbit.center)
			end
			apply_orbit()
			local function bounds()
				local lo, hi
				for _, obj in ipairs(objects) do
					if typeof(obj) == "Instance" and obj.Parent then
						local parts = obj:IsA("BasePart") and { obj } or {}
						for _, d in ipairs(obj:GetDescendants()) do if d:IsA("BasePart") then table.insert(parts, d) end end
						for _, part in ipairs(parts) do
							local a, b2 = part.Position - part.Size / 2, part.Position + part.Size / 2
							lo = lo and lo:Min(a) or a
							hi = hi and hi:Max(b2) or b2
						end
					end
				end
				if not lo then return nil end
				return (lo + hi) / 2, hi - lo
			end
			local function refresh_placeholder() placeholder.Visible = #objects == 0 end
			function v:Focus(padding)
				local center, size = bounds()
				if not center then return self end
				local radius = math.max(size.Magnitude / 2, 0.5)
				orbit.center = center
				orbit.dist = (radius / math.max(math.tan(math.rad(cam.FieldOfView / 2)), 0.01)) * (tonumber(padding) or 1.25)
				apply_orbit()
				return self
			end
			v.Fit = v.Focus
			function v:Add(obj, opts)
				opts = opts or {}
				if typeof(obj) == "table" then
					local added = {}
					for _, o in ipairs(obj) do table.insert(added, self:Add(o, opts)) end
					return added
				end
				if typeof(obj) ~= "Instance" then return nil end
				local target = obj
				local clone = opts.clone
				if clone == nil then clone = obj.Parent ~= nil end
				if clone then
					local ok, copy = pcall(function() obj.Archivable = true return obj:Clone() end)
					if ok and copy then target = copy end
				end
				if opts.cframe then
					pcall(function() if target:IsA("Model") then target:PivotTo(opts.cframe) elseif target:IsA("BasePart") then target.CFrame = opts.cframe end end)
				end
				target.Parent = world
				table.insert(objects, target)
				refresh_placeholder()
				if vp_props.auto_focus ~= false and opts.focus ~= false then self:Focus() end
				return target
			end
			v.Insert, v.AddObject = v.Add, v.Add
			function v:AddMany(l, opts) return self:Add(l, opts) end
			function v:Remove(obj)
				for i = #objects, 1, -1 do
					if objects[i] == obj then table.remove(objects, i) pcall(function() obj:Destroy() end) end
				end
				refresh_placeholder()
				return self
			end
			function v:Clear()
				for i = #objects, 1, -1 do local o = objects[i] objects[i] = nil pcall(function() o:Destroy() end) end
				refresh_placeholder()
				return self
			end
			function v:GetObjects() return objects end
			function v:Count() return #objects end
			function v:SetHeight(hh, animate)
				height = math.max(tonumber(hh) or height, 40)
				if animate then tw(holder, { Size = dim2(1, 0, 0, height) }, 0.2) else holder.Size = dim2(1, 0, 0, height) end
				return self
			end
			v.set_height = v.SetHeight
			function v:GetHeight() return height end
			function v:SetCamera(cf, fov)
				if typeof(cf) == "CFrame" then cam.CFrame = cf end
				if tonumber(fov) then cam.FieldOfView = tonumber(fov) end
				return self
			end
			function v:GetCamera() return cam end
			function v:SetDistance(d) orbit.dist = math.max(tonumber(d) or orbit.dist, 0.1) apply_orbit() return self end
			function v:SetAngles(y, pch)
				if tonumber(y) then orbit.yaw = math.rad(y) end
				if tonumber(pch) then orbit.pitch = math.clamp(math.rad(pch), -1.5, 1.5) end
				apply_orbit()
				return self
			end
			function v:SetVisible(st) card.Visible = st and true or false return self end
			local spin
			function v:SetAutoRotate(on, speed)
				speed = tonumber(speed) or 0.6
				if spin then spin:Disconnect() spin = nil end
				if on then spin = track(run_service.RenderStepped:Connect(function(dt) orbit.yaw += speed * dt apply_orbit() end)) end
				return self
			end
			if vp_props.rotatable ~= false then
				local dragging, last
				vpf.InputBegan:Connect(function(i) if is_press(i) then dragging, last = true, i.Position lock_scroll(true) end end)
				track(uis.InputEnded:Connect(function(i) if dragging and is_press(i) then dragging = false lock_scroll(false) end end))
				track(uis.InputChanged:Connect(function(i)
					if dragging and last and is_move(i) then
						local d = i.Position - last
						last = i.Position
						orbit.yaw -= d.X * 0.01
						orbit.pitch = math.clamp(orbit.pitch + d.Y * 0.01, -1.4, 1.4)
						apply_orbit()
					end
				end))
				local hovering = false
				vpf.MouseEnter:Connect(function() hovering = true end)
				vpf.MouseLeave:Connect(function() hovering = false end)
				track(uis.InputChanged:Connect(function(i)
					if hovering and i.UserInputType == Enum.UserInputType.MouseWheel then
						orbit.dist = math.clamp(orbit.dist - i.Position.Z * orbit.dist * 0.12, 0.5, 5000)
						apply_orbit()
					end
				end))
			end
			function v:Destroy()
				if spin then pcall(function() spin:Disconnect() end) end
				self:Clear()
				card:Destroy()
			end
			v.instance, v.viewport, v.holder, v.world, v.camera, v.wrapper = vpf, vpf, holder, world, cam, card
			refresh_placeholder()
			if vp_props.auto_rotate or vp_props.AutoRotate then v:SetAutoRotate(true, vp_props.rotate_speed) end
			if vp_props.objects then v:Add(vp_props.objects) end
			return v
		end
		tab.Viewport = tab.ViewportSection

		return tab
	end

	do
		local st = win:Tab({ name = T("ui.settings_tab"), icon = "lucide:settings-2", _layoutOrder = 999999, _noAutoSelect = true })

		local function set_accent(a)
			Theme.Accent, Theme.Accent2 = rgb(a[1], a[2], a[3]), rgb(a[4], a[5], a[6])
			settings.accent = a
			save_settings()
			apply_theme()
		end

		local look = st:Section({ name = T("ui.look"), side = "left", icon = "lucide:palette" })
		local names = {}
		for _, pr in ipairs(PRESETS) do table.insert(names, pr[1]) end
		local current = "Coxter"
		if settings.accent then
			for _, pr in ipairs(PRESETS) do if table.concat(pr[2], ",") == table.concat(settings.accent, ",") then current = pr[1] end end
		end
		look:Dropdown({ name = T("ui.accent"), items = names, format = function(n) return T("preset." .. n) end, default = current, NoSave = true, Callback = function(n)
			for _, pr in ipairs(PRESETS) do if pr[1] == n then set_accent(pr[2]) end end
		end })
		look:Colorpicker({ name = T("ui.custom_accent"), default = Theme.Accent, NoSave = true, Callback = function(c)
			local h2, s2, v2 = c:ToHSV()
			local c2 = Color3.fromHSV((h2 + 0.05) % 1, s2 * 0.7, math.min(1, v2 + 0.2))
			set_accent({ math.floor(c.R * 255), math.floor(c.G * 255), math.floor(c.B * 255), math.floor(c2.R * 255), math.floor(c2.G * 255), math.floor(c2.B * 255) })
		end })
		look:Slider({ name = T("ui.opacity"), min = 40, max = 100, default = settings.opacity, decimals = 0, NoSave = true, Callback = function(val)
			settings.opacity = val
			main.BackgroundTransparency = 1 - val / 100
			save_settings()
		end })
		look:Toggle({ name = T("ui.blur"), default = settings.blur, NoSave = true, Callback = function(on)
			settings.blur = on
			sync_blur()
			save_settings()
		end })

		local controls = st:Section({ name = T("ui.controls"), side = "right", icon = "lucide:keyboard" })
		controls:Keybind({ name = T("ui.toggle_menu"), default = toggleKey, NoSave = true, Callback = function(k)
			toggleKey = k
			settings.key = k.Name
			update_hint()
			save_settings()
		end })
		controls:Slider({ name = T("ui.scale"), min = 70, max = 130, default = settings.scale, decimals = 0, NoSave = true, Callback = function(val)
			settings.scale = val
			relayout()
			save_settings()
		end })
		controls:Toggle({ name = T("ui.open_button"), default = (settings.openButton == nil) and uis.TouchEnabled or settings.openButton, NoSave = true, Callback = function(on)
			settings.openButton = on
			sync_open_button()
			save_settings()
		end })

		local mobileSection = st:Section({ name = T("ui.mobile"), side = "left", icon = "lucide:smartphone" })
		mobileSection:Label({ name = T("ui.mobile_help") })
		local floats = {}
		local function make_float(name, api)
			local function short()
				local full = tostring(resolve(name))
				local cut = utf8.offset(full, 7)
				return cut and full:sub(1, cut - 1) or full
			end
			local fb = new("TextButton", { Parent = screen, Size = dim2(0, 56, 0, 56), BackgroundColor3 = Theme.Window, BackgroundTransparency = 0.15, Text = "", AutoButtonColor = false, ZIndex = 30,
				Position = dim2(1, -76, 0.3, (function() local n = 0 for _ in pairs(floats) do n += 1 end return n * 64 end)()) })
			pill(fb)
			local st2 = new("UIStroke", { Parent = fb, Thickness = 1.5, Color = WHITE, Transparency = 0.6 })
			local fill = new("Frame", { Parent = fb, Size = dim2(1, 0, 1, 0), BackgroundColor3 = WHITE, BackgroundTransparency = 1, ZIndex = 30 })
			pill(fill)
			accent_gradient(fill, 45)
			local t = label(fb, { Size = dim2(1, -6, 1, 0), Position = dim2(0, 3, 0, 0), Text = dynamic(short), TextSize = 11, FontFace = library.bold, TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true, ZIndex = 31 })
			local function sync()
				fill.BackgroundTransparency = api.enabled and 0 or 1
				t.TextColor3 = api.enabled and Theme.Ink or Theme.Text
				st2.Transparency = api.enabled and 0.2 or 0.6
			end
			api._float = sync
			sync()
			local dragging, moved, start, startPos, press
			track(fb.InputBegan:Connect(function(i) if is_press(i) then press, dragging, moved, start, startPos = i, true, false, i.Position, fb.AbsolutePosition end end))
			track(uis.InputChanged:Connect(function(i)
				if dragging and is_move(i) and same_pointer(press, i) then
					local d = i.Position - start
					if d.Magnitude > OPEN_DRAG_THRESHOLD then moved = true end
					if moved then fb.Position = dim2(0, startPos.X + d.X, 0, startPos.Y + d.Y) end
				end
			end))
			track(uis.InputEnded:Connect(function(i)
				if dragging and is_press(i) and same_pointer(press, i) then
					dragging = false
					if not moved then api:set(not api.enabled) end
				end
			end))
			return { destroy = function() api._float = nil fb:Destroy() end, sync = sync }
		end
		local function refresh_floats(selected)
			for name, e in pairs(floats) do
				if not table.find(selected, name) then e.destroy() floats[name] = nil end
			end
			for _, name in ipairs(selected) do
				if not floats[name] then
					for _, reg in ipairs(win._toggleRegistry) do
						if reg.key == name then floats[name] = make_float(reg.name, reg.api) break end
					end
				end
			end
		end
		local mobileDropdown = mobileSection:Dropdown({ name = T("ui.floating"), multi = true, items = {}, default = {}, Callback = refresh_floats, format = function(key)
			for _, reg in ipairs(win._toggleRegistry) do
				if reg.key == key then return reg.name end
			end
			return key
		end })
		function win:RefreshMobileButtonStates()
			for _, e in pairs(floats) do e.sync() end
		end
		function win:RefreshMobileList()
			local out = {}
			for _, reg in ipairs(win._toggleRegistry) do
				if reg.key:sub(1, 15) ~= "ui.settings_tab" then table.insert(out, reg.key) end
			end
			mobileDropdown:set_items(out)
		end
		win:RefreshMobileList()

		local misc = st:Section({ name = T("ui.misc"), side = "right", icon = "lucide:sliders-horizontal" })
		misc:Button({ name = T("ui.reset"), Callback = function()
			settings.accent, settings.opacity, settings.blur, settings.scale, settings.openButton, settings.openPos = nil, 90, false, 100, nil, nil
			save_settings()
			set_accent(PRESETS[1][2])
			main.BackgroundTransparency = 0.1
			relayout()
			sync_blur()
			sync_open_button()
			library:create_notification({ name = T("ui.reset_done"), duration = 4 })
		end })
		misc:Button({ name = T("ui.close_menu"), Callback = function() win.toggle_menu(false) end })
	end

	relayout()
	main.Visible = true
	scale.Scale = (settings.scale / 100) * 0.9
	tw(scale, { Scale = settings.scale / 100 }, 0.45, Enum.EasingStyle.Back)
	sync_blur()

	if props.discord ~= false then
		task.delay(props.Loading and 4 or 1.2, function() library:discord_prompt(props.discord) end)
	end
	return win
end

function library:discord_prompt(invite)
	invite = type(invite) == "string" and invite or library.discord
	if type(invite) ~= "string" or invite == "" then return end
	if genv.CoxterDiscordShown then return end
	genv.CoxterDiscordShown = true
	local stamp = "coxter_discord_seen.txt"
	local ok, last = pcall(function() return isfile(stamp) and tonumber(readfile(stamp)) end)
	if ok and last and os.time() - last < DISCORD_INTERVAL then return end
	pcall(writefile, stamp, tostring(os.time()))

	local screen = new("ScreenGui", { Parent = ui_parent, Name = "CoxterDiscord", ResetOnSpawn = false, DisplayOrder = 1001, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local shade = new("Frame", { Parent = screen, Size = dim2(1, 0, 1, 0), BackgroundColor3 = BLACK, BackgroundTransparency = 1, BorderSizePixel = 0 })
	local card = new("CanvasGroup", { Parent = screen, AnchorPoint = Vector2.new(0.5, 0.5), Position = dim2(0.5, 0, 0.5, 18), Size = dim2(0, 350, 0, 214),
		BackgroundColor3 = Theme.Window, BackgroundTransparency = 0.04, GroupTransparency = 1 })
	corner(card, dim(0, 16))
	edge(card, 0.5)
	local vp = screen.AbsoluteSize.X > 0 and screen.AbsoluteSize or Vector2.new(800, 600)
	new("UIScale", { Parent = card, Scale = math.min(1, (vp.X - 32) / 350) })
	local glow = new("Frame", { Parent = card, Size = dim2(1, 0, 0, 90), BackgroundColor3 = WHITE, BorderSizePixel = 0 })
	local gg = accent_gradient(glow, 90)
	gg.Transparency = NumberSequence.new({ kp(0, 0.55), kp(1, 1) })
	local badge = new("Frame", { Parent = card, Position = dim2(0, 18, 0, 18), Size = dim2(0, 42, 0, 42), BackgroundColor3 = WHITE })
	corner(badge, dim(0, 12))
	accent_gradient(badge, 45)
	label(badge, { Size = dim2(1, 0, 1, 0), Text = "CH", FontFace = library.bold, TextSize = 15, TextColor3 = Theme.Ink, TextXAlignment = Enum.TextXAlignment.Center })
	label(card, { Position = dim2(0, 72, 0, 18), Size = dim2(1, -110, 0, 22), Text = T("ui.discord_title"), FontFace = library.bold, TextSize = 17 })
	local link = label(card, { Position = dim2(0, 72, 0, 41), Size = dim2(1, -110, 0, 18), Text = (invite:gsub("^https?://", "")), TextSize = 13 })
	on_theme(function() link.TextColor3 = Theme.Accent2 end)
	label(card, { Position = dim2(0, 18, 0, 76), Size = dim2(1, -36, 0, 54), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = Theme.Muted, TextSize = 14,
		Text = T("ui.discord_body") })
	local closeX = new("TextButton", { Parent = card, AnchorPoint = Vector2.new(1, 0), Position = dim2(1, -10, 0, 10), Size = dim2(0, 28, 0, 28), BackgroundTransparency = 1, Text = "×", TextSize = 22,
		TextColor3 = Theme.Muted, FontFace = library.font, AutoButtonColor = false })
	local function button(text, x, w, primary)
		local b = new("TextButton", { Parent = card, AnchorPoint = Vector2.new(0, 1), Position = dim2(0, x, 1, -16), Size = dim2(0, w, 0, 38), AutoButtonColor = false, BackgroundColor3 = WHITE,
			BackgroundTransparency = primary and 0 or 0.93, Text = text, TextColor3 = primary and Theme.Ink or Theme.Text, TextSize = 14, FontFace = library.bold })
		corner(b, dim(0, 10))
		if primary then accent_gradient(b) else edge(b, 0.7) end
		return b
	end
	local copyBtn = button(T("ui.copy_invite"), 18, 200, true)
	local laterBtn = button(T("ui.later"), 228, 104, false)
	local closing = false
	local function close()
		if closing then return end
		closing = true
		tw(shade, { BackgroundTransparency = 1 }, 0.25)
		tw(card, { GroupTransparency = 1, Position = dim2(0.5, 0, 0.5, 18) }, 0.25).Completed:Connect(function() screen:Destroy() end)
	end
	copyBtn.Activated:Connect(function()
		if pcall(setclipboard or toclipboard, invite) then
			set_text(copyBtn, "Text", T("ui.copied"))
			library:create_notification({ name = T("ui.invite_copied"), duration = 3 })
		else
			set_text(copyBtn, "Text", T("ui.copy_failed"))
		end
	end)
	laterBtn.Activated:Connect(close)
	closeX.Activated:Connect(close)
	tw(shade, { BackgroundTransparency = 0.55 }, 0.3)
	tw(card, { GroupTransparency = 0, Position = dim2(0.5, 0, 0.5, 0) }, 0.4, Enum.EasingStyle.Back)
	task.delay(20, close)
end

return library, library
