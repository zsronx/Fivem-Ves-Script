fx_version 'cerulean'
game 'gta5'

lua54 'yes'

author 'discord.gg/spstudios'

ui_page 'ui_new/index.html'

files {
    'html/**',
    'ui_new/index.html',
    'ui_new/style.css',
    'ui_new/script.js',
    'ui_new/img/*',
    'ui_new/fonts/*',

    'html/player.html',
    'html/styles.css',
    'html/player.js'
}

shared_scripts {
    '@ox_lib/init.lua',
    'shared/constants.lua',
    'shared/framework.lua',
    'config/config.lua',
    'config/vehicles.lua'
}

client_scripts {
    'client/utils.lua',
    'client/state.lua',
    'client/audio.lua',
    'client/monitors.lua',
    'client/installation.lua',
    'client/ui.lua',
    'client/main.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/utils.lua',
    'server/state.lua',
    'server/installation.lua',
    'server/main.lua'
}

escrow_ignore {
    'config/config.lua',
    'config/vehicles.lua',
    'data/items.lua',
}

--test commit 2