-- The Kortz Center heist. The server owns all of it: the plans, what was scouted and prepared, who is inside, the puzzles, what is left to take,
-- what everybody carries, and the pay. The clients show it and ask.
local core = exports['rsg-core']
local RES = GetCurrentResourceName()
local BUCKET = 7600
local plans = {}            -- [id] = plan or heist
local running               -- the heist whose crew is in the museum or on the way to the buyer
local crewOf = {}           -- [src] = the plan or heist they take part in
local cooldown = {}         -- [citizenid] = time they went in
local museumFree = 0        -- time from which the next crew can go in
local nextId = 0

local blocked = {}
for _, job in ipairs(Config.BlockedJobs) do blocked[job] = true end
local function hash(name) return joaat(name) & 0xFFFFFFFF end
local guardModels = { [hash(Config.Guards.model)] = true, [hash(Config.Guards.spare)] = true }
local gangModel = { [hash(Config.Guards.gang)] = true, [hash(Config.Guards.spare)] = true }

---------------------------------------------------------------- places that staff moved
local moved = {}
do
    local raw = LoadResourceFile(RES, 'positions.json')
    local list = raw and raw ~= '' and json.decode(raw) or {}
    for name, p in pairs(type(list) == 'table' and list or {}) do
        if Kortz.spots[name] and type(p) == 'table' and #p == 4 then
            moved[name] = p
            Kortz.spots[name] = vector4(p[1] + 0.0, p[2] + 0.0, p[3] + 0.0, p[4] + 0.0)
        end
    end
end
Callback.register('spots', function() return moved end)

---------------------------------------------------------------- small things
local function fail(err, arg) return { ok = false, err = err, arg = arg } end
local function notify(src, key, kind, icon, ...) core:Notify(src, { description = L(key, ...), type = kind, icon = icon or 'lock' }) end
local function flat(a, b) return #(vector2(a.x, a.y) - vector2(b.x, b.y)) end
local function posOf(src)
    local ped = GetPlayerPed(src)
    if ped and ped ~= 0 then return GetEntityCoords(ped), ped end
end
local function int(v, min, max)
    v = math.tointeger(v)
    return v and v >= min and v <= max and v or nil
end
-- Close enough to a point on the floor or on a wall. The position of a player is about a metre above their feet.
local function near(src, p, dist, height)
    local pos = posOf(src)
    return pos ~= nil and flat(pos, p) <= dist + 1.5 and math.abs(pos.z - p.z) < (height or 3.0)
end
local function anticheat() return GetResourceState('rsg-anticheat') == 'started' and exports['rsg-anticheat'] or nil end
local function grace(src) local a = anticheat() if a then a:Grace(src, 12) end end
-- Cuffed or in jail (rsg-police).
local function held(src)
    if GetResourceState('rsg-police') ~= 'started' then return false end
    local ok, yes = pcall(function() return exports['rsg-police']:IsCuffed(src) or exports['rsg-police']:IsJailed(src) end)
    return ok and yes == true
end
local function jobOf(src)
    local j = core:GetJob(src)
    return j and j.name or ''
end
local function nameOf(src)
    local d = core:GetPlayerData(src)
    local c = d and d.charinfo
    return c and ('%s %s'):format(c.firstname or '', c.lastname or '') or '?'
end
local function police()
    local list = {}
    for _, id in ipairs(GetPlayers()) do
        id = tonumber(id)
        if jobOf(id) == Config.Police.job then list[#list + 1] = id end
    end
    return list
end
-- Officers on duty, for Config.MinPolice. Without rsg-police everybody working the job counts.
local function onDuty()
    if GetResourceState('rsg-police') == 'started' then
        local ok, list = pcall(function() return exports['rsg-police']:GetOfficers() end)
        if ok and type(list) == 'table' then return #list end
    end
    return #police()
end
local function log(on, event, src, title, level, fields)
    if on then core:Log('kortzheist', event, { src = src, title = title, level = level, fields = fields }) end
end
local function shuffled(n)
    local list = {}
    for i = 1, n do list[i] = i end
    for i = n, 2, -1 do
        local j = math.random(i)
        list[i], list[j] = list[j], list[i]
    end
    return list
end

---------------------------------------------------------------- what everybody sees
-- state of a member: 'plan', 'cross' (on the way through the door), 'in', 'out' (on the way to the buyer), 'done' (there).
local function each(h, state, fn)
    local list = {}
    for src, m in pairs(h.members) do if not state or m.state == state then list[#list + 1] = src end end
    table.sort(list)
    for _, src in ipairs(list) do if h.members[src] then fn(src, h.members[src]) end end
end
local function count(h, state)
    local n = 0
    for _, m in pairs(h.members) do if not state or m.state == state then n = n + 1 end end
    return n
end

local function info(h, src)
    local m, crew, bags, pieces = h.members[src], {}, {}, {}
    each(h, nil, function(id, o) crew[#crew + 1] = { id = id, name = o.name, state = o.state, bag = o.bag, main = o.main, leader = id == h.leader } end)
    for id, b in pairs(h.bags) do bags[#bags + 1] = { id = id, pos = b.pos, main = b.main } end
    for i, p in ipairs(h.pieces or {}) do pieces[i] = { kind = p.kind, n = p.n, gone = p.gone, by = p.by } end
    local now, inside = os.time(), m.state ~= 'plan'
    local prep = {}
    for kind, p in pairs(h.prep) do
        prep[kind] = { done = p.done, at = (kind ~= 'code' or p.near) and not p.done and p.at or nil, area = kind == 'code' and not p.done and p.area or nil, plate = p.plate, tried = p.tried }
    end
    return { id = h.id, way = h.way, loud = h.way and Config.Ways[h.way].loud or false, stage = h.stage, state = m.state, bag = m.bag, count = m.pieces, main = m.main, leader = h.leader == src, crew = crew,
        scouted = h.scouted, prep = not inside and prep or nil, code = h.prep.code.done and h.code or nil, cutter = h.prep.cutter.done == true, alarm = h.alarm ~= nil, pieces = pieces, bags = bags,
        guards = h.guards, art = h.art, mainGone = h.mainGone or h.mainBy ~= nil, mainCut = h.mainCut, buyer = m.state == 'out' and Kortz.buyers[h.buyer] or nil, left = m.till and math.max(0, m.till - now) or nil,
        hold = h.holdTill and not h.alarm and math.max(0, h.holdTill - now) or nil }
end
local function send(h, src) TriggerClientEvent('rsg-kortzheist:client:heist', src, info(h, src)) end
local function sync(h) if plans[h.id] == h then each(h, nil, function(src) send(h, src) end) end end
local function tell(h, state, key, kind, icon, ...)
    local args = table.pack(...)
    each(h, state, function(src) notify(src, key, kind, icon, table.unpack(args, 1, args.n)) end)
end

---------------------------------------------------------------- the end
local function remove(ent) if ent and DoesEntityExist(ent) then DeleteEntity(ent) end end
local function removeGuards(h)
    for _, ent in ipairs(h.ents) do remove(ent) end
    h.ents, h.guards, h.waves, h.host = {}, {}, {}, nil
end

local function reputation(src)
    if type(Config.Reputation) ~= 'table' or GetResourceState('rsg-reputation') ~= 'started' then return end
    CreateThread(function()
        for track, points in pairs(Config.Reputation) do
            local ok, err = pcall(function()
                if points > 0 then exports['rsg-reputation']:Add(src, track, points, 'crime_kortzheist')
                elseif points < 0 then exports['rsg-reputation']:Remove(src, track, -points, 'crime_kortzheist') end
            end)
            if not ok then print(('^1[rsg-kortzheist] reputation failed: %s^0'):format(err)) end
        end
    end)
end

-- Closes the plan or the heist. Whoever reached the buyer shares what was brought there.
local function finish(h)
    if plans[h.id] ~= h then return end
    plans[h.id] = nil -- first of all, so that nothing is paid twice
    if running == h then running = nil end
    removeGuards(h)
    remove(h.prep.code.car)
    local paid, names = {}, {}
    each(h, nil, function(src, m)
        crewOf[src] = nil
        TriggerClientEvent('rsg-kortzheist:client:heist', src, nil)
        if m.state == 'done' then paid[#paid + 1] = src names[#names + 1] = m.name end
    end)
    if h.stage == 'plan' then return end
    museumFree = os.time() + Config.MuseumCooldown * 60
    local pot = #paid > 0 and h.pot > 0 and math.floor(Economy.Price('fare', h.pot)) or 0
    local share = #paid > 0 and pot // #paid or 0
    if share < 1 then
        for _, src in ipairs(paid) do notify(src, 'paid_nothing', 'warn', 'money') end
        return log(Config.LogLost, 'lost', h.leader, 'Kortz Center heist failed', 'info', { { name = 'Way in', value = h.way }, { name = 'Crew', value = h.names } })
    end
    for _, src in ipairs(paid) do
        if core:AddMoney(src, Config.PayTo, share, 'crime:kortzheist') then
            notify(src, 'paid', 'success', 'money', share, #paid)
            reputation(src)
        else
            notify(src, 'err_generic', 'error')
        end
    end
    log(Config.LogPaid, 'paid', h.leader, 'Kortz Center heist paid', 'success', { { name = 'Way in', value = h.way }, { name = 'Vault painting', value = h.mainSold and 'yes' or 'no' },
        { name = 'Paid', value = ('$%d to each of %d'):format(share, #paid) }, { name = 'Paid to', value = table.concat(names, ', ') }, { name = 'Crew', value = h.names } })
end

-- Nobody left who can still bring something: the heist is over.
local function check(h)
    if plans[h.id] ~= h then return end
    if h.stage == 'plan' then
        if count(h) == 0 and not next(h.away) then return finish(h) end
        return sync(h)
    end
    if count(h, 'in') + count(h, 'cross') + count(h, 'out') == 0 then return finish(h) end
    if h.pot == 0 and count(h, 'in') + count(h, 'cross') == 0 then
        local loot = false
        each(h, 'out', function(_, m) loot = loot or m.bag > 0 end)
        if not loot then -- everybody came out with empty hands
            tell(h, 'out', 'nothing', 'warn')
            return finish(h)
        end
    end
    sync(h)
end

-- Ends what a member was doing, without a result.
local function stopWork(h, src)
    local m = h.members[src]
    local w = m and m.work
    if not w then return false end
    m.work = nil
    if w.piece then w.piece.by = nil end
    if w.kind == 'main' then h.mainBy = nil end
    return true
end
local function working(h, kind, n)
    for _, m in pairs(h.members) do if m.work and m.work.kind == kind and m.work.n == n then return true end end
    return false
end

---------------------------------------------------------------- alarm and guards
-- What the security cameras of rsg-cctv make of the alarm: nil (no cameras, or no rsg-cctv), true (they saw it) or false (they are dark, and
-- the police already got a vague warning instead of this one).
local function cameras(people)
    if GetResourceState('rsg-cctv') ~= 'started' then return nil end
    local ok, res = pcall(function() return exports['rsg-cctv']:Alarm('kortz', people, 'robbery') end)
    if ok then return res end
end
local function alarm(h)
    if h.alarm or running ~= h then return end
    h.alarm = os.time()
    tell(h, 'in', 'alarm', 'warn', 'bell')
    if not Config.Police.alert then return end
    local people = {}
    for src in pairs(h.members) do people[#people + 1] = src end
    if cameras(people) ~= false then
        for _, id in ipairs(police()) do TriggerClientEvent('rsg-kortzheist:client:police', id) end
    end
end

-- One player makes the guards with their game. wave 0 is the shift on duty, 1 and 2 are reinforcements, 'prep' stands around the crate.
local function guardsFor(wave)
    if wave == 'prep' then return math.min(Config.PrepGuards, 6) end
    return wave == 0 and Kortz.guards or math.min(Config.Guards.reinforcements, #Kortz.reinforcements[wave])
end
local function addWave(h, wave) if guardsFor(wave) > 0 then h.waves[#h.waves + 1] = wave end end
local function askHost(h)
    local wave = h.waves[1]
    if wave == nil then return end
    local prep, pick, last = wave == 'prep', nil, nil
    each(h, prep and 'plan' or 'in', function(src, m)
        if core:IsDead(src) ~= false or not (prep and near(src, h.prep.device.at, 90.0, 40.0) and GetPlayerRoutingBucket(src) == 0 or not prep and m.ready) then return end
        if src == h.lastHost then last = src else pick = pick or src end
    end)
    pick = pick or last
    if not pick then return end
    h.host, h.hostAt, h.lastHost = pick, os.time(), pick
    TriggerClientEvent('rsg-kortzheist:client:host', pick, { id = h.id, wave = wave, count = guardsFor(wave), at = prep and h.prep.device.at or nil })
end

Callback.register('guards', function(src, id, wave, nets)
    local h = crewOf[src]
    if not h or h.id ~= id or h.host ~= src or h.waves[1] ~= wave or type(nets) ~= 'table' or #nets ~= guardsFor(wave) then return false end
    local prep = wave == 'prep'
    local centre, range, bucket, models = prep and vector3(h.prep.device.at.x, h.prep.device.at.y, h.prep.device.at.z) or Kortz.centre, prep and 40.0 or Kortz.range, prep and 0 or BUCKET, prep and gangModel or guardModels
    local ents, list, seen = {}, {}, {}
    for i = 1, #nets do
        local net, ent, tries = int(nets[i], 1, 65535), 0, 0
        if not net or seen[net] then return false end
        seen[net] = true
        repeat
            ent = NetworkGetEntityFromNetworkId(net)
            if ent and ent ~= 0 and DoesEntityExist(ent) then break end
            tries = tries + 1
            Wait(100)
        until tries > 30
        if not ent or ent == 0 or not DoesEntityExist(ent) or NetworkGetEntityOwner(ent) ~= src then return false end
        if GetEntityType(ent) ~= 1 or IsPedAPlayer(ent) or not models[GetEntityModel(ent) & 0xFFFFFFFF] then return false end
        if GetEntityRoutingBucket(ent) ~= bucket or #(GetEntityCoords(ent) - centre) > range then return false end
        ents[i], list[i] = ent, { net = net, spec = wave == 0 and i or nil, prep = prep or nil }
    end
    if plans[h.id] ~= h or h.host ~= src or h.waves[1] ~= wave then return false end
    table.remove(h.waves, 1)
    h.host = nil
    for i, ent in ipairs(ents) do h.ents[#h.ents + 1] = ent h.guards[#h.guards + 1] = list[i] end
    sync(h)
    return true
end)

---------------------------------------------------------------- leaving
-- Takes a member out of the museum. how: 'exit' (walked out), 'late' (put outside by the server) or nil (they are elsewhere already).
local function leave(src, how, way)
    local h = crewOf[src]
    local m = h and h.members[src]
    if not m or (m.state ~= 'in' and m.state ~= 'cross') then return end
    stopWork(h, src)
    local pos = posOf(src)
    if GetPlayerRoutingBucket(src) == BUCKET then SetPlayerRoutingBucket(src, 0) end
    if h.host == src then h.host = nil end
    if how == 'exit' then
        grace(src)
        m.state, m.leftAt, m.from, m.till = 'out', os.time(), way, os.time() + Config.EscapeMinutes * 60
        h.buyer = h.buyer or math.random(#Kortz.buyers)
        return check(h)
    end
    if how == 'late' then grace(src) end
    if m.bag > 0 then
        if pos and #(pos - Kortz.centre) < Kortz.range then h.bags[m.no] = { pos = pos, value = m.bag, pieces = m.pieces, main = m.main } end
    end
    h.members[src], crewOf[src] = nil, nil
    TriggerClientEvent('rsg-kortzheist:client:left', src, how == 'late' and h.way or nil)
    TriggerClientEvent('rsg-kortzheist:client:heist', src, nil)
    check(h)
end

-- Out of the crew, whatever they were doing. away: they disconnected, and can come back while it is still a plan.
local function drop(src, key, away)
    local h = crewOf[src]
    local m = h and h.members[src]
    if not m then return end
    if m.state == 'in' or m.state == 'cross' then return leave(src) end
    stopWork(h, src)
    if h.host == src then h.host = nil end
    h.members[src], crewOf[src] = nil, nil
    if h.stage == 'plan' then
        if away then h.away[m.cid] = true end
        if h.leader == src then
            if not away then -- the leader ends the plan
                each(h, nil, function(id) notify(id, 'plan_off', 'warn') end)
                TriggerClientEvent('rsg-kortzheist:client:heist', src, nil)
                return finish(h)
            end
            h.leader = nil
            each(h, nil, function(id) h.leader = h.leader or id end) -- somebody else can go on until they are back
        end
    end
    TriggerClientEvent('rsg-kortzheist:client:heist', src, nil)
    if key then notify(src, key, 'error') end
    check(h)
end

---------------------------------------------------------------- plans
local function levelOk(src)
    if Config.Level <= 0 or GetResourceState('rsg-reputation') ~= 'started' then return true end
    local ok, has = pcall(function() return exports['rsg-reputation']:HasLevel(src, 'street', Config.Level) end)
    return ok and has == true
end
local function waitOf(src)
    local cid = core:GetCitizenId(src)
    return math.max(0, math.ceil(((cooldown[cid] or 0) + Config.PlayerCooldown * 60 - os.time()) / 60))
end
local function price(way) return math.floor(Economy.Price('fare', Config.Ways[way].cost, 'cost')) end

local function newMember(h, src)
    h.nextNo = h.nextNo + 1
    local cid = core:GetCitizenId(src)
    h.members[src] = { no = h.nextNo, name = nameOf(src), cid = cid, state = 'plan', bag = 0, pieces = 0, main = false }
    h.away[cid] = nil
    crewOf[src] = h
    if h.owner == cid or not h.leader then h.leader = src end
end

-- Somebody who disconnected while their crew was preparing is in it again.
local function comeBack(src)
    local cid = core:GetCitizenId(src)
    if not cid or crewOf[src] then return end
    for _, h in pairs(plans) do
        if h.stage == 'plan' and h.away[cid] then
            newMember(h, src)
            notify(src, 'plan_back', 'info', 'star')
            return sync(h)
        end
    end
end

-- A place for a preparation that no other crew has, when there is one.
local function site(kind)
    local taken = {}
    for _, h in pairs(plans) do taken[h.prep[kind].n] = true end
    local list = shuffled(#Kortz.prep[kind])
    for _, n in ipairs(list) do if not taken[n] then return { n = n, at = Kortz.prep[kind][n] } end end
    return { n = list[1], at = Kortz.prep[kind][list[1]] }
end

local function newPlan(src, staffWay)
    nextId = nextId + 1
    local h = { id = nextId, owner = core:GetCitizenId(src), stage = 'plan', members = {}, away = {}, nextNo = 0, till = os.time() + Config.PlanMinutes * 60, staff = staffWay and true or nil,
        scouted = {}, bags = {}, ents = {}, guards = {}, waves = {}, pot = 0, prep = { code = site('code'), device = site('device'), cutter = site('cutter') } }
    h.code = ('%06d'):format(math.random(0, 999999))
    local c, a = h.prep.code, math.random() * 6.28
    c.plate = ('KC %03d'):format(math.random(100, 999))
    c.area = vector3(c.at.x + math.cos(a) * Config.Prep.radius * 0.6, c.at.y + math.sin(a) * Config.Prep.radius * 0.6, c.at.z)
    h.prep.cutter.box, h.prep.cutter.tried = math.random(Kortz.boxes), {}
    if staffWay then
        h.way = staffWay
        for name in pairs(Kortz.scout) do h.scouted[name] = true end
        for _, p in pairs(h.prep) do p.done = true end
    end
    plans[h.id] = h
    newMember(h, src)
    return h
end

-- What stops somebody from taking part, or nil.
local function refuse(src)
    local _, ped = posOf(src)
    if not core:GetCitizenId(src) or core:IsDead(src) or not ped then return 'err_generic' end
    if GetPlayerRoutingBucket(src) ~= 0 or not near(src, Kortz.spots.planner, 3.0) then return 'err_far' end
    if held(src) then return 'err_cuffed' end
    if blocked[jobOf(src)] then return 'err_job' end
end

local function ready(h) return h.prep.code.done and h.prep.device.done end
local function page(src)
    local h, now = crewOf[src], os.time()
    local d = { ok = true, wait = waitOf(src), max = Config.MaxCrew, need = not levelOk(src) and Config.Level or nil, museum = running and -1 or math.max(0, math.ceil((museumFree - now) / 60)), ways = {} }
    for way in pairs(Config.Ways) do d.ways[way] = { cost = price(way), loud = Config.Ways[way].loud } end
    if h and h.stage ~= 'plan' then d.busy = true return d end
    if h then
        d.plan = { leader = h.leader == src, way = h.way, scouted = h.scouted, prep = {}, ready = ready(h) == true, crew = {}, left = math.max(1, math.ceil((h.till - now) / 60)) }
        for kind, p in pairs(h.prep) do d.plan.prep[kind] = p.done == true end
        each(h, nil, function(id, m) d.plan.crew[#d.plan.crew + 1] = { id = id, name = m.name, leader = id == h.leader, you = id == src } end)
        return d
    end
    d.open = {}
    local total = 0
    for id, p in pairs(plans) do
        if p.stage == 'plan' then
            total = total + 1
            if p.leader then d.open[#d.open + 1] = { id = id, name = p.members[p.leader].name, crew = count(p) } end
        end
    end
    table.sort(d.open, function(a, b) return a.id < b.id end)
    d.full = total >= Config.MaxPlans
    return d
end

Callback.register('open', function(src)
    comeBack(src)
    local why = refuse(src)
    if why then return fail(why) end
    return page(src)
end)
Callback.register('plan', function(src)
    local why = refuse(src)
    if why then return fail(why) end
    if crewOf[src] then return page(src) end
    local total = 0
    for _, p in pairs(plans) do if p.stage == 'plan' then total = total + 1 end end
    if total >= Config.MaxPlans then return fail('err_busy') end
    if waitOf(src) > 0 then return fail('err_cooldown', waitOf(src)) end
    if not levelOk(src) then return fail('err_level', Config.Level) end
    sync(newPlan(src))
    notify(src, 'plan_made', 'success', 'star')
    return page(src)
end)
Callback.register('way', function(src, way)
    local why = refuse(src)
    if why then return fail(why) end
    local h = crewOf[src]
    if not h or h.stage ~= 'plan' or h.leader ~= src or type(way) ~= 'string' or not Config.Ways[way] then return fail('err_generic') end
    if not h.scouted[way] then return fail('err_photo') end
    h.way = way
    sync(h)
    return page(src)
end)
Callback.register('join', function(src, id)
    local why = refuse(src)
    if why then return fail(why) end
    if crewOf[src] then return page(src) end
    local h = plans[int(id, 1, 1 << 30) or 0]
    if not h or h.stage ~= 'plan' then return fail('err_noplan') end
    if count(h) >= Config.MaxCrew then return fail('err_full') end
    if waitOf(src) > 0 then return fail('err_cooldown', waitOf(src)) end
    newMember(h, src)
    sync(h)
    each(h, nil, function(other) if other ~= src then notify(other, 'joined', 'info', 'star', h.members[src].name) end end)
    return page(src)
end)
Callback.register('quit', function(src)
    local h = crewOf[src]
    if not h or h.stage ~= 'plan' then return fail('err_generic') end
    drop(src)
    return page(src)
end)
Callback.register('kick', function(src, id)
    local h = crewOf[src]
    id = int(id, 1, 65535)
    if not h or h.stage ~= 'plan' or h.leader ~= src or not id or id == src or not h.members[id] then return fail('err_generic') end
    drop(id, 'kicked')
    return page(src)
end)

---------------------------------------------------------------- scouting
Callback.register('photo', function(src, name)
    local h = crewOf[src]
    local p = type(name) == 'string' and Kortz.scout[name]
    local _, ped = posOf(src)
    if not h or h.stage ~= 'plan' or not p or core:IsDead(src) ~= false or GetPlayerRoutingBucket(src) ~= 0 or GetVehiclePedIsIn(ped, false) ~= 0 then return fail('err_generic') end
    if h.scouted[name] then return { ok = true } end
    if not near(src, p, Config.PhotoRange, 40.0) then return fail('err_photo_far') end
    h.scouted[name] = true
    sync(h)
    tell(h, 'plan', 'photo_' .. name, 'success', 'star')
    return { ok = true }
end)

---------------------------------------------------------------- everything that takes time: preparations, puzzles and art
-- The member, when they are on their feet and in the right world for the stage.
local function active(src)
    local h = crewOf[src]
    local m = h and h.members[src]
    if not m or core:IsDead(src) ~= false then return end
    if m.state == 'plan' and GetPlayerRoutingBucket(src) == 0 or m.state == 'in' and GetPlayerRoutingBucket(src) == BUCKET then return h, m end
end

-- A puzzle of rsg-puzzles for a player: its number, or nil when it cannot be used. Its result can be asked once.
local function newPuzzle(src, kind, level)
    if GetResourceState('rsg-puzzles') ~= 'started' then return nil end
    local ok, id = pcall(function() return exports['rsg-puzzles']:Create(src, kind, level) end)
    return ok and id or nil
end
local function puzzleResult(src, id)
    local ok, how = pcall(function() return exports['rsg-puzzles']:Result(src, id) end)
    return ok and how or nil
end
-- What the laser panel or the vault door asks for in this heist: a number from rsg-puzzles, or nil for the heist's own puzzle.
local function otherPuzzle(h, w, src)
    local list = Config.Puzzles[w.kind] or {}
    h.puzzles = h.puzzles or {}
    h.puzzles[w.kind] = h.puzzles[w.kind] or list[math.random(math.max(1, #list))] or 'own'
    local kind = h.puzzles[w.kind]
    if kind == 'circuit' or kind == 'password' then w.id = newPuzzle(src, kind, Config.Puzzles.level) end
    return w.id
end

local function puzzle() -- which four pieces belong to the fingerprint
    local target, pieces, answer = math.random(1, 99999), {}, {}
    for part = 1, 4 do
        pieces[#pieces + 1] = { seed = target, part = part }
        pieces[#pieces + 1] = { seed = target + math.random(1, 9) * 100003, part = part }
    end
    local list = {}
    for i, j in ipairs(shuffled(8)) do list[i] = pieces[j] end
    for i, p in ipairs(list) do if p.seed == target then answer[i] = true end end
    return { target = target, pieces = list }, answer
end

-- The laser grid: 4 by 4 switches. Pressing one also flips its neighbours. It starts solved and is mixed up, so it can always be solved.
local function press(grid, n)
    local x, y = (n - 1) % 4, (n - 1) // 4
    for _, d in ipairs({ { 0, 0 }, { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
        local a, b = x + d[1], y + d[2]
        if a >= 0 and a < 4 and b >= 0 and b < 4 then
            local i = b * 4 + a + 1
            grid[i] = not grid[i]
        end
    end
end
local function lit(grid) for i = 1, 16 do if grid[i] then return true end end return false end
local function newGrid()
    local grid = {}
    for i = 1, 16 do grid[i] = false end
    repeat
        local order = shuffled(16)
        for i = 1, math.max(1, math.min(16, Config.Grid.presses)) do press(grid, order[i]) end
    until lit(grid)
    return grid
end

local function room(m) return m.pieces < Config.Pieces end
local function take(h, m, value, main)
    m.bag = m.bag + value
    if main then m.main = true else m.pieces = m.pieces + 1 end
end
-- can: an error, or nil. at: where. seconds: how long at least. done: what comes of it. open: more for the player when it starts.
local WORK = {
    code = { state = 'plan', at = function(h) return h.prep.code.at end, seconds = function() return Config.Prep.code end,
        can = function(h) if h.prep.code.done then return 'err_generic' end end,
        done = function(h) h.prep.code.done = true tell(h, nil, 'got_code', 'success', 'star') end },
    device = { state = 'plan', at = function(h) return h.prep.device.at end, seconds = function() return Config.Prep.device end,
        can = function(h) if h.prep.device.done then return 'err_generic' end end,
        done = function(h) h.prep.device.done = true h.waves, h.host = {}, nil tell(h, nil, 'got_device', 'success', 'star') end },
    cutter = { state = 'plan', max = Kortz.boxes, at = function(h, n) return Kortz.around(h.prep.cutter.at, n, Kortz.boxes, 3.0) end, seconds = function() return Config.Prep.cutter end,
        can = function(h, n) if h.prep.cutter.done or h.prep.cutter.tried[n] then return 'err_generic' end end,
        done = function(h, _, n, src)
            local c = h.prep.cutter
            if n ~= c.box then
                c.tried[n] = true
                return notify(src, 'box_empty', 'info')
            end
            c.done = true
            tell(h, nil, 'got_cutter', 'success', 'star')
        end },
    -- inside: the three puzzles are answered with `try`
    computer = { stage = 'code', at = function() return Kortz.spots.computer end, try = true, open = function(_, w) w.tries = Config.Code.tries return { tries = w.tries } end },
    lasers = { stage = 'lasers', at = function() return Kortz.spots.laser_panel end, try = true, open = function(h, w, src)
        if otherPuzzle(h, w, src) then return { id = w.id } end
        w.grid = newGrid()
        return { grid = w.grid, seconds = Config.Grid.seconds }
    end },
    vault = { stage = 'door', at = function() return Kortz.spots.vault_pad end, try = true, open = function(h, w, src)
        if otherPuzzle(h, w, src) then return { id = w.id } end
        w.tries = Config.Hack.tries
        local p
        p, w.answer = puzzle()
        return { puzzle = p, tries = w.tries, seconds = Config.Hack.seconds }
    end },
    main = { stage = 'vault', at = function() return Kortz.spots.painting end, seconds = function(h) return h.alarm and Config.Main.cut or Config.Main.swap end,
        can = function(h) if h.mainGone then return 'err_generic' elseif h.mainBy then return 'err_taken' end end,
        open = function(h, _, src) h.mainBy, h.cutting = src, h.alarm ~= nil return { cut = h.cutting } end,
        done = function(h, m)
            h.mainBy, h.mainGone, h.mainCut = nil, true, h.cutting
            take(h, m, h.mainValue, true)
            tell(h, 'in', 'main_taken', 'success', 'star', m.name)
        end },
    piece = { stage = 'vault', max = 64, at = function(h, n) return h.pieces[n] and Kortz.piece(h.pieces[n])[2] end,
        seconds = function(h, n) return h.pieces[n].kind ~= 'case' and Config.Art.seconds or h.prep.cutter.done and Config.Case.cutter or Config.Case.smash end,
        can = function(h, n, m)
            local p = h.pieces[n]
            if not p or p.gone then return 'err_generic' elseif p.by then return 'err_taken' elseif not room(m) then return 'err_carry' end
        end,
        open = function(h, w, src)
            w.piece = h.pieces[w.n]
            w.piece.by = src
            if w.piece.kind == 'case' and not h.prep.cutter.done then alarm(h) end -- breaking glass
            return {}
        end,
        done = function(h, m, n, src)
            local p = h.pieces[n]
            p.by, p.gone = nil, true
            take(h, m, p.value)
            notify(src, 'piece_taken', 'success', 'money', p.value)
        end },
}

Callback.register('work', function(src, kind, n)
    local h, m = active(src)
    local d = type(kind) == 'string' and WORK[kind]
    if not h or not d or m.work then return fail('err_generic') end
    if d.state and m.state ~= d.state or d.stage and (m.state ~= 'in' or h.stage ~= d.stage) then return fail('err_generic') end
    n = d.max and int(n, 1, d.max) or 1
    local why = d.can and d.can(h, n, m)
    if why then return fail(why, why == 'err_carry' and Config.Pieces or nil) end
    local at = d.at(h, n)
    local _, ped = posOf(src)
    if not at or not near(src, at, Config.Reach) or GetVehiclePedIsIn(ped, false) ~= 0 then return fail('err_generic') end
    if working(h, kind, n) then return fail('err_taken') end
    local now = GetGameTimer()
    if d.try and h.lockedTill and h.lockedTill > now then return fail('err_locked', math.ceil((h.lockedTill - now) / 1000)) end
    local w = { kind = kind, n = n, at = now }
    m.work = w
    local extra = d.open and d.open(h, w, src) or {}
    w.seconds = d.seconds and d.seconds(h, n) or 0
    extra.ok, extra.ms = true, w.seconds * 1000
    if w.piece or kind == 'main' then sync(h) end
    return extra
end)

Callback.register('done', function(src)
    local h, m = active(src)
    local w = m and m.work
    local d = w and WORK[w.kind]
    if not d or d.try then return fail('err_generic') end
    if GetGameTimer() - w.at < w.seconds * 950 or not near(src, d.at(h, w.n), Config.Reach) or d.stage and h.stage ~= d.stage or d.state and (h.stage ~= 'plan' or d.can(h, w.n)) then
        stopWork(h, src)
        sync(h)
        return fail('err_generic')
    end
    m.work = nil
    d.done(h, m, w.n, src)
    sync(h)
    return { ok = true }
end)

Callback.register('stop', function(src)
    local h = crewOf[src]
    if not h or not stopWork(h, src) then return false end
    sync(h)
    return true
end)

local function openVault(h)
    h.stage, h.vaultAt = 'vault', os.time()
    local hold = Config.Ways[h.way].hold
    if hold > 0 then h.holdTill = h.vaultAt + hold end
    tell(h, 'in', 'vault_open', 'success', 'star')
end
local function lasersOff(h)
    h.stage = 'door'
    tell(h, 'in', 'lasers_off', 'success', 'star')
end
-- Solved: nobody else has to go on with the same puzzle.
local function solved(h, kind)
    for _, o in pairs(h.members) do if o.work and o.work.kind == kind then o.work = nil end end
    sync(h)
    return { ok = true }
end
-- An answer to one of the three puzzles.
local TRY = {
    computer = function(h, _, w, v)
        if type(v) ~= 'string' or #v ~= 6 or v:find('%D') then return nil end
        if v == h.code then h.stage = 'lasers' tell(h, 'in', 'lasers_next', 'success', 'star') return true end
        w.tries = w.tries - 1
        return false, 'code_wrong', Config.Code.lock
    end,
    lasers = function(h, _, w, v)
        if type(v) ~= 'table' or #v < 1 or #v > 200 then return nil end
        local grid = {}
        for i = 1, 16 do grid[i] = w.grid[i] end
        for i = 1, #v do
            local n = int(v[i], 1, 16)
            if not n then return nil end
            press(grid, n)
        end
        if lit(grid) then return nil end
        lasersOff(h)
        return true
    end,
    vault = function(h, _, w, v)
        if type(v) ~= 'table' or #v ~= 4 then return nil end
        local right, seen = 0, {}
        for i = 1, 4 do
            local p = int(v[i], 1, 8)
            if not p or seen[p] then return nil end
            seen[p] = true
            if w.answer[p] then right = right + 1 end
        end
        if right == 4 then openVault(h) return true end
        w.tries = w.tries - 1
        return false, 'hack_wrong', Config.Hack.lock, right
    end,
}
local LIMIT = { computer = 120, lasers = Config.Grid.seconds, vault = Config.Hack.seconds }
Callback.register('try', function(src, value)
    local h, m = active(src)
    local w = m and m.work
    local d = w and WORK[w.kind]
    if not d or not d.try or w.id or h.stage ~= d.stage then return fail('err_generic') end
    local took = GetGameTimer() - w.at
    if not near(src, d.at(h), Config.Reach) or took > (LIMIT[w.kind] + 5) * 1000 or took < 1500 then m.work = nil return fail('err_generic') end
    local ok, err, lock, right = TRY[w.kind](h, m, w, value)
    if ok == nil then return fail('err_generic') end
    if ok then return solved(h, w.kind) end
    if w.tries > 0 then return { ok = false, err = err, right = right, tries = w.tries } end
    m.work, h.lockedTill = nil, GetGameTimer() + lock * 1000
    return { ok = false, err = 'err_locked', arg = lock, over = true }
end)

-- The end of a puzzle of rsg-puzzles.
Callback.register('puzzleDone', function(src)
    local h, m = active(src)
    local w = m and m.work
    if not w or not w.id then return fail('err_generic') end
    local d = WORK[w.kind]
    m.work = nil
    local how = puzzleResult(src, w.id)
    if how == 'failed' then
        h.lockedTill = GetGameTimer() + Config.Hack.lock * 1000
        return fail('err_locked', Config.Hack.lock)
    end
    if how ~= 'solved' or h.stage ~= d.stage or not near(src, d.at(h), Config.Reach) then return fail('err_generic') end
    if w.kind == 'lasers' then lasersOff(h) else openVault(h) end
    return solved(h, w.kind)
end)

---------------------------------------------------------------- going in
Callback.register('start', function(src)
    local h, now = crewOf[src], os.time()
    if not h or h.stage ~= 'plan' or h.leader ~= src or not h.way then return fail('err_generic') end
    if not ready(h) then return fail('err_prep') end
    if running then return fail('err_inside') end
    if museumFree > now then return fail('err_museum', math.ceil((museumFree - now) / 60)) end
    local door = Kortz.spots['out_' .. h.way]
    local function there(id, dist)
        local pos, ped = posOf(id)
        return pos and core:IsDead(id) == false and GetPlayerRoutingBucket(id) == 0 and GetVehiclePedIsIn(ped, false) == 0 and near(id, door, dist) and not blocked[jobOf(id)] and not held(id)
            and (h.staff or waitOf(id) == 0)
    end
    if held(src) then return fail('err_cuffed') end
    if not there(src, 3.0) then return fail('err_door') end
    if not h.staff and Config.MinPolice > 0 and onDuty() < Config.MinPolice then return fail('err_police') end
    local going, isGoing, names = {}, {}, {}
    each(h, nil, function(id) if id == src or there(id, Config.CrewDistance) then going[#going + 1] = id isGoing[id] = true end end)
    if #going < Config.MinCrew then return fail('err_crew', Config.MinCrew) end
    local cost = h.staff and 0 or price(h.way)
    if cost > 0 and not core:RemoveMoney(src, 'cash', cost, 'crime:kortzheist_plan') and not core:RemoveMoney(src, 'bank', cost, 'crime:kortzheist_plan') then return fail('err_money', cost) end
    running, h.stage, h.startedAt, h.away = h, 'code', now, {}
    removeGuards(h)
    remove(h.prep.code.car)
    for _, id in ipairs(going) do -- first, so that dropping the others does not end it
        local m = h.members[id]
        m.state, m.crossAt, m.work = 'cross', now, nil
    end
    each(h, nil, function(id) if not isGoing[id] then drop(id, 'left_behind') end end)
    h.art, h.mainValue, h.pieces = math.random(#Kortz.main.models), math.random(Config.Main.min, Config.Main.max), {}
    for i in ipairs(Kortz.vaultArt) do h.pieces[#h.pieces + 1] = { kind = 'art', n = i, value = Config.Art.value } end
    local total = #Kortz.cases + #Kortz.hallArt
    local order = shuffled(total)
    for i = 1, math.min(total, Config.Hall.count) do
        local n = order[i]
        h.pieces[#h.pieces + 1] = { kind = n <= #Kortz.cases and 'case' or 'hall', n = n <= #Kortz.cases and n or n - #Kortz.cases, value = math.random(Config.Hall.min, Config.Hall.max) }
    end
    SetRoutingBucketPopulationEnabled(BUCKET, false)
    addWave(h, 0)
    each(h, nil, function(_, m)
        if not h.staff then cooldown[m.cid] = now end
        names[#names + 1] = m.name
    end)
    h.names = table.concat(names, ', ')
    sync(h)
    each(h, nil, function(id) TriggerClientEvent('rsg-kortzheist:client:go', id, h.way) end)
    log(Config.LogStart, 'start', src, 'Kortz Center heist started', 'warn', { { name = 'Way in', value = h.way }, { name = 'Crew', value = h.names }, { name = 'Cost', value = '$' .. cost } })
    return { ok = true }
end)

-- The screen is black, the player moves into the museum.
Callback.register('cross', function(src)
    local h = crewOf[src]
    local m = h and h.members[src]
    if not m or m.state ~= 'cross' or core:IsDead(src) ~= false or GetPlayerRoutingBucket(src) ~= 0 or held(src) then return fail('err_generic') end
    if not near(src, Kortz.spots['out_' .. h.way], Config.CrewDistance + 10.0) then return fail('err_door') end
    -- The cameras outside see who goes in. Inside there are only the guards.
    if GetResourceState('rsg-cctv') == 'started' then pcall(function() exports['rsg-cctv']:Crime(src, 'robbery', 'kortz') end) end
    grace(src)
    SetPlayerRoutingBucket(src, BUCKET)
    m.state, m.inAt = 'in', os.time()
    sync(h)
    return { ok = true, no = m.no, heist = info(h, src) }
end)

local function inside(src)
    local h, m = active(src)
    if h and m.state == 'in' then return h, m end
end

-- The museum stands on the player's screen. Now somebody can make the guards.
Callback.register('ready', function(src)
    local h, m = inside(src)
    if not h then return false end
    m.ready = true
    if not h.host then askHost(h) end
    if Config.Ways[h.way].loud then alarm(h) end
    sync(h)
    return true
end)

-- Through a door between two rooms: only tells the anti-cheat, the client moves.
Callback.register('link', function(src, name)
    local h, m = inside(src)
    if not h or m.work or type(name) ~= 'string' or not Kortz.links[name] or not near(src, Kortz.spots[name], Config.Reach)
        or name:find('^vault') and h.stage ~= 'vault' then return fail('err_generic') end
    grace(src)
    return { ok = true }
end)

Callback.register('exit', function(src, way)
    local h = inside(src)
    if not h or type(way) ~= 'string' or not Config.Ways[way] or not near(src, Kortz.spots['in_' .. way], Config.Reach + 1.5) then return fail('err_generic') end
    leave(src, 'exit', way)
    return { ok = true }
end)

-- Seen, heard or touched a laser. Only ever makes it harder for the crew, so the client's word is enough.
Callback.register('alarm', function(src)
    local h = inside(src)
    if not h or h.alarm then return false end
    alarm(h)
    sync(h)
    return true
end)

-- The bag of somebody who was knocked out.
Callback.register('bag', function(src, id)
    local h, m = inside(src)
    id = int(id, 1, 65535) -- also the key that is cleared below: '3' and 3 must not be two bags
    local b = h and id and h.bags[id]
    if not b or m.work or not near(src, b.pos, Config.Reach + 1.0) then return fail('err_generic') end
    h.bags[id] = nil
    m.bag, m.pieces, m.main = m.bag + b.value, m.pieces + b.pieces, m.main or b.main
    notify(src, 'bag_taken', 'success', 'money', b.value)
    sync(h)
    return { ok = true }
end)

---------------------------------------------------------------- the buyer
Callback.register('deliver', function(src)
    local h = crewOf[src]
    local m = h and h.members[src]
    if not m or m.state ~= 'out' or core:IsDead(src) or GetPlayerRoutingBucket(src) ~= 0 then return fail('err_generic') end
    local to, from = Kortz.buyers[h.buyer], Kortz.spots['out_' .. m.from]
    if not near(src, to, Config.BuyerDistance) then return fail('err_generic') end
    local took, way = os.time() - m.leftAt, flat(to, from)
    if took < way / 70 then
        local a = anticheat()
        if a then a:Flag(src, 'kortzheist_delivery', ('%d m in %d s'):format(math.floor(way), took), 4) end
        return fail('err_generic')
    end
    m.state, m.till = 'done', nil
    h.pot, h.mainSold = h.pot + m.bag, h.mainSold or m.main
    notify(src, 'delivered', 'success', 'money', m.bag)
    check(h)
    return { ok = true }
end)

---------------------------------------------------------------- once a second
-- The car with the access code stands there as soon as somebody of the crew is close.
local function prepare(h)
    local c, d = h.prep.code, h.prep.device
    local byCar, byCrate, changed = false, false, false
    each(h, nil, function(src)
        if GetPlayerRoutingBucket(src) ~= 0 then return end
        byCar = byCar or near(src, c.at, 200.0, 80.0)
        byCrate = byCrate or near(src, d.at, 90.0, 40.0)
        if not c.near and not c.done and near(src, c.at, 20.0, 10.0) then c.near, changed = true, true end
    end)
    if byCar and not c.done and not (c.car and DoesEntityExist(c.car)) and os.time() > (c.nextCar or 0) then
        c.nextCar = os.time() + 15
        CreateThread(function()
            local car, tries = CreateVehicleServerSetter(joaat(Config.PrepCar), 'automobile', c.at.x, c.at.y, c.at.z + 0.3, c.at.w), 0
            while car and car ~= 0 and not DoesEntityExist(car) and tries < 40 do Wait(50) tries = tries + 1 end
            if not car or car == 0 or not DoesEntityExist(car) then return end
            if plans[h.id] ~= h or c.done then return remove(car) end
            c.car = car
            SetVehicleNumberPlateText(car, c.plate)
            SetVehicleDoorsLocked(car, 2)
            FreezeEntityPosition(car, true)
        end)
    end
    if byCrate and not d.done and not d.called then
        d.called = true
        addWave(h, 'prep')
    end
    if h.waves[1] and byCrate and (not h.host or os.time() - h.hostAt > 25) then askHost(h) end
    return changed
end

local function tick(h, now)
    if h.stage == 'plan' then
        if now < h.till then
            local changed = prepare(h)
            each(h, nil, function(src) if core:IsDead(src) ~= false and stopWork(h, src) then changed = true end end)
            if changed then sync(h) end
            return
        end
        tell(h, nil, 'plan_late', 'warn')
        return finish(h)
    end
    local changed = false
    each(h, nil, function(src, m)
        if plans[h.id] ~= h then return end
        if m.state == 'cross' then
            if now - m.crossAt > 30 then leave(src) end
        elseif m.state == 'in' then
            local pos = posOf(src)
            -- Moved away by staff or another script. The way in takes a few seconds, so not at once.
            if pos and now - m.inAt > 20 and #(pos - Kortz.centre) > Kortz.range then return leave(src) end
            if core:IsDead(src) ~= false then
                changed = stopWork(h, src) or changed
                if m.bag > 0 and pos then
                    local old = h.bags[m.no]
                    h.bags[m.no] = { pos = pos, value = m.bag + (old and old.value or 0), pieces = m.pieces + (old and old.pieces or 0), main = m.main or old and old.main or false }
                    m.bag, m.pieces, m.main, changed = 0, 0, false, true
                    tell(h, 'in', 'bag_dropped', 'warn')
                end
            elseif m.work then
                local w = m.work
                local at = WORK[w.kind].at(h, w.n)
                -- walked away, or their game stopped without telling
                if not at or not near(src, at, Config.Reach + 1.0) or GetGameTimer() - w.at > 180000 then changed = stopWork(h, src) or changed end
            end
        elseif m.state == 'out' then
            if core:IsDead(src) ~= false then drop(src, 'lost_dead')
            elseif now > m.till then drop(src, 'lost_time') end
        end
    end)
    if plans[h.id] ~= h then return end
    if now - h.startedAt > Config.HeistMinutes * 60 and count(h, 'in') > 0 then
        each(h, 'in', function(src) notify(src, 'time_up', 'warn') leave(src, 'late') end)
        return
    end
    if h.holdTill and not h.alarm and now >= h.holdTill and count(h, 'in') > 0 then
        tell(h, 'in', 'hold_over', 'warn', 'bell')
        alarm(h)
        changed = true
    end
    for wave = 1, 2 do
        if h.alarm and (h.called or 0) < wave and now - h.alarm >= Config.Guards.delay * wave then
            h.called = wave
            addWave(h, wave)
        end
    end
    if h.waves[1] ~= nil and count(h, 'in') > 0 and (not h.host or now - h.hostAt > 25) then askHost(h) end
    if changed then sync(h) end
end

CreateThread(function()
    while true do
        Wait(1000)
        local list = {}
        for _, h in pairs(plans) do list[#list + 1] = h end
        for _, h in ipairs(list) do
            local ok, err = pcall(tick, h, os.time())
            if not ok then print(('^1[rsg-kortzheist] %s^0'):format(tostring(err))) end
        end
    end
end)

---------------------------------------------------------------- staff: /kortzheist <staff|sewer|bay|stop|spot <name>|reset <name>>
local function saveSpots() return SaveResourceFile(RES, 'positions.json', json.encode(moved), -1) end
if Config.TestCommand then
    RegisterCommand(Config.TestCommand, function(src, args)
        if src == 0 then return print('Use this command in game.') end
        if not IsPlayerAceAllowed(src, Config.Ace) then return notify(src, 'err_access', 'error') end
        local what, name = args[1] or '', args[2] or ''
        if what == 'spot' then
            local pos, ped = posOf(src)
            if not Kortz.spots[name] or not pos then
                local names = {}
                for k in pairs(Kortz.spots) do names[#names + 1] = k end
                table.sort(names)
                TriggerClientEvent('rsg-kortzheist:client:print', src, table.concat(names, ', '))
                return notify(src, 'spot_names', 'info', 'info')
            end
            local function round(v) return math.floor(v * 100 + 0.5) / 100 end
            moved[name] = { round(pos.x), round(pos.y), round(pos.z - 1.0), round(GetEntityHeading(ped)) }
            local p = moved[name]
            Kortz.spots[name] = vector4(p[1] + 0.0, p[2] + 0.0, p[3] + 0.0, p[4] + 0.0)
            local saved = saveSpots()
            TriggerClientEvent('rsg-kortzheist:client:spot', -1, name, p)
            print(('[rsg-kortzheist] %s = vector4(%.2f, %.2f, %.2f, %.1f)'):format(name, p[1], p[2], p[3], p[4]))
            log(Config.LogAdmin, 'admin', src, 'Kortz Center heist: place moved', 'admin', { { name = 'Place', value = name } })
            return notify(src, saved and 'spot_saved' or 'spot_unsaved', saved and 'success' or 'warn', 'info', name)
        end
        if what ~= 'stop' and not Config.Ways[what] then return notify(src, 'usage', 'info', 'info', Config.TestCommand) end
        if what ~= 'stop' and not core:GetCitizenId(src) then return end
        local h = running
        if h then
            if what ~= 'stop' then return notify(src, 'err_inside', 'error') end
            each(h, 'in', function(id) leave(id, 'late') end)
            each(h, 'cross', function(id) leave(id) end)
            each(h, 'out', function(id) drop(id) end)
            finish(h)
        end
        if crewOf[src] then drop(src) end
        museumFree = 0
        if what ~= 'stop' then
            cooldown[core:GetCitizenId(src)] = nil
            sync(newPlan(src, what))
            TriggerClientEvent('rsg-kortzheist:client:waypoint', src, what)
        end
        notify(src, what == 'stop' and 'staff_stop' or 'staff_plan', 'success', 'info')
        log(Config.LogAdmin, 'admin', src, 'Kortz Center heist: staff command', 'admin', { { name = 'What', value = what } })
    end, false)
end

---------------------------------------------------------------- coming and going
AddEventHandler('rsg-core:server:playerLoaded', function(src) SetTimeout(5000, function() if GetPlayerPed(src) ~= 0 then comeBack(src) end end) end)
AddEventHandler('rsg-core:server:respawned', function(src) if crewOf[src] then leave(src) end end) -- rsg-core moves them to the hospital
AddEventHandler('rsg-core:server:playerUnloaded', function(src) drop(src, nil, true) end)
AddEventHandler('playerDropped', function() drop(source, nil, true) end)
AddEventHandler('onResourceStop', function(res)
    if res ~= RES then return end
    for src, h in pairs(crewOf) do
        if h.members[src] and h.members[src].state == 'in' then
            grace(src)
            SetPlayerRoutingBucket(src, 0) -- the client puts itself outside when its half stops
        end
    end
    for _, h in pairs(plans) do
        removeGuards(h)
        remove(h.prep.code.car)
    end
end)

exports('IsInside', function(src) src = tonumber(src) local h = crewOf[src] return h ~= nil and h.members[src].state == 'in' end)
exports('IsInCrew', function(src) return crewOf[tonumber(src)] ~= nil end)
exports('GetHeist', function() return running and { stage = running.stage, way = running.way, crew = count(running), alarm = running.alarm ~= nil } or nil end)
