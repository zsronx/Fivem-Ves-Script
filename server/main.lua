if Framework then
    Framework:Initialize(Config.Framework)
    print(string.format('[VES] Framework initialized: %s', Framework:GetName()))
end

local State = VES.ServerState
local Utils = VES.ServerUtils

local function broadcast(netId, eventName, ...)
    local listeners = State:GetListeners(netId)
    for src in pairs(listeners) do
        TriggerClientEvent(eventName, src, ...)
    end
end

local function syncToListeners(netId, setup, state)
    broadcast(netId, VES.Events.client.syncVehicle, netId, setup, state)
end

local function notify(source, messageKey)
    TriggerClientEvent(VES.Events.client.notify, source, {
        type = 'error',
        description = VES.Locale(messageKey)
    })
end

local function canPlayerUse(source, setup)
    if Config:CanPlayerUse(source, setup) then return true end
    notify(source, 'noPermission')
    return false
end

local function canPlayerManage(source, setup)
    if Config:CanPlayerManage(source, setup) then return true end
    notify(source, 'noPermission')
    return false
end

local function getOrInitVehicleState(netId, setup)
    local entry = State:Get(netId)
    if entry then return entry end
    entry = State:Ensure(netId, setup)
    return entry
end

local lastEnqueueTime = {}
local function addQueueItem(netId, url, label, source, author)
    local entry = getOrInitVehicleState(netId)
    if not entry then return end
    
    local now = GetGameTimer()
    local key = source .. ':' .. netId .. ':' .. url
    if lastEnqueueTime[key] and (now - lastEnqueueTime[key]) < 1000 then
        return false
    end
    lastEnqueueTime[key] = now
    
    local queue = entry.status.queue
    if not Config.Queue.allowDuplicates then
        for _, item in ipairs(queue) do
            if item.url == url then
                notify(source, 'queueDuplicate')
                return false
            end
        end
    end
    if #queue >= (entry.setup.queue and entry.setup.queue.maxEntries or Config.Queue.maxEntries) then
        notify(source, 'queueFull')
        return false
    end
    queue[#queue + 1] = {
        url = url,
        label = label or url,
        author = author,
        addedBy = source,
        addedAt = os.time()
    }
    State:UpdateQueue(netId, queue)
    syncToListeners(netId, entry.setup, entry.status)
    TriggerClientEvent(VES.Events.client.notify, source, {
        type = 'inform',
        description = VES.Locale('addedToQueue')
    })
    return true
end

local function popQueue(netId)
    local entry = State:Get(netId)
    if not entry then return nil end
    local item = table.remove(entry.status.queue, 1)
    State:UpdateQueue(netId, entry.status.queue)
    return item
end

local function startPlayback(netId, item, source)
    local entry = State:Get(netId)
    if not entry then return end
    entry.status.state = VES.States.Playing
    entry.status.current = item
    entry.status.controller = source
    entry.status.playback = entry.status.playback or {}
    entry.status.playback.started = os.time()
    State:SetController(netId, source)
    syncToListeners(netId, entry.setup, entry.status)
end

local function stopPlayback(netId)
    local entry = State:Get(netId)
    if not entry then return end
    entry.status.state = VES.States.Stopped
    entry.status.current = nil
    State:UpdateStatus(netId, entry.status)
    broadcast(netId, VES.Events.client.syncState, netId, entry.status)
end

local function ensureListener(netId, source)
    State:AddListener(netId, source)
    local entry = getOrInitVehicleState(netId)
    TriggerClientEvent(VES.Events.client.syncVehicle, source, netId, entry.setup, entry.status)
end

RegisterNetEvent(VES.Events.server.requestState, function(netId)
    local src = source
    
    local vehicle = NetworkGetEntityFromNetworkId(netId)
    if not vehicle or vehicle == 0 then
        notify(src, 'noVehicle')
        return
    end
    
    local plate = GetVehicleNumberPlateText(vehicle)
    if not plate then
        notify(src, 'noVehicle')
        return
    end
    
    plate = string.gsub(plate, '^%s*(.-)%s*$', '%1')
    
    local Installation = VES.ServerInstallation or {}
    if not Installation.HasVESInstalled(plate) then
        TriggerClientEvent(VES.Events.client.notify, src, {
            type = 'error',
            description = VES.Locale('notInstalled')
        })
        return
    end
    
    ensureListener(netId, src)
    TriggerClientEvent(VES.Events.client.openUi, src, netId)
end)

local pendingEnqueues = {}
RegisterNetEvent(VES.Events.server.enqueue, function(netId, url, label)
    local src = source
    local entry = getOrInitVehicleState(netId)
    if not entry or not canPlayerUse(src, entry.setup) then return end
    
    local key = src .. ':' .. netId .. ':' .. url
    if pendingEnqueues[key] then
        return
    end
    pendingEnqueues[key] = true
    
    local videoId = Utils.ParseYouTubeURL(url)
    if videoId and not label then
        Utils.FetchYouTubeMetadata(url, function(metadata)
            pendingEnqueues[key] = nil
            if metadata then
                local title = metadata.title
                local author = metadata.author
                
                if addQueueItem(netId, url, title, src, author) then
                    Utils.Debug(('Player %s queued YouTube video %s (%s) for net %s'):format(src, title, author or 'Unknown', netId))
                    entry = State:Get(netId)
                    if entry and entry.status.state ~= VES.States.Playing and entry.status.state ~= VES.States.Paused then
                        local nextItem = popQueue(netId)
                        if nextItem then
                            startPlayback(netId, nextItem, src)
                        end
                    end
                end
            else
                if addQueueItem(netId, url, label or url, src, nil) then
                    Utils.Debug(('Player %s queued media %s for net %s'):format(src, url, netId))
                    entry = State:Get(netId)
                    if entry and entry.status.state ~= VES.States.Playing and entry.status.state ~= VES.States.Paused then
                        local nextItem = popQueue(netId)
                        if nextItem then
                            startPlayback(netId, nextItem, src)
                        end
                    end
                end
            end
        end)
    else    
        pendingEnqueues[key] = nil
        if addQueueItem(netId, url, label or url, src, nil) then
            Utils.Debug(('Player %s queued media %s for net %s'):format(src, url, netId))
            if entry.status.state ~= VES.States.Playing and entry.status.state ~= VES.States.Paused then
                local nextItem = popQueue(netId)
                if nextItem then
                    startPlayback(netId, nextItem, src)
                end
            end
        end
    end
end)

RegisterNetEvent(VES.Events.server.play, function(netId)
    local src = source
    local entry = State:Get(netId)
    if not entry then return end
    if not canPlayerManage(src, entry.setup) then return end
    if entry.status.state == VES.States.Paused then
        entry.status.state = VES.States.Playing
        entry.status.playback = entry.status.playback or {}
        entry.status.playback.resumed = os.time()
        syncToListeners(netId, entry.setup, entry.status)
    elseif entry.status.state ~= VES.States.Playing then
        local nextItem = popQueue(netId)
        if nextItem then
            startPlayback(netId, nextItem, src)
        end
    end
end)

RegisterNetEvent(VES.Events.server.pause, function(netId)
    local src = source
    local entry = State:Get(netId)
    if not entry then return end
    if not canPlayerManage(src, entry.setup) then return end
    entry.status.state = VES.States.Paused
    syncToListeners(netId, entry.setup, entry.status)
end)

RegisterNetEvent(VES.Events.server.stop, function(netId)
    local src = source
    local entry = State:Get(netId)
    if not entry then return end
    if not canPlayerManage(src, entry.setup) then return end
    stopPlayback(netId)
end)

RegisterNetEvent(VES.Events.server.seek, function(netId, position)
    local src = source
    local entry = State:Get(netId)
    if not entry then return end
    if not canPlayerManage(src, entry.setup) then return end
    entry.status.playback = entry.status.playback or {}
    entry.status.playback.position = position
    syncToListeners(netId, entry.setup, entry.status)
end)

RegisterNetEvent(VES.Events.server.removeQueue, function(netId, index)
    local src = source
    local entry = State:Get(netId)
    if not entry then return end
    if not canPlayerManage(src, entry.setup) then return end
    table.remove(entry.status.queue, index)
    syncToListeners(netId, entry.setup, entry.status)
end)

RegisterNetEvent(VES.Events.server.requestUse, function(netId)
    local src = source
    local entry = State:Get(netId)
    if not entry then return end
    if not canPlayerManage(src, entry.setup) then return end
    if State:GetController(netId) and State:GetController(netId) ~= src then
        notify(src, 'playerBusy')
        return
    end
    State:SetController(netId, src)
    syncToListeners(netId, entry.setup, entry.status)
end)

RegisterNetEvent(VES.Events.server.releaseUse, function(netId)
    local src = source
    State:ReleaseController(netId, src)
    local entry = State:Get(netId)
    if entry then
        syncToListeners(netId, entry.setup, entry.status)
    end
end)

RegisterNetEvent(VES.Events.server.setVolume, function(netId, volume)
    local src = source
    volume = tonumber(volume) or 1.0
    
    local vehicle = NetworkGetEntityFromNetworkId(netId)
    if vehicle and DoesEntityExist(vehicle) then
        local maxVolume = Config:GetMaxVolumeForVehicle(vehicle)
        volume = math.max(0.0, math.min(maxVolume, volume))
    else
        volume = math.max(0.0, math.min(1.0, volume))
    end
    
    broadcast(netId, VES.Events.client.setVolume, netId, volume)
end)

RegisterNetEvent(VES.Events.server.skip, function(netId)
    local src = source
    local entry = State:Get(netId)
    if not entry then return end
    if not canPlayerManage(src, entry.setup) then return end
    
    stopPlayback(netId)
    
    local nextItem = popQueue(netId)
    if nextItem then
        startPlayback(netId, nextItem, src)
        Utils.Debug(('Player %s skipped to next track on vehicle %s'):format(src, netId))
    else
        TriggerClientEvent(VES.Events.client.notify, src, {
            type = 'inform',
            description = VES.Locale('queueEmpty')
        })
    end
end)

RegisterNetEvent(VES.Events.server.previous, function(netId)
    local src = source
    local entry = State:Get(netId)
    if not entry then return end
    if not canPlayerManage(src, entry.setup) then return end
    
    if entry.status.current then
        entry.status.playback = entry.status.playback or {}
        entry.status.playback.position = 0
        entry.status.playback.started = os.time()
        syncToListeners(netId, entry.setup, entry.status)
        Utils.Debug(('Player %s restarted current track on vehicle %s'):format(src, netId))
    end
end)

AddEventHandler('playerDropped', function()
    local src = source
    for netId, controller in pairs(State.vehicleUse) do
        if controller == src then
            State:ReleaseController(netId, src)
            local entry = State:Get(netId)
            if entry then
                syncToListeners(netId, entry.setup, entry.status)
            end
        end
    end
end)

lib.callback.register(VES.Callbacks.fetchState, function(source, netId)
    local entry = State:Get(netId)
    if entry then
        State:AddListener(netId, source)
        return entry
    end
    return nil
end)

AddEventHandler('entityRemoved', function(entity)
    if not DoesEntityExist(entity) or not IsEntityAVehicle(entity) then return end
    local netId = NetworkGetNetworkIdFromEntity(entity)
    if not netId then return end
    State:Remove(netId)
    broadcast(netId, VES.Events.client.removeVehicle, netId)
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for netId in pairs(State.vehicles) do
        broadcast(netId, VES.Events.client.removeVehicle, netId)
    end
end)

local vehiclePositions = {}
local lastVehicleSync = {}

CreateThread(function()
    while true do
        local vehicles = {}
        
        for netId, entry in pairs(State.vehicles) do
            local vehicle = NetworkGetEntityFromNetworkId(netId)
            if vehicle and vehicle ~= 0 and DoesEntityExist(vehicle) then
                local coords = GetEntityCoords(vehicle)
                vehicles[netId] = {
                    coords = coords,
                    setup = entry.setup,
                    status = entry.status
                }
            else
                State:Remove(netId)
                broadcast(netId, VES.Events.client.removeVehicle, netId)
            end
        end
        
        vehiclePositions = vehicles
        
        Wait(Config.UpdateInterval or 500)
    end
end)

CreateThread(function()
    local syncInterval = Config.StateSync.heartbeatInterval or 1200
    local maxRange = (Config.Audio.maxDistance or 50.0) * (Config.StateSync.rangeSyncMultiplier or 1.25)
    
    while true do
        local players = GetPlayers()
        local now = GetGameTimer()
        
        for _, playerId in ipairs(players) do
            local src = tonumber(playerId)
            if src then
                local playerPed = GetPlayerPed(src)
                if playerPed and playerPed ~= 0 and DoesEntityExist(playerPed) then
                    local playerPos = GetEntityCoords(playerPed)
                    local nearbyVehicles = {}
                    
                    for netId, vehicleData in pairs(vehiclePositions) do
                        local distance = #(playerPos - vehicleData.coords)
                        if distance <= maxRange then
                            nearbyVehicles[netId] = vehicleData
                        end
                    end
                    
                    local lastSync = lastVehicleSync[src] or 0
                    if now - lastSync > 5000 or next(nearbyVehicles) then
                        TriggerClientEvent(VES.Events.clientSync.syncNearbyVehicles, src, nearbyVehicles)
                        lastVehicleSync[src] = now
                    end
                end
            end
        end
        
        Wait(syncInterval)
    end
end)