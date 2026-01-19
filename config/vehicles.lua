local vec3 = vec3

VehicleConfigs = VehicleConfigs or {
    [`stretch`] = {
        label = 'Limousine Entertainment',
        monitors = {
            {
                bone = 'bonnet',
                offset = vec3(0.0, 1.2, 0.4),
                rotation = vec3(0.0, 0.0, 180.0),
                resolution = { width = 1024, height = 512 },
                staticTexture = 'nui://ves/html/images/default_monitor.png'
            }
        },
        audio = {
            speakerBone = 'boot',
            offset = vec3(0.0, -0.2, 0.5),
            minDistance = 3.0,
            maxDistance = 35.0,
            gainCurve = {
                { distance = 0.0, gain = 1.0 },
                { distance = 10.0, gain = 0.75 },
                { distance = 25.0, gain = 0.40 },
                { distance = 35.0, gain = 0.0 }
            }
        },
        queue = {
            maxEntries = 50,
            autoAdvance = true
        },
        restrictJobs = nil,
        restrictManagerJobs = nil
    }
}

DefaultVehicleConfig = {
    label = 'Vehicle Entertainment System',
    monitors = {},
    audio = {
        speakerBone = 'boot',
        offset = vec3(0.0, -0.2, 0.2)
    },
    queue = {
        maxEntries = 25,
        autoAdvance = true
    }
}

