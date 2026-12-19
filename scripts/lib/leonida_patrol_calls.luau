-- Leonida Patrol: the dispatch calls, as data. Loaded by leonida_patrol.luau
-- with require(); add a call here, no code needed.
--
-- Fields of a call:
--   id            unique word; the radio plays "kind_<id>" if that clip exists
--   title, brief  what dispatch says (brief ending " near you." / " in your area."
--                 is rewritten to name the place when the call is across the map)
--   more          further wordings of brief; variant i speaks "kind_<id>_<i>" if that clip exists
--   weight        how often it comes up compared to the others (default 1)
--   flee          chance the driver does not simply comply (see moods)
--   moods         optional exact chances { flee_early, flee_late, stall }; the rest
--                 complies. Without it the moods come from flee.
--   warrant, contraband   chances for the driver's record
--   stolen, dui, violation  flags the record and the citation checks use
--   start_pursuit the chase starts as soon as the suspect is found
--   record        fixed record fields, e.g. { license = "Suspended" }
--   far           false = always near the player (default: a place 300 m - 1.5 km away)
--   places        kinds of place the call happens at: gas, shop, bank, bar, auto, gym
--   day, night    weight factor by the game clock (night = 21:00 - 5:00)
--   twists        { { chance, after, text, record, mood } }: dispatch passes on a new
--                 report while you look for the suspect (one per call)
-- scene        "accident": no suspect; two traffic cars are staged as a crash (lib/leonida_patrol_scene.luau)
-- Calls on foot (lib/leonida_patrol_foot.luau):
--   on_foot       the suspect is a pedestrian; walk up and talk
--   crime         "theft" | "drunk" | "disturbance" | "suspicious"
--   drunk         the person has been drinking (like dui, without the car)
--   carry_item    { text, arrest, theft, chance }: what a frisk finds
--   arrest_chance chance the crime alone justifies an arrest (e.g. threats)
-- Variety (lib/leonida_patrol_incidents.luau):
--   incident      an interactive call: people to talk to, evidence, a hidden truth (lib/leonida_patrol_incident_data.luau)
--   min_rank      the call only comes from this rank on (1 Cadet ... 6 Captain)
--   danger        0 calm ... 3 deadly: dangerous calls are rarer at low ranks and more common at high ranks
-- Every call can be switched off in F4 > "Leonida Patrol: Call types". The same call never comes twice in a row.
return {
    {
        id = "traffic", title = "Traffic violation", weight = 3,
        brief = "A driver just ran a red light near you.",
        more = { "Red light runner reported near you.", "A driver is ignoring traffic signals in your area." },
        flee = 0.08, warrant = 0.08, contraband = 0.2, violation = true,
        twists = { { chance = 0.2, text = "Caller adds: the driver looked drunk.", record = { bac = 0.11, dui = true } } },
    },
    {
        id = "reckless", title = "Reckless driver", weight = 2,
        brief = "A driver is speeding and weaving through traffic near you.",
        more = { "Callers report a car driving recklessly in your area.", "A driver is cutting off other cars at high speed near you." },
        moods = { flee_early = 0.2, flee_late = 0.1, stall = 0.2 },
        warrant = 0.1, contraband = 0.25, violation = true,
    },
    {
        id = "stolen", title = "Stolen vehicle", weight = 2,
        brief = "A car reported stolen was seen in your area.",
        more = { "A stolen car was just spotted near you.", "A plate reader hit on a stolen vehicle in your area." },
        flee = 0.5, warrant = 0.15, contraband = 0.3, stolen = true, night = 1.5,
        twists = { { chance = 0.3, text = "Update: the stolen car was used in a robbery. Expect the suspect to run.",
            mood = "flee_early", record = { warrant = true, warrant_for = "Armed robbery" } } },
    },
    {
        id = "dui", title = "Possible drunk driver", weight = 2,
        brief = "Callers report a car swerving across lanes.",
        more = { "A driver can't stay in their lane. Possible DUI.", "Possible drunk driver reported by another motorist." },
        moods = { flee_early = 0.1, flee_late = 0.1, stall = 0.25 },
        warrant = 0.05, contraband = 0.15, dui = true, night = 3, day = 0.5,
    },
    {
        id = "hitrun", title = "Hit and run", weight = 1.5,
        brief = "A car drove off after a crash near you.",
        more = { "Hit and run reported in your area.", "A driver left the scene of a crash near you." },
        moods = { flee_early = 0.35, flee_late = 0.2, stall = 0.1 },
        warrant = 0.15, contraband = 0.2, violation = true,
        twists = { { chance = 0.3, text = "Witness: the driver smelled of alcohol.", record = { bac = 0.13, dui = true } } },
    },
    {
        id = "suspended", title = "Suspended license", weight = 1.5,
        brief = "A plate reader flagged a driver with a suspended license in your area.",
        more = { "A suspended driver is behind the wheel near you.", "Plate reader hit: suspended license near you." },
        moods = { flee_early = 0.1, flee_late = 0.15, stall = 0.15 },
        warrant = 0.1, contraband = 0.15, record = { license = "Suspended" },
        twists = { { chance = 0.2, text = "Update: the driver also has a warrant for failing to appear.", record = { warrant = true, warrant_for = "Failure to appear in court" } } },
    },
    {
        id = "expired", title = "Expired registration", weight = 1.5,
        brief = "A plate reader flagged a car with an expired registration near you.",
        more = { "Plate reader hit: expired registration in your area.", "A car with lapsed tags was flagged near you." },
        moods = { flee_early = 0.05, flee_late = 0.05, stall = 0.2 },
        warrant = 0.05, contraband = 0.1, record = { registration = "Expired" },
    },
    {
        id = "fugitive", title = "Wanted fugitive", weight = 1.2, danger = 2,
        brief = "A driver with an active warrant was spotted.",
        more = { "A wanted subject was seen driving.", "Plate hit on a driver with an open warrant." },
        flee = 0.4, warrant = 1.0, contraband = 0.4,
    },
    {
        id = "pursuit", title = "Pursuit in progress", weight = 1, danger = 2,
        brief = "Units need help: a suspect is fleeing at high speed.",
        more = { "A vehicle is failing to stop. Units needed now.", "Chase in progress. Suspect driving at high speed." },
        flee = 1.0, warrant = 0.5, contraband = 0.5, start_pursuit = true,
    },
    {
        id = "robbery", title = "Armed robbery suspect", weight = 1, night = 1.5, danger = 2,
        brief = "A store was just robbed. The suspect left in a car and may be armed.",
        more = { "Robbery suspect fleeing by car. Possibly armed.", "Armed robbery just reported. Suspect left by vehicle." },
        moods = { flee_early = 0.55, flee_late = 0.25, stall = 0.05 },
        warrant = 0.7, contraband = 0.6, stolen = true,
        record = { warrant = true, warrant_for = "Armed robbery", carry = { text = "a loaded handgun", arrest = true } },
        twists = { { chance = 0.5, text = "Update: the suspect is believed to be armed. Use caution.", mood = "flee_early" } },
    },
    {
        -- Always ends in a shoot-out: the driver pulls over, gets a pistol from the native plugin and shoots at you
        -- (record.shoots, see lib/leonida_patrol_armed.luau). Without the plugin it is a fist fight.
        id = "shooter", title = "Gunman: shots fired", weight = 0.7, night = 1.3, danger = 3, min_rank = 2,
        brief = "Shots were fired from a car. The driver is armed and dangerous. Approach with caution.",
        more = { "Shots fired from a vehicle. Use extreme caution.", "Gunfire reported from a car. Driver is armed." },
        flee = 0.0, warrant = 1.0, contraband = 0.0,
        record = { warrant = true, warrant_for = "Assault with a deadly weapon", armed = true, shoots = true,
            carry = { text = "a loaded handgun", arrest = true } },
    },
    {
        id = "roadrage", title = "Road rage", weight = 1.2,
        brief = "Two drivers are fighting on the road near you.",
        more = { "Road rage incident reported in your area.", "Two motorists are in a confrontation near you." },
        moods = { flee_early = 0.1, flee_late = 0.3, stall = 0.3 },
        warrant = 0.05, contraband = 0.2, violation = true,
        twists = { { chance = 0.35, text = "Caller: the driver pulled out something that looked like a gun.",
            record = { contraband = { text = "an unregistered handgun", arrest = true } } } },
    },
    {
        id = "racing", title = "Street racing", weight = 1, night = 3, day = 0.3, danger = 1,
        brief = "Callers report two cars racing on the street near you.",
        more = { "Street race in progress in your area.", "Two cars are drag racing near you." },
        moods = { flee_early = 0.55, flee_late = 0.15, stall = 0.1 },
        warrant = 0.1, contraband = 0.2, violation = true,
    },
    {
        id = "driveoff", title = "Gas station drive-off", weight = 1.3, places = { "gas" },
        brief = "A driver filled up and left without paying near you.",
        more = { "Gas drive-off reported in your area.", "A station reports an unpaid fill-up near you." },
        moods = { flee_early = 0.25, flee_late = 0.2, stall = 0.25 },
        warrant = 0.1, contraband = 0.15, violation = true,
        twists = { { chance = 0.25, text = "Station adds: the plate on that car belongs to a different vehicle.", record = { stolen = true } } },
    },
    {
        id = "accident", title = "Traffic accident", weight = 1.6, scene = "accident",
        brief = "A two-car collision was reported near you. Someone may be hurt.",
        more = { "Two-car crash near you.", "Vehicle collision, possible injuries in your area." },
        warrant = 0.05, contraband = 0.05,
    },

    -- on foot ------------------------------------------------------------------
    {
        id = "shoplift", title = "Shoplifting", weight = 2, on_foot = true, day = 1.5, night = 0.6,
        brief = "A store reports a shoplifter who just walked out near you.",
        more = { "Shoplifter fled a store on foot near you.", "Store staff report a theft in your area." },
        places = { "shop", "gas" }, crime = "theft",
        moods = { stall = 0.3 }, warrant = 0.15, contraband = 0.1,
        carry_item = { text = "unpaid goods from the store", arrest = true, theft = true, chance = 0.8 },
        twists = { { chance = 0.25, text = "Store adds: the same person was caught stealing there last month.", record = { priors = { "Petty theft (2025)" } } } },
    },
    {
        id = "drunk", title = "Public intoxication", weight = 1.5, on_foot = true, night = 2.5, day = 0.4,
        brief = "A drunk person is bothering people near you.",
        more = { "Intoxicated person causing trouble near you.", "Caller reports a public drunk in your area." },
        places = { "bar" }, crime = "drunk", drunk = true,
        moods = { stall = 0.4 }, warrant = 0.05, contraband = 0.1,
        twists = { { chance = 0.3, text = "Caller: the person just shoved someone.", record = { crime_arrest = true } } },
    },
    {
        id = "disturbance", title = "Disturbance", weight = 1.5, on_foot = true, night = 1.5,
        brief = "Someone is shouting and threatening people near you.",
        more = { "A person is causing a disturbance near you.", "Threats and shouting reported in your area." },
        places = { "bar", "shop", "gas" }, crime = "disturbance", arrest_chance = 0.4,
        moods = { stall = 0.5 }, warrant = 0.1, contraband = 0.15,
        twists = { { chance = 0.3, text = "Caller: the person is calming down now.", mood = "comply" } },
    },
    {
        id = "suspicious", title = "Suspicious person", weight = 1.2, on_foot = true, night = 1.5,
        brief = "Callers report someone looking into parked cars in your area.",
        more = { "Someone is trying car door handles near you.", "Suspicious person around parked cars in your area." },
        places = { "bank", "shop", "gas", "auto" }, crime = "suspicious",
        moods = { stall = 0.3 }, warrant = 0.3, contraband = 0.35,
        carry_item = { text = "a slim jim and a screwdriver", arrest = false, chance = 0.4 },
        twists = { { chance = 0.3, text = "Caller adds: a car window was just smashed on that street.", record = { crime_arrest = true } } },
    },
    {
        id = "weapon", title = "Man with a gun", weight = 0.9, on_foot = true, night = 1.5, danger = 2,
        brief = "Callers report a man showing a handgun near you.",
        more = { "Person with a handgun reported near you.", "A caller saw a man with a pistol in your area." },
        places = { "bar", "shop", "gas" }, crime = "disturbance", arrest_chance = 0.6,
        moods = { stall = 0.5 }, warrant = 0.2, contraband = 0.2,
        carry_item = { text = "a loaded handgun with no permit", arrest = true, chance = 0.85 },
        twists = { { chance = 0.4, text = "Update: the man is agitated and still armed. Approach with care.", record = { crime_arrest = true } } },
    },
    {
        id = "dealing", title = "Drug activity", weight = 1, on_foot = true, night = 2, day = 0.5,
        brief = "Callers report people exchanging packages near you.",
        more = { "Possible drug deal in progress near you.", "Suspected street dealing in your area." },
        places = { "bank", "shop", "gas", "bar" }, crime = "suspicious",
        moods = { stall = 0.4 }, warrant = 0.25, contraband = 0.3,
        carry_item = { text = "a bag of pills with no prescription", arrest = true, chance = 0.6 },
        twists = { { chance = 0.25, text = "Update: the person may be carrying a knife.", record = { carry = { text = "a knife and a bag of pills", arrest = true } } } },
    },
    {
        id = "trespass", title = "Trespassing", weight = 1, on_foot = true,
        brief = "The owner reports a person on private property near you.",
        more = { "Trespasser on private property near you.", "A property owner wants a person removed in your area." },
        places = { "auto", "shop", "bank" }, crime = "disturbance", arrest_chance = 0.25,
        moods = { stall = 0.4 }, warrant = 0.1, contraband = 0.1,
        twists = { { chance = 0.25, text = "Owner adds: the person was warned off the property yesterday.", record = { crime_arrest = true } } },
    },
    -- interactive calls (lib/leonida_patrol_incidents.luau, truths and lines in lib/leonida_patrol_incident_data.luau) --
    {
        id = "domestic", title = "Domestic disturbance", weight = 1.3, on_foot = true, incident = "domestic", far = false,
        night = 1.4, day = 0.8, danger = 1, crime = "disturbance",
        brief = "A neighbour reports a couple fighting in the street near you.",
        more = { "Shouting and a possible assault between partners near you.", "A domestic argument is getting physical in your area." },
        warrant = 0.05, contraband = 0,
    },
    {
        id = "barfight", title = "Fight outside a bar", weight = 1.3, on_foot = true, incident = "barfight", places = { "bar" },
        night = 2.5, day = 0.4, danger = 1, crime = "disturbance",
        brief = "Two people are fighting outside a bar near you.",
        more = { "Staff report a fist fight outside a bar in your area.", "Bar fight spilled into the street near you." },
        warrant = 0.08, contraband = 0,
    },
    {
        id = "retail", title = "Shoplifter held by staff", weight = 1.3, on_foot = true, incident = "retail", places = { "shop", "gas" },
        day = 1.4, night = 0.8, danger = 0, crime = "theft",
        brief = "Store staff stopped a possible shoplifter near you.",
        more = { "A clerk is holding a theft suspect at a store in your area.", "Store reports a shoplifter outside the doors near you." },
        warrant = 0.08, contraband = 0,
    },
    {
        id = "party", title = "Loud party", weight = 1.1, on_foot = true, incident = "party", far = false,
        night = 3, day = 0.2, danger = 0, crime = "disturbance",
        brief = "A neighbour is complaining about a loud party near you.",
        more = { "Noise complaint: music and shouting in your area.", "Caller says a party has been too loud for hours near you." },
        warrant = 0.05, contraband = 0,
    },
    {
        id = "loiter", title = "Trespasser refuses to leave", weight = 1.1, on_foot = true, incident = "loiter", places = { "auto", "shop", "bank" },
        danger = 0, crime = "disturbance",
        brief = "An owner wants a person removed from the property near you.",
        more = { "A trespasser refuses to leave a property in your area.", "Property owner requests help with an unwanted person near you." },
        warrant = 0.05, contraband = 0,
    },
    {
        id = "prowler", title = "Car break-in", weight = 1.2, on_foot = true, incident = "prowler", places = { "auto", "shop", "gas", "bank" },
        night = 1.8, danger = 1, crime = "suspicious",
        brief = "A caller sees someone breaking into parked cars near you.",
        more = { "Car prowler reported in a parking lot in your area.", "Someone is pulling on car doors near you." },
        warrant = 0.1, contraband = 0,
    },
    {
        id = "holdup", title = "Robbery in progress", weight = 0.8, on_foot = true, incident = "holdup", places = { "shop", "gas", "bank" },
        night = 1.5, danger = 3, min_rank = 2, crime = "disturbance",
        brief = "Robbery in progress at a store near you. The suspect is armed.",
        more = { "Silent alarm: armed robbery in progress in your area.", "Clerk reports a holdup at gunpoint near you." },
        warrant = 0, contraband = 0,
    },
    {
        id = "welfare", title = "Welfare check", weight = 1, on_foot = true, incident = "welfare", far = false,
        danger = 0,
        brief = "A neighbour asks for a welfare check on someone near you.",
        more = { "Welfare check requested in your area.", "A caller is worried about a person nobody has seen for days near you." },
        warrant = 0.03, contraband = 0,
    },
    {
        id = "missing", title = "Missing person", weight = 0.9, on_foot = true, incident = "missing", far = false,
        danger = 0,
        brief = "A family reports a missing person last seen near you.",
        more = { "Missing person, possibly confused, in your area.", "A worried family member is looking for someone near you." },
        warrant = 0, contraband = 0,
    },
    {
        id = "hitwitness", title = "Hit and run: witness on scene", weight = 1.2, incident = "hitwitness", places = { "shop", "gas", "bar" },
        danger = 1, violation = true,
        brief = "A hit and run victim is waiting for you near you.",
        more = { "Hit and run, the victim saw the other car. In your area.", "A driver was hit and the other car left. The victim is waiting near you." },
        warrant = 0.1, contraband = 0.1,
    },
    {
        id = "ragevictim", title = "Road rage: victim waiting", weight = 1, incident = "ragevictim", places = { "gas", "shop" },
        danger = 1, violation = true,
        brief = "A driver reports being threatened by another driver near you.",
        more = { "Road rage victim is waiting to talk to police in your area.", "A motorist was threatened in traffic and waits near you." },
        warrant = 0.08, contraband = 0.1,
    },
    {
        id = "abandoned", title = "Abandoned vehicle", weight = 0.9, scene = "incident", incident = "abandoned", far = false,
        danger = 0, day = 1.3,
        brief = "Residents report a car abandoned at the roadside near you.",
        more = { "A car has been sitting unattended for days in your area.", "Abandoned vehicle reported near you." },
        warrant = 0, contraband = 0,
    },
}
