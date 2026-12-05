-- Coxter Hub - remote loader
-- ===== CONFIGURACIÓN =====
local URL = "https://raw.githubusercontent.com/erlis2334e-stack/Illegal-Soccer-Hub/main/illegalsoccer_hub.lua?v=20261205-1500"
local MIN_SIZE = 1000

if getgenv().CoxterLoader then return end
getgenv().CoxterLoader = true

local function traceError(err)
	local message = tostring(err)
	local dbg = debug
	if type(dbg) == "table" and type(dbg.traceback) == "function" then
		return dbg.traceback(message, 2)
	end
	return message
end

local function load()
	local downloadOk, source = pcall(function()
		return game:HttpGet(URL)
	end)
	if not downloadOk or type(source) ~= "string" or #source < MIN_SIZE then
		warn("[Coxter Hub] No se pudo descargar el archivo principal: " .. tostring(source))
		return
	end

	local compileCallOk, chunk, compileError = pcall(loadstring, source)
	if not compileCallOk or type(chunk) ~= "function" then
		warn("[Coxter Hub] Error al compilar el archivo principal: " .. tostring(compileError or chunk))
		return
	end

	local runOk, runError = xpcall(chunk, traceError)
	if not runOk then
		warn("[Coxter Hub] Error al ejecutar el archivo principal: " .. tostring(runError))
	end
end

pcall(load)

-- ===== CLEANUP =====
getgenv().CoxterLoader = nil
