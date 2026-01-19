local Utils = VES.Utils
local State = VES.ClientState
local Audio = VES.Audio
local Monitors = VES.Monitors
local UI = VES.UI

local playerId = PlayerId()

AddEventHandler('onClientResourceStart', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    SetNuiFocus(false, false)
    SetNuiFocusKeepInput(false)
    SendNUIMessage({ action = 'close' })
end)

local function handleVehicleState(vehicleNetId, stateData, setup)
    local entry = State:Ensure(vehicleNetId, setup)
    if not entry then return end
    State:UpdateStatus(vehicleNetId, stateData)
    Monitors:Update(vehicleNetId)
    Monitors:OnStateUpdated(vehicleNetId, stateData)
    Audio:OnStateUpdated(vehicleNetId, stateData)
end

RegisterNetEvent(VES.Events.client.syncVehicle, function(vehicleNetId, setup, stateData)
    handleVehicleState(vehicleNetId, stateData, setup)
end)

RegisterNetEvent(VES.Events.client.syncState, function(vehicleNetId, stateData)
    handleVehicleState(vehicleNetId, stateData)
end)

RegisterNetEvent(VES.Events.client.removeVehicle, function(vehicleNetId)
    Audio:OnVehicleRemoved(vehicleNetId)
    Monitors:Remove(vehicleNetId)
    State.vehicles[vehicleNetId] = nil
    State.vehicleIndex[vehicleNetId] = nil
end)

RegisterNetEvent(VES.Events.clientSync.syncNearbyVehicles, function(nearbyVehicles)
    local seenVehicles = {}
    
    for netId, vehicleData in pairs(nearbyVehicles) do
        seenVehicles[netId] = true
        handleVehicleState(netId, vehicleData.status, vehicleData.setup)
    end
    for netId, _ in pairs(State.vehicles) do
        if not seenVehicles[netId] then
            local vehicle = Utils.GetVehicleFromNetId(netId)
            if not vehicle or not DoesEntityExist(vehicle) or IsEntityDead(vehicle) then
                Audio:OnVehicleRemoved(netId)
                Monitors:Remove(netId)
                State.vehicles[netId] = nil
                State.vehicleIndex[netId] = nil
            end
        end
    end
end)

RegisterNetEvent(VES.Events.client.notify, function(data)
    Utils.Notify(data)
end)

RegisterNetEvent(VES.Events.client.debug, function(data)
    if Config.Debug then
        print(json.encode(data, { indent = true }))
    end
end)

RegisterCommand('vesdebug', function()
    Config.Debug = not Config.Debug
    Utils.Notify({ description = ('Debug mode %s'):format(Config.Debug and 'enabled' or 'disabled') })
end, false)

Citizen.CreateThread(function()
    while true do
        State:Cleanup()
        Wait(5000)
    end
end)

exports('GetVehicleState', function(vehicleNetId)
    return State:Get(vehicleNetId)
end)

exports('GetCurrentVehicle', function()
    return State:GetCurrent()
end)

exports('OpenUi', function(vehicleNetId)
    UI:Open(vehicleNetId)
end)