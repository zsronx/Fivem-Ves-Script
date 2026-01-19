local ox_inventory = exports.ox_inventory

local Installation = {}
 
function Installation.HasVESInstalled(plate)
    local result = MySQL.query.await('SELECT * FROM ves_installations WHERE plate = ?', {plate})
return result and #result > 0
end
 
function Installation.InstallVES(plate, identifier)
    local result = MySQL.insert.await('INSERT INTO ves_installations (plate, installed_by) VALUES (?, ?) ON DUPLICATE KEY UPDATE installed_by = ?', {
        plate, identifier, identifier
    })
return result ~= nil
end
 
function Installation.UninstallVES(plate)
    local result = MySQL.query.await('DELETE FROM ves_installations WHERE plate = ?', {plate})
    return result ~= nil
end

lib.callback.register('ves:callback:hasVESInstalled', function(source, netId)
    local vehicle = NetworkGetEntityFromNetworkId(netId)
    if not vehicle or vehicle == 0 then 
        return false 
    end
    
    local plate = GetVehicleNumberPlateText(vehicle)
    if not plate then 
        return false 
    end
    
    plate = string.gsub(plate, '^%s*(.-)%s*$', '%1')
    return Installation.HasVESInstalled(plate)
end)
 
RegisterNetEvent('ves:server:installVES', function(netId, slot)
    local src = source
    
    if not Framework or not Framework:PlayerExists(src) then
        TriggerClientEvent('ox_lib:notify', src, {
            type = 'error',
            description = Config:GetLocale('playerNotFound')
        })
        return
    end
    
    local identifier = Framework:GetIdentifier(src)
    if not identifier then
        TriggerClientEvent('ox_lib:notify', src, {
            type = 'error',
            description = Config:GetLocale('playerIdNotFound')
        })
        return
    end
    
    local count = ox_inventory:Search(src, 'count', 'ves_kit') or 0
    if count < 1 then
        TriggerClientEvent('ox_lib:notify', src, {
            type = 'error',
            description = Config:GetLocale('noInstallationKit')
        })
        return
    end
    
    local vehicle = NetworkGetEntityFromNetworkId(netId)
    if not vehicle or vehicle == 0 then
        TriggerClientEvent('ox_lib:notify', src, {
            type = 'error',
            description = Config:GetLocale('vehicleNotFound')
        })
        return
    end
    
    local plate = GetVehicleNumberPlateText(vehicle)
    if not plate then
        TriggerClientEvent('ox_lib:notify', src, {
            type = 'error',
            description = Config:GetLocale('plateNotFound')
        })
        return
    end
    
    plate = string.gsub(plate, '^%s*(.-)%s*$', '%1')
    
    if Installation.HasVESInstalled(plate) then
        TriggerClientEvent('ox_lib:notify', src, {
            type = 'error',
            description = Config:GetLocale('alreadyInstalled')
        })
        return
    end
    
    ox_inventory:RemoveItem(src, 'ves_kit', 1, nil, slot)
    
    if Installation.InstallVES(plate, identifier) then
        TriggerClientEvent('ox_lib:notify', src, {
            type = 'success',
            description = Config:GetLocale('installationSuccess')
        })
    else
        ox_inventory:AddItem(src, 'ves_kit', 1)
        TriggerClientEvent('ox_lib:notify', src, {
            type = 'error',
            description = Config:GetLocale('installationFailed')
        })
    end
end)
 
RegisterNetEvent('ves:server:uninstallVES', function(netId, slot)
    local src = source
    
    if not Framework or not Framework:PlayerExists(src) then
        TriggerClientEvent('ox_lib:notify', src, {
            type = 'error',
            description = Config:GetLocale('playerNotFound')
        })
        return
    end
    
    local count = ox_inventory:Search(src, 'count', 'ves_removal_kit') or 0
    if count < 1 then
        TriggerClientEvent('ox_lib:notify', src, {
            type = 'error',
            description = Config:GetLocale('noRemovalKit')
        })
        return
    end
    
    local vehicle = NetworkGetEntityFromNetworkId(netId)
    if not vehicle or vehicle == 0 then
        TriggerClientEvent('ox_lib:notify', src, {
            type = 'error',
            description = Config:GetLocale('vehicleNotFound')
        })
        return
    end
    
    local plate = GetVehicleNumberPlateText(vehicle)
    if not plate then
        TriggerClientEvent('ox_lib:notify', src, {
            type = 'error',
            description = Config:GetLocale('plateNotFound')
        })
        return
    end
    
    plate = string.gsub(plate, '^%s*(.-)%s*$', '%1')
    
    if not Installation.HasVESInstalled(plate) then
        TriggerClientEvent('ox_lib:notify', src, {
            type = 'error',
            description = Config:GetLocale('notInstalled')
        })
        return
    end
    
    ox_inventory:RemoveItem(src, 'ves_removal_kit', 1, nil, slot)
    
    if Installation.UninstallVES(plate) then
        TriggerClientEvent('ox_lib:notify', src, {
            type = 'success',
            description = Config:GetLocale('removalSuccess')
        })
    else
        ox_inventory:AddItem(src, 'ves_removal_kit', 1)
        TriggerClientEvent('ox_lib:notify', src, {
            type = 'error',
            description = Config:GetLocale('removalFailed')
        })
    end
end)

VES.ServerInstallation = Installation
return Installation