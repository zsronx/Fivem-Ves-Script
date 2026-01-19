

return {
    ['ves_kit'] = {
        label = 'VES Installationskit',
        weight = 1000,
        stack = true,
        close = true,
        description = 'Ein Installationskit für das Vehicle Entertainment System',
        client = {
            image = 'ves_kit.png',
            usetime = 5000,
            export = 'ves.useVESKit'
        }
    },

    ['ves_removal_kit'] = {
        label = 'VES Deinstallationskit',
        weight = 500,
        stack = true,
        close = true,
        description = 'Ein Kit zum Entfernen des Vehicle Entertainment Systems',
        client = {
            image = 'ves_removal_kit.png',
            usetime = 5000,
            export = 'ves.useVESRemovalKit'
        }
    },
}

