local State = VES.ClientState
local Utils = VES.Utils

local UI = {
    isOpen = false,
    focus = false,
    currentVehicle = nil,
    ready = false
}

local messageQueue = {}

local function flushQueue()
    if #messageQueue == 0 then return end
    for i = 1, #messageQueue do
        SendNUIMessage(messageQueue[i])
    end
    messageQueue = {}
end

local function sendMessage(payload)
    if UI.ready then
        SendNUIMessage(payload)
    else
        messageQueue[#messageQueue + 1] = payload
    end
end

local function setNui(state, payload)
    UI.isOpen = state
    UI.focus = state
    SetNuiFocus(state, state)
    SetNuiFocusKeepInput(state)
    sendMessage(payload)
end
CreateThread(function()
    Wait(0)
    UI:Close(true)
end)

RegisterNUICallback('ves:ready', function(_, cb)
    UI.ready = true
    flushQueue()
    cb(true)
end)


function UI:Open(vehicleNetId)
    self.currentVehicle = vehicleNetId
    local state = State:Get(vehicleNetId)
    if not state then 
        return 
    end
    local payload = {
        action = 'open',
        state = state.status,
        queue = state.status.queue,
        vehicle = vehicleNetId,
        setup = state.setup
    }
    setNui(true, payload)
end

function UI:Close(force)
    if self.focus then
        SetNuiFocus(false, false)
        SetNuiFocusKeepInput(false)
        self.focus = false
    end
    if not force and not self.isOpen then
        sendMessage({ action = 'close' })
        return
    end
    self.isOpen = false
    self.currentVehicle = nil
    sendMessage({ action = 'close' })
end

RegisterNUICallback('ves:close', function(_, cb)
    UI:Close()
    cb(true)
end)

local lastEnqueueTime = 0
local lastEnqueueUrl = nil
RegisterNUICallback('ves:enqueue', function(data, cb)
    local vehicleNetId = UI.currentVehicle
    if not vehicleNetId then return cb(false) end
    
    local url = data.url
    if not url or url == '' then return cb(false) end
    
    local now = GetGameTimer()
    if url == lastEnqueueUrl and (now - lastEnqueueTime) < 1500 then
        return cb(false)
    end
    lastEnqueueTime = now
    lastEnqueueUrl = url
    
    if not Utils.IsUrlAllowed(url) or not Utils.CanUseMedia(url) then
        Utils.Notify({ type = 'error', description = VES.Locale('invalidUrl') })
        return cb(false)
    end
    TriggerServerEvent(VES.Events.server.enqueue, vehicleNetId, url, data.label)
    cb(true)
end)

RegisterNUICallback('ves:play', function(_, cb)
    if not UI.currentVehicle then return cb(false) end
    TriggerServerEvent(VES.Events.server.play, UI.currentVehicle)
    cb(true)
end)

RegisterNUICallback('ves:pause', function(_, cb)
    if not UI.currentVehicle then return cb(false) end
    TriggerServerEvent(VES.Events.server.pause, UI.currentVehicle)
    cb(true)
end)

RegisterNUICallback('ves:stop', function(_, cb)
    if not UI.currentVehicle then return cb(false) end
    TriggerServerEvent(VES.Events.server.stop, UI.currentVehicle)
    cb(true)
end)

RegisterNUICallback('ves:seek', function(data, cb)
    if not UI.currentVehicle then return cb(false) end
    TriggerServerEvent(VES.Events.server.seek, UI.currentVehicle, data.position)
    cb(true)
end)

RegisterNUICallback('ves:removeQueue', function(data, cb)
    if not UI.currentVehicle then return cb(false) end
    TriggerServerEvent(VES.Events.server.removeQueue, UI.currentVehicle, data.index)
    cb(true)
end)

RegisterNUICallback('ves:requestControl', function(_, cb)
    if not UI.currentVehicle then return cb(false) end
    TriggerServerEvent(VES.Events.server.requestUse, UI.currentVehicle)
    cb(true)
end)

RegisterNUICallback('ves:releaseControl', function(_, cb)
    if not UI.currentVehicle then return cb(false) end
    TriggerServerEvent(VES.Events.server.releaseUse, UI.currentVehicle)
    cb(true)
end)

RegisterNUICallback('ves:setVolume', function(data, cb)
    if not UI.currentVehicle then return cb(false) end
    local volume = data.volume or 1.0
    TriggerServerEvent(VES.Events.server.setVolume, UI.currentVehicle, volume)
    cb(true)
end)

RegisterNUICallback('ves:skip', function(_, cb)
    if not UI.currentVehicle then return cb(false) end
    TriggerServerEvent(VES.Events.server.skip, UI.currentVehicle)
    cb(true)
end)

RegisterNUICallback('ves:previous', function(_, cb)
    if not UI.currentVehicle then return cb(false) end
    TriggerServerEvent(VES.Events.server.previous, UI.currentVehicle)
    cb(true)
end)

RegisterNUICallback('ves:debug', function(data, cb)
    if not Config.Debug then return cb(false) end
    TriggerServerEvent(VES.Events.server.debug, data)
    cb(true)
end)

RegisterCommand(Config.Interaction.command, function()
    local vehicle = GetVehiclePedIsIn(PlayerPedId(), false)
    if vehicle == 0 then
        Utils.Notify({ type = 'error', description = VES.Locale('noVehicle') })
        return
    end
    local netId = NetworkGetNetworkIdFromEntity(vehicle)
    if netId == 0 then
        Utils.Notify({ type = 'error', description = VES.Locale('vehicleNotNetworked') })
        return
    end
    
    lib.callback('ves:callback:hasVESInstalled', false, function(hasVES)
        if not hasVES then
            Utils.Notify({ 
                type = 'error', 
                description = 'Dieses Fahrzeug hat kein VES-System installiert!' 
            })
            return
        end
        TriggerServerEvent(VES.Events.server.requestState, netId)
    end, netId)
end)

if Config.Interaction.openKey then
    RegisterKeyMapping(Config.Interaction.command, 'Open vehicle entertainment system', 'keyboard', Config.Interaction.openKey)
end

RegisterNetEvent(VES.Events.client.openUi, function(vehicleNetId)
    UI:Open(vehicleNetId)
end)

RegisterNetEvent(VES.Events.client.closeUi, function()
    UI:Close()
end)

RegisterNetEvent(VES.Events.client.notify, function(data)
    Utils.Notify(data)
end)

RegisterNetEvent(VES.Events.client.syncState, function(vehicleNetId, data)
    local state = State:Ensure(vehicleNetId)
    if not state then return end
    State:UpdateStatus(vehicleNetId, data)
    if UI.currentVehicle == vehicleNetId and UI.isOpen then
        sendMessage({ action = 'state', state = data })
    end
end)

RegisterNetEvent(VES.Events.client.syncVehicle, function(vehicleNetId, setup, stateData)
    local entry = State:Ensure(vehicleNetId, setup)
    if not entry then 
        return 
    end
    State:UpdateStatus(vehicleNetId, stateData)
    sendMessage({ action = 'syncVehicle', vehicle = vehicleNetId, setup = setup, state = stateData })
end)

RegisterNetEvent(VES.Events.client.removeVehicle, function(vehicleNetId)
    State.vehicles[vehicleNetId] = nil
    sendMessage({ action = 'removeVehicle', vehicle = vehicleNetId })
end)

VES.UI = UI
return UI