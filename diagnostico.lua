-- Eze Hub - Diagnostico externo
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local gui = Instance.new("ScreenGui")
gui.Name = "EzeHubExternalDiagnostic"
gui.ResetOnSpawn = false
gui.DisplayOrder = 1000000
gui.Parent = pg
local label = Instance.new("TextLabel")
label.Size = UDim2.new(0.92, 0, 0, 100)
label.Position = UDim2.new(0.04, 0, 0.06, 0)
label.BackgroundColor3 = Color3.fromRGB(25, 28, 38)
label.TextColor3 = Color3.new(1, 1, 1)
label.TextWrapped = true
label.TextSize = 16
label.Font = Enum.Font.GothamBold
label.Parent = gui
local function status(s)
    label.Text = "EZE HUB DIAGNOSTICO\n" .. tostring(s)
end
status("1/4: el diagnostico se ejecuto. Descargando el archivo principal...")
local url = "https://raw.githubusercontent.com/erlis2334e-stack/Illegal-Soccer-Hub/main/illegalsoccer_hub.lua?diagnostic=1"
local ok, source = pcall(function()
    return game:HttpGet(url)
end)
if not ok then
    status("ERROR AL DESCARGAR:\n" .. tostring(source))
    return
end
if type(source) ~= "string" or #source < 1000 then
    status("DESCARGA VACIA O INCOMPLETA. Tipo: " .. typeof(source) .. " | Caracteres: " .. tostring(#(source or "")))
    return
end
status("2/4: descarga correcta (" .. #source .. " caracteres). Comprobando sintaxis...")
local compileOk, chunk, compileErr = pcall(function()
    return loadstring(source)
end)
if not compileOk then
    status("ERROR AL LLAMAR loadstring:\n" .. tostring(chunk))
    return
end
if type(chunk) ~= "function" then
    status("ERROR DE COMPILACION:\n" .. tostring(compileErr or chunk or "Delta devolvio nil sin detalle"))
    return
end
status("3/4: sintaxis correcta. Ejecutando el hub...")
local runOk, runErr = pcall(chunk)
if not runOk then
    status("ERROR DURANTE EJECUCION:\n" .. tostring(runErr))
    return
end
status("4/4: el archivo principal termino de ejecutarse. Si no ves el menu, revisaremos la biblioteca UI.")
