Config = {}

-- Who can do it, and how often. Several crews can prepare at the same time, but only one is in the museum.
Config.MinCrew = 1            -- 1: it can be done alone
Config.MaxCrew = 4            -- 1 to 4
Config.MaxPlans = 4           -- crews that can prepare at the same time
Config.Level = 1              -- level in the reputation track `street` the leader needs (0 for none). Only checked when rsg-reputation runs
Config.PlayerCooldown = 120   -- minutes before a character who went in can take part again
Config.MuseumCooldown = 45    -- minutes after a heist before the next crew can go in
Config.PlanMinutes = 120      -- a plan that is not carried out in this time is dropped. Disconnecting does not end it: whoever comes back is in again
Config.HeistMinutes = 45      -- the longest a crew can be inside
Config.MinPolice = 1          -- officers on duty (rsg-police) needed before it can start (0: none). The staff test command skips this
Config.BlockedJobs = { 'police', 'ambulance' } -- whoever is working one of these cannot take part

-- The ways in. Each has to be photographed before it can be chosen. cost is paid by the leader when the crew goes in (rsg-economy's fare
-- multiplier is applied on top). loud: the alarm goes off at once. hold: seconds after the vault opens until a guard on his round finds it.
Config.Ways = {
    staff = { cost = 800, loud = false, hold = 420 },
    sewer = { cost = 800, loud = false, hold = 480 },
    bay = { cost = 1200, loud = true, hold = 0 },
}

Config.UseTarget = true       -- rsg-target for everything that is used; without it a prompt and the E key
Config.Reach = 2.0            -- metres from a computer, a painting or a display case
Config.CrewDistance = 15.0    -- metres from the entrance: whoever of the crew is this close goes in with the leader

-- Scouting
Config.PhotoPrompt = 30.0     -- metres from a point of interest where the camera is offered
Config.PhotoRange = 45.0      -- metres from which a picture counts
Config.BoxEffect = 0.75       -- how far the guards see after the power box was photographed (0.75: a quarter less)

-- Preparation: seconds for each search. The code and the device are needed, the glass cutter is not.
Config.Prep = { code = 10, device = 6, cutter = 7, radius = 90.0 } -- radius: metres of the search area on the map for the car
Config.PrepCar = 'schafter2'
Config.PrepGuards = 4         -- around the crate with the device (0 to 6)

-- The puzzles inside
Config.Code = { tries = 3, lock = 15 }                       -- the access code: wrong answers, and seconds locked after that
Config.Grid = { presses = 5, seconds = 60 }                  -- the laser grid: how mixed up it is (3 to 8), and time for it
Config.Hack = { tries = 3, lock = 10, seconds = 45 }         -- the fingerprint at the vault
-- What the laser panel and the vault door ask for, one of these at random in every heist. 'grid' and 'fingerprint' are the ones above.
-- 'circuit' (line up the blocks of a circuit board) and 'password' (put letters in order) come from rsg-puzzles; without it they are left out.
Config.Puzzles = {
    lasers = { 'grid', 'circuit' },
    vault = { 'fingerprint', 'password' },
    level = 'normal',         -- how hard the ones of rsg-puzzles are: 'easy', 'normal' or 'hard'. Tries and time are in its config
}
Config.LaserDamage = 8        -- health for touching a laser. It also sets off the alarm

-- What can be taken. Dollars for the whole crew, before rsg-economy's fare multiplier.
Config.Main = { min = 3000, max = 4200, swap = 32, cut = 22 } -- the painting in the vault: value, seconds to swap it for the fake (quiet) and to cut it out (loud)
Config.Art = { value = 450, seconds = 18 }                   -- the four other paintings in the vault
Config.Hall = { count = 6, min = 200, max = 350 }            -- pieces upstairs worth taking in each heist, picked at random
Config.Case = { smash = 5, cutter = 14 }                     -- seconds. Smashing one is heard, the glass cutter is silent
Config.Pieces = 4             -- extra pieces one person can carry, besides the painting from the vault

Config.EscapeMinutes = 15     -- to bring the art to the buyer
Config.BuyerDistance = 8.0    -- metres from the meeting point
Config.PayTo = 'cash'         -- 'cash' or 'bank'

-- Security. The numbers are mild, because players mostly have pistols.
Config.Guards = {
    model = 's_m_m_kortzsecurity_01', -- the museum's own guards; when the game does not have them, the next one is used
    spare = 's_m_m_highsec_03',
    gang = 'g_m_m_chicold_01',        -- around the crate with the device
    health = 160,             -- 100 is dead, 200 is a normal player at full health
    accuracy = 12,            -- percent
    weapons = { 'WEAPON_PISTOL', 'WEAPON_PISTOL', 'WEAPON_MICROSMG' },
    sight = 14.0,             -- metres a guard can see
    angle = 60,               -- degrees to each side
    notice = 1.4,             -- seconds in sight, far away, before the alarm goes off. Close by it is much faster
    hearing = 45.0,           -- metres a shot without a suppressor is heard
    seconds = 3,              -- after coming in before they attack (loud)
    reinforcements = 4,       -- in the basement when the alarm is on for `delay` seconds, and again upstairs after twice that time (0 to 6)
    delay = 90,
}

-- Tells everybody working as police when the alarm goes off, and marks the museum on their map.
Config.Police = { job = 'police', alert = true, blip = { sprite = 161, colour = 47, scale = 1.2, seconds = 180 } }

-- Reputation for everybody who is paid (needs rsg-reputation): points per track. Negative numbers take reputation away. false for none.
Config.Reputation = { street = 15, citizen = -15 }

Config.PlannerBlip = { sprite = 304, colour = 47, scale = 0.8 } -- false: players have to find the planner
Config.PanelPosition = 'right' -- the on-screen panel: 'right', 'left', 'top-left' or 'top'

Config.Ace = 'rsg.admin'      -- permission for the staff command
Config.TestCommand = 'kortzheist' -- /kortzheist <staff|sewer|bay>: a finished plan without cooldown, level or cost; stop ends it; spot moves a place (false for none)

-- Discord log (rsg-core webhook channel "kortzheist").
Config.LogStart = true
Config.LogPaid = true
Config.LogLost = true         -- a heist that nobody was paid for
Config.LogAdmin = true        -- the staff command
