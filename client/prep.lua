-- Before the heist: photographing the points of interest, and the three preparations.
local shooting -- the camera is in front of the eyes
local props, blips, areas = {}, {}, {}

local function planning()
    local h = Heist.now
    return h and h.state == 'plan' and h or nil
end

---------------------------------------------------------------- the camera
local function direction(r)
    local x, z = math.rad(r.x), math.rad(r.z)
    return vector3(-math.sin(z) * math.abs(math.cos(x)), math.cos(z) * math.abs(math.cos(x)), math.sin(x))
end
-- The point of interest in the middle of the picture, or nil.
local function inFrame(cam, h)
    local from, dir, ped = GetCamCoord(cam), direction(GetCamRot(cam, 2)), PlayerPedId()
    for _, name in ipairs(Kortz.scoutOrder) do
        local p = Kortz.scout[name]
        local gap = #(p - from)
        if not h.scouted[name] and gap < Config.PhotoRange and gap > 0.5 then
            local to = (p - from) / gap
            local cos = dir.x * to.x + dir.y * to.y + dir.z * to.z
            if cos > 0.985 or gap * math.sqrt(math.max(0.0, 1.0 - cos * cos)) < 1.6 and cos > 0.0 then
                -- Something in the way? The last two metres do not count: the point can lie inside a wall.
                local at = p - to * math.min(2.0, gap * 0.5)
                local ray = StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z, at.x, at.y, at.z, 1, ped, 7)
                local _, hit = GetShapeTestResult(ray)
                if hit ~= 1 and hit ~= true then return name end
            end
        end
    end
end

function Heist.endCamera()
    local s = shooting
    if not s then return end
    shooting = nil
    RenderScriptCams(false, false, 0, true, true)
    DestroyCam(s.cam, false)
    if not Heist.dead() then ClearPedTasks(PlayerPedId()) end
    SendNUIMessage({ action = 'cameraEnd' })
end

local function camera()
    Heist.doing(function()
        local ped = PlayerPedId()
        local rot = GetGameplayCamRot(2)
        local cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
        local s = { cam = cam }
        shooting = s
        TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_PAPARAZZI', 0, true)
        Wait(900)
        if shooting ~= s then return DestroyCam(cam, false) end
        local eyes = GetPedBoneCoords(ped, 31086, 0.0, 0.35, 0.0)
        local pitch, yaw, fov = rot.x, rot.z, 45.0
        SetCamCoord(cam, eyes.x, eyes.y, eyes.z + 0.05)
        RenderScriptCams(true, false, 0, true, true)
        SendNUIMessage({ action = 'camera', labels = LocaleTable() })
        local shown, nextLook, name = nil, 0, nil
        while shooting == s do
            Wait(0)
            local h = planning()
            if not h or Heist.dead() or IsPedRagdoll(ped) or IsPedInAnyVehicle(ped, false) then break end
            DisableAllControlActions(0)
            EnableControlAction(0, 249, true) -- push-to-talk
            local speed = fov / 45.0 * 6.0
            yaw = yaw - GetDisabledControlNormal(0, 1) * speed
            pitch = math.max(-70.0, math.min(70.0, pitch - GetDisabledControlNormal(0, 2) * speed))
            if IsDisabledControlPressed(0, 241) then fov = math.max(12.0, fov - 4.0) elseif IsDisabledControlPressed(0, 242) then fov = math.min(50.0, fov + 4.0) end
            SetCamRot(cam, pitch, 0.0, yaw, 2)
            SetCamFov(cam, fov)
            if GetGameTimer() > nextLook then
                nextLook, name = GetGameTimer() + 200, inFrame(cam, h)
                if (name or '') ~= shown then
                    shown = name or ''
                    SendNUIMessage({ action = 'cameraAt', text = name and L('scout_' .. name) or nil })
                end
            end
            if IsDisabledControlJustPressed(0, 73) or IsDisabledControlJustPressed(0, 200) then break end
            if IsDisabledControlJustPressed(0, 24) or IsDisabledControlJustPressed(0, 38) then
                PlaySoundFrontend(-1, 'Camera_Shoot', 'Phone_Soundset_Franklin', true)
                SendNUIMessage({ action = 'cameraFlash' })
                if name then Heist.call('photo', name) shown, nextLook = nil, 0 else Heist.notify('photo_nothing', 'info') end
                Wait(400)
            end
        end
        if shooting == s then Heist.endCamera() end
    end)
end

local function addScouts()
    for _, name in ipairs(Kortz.scoutOrder) do
        local p = Kortz.scout[name]
        Heist.addSpot('scout_' .. name, { pos = p, radius = 0.1, dist = Config.PhotoPrompt, always = true, only = true, label = 'target_photo', prompt = 'prompt_photo', icon = 'fa-solid fa-camera',
            can = function() local h = planning() return h ~= nil and not h.scouted[name] and not IsPedInAnyVehicle(PlayerPedId(), false) end, act = camera })
    end
end
addScouts()

---------------------------------------------------------------- the three preparations
local function dropProps(kind)
    for _, o in ipairs(props[kind] or {}) do if DoesEntityExist(o) then DeleteEntity(o) end end
    props[kind] = nil
end
local function spotNames(kind)
    if kind ~= 'cutter' then return { 'prep_' .. kind } end
    local list = {}
    for i = 1, Kortz.boxes do list[i] = 'prep_cutter_' .. i end
    return list
end
local function forget(kind)
    dropProps(kind)
    for _, name in ipairs(spotNames(kind)) do Heist.removeSpot(name) end
    for _, b in ipairs(blips[kind] or {}) do Heist.unblip(b) end
    blips[kind], areas[kind] = nil, nil
end

local function add(kind, i, pos, label, icon)
    Heist.addSpot('prep_' .. kind .. (i and '_' .. i or ''), { pos = pos, radius = 0.9, dist = Config.Reach + 0.5, label = 'target_' .. label, prompt = 'prompt_' .. label, icon = icon,
        can = function()
            local h = planning()
            return h ~= nil and not h.prep[kind].done and not (i and h.prep.cutter.tried[i]) and not IsPedInAnyVehicle(PlayerPedId(), false)
        end, act = function() Heist.timed(kind, i or 1) end })
end

local ICON = { code = 225, device = 478, cutter = 566 }
local function setup(h, kind)
    local p = h.prep[kind]
    if p.done then return forget(kind) end
    local pos = p.at or p.area
    if not pos then return end
    local key = ('%d:%.1f:%.1f'):format(h.id, pos.x, pos.y)
    if areas[kind] == key then return end
    forget(kind)
    areas[kind] = key
    if p.at then blips[kind] = { Heist.blip(p.at, { sprite = ICON[kind], colour = 47, scale = 0.9 }, 'blip_' .. kind) }
    else
        local ring = AddBlipForRadius(p.area.x, p.area.y, p.area.z, Config.Prep.radius)
        SetBlipColour(ring, 47)
        SetBlipAlpha(ring, 90)
        blips[kind] = { ring, Heist.blip(p.area, { sprite = ICON[kind], colour = 47, scale = 0.9 }, 'blip_' .. kind) }
    end
    if not p.at then return end
    if kind == 'code' then add('code', nil, vector3(p.at.x, p.at.y, p.at.z + 0.6), 'code', 'fa-solid fa-car-side')
    elseif kind == 'device' then add('device', nil, vector3(p.at.x, p.at.y, p.at.z + 0.4), 'device', 'fa-solid fa-box-open')
    else for i = 1, Kortz.boxes do local b = Kortz.around(p.at, i, Kortz.boxes, 3.0) add('cutter', i, vector3(b.x, b.y, b.z + 0.3), 'cutter', 'fa-solid fa-toolbox') end end
end

-- The crate and the tool boxes only stand there for the crew, and only while somebody is close.
local MODEL = { device = 'prop_box_wood02a', cutter = 'prop_tool_box_04' }
CreateThread(function()
    while true do
        Wait(1000)
        local h = planning()
        for kind, model in pairs(MODEL) do
            local p = h and h.prep[kind]
            local near = p and not p.done and p.at and #(GetEntityCoords(PlayerPedId()) - vector3(p.at.x, p.at.y, p.at.z)) < 80.0
            if near and not props[kind] then
                local hash = Heist.model(model)
                local list = {}
                props[kind] = list
                for i = 1, hash and (kind == 'device' and 1 or Kortz.boxes) or 0 do
                    local at = kind == 'device' and p.at or Kortz.around(p.at, i, Kortz.boxes, 3.0)
                    local o = CreateObjectNoOffset(hash, at.x, at.y, Heist.floor(at.x, at.y, at.z) + 0.05, false, false, false)
                    if o ~= 0 then
                        SetEntityHeading(o, p.at.w)
                        PlaceObjectOnGroundProperly(o)
                        FreezeEntityPosition(o, true)
                        list[#list + 1] = o
                    end
                end
                if hash then SetModelAsNoLongerNeeded(hash) end
            elseif not near and props[kind] then dropProps(kind) end
        end
    end
end)

---------------------------------------------------------------- the map
local photoBlips = {}
AddEventHandler('rsg-kortzheist:client:changed', function(h)
    local plan = h and h.state == 'plan' and h or nil
    for name, p in pairs(Kortz.scout) do
        local want = plan and not plan.scouted[name]
        if want and not photoBlips[name] then
            photoBlips[name] = Heist.blip(p, { sprite = 184, colour = 47, scale = 0.7 }, 'blip_photo')
        elseif not want and photoBlips[name] then
            Heist.unblip(photoBlips[name])
            photoBlips[name] = nil
        end
    end
    for _, kind in ipairs({ 'code', 'device', 'cutter' }) do if plan then setup(plan, kind) else forget(kind) end end
    if not plan then Heist.endCamera() end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    Heist.endCamera()
    for _, b in pairs(photoBlips) do Heist.unblip(b) end
    for _, kind in ipairs({ 'code', 'device', 'cutter' }) do forget(kind) end
end)
