-- Inside the museum: the rooms, the doors between them, the lasers, the vault door, the art and the way out. Everything here is local; every
-- player inside builds their own.
local V = Kortz.vaultDoor
local klaxon -- { sound ids } while the alarm is on
local EXHIBITION, BASEMENT = vector3(2603.2, 5903.8, -49.0), vector3(2631.4, 5893.9, -61.0)

local function stage(...)
    local h = Heist.now
    if not h or h.state ~= 'in' then return false end
    for _, name in ipairs({ ... }) do if h.stage == name then return true end end
    return false
end
Heist.stage = stage

---------------------------------------------------------------- rooms and doors
local function door(id, d, locked)
    local hash = joaat('rsg_kortzheist_' .. id)
    if not IsDoorRegisteredWithSystem(hash) then AddDoorToSystem(hash, d[1], d[2].x, d[2].y, d[2].z, false, false, false) end
    DoorSystemSetDoorState(hash, locked and 1 or 0, false, true)
end
local function doors(h)
    for i, d in ipairs(Kortz.doors) do door(i, d, false) end
    door('art', Kortz.artDoor, h.stage ~= 'vault')
end
local function forgetDoors()
    local function off(id)
        local hash = joaat('rsg_kortzheist_' .. id)
        if IsDoorRegisteredWithSystem(hash) then RemoveDoorFromSystem(hash) end
    end
    for i in ipairs(Kortz.doors) do off(i) end
    off('art')
end

-- The two looks of the security station in the basement: locked until the access code is in.
local function station(open)
    local id = GetInteriorAtCoords(BASEMENT.x, BASEMENT.y, BASEMENT.z)
    if id == 0 then return end
    local on, off = open and 'set_station_2' or 'set_station_1', open and 'set_station_1' or 'set_station_2'
    if IsInteriorEntitySetActive(id, on) and not IsInteriorEntitySetActive(id, off) then return end
    DeactivateInteriorEntitySet(id, off)
    ActivateInteriorEntitySet(id, on)
    RefreshInterior(id)
end

local function vaultDoor(s, open)
    if open == (s.vaultOpen or false) then return end
    s.vaultOpen = open
    if open then
        CreateModelSwap(V.pos.x, V.pos.y, V.pos.z, 5.0, V.closed, V.open, false)
        PlaySoundFromCoord(-1, 'vault_unlock', V.pos.x, V.pos.y, V.pos.z, 'dlc_heist_fleeca_bank_door_sounds', false, 0, false)
    else RemoveModelSwap(V.pos.x, V.pos.y, V.pos.z, 5.0, V.closed, V.open, false) end
end

local function alarmSound(on)
    if on and not klaxon then
        klaxon = {}
        for i, p in ipairs(Kortz.klaxons) do
            klaxon[i] = GetSoundId()
            PlaySoundFromCoord(klaxon[i], 'KLAXON_04', p.x, p.y, p.z, 'ALARMS_SOUNDSET', false, 0, false)
        end
    elseif not on and klaxon then
        for _, id in ipairs(klaxon) do StopSound(id) ReleaseSoundId(id) end
        klaxon = nil
    end
end

---------------------------------------------------------------- the art. What the map already shows is used, the rest is put there
local function art(s, model, pos, heading)
    local found = GetClosestObjectOfType(pos.x, pos.y, pos.z, 0.8, model, false, false, false)
    if found ~= 0 then return { obj = found } end
    local hash = Heist.model(model)
    if not hash or Heist.scene ~= s then return {} end
    local obj = CreateObjectNoOffset(hash, pos.x, pos.y, pos.z, false, false, false)
    SetModelAsNoLongerNeeded(hash)
    if obj == 0 then return {} end
    SetEntityRotation(obj, 0.0, 0.0, heading, 2, true)
    FreezeEntityPosition(obj, true)
    s.objects[#s.objects + 1] = obj
    return { obj = obj }
end
local function hide(a, gone)
    if not a or not a.obj or not DoesEntityExist(a.obj) or a.hidden == gone then return end
    a.hidden = gone
    SetEntityVisible(a.obj, not gone, false)
end
Heist.hideArt = hide

local function buildArt(s, h)
    s.art = {}
    for i, p in ipairs(h.pieces) do
        local d = Kortz.piece(p)
        s.art[i] = art(s, d[1], d[2], d[3])
        if Heist.scene ~= s then return end
        hide(s.art[i], p.gone or false)
    end
    -- The painting in the vault: one that hangs there already, or one of its own.
    local o = Kortz.main.scene
    for _, model in ipairs(Kortz.main.models) do
        local found = GetClosestObjectOfType(o.x, o.y, o.z + 1.4, 2.0, model, false, false, false)
        if found ~= 0 then s.main = { obj = found } break end
    end
    s.main = s.main or art(s, Kortz.main.models[h.art], vector3(o.x, o.y, o.z + 1.5), Kortz.main.heading)
end

---------------------------------------------------------------- lasers: beams across the corridor that go up and down
local BEAMS = 7
local function beams()
    local a, b = Kortz.spots.laser_from, Kortz.spots.laser_to
    local dx, dy = b.x - a.x, b.y - a.y
    local len = math.max(0.1, math.sqrt(dx * dx + dy * dy))
    return a, dx / len, dy / len, len
end
local function height(i, t) return 1.0 + math.sin(t / (900.0 + i * 70.0) + i * 1.7) * 0.75 end
CreateThread(function()
    local safeTill = 0
    while true do
        local s = Heist.scene
        if not s or not stage('code', 'lasers') then Wait(500)
        else
            local a, x, y, len = beams()
            local ped = PlayerPedId()
            local pos = GetEntityCoords(ped)
            local rx, ry = pos.x - a.x, pos.y - a.y
            local along, side = rx * x + ry * y, -rx * y + ry * x
            if along < -40.0 or along > len + 40.0 or math.abs(side) > 40.0 or math.abs(pos.z - a.z - 1.0) > 4.0 then Wait(300)
            else
                local t, z = GetNetworkTime(), s.laserFloor or a.z
                if not s.laserFloor then s.laserFloor = Heist.floor(a.x, a.y, a.z) end
                for i = 1, BEAMS do
                    local at, up = len * (i - 0.5) / BEAMS, height(i, t)
                    local cx, cy = a.x + x * at, a.y + y * at
                    for n = 0, 2 do -- three lines on top of each other, so that it is not hair thin
                        DrawLine(cx - y * 1.8, cy + x * 1.8, z + up + n * 0.006, cx + y * 1.8, cy - x * 1.8, z + up + n * 0.006, 255, 90, 30, 255)
                    end
                    if math.abs(along - at) < 0.25 and math.abs(side) < 1.8 and z + up > pos.z - 0.95 and z + up < pos.z + 0.75 and GetGameTimer() > safeTill and not Heist.dead() then
                        safeTill = GetGameTimer() + 2000
                        ApplyDamageToPed(ped, Config.LaserDamage, false)
                        PlaySoundFrontend(-1, 'Beep_Red', 'DLC_HEIST_HACKING_SNAKE_SOUNDS', true)
                        if not Heist.now.alarm then
                            CreateThread(function() Heist.notify('laser_hit', 'warn') Callback.await('alarm') end)
                        end
                    end
                end
                Wait(0)
            end
        end
    end
end)

---------------------------------------------------------------- what can be used
local function link(from, to)
    Heist.doing(function()
        Heist.fade(true)
        if Heist.call('link', from) then
            local p = Kortz.spots[to]
            Heist.put(p.x, p.y, p.z, p.w)
            Wait(500)
        end
        Heist.fade(false)
    end)
end

-- Outside the way in, a step away from the door.
function Heist.outside(way)
    local d = Kortz.spots['out_' .. way]
    Heist.put(d.x, d.y, d.z, d.w)
end

local function exit(way)
    Heist.doing(function()
        Heist.fade(true)
        if Heist.call('exit', way) then
            Heist.clear()
            Heist.outside(way)
        end
        Heist.fade(false)
    end)
end

local function addSpots(s)
    for _, name in ipairs(s.spots) do Heist.removeSpot(name) end
    s.spots = {}
    local function add(name, spot) s.spots[#s.spots + 1] = name Heist.addSpot(name, spot) end
    local function up(p, h) return vector3(p.x, p.y, p.z + h) end
    local function inside() return stage('code', 'lasers', 'door', 'vault') end
    local S = Kortz.spots
    for way in pairs(Config.Ways) do
        add('exit_' .. way, { pos = up(S['in_' .. way], 1.0), radius = 1.2, dist = 2.5, label = 'target_exit', prompt = 'prompt_exit', icon = 'fa-solid fa-door-open', can = inside, act = function() exit(way) end })
    end
    for from, to in pairs(Kortz.links) do
        add('link_' .. from, { pos = up(S[from], 1.0), radius = 0.9, dist = Config.Reach, label = 'target_link', prompt = 'prompt_link', icon = 'fa-solid fa-stairs',
            can = from:find('^vault') and function() return stage('vault') end or inside, act = function() link(from, to) end })
    end
    for _, d in ipairs({ { 'computer', 'code', 'fa-solid fa-computer' }, { 'laser_panel', 'lasers', 'fa-solid fa-table-cells' }, { 'vault_pad', 'door', 'fa-solid fa-fingerprint' } }) do
        add(d[1], { pos = up(S[d[1]], 1.1), radius = 0.7, dist = Config.Reach, label = 'target_' .. d[1], prompt = 'prompt_' .. d[1], icon = d[3], can = function() return stage(d[2]) end,
            act = function() Heist.puzzle(d[2] == 'code' and 'computer' or d[2] == 'door' and 'vault' or 'lasers', S[d[1]]) end })
    end
    add('main', { pos = up(S.painting, 1.3), radius = 0.9, dist = Config.Reach, label = 'target_main', prompt = 'prompt_main', icon = 'fa-solid fa-image',
        can = function() return stage('vault') and not Heist.now.mainGone end, act = function() Heist.timed('main', 1) end })
    for i, p in ipairs(Heist.now.pieces) do
        local d, name = Kortz.piece(p), p.kind == 'case' and 'case' or 'art'
        add('piece_' .. i, { pos = d[2], radius = 0.7, dist = Config.Reach, label = 'target_' .. name, prompt = 'prompt_' .. name, icon = name == 'case' and 'fa-solid fa-gem' or 'fa-solid fa-image',
            can = function()
                local q = stage('vault') and Heist.now.pieces[i]
                return q and not q.gone and not q.by and Heist.now.count < Config.Pieces or false
            end, act = function() Heist.timed('piece', i) end })
    end
end

---------------------------------------------------------------- bags of members who were knocked out
local bags = {}
local function dropBag(id)
    local b = bags[id]
    bags[id] = nil
    Heist.removeSpot('bag_' .. id)
    if b.obj and DoesEntityExist(b.obj) then DeleteEntity(b.obj) end
end
local function showBags(list)
    local here, gone = {}, {}
    for _, b in ipairs(list) do
        here[b.id] = true
        if bags[b.id] and #(bags[b.id].pos - b.pos) > 0.5 then dropBag(b.id) end
        if not bags[b.id] then
            local new = { pos = b.pos }
            bags[b.id] = new
            Heist.addSpot('bag_' .. b.id, { pos = vector3(b.pos.x, b.pos.y, b.pos.z - 0.6), radius = 0.7, dist = Config.Reach, label = 'target_bag', prompt = 'prompt_bag', icon = 'fa-solid fa-sack-dollar',
                can = function() return Heist.now ~= nil and Heist.now.state == 'in' end, act = function() Heist.doing(function() Heist.call('bag', b.id) end) end })
            CreateThread(function()
                local model = Heist.model('prop_cs_heist_bag_02')
                if not model or bags[b.id] ~= new then return end
                new.obj = CreateObject(model, b.pos.x, b.pos.y, b.pos.z - 0.9, false, false, false)
                PlaceObjectOnGroundProperly(new.obj)
                FreezeEntityPosition(new.obj, true)
                SetEntityCollision(new.obj, false, false)
                SetModelAsNoLongerNeeded(model)
            end)
        end
    end
    for id in pairs(bags) do if not here[id] then gone[#gone + 1] = id end end
    for _, id in ipairs(gone) do dropBag(id) end
end

---------------------------------------------------------------- the map inside: the next thing to do, and the pieces for a crew that has the catalogue
local marks, markKey = {}, nil
local NEXT = { code = 'computer', lasers = 'laser_panel', door = 'vault_pad' }
local function showMarks(h)
    local list, key = {}, ''
    if h and h.state == 'in' then
        local name = NEXT[h.stage] or h.stage == 'vault' and not h.mainGone and 'painting'
        if name then list[1] = { Kortz.spots[name], 1, 'blip_next' } key = name end
        if h.stage == 'vault' and h.scouted.poster then
            for i, p in ipairs(h.pieces) do if not p.gone then list[#list + 1] = { Kortz.piece(p)[2], 617, 'blip_piece' } key = key .. i .. ',' end end
        end
    end
    if key == markKey then return end
    markKey = key
    for _, b in ipairs(marks) do Heist.unblip(b) end
    marks = {}
    for i, d in ipairs(list) do marks[i] = Heist.blip(d[1], { sprite = d[2], colour = 47, scale = 0.8 }, d[3]) end
end

---------------------------------------------------------------- in and out
function Heist.clear()
    local s = Heist.scene
    Heist.scene = nil
    Heist.extra(nil)
    showBags({})
    showMarks(nil)
    alarmSound(false)
    if not s then return end
    for _, name in ipairs(s.spots) do Heist.removeSpot(name) end
    for _, a in pairs(s.art or {}) do hide(a, false) end
    hide(s.main, false)
    for _, obj in ipairs(s.objects) do if DoesEntityExist(obj) then DeleteEntity(obj) end end
    vaultDoor(s, false)
    station(true) -- how rsg-ipl leaves it
    forgetDoors()
end

local function show(s, h)
    doors(h)
    station(h.stage ~= 'code')
    vaultDoor(s, h.stage == 'vault')
    alarmSound(h.alarm)
    for i, p in ipairs(h.pieces) do hide(s.art and s.art[i], p.gone or false) end
    if h.mainCut then hide(s.main, true) end -- cut out; after a quiet swap the fake hangs there
    showBags(h.bags)
    showMarks(h)
end

-- Called with a black screen, after the server moved the player to the world of the heist.
function Heist.enter(h, no, way)
    h.at = GetGameTimer()
    local s = { objects = {}, spots = {}, way = way }
    Heist.now, Heist.scene = h, s
    for _, p in ipairs({ EXHIBITION, BASEMENT }) do
        local id = GetInteriorAtCoords(p.x, p.y, p.z)
        if id ~= 0 then PinInteriorInMemory(id) end
    end
    local p = Kortz.spots['in_' .. way]
    local a = math.rad(no * 90.0)
    Heist.put(p.x + math.cos(a) * 0.6, p.y + math.sin(a) * 0.6, p.z, p.w)
    if Heist.scene ~= s then return end -- put outside meanwhile
    local id = GetInteriorFromEntity(PlayerPedId())
    local limit = GetGameTimer() + 5000
    while id ~= 0 and not IsInteriorReady(id) and GetGameTimer() < limit do Wait(50) end
    buildArt(s, h)
    if Heist.scene ~= s then return end
    addSpots(s)
    show(s, Heist.now or h)
    CreateThread(function() Callback.await('ready') end)
end

AddEventHandler('rsg-kortzheist:client:changed', function(h)
    local s = Heist.scene
    if s and h and h.state == 'in' then show(s, h) end -- otherwise `left` or the way out cleans up
end)
AddEventHandler('rsg-kortzheist:client:moved', function()
    local s = Heist.scene
    if not s or not Heist.now then return end
    addSpots(s)
    s.laserFloor, markKey = nil, nil
    showMarks(Heist.now)
end)

-- The server took the player out. way: put them outside of it; nil: they are somewhere else already.
RegisterNetEvent('rsg-kortzheist:client:left', function(way)
    if way and Kortz.spots['out_' .. way] then
        Heist.fade(true)
        Heist.clear()
        Heist.outside(way)
        Heist.fade(false)
    else
        Heist.clear()
        if IsScreenFadedOut() then Heist.fade(false) end
    end
end)

-- Back at the character screen.
AddEventHandler('rsg-core:client:dataChanged', function(data) if not data then Heist.clear() end end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() or not Heist.scene then return end
    local d, ped = Kortz.spots['out_' .. Heist.scene.way], PlayerPedId()
    Heist.clear()
    FreezeEntityPosition(ped, false)
    SetEntityCoords(ped, d.x, d.y, d.z, false, false, false, false)
    DoScreenFadeIn(500)
end)
