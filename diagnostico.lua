-- Illegal Soccer Hub - Limpieza de paneles antiguos.
-- Este archivo ya no ejecuta ni muestra diagnosticos.
pcall(function()
    local player = game:GetService("Players").LocalPlayer
    local gui = player and player:FindFirstChildOfClass("PlayerGui")
    if not gui then return end
    for _, name in ipairs({
        "EzeHubDiagnostic",
        "EzeHubExternalDiagnostic",
        "IllegalSoccerLoaderDiagnostic"
    }) do
        local old = gui:FindFirstChild(name)
        if old then old:Destroy() end
    end
end)
