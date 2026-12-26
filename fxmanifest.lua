fx_version 'cerulean'
game 'gta5'
name 'rsg-kortzheist'
author 'RexShack'
version '1.0.0'
repository 'https://github.com/Rexshack-FiveM/rsg-kortzheist'
description 'RSG Kortz Center heist for FiveM for GTA V Enhanced: scout the museum, prepare, get past the lasers, swap the painting for a fake and sell the real one'
shared_scripts { '@rsg-core/shared/locale.lua', '@rsg-core/shared/callback.lua', 'shared/config.lua', 'shared/locations.lua' }
client_scripts { 'client/main.lua', 'client/plan.lua', 'client/prep.lua', 'client/museum.lua', 'client/work.lua', 'client/guards.lua' }
server_scripts { '@rsg-core/shared/economy.lua', 'server/main.lua' }
ui_page 'html/index.html'
files { 'html/*', 'locales/*.json' }
dependencies { 'rsg-core' }
