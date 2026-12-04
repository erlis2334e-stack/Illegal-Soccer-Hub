-- Illegal Soccer Hub - Loader limpio
-- Cierra paneles de diagnóstico antiguos antes de iniciar el hub.
pcall(function()
    local player = game:GetService("Players").LocalPlayer
    local gui = player and player:FindFirstChildOfClass("PlayerGui")
    if gui then
        for _, name in ipairs({
            "EzeHubDiagnostic",
            "EzeHubExternalDiagnostic",
            "IllegalSoccerLoaderDiagnostic"
        }) do
            local old = gui:FindFirstChild(name)
            if old then old:Destroy() end
        end
    end
end)

local URL = "https://raw.githubusercontent.com/erlis2334e-stack/Illegal-Soccer-Hub/main/illegalsoccer_hub.lua?v=20261204-5"
local source = game:HttpGet(URL)
local chunk, compileError = loadstring(source)
assert(type(chunk) == "function", tostring(compileError or "No se pudo compilar el hub"))
chunk()
