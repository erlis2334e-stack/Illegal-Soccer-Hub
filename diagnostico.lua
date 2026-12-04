-- Illegal Soccer Hub - Diagnostico externo independiente de la biblioteca UI
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local playerGui = player and player:WaitForChild("PlayerGui", 10)
if not playerGui then
    warn("[Illegal Soccer Hub] No se encontro PlayerGui para el diagnostico.")
    return
end

local previous = playerGui:FindFirstChild("EzeHubExternalDiagnostic")
if previous then previous:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "EzeHubExternalDiagnostic"
gui.ResetOnSpawn = false
gui.DisplayOrder = 1000000
gui.Parent = playerGui

local frame = Instance.new("Frame")
frame.Size = UDim2.new(0.92, 0, 0, 190)
frame.Position = UDim2.new(0.04, 0, 0.05, 0)
frame.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
frame.BorderSizePixel = 0
frame.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = frame

local label = Instance.new("TextLabel")
label.Size = UDim2.new(1, -20, 1, -20)
label.Position = UDim2.fromOffset(10, 10)
label.BackgroundTransparency = 1
label.TextColor3 = Color3.fromRGB(225, 235, 250)
label.TextWrapped = true
label.TextYAlignment = Enum.TextYAlignment.Top
label.TextXAlignment = Enum.TextXAlignment.Left
label.TextSize = 14
label.Font = Enum.Font.Gotham
label.Parent = frame

local function status(message, isError)
    label.Text = "ILLEGAL SOCCER HUB - DIAGNOSTICO\n" .. tostring(message)
    label.TextColor3 = isError and Color3.fromRGB(255, 115, 115) or Color3.fromRGB(130, 235, 170)
end

local function traceback(err)
    local message = tostring(err)
    local dbg = debug
    if type(dbg) == "table" and type(dbg.traceback) == "function" then
        return dbg.traceback(message, 2)
    end
    return message
end

status("1/4 - Descargando el archivo principal...")
local url = "https://raw.githubusercontent.com/erlis2334e-stack/Illegal-Soccer-Hub/main/illegalsoccer_hub.lua"
local downloadOk, source = pcall(function()
    return game:HttpGet(url)
end)
if not downloadOk then
    status("ERROR DE DESCARGA\n" .. tostring(source), true)
    return
end
if type(source) ~= "string" or #source < 1000 then
    status("DESCARGA VACIA O INCOMPLETA\nTipo: " .. typeof(source) .. " | Caracteres: " .. tostring(source and #source or 0), true)
    return
end

status("2/4 - Descarga correcta (" .. #source .. " caracteres). Compilando...")
local compileCallOk, chunk, compileError = pcall(loadstring, source)
if not compileCallOk then
    status("ERROR AL LLAMAR loadstring\n" .. tostring(chunk), true)
    return
end
if type(chunk) ~= "function" then
    status("ERROR DE COMPILACION\n" .. tostring(compileError or chunk or "El ejecutor devolvio nil sin mensaje."), true)
    return
end

status("3/4 - Sintaxis aceptada. Ejecutando...")
local runOk, runError = xpcall(chunk, traceback)
if not runOk then
    status("ERROR DE EJECUCION\n" .. tostring(runError), true)
    return
end

status("4/4 - El archivo principal termino sin error no controlado. El panel se cerrara en 30 segundos.")
task.delay(30, function()
    pcall(function() if gui and gui.Parent then gui:Destroy() end end)
end)
