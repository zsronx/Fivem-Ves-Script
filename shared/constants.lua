VES = VES or {}

VES.Version = '1.0.0'

VES.Events = {
    client = {
        syncState = 'ves:client:syncState',
        syncVehicle = 'ves:client:syncVehicle',
        removeVehicle = 'ves:client:removeVehicle',
        openUi = 'ves:client:openUi',
        closeUi = 'ves:client:closeUi',
        notify = 'ves:client:notify',
        debug = 'ves:client:debug',
        setVolume = 'ves:client:setVolume'
    },
    server = {
        requestUse = 'ves:server:requestUse',
        releaseUse = 'ves:server:releaseUse',
        enqueue = 'ves:server:enqueue',
        removeQueue = 'ves:server:removeQueue',
        play = 'ves:server:play',
        pause = 'ves:server:pause',
        seek = 'ves:server:seek',
        stop = 'ves:server:stop',
        skip = 'ves:server:skip',
        previous = 'ves:server:previous',
        setVolume = 'ves:server:setVolume',
        monitorReady = 'ves:server:monitorReady',
        requestState = 'ves:server:requestState',
        debug = 'ves:server:debug'
    },
    clientSync = {
        syncNearbyVehicles = 'ves:client:syncNearbyVehicles'
    }
}

VES.Callbacks = {
    fetchState = 'ves:callback:fetchState',
    requestControl = 'ves:callback:requestControl'
}

VES.States = {
    Idle = 'idle',
    Playing = 'playing',
    Paused = 'paused',
    Stopped = 'stopped'
}

VES.MonitorTypes = {
    Dui = 'dui',
    Static = 'static'
}

VES.LogPrefix = '[VES]'

VES.DefaultLocale = 'en'

function VES.Locale(key)
    if Config and Config.GetLocale then
        return Config:GetLocale(key)
    end
    return key
end


