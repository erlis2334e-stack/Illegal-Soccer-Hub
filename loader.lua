-- Illegal Soccer Hub remote loader (sin paneles de diagnóstico)
local URL = "https://raw.githubusercontent.com/erlis2334e-stack/Illegal-Soccer-Hub/main/illegalsoccer_hub.lua?v=20261204-8"

local ok, source = pcall(function()
    return game:HttpGet(URL)
end)

if not ok or type(source) ~= "string" or source == "" then
    warn("[Illegal Soccer Hub] No se pudo descargar el script principal: " .. tostring(source))
    return
end

local compileOk, chunk = pcall(loadstring, source)
if not compileOk or type(chunk) ~= "function" then
    warn("[Illegal Soccer Hub] No se pudo compilar el script: " .. tostring(chunk))
    return
end

local runOk, runError = pcall(chunk)
if not runOk then
    warn("[Illegal Soccer Hub] Error al ejecutar el script: " .. tostring(runError))
end
