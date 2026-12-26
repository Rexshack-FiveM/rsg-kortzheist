-- Places in and around the Kortz Center. The rooms, doors, props and most coordinates are the game's own (mp2026_01); rsg-ipl loads the rooms.
-- Places marked "estimate" are not in the game's scripts. Everything in Kortz.spots can be moved in game: stand there and use
-- /kortzheist spot <name>. That is kept in positions.json, which wins over this file.
Kortz = {
    centre = vector3(2645.0, 5890.0, -52.0),
    range = 130.0, -- further away than this is not in the museum

    planner = 'a_m_y_hipster_02',

    -- x, y, z of the floor, and the heading
    spots = {
        planner = vector4(-2313.38, 269.39, 168.6, 114.9),
        -- the ways in, outside. The heading looks away from the door
        out_staff = vector4(-2194.0, 248.6, 173.6, 250.0),       -- heading: estimate
        out_sewer = vector4(-2303.97, 218.78, 166.77, 0.0),
        out_bay = vector4(-2350.10, 261.16, 165.32, 115.0),      -- heading: estimate
        -- where the crew arrives, and the way out again
        in_staff = vector4(2618.03, 5906.56, -50.0, 90.0),
        in_sewer = vector4(2675.35, 5927.81, -67.0, 90.0),       -- height: estimate
        in_bay = vector4(2693.67, 5877.49, -62.0, 90.0),
        -- Doors between the rooms. When the rooms are open to each other these are only short cuts
        stairs_up = vector4(2601.5, 5888.0, -55.0, 0.0),
        stairs_down = vector4(2622.16, 5883.34, -62.0, 270.0),
        sewer_low = vector4(2663.7, 5928.8, -67.2, 270.0),
        sewer_high = vector4(2652.6, 5920.0, -62.0, 180.0),      -- estimate
        bay_low = vector4(2688.0, 5877.5, -62.0, 270.0),         -- estimate
        bay_high = vector4(2664.5, 5884.0, -62.0, 90.0),         -- estimate
        -- the work in the basement
        computer = vector4(2634.5, 5906.5, -62.0, 0.0),          -- estimate: the computer in the surveillance room
        laser_panel = vector4(2631.2, 5892.0, -62.0, 180.0),     -- estimate
        laser_from = vector4(2631.0, 5888.0, -62.0, 180.0),      -- estimate: both ends of the corridor with the lasers
        laser_to = vector4(2631.0, 5864.0, -62.0, 180.0),        -- estimate
        vault_pad = vector4(2631.4, 5859.9, -62.0, 180.0),       -- estimate: next to the vault door
        vault_in = vector4(2630.9, 5856.3, -62.0, 0.0),          -- estimate: behind the vault door
        painting = vector4(2629.88, 5845.9, -62.0, 180.0),       -- in front of the painting in the vault
        -- Guards on duty. guard_3b is the other end of the round of guard_3; without one they stand still. All but 4 and 6: estimates
        guard_1 = vector4(2608.3, 5894.6, -50.0, 0.0), guard_1b = vector4(2608.3, 5912.5, -50.0, 180.0),
        guard_2 = vector4(2616.0, 5890.5, -40.0, 90.0),
        guard_3 = vector4(2595.5, 5895.7, -40.0, 270.0),
        guard_4 = vector4(2592.32, 5887.76, -55.02, 270.0),
        guard_5 = vector4(2592.9, 5924.5, -50.0, 180.0),
        guard_6 = vector4(2665.05, 5902.12, -62.0, 15.1),
        guard_7 = vector4(2626.0, 5884.0, -62.0, 270.0), guard_7b = vector4(2631.2, 5890.0, -62.0, 0.0),
        guard_8 = vector4(2643.0, 5878.0, -62.0, 90.0),
        guard_9 = vector4(2648.8, 5919.5, -62.0, 90.0),
    },
    guards = 9,
    -- Where reinforcements come from: in the basement, then upstairs. Estimates.
    reinforcements = {
        { vector3(2665.9, 5884.0, -62.0), vector3(2648.8, 5919.5, -62.0), vector3(2643.0, 5878.0, -62.0), vector3(2636.0, 5907.0, -62.0), vector3(2665.0, 5900.0, -62.0), vector3(2626.0, 5884.0, -62.0) },
        { vector3(2618.0, 5908.0, -50.0), vector3(2618.0, 5904.5, -50.0), vector3(2608.3, 5912.5, -50.0), vector3(2608.3, 5894.6, -50.0), vector3(2592.9, 5924.5, -50.0), vector3(2620.6, 5907.0, -50.0) },
    },

    -- Doors that lead from room to room: [the place you use] = where you come out.
    links = { stairs_up = 'stairs_down', stairs_down = 'stairs_up', sewer_low = 'sewer_high', sewer_high = 'sewer_low', bay_low = 'bay_high', bay_high = 'bay_low',
        vault_pad = 'vault_in', vault_in = 'vault_pad' }, -- the last two only once the vault is open

    -- Points of interest to photograph. The first three open a way in, the others help inside.
    scout = {
        staff = vector3(-2193.75, 249.91, 174.92), sewer = vector3(-2303.97, 218.78, 166.9), bay = vector3(-2350.10, 261.16, 166.8),
        box = vector3(-2230.89, 327.80, 174.59), booth = vector3(-2352.76, 294.96, 169.2), poster = vector3(-2219.38, 260.66, 176.4),
    },
    scoutOrder = { 'staff', 'sewer', 'bay', 'box', 'booth', 'poster' },

    -- The three preparations. One place is picked for each crew.
    prep = {
        code = { vector4(791.90, -799.28, 25.36, 170.7), vector4(551.08, -1909.50, 23.77, 207.9), vector4(-513.93, -71.43, 38.92, 244.2),
            vector4(-1534.83, 889.73, 180.80, 20.0), vector4(-1044.02, -2608.02, 19.78, 238.8), vector4(283.77, -342.64, 43.92, 249.4) },
        -- In front of a building the heading looks at; guards and boxes stand on the open side behind.
        device = { vector4(55.17, -2569.18, 5.0, 88.9), vector4(-316.08, -2698.80, 6.55, 134.3), vector4(1569.73, -2129.19, 77.34, 15.5), vector4(1019.74, -2511.92, 27.45, 263.9), vector4(276.13, -3015.22, 5.30, 89.6) },
        cutter = { vector4(499.18, -651.81, 23.91, 84.2), vector4(-528.83, -1784.89, 20.60, 149.0), vector4(350.35, 330.06, 103.45, 346.3), vector4(927.60, -1560.44, 29.94, 269.3), vector4(-1041.77, -2024.09, 12.26, 48.6) },
    },
    boxes = 4, -- tool boxes at the workshop; one of them has the glass cutter

    -- The painting in the vault: one of the game's own for each heist, and where it hangs.
    main = { models = { 550745315, 1750681403, -1854564761, 1021767083, 843896143, -445399822, -1378259466, 65969003 },
        scene = vector3(2629.8774, 5844.6973, -62.001), heading = 180.0 },
    vaultDoor = { closed = 26631011, open = 529274926, pos = vector3(2629.39, 5858.72, -60.44) },
    vaultArt = { -- model, position, heading
        { 370301047, vector3(2625.702, 5848.466, -60.74), 180.0 }, { 70529439, vector3(2625.715, 5851.705, -60.735), 0.0 },
        { -2137838713, vector3(2636.61, 5851.114, -60.924), 0.0 }, { 279727629, vector3(2636.591, 5847.882, -60.924), 180.0 },
    },
    -- Upstairs: display cases, then paintings.
    cases = {
        { 1377620063, vector3(2604.418, 5891.801, -38.968), 0.0 }, { 1130354692, vector3(2609.676, 5887.625, -38.950), 90.0 }, { 462533961, vector3(2613.492, 5901.117, -38.976), 90.0 },
        { -1207313671, vector3(2613.455, 5906.668, -38.964), 90.0 }, { -1958594729, vector3(2595.142, 5886.447, -53.973), 180.0 }, { 1253724883, vector3(2604.444, 5887.697, -39.124), 180.0 },
        { -774517109, vector3(2615.459, 5887.704, -39.032), 180.0 }, { 1963743551, vector3(2613.562, 5912.463, -39.148), -90.0 }, { 1156494523, vector3(2587.977, 5904.023, -49.032), 90.0 },
        { 1174127868, vector3(2604.761, 5895.461, -49.416), 270.0 }, { -2141145451, vector3(2604.753, 5912.460, -49.412), -90.0 }, { -1992206570, vector3(2597.683, 5914.157, -49.412), 90.0 },
        { -1867968396, vector3(2593.703, 5886.536, -54.149), -90.0 },
    },
    hallArt = {
        { -1223097041, vector3(2593.177, 5897.990, -38.85), 90.0 }, { 370492270, vector3(2593.176, 5893.385, -38.85), 90.0 }, { 8820029, vector3(2613.146, 5892.258, -38.85), 0.0 },
        { -824193213, vector3(2619.310, 5889.666, -38.85), 270.0 }, { -1158141740, vector3(2607.417, 5897.402, -48.85), 0.0 }, { 2015928210, vector3(2609.118, 5891.820, -48.85), 180.0 },
        { 583202356, vector3(2611.226, 5893.761, -48.85), 90.0 }, { 18525952, vector3(2607.365, 5909.622, -48.85), 180.0 }, { -1823156838, vector3(2611.075, 5913.361, -48.85), 90.0 },
        { -787821207, vector3(2608.967, 5915.302, -48.85), 0.0 },
    },

    -- Doors of the museum that stay unlocked for the crew: model, position.
    doors = {
        { -27620985, vector3(2601.517, 5886.615, -53.85) }, { -2075553826, vector3(2600.018, 5929.912, -48.85) }, { -1612101207, vector3(2601.042, 5922.987, -48.85) },
        { -714394428, vector3(2601.042, 5924.987, -48.85) }, { -1851085524, vector3(2600.464, 5920.900, -38.85) }, { -475410111, vector3(2598.464, 5920.900, -38.85) },
        { -714394428, vector3(2589.802, 5900.961, -38.85) }, { -714394428, vector3(2591.802, 5900.961, -38.85) },
    },
    artDoor = { 1791970964, vector3(2630.048, 5846.237, -60.041) }, -- in front of the painting in the vault: opens with the vault

    klaxons = { vector3(2619.3, 5903.7, -41.6), vector3(2642.7, 5877.9, -58.4), vector3(2648.8, 5920.9, -58.4), vector3(2631.2, 5891.0, -58.6) },

    -- Where the buyer waits. One is picked for each heist.
    buyers = {
        vector3(-1167.42, -1748.52, 3.95), vector3(-591.08, -2360.05, 13.16), vector3(1158.75, -2648.28, 8.56), vector3(-1155.52, 2673.17, 17.43),
        vector3(2088.96, 4771.23, 40.56), vector3(-2072.75, 4566.80, 2.0), vector3(-598.56, 5306.08, 69.55), vector3(557.93, 6667.02, 9.27),
    },
}

-- A place `out` metres away on the open side of a preparation site: number i of n, spread over a half circle.
function Kortz.around(at, i, n, out)
    local a = math.rad(at.w + 180.0 + (n > 1 and -65.0 + 130.0 * (i - 1) / (n - 1) or 0.0))
    return vector3(at.x - math.sin(a) * out, at.y + math.cos(a) * out, at.z)
end
-- A piece of the list the server sends: { kind, n }.
function Kortz.piece(p) return (p.kind == 'case' and Kortz.cases or p.kind == 'art' and Kortz.vaultArt or Kortz.hallArt)[p.n] end
