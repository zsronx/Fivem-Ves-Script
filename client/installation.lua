local Installation = {}

function Installation.CheckVehicleHasVES(netId, callback)
    lib.callback('ves:callback:hasVESInstalled', false, function(hasVES)
        callback(hasVES)
    end, netId)
end

RegisterNetEvent('ves:client:tryInstall', function()
    local playerPed = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(playerPed, false)
    
    if not vehicle or vehicle == 0 then
        local coords = GetEntityCoords(playerPed)
        vehicle = GetClosestVehicle(coords.x, coords.y, coords.z, 5.0, 0, 71)
    end
    
    if not vehicle or vehicle == 0 then
        lib.notify({
            type = 'error',
            description = Config:GetLocale('noVehicleNearby')
        })
        return
    end
    
    local coords = GetEntityCoords(playerPed)
    local vehicleCoords = GetEntityCoords(vehicle)
    local distance = #(coords - vehicleCoords)
    
    if distance > 5.0 then
        lib.notify({
            type = 'error',
            description = Config:GetLocale('tooFarFromVehicle')
        })
        return
    end
    
    local netId = NetworkGetNetworkIdFromEntity(vehicle)
    if not netId or netId == 0 then
        lib.notify({
            type = 'error',
            description = Config:GetLocale('vehicleNotSynced')
        })
        return
    end
    
    if lib.progressBar({
        duration = 5000,
        label = Config:GetLocale('installing'),
        useWhileDead = false,
        canCancel = true,
        disable = {
            car = true,
            move = true,
            combat = true
        },
        anim = {
            dict = 'mini@repair',
            clip = 'fixing_a_player'
        }
    }) then
        TriggerServerEvent('ves:server:installVES', netId, nil)
    else
        lib.notify({
            type = 'error',
            description = Config:GetLocale('installationCancelled')
        })
    end
end)

RegisterNetEvent('ves:client:tryUninstall', function()
    local playerPed = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(playerPed, false)
    
    if not vehicle or vehicle == 0 then
        local coords = GetEntityCoords(playerPed)
        vehicle = GetClosestVehicle(coords.x, coords.y, coords.z, 5.0, 0, 71)
    end
    
    if not vehicle or vehicle == 0 then
        lib.notify({
            type = 'error',
            description = Config:GetLocale('noVehicleNearby')
        })
        return
    end
    
    local coords = GetEntityCoords(playerPed)
    local vehicleCoords = GetEntityCoords(vehicle)
    local distance = #(coords - vehicleCoords)
    
    if distance > 5.0 then
        lib.notify({
            type = 'error',
            description = Config:GetLocale('tooFarFromVehicle')
        })
        return
    end
    
    local netId = NetworkGetNetworkIdFromEntity(vehicle)
    if not netId or netId == 0 then
        lib.notify({
            type = 'error',
            description = Config:GetLocale('vehicleNotSynced')
        })
        return
    end
    
    if lib.progressBar({
        duration = 5000,
        label = Config:GetLocale('removing'),
        useWhileDead = false,
        canCancel = true,
        disable = {
            car = true,
            move = true,
            combat = true
        },
        anim = {
            dict = 'mini@repair',
            clip = 'fixing_a_player'
        }
    }) then
        TriggerServerEvent('ves:server:uninstallVES', netId, nil)
    else
        lib.notify({
            type = 'error',
            description = Config:GetLocale('removalCancelled')
        })
    end
end)

exports('useVESKit', function(data, slot)
    local playerPed = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(playerPed, false)
    
    if not vehicle or vehicle == 0 then
        local coords = GetEntityCoords(playerPed)
        vehicle = GetClosestVehicle(coords.x, coords.y, coords.z, 5.0, 0, 71)
    end
    
    if not vehicle or vehicle == 0 then
        lib.notify({
            type = 'error',
            description = Config:GetLocale('noVehicleNearby')
        })
        return
    end
    
    local coords = GetEntityCoords(playerPed)
    local vehicleCoords = GetEntityCoords(vehicle)
    local distance = #(coords - vehicleCoords)
    
    if distance > 5.0 then
        lib.notify({
            type = 'error',
            description = Config:GetLocale('tooFarFromVehicle')
        })
        return
    end
    
    local netId = NetworkGetNetworkIdFromEntity(vehicle)
    if not netId or netId == 0 then
        lib.notify({
            type = 'error',
            description = Config:GetLocale('vehicleNotSynced')
        })
        return
    end
    
    if lib.progressBar({
        duration = 5000,
        label = Config:GetLocale('installing'),
        useWhileDead = false,
        canCancel = true,
        disable = {
            car = true,
            move = true,
            combat = true
        },
        anim = {
            dict = 'mini@repair',
            clip = 'fixing_a_player'
        }
    }) then
        TriggerServerEvent('ves:server:installVES', netId, slot.slot)
    else
        lib.notify({
            type = 'error',
            description = Config:GetLocale('installationCancelled')
        })
    end
end)

exports('useVESRemovalKit', function(data, slot)
    local playerPed = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(playerPed, false)
    
    if not vehicle or vehicle == 0 then
        local coords = GetEntityCoords(playerPed)
        vehicle = GetClosestVehicle(coords.x, coords.y, coords.z, 5.0, 0, 71)
    end
    
    if not vehicle or vehicle == 0 then
        lib.notify({
            type = 'error',
            description = Config:GetLocale('noVehicleNearby')
        })
        return
    end
    
    local coords = GetEntityCoords(playerPed)
    local vehicleCoords = GetEntityCoords(vehicle)
    local distance = #(coords - vehicleCoords)
    
    if distance > 5.0 then
        lib.notify({
            type = 'error',
            description = Config:GetLocale('tooFarFromVehicle')
        })
        return
    end
    
    local netId = NetworkGetNetworkIdFromEntity(vehicle)
    if not netId or netId == 0 then
        lib.notify({
            type = 'error',
            description = Config:GetLocale('vehicleNotSynced')
        })
        return
    end
    
    if lib.progressBar({
        duration = 5000,
        label = Config:GetLocale('removing'),
        useWhileDead = false,
        canCancel = true,
        disable = {
            car = true,
            move = true,
            combat = true
        },
        anim = {
            dict = 'mini@repair',
            clip = 'fixing_a_player'
        }
    }) then
        TriggerServerEvent('ves:server:uninstallVES', netId, slot.slot)
    else
        lib.notify({
            type = 'error',
            description = Config:GetLocale('removalCancelled')
        })
    end
end)

return Installation