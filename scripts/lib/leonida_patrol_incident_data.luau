-- Leonida Patrol: the interactive calls ("incidents"), as data. Read by lib/leonida_patrol_incidents.luau.
-- Ideas from LSPDFR callout packs (no code taken from them). The dispatch side of each call (title, brief, weight,
-- places, day / night) is in lib/leonida_patrol_calls.luau under the same id, with `incident = "<id>"`.
--
-- An incident has a hidden truth, rolled when the call starts. The truth decides how the people behave, what they
-- say, what the evidence shows and which ending is right. The officer finds out by talking to everyone and looking
-- at the evidence, then acts with the normal stop menu (arrest, citation, let go) and the incident's own actions.
--
-- Fields of an incident:
--   mode     "foot" (default): the call's person on foot is the subject; the actors stand around them
--            "witness_car": a witness waits at the place; after the statement dispatch finds the suspect car
--            "abandoned": a parked car near the place is the subject, no person
--   actors   { role, label, near_m? }: people made for the call. Roles: other (a second party, can be detained
--            instead), witness, victim, caller, owner. near_m: how far from the subject (default 3.5 m)
--   opening  "fight": subject and other fight each other until the officer is close
--   ask      [role] = { { key, question } }: what the officer can ask each person ("subject" = the call's person)
--   say      [role][key] = answer, the default; a truth's `say` overrides it. {s} = the subject's first name,
--            {o} = the other party's first name. Words in ( ) are shown, not spoken.
--   ev       { { key, label, at } }: evidence rows in the menu of `at` (a role, or "car"); text in truth.ev[key]
--   acts     [role] = { action ids }: separate, detain, ems, leave, music, follow, done (witness: dispatch starts the hunt)
--   truths   { id, w (weight), guilty ("subject" | "other" | nil), verdict, act, srec, orec, mood, injured, refuse,
--            arrive, say, ev, summary }
--            verdict: arrest | cite | book (arrest or citation) | release | ems | reunite | leave | tow
--            act (person on foot): comply | stall | flee | fight | gun | knife
--            mood (car suspect of a witness_car call): comply | stall | flee_early | flee_late
--            srec / orec: record fields for the subject / the other party
--            injured: role (or "subject") that needs an ambulance; refuse: the first order (leave, music, follow) is refused
--            arrive: what dispatch adds when the officer gets there; summary: shown when the call closes (not spoken)

return {
    -- ------------------------------------------------------------------------------------------------------------
    domestic = {
        actors = { { role = "other", label = "Partner" }, { role = "witness", label = "Neighbour", near_m = 9 } },
        ask = {
            subject = { { "what", "What happened here?" }, { "hurt", "Are you hurt?" }, { "drink", "Have you two been drinking?" } },
            other = { { "what", "What happened here?" }, { "hurt", "Are you hurt?" }, { "drink", "Have you two been drinking?" } },
            witness = { { "what", "What did you see?" }, { "who", "Who started it?" }, { "before", "Has this happened before?" } },
        },
        say = {
            subject = { drink = "A couple of beers. That's not a crime.", hurt = "I'm fine." },
            other = { drink = "We had wine with dinner. Not much.", hurt = "I'm fine." },
            witness = { before = "Every few weekends. It's never been this loud.", what = "Screaming, then something hit the car. I called right away." },
        },
        ev = { { "hands", "Look at their hands and arms", "subject" }, { "ohands", "Look at their hands and arms", "other" } },
        acts = { other = { "separate", "detain", "ems" }, subject = { "ems" } },
        truths = {
            { id = "subject_hit", w = 3, guilty = "subject", verdict = "arrest", act = "stall", injured = "other",
                srec = { crime_arrest = true, honest = false, nervous = true },
                say = {
                    subject = { what = "We were just talking. Loudly. That's all." },
                    other = { what = "{s} grabbed my arm and shoved me against the car.", hurt = "My arm. It really hurts. (holds their arm)" },
                    witness = { who = "{s}. I saw {s} push {o} into the car." },
                },
                ev = { hands = "Fresh scratches on {s}'s forearms, as if someone pushed them away.", ohands = "A red mark is swelling on {o}'s upper arm." },
                summary = "{s} assaulted {o}. Arresting {s} was the right call." },
            { id = "other_hit", w = 2, guilty = "other", verdict = "arrest", act = "comply", injured = "subject",
                orec = { crime_arrest = true, honest = false, nervous = true },
                say = {
                    subject = { what = "{o} lost it and threw a bottle at me. I just want to go home.", hurt = "My head. The bottle caught me. (touches a cut)" },
                    other = { what = "Nothing happened! {s} is making a scene, like always." },
                    witness = { who = "It was {o}. {o} threw something, I heard glass break." },
                },
                ev = { hands = "A small cut above {s}'s eyebrow, still bleeding.", ohands = "{o}'s knuckles are red. There is glass on {o}'s sleeve." },
                summary = "{o} attacked {s}. The right person to arrest was {o}." },
            { id = "verbal", w = 2, verdict = "release", act = "comply",
                say = {
                    subject = { what = "We had a fight about money. Just words, I swear." },
                    other = { what = "It got loud. Nobody touched anybody." },
                    witness = { who = "Nobody hit anybody. They just scream at each other." },
                },
                ev = { hands = "No marks on {s}.", ohands = "No marks on {o}." },
                summary = "Only words were exchanged. Separating them and letting them go was enough." },
            { id = "false_report", w = 1, verdict = "release", act = "comply",
                say = {
                    subject = { what = "We were laughing. The neighbour hates us." },
                    other = { what = "We were playing music and singing. Is that illegal now?" },
                    witness = { who = "Well, I didn't actually see anything. I just heard noise.", before = "I call about them all the time." },
                },
                ev = { hands = "No marks on {s}.", ohands = "No marks on {o}." },
                summary = "A neighbour who calls on them all the time. Nothing happened." },
        },
    },

    -- ------------------------------------------------------------------------------------------------------------
    barfight = {
        actors = { { role = "other", label = "Other fighter", near_m = 3 }, { role = "witness", label = "Bouncer", near_m = 10 } },
        opening = "fight",
        ask = {
            subject = { { "what", "Why were you fighting?" }, { "drink", "How much have you had tonight?" } },
            other = { { "what", "Why were you fighting?" }, { "drink", "How much have you had tonight?" } },
            witness = { { "who", "Who threw the first punch?" }, { "weapon", "Did anyone have a weapon?" } },
        },
        say = {
            subject = { drink = "Four. Maybe five. It's a bar." },
            other = { drink = "I'm fine. Ask anyone." },
            witness = { weapon = "Not that I saw." },
        },
        ev = { { "hands", "Look at their hands and face", "subject" }, { "ohands", "Look at their hands and face", "other" },
            { "video", "Ask for the door camera video", "witness" } },
        acts = { other = { "separate", "detain", "ems" } },
        truths = {
            { id = "subject_started", w = 3, guilty = "subject", verdict = "arrest", act = "stall", injured = "other",
                srec = { crime_arrest = true, bac = 0.14, honest = false },
                say = {
                    subject = { what = "{o} looked at me wrong. That's all I'm saying." },
                    other = { what = "I was minding my own business and {s} hit me from behind." },
                    witness = { who = "{s}. Came out of nowhere and swung at {o}." },
                },
                ev = { hands = "{s}'s knuckles are split and swollen.", ohands = "{o} has a bloody nose. No marks on the hands.",
                    video = "The video shows {s} walking up and punching {o} first." },
                summary = "{s} started it. Arresting {s} for battery was right." },
            { id = "other_started", w = 2, guilty = "other", verdict = "arrest", act = "comply", injured = "subject",
                orec = { crime_arrest = true, bac = 0.15, honest = false },
                say = {
                    subject = { what = "{o} grabbed my drink and then grabbed me. I defended myself." },
                    other = { what = "{s} started it, obviously. Look at me." },
                    witness = { who = "{o} went after {s}. {s} only pushed back." },
                },
                ev = { hands = "{s} has a scratch on the cheek, the hands look fine.", ohands = "{o}'s knuckles are red and scraped.",
                    video = "The video shows {o} shoving {s} into the wall before anything else." },
                summary = "{o} was the aggressor. {s} defended themselves." },
            { id = "mutual", w = 2, verdict = "cite", act = "comply",
                srec = { crime = "disturbance", bac = 0.11 }, orec = { crime = "disturbance", bac = 0.12 },
                say = {
                    subject = { what = "We both had too much. It's over now, we're good." },
                    other = { what = "Stupid argument about a game. We're done." },
                    witness = { who = "Both of them. Squared up at the same time." },
                },
                ev = { hands = "Light bruises, nothing serious.", ohands = "Light bruises, nothing serious.",
                    video = "The video shows them both swinging at the same moment." },
                summary = "A mutual fight. A ticket for disorderly conduct fit it." },
            { id = "knife", w = 1, guilty = "subject", verdict = "arrest", act = "knife", injured = "other",
                srec = { crime_arrest = true, carry = { text = "a folding knife with blood on it", arrest = true }, bac = 0.16 },
                say = {
                    subject = { what = "Back off! This is between me and {o}!" },
                    other = { what = "{s} pulled a knife on me! Watch out!" },
                    witness = { who = "{s}. And watch it, {s} has a blade.", weapon = "{s} has a knife. I saw it." },
                },
                ev = { hands = "Blood on {s}'s hand that is not their own.", ohands = "{o} has a shallow cut on the arm.",
                    video = "The video shows {s} pulling a knife on {o}." },
                summary = "{s} pulled a knife. Assault with a deadly weapon." },
        },
    },

    -- ------------------------------------------------------------------------------------------------------------
    retail = {
        actors = { { role = "victim", label = "Store clerk", near_m = 5 } },
        ask = {
            subject = { { "what", "Did you take anything from the store?" }, { "bag", "What's in the bag?" } },
            victim = { { "what", "What happened?" }, { "sure", "Are you sure it was this person?" }, { "charges", "Do you want to press charges?" } },
        },
        say = {
            victim = { what = "They walked out with a bag of stuff and didn't stop at the register.", charges = "Yes. We're tired of this." },
        },
        ev = { { "video", "Ask to see the security video", "victim" }, { "bag", "Look in their bag", "subject" } },
        acts = {},
        truths = {
            { id = "lies", w = 3, guilty = "subject", verdict = "book", act = "comply",
                srec = { crime = "theft", carry = { text = "two bottles of liquor and razor blades with the tags on", arrest = true, theft = true }, honest = false, nervous = true },
                say = { subject = { what = "No. I didn't take anything.", bag = "Just my stuff. Personal stuff." },
                    victim = { sure = "Positive. Same jacket, same bag." } },
                ev = { video = "The video shows {s} putting bottles in a bag and walking past the register.",
                    bag = "Two bottles of liquor and razor blades, store tags still on." },
                summary = "{s} stole from the store. A citation or an arrest both fit." },
            { id = "runs", w = 2, guilty = "subject", verdict = "book", act = "flee",
                srec = { crime = "theft", carry = { text = "a stack of phone chargers with the tags on", arrest = true, theft = true } },
                say = { subject = { what = "Fine! Fine. I took a couple of chargers.", bag = "Nothing! Get your hands off it!" }, victim = { sure = "That's them. They ran when they saw you." } },
                ev = { video = "The video shows {s} stuffing chargers into a jacket.", bag = "Phone chargers, store tags still on." },
                summary = "{s} ran with stolen chargers." },
            { id = "receipt", w = 2, verdict = "release", act = "comply",
                say = { subject = { what = "I paid for everything. I have the receipt.", bag = "Groceries. The receipt is in there too." },
                    victim = { sure = "I think so. It was busy, I might be wrong.", charges = "If they paid, then no. Sorry." } },
                ev = { video = "The video shows {s} paying at the other register.", bag = "Groceries and a receipt from today, everything paid." },
                summary = "{s} paid for everything. Letting them go was right." },
            { id = "wrong_person", w = 1, verdict = "release", act = "comply",
                say = { subject = { what = "I was just walking past the store!", bag = "My gym clothes. Want to smell them?" },
                    victim = { sure = "Similar jacket. I'm not sure now, honestly." } },
                ev = { video = "The video shows a different person, taller, in a red cap.", bag = "Gym clothes. Nothing from the store." },
                summary = "The wrong person. The real thief wore a red cap." },
        },
    },

    -- ------------------------------------------------------------------------------------------------------------
    party = {
        actors = { { role = "caller", label = "Neighbour", near_m = 12 } },
        ask = {
            subject = { { "what", "We got a noise complaint. Is this your party?" }, { "drink", "Have you been drinking?" }, { "inside", "Anything going on inside I should know about?" } },
            caller = { { "what", "What's the problem?" }, { "long", "How long has this been going on?" } },
        },
        say = {
            subject = { what = "Yeah, it's my birthday. We'll keep it down.", drink = "It's a party, officer.", inside = "Just people dancing." },
            caller = { what = "The music. The bass shakes my windows. I work early.", long = "Since nine. It's always the same." },
        },
        ev = { { "look", "Look past them into the party", "subject" } },
        acts = { subject = { "music" } },
        truths = {
            { id = "cooperative", w = 3, verdict = "leave", act = "comply",
                ev = { look = "People dancing, a few drinks. Nothing illegal." },
                summary = "A party that got too loud. A word was enough." },
            { id = "drunk_hostile", w = 2, guilty = "subject", verdict = "book", act = "stall", refuse = true,
                srec = { crime = "drunk", bac = 0.18, honest = false },
                say = { subject = { what = "It's my house! Go bother someone else!", drink = "Not your business, officer." } },
                ev = { look = "Empty bottles everywhere. {s} can barely stand." },
                summary = "{s} was drunk and would not turn it down." },
            { id = "drugs", w = 1, guilty = "subject", verdict = "arrest", act = "comply",
                srec = { carry = { text = "a bag of pills and a stack of small baggies", arrest = true }, nervous = true, honest = false },
                say = { subject = { inside = "Nothing! Just music. You can't come in." } },
                ev = { look = "Someone inside is counting pills on a table and slams a door when they see you." },
                summary = "{s} was dealing pills at the party." },
            { id = "feud", w = 1, verdict = "release", act = "comply",
                say = { subject = { what = "The music is barely on! That neighbour calls every night." },
                    caller = { long = "Well, it's not that loud right now. But it will be.", what = "They're just... always there. I want them gone." } },
                ev = { look = "Quiet music, a few people talking. You can hardly hear it on the street." },
                summary = "No real noise. A neighbour feud." },
        },
    },

    -- ------------------------------------------------------------------------------------------------------------
    loiter = {
        actors = { { role = "owner", label = "Property owner", near_m = 8 } },
        ask = {
            subject = { { "what", "What are you doing here?" }, { "who", "Do you know the owner?" } },
            owner = { { "what", "What's the problem?" }, { "know", "Do you know this person?" }, { "charges", "Do you want them charged?" } },
        },
        say = {
            owner = { what = "This person won't leave my property. I asked three times.", charges = "I just want them gone." },
        },
        ev = { { "bag", "Look at their things", "subject" } },
        acts = { subject = { "leave" } },
        truths = {
            { id = "refuses", w = 3, guilty = "subject", verdict = "arrest", act = "stall", refuse = true,
                srec = { crime = "disturbance" },
                say = { subject = { what = "It's a free country. I'm not going anywhere.", who = "Don't need to." },
                    owner = { know = "Never seen them before." } },
                ev = { bag = "A backpack with clothes and a phone charger." },
                summary = "{s} refused a lawful order to leave. Arrest for trespassing was right." },
            { id = "homeless", w = 2, verdict = "leave", act = "comply",
                say = { subject = { what = "Just resting. I've got nowhere else tonight.", who = "No. I'm sorry. I'll go." },
                    owner = { know = "No. They sleep here sometimes.", charges = "No. I just don't want trouble." } },
                ev = { bag = "A blanket, some bread, a photo of a family." },
                summary = "A person with nowhere to sleep. Sending them on their way kindly was enough." },
            { id = "burglar", w = 1, guilty = "subject", verdict = "arrest", act = "flee",
                srec = { crime = "suspicious", carry = { text = "a crowbar, gloves and a flashlight", arrest = true }, warrant = true, warrant_for = "Burglary" },
                say = { subject = { what = "Looking for my cat.", who = "Sure. Old friend. Can't remember the name." }, owner = { know = "No. And the back door was forced last week." } },
                ev = { bag = "A crowbar, gloves and a flashlight." },
                summary = "{s} was casing the place for a burglary." },
            { id = "permission", w = 1, verdict = "release", act = "comply",
                say = { subject = { what = "I work here! Ask the manager.", who = "Yes! The manager hired me last week." },
                    owner = { know = "Oh. Wait. Is that the new night guy? I wasn't told.", charges = "No, no. My mistake." } },
                ev = { bag = "A uniform shirt with the company logo." },
                summary = "{s} was allowed to be there. The owner did not know." },
        },
    },

    -- ------------------------------------------------------------------------------------------------------------
    prowler = {
        actors = { { role = "witness", label = "Caller", near_m = 14 } },
        ask = {
            subject = { { "what", "What were you doing at that car?" }, { "car", "Is that your car?" } },
            witness = { { "what", "What did you see?" }, { "sure", "Is this the person?" } },
        },
        say = {
            witness = { what = "Someone was pulling on car doors, one after another." },
        },
        ev = { { "car", "Look at the car they were at", "witness" }, { "id", "Compare their ID with the car", "subject" } },
        acts = {},
        truths = {
            { id = "thief", w = 3, guilty = "subject", verdict = "arrest", act = "comply",
                srec = { crime = "suspicious", carry = { text = "a slim jim and a car stereo with cut wires", arrest = true, theft = true }, honest = false, nervous = true },
                say = { subject = { what = "Nothing. I was looking for my keys.", car = "Yeah. I mean, my friend's." },
                    witness = { sure = "That's them. Same hoodie." } },
                ev = { car = "The side window is smashed and the stereo is gone.", id = "The car is registered to someone else entirely." },
                summary = "{s} broke into the car. The stereo was in their bag." },
            { id = "locked_out", w = 2, verdict = "release", act = "comply",
                say = { subject = { what = "I locked my keys in my own car. Look, they're on the seat.", car = "Yes! It's mine. Check the plate." },
                    witness = { sure = "That's who I saw. Maybe I got it wrong." } },
                ev = { car = "No damage. The keys are on the driver's seat.", id = "The car is registered to {s}." },
                summary = "{s} was locked out of their own car." },
            { id = "fights", w = 1, guilty = "subject", verdict = "arrest", act = "fight",
                srec = { crime = "suspicious", carry = { text = "a screwdriver and two wallets that are not theirs", arrest = true, theft = true } },
                say = { subject = { what = "Back off, cop.", car = "What car? I don't see a car." }, witness = { sure = "That's them. Careful, they're aggressive." } },
                ev = { car = "Two cars with the doors forced open.", id = "Neither car is registered to {s}." },
                summary = "{s} broke into cars and attacked an officer." },
            { id = "runs", w = 1, guilty = "subject", verdict = "arrest", act = "flee",
                srec = { crime = "suspicious", carry = { text = "a stolen handbag", arrest = true, theft = true }, warrant = true, warrant_for = "Probation violation" },
                say = { subject = { what = "Okay, okay, I took a bag.", car = "No. It isn't." }, witness = { sure = "That's them!" } },
                ev = { car = "A rear window is broken, glass on the seat.", id = "Not their car." },
                summary = "{s} stole a handbag from the car and ran." },
        },
    },

    -- ------------------------------------------------------------------------------------------------------------
    holdup = {
        actors = { { role = "victim", label = "Store clerk", near_m = 7 } },
        ask = {
            subject = { { "what", "Did you just rob this store?" }, { "gun", "Do you have a weapon on you?" } },
            victim = { { "what", "What happened?" }, { "sure", "Is this the robber?" }, { "hurt", "Are you hurt?" } },
        },
        say = {
            victim = { what = "A gun in my face. Took everything in the register.", hurt = "No. Just shaking." },
        },
        ev = { { "video", "Ask for the security video", "victim" } },
        acts = { victim = { "ems" } },
        truths = {
            { id = "surrenders", w = 2, guilty = "subject", verdict = "arrest", act = "comply",
                srec = { crime_arrest = true, carry = { text = "a loaded handgun and a bag of cash from the register", arrest = true }, warrant = true, warrant_for = "Armed robbery", armed = true },
                arrive = "Units on scene: the suspect may still be nearby. Approach with caution.",
                say = { subject = { what = "Okay. Okay. Don't shoot. It's in the bag.", gun = "In my waistband. I'm not reaching for it!" },
                    victim = { sure = "Yes. That's the one." } },
                ev = { video = "The video shows {s} pointing a handgun at the clerk." },
                summary = "{s} robbed the store at gunpoint and gave up." },
            { id = "shootout", w = 2, guilty = "subject", verdict = "arrest", act = "gun",
                srec = { crime_arrest = true, carry = { text = "a handgun and a bag of cash", arrest = true }, warrant = true, warrant_for = "Armed robbery", armed = true },
                arrive = "Update: the suspect is armed and not giving up. Use extreme caution.",
                say = { subject = { what = "You're not taking me in!", gun = "Come and find out." }, victim = { sure = "That's the one! Careful, still armed!" } },
                ev = { video = "The video shows {s} firing a shot into the ceiling." },
                summary = "{s} robbed the store and opened fire on police." },
            { id = "runs", w = 2, guilty = "subject", verdict = "arrest", act = "flee",
                srec = { crime_arrest = true, carry = { text = "a bag of cash and a replica pistol", arrest = true }, warrant = true, warrant_for = "Armed robbery" },
                say = { subject = { what = "It's not even a real gun, okay?", gun = "It's fake! It's a toy!" }, victim = { sure = "Yes! That's the one." } },
                ev = { video = "The video shows {s} with a pistol, running out the door." },
                summary = "{s} robbed the store and ran." },
            { id = "wrong_man", w = 1, verdict = "release", act = "comply",
                arrive = "Units on scene: suspect description is vague. Confirm with the clerk.",
                say = { subject = { what = "Rob? I was buying gum! I hid behind the shelf when it happened!", gun = "No! I'm a customer!" },
                    victim = { sure = "No! That's a customer. The robber ran out the back." } },
                ev = { video = "The video shows {s} hiding behind a shelf while a masked person robs the register." },
                summary = "{s} was a customer, not the robber." },
        },
    },

    -- ------------------------------------------------------------------------------------------------------------
    welfare = {
        actors = { { role = "caller", label = "Neighbour", near_m = 10 } },
        ask = {
            subject = { { "ok", "Are you alright?" }, { "meds", "Do you take any medication?" }, { "drink", "Have you been drinking?" } },
            caller = { { "what", "Why did you call?" }, { "know", "How well do you know them?" } },
        },
        say = {
            subject = { ok = "I'm fine. Why are the police here?", meds = "No.", drink = "No." },
            caller = { what = "I haven't seen them in two days and they didn't answer the door.", know = "Next door, ten years now." },
        },
        ev = { { "look", "Check how they are doing", "subject" } },
        acts = { subject = { "ems" } },
        truths = {
            { id = "fine", w = 2, verdict = "release", act = "comply",
                say = { subject = { ok = "I was visiting my sister. My phone was off. I'm fine, really." } },
                ev = { look = "Alert, steady, no signs of trouble." },
                summary = "{s} was fine. A good neighbour, a short visit." },
            { id = "medical", w = 3, verdict = "ems", act = "comply", injured = "subject",
                say = { subject = { ok = "I feel... strange. Dizzy.", meds = "Insulin. I... I think I forgot." } },
                ev = { look = "Pale, sweating and confused. A medical bracelet says diabetic." },
                summary = "{s} needed an ambulance: low blood sugar." },
            { id = "drunk", w = 2, verdict = "release", act = "stall",
                srec = { bac = 0.19 },
                say = { subject = { ok = "Never better! Leave me alone.", drink = "A little. A lot. Who's counting." } },
                ev = { look = "Unsteady and smells strongly of alcohol, but not in danger." },
                summary = "{s} was drunk at home. No crime, no danger." },
            { id = "warrant", w = 1, guilty = "subject", verdict = "arrest", act = "flee",
                srec = { warrant = true, warrant_for = "Failure to appear in court" },
                say = { subject = { ok = "I'm fine. You can go now." }, caller = { know = "Not well. They moved in a month ago." } },
                ev = { look = "Healthy, but nervous and looking for a way out." },
                summary = "{s} was hiding from a warrant." },
        },
    },

    -- ------------------------------------------------------------------------------------------------------------
    missing = {
        actors = { { role = "caller", label = "Family member", near_m = 30 } },
        ask = {
            subject = { { "ok", "Are you alright?" }, { "name", "Can you tell me your name?" }, { "home", "Do you know where you are?" } },
            caller = { { "who", "Who is missing?" }, { "health", "Any medical problems?" } },
        },
        say = {
            caller = { who = "{s}. They went out this afternoon and never came back.", health = "None that I know of." },
            subject = { name = "{s}. Why?" },
        },
        ev = { { "look", "Check on them", "subject" } },
        acts = { subject = { "follow", "ems" } },
        truths = {
            { id = "elderly", w = 3, verdict = "reunite", act = "comply",
                say = { subject = { ok = "I was going to the bakery. But it's moved, I think.", home = "Of course. This is... no, wait.", name = "{s}. I think." },
                    caller = { health = "Memory problems. The doctor says early dementia." } },
                ev = { look = "Confused but unhurt. A wristband with a home address." },
                summary = "{s} got lost. Bringing them back was the job." },
            { id = "teen", w = 2, verdict = "reunite", act = "stall", refuse = true,
                say = { subject = { ok = "I'm fine. I'm not going back.", home = "Yes. Far enough from home." },
                    caller = { health = "No. We had a fight. I said some things." } },
                ev = { look = "Upset, but healthy." },
                summary = "{s} ran off after a fight at home. Talking them into going back was right." },
            { id = "hurt", w = 1, verdict = "ems", act = "comply", injured = "subject",
                say = { subject = { ok = "I fell. My ankle. I can't walk on it.", home = "Yes, but I couldn't get anywhere." } },
                ev = { look = "A swollen ankle. Probably broken." },
                summary = "{s} fell and was hurt. An ambulance was needed." },
            { id = "drunk", w = 1, verdict = "reunite", act = "comply",
                srec = { bac = 0.17 },
                say = { subject = { ok = "Officer! Have you seen my friends?", home = "The beach? No." } },
                ev = { look = "Drunk and cheerful. No injuries." },
                summary = "{s} had a few too many and lost the group." },
        },
    },

    -- ------------------------------------------------------------------------------------------------------------
    hitwitness = {
        mode = "witness_car",
        actors = { { role = "victim", label = "Victim" } },
        ask = {
            victim = { { "what", "What happened?" }, { "car", "What did the other car look like?" }, { "way", "Which way did they go?" }, { "hurt", "Are you hurt?" } },
        },
        say = {
            victim = { what = "They backed right into me and just drove off.", car = "A normal car. I got part of the plate.",
                way = "That way. Not long ago. You can still catch them.", hurt = "I'm okay. Just shaken." },
        },
        ev = { { "damage", "Look at the damage", "victim" } },
        acts = { victim = { "ems", "done" } },
        truths = {
            { id = "drunk", w = 2, verdict = "arrest", mood = "stall", srec = { bac = 0.14, dui = true },
                say = { victim = { what = "The driver could barely stay in the lane before hitting me." } },
                ev = { damage = "Paint on the bumper, and the other car's headlight glass on the road." },
                summary = "The driver was drunk. DUI and leaving the scene." },
            { id = "panicked", w = 2, verdict = "arrest", mood = "flee_early", srec = { license = "Suspended" },
                say = { victim = { way = "That way. They were speeding." } },
                ev = { damage = "A deep dent and scraped paint." },
                summary = "The driver ran because the license was suspended." },
            { id = "unaware", w = 2, verdict = "cite", mood = "comply", srec = { honest = true },
                say = { victim = { what = "A small bump. Maybe they didn't feel it." } },
                ev = { damage = "A scratch on the bumper. Minor." },
                summary = "A small bump the driver may not have noticed. A citation was enough." },
            { id = "hurt", w = 1, verdict = "cite", mood = "flee_late", injured = "victim",
                say = { victim = { hurt = "My neck. It hurts when I turn my head.", what = "They hit me hard and kept going." } },
                ev = { damage = "The rear is crushed. That was a hard hit." },
                summary = "The victim was hurt. An ambulance and the driver found were the job." },
        },
    },

    -- ------------------------------------------------------------------------------------------------------------
    ragevictim = {
        mode = "witness_car",
        actors = { { role = "victim", label = "Victim" } },
        ask = {
            victim = { { "what", "What happened?" }, { "weapon", "Did they threaten you with anything?" }, { "way", "Which way did they go?" } },
        },
        say = {
            victim = { what = "This maniac tailgated me, then cut me off and screamed at me.", weapon = "Just words. And a finger.",
                way = "That way. You can still catch them." },
        },
        ev = { { "dashcam", "Ask for the dashcam video", "victim" } },
        acts = { victim = { "done" } },
        truths = {
            { id = "armed", w = 2, verdict = "arrest", mood = "stall",
                srec = { contraband = { text = "a loaded handgun under the seat", arrest = true }, armed = true },
                say = { victim = { weapon = "A gun! They pointed a gun at me!" } },
                ev = { dashcam = "The dashcam shows the driver holding a gun out of the window." },
                summary = "The driver threatened the victim with a gun." },
            { id = "victim_started", w = 1, verdict = "release", mood = "comply", srec = { honest = true },
                say = { victim = { what = "They were rude to me! I only slowed down a little." } },
                ev = { dashcam = "The dashcam shows the caller braking hard in front of the other car, on purpose." },
                summary = "The caller started it by brake-checking. The other driver was not to blame." },
            { id = "flees", w = 2, verdict = "arrest", mood = "flee_early",
                ev = { dashcam = "The dashcam shows the other car ramming the victim's bumper twice." },
                summary = "The driver rammed the victim and ran from police." },
            { id = "heated", w = 2, verdict = "cite", mood = "comply",
                ev = { dashcam = "The dashcam shows tailgating and a dangerous cut-off." },
                summary = "Reckless driving in anger. A citation fit it." },
        },
    },

    -- ------------------------------------------------------------------------------------------------------------
    abandoned = {
        mode = "abandoned",
        actors = { { role = "owner", label = "Owner" } },
        ask = {
            owner = { { "what", "Is this your car?" }, { "why", "Why is it parked here?" } },
        },
        say = {
            owner = { what = "Yes. Sorry. It's mine.", why = "It died on me. A tow truck is coming." },
        },
        ev = {},
        acts = {},
        truths = {
            { id = "stolen", w = 2, verdict = "tow", plate = "stolen",
                ev = { inside = "The ignition is torn out and wires hang loose.", hood = "The engine is cold." },
                summary = "A stolen car, dumped after a joyride." },
            { id = "crime", w = 1, verdict = "tow", plate = "stolen",
                arrive = "Dispatch: be advised, a car like this was seen leaving a robbery yesterday.",
                ev = { inside = "A ski mask and a bag with cash on the back seat.", hood = "The engine is cold." },
                summary = "The getaway car of a robbery. Towed as evidence." },
            { id = "broken", w = 2, verdict = "release", owner = true,
                ev = { inside = "A note on the dashboard: Broken down, tow coming.", hood = "The engine is still warm." },
                summary = "A broken-down car. The owner had it handled." },
            { id = "parked", w = 2, verdict = "tow", plate = "expired",
                ev = { inside = "Dust on the seats. Parking tickets on the windshield.", hood = "The engine is cold." },
                summary = "A car left for weeks with an expired registration." },
        },
    },
}
