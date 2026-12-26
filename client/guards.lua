-- Security. One player's game makes the guards, the server checks and removes them. Each guard is run by the game that owns them, and
-- every player's game watches whether the guards can see or hear that player.
local group = select(2, AddRelationshipGroup('RSG_KORTZ_GUARD'))
SetRelationshipBetweenGroups(0, group, group)
local G = Config.Guards
local tasks = {}  -- [net] = what this game told the guard to do
local seen = 0.0  -- 0 to 1: how sure the guards are that somebody is there

local function entity(net)
    if net and NetworkDoesNetworkIdExist(net) then
        local ent = NetworkGetEntityFromNetworkId(net)
        if ent ~= 0 and DoesEntityExist(ent) then return ent end
    end
end

local wasHostile
local function hostile(on)
    if on == wasHostile then return end
    wasHostile = on
    SetRelationshipBetweenGroups(on and 5 or 3, group, `PLAYER`)
    SetRelationshipBetweenGroups(on and 5 or 3, `PLAYER`, group)
end
hostile(false)

local function arm(ped)
    SetEntityAsMissionEntity(ped, true, true)
    SetPedRelationshipGroupHash(ped, group)
    SetPedDropsWeaponsWhenDead(ped, false)
    SetPedMoney(ped, 0)
    SetPedMaxHealth(ped, 200)
    SetEntityHealth(ped, G.health)
    SetPedSuffersCriticalHits(ped, true)
    GiveWeaponToPed(ped, joaat(G.weapons[math.random(#G.weapons)]), 250, false, true)
    SetPedAccuracy(ped, G.accuracy)
    SetPedCombatAttributes(ped, 5, true)  -- fights armed people
    SetPedCombatAttributes(ped, 46, true) -- never gives up
    SetPedFleeAttributes(ped, 0, false)
    SetPedCombatRange(ped, 0)
    SetBlockingOfNonTemporaryEvents(ped, true)
end

---------------------------------------------------------------- making them
local function modelOf(name) return Heist.model(name) or Heist.model(G.spare) end
local function heading(from, to) return GetHeadingFromVector_2d(to.x - from.x, to.y - from.y) end

RegisterNetEvent('rsg-kortzheist:client:host', function(d)
    local s, prep = Heist.scene, d.wave == 'prep'
    if not s and not prep then return end
    local ents = {}
    for i = 1, d.count do
        local at, w
        if prep then
            at = Kortz.around(d.at, i, d.count, 4.5 + i % 2 * 2.0)
            w = heading(d.at, at)
        elseif d.wave == 0 then
            at = Kortz.spots['guard_' .. i]
            w = at.w
        else at, w = Kortz.reinforcements[d.wave][i], math.random(0, 359) + 0.0 end
        local model = modelOf(prep and G.gang or G.model)
        local ped = model and (prep or Heist.scene == s) and CreatePed(26, model, at.x, at.y, Heist.floor(at.x, at.y, at.z), w, true, true) or 0
        if ped ~= 0 then
            ents[#ents + 1] = ped
            arm(ped)
            SetPedCombatMovement(ped, i % 2 + 1) -- half of them hold their ground, the others come closer
        end
    end
    local nets = {}
    for i, e in ipairs(ents) do
        local tries = 0
        while not NetworkGetEntityIsNetworked(e) and tries < 40 do NetworkRegisterEntityAsNetworked(e) Wait(25) tries = tries + 1 end
        nets[i] = NetworkGetNetworkIdFromEntity(e)
    end
    Wait(300)
    if #ents == d.count and Callback.await('guards', d.id, d.wave, nets) then return end
    for _, e in ipairs(ents) do if DoesEntityExist(e) then DeleteEntity(e) end end -- the server did not take them: nothing stays behind
end)

---------------------------------------------------------------- running them
-- The nearest player who can be attacked. crew: only these server ids.
local function target(ped, crew)
    local pos, best, gap = GetEntityCoords(ped), nil, nil
    for _, id in ipairs(GetActivePlayers()) do
        local p = GetPlayerPed(id)
        local d = p ~= 0 and (not crew or crew[GetPlayerServerId(id)]) and not IsPedDeadOrDying(p, true) and #(GetEntityCoords(p) - pos)
        if d and d < 70.0 and (not gap or d < gap) then best, gap = p, d end
    end
    return best, gap
end

local function patrol(ped, net, spec)
    local a, b = spec and Kortz.spots['guard_' .. spec], spec and Kortz.spots['guard_' .. spec .. 'b']
    local t = tasks[net]
    if not t then
        t = { to = b }
        tasks[net] = t
        if not b then TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_GUARD_STAND', 0, true) end
    end
    if not a or not b then return end
    local pos = GetEntityCoords(ped)
    if #(vector2(t.to.x, t.to.y) - vector2(pos.x, pos.y)) < 1.5 then
        if not t.wait then t.wait = GetGameTimer() + math.random(3000, 7000) end
        if GetGameTimer() < t.wait then return end
        t.to, t.wait, t.sent = t.to == b and a or b, nil, nil
    end
    if not t.sent or GetGameTimer() - t.sent > 25000 then
        t.sent = GetGameTimer()
        TaskFollowNavMeshToCoord(ped, t.to.x, t.to.y, t.to.z + 1.0, 1.0, -1, 0.5, 0, 0.0)
    end
end

local function attack(ped, crew)
    if IsPedInCombat(ped, 0) then return end
    local t, gap = target(ped, crew)
    if not t then return end
    SetBlockingOfNonTemporaryEvents(ped, false)
    ClearPedTasks(ped)
    if gap > 25.0 then TaskGoToEntity(ped, t, 2500, 8.0, 2.5, 0.0, 0) else TaskCombatPed(ped, t, 0, 16) end
end

CreateThread(function()
    local wasAlarm
    while true do
        Wait(1000)
        local h = Heist.now
        local inside = Heist.scene and h and h.state == 'in'
        if inside and h.alarm ~= wasAlarm then
            wasAlarm = h.alarm
            if h.alarm then Heist.alarmAt = GetGameTimer() end
        elseif not inside and (wasAlarm or h and h.state ~= 'plan' or not h) then
            wasAlarm = nil
            if next(tasks) then tasks = {} end
        end
        local fight = inside and h.alarm and GetGameTimer() - (Heist.alarmAt or 0) > (h.loud and G.seconds or 1) * 1000
        local crate = h and h.state == 'plan' and #h.guards > 0 and not h.prep.device.done
        hostile(inside and h.alarm or crate or false)
        if inside or crate then
            local crew = {}
            for _, m in ipairs(h.crew) do crew[m.id] = true end
            for _, g in ipairs(h.guards) do
                local ped = entity(g.net)
                if ped and not IsPedDeadOrDying(ped, true) and NetworkHasControlOfEntity(ped) then
                    if g.prep then
                        -- The gang only goes for the crew, and only when they come close.
                        local t, gap = target(ped, crew)
                        if t and gap < 22.0 then attack(ped, crew) elseif not tasks[g.net] then tasks[g.net] = {} TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_GUARD_STAND', 0, true) end
                    elseif fight then attack(ped)
                    elseif not h.alarm then patrol(ped, g.net, g.spec) end
                end
            end
        end
    end
end)

---------------------------------------------------------------- being seen or heard (until the alarm goes off)
local LIMIT = math.cos(math.rad(G.angle))
-- How fast a guard notices this player, as a part of the full measure for each second. 0: they cannot see them.
local function notices(ped, me, pos)
    local at = GetEntityCoords(ped)
    local gap = #(at - pos)
    local sight = G.sight * (Heist.now and Heist.now.scouted.box and Config.BoxEffect or 1.0)
    if gap > sight or math.abs(at.z - pos.z) > 2.5 then return 0.0 end
    local f, dir = GetEntityForwardVector(ped), (pos - at) / math.max(gap, 0.01)
    if gap > 1.5 and f.x * dir.x + f.y * dir.y < LIMIT then return 0.0 end
    if not HasEntityClearLosToEntity(ped, me, 17) then return 0.0 end
    return (1.0 + 4.0 * (1.0 - gap / sight)) / G.notice * (GetPedStealthMovement(me) and 0.6 or 1.0)
end

-- A shot only counts in the picture it is fired in, so it is looked for in every one of them.
local shot = false
local function sneaking()
    local h = Heist.scene and Heist.now
    return h and h.state == 'in' and not h.loud and not h.alarm and h or nil
end
CreateThread(function()
    while true do
        if sneaking() then
            local me = PlayerPedId()
            if IsPedShooting(me) and not IsPedCurrentWeaponSilenced(me) then shot = true end
            Wait(0)
        else
            shot = false
            Wait(1000)
        end
    end
end)

CreateThread(function()
    local shown = false
    while true do
        local wait = 1000
        local h = sneaking()
        if h and not Heist.dead() then
            wait = 100
            local me = PlayerPedId()
            local pos, most, heard = GetEntityCoords(me), 0.0, false
            local loud = shot
            shot = false
            for _, g in ipairs(h.guards) do
                local ped = entity(g.net)
                if ped and not IsPedDeadOrDying(ped, true) then
                    most = math.max(most, notices(ped, me, pos))
                    if loud and #(GetEntityCoords(ped) - pos) < G.hearing then heard = true end
                    if IsPedInCombat(ped, me) then heard = true end
                end
            end
            seen = most > 0 and math.min(1.0, seen + most * 0.1) or math.max(0.0, seen - 0.04)
            if seen > 0 then
                shown = true
                Heist.extra({ { L('panel_seen'), math.floor(seen * 100) .. '%' } })
                Heist.panel()
            elseif shown then
                shown = false
                Heist.extra(nil)
            end
            if seen >= 1.0 or heard then
                Heist.notify(heard and 'heard' or 'spotted', 'warn')
                Callback.await('alarm')
                seen, wait = 0.0, 1000
            end
        elseif seen > 0 or shown then
            seen, shown = 0.0, false
            Heist.extra(nil)
        end
        Wait(wait)
    end
end)

---------------------------------------------------------------- guards on the map, for a crew that photographed the guard booth
CreateThread(function()
    local blips = {}
    while true do
        Wait(1000)
        local h = Heist.scene and Heist.now
        local show = h and h.state == 'in' and h.scouted.booth
        local here = {}
        if show then
            for _, g in ipairs(h.guards) do
                local ped = entity(g.net)
                if ped and not IsPedDeadOrDying(ped, true) then
                    here[ped] = true
                    if not blips[ped] then
                        local b = AddBlipForEntity(ped)
                        SetBlipSprite(b, 1)
                        SetBlipColour(b, 47)
                        SetBlipScale(b, 0.6)
                        SetBlipShowCone(b, true)
                        blips[ped] = b
                    end
                end
            end
        end
        for ped, b in pairs(blips) do if not here[ped] then Heist.unblip(b) blips[ped] = nil end end
    end
end)
