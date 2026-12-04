-- Illegal Soccer Hub - loader directo, sin paneles de diagnóstico
local URL = "https://raw.githubusercontent.com/erlis2334e-stack/Illegal-Soccer-Hub/main/illegalsoccer_hub.lua?v=20261204-9"
local source = game:HttpGet(URL)
assert(type(source) == "string" and #source > 1000, "Eze Hub: descarga vacía o incompleta")
local chunk, compileError = loadstring(source)
assert(type(chunk) == "function", "Eze Hub: error de compilación: " .. tostring(compileError))
chunk()
