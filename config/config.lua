Config = Config or {}

Config.Debug = false

Config.Version = '1.0.0'

-- Locale setting: 'en' (English), 'de' (German), or any custom locale key
Config.Locale = 'en'

-- Locale strings - add your translations here
Config.Locales = {
    en = {
        noPermission = 'You do not have permission to use this system.',
        invalidUrl = 'The specified URL is not supported.',
        queueFull = 'The queue is currently full.',
        queueEmpty = 'The queue is empty.',
        playerBusy = 'This vehicle is currently being controlled by someone else.',
        addedToQueue = 'Media added to queue.',
        queueDuplicate = 'This media is already in the queue.',
        noVehicle = 'You must be in a vehicle to open the system.',
        vehicleNotNetworked = 'This vehicle cannot be synchronized yet. Please try again shortly.',
        youtubeSupported = 'YouTube links are now supported! You can directly paste YouTube URLs.',
        playbackStarted = 'Playback started.',
        playbackPaused = 'Playback paused.',
        playbackStopped = 'Playback stopped.',
        playbackResumed = 'Playback resumed.',
        
        -- Installation messages
        playerNotFound = 'Player not found!',
        playerIdNotFound = 'Player ID could not be retrieved!',
        noInstallationKit = 'You do not have a VES installation kit!',
        noRemovalKit = 'You do not have a VES removal kit!',
        vehicleNotFound = 'Vehicle not found!',
        plateNotFound = 'License plate could not be read!',
        alreadyInstalled = 'This vehicle already has a VES system installed!',
        notInstalled = 'This vehicle does not have a VES system installed!',
        installationSuccess = 'VES system successfully installed!',
        installationFailed = 'Installation failed!',
        removalSuccess = 'VES system successfully removed!',
        removalFailed = 'Removal failed!',
        installationCancelled = 'Installation cancelled!',
        removalCancelled = 'Removal cancelled!',
        
        -- Installation client messages
        noVehicleNearby = 'No vehicle nearby!',
        tooFarFromVehicle = 'You are too far from the vehicle!',
        vehicleNotSynced = 'Vehicle could not be synchronized!',
        installing = 'Installing VES system...',
        removing = 'Removing VES system...',
    },
    
    de = {
        noPermission = 'Du hast keine Berechtigung für dieses System.',
        invalidUrl = 'Die angegebene URL wird nicht unterstützt.',
        queueFull = 'Die Warteschlange ist aktuell voll.',
        queueEmpty = 'Die Warteschlange ist leer.',
        playerBusy = 'Dieses Fahrzeug wird gerade von jemand anderem gesteuert.',
        addedToQueue = 'Medium zur Warteschlange hinzugefügt.',
        queueDuplicate = 'Dieses Medium befindet sich bereits in der Warteschlange.',
        noVehicle = 'Du musst in einem Fahrzeug sitzen, um das System zu öffnen.',
        vehicleNotNetworked = 'Dieses Fahrzeug kann noch nicht synchronisiert werden. Versuche es gleich erneut.',
        youtubeSupported = 'YouTube-Links werden jetzt unterstützt! Du kannst YouTube-URLs direkt einfügen.',
        playbackStarted = 'Wiedergabe gestartet.',
        playbackPaused = 'Wiedergabe pausiert.',
        playbackStopped = 'Wiedergabe gestoppt.',
        playbackResumed = 'Wiedergabe fortgesetzt.',
        
        -- Installation messages
        playerNotFound = 'Spieler nicht gefunden!',
        playerIdNotFound = 'Spieler-ID konnte nicht abgerufen werden!',
        noInstallationKit = 'Du hast kein VES-Installationskit!',
        noRemovalKit = 'Du hast kein VES-Deinstallationskit!',
        vehicleNotFound = 'Fahrzeug nicht gefunden!',
        plateNotFound = 'Kennzeichen konnte nicht gelesen werden!',
        alreadyInstalled = 'Dieses Fahrzeug hat bereits ein VES-System installiert!',
        notInstalled = 'Dieses Fahrzeug hat kein VES-System installiert!',
        installationSuccess = 'VES-System erfolgreich installiert!',
        installationFailed = 'Installation fehlgeschlagen!',
        removalSuccess = 'VES-System erfolgreich deinstalliert!',
        removalFailed = 'Deinstallation fehlgeschlagen!',
        installationCancelled = 'Installation abgebrochen!',
        removalCancelled = 'Deinstallation abgebrochen!',
        
        -- Installation client messages
        noVehicleNearby = 'Kein Fahrzeug in der Nähe!',
        tooFarFromVehicle = 'Du bist zu weit vom Fahrzeug entfernt!',
        vehicleNotSynced = 'Fahrzeug konnte nicht synchronisiert werden!',
        installing = 'VES-System wird installiert...',
        removing = 'VES-System wird deinstalliert...',
    }
}

-- Locale function - get translated string
function Config:GetLocale(key)
    local locale = Config.Locale or 'en'
    local locales = Config.Locales or {}
    local localeDict = locales[locale] or locales['en'] or {}
    return localeDict[key] or locales['en'][key] or key
end

-- Framework setting: 'auto' (auto-detect), 'esx', 'qbcore', 'qbx', 'ox', or 'standalone'
Config.Framework = 'auto'

Config.UpdateInterval = 500

Config.Audio = {
    minDistance = 2.5,
    maxDistance = 45.0,
    maxDistanceClosedDoors = 15.0,
    occlusionPadding = 0.35,

    directionalFactor = 0.75,

    dynamicLowpass = true,
    lowpassDistances = {
        full = 20.0,
        minimum = 45.0,
        cutoff = 8000.0,
        minimumCutoff = 250.0
    },

    insideVehicleLowpass = 7500.0,
    outsideVehicleLowpass = 3000.0,

    closedDoorLowpass = 250.0,
    closedDoorVolume = 0.25,

    brokenWindowLowpass = 3000.0,
    brokenWindowVolume = 0.9,

    dynamicGain = true,
    baseVolume = 1.0,

    gainCurve = {
        { distance = 0.0,  gain = 1.0 },
        { distance = 3.0,  gain = 0.95 },
        { distance = 8.0,  gain = 0.8 },
        { distance = 15.0, gain = 0.55 },
        { distance = 25.0, gain = 0.28 },
        { distance = 35.0, gain = 0.12 },
        { distance = 45.0, gain = 0.0 }
    },

    maxVolume = 0.65,
    fullVolumeVehicles = {
        'adder'
    }
}

Config.Monitor = {
    enableStaticScreens = true,
    defaultResolution = { width = 1024, height = 1024 },
    refreshRate = 500
}

Config.Queue = {
    maxEntries = 25,
    allowDuplicates = true,
    autoAdvance = true,
    autoAdvanceDelay = 2000
}

Config.StateSync = {
    heartbeatInterval = 1200,
    vehicleExpiry = 180000,
    rangeSyncMultiplier = 1.25
}

Config.PlayerBuckets = {
    enabled = true,
    ignoreBucketZero = false
}

Config.Interaction = {
    openKey = 'F7',
    command = 'ves',
    interactionsEnabled = true,
    allowController = true,
    notifyOnRestricted = true
}

Config.Notifications = {
    resourceName = 'ox_lib',
    event = 'ox_lib:notify',
    useCustom = false
}

Config.Permissions = {
    mode = 'everyone',
    aceGroups = {
        use = 'ves.use',
        manage = 'ves.manage'
    },
    useCommand = 'ves.use',
    manageCommand = 'ves.manage',
    allowDebug = 'ves.debug'
}

Config.PermissionOverrides = {
    canUse = nil,
    canManage = nil
}

function Config:CanPlayerUse(source, vehicleSetup)
    if Config.PermissionOverrides.canUse then
        local success, result = pcall(Config.PermissionOverrides.canUse, source, vehicleSetup)
        if success then
            return result
        end
    end

    if Config.Permissions.mode == 'everyone' then
        return true
    elseif Config.Permissions.mode == 'ace' then
        return IsPlayerAceAllowed(source, Config.Permissions.aceGroups.use)
    elseif Config.Permissions.mode == 'job' then
        local jobName = Config:GetPlayerJob(source)
        if not jobName then return false end
        if vehicleSetup and vehicleSetup.restrictJobs then
            return vehicleSetup.restrictJobs[jobName] == true
        end
        return Config.JobPermissions and Config.JobPermissions[jobName]
    elseif Config.Permissions.mode == 'custom' then
        return false
    end

    return false
end

function Config:CanPlayerManage(source, vehicleSetup)
    if Config.PermissionOverrides.canManage then
        local success, result = pcall(Config.PermissionOverrides.canManage, source, vehicleSetup)
        if success then
            return result
        end
    end

    if Config.Permissions.mode == 'everyone' then
        return true
    elseif Config.Permissions.mode == 'ace' then
        return IsPlayerAceAllowed(source, Config.Permissions.aceGroups.manage)
    elseif Config.Permissions.mode == 'job' then
        local jobName = Config:GetPlayerJob(source)
        if not jobName then return false end
        if vehicleSetup and vehicleSetup.restrictManagerJobs then
            return vehicleSetup.restrictManagerJobs[jobName] == true
        end
        return Config.JobManagerPermissions and Config.JobManagerPermissions[jobName]
    elseif Config.Permissions.mode == 'custom' then
        return false
    end

    return false
end

function Config:GetPlayerJob(source)
    -- Use Framework abstraction layer
    if Framework and Framework.GetPlayerJob then
        return Framework:GetPlayerJob(source)
    end
    
    -- Fallback for backwards compatibility
    if Config.Framework == 'esx' then
        local ESX = exports["es_extended"]:getSharedObject()
        local xPlayer = ESX and ESX.GetPlayerFromId(source)
        return xPlayer and xPlayer.job and xPlayer.job.name or nil
    elseif Config.Framework == 'qbcore' or Config.Framework == 'qb' then
        local QBCore = exports['qb-core']:GetCoreObject()
        local Player = QBCore and QBCore.Functions and QBCore.Functions.GetPlayer(source)
        return Player and Player.PlayerData and Player.PlayerData.job and Player.PlayerData.job.name or nil
    elseif Config.Framework == 'qbx' then
        local QBX = exports.qbx_core
        local Player = QBX and QBX:GetPlayer(source)
        return Player and Player.PlayerData and Player.PlayerData.job and Player.PlayerData.job.name or nil
    elseif Config.Framework == 'ox' then
        local bridge = exports['ox_core']
        if bridge and bridge.GetPlayer then
            local data = bridge:GetPlayer(source)
            return data and data.groups and data.groups.job or nil
        end
    end

    return nil
end

function Config:CanVehicleUseFullVolume(vehicle)
    if not vehicle or not DoesEntityExist(vehicle) then return false end
    
    local model = GetEntityModel(vehicle)
    local modelHash = model
    
    for _, allowedModel in ipairs(Config.Audio.fullVolumeVehicles) do
        local allowedHash = GetHashKey(allowedModel)
        if modelHash == allowedHash then
            return true
        end
    end
    
    return false
end

function Config:GetMaxVolumeForVehicle(vehicle)
    if Config:CanVehicleUseFullVolume(vehicle) then
        return 1.0
    else
        return Config.Audio.maxVolume
    end
end

Config.AllowedDomains = {
    'https://',
    'http://',
    'nui://',
    'youtube.com',
    'www.youtube.com',
    'youtu.be',
    'm.youtube.com'
}

Config.SupportedMedia = {
    youtube = true,
    twitch = true,
    mp4 = true,
    webm = true,
    audio = true
}

Config.ExportTimeout = 15000


