local State = VES.ClientState
local Utils = VES.Utils

local encode = json.encode

local Monitors = {
    handles = {}
}

local function send(handle, payload)
    if not handle then return end
    SendDuiMessage(handle, encode(payload))
end

local function ensureMonitor(vehicleNetId, monitorIndex, config)
    Monitors.handles[vehicleNetId] = Monitors.handles[vehicleNetId] or {}
    if Monitors.handles[vehicleNetId][monitorIndex] then
        return Monitors.handles[vehicleNetId][monitorIndex]
    end

    local vehicle = Utils.GetVehicleFromNetId(vehicleNetId)
    if not vehicle then return nil end

    local resolution = config.resolution or Config.Monitor.defaultResolution
    local width = resolution.width or 1024
    local height = resolution.height or 1024
    local handle = CreateDui('nui://ves/html/player.html', width, height)
    local duiObject = GetDuiHandle(handle)
    local txd = CreateRuntimeTxd(('ves_%d'):format(vehicleNetId))
    local txn = CreateRuntimeTextureFromDuiHandle(txd, ('ves_monitor_%d'):format(monitorIndex), duiObject)

    Monitors.handles[vehicleNetId][monitorIndex] = {
        handle = handle,
        dui = duiObject,
        txd = txd,
        txn = txn,
        config = config,
        vehicle = vehicle,
        index = monitorIndex
    }

    send(handle, {
        action = 'init',
        kind = 'monitor',
        index = monitorIndex,
        monitor = {
            type = config.type or VES.MonitorTypes.Dui,
            rotation = config.rotation,
            staticTexture = config.staticTexture
        }
    })

    return Monitors.handles[vehicleNetId][monitorIndex]
end

local function applyMonitorTexture(handleData)
    if not handleData then return end
    local monitorConfig = handleData.config
    if monitorConfig.type == VES.MonitorTypes.Static then
        local texture = monitorConfig.staticTexture or 'nui://ves/html/static.png'
        send(handleData.handle, { action = 'setStatic', texture = texture })
    else
        send(handleData.handle, { action = 'setVideo' })
    end
    if monitorConfig.txd and monitorConfig.texture then
        AddReplaceTexture(monitorConfig.txd, monitorConfig.texture, handleData.txd, ('ves_monitor_%d'):format(handleData.index))
    end
end

function Monitors:Update(vehicleNetId)
    local entry = State:Get(vehicleNetId)
    if not entry then return end
    for index, monitor in ipairs(entry.setup.monitors or {}) do
        local handleData = ensureMonitor(vehicleNetId, index, monitor)
        if handleData then
            applyMonitorTexture(handleData)
        end
    end
end

function Monitors:OnStateUpdated(vehicleNetId, state)
    local handles = Monitors.handles[vehicleNetId]
    if not handles then return end
    for _, data in pairs(handles) do
        if data.config.type ~= VES.MonitorTypes.Static then
            if state.state == VES.States.Playing and state.current then
                send(data.handle, { action = 'play', media = state.current })
            elseif state.state == VES.States.Paused then
                send(data.handle, { action = 'pause' })
            else
                send(data.handle, { action = 'stop' })
            end
        end
    end
end

function Monitors:Remove(vehicleNetId)
    if not Monitors.handles[vehicleNetId] then return end
    for _, handle in pairs(Monitors.handles[vehicleNetId]) do
        if handle and handle.handle then
            send(handle.handle, { action = 'stop' })
            DestroyDui(handle.handle)
        end
    end
    Monitors.handles[vehicleNetId] = nil
end

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for netId, handles in pairs(Monitors.handles) do
        for _, handle in pairs(handles) do
            if handle and handle.handle then
                DestroyDui(handle.handle)
            end
        end
    end
end)

VES.Monitors = Monitors
return Monitors