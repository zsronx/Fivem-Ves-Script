VES = VES or {}

local Utils = {}

local cachedPeds = setmetatable({}, { __mode = 'kv' })

local boneCache = {}

function Utils.Trim(str)
    if not str then return '' end
    return (str:gsub('^%s*(.-)%s*$', '%1'))
end

function Utils.IsUrlAllowed(url)
    if not url or url == '' then return false end
    url = Utils.Trim(url)
    
    for _, prefix in ipairs(Config.AllowedDomains or {}) do
        if url:sub(1, #prefix) == prefix then
            return true
        end
        
        if not prefix:find('://') and url:find(prefix, 1, true) then
            return true
        end
    end
    
    return false
end

function Utils.CanUseMedia(url)
    url = Utils.Trim(url)
    if url == '' then return false end
        
    if (url:find('youtube', 1, true) or url:find('youtu%.be', 1, true)) and Config.SupportedMedia.youtube then 
        return true 
    end
    
    if url:find('twitch', 1, true) and Config.SupportedMedia.twitch then return true end
    if url:match('%.mp4') and Config.SupportedMedia.mp4 then return true end
    if url:match('%.webm') and Config.SupportedMedia.webm then return true end
    if (url:match('%.mp3') or url:match('%.ogg')) and Config.SupportedMedia.audio then return true end
    return true
end

function Utils.GetVehicleFromNetId(netId)
    if not netId or netId == 0 then return nil end
    local entity = NetworkGetEntityFromNetworkId(netId)
    if not entity or entity == 0 then return nil end
    if DoesEntityExist(entity) and IsEntityAVehicle(entity) then
        return entity
    end
    return nil
end

function Utils.GetPlayerPed(src)
    if src == PlayerId() then
        return PlayerPedId()
    end
    if cachedPeds[src] and DoesEntityExist(cachedPeds[src]) then
        return cachedPeds[src]
    end
    local ped = GetPlayerPed(src)
    if ped and ped ~= 0 then
        cachedPeds[src] = ped
        return ped
    end
    return nil
end

function Utils.GetBoneWorldPosition(entity, boneName, offset)
    if not entity or entity == 0 then return nil end
    if not DoesEntityExist(entity) or IsEntityDead(entity) then return nil end
    
    local boneIndex
    local key = entity .. ':' .. boneName
    if boneCache[key] then
        boneIndex = boneCache[key]
    else
        boneIndex = GetEntityBoneIndexByName(entity, boneName)
        if boneIndex then
            boneCache[key] = boneIndex
        end
    end
    if not boneIndex or boneIndex == -1 then
        if not DoesEntityExist(entity) or IsEntityDead(entity) then return nil end
        local coords = GetEntityCoords(entity)
        return coords + (offset or vec3(0.0, 0.0, 0.0))
    end

    if not DoesEntityExist(entity) or IsEntityDead(entity) then return nil end
    
    local boneX, boneY, boneZ = GetWorldPositionOfEntityBone(entity, boneIndex)
    if type(boneX) ~= 'number' then
        local boneCoords = boneX
        boneX = boneCoords and boneCoords.x or 0.0
        boneY = boneCoords and boneCoords.y or 0.0
        boneZ = boneCoords and boneCoords.z or 0.0
    end
    
    boneX = tonumber(boneX) or 0.0
    boneY = tonumber(boneY) or 0.0
    boneZ = tonumber(boneZ) or 0.0

    offset = offset or vec3(0.0, 0.0, 0.0)
    local offsetX = tonumber(offset.x) or 0.0
    local offsetY = tonumber(offset.y) or 0.0
    local offsetZ = tonumber(offset.z) or 0.0

    local rightX, rightY, rightZ, forwardX, forwardY, forwardZ, upX, upY, upZ = GetEntityMatrix(entity)
    if not rightX then
        local finalX = tonumber(boneX + offsetX) or 0.0
        local finalY = tonumber(boneY + offsetY) or 0.0
        local finalZ = tonumber(boneZ + offsetZ) or 0.0
        return vector3(finalX, finalY, finalZ)
    end

    rightX = tonumber(rightX) or 1.0
    rightY = tonumber(rightY) or 0.0
    rightZ = tonumber(rightZ) or 0.0
    forwardX = tonumber(forwardX) or 0.0
    forwardY = tonumber(forwardY) or 1.0
    forwardZ = tonumber(forwardZ) or 0.0
    upX = tonumber(upX) or 0.0
    upY = tonumber(upY) or 0.0
    upZ = tonumber(upZ) or 1.0

    local worldOffsetX = rightX * offsetX + forwardX * offsetY + upX * offsetZ
    local worldOffsetY = rightY * offsetX + forwardY * offsetY + upY * offsetZ
    local worldOffsetZ = rightZ * offsetX + forwardZ * offsetY + upZ * offsetZ

    local finalX = tonumber(boneX + worldOffsetX) or 0.0
    local finalY = tonumber(boneY + worldOffsetY) or 0.0
    local finalZ = tonumber(boneZ + worldOffsetZ) or 0.0

    return vector3(finalX, finalY, finalZ)
end

function Utils.Debug(...)
    if not Config.Debug then return end
    print(VES.LogPrefix, ...)
end

function Utils.Notify(data)
    if type(data) == 'string' then
        data = { description = data }
    end
    data.type = data.type or 'inform'
    data.title = data.title or 'VES'
    if Config.Notifications.useCustom and Config.Notifications.resourceName then
        TriggerEvent(Config.Notifications.event, data)
    elseif lib and lib.notify then
        lib.notify(data)
    else
        BeginTextCommandThefeedPost('STRING')
        AddTextComponentSubstringPlayerName(data.description or data.body or '')
        EndTextCommandThefeedPostMessagetext('CHAR_SOCIAL_CLUB', 'CHAR_SOCIAL_CLUB', false, 0, data.title, data.title)
    end
end

function Utils.WorldToScreen(pos)
    local onScreen, sx, sy = GetScreenCoordFromWorldCoord(pos.x, pos.y, pos.z)
    return onScreen, sx, sy
end

function Utils.GetCameraDirection()
    local rot = GetGameplayCamRot(2)
    local rad = math.rad
    local heading = rad(rot.z)
    local pitch = rad(rot.x)
    local x = -math.sin(heading) * math.abs(math.cos(pitch))
    local y = math.cos(heading) * math.abs(math.cos(pitch))
    local z = math.sin(pitch)
    return vec3(x, y, z)
end

function Utils.GetDistance(a, b)
    return #(a - b)
end

VES.Utils = Utils

return Utils