-- Illegal Soccer Hub - Loader con diagnostico visual independiente
local Players = game:GetService("Players")
local gui, label

local function setStatus(message, isError)
    local ok = pcall(function()
        local player = Players.LocalPlayer
        assert(player, "Players.LocalPlayer no disponible")
        local playerGui = player:WaitForChild("PlayerGui", 10)
        assert(playerGui, "No se encontro PlayerGui")
        if not gui or not gui.Parent then
            local previous = playerGui:FindFirstChild("IllegalSoccerLoaderDiagnostic")
            if previous then previous:Destroy() end
            gui = Instance.new("ScreenGui")
            gui.Name = "IllegalSoccerLoaderDiagnostic"
            gui.ResetOnSpawn = false
            gui.DisplayOrder = 1000000
            gui.Parent = playerGui
            local frame = Instance.new("Frame")
            frame.Name = "Panel"
            frame.Size = UDim2.new(0.92, 0, 0, 176)
            frame.Position = UDim2.new(0.04, 0, 0.05, 0)
            frame.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
            frame.BorderSizePixel = 0
            frame.Parent = gui
            local corner = Instance.new("UICorner")
            corner.CornerRadius = UDim.new(0, 10)
            corner.Parent = frame
            label = Instance.new("TextLabel")
            label.Name = "Status"
            label.Size = UDim2.new(1, -20, 1, -20)
            label.Position = UDim2.fromOffset(10, 10)
            label.BackgroundTransparency = 1
            label.TextColor3 = Color3.fromRGB(225, 235, 250)
            label.TextSize = 14
            label.Font = Enum.Font.Gotham
            label.TextWrapped = true
            label.TextXAlignment = Enum.TextXAlignment.Left
            label.TextYAlignment = Enum.TextYAlignment.Top
            label.Parent = frame
        end
        label.Text = "ILLEGAL SOCCER HUB\n" .. tostring(message)
        label.TextColor3 = isError and Color3.fromRGB(255, 115, 115) or Color3.fromRGB(130, 235, 170)
    end)
    if not ok then warn("[Illegal Soccer Hub] No se pudo actualizar el panel: " .. tostring(message)) end
end

local function traceback(err)
    local message = tostring(err)
    local dbg = debug
    if type(dbg) == "table" and type(dbg.traceback) == "function" then
        return dbg.traceback(message, 2)
    end
    return message
end

setStatus("1/4 - Descargando el archivo principal...")
local URL = "https://raw.githubusercontent.com/erlis2334e-stack/Illegal-Soccer-Hub/main/illegalsoccer_hub.lua?v=20261204-2"
local downloadOk, source = pcall(function()
    return game:HttpGet(URL)
end)

if not downloadOk then
    setStatus("ERROR DE DESCARGA\n" .. tostring(source), true)
    return
end
if type(source) ~= "string" or #source == 0 then
    setStatus("ERROR DE DESCARGA\nLa respuesta no contiene codigo Lua.", true)
    return
end

setStatus("2/4 - Descarga correcta (" .. #source .. " caracteres). Compilando...")
local compileCallOk, chunk, compileError = pcall(loadstring, source)
if not compileCallOk then
    setStatus("ERROR AL LLAMAR loadstring\n" .. tostring(chunk), true)
    return
end
if type(chunk) ~= "function" then
    setStatus("ERROR DE COMPILACION\n" .. tostring(compileError or chunk or "El ejecutor devolvio nil sin mensaje."), true)
    return
end

setStatus("3/4 - Compilacion correcta. Ejecutando...")
local runOk, runError = xpcall(chunk, traceback)
if not runOk then
    setStatus("ERROR DE EJECUCION\n" .. tostring(runError), true)
    return
end

setStatus("4/4 - El archivo principal finalizo sin error no controlado. Si no aparece el menu, revisa el diagnostico interno.")
task.delay(20, function()
    pcall(function() if gui and gui.Parent then gui:Destroy() end end)
end)
