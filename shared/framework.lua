Framework = Framework or {}

local detectedFramework = nil
local frameworkObject = nil

local function DetectFramework()
    if GetResourceState('es_extended') == 'started' then
        local ESX = exports['es_extended']:getSharedObject()
        if ESX and ESX.GetPlayerFromId then
            return 'esx', ESX
        end
    end
    
    if GetResourceState('qbx_core') == 'started' then
        local QBX = exports.qbx_core
        if QBX then
            if type(QBX.GetPlayer) == 'function' or (QBX.Core and QBX.Core.Functions) then
                return 'qbx', QBX
            end
        end
    end
    
    if GetResourceState('qb-core') == 'started' then
        local QBCore = exports['qb-core']:GetCoreObject()
        if QBCore and QBCore.Functions and QBCore.Functions.GetPlayer then
            if GetResourceState('qbx_core') ~= 'started' then
                return 'qbcore', QBCore
            end
        end
    end
    
    if GetResourceState('ox_core') == 'started' then
        local ox = exports.ox_core
        if ox and ox.GetPlayer then
            return 'ox', ox
        end
    end
    
    return 'standalone', nil
end

function Framework:Initialize(manualFramework)
    if manualFramework and manualFramework ~= 'auto' then
        detectedFramework = manualFramework
        
        if manualFramework == 'esx' then
            if GetResourceState('es_extended') == 'started' then
                frameworkObject = exports['es_extended']:getSharedObject()
            end
        elseif manualFramework == 'qbcore' then
            if GetResourceState('qb-core') == 'started' then
                frameworkObject = exports['qb-core']:GetCoreObject()
            end
        elseif manualFramework == 'qbx' then
            if GetResourceState('qbx_core') == 'started' then
                frameworkObject = exports.qbx_core
            elseif GetResourceState('qb-core') == 'started' then
                frameworkObject = exports.qbx_core or exports['qb-core']
            end
        elseif manualFramework == 'ox' then
            if GetResourceState('ox_core') == 'started' then
                frameworkObject = exports.ox_core
            end
        end
    else
        detectedFramework, frameworkObject = DetectFramework()
    end
    
    return detectedFramework
end

function Framework:GetName()
    return detectedFramework or 'standalone'
end

function Framework:GetPlayer(source)
    if not source then return nil end
    
    if detectedFramework == 'esx' then
        if frameworkObject then
            return frameworkObject.GetPlayerFromId(source)
        end
    elseif detectedFramework == 'qbcore' then
        if frameworkObject and frameworkObject.Functions then
            return frameworkObject.Functions.GetPlayer(source)
        end
    elseif detectedFramework == 'qbx' then
        if frameworkObject then
            if type(frameworkObject.GetPlayer) == 'function' then
                return frameworkObject:GetPlayer(source)
            elseif frameworkObject.Core and frameworkObject.Core.Functions then
                return frameworkObject.Core.Functions.GetPlayer(source)
            elseif type(frameworkObject) == 'table' and frameworkObject.GetPlayer then
                return frameworkObject.GetPlayer(source)
            end
        end
    elseif detectedFramework == 'ox' then
        if frameworkObject then
            return frameworkObject:GetPlayer(source)
        end
    end
    
    return nil
end

function Framework:GetIdentifier(source)
    if detectedFramework == 'standalone' then
        local identifiers = GetPlayerIdentifiers(source)
        if identifiers and #identifiers > 0 then
            for _, identifier in ipairs(identifiers) do
                if string.find(identifier, 'license:') then
                    return identifier
                end
            end
            return identifiers[1]
        end
        return tostring(source)
    end
    
    local player = self:GetPlayer(source)
    if not player then return nil end
    
    if detectedFramework == 'esx' then
        return player.identifier
    elseif detectedFramework == 'qbcore' then
        return player.PlayerData and player.PlayerData.citizenid or player.PlayerData and player.PlayerData.license
    elseif detectedFramework == 'qbx' then
        return player.PlayerData and (player.PlayerData.citizenid or player.PlayerData.license)
    elseif detectedFramework == 'ox' then
        if type(player) == 'table' then
            return player.charId or player.license
        end
        return nil
    end
    
    return nil
end

function Framework:GetPlayerJob(source)
    local player = self:GetPlayer(source)
    if not player then return nil end
    
    if detectedFramework == 'esx' then
        return player.job and player.job.name or nil
    elseif detectedFramework == 'qbcore' then
        return player.PlayerData and player.PlayerData.job and player.PlayerData.job.name or nil
    elseif detectedFramework == 'qbx' then
        return player.PlayerData and player.PlayerData.job and player.PlayerData.job.name or nil
    elseif detectedFramework == 'ox' then
        if type(player) == 'table' then
            return player.groups and player.groups.job or nil
        end
        return nil
    end
    
    return nil
end

function Framework:GetPlayerJobData(source)
    local player = self:GetPlayer(source)
    if not player then return nil end
    
    if detectedFramework == 'esx' then
        return player.job
    elseif detectedFramework == 'qbcore' then
        return player.PlayerData and player.PlayerData.job or nil
    elseif detectedFramework == 'qbx' then
        return player.PlayerData and player.PlayerData.job or nil
    elseif detectedFramework == 'ox' then
        if type(player) == 'table' then
            return player.groups and player.groups.job or nil
        end
        return nil
    end
    
    return nil
end

function Framework:PlayerExists(source)
    if detectedFramework == 'standalone' then
        return source ~= nil and GetPlayerName(source) ~= nil
    end
    
    local player = self:GetPlayer(source)
    return player ~= nil
end

function Framework:GetFrameworkObject()
    return frameworkObject
end

return Framework

