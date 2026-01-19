local State = VES.ClientState
local Utils = VES.Utils

local Audio = {
    audioContexts = {},
    pendingStates = {},
    lastUpdate = 0,
    updateInterval = 16
}

local function sendAudioMessage(data)
    if not data then return end
    data.__audio = true
    SendNUIMessage(data)
end

local function sendAudioMessageForContext(netId, data)
    if not netId or not data then return end
    data.netId = data.netId or netId
    sendAudioMessage(data)
end

local function ensureContext(vehicleNetId, config)
    local entry = Audio.audioContexts[vehicleNetId]
    if entry then
        if not entry.vehicle or not DoesEntityExist(entry.vehicle) then
            local refreshed = Utils.GetVehicleFromNetId(vehicleNetId)
            if refreshed and DoesEntityExist(refreshed) then
                entry.vehicle = refreshed
            else
                return nil
            end
        end
        return entry
    end

    local vehicle = Utils.GetVehicleFromNetId(vehicleNetId)
    if not vehicle then return nil end

    local speakerBone = config.speakerBone or 'boot'
    local position = Utils.GetBoneWorldPosition(vehicle, speakerBone, config.offset or vec3(0.0, 0.0, 0.0))
    if not position then return nil end

    entry = {
        vehicle = vehicle,
        netId = vehicleNetId,
        config = config,
        position = position,
        lastUpdate = 0,
        lowpass = 1.0,
        gain = 1.0,
        muted = false,
        mediaState = VES.States.Idle,
        lastIsInVehicle = nil,
        lastDoorsClosed = nil,
        lastWindowsIntact = nil,
        wasTooFar = nil,
        forceUpdate = true
    }

    Audio.audioContexts[vehicleNetId] = entry

    sendAudioMessageForContext(vehicleNetId, {
        action = 'audio:init',
        netId = vehicleNetId,
        kind = 'audio'
    })

    local stateEntry = State:Get(vehicleNetId)
    if stateEntry and stateEntry.status then
        Audio.pendingStates[vehicleNetId] = stateEntry.status
        entry.forceUpdate = true
    end

    return entry
end

function Audio:RemoveContext(vehicleNetId)
    local ctx = self.audioContexts[vehicleNetId]
    if not ctx then return end
    sendAudioMessageForContext(vehicleNetId, {
        action = 'audio:destroy'
    })
    self.audioContexts[vehicleNetId] = nil
end

local function applyDynamicGain(ctx, distance)
    local gainCurve = ctx.config.gainCurve or Config.Audio.gainCurve
    if not gainCurve then
        return 1.0
    end

    local prevDistance = 0.0
    local prevGain = gainCurve[1] and gainCurve[1].gain or 1.0

    for i = 1, #gainCurve do
        local node = gainCurve[i]
        if distance <= node.distance then
            if distance <= prevDistance then
                return node.gain
            end
            local range = math.max(node.distance - prevDistance, 0.0001)
            local t = (distance - prevDistance) / range
            return prevGain + (node.gain - prevGain) * t
        end
        prevDistance = node.distance
        prevGain = node.gain
    end

    return gainCurve[#gainCurve].gain
end

local function areVehicleDoorsClosed(vehicle)
    for i = 0, 5 do
        local angle = GetVehicleDoorAngleRatio(vehicle, i)
        if angle > 0.1 then
            return false
        end
    end
    return true
end

local function areVehicleWindowsIntact(vehicle)
    for i = 0, 7 do
        if not IsVehicleWindowIntact(vehicle, i) then
            return false
        end
    end
    return true
end

local function applyLowpass(ctx, distance, isInVehicle, doorsClosed, windowsIntact)
    if not Config.Audio.dynamicLowpass then return 1.0 end
    
    if isInVehicle then
        local lowpassFreq = Config.Audio.insideVehicleLowpass or 500.0
        local maxFreq = Config.Audio.lowpassDistances.cutoff or 8000.0
        return lowpassFreq / maxFreq
    end
    
    if doorsClosed then
        local maxFreq = Config.Audio.lowpassDistances.cutoff or 8000.0

        if windowsIntact == false then
            local brokenWindowFreq = Config.Audio.brokenWindowLowpass or Config.Audio.outsideVehicleLowpass or 3000.0
            return brokenWindowFreq / maxFreq
        end

        local closedDoorFreq = Config.Audio.closedDoorLowpass or 800.0
        return closedDoorFreq / maxFreq
    end
    
    local settings = Config.Audio.lowpassDistances
    if not settings then return 1.0 end
    if distance <= settings.full then return 1.0 end
    if distance >= settings.minimum then return 0.0 end
    local t = (distance - settings.full) / (settings.minimum - settings.full)
    return math.max(0.0, 1.0 - t)
end

local function updateAudioContext(ctx)
    local vehicle = ctx.vehicle
    if not vehicle or not DoesEntityExist(vehicle) or IsEntityDead(vehicle) then 
        return false
    end

    local config = ctx.config
    local speakerBone = config.speakerBone or 'boot'
    local position = Utils.GetBoneWorldPosition(vehicle, speakerBone, config.offset or vec3(0.0, 0.0, 0.0))
    if not position then
        return false
    end
    ctx.position = position

    local playerPed = PlayerPedId()
    local playerPos = GetEntityCoords(playerPed)
    local distance = Utils.GetDistance(playerPos, ctx.position)
    
    local playerVehicle = GetVehiclePedIsIn(playerPed, false)
    local isInVehicle = playerVehicle ~= 0 and playerVehicle == vehicle
    
    local doorsClosed = areVehicleDoorsClosed(vehicle)
    local windowsIntact = areVehicleWindowsIntact(vehicle)
    
    local stateChanged = false
    if ctx.lastIsInVehicle == nil or ctx.lastDoorsClosed == nil or ctx.lastWindowsIntact == nil then
        stateChanged = true
    elseif (isInVehicle ~= ctx.lastIsInVehicle)
        or (doorsClosed ~= ctx.lastDoorsClosed)
        or (windowsIntact ~= ctx.lastWindowsIntact) then
        stateChanged = true
    end
    ctx.lastIsInVehicle = isInVehicle
    ctx.lastDoorsClosed = doorsClosed
    ctx.lastWindowsIntact = windowsIntact
    if stateChanged then
        ctx.forceUpdate = true
    end

    local camDir = Utils.GetCameraDirection()
    local toSpeaker = ctx.position - playerPos
    local dirNormalized = toSpeaker / math.max(#(toSpeaker), 0.0001)
    local directionalFactor = Config.Audio.directionalFactor or 0.65
    local dot = camDir.x * dirNormalized.x + camDir.y * dirNormalized.y + camDir.z * dirNormalized.z
    dot = math.max(0.0, dot)

    local maxDistance = Config.Audio.maxDistance or 50.0
    if not isInVehicle and doorsClosed and windowsIntact and Config.Audio.maxDistanceClosedDoors then
        maxDistance = Config.Audio.maxDistanceClosedDoors
    end
    local isTooFar = distance > maxDistance
    
    if ctx.wasTooFar == nil then
        ctx.wasTooFar = isTooFar
    end
    
    if ctx.wasTooFar and not isTooFar then
        ctx.forceUpdate = true
    end
    ctx.wasTooFar = isTooFar
    
    if isTooFar then
        local shouldSendMute = ctx.gain ~= 0.0 or ctx.lowpass ~= 0.0 or ctx.forceUpdate
        if shouldSendMute then
            ctx.gain = 0.0
            ctx.lowpass = 0.0
            ctx.forceUpdate = false
            sendAudioMessageForContext(ctx.netId, {
                action = 'audio:update',
                gain = 0.0,
                lowpass = 0.0,
                distance = distance,
                isInVehicle = false,
                doorsClosed = doorsClosed
            })
        end
        return true
    end

    local gain = applyDynamicGain(ctx, distance)
    local lowpass = applyLowpass(ctx, distance, isInVehicle, doorsClosed, windowsIntact)
    
    local baseVolume = Config.Audio.baseVolume or 1.0
    
    if not isInVehicle then
        gain = gain * (directionalFactor + (1.0 - directionalFactor) * dot)
        
        if doorsClosed then
            local closedDoorVolume = Config.Audio.closedDoorVolume or 0.4
            local volumeFactor = closedDoorVolume

            if windowsIntact == false and Config.Audio.brokenWindowVolume then
                volumeFactor = Config.Audio.brokenWindowVolume
            end

            gain = gain * volumeFactor
        end
    end
    
    gain = gain * baseVolume
    
    local maxVolume = Config:GetMaxVolumeForVehicle(ctx.vehicle)
    gain = math.max(0.0, math.min(maxVolume, gain))
    lowpass = math.max(0.0, math.min(1.0, lowpass))

    local gainChanged = math.abs(gain - (ctx.gain or 0)) > 0.01
    local lowpassChanged = math.abs(lowpass - (ctx.lowpass or 1)) > 0.01
    local shouldUpdate = ctx.forceUpdate or gainChanged or lowpassChanged
    
    if shouldUpdate then
        ctx.gain = gain
        ctx.lowpass = lowpass
        ctx.forceUpdate = false

        sendAudioMessageForContext(ctx.netId, {
            action = 'audio:update',
            gain = gain,
            lowpass = lowpass,
            distance = distance,
            isInVehicle = isInVehicle,
            doorsClosed = doorsClosed,
            stateChanged = stateChanged or false
        })
    end
    
    return true
end

function Audio:Tick()
    local now = GetGameTimer()
    if now - self.lastUpdate < 50 then return end
    self.lastUpdate = now

    for netId, entry in pairs(State:GetAll()) do
        local vehicle = Utils.GetVehicleFromNetId(netId)
        if vehicle and DoesEntityExist(vehicle) and not IsEntityDead(vehicle) then
            local setup = entry.setup and entry.setup.audio or {}
            local ctx = ensureContext(netId, setmetatable(setup, { __index = Config.Audio }))
            if ctx then
                ctx.vehicle = vehicle
                if entry.setup then
                    ctx.config = setmetatable(entry.setup.audio or {}, { __index = Config.Audio })
                end
                
                local pending = Audio.pendingStates[netId]
                if pending then
                    Audio.pendingStates[netId] = nil
                    Audio:OnStateUpdated(netId, pending)
                    ctx.forceUpdate = true
                end
            end
        end
    end

    local contextsToUpdate = {}
    for netId, ctx in pairs(self.audioContexts) do
        local entry = State:Get(netId)
        if entry then
            local vehicle = Utils.GetVehicleFromNetId(netId)
            if vehicle and DoesEntityExist(vehicle) and not IsEntityDead(vehicle) then
                ctx.vehicle = vehicle
                if entry.setup then
                    ctx.config = setmetatable(entry.setup.audio or {}, { __index = Config.Audio })
                end
                contextsToUpdate[netId] = ctx
            else
                self:RemoveContext(netId)
            end
        else
            self:RemoveContext(netId)
        end
    end
    for netId, ctx in pairs(contextsToUpdate) do
        if not self.audioContexts[netId] then
            goto continue
        end
        
        local success = updateAudioContext(ctx)
        if not success then
            self:RemoveContext(netId)
        end
        
        ::continue::
    end
end

function Audio:OnVehicleRemoved(netId)
    self:RemoveContext(netId)
end

function Audio:OnStateUpdated(netId, state)
    local ctx = self.audioContexts[netId]
    
    if not ctx then
        self.pendingStates[netId] = state
        return
    end
    
    ctx.mediaState = state.state
    sendAudioMessageForContext(netId, {
        action = 'audio:state',
        state = state.state,
        media = state.current or false
    })
    if state.state == VES.States.Playing and state.current then
        sendAudioMessageForContext(netId, {
            action = 'audio:play',
            media = state.current
        })
    elseif state.state == VES.States.Paused then
        sendAudioMessageForContext(netId, { action = 'audio:pause' })
    else
        sendAudioMessageForContext(netId, { action = 'audio:stop' })
    end
end

CreateThread(function()
    while true do
        Audio:Tick()
        Wait(50)
    end
end)

CreateThread(function()
    local lastVehicle = 0
    while true do
        local playerPed = PlayerPedId()
        local currentVehicle = GetVehiclePedIsIn(playerPed, false)
        
        if currentVehicle ~= lastVehicle then
            for netId, ctx in pairs(Audio.audioContexts) do
                if ctx then
                    ctx.forceUpdate = true
                end
            end
            lastVehicle = currentVehicle
        end
        
        Wait(100)
    end
end)

RegisterNetEvent(VES.Events.client.setVolume, function(netId, volume)
    Config.Audio.baseVolume = volume
end)

AddEventHandler('ves:client:stateUpdated', function(vehicleNetId, data)
    local ctx = Audio.audioContexts[vehicleNetId]
    if ctx then
        Audio.pendingStates[vehicleNetId] = data
    end
end)

VES.Audio = Audio
return Audio