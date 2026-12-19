-- Leonida Patrol: stop extras (ideas from LSPDFR and its plugins, no code taken from them). Each part has a switch
-- in Settings, all on by default:
--   x_consent  Search consent and probable cause: the driver may refuse a search. A search without consent and
--              without probable cause costs XP, and what it finds is thrown out in court.
--   x_fst      Field sobriety test: walk-and-turn, one-leg stand and the eyes. A failed test is probable cause and
--              backs a DUI charge in court like a breath test.
--   x_inspect  Inspect the vehicle: a walk around the car finds equipment defects, cited as one "Equipment violation".
--   x_resist   Resisting arrest: a guilty, non-compliant person may break free at the cuffs and run. Pointing your
--              gun first (hands up) prevents it.
--   x_goals    Shift goals: three small goals per shift, each worth a bonus.
-- Pure game logic: no new natives. Resisting uses the flee of the armed and foot modules.

type Record = any
type Stop = any

return function(M: any)
    local C: any, V: any = M.C, M.V
    local log, hint, rand, add_xp = M.log, M.hint, M.rand, M.add_xp

    local function flag(key: string): boolean
        return vise.storage.get(key) ~= false
    end
    V.x_consent, V.x_fst, V.x_inspect = flag("x_consent"), flag("x_fst"), flag("x_inspect")
    V.x_resist, V.x_goals = flag("x_resist"), flag("x_goals")

    -- ---------------------------------------------------------------------
    -- Vehicle search: consent, probable cause, lawful or not
    -- ---------------------------------------------------------------------
    C.CONSENT_GUILTY, C.CONSENT_CLEAN = 0.25, 0.85 -- chance to agree to a search
    C.CONSENT_PERSONA = { annoyed = -0.2, cocky = -0.25, polite = 0.1, panicked = 0.05 }
    C.ILLEGAL_SEARCH_XP = -30

    -- the reason the officer may search without consent, or nil
    function V.probable_cause(s: Stop): string?
        local r = s.record
        if s.cuffed then
            return "search after an arrest"
        elseif r.checked and r.warrant then
            return "active warrant"
        elseif r.plate_run and r.stolen then
            return "stolen vehicle"
        elseif r.breath_tested and r.dui then
            return "failed breath test"
        elseif r.drug_tested and r.drugs == true then
            return "positive drug test"
        elseif r.fst_fail then
            return "failed field sobriety test"
        elseif r.frisked and r.carry ~= nil and r.carry.arrest then
            return "found on the driver"
        elseif r.admitted then
            return "the driver told you"
        end
        return nil
    end

    local function search_text(r: Record): string
        local c = r.contraband
        return if c ~= nil then "You found " .. c.text .. " in the car." else "Nothing illegal in the car."
    end

    local function guilty(r: Record): boolean
        return r.contraband ~= nil or r.carry ~= nil or r.warrant or r.stolen or r.dui or r.drugs == true
    end

    -- "Search the vehicle" in both stop menus: returns the title and text of the result
    function V.search_car(s: Stop): (string, string)
        local r = s.record
        if r.searched then
            return "SEARCH", search_text(r)
        end
        local why: string? = nil
        if not V.x_consent then
            why = ""
        else
            local pc = V.probable_cause(s)
            if pc ~= nil then
                why = "Probable cause (" .. pc .. "). "
            else
                if r.consent == nil then
                    local persona = if V.persona_of ~= nil then V.persona_of(r) else "polite"
                    local chance = (if guilty(r) then C.CONSENT_GUILTY else C.CONSENT_CLEAN) + (C.CONSENT_PERSONA[persona] or 0)
                    r.consent = rand() < chance
                    log(string.format("search: %s asked for consent, %s (%.2f)", r.name, tostring(r.consent), chance))
                    if not r.consent then
                        return string.upper(r.name), "\"No. You are not searching my car.\" Without consent you need probable cause: "
                            .. "a failed test, something found on them, a warrant, a stolen car, an admission, or an arrest. "
                            .. "Search again to do it anyway."
                    end
                end
                if r.consent then
                    why = "They agree to the search. "
                else
                    -- the officer searches anyway: unlawful, the evidence will not hold
                    why = "Search without consent or probable cause: anything found will not hold in court. "
                    r.search_illegal = true
                    add_xp(C.ILLEGAL_SEARCH_XP, "unlawful search of " .. r.name .. "'s car")
                    if V.shift ~= nil then
                        V.shift.mistakes += 1
                    end
                    if V.change_rep ~= nil then
                        V.change_rep(C.REP.search_bad, "unlawful search")
                    end
                end
            end
        end
        r.searched = true
        r.search_ok = not r.search_illegal
        log("search: " .. r.name .. (if r.search_illegal then " (unlawful)" else " (lawful)"))
        return "SEARCH", (why or "") .. search_text(r)
    end

    -- ---------------------------------------------------------------------
    -- Field sobriety test
    -- ---------------------------------------------------------------------
    function V.field_sobriety(r: Record)
        if V.roll_drugs ~= nil then
            V.roll_drugs(r)
        end
        if r.fst_clues == nil then
            local bac = r.bac or 0
            local clues: number
            if bac >= C.LEGAL_BAC or r.drugs == true then
                clues = 4 + math.floor(rand() * 3) -- 4..6
            elseif bac >= 0.05 then
                clues = 2 + math.floor(rand() * 2) -- 2..3
            else
                clues = if rand() < 0.15 then 1 else 0
            end
            r.fst_clues = clues
        end
        r.fst_done = true
        r.fst_fail = r.fst_clues >= 4
        local walk = if r.fst_clues >= 4 then "misses heel to toe, steps off the line"
            elseif r.fst_clues >= 2 then "stops once, keeps the line" else "steady, every step on the line"
        local leg = if r.fst_clues >= 5 then "sways, puts the foot down twice"
            elseif r.fst_clues >= 3 then "sways a little" else "holds the count"
        local eyes = if r.fst_clues >= 4 then "jerky" elseif r.fst_clues >= 2 then "a little jerky" else "smooth"
        V.result("FIELD SOBRIETY TEST", string.format("Walk and turn: %s. One-leg stand: %s. Eyes: %s. %d of 6 clues: %s.",
            walk, leg, eyes, r.fst_clues, if r.fst_fail then "FAILED" else "passed"))
    end

    -- ---------------------------------------------------------------------
    -- Vehicle inspection: equipment defects, rolled once per car
    -- ---------------------------------------------------------------------
    C.DEFECTS = {
        { text = "broken taillight", chance = 0.12, fine = 75 },
        { text = "window tint darker than allowed", chance = 0.08, fine = 120 },
        { text = "bald front tires", chance = 0.06, fine = 150, unsafe = true }, -- unsafe: a reason to impound
        { text = "cracked windshield", chance = 0.07, fine = 90, unsafe = true },
        { text = "no working plate light", chance = 0.06, fine = 60 },
    }

    function V.defects_of(r: Record): { any }
        if r.defects == nil then
            r.defects = {}
            for _, d in C.DEFECTS do
                if rand() < d.chance then
                    table.insert(r.defects, d)
                end
            end
        end
        return r.defects
    end

    function V.inspect_car(r: Record)
        r.inspected = true
        local list = V.defects_of(r)
        if #list == 0 then
            V.result("INSPECTION", "Lights, tires, glass and plate are fine.")
            return
        end
        local names = {}
        for _, d in list do
            table.insert(names, d.text)
        end
        V.result("INSPECTION", "Equipment defects: " .. table.concat(names, ", ") .. ".")
    end

    -- one citation for all defects (12 rows is the most a list menu shows, so not one row per defect)
    table.insert(C.OFFENSES, { text = "Equipment violation", fine = 90, proof = "inspected",
        applies = function(r: Record, kind: any): boolean
            return #V.defects_of(r) > 0
        end })

    -- ---------------------------------------------------------------------
    -- Resisting arrest
    -- ---------------------------------------------------------------------
    C.RESIST_SHARE = 0.5 -- of the person's readiness to run on foot (V.foot_flee_will, at most 0.65)

    -- true = the person broke free and runs (the cuffs are not on)
    function V.try_resist(s: Stop): boolean
        if not V.x_resist or s.resisted or s.compliant or V.foot_flee_will == nil then
            return false
        end
        s.resisted = true -- one try per stop
        local me = V.tick_me
        if me == nil then
            return false
        end
        local chance = V.foot_flee_will(s.record) * C.RESIST_SHARE
        local roll = rand()
        log(string.format("resist: %s chance %.2f, %s", s.record.name, chance, if roll < chance then "runs" else "no"))
        if roll >= chance then
            return false
        end
        local ran = false
        if s.foot then
            ran = V.foot_resist ~= nil and V.foot_resist(s, me)
        elseif s.driver_out and M.vehicle_of(s.driver) == nil then
            ran = V.resist_run ~= nil and V.resist_run(s, me)
        end
        if ran then
            s.record.resisted = true
            hint("ARREST", s.record.name .. " pulls free and runs! Catch them, then arrest them again.", 6)
        end
        return ran
    end

    -- ---------------------------------------------------------------------
    -- Shift goals
    -- ---------------------------------------------------------------------
    C.GOALS = {
        { id = "ticket", text = "Write %d tickets", n = 2 },
        { id = "arrest", text = "Make a lawful arrest", n = 1 },
        { id = "warn", text = "Give a verbal warning", n = 1 },
        { id = "pursuit", text = "End a pursuit", n = 1 },
        { id = "solid", text = "Book a prisoner with every charge proven", n = 1 },
        { id = "clean", text = "Let %d innocent drivers go without a ticket", n = 2 },
    }
    C.GOAL_XP = 60
    V.goals = nil :: { any }?

    local function goal_text(g: any): string
        return string.format(g.def.text, g.def.n)
    end

    local function start_goals()
        local pool = table.clone(C.GOALS)
        local list = {}
        for _ = 1, 3 do
            local i = math.floor(rand() * #pool) + 1
            table.insert(list, { def = table.remove(pool, i), got = 0, done = false })
        end
        V.goals = list
        local names = {}
        for _, g in list do
            table.insert(names, goal_text(g))
        end
        hint("SHIFT GOALS", table.concat(names, "  ·  "), 10)
        log("goals: " .. table.concat(names, "; "))
    end

    local function bump(id: string)
        if V.goals == nil then
            return
        end
        for _, g in V.goals do
            if not g.done and g.def.id == id then
                g.got += 1
                if g.got >= g.def.n then
                    g.done = true
                    add_xp(C.GOAL_XP, "shift goal: " .. string.lower(goal_text(g)))
                else
                    hint("SHIFT GOALS", string.format("%s: %d of %d.", goal_text(g), g.got, g.def.n), 5)
                end
            end
        end
    end

    -- the court verdict of a case, as the career module decides it
    local function solid(case: any): boolean
        if case == nil or #case.charges == 0 then
            return false
        end
        for _, c in case.charges do
            if not c.proven then
                return false
            end
        end
        return true
    end

    local base_note = V.note
    V.note = function(event: string, a: any, b: any)
        base_note(event, a, b)
        if event == "duty" then
            if a and V.x_goals and not V.resuming then
                start_goals()
            elseif not a then
                V.goals = nil
            end
        elseif event == "ticket" and a then
            bump("ticket")
        elseif event == "arrest" and a then
            bump("arrest")
        elseif event == "release" then
            bump(if a == "warn" then "warn" elseif a == "clean" or a == nil then "clean" else "")
        elseif event == "pursuit" then
            bump("pursuit")
        elseif event == "booked" and solid(a) then
            bump("solid")
        end
    end
end
