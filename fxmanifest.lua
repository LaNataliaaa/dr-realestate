fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'dr-realestate'
description 'Sistema de Construcción e Inmobiliaria - DiversidadRP'
author 'DiversidadRP'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config/main.lua',
}

client_scripts {
    'client/cl_main.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/sv_properties.lua',
    'server/sv_construction.lua',
    'server/sv_rental.lua',
    'server/sv_market.lua',
}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
}

dependencies {
    'ox_lib',
    'oxmysql',
    'qb-core',
    'qb-target',
}
