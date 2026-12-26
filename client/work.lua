-- What the crew does with their hands: searching, taking art, and the three puzzles. The server gives the task and checks the result.
local SWAP = 'anim@scripted@kortz@ig7_swap_art@male@'
local CUT = 'anim@scripted@kortz@ig3_painting_no_step@male@'
local CUT_OLD = 'anim_heist@hs3f@ig11_steal_painting@male@'
local SMASH = 'anim@scripted@kortz@ig10_meth_smash_glass@male@'
local DEVICE = 'anim@scripted@kortz@ig6_attach_device@male@'
local CODE = 'anim@scripted@kortz@ig4_vault_codes@male@'
local SEARCH, SEARCH_CLIP = 'mini@repair', 'fixing_a_ped'
local game -- the promise of the page that is open

-- The clips of the swap, in the game's own order.
local SWAP_CLIPS = { 'take_painting', 'clip_01_extract', 'clip_01_action', 'clip_02_extract', 'clip_02_action', 'clip_03_extract', 'clip_03_action', 'clip_04_extract', 'swap_painting', 'roll_painting',
    'hammer_enter', 'hammer_01_hit_01', 'hammer_01_action', 'hammer_02_hit_01', 'hammer_02_action', 'hammer_03_hit_01', 'hammer_03_action', 'hammer_04_hit_01', 'hang_painting' }
local CUT_CLIPS = { 'ver_01_top_left_enter', 'ver_01_cutting_top_left_to_right', 'ver_01_cutting_right_top_to_bottom', 'ver_01_cutting_bottom_right_to_left', 'ver_01_cutting_left_top_to_bottom' }

local function has(dict) return DoesAnimDictExist(dict) and Heist.dict(dict) end
local function drop(...) for _, obj in pairs({ ... }) do if obj and obj ~= 0 and DoesEntityExist(obj) then DeleteEntity(obj) end end end
local function hold(name, bone, ...)
    local model = Heist.model(name)
    if not model then return end
    local ped = PlayerPedId()
    local p = GetEntityCoords(ped)
    local obj = CreateObject(model, p.x, p.y, p.z - 5.0, false, false, false)
    SetModelAsNoLongerNeeded(model)
    if obj == 0 then return end
    SetEntityCollision(obj, false, false)
    local x, y, z = ...
    AttachEntityToEntity(obj, ped, GetPedBoneIndex(ped, bone), x or 0.0, y or 0.0, z or 0.0, 0.0, 0.0, 0.0, false, false, false, false, 2, true)
    return obj
end
local function face(pos)
    local ped = PlayerPedId()
    local at = GetEntityCoords(ped)
    TaskAchieveHeading(ped, GetHeadingFromVector_2d(pos.x - at.x, pos.y - at.y), 500)
    Wait(500)
end

---------------------------------------------------------------- how each piece of work looks: returns what plays the animation in every picture, and what ends it
-- Clips one after the other; the last one stays. scene: the swap has a fixed place, the others play where the player stands.
local function sequence(dict, clips, ms, scene)
    local ped, i, till = PlayerPedId(), 0, 0
    -- The game's animation and the time the server wants do not have the same length, so all clips are stretched to fit.
    local total = 0
    for _, c in ipairs(clips) do total = total + math.max(0.1, GetAnimDuration(dict, c .. (scene and scene.suffix or ''))) * 1000 end
    local rate = math.max(0.5, math.min(2.5, total / ms))
    return function()
        if GetGameTimer() < till or i >= #clips then return end
        i = i + 1
        local clip = clips[i] .. (scene and scene.suffix or '')
        till = GetGameTimer() + math.floor(math.max(0.1, GetAnimDuration(dict, clip)) * 1000 / rate) - 30
        if scene then
            local id = CreateSynchronizedScene(scene.pos.x, scene.pos.y, scene.pos.z, 0.0, 0.0, scene.heading, 2)
            SetSynchronizedSceneHoldLastFrame(id, true)
            TaskSynchronizedScene(ped, id, dict, clip, 4.0, -4.0, 0, 0, 1000.0, 0)
            if scene.obj and DoesEntityExist(scene.obj) then PlaySynchronizedEntityAnim(scene.obj, id, clips[i] .. '_painting', dict, 1000.0, -1000.0, 0, 1000.0) end
            SetSynchronizedSceneRate(id, rate)
        else TaskPlayAnim(ped, dict, clip, 4.0, -4.0, -1, 2, 0.0, false, false, false) end
    end
end
local function loop(dict, clip)
    local ped = PlayerPedId()
    return function() if not IsEntityPlayingAnim(ped, dict, clip, 3) then TaskPlayAnim(ped, dict, clip, 4.0, -4.0, -1, 1, 0.0, false, false, false) end end
end
local function look(kind, n, res)
    local s, h = Heist.scene, Heist.now
    if kind == 'main' or kind == 'piece' and h.pieces[n].kind ~= 'case' then
        local pos = kind == 'main' and Kortz.main.scene or Kortz.piece(h.pieces[n])[2]
        face(pos)
        if kind == 'main' and not res.cut and has(SWAP) then
            local obj = s.main and s.main.obj
            local heading = (obj and DoesEntityExist(obj) and GetEntityHeading(obj) or Kortz.main.heading) + 90.0 -- the game's own rule: minus 270
            return sequence(SWAP, SWAP_CLIPS, res.ms, { pos = Kortz.main.scene, heading = heading, suffix = '_player', obj = obj }), SWAP
        end
        local dict = has(CUT) and CUT or has(CUT_OLD) and CUT_OLD
        if dict then return sequence(dict, CUT_CLIPS, res.ms), dict, hold('w_me_switchblade', 28422) end
    elseif kind == 'piece' then
        face(Kortz.piece(h.pieces[n])[2])
        if not h.cutter and has(SMASH) then
            local p = Kortz.piece(h.pieces[n])[2]
            PlaySoundFromCoord(-1, 'SMASH_CABINET_PLAYER', p.x, p.y, p.z, 'JEWEL_HEIST_SOUNDS', false, 0, false)
            return sequence(SMASH, { 'smash_case_a' }, res.ms), SMASH
        end
    end
    if Heist.dict(SEARCH) then return loop(SEARCH, SEARCH_CLIP), SEARCH end
    return function() end
end

-- Something that takes time. X stops it.
function Heist.timed(kind, n)
    Heist.doing(function()
        local ped, s = PlayerPedId(), Heist.scene
        local res = Heist.call('work', kind, n)
        if not res then return end
        SetCurrentPedWeapon(ped, `WEAPON_UNARMED`, true)
        if s then s.working = true end
        local from = GetEntityCoords(ped)
        local start = GetGameTimer()
        local play, dict, tool = look(kind, n, res)
        local ok = true
        while GetGameTimer() - start < res.ms do
            Wait(0)
            play()
            Heist.help('prompt_working')
            for _, c in ipairs({ 24, 25, 22, 23, 30, 31, 38, 44, 73, 140, 141, 142 }) do DisableControlAction(0, c, true) end
            Heist.extra({ { L('panel_work'), math.min(99, math.floor((GetGameTimer() - start) / res.ms * 100)) .. '%' } })
            local h = Heist.now
            if Heist.scene ~= s or not h or Heist.dead() or IsPedRagdoll(ped) or IsDisabledControlJustPressed(0, 73) then ok = false break end
        end
        Heist.extra(nil)
        if not Heist.dead() then ClearPedTasks(ped) end
        drop(tool)
        if dict then RemoveAnimDict(dict) end
        if s then s.working = nil end
        if ok then
            if kind == 'main' and #(GetEntityCoords(ped) - from) > Config.Reach then SetEntityCoordsNoOffset(ped, from.x, from.y, from.z, false, false, false) end -- the scene can move the player a little
            Heist.call('done')
        else Callback.await('stop') end
        if kind ~= 'main' or Heist.scene ~= s or not s.main or not s.main.obj or not DoesEntityExist(s.main.obj) then return end
        StopSynchronizedEntityAnim(s.main.obj, -1000.0, true)
        FreezeEntityPosition(s.main.obj, true)
        if ok and res.cut then Heist.hideArt(s.main, true) end
    end)
end

---------------------------------------------------------------- the page of a puzzle: keys only, the mouse is not needed
local function closeGame(result)
    local p = game
    if not p then return end
    game = nil
    SetNuiFocusKeepInput(false)
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'gameClose' })
    p:resolve(result or false)
end

-- Shows a puzzle and waits for its end: true (solved) or false (stopped).
local function play(data, at)
    closeGame(false)
    local p = promise.new()
    game = p
    data.action, data.labels = 'game', LocaleTable()
    SendNUIMessage(data)
    SetNuiFocus(true, false)
    SetNuiFocusKeepInput(true)
    CreateThread(function()
        while game == p do
            DisableAllControlActions(0)
            EnableControlAction(0, 249, true) -- push-to-talk
            EnableControlAction(0, 1, true)
            EnableControlAction(0, 2, true)
            local pos = GetEntityCoords(PlayerPedId())
            if Heist.dead() or not Heist.scene or IsPedRagdoll(PlayerPedId()) or #(vector2(pos.x, pos.y) - vector2(at.x, at.y)) > Config.Reach + 1.5 then closeGame(false) end
            Wait(0)
        end
    end)
    return Citizen.Await(p)
end
RegisterNUICallback('gameEnd', function(d, cb) cb({}) closeGame(type(d) == 'table' and d.done == true) end)
RegisterNUICallback('gameTry', function(d, cb) cb(game and type(d) == 'table' and Callback.await('try', d.value) or { ok = false, err = 'err_generic' }) end)

-- A puzzle of rsg-puzzles. Waits for its end: 'solved', 'failed' or 'stopped', also when that resource is restarted meanwhile.
local function shared(id, at, reach)
    local how, done
    CreateThread(function()
        local ok, res = pcall(function() return exports['rsg-puzzles']:Play(id, { at = at, reach = reach }) end)
        how, done = ok and res, true
    end)
    while not done and GetResourceState('rsg-puzzles') == 'started' do Wait(50) end
    return how or 'stopped'
end

function Heist.puzzle(kind, at)
    Heist.doing(function()
        local ped = PlayerPedId()
        local res = Heist.call('work', kind, 1)
        if not res then return end
        SetCurrentPedWeapon(ped, `WEAPON_UNARMED`, true)
        TaskAchieveHeading(ped, at.w, 500)
        Wait(500)
        local dict, clip = kind == 'computer' and CODE or DEVICE, kind == 'computer' and 'idle' or 'idle_player'
        local tool
        if has(dict) then
            TaskPlayAnim(ped, dict, clip, 4.0, -4.0, -1, 1, 0.0, false, false, false)
            if kind ~= 'computer' then tool = hold('m61_hackdevice_01a', 28422) end
        else dict = nil end
        res.kind, res.code = kind, Heist.now and Heist.now.code
        local done
        if res.id then
            local how = shared(res.id, at, Config.Reach + 1.5)
            done = how ~= 'stopped' and Heist.call('puzzleDone') ~= nil
        else done = play(res, at) end
        if done then PlaySoundFrontend(-1, 'Hack_Success', 'DLC_HEIST_BIOLAB_PREP_HACKING_SOUNDS', true) else Callback.await('stop') end
        if not Heist.dead() then ClearPedTasks(ped) end
        drop(tool)
        if dict then RemoveAnimDict(dict) end
    end)
end

AddEventHandler('rsg-kortzheist:client:changed', function(h)
    if not h or h.state ~= 'in' then
        closeGame(false)
        if Heist.busy and GetResourceState('rsg-puzzles') == 'started' then exports['rsg-puzzles']:Stop() end
    end
end)
AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() and game then
        SetNuiFocusKeepInput(false)
        SetNuiFocus(false, false)
    end
end)
