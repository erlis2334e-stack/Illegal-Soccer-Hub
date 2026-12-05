-- Illegal Soccer Hub - loader remoto sin paneles de diagnóstico
local URL = "https://raw.githubusercontent.com/erlis2334e-stack/Illegal-Soccer-Hub/repair/restore-hub-startup-2026-12-04/illegalsoccer_hub.lua?v=20261204-10"

local downloadOk, source = pcall(function()
	return game:HttpGet(URL)
end)
if not downloadOk or type(source) ~= "string" or #source < 1000 then
	warn("[Illegal Soccer Hub] No se pudo descargar el archivo principal: " .. tostring(source))
	return
end

local compileCallOk, chunk, compileError = pcall(loadstring, source)
if not compileCallOk or type(chunk) ~= "function" then
	warn("[Illegal Soccer Hub] Error al compilar el archivo principal: " .. tostring(compileError or chunk))
	return
end

local function traceError(err)
	local message = tostring(err)
	local dbg = debug
	if type(dbg) == "table" and type(dbg.traceback) == "function" then
		return dbg.traceback(message, 2)
	end
	return message
end

local runOk, runError = xpcall(chunk, traceError)
if not runOk then
	warn("[Illegal Soccer Hub] Error al ejecutar el archivo principal: " .. tostring(runError))
end
