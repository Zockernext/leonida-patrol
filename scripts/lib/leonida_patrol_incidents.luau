-- Leonida Patrol: interactive calls ("incidents") and call variety. Ideas from LSPDFR callout packs, no code taken
-- from them. Part of leonida_patrol.luau; the main script calls the returned function once.
--
-- An incident is a dispatch call (lib/leonida_patrol_calls.luau, field `incident`) with a hidden truth and people to
-- talk to (lib/leonida_patrol_incident_data.luau). Three kinds:
--   foot         the call's person on foot is the subject of a normal stop on foot. Witnesses, victims or a second
--                party are made around them (VISE::_CREATE_PED through V.create_ped, as the suspect module; a person
--                from the street when that fails). "The call" in the stop menu holds the call's own questions,
--                evidence and actions. A second party can be detained instead of the first.
--   witness_car  a victim waits at the place. Their statement sends dispatch after the suspect car (the normal hunt).
--   abandoned    a parked car near the place is checked (plate, inside, hood) and towed or left.
-- When the stop ends the incident is judged against the truth: XP, reputation and a short case note.
--
-- Hooks (so the main script changes little): V.foot_found, V.hunt, V.suspect_found and V.begin_scene are wrapped;
-- V.pick_kind is replaced (switch per call type, no call twice in a row, rank and danger scaling). The main script
-- calls V.update_incident, V.incident_key, V.incident_hud and V.incident_stop_end; the foot menu calls
-- V.incident_actions. Natives: only ones the mod already uses (TASK_COMBAT_PED, TASK_GO_TO_ENTITY, CLEAR_PED_TASKS_
-- IMMEDIATELY, PED::IS_PED_MALE, ENTITY health and mission flags, STREAMING models), each in pcall through M.call or
-- V.ai. Log prefix "incident:". Experimental, untested in game.

type Stop = any

return function(M: any)
    local C: any, V: any = M.C, M.V
    local GameUI = M.GameUI
    local log, hint, call, pos, valid, is_dead = M.log, M.hint, M.call, M.pos, M.valid, M.is_dead
    local vehicle_of, driver_of, dist_between, handle_buf = M.vehicle_of, M.driver_of, M.dist_between, M.handle_buf
    local follow_blip, remove_blip, remove_prompt = M.follow_blip, M.remove_blip, M.remove_prompt
    local rand, pick, add_xp, make_record = M.rand, M.pick, M.add_xp, M.make_record

    local D: any = {}
    do
        local ok, data = pcall(require, "leonida_patrol_incident_data")
        if ok and type(data) == "table" then
            D = data
        else
            log("incident: no incident data, the calls run as plain calls: " .. tostring(data))
        end
    end
    local pool: any = nil
    do
        local ok, p = pcall(require, "leonida_patrol_pool")
        pool = if ok and type(p) == "table" then p else nil
    end

    C.INC_TALK_M = 3.5 -- the stop key talks to a person of the call this close
    C.INC_PROMPT_M = 3.0 -- the game's TALK prompt over a person of the call within this
    C.INC_NEAR_M = 3.5 -- default distance of an actor from the subject
    C.INC_LOAD_S, C.INC_FIND_S = 8, 6 -- spawn: model load, find the new person in the nearby list
    C.INC_STREET_M = 40 -- fallback: a person from the street this close to the spot
    C.INC_BREAK_UP_M = 14 -- two fighters stop when the officer is this close
    C.INC_FIGHT_RENEW_S = 5
    C.INC_SIGN_S, C.INC_SIGN_GAP_S = 2.0, 2.0 -- the subject attacks: warning sign after, attack this much later
    C.INC_ATTACK_MAX_S = 60
    C.INC_GIVE_UP = 0.55 -- a fist fighter gives up at this share of the starting health
    C.INC_GUN_WAIT_S = 4
    C.INC_FOLLOW_S = 3 -- the follow order is renewed this often
    C.INC_REUNITE_M = 5
    C.INC_OWNER_S = 25 -- abandoned car: the owner turns up this long after the officer arrived
    C.INC_OWNER_FROM_M = 22
    C.INC_ABANDON_M = 400 -- an incident without a stop ends when the officer is this far away
    C.INC_MAX_S = 900
    C.INC_XP_RIGHT, C.INC_XP_OK, C.INC_XP_WRONG = 60, 10, -40
    C.INC_XP_DETAIL, C.INC_XP_DETAIL_MAX = 10, 40
    C.INC_XP_EMS = 20
    C.INC_RECENT = 2 -- the last this many calls are not picked again (when others are left)
    -- danger 0..3 times this per rank above Cadet: dangerous calls grow with rank, calm ones shrink a little
    C.INC_DANGER_STEP = 0.12
    -- first names by the model's sex (from C.FIRST_NAMES, so the voice set knows them)
    C.NAMES_M = { "Marco", "Tyrell", "Ramon", "Dwayne", "Hector", "Luis", "Andre", "Rico" }
    C.NAMES_F = { "Denise", "Ashley", "Kayla", "Brianna", "Crystal", "Tammy", "Jolene", "Shannon" }
    -- spoken lines of the actions (in callout-lines.txt for the voice set)
    C.INC_LINES = {
        leave_q = "You need to leave this property now.",
        leave_ok = "Fine. I'm going.",
        leave_no = "I'm not going anywhere.",
        leave_no2 = "Then arrest me.",
        music_q = "Turn the music down, please.",
        music_ok = "Alright, alright. I'll turn it down.",
        music_no = "It's my party. I'll play what I want.",
        follow_q = "Come with me. Your family is waiting.",
        follow_ok = "Okay. Take me to them.",
        follow_no = "No. I'm not going back.",
        reunite = "Oh, thank god. Thank you, officer.",
        sep_q = "Wait over there by my car, please.",
        sep_ok = "Fine. I'll wait over there.",
        ems = "Dispatch, I need an ambulance at my location.",
        id_q = "Can I see some ID?",
        id_ok = "Here you go.",
        hunt = "Thanks. Dispatch, find that car.",
        broke_up = "Police! Break it up!",
    }
    C.INC_SIGNS = { "(clenches their fists)", "(squares up to you)", "(reaches into a pocket)", "(steps toward you, shouting)" }

    V.inc = nil :: any
    V.recent_calls = {} :: { string }
    V.call_off = {} :: { [string]: boolean }
    for _, k in C.CALLOUTS do
        if vise.storage.get("call_" .. k.id) == false then
            V.call_off[k.id] = true
        end
    end

    local function first(name: string): string
        return string.match(name, "^(%S+)") or name
    end

    -- {s} / {o}: first names of the subject and the other party
    local function fmt(inc: any, text: string): string
        local s_name = if inc.names.subject ~= nil then first(inc.names.subject) else "the person"
        local o_name = if inc.names.other ~= nil then first(inc.names.other) else "the other one"
        return (string.gsub(string.gsub(text, "{s}", s_name), "{o}", o_name))
    end

    local function roll_truth(def: any): any
        local total = 0
        for _, t in def.truths do
            total += t.w or 1
        end
        local r = rand() * total
        for _, t in def.truths do
            r -= t.w or 1
            if r <= 0 then
                return t
            end
        end
        return def.truths[1]
    end

    -- the name fits the model (the voice set picks the voice by first name)
    local function name_for(ped: string?, rec: any)
        local male = rand() < 0.5
        if ped ~= nil then
            local ok, m = call("PED::IS_PED_MALE", "h->b", ped)
            if ok and type(m) == "boolean" then
                male = m
            end
        end
        rec.name = pick(if male then C.NAMES_M else C.NAMES_F) .. " " .. pick(C.LAST_NAMES)
    end

    local function health(h: string): number
        local ok, hp = call("ENTITY::GET_ENTITY_HEALTH", "h->i32", h)
        return if ok and type(hp) == "number" then hp else 0
    end

    local function combat(a: string, b: string): boolean
        return V.ai("combat", "TASK::TASK_COMBAT_PED", "h,h,u32,i32,i32,i32->", a, b, 0, 16, 6000, 0)
    end

    local function clear_tasks(h: string)
        call("TASK::CLEAR_PED_TASKS_IMMEDIATELY", "h,b,b->", h, false, false)
        V.keep_driver(h, true)
    end

    local function say(name: string, text: string, seconds: number?)
        hint(string.upper(name), text, seconds or 8)
    end

    local function officer(text: string)
        if V.speak_as ~= nil then
            pcall(V.speak_as, "officer", text)
        end
    end

    local function line(inc: any, who: string, key: string): string
        local t = inc.truth.say
        local l = (t ~= nil and t[who] ~= nil and t[who][key]) or (inc.def.say[who] ~= nil and inc.def.say[who][key])
        return fmt(inc, l or "I don't know anything about that.")
    end

    -- ---------------------------------------------------------------------
    -- Call choice: switches, no repeat, rank and danger (replaces V.pick_kind)
    -- ---------------------------------------------------------------------
    local function rank_index(): number
        local xp = M.get_xp()
        local idx = 1
        for i, r in C.RANKS do
            if xp >= r.xp then
                idx = i
            end
        end
        return idx
    end

    function V.call_weight(k: any, night: boolean, rank: number): number
        if V.call_off[k.id] or rank < (k.min_rank or 1) then
            return 0
        end
        if k.incident ~= nil and D[k.incident] == nil then
            return 0 -- data missing: never offered
        end
        local danger = k.danger or 0
        local f = 1 + (rank - 1) * C.INC_DANGER_STEP * (danger - 0.5)
        return V.kind_weight(k, night) * V.rep_weight(k) * math.max(f, 0.25)
    end

    function V.pick_kind(): any
        local ok_h, hour = call("CLOCK::GET_CLOCK_HOURS", "->i32")
        local night = ok_h and type(hour) == "number" and (hour >= 21 or hour < 5)
        local rank = rank_index()
        local function choose(skip_recent: boolean): any
            local total, ws = 0, {}
            for i, k in C.CALLOUTS do
                local w = V.call_weight(k, night, rank)
                if skip_recent and table.find(V.recent_calls, k.id) ~= nil then
                    w = 0
                end
                ws[i] = w
                total += w
            end
            if total <= 0 then
                return nil
            end
            local r = rand() * total
            for i, k in C.CALLOUTS do
                r -= ws[i]
                if r <= 0 and ws[i] > 0 then
                    return k
                end
            end
            return nil
        end
        local k = choose(true) or choose(false) or C.CALLOUTS[1]
        table.insert(V.recent_calls, 1, k.id)
        while #V.recent_calls > C.INC_RECENT do
            table.remove(V.recent_calls)
        end
        log(string.format("dispatch: call %s (rank %d, %s)", k.id, rank, if night then "night" else "day"))
        return k
    end

    function V.set_call_on(id: string, on: boolean)
        V.call_off[id] = if on then nil else true
        vise.storage.set("call_" .. id, on)
    end

    -- ---------------------------------------------------------------------
    -- People of the call: made one after another (one spawn job at a time)
    -- ---------------------------------------------------------------------
    local function pick_model(male: boolean?): string?
        if pool == nil then
            return nil
        end
        local m = if male == nil then rand() < 0.55 else male
        local list = if m then pool.peds_m else pool.peds_f
        if list == nil or #list == 0 then
            return nil
        end
        return "0x" .. pick(list)
    end

    local function model_of(h: string): string?
        local ok, m = call("ENTITY::GET_ENTITY_MODEL", "h->u64", h)
        return if ok and type(m) == "string" then string.upper(m) else nil
    end

    local function used_by_call(inc: any, h: string): boolean
        local s = M.stop()
        if s ~= nil and s.driver == h then
            return true
        end
        for _, a in inc.actors do
            if a.ped == h then
                return true
            end
        end
        return V.partner ~= nil and (V.partner :: any).ped == h
    end

    local function actor_ready(inc: any, a: any, ped: string, how: string)
        a.ped = ped
        a.state = "ready"
        call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", ped, true, true)
        pcall(vise.native.call, "ENTITY::SET_ENTITY_VISIBLE", "h,b->", ped, true)
        pcall(vise.native.call, "ENTITY::SET_ENTITY_ALPHA", "h,i32,b->", ped, 255, false)
        pcall(vise.native.call, "ENTITY::PLACE_ENTITY_ON_GROUND_PROPERLY", "h,b->b", ped, false)
        clear_tasks(ped)
        a.rec = make_record({ warrant = 0.03, contraband = 0 })
        if inc.mode == "abandoned" and a.role == "owner" then
            a.rec.name = inc.rec.owner -- the name the plate check shows
        else
            name_for(ped, a.rec)
        end
        a.rec.crime, a.rec.carry, a.rec.crime_arrest = nil, nil, nil
        if a.role == "other" then
            inc.names.other = a.rec.name
            local t = inc.truth
            if t.guilty == "other" then
                a.rec.crime = inc.kind.crime
                a.rec.honest, a.rec.nervous = false, true
            end
            for k, v in t.orec or {} do
                a.rec[k] = v
            end
            a.rec.dui = false
        end
        a.injured = inc.truth.injured == a.role
        a.blip = follow_blip(ped, C.COLOR_WHITE, nil)
        V.done_people[ped] = true -- never picked again as a random suspect
        log(string.format("incident: %s (%s) ready, %s", a.label, a.rec.name, how))
        if a.walk_to ~= nil and valid(a.walk_to) then
            call("TASK::TASK_GO_TO_ENTITY", "h,h,i32,f32,f32->", ped, a.walk_to, 30000, 2.0, 1.0)
        end
        if inc.mode == "witness_car" and inc.phase == "witness" then
            hint(string.upper(inc.kind.title), string.format("The %s is marked in white on your map. Talk to them.", string.lower(a.label)), 8)
        end
    end

    local function actor_from_street(inc: any, a: any, me: string, x: number, y: number): boolean
        local best, best_d = nil, C.INC_STREET_M
        for _, h in V.nearby_peds(me) do
            if h ~= me and not is_dead(h) and vehicle_of(h) == nil and not M.is_cop_quiet(h) and not used_by_call(inc, h)
                and V.is_person(me, h, nil) then
                local hx, hy = pos(h)
                if hx ~= nil then
                    local d = math.sqrt(((hx :: number) - x) ^ 2 + ((hy :: number) - y) ^ 2)
                    if d < best_d then
                        best, best_d = h, d
                    end
                end
            end
        end
        if best == nil then
            return false
        end
        actor_ready(inc, a, best, string.format("a person from the street %.0f m from the spot", best_d))
        if a.walk_to == nil and inc.anchor ~= nil and valid(inc.anchor) then
            call("TASK::TASK_GO_TO_ENTITY", "h,h,i32,f32,f32->", best, inc.anchor, 20000, a.near_m or C.INC_NEAR_M, 1.0)
        end
        return true
    end

    local function job_fail(inc: any, j: any, me: string, why: string)
        if j.model ~= nil then
            call("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED", "u64->", j.model)
        end
        log("incident: " .. j.actor.label .. ": spawn failed (" .. why .. ")")
        if not actor_from_street(inc, j.actor, me, j.x, j.y) then
            j.actor.state = "gone"
            log("incident: " .. j.actor.label .. ": nobody on the street either, left out")
        end
    end

    local function queue_actor(inc: any, a: any, x: number, y: number, z: number, male: boolean?)
        local model = pick_model(male)
        a.state = "spawn"
        table.insert(inc.jobs, { actor = a, x = x, y = y, z = z, h = rand() * 6.28, model = model, phase = "load", t = 0, known = {} })
        if model ~= nil then
            call("STREAMING::REQUEST_MODEL", "u64->", model)
        end
    end

    local function step_jobs(inc: any, me: string, dt: number)
        local j = inc.jobs[1]
        if j == nil then
            return
        end
        j.t += dt
        local done = false
        if j.model == nil then
            job_fail(inc, j, me, "no model pool")
            done = true
        elseif j.phase == "load" then
            local ok, loaded = call("STREAMING::HAS_MODEL_LOADED", "u64->b", j.model)
            if ok and loaded == true then
                for _, p in V.nearby_peds(me) do
                    j.known[p] = true
                end
                local okc, taken = pcall(V.create_ped, j.model, j.x, j.y, j.z, j.h)
                if okc and taken == 1 then
                    j.phase, j.t = "find", 0
                elseif not okc or taken ~= 0 then
                    job_fail(inc, j, me, "create answered " .. tostring(if okc then taken else "an error"))
                    done = true
                end
            elseif j.t > C.INC_LOAD_S then
                job_fail(inc, j, me, "model did not load")
                done = true
            end
        elseif j.phase == "find" then
            local want = string.upper(j.model)
            for _, p in V.nearby_peds(me) do
                local px, py = pos(p)
                if not j.known[p] and px ~= nil and ((px :: number) - j.x) ^ 2 + ((py :: number) - j.y) ^ 2 < 12 * 12 then
                    if model_of(p) == want then
                        call("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED", "u64->", j.model)
                        actor_ready(inc, j.actor, p, "made for the call")
                        done = true
                        break
                    end
                end
            end
            if not done and j.t > C.INC_FIND_S then
                job_fail(inc, j, me, "the new person was not found")
                done = true
            end
        end
        if done then
            table.remove(inc.jobs, 1)
        end
    end

    -- a spot `r` m around (x, y) at street level
    local function spot_near(x: number, y: number, z: number, r: number): (number, number, number)
        local a = rand() * 6.2832
        local sx, sy = x + math.cos(a) * r, y + math.sin(a) * r
        local gz = V.ground_z(sx, sy, z)
        if gz == nil or math.abs(gz - z) > 2.5 then
            gz = z - 1.0
        end
        return sx, sy, (gz :: number) + 1.0
    end

    local function new_inc(kind: any, def: any): any
        local truth = roll_truth(def)
        local inc = {
            kind = kind, def = def, truth = truth, mode = def.mode or "foot", actors = {}, jobs = {}, names = {},
            cur = "subject", t = 0, asked = {}, found = {}, phase = "active",
        }
        for _, a in def.actors or {} do
            table.insert(inc.actors, { role = a.role, who = a.role, label = a.label, near_m = a.near_m, state = "wait" })
        end
        log(string.format("incident: %s, truth %s", kind.id, truth.id))
        return inc
    end

    local function actor_by(inc: any, role: string): any
        for _, a in inc.actors do
            if a.role == role then
                return a
            end
        end
        return nil
    end

    -- ---------------------------------------------------------------------
    -- Ending and judging
    -- ---------------------------------------------------------------------
    local function release_actor(a: any, gone: boolean)
        remove_prompt(a.prompt)
        a.prompt = nil
        remove_blip(a.blip)
        a.blip = nil
        local h = a.ped
        if h ~= nil and valid(h) then
            if gone then
                V.keep_driver(h, false)
                V.delete_entity(h)
            elseif not is_dead(h) then
                V.keep_driver(h, false)
                call("ENTITY::SET_ENTITY_AS_NO_LONGER_NEEDED", "buf->", handle_buf(h))
            end
        end
    end

    function V.end_incident(why: string?, gone: boolean?)
        local inc = V.inc
        if inc == nil then
            return
        end
        V.inc = nil
        for _, j in inc.jobs do
            if j.model ~= nil then
                call("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED", "u64->", j.model)
            end
        end
        for _, a in inc.actors do
            if a.role ~= "subject_now" then
                release_actor(a, gone == true)
            end
        end
        remove_prompt(inc.car_prompt)
        remove_blip(inc.car_blip)
        if inc.car ~= nil and valid(inc.car) and not inc.tow_called then
            call("ENTITY::SET_VEHICLE_AS_NO_LONGER_NEEDED", "buf->", handle_buf(inc.car))
        end
        if inc.mode ~= "foot" or M.stop() == nil then
            V.card = nil
        end
        log("incident: ended (" .. tostring(why) .. ")")
        if why ~= nil then
            hint("DISPATCH", why, 5)
        end
    end

    local function detail_count(inc: any): number
        local n = 0
        for _ in inc.asked do
            n += 1
        end
        for _ in inc.found do
            n += 1
        end
        return n
    end

    -- outcome: arrest | cite | release | escaped | gone | left | tow
    local function judge(inc: any, outcome: string)
        local t = inc.truth
        if outcome == "left" then
            V.end_incident(nil)
            return
        end
        local v = t.verdict
        local guilty_here = t.guilty == inc.cur or (t.guilty == nil and (v == "cite" or v == "book" or v == "arrest"))
        local grade, why = "wrong", ""
        if outcome == "escaped" or outcome == "gone" then
            grade, why = "wrong", "The suspect got away."
        elseif t.guilty ~= nil and t.guilty ~= inc.cur and (outcome == "arrest" or outcome == "cite") then
            grade, why = "wrong", "Wrong person."
        elseif v == "arrest" then
            grade = if guilty_here and outcome == "arrest" then "right" elseif guilty_here and outcome == "cite" then "ok" else "wrong"
        elseif v == "cite" then
            grade = if guilty_here and outcome == "cite" then "right" elseif guilty_here and outcome == "arrest" then "ok" else "wrong"
        elseif v == "book" then
            grade = if guilty_here and (outcome == "arrest" or outcome == "cite") then "right" else "wrong"
        elseif v == "tow" then
            grade = if outcome == "tow" then "right" else "wrong"
        else -- release, leave, reunite, ems
            if outcome == "arrest" or outcome == "tow" then
                grade = "wrong"
            elseif outcome == "cite" then
                grade = "ok"
            elseif v == "leave" then
                grade = if inc.ordered then "right" else "ok"
            elseif v == "reunite" then
                grade = if inc.reunited then "right" else "ok"
            elseif v == "ems" then
                grade = if inc.ems_called then "right" else "wrong"
            else
                grade = "right"
            end
        end
        local xpv = if grade == "right" then C.INC_XP_RIGHT elseif grade == "ok" then C.INC_XP_OK else C.INC_XP_WRONG
        xpv += math.min(detail_count(inc) * C.INC_XP_DETAIL, C.INC_XP_DETAIL_MAX)
        if t.injured ~= nil and v ~= "ems" then
            if inc.ems_called then
                xpv += C.INC_XP_EMS
            else
                xpv -= C.INC_XP_EMS
                why ..= " Someone was hurt and no ambulance came."
            end
        end
        log(string.format("incident: %s judged %s (outcome %s, truth %s, verdict %s, %d details), %d XP",
            inc.kind.id, grade, outcome, t.id, v, detail_count(inc), xpv))
        add_xp(xpv, string.lower(inc.kind.title) .. " handled")
        V.change_rep(if grade == "right" then 2 elseif grade == "wrong" then -3 else 0, inc.kind.title)
        local head = if grade == "right" then "Well handled." elseif grade == "ok" then "Acceptable." else "Not the right call."
        hint("CASE NOTE", fmt(inc, head .. " " .. (t.summary or "") .. (if why ~= "" then " " .. why else "")), 12)
        V.end_incident(nil)
    end

    -- the stop of the call ends (clear_stop, before the stop is gone)
    function V.incident_stop_end(s: Stop, release: boolean)
        local inc = V.inc
        if inc == nil or inc.stop ~= s or inc.swapping then
            return
        end
        local outcome = "release"
        local custody = false
        for _, p in M.prisoners() do
            if p.ped == s.driver then
                custody = true
            end
        end
        if custody then
            outcome = "arrest"
        elseif release and (s.stage == "foot_chase" or s.stage == "armed_run" or s.stage == "pursuit") then
            outcome = "escaped"
        elseif release and s.stage == "locate" then
            outcome = "left"
        elseif not release then
            outcome = "gone"
        elseif s.ticketed then
            outcome = "cite"
        end
        judge(inc, outcome)
    end

    -- ---------------------------------------------------------------------
    -- Actions
    -- ---------------------------------------------------------------------
    local function call_ems(inc: any, me: string, a: any?)
        if inc.ems_called then
            hint("DISPATCH", "An ambulance is already on the way.", 4)
            return
        end
        officer(C.INC_LINES.ems)
        V.request_service(me, "ems")
        local sv = V.services[#V.services]
        if sv ~= nil and sv.units.ems ~= nil and sv.units.ems.phase ~= "failed" then
            inc.ems_called = true
            local name = if a ~= nil then a.rec.name elseif M.stop() ~= nil then M.stop().record.name else "The patient"
            sv.heal = function()
                hint("PARAMEDICS", name .. " was treated at the scene.", 5)
            end
        end
    end

    local function start_hunt(inc: any, me: string)
        if inc.phase ~= "witness" then
            return
        end
        inc.phase, inc.hunt_t = "hunt", inc.t
        log("incident: statement taken, the hunt starts")
        if not inc.base_hunt(me, inc.kind, inc.place) then
            V.end_incident("Dispatch cannot locate the suspect car right now.")
            M.reschedule()
            return
        end
        hint("DISPATCH", "Copy. Units are looking for the car. Stand by.", 5)
    end

    -- the other party becomes the person of the stop (and the first one waits aside)
    local function swap(inc: any, a: any, me: string)
        local s = M.stop()
        if s == nil or a.ped == nil or not valid(a.ped) or is_dead(a.ped) then
            return
        end
        if s.cuffed then
            hint("STOP", s.record.name .. " is already cuffed.", 4)
            return
        end
        local old_ped, old_rec, old_who = s.driver, s.record, inc.cur
        inc.swapping = true
        M.clear_stop(true)
        call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", old_ped, true, true)
        V.keep_driver(old_ped, true)
        remove_prompt(a.prompt)
        remove_blip(a.blip)
        local new_ped, new_rec, new_who = a.ped, a.rec, a.who
        a.ped, a.rec, a.who, a.prompt = old_ped, old_rec, old_who, nil
        a.blip = follow_blip(old_ped, C.COLOR_WHITE, nil)
        V.foot_found(me, inc.kind, new_ped)
        local st = M.stop()
        inc.swapping = false
        if st == nil then
            V.end_incident("The call could not go on.")
            return
        end
        st.record = new_rec
        st.foot_flee, st.mind, st.mood, st.mood_done = false, nil, "comply", true
        inc.stop, inc.cur = st, new_who
        V.foot_contact(st, me)
        log("incident: the stop is now with " .. new_rec.name)
        hint("STOP", "You detain " .. new_rec.name .. ". " .. old_rec.name .. " waits aside.", 6)
    end

    local function order(inc: any, s: Stop, kind: string)
        local L = C.INC_LINES
        officer(L[kind .. "_q"])
        local r = s.record
        if inc.truth.refuse and (inc.refused or 0) < 2 then
            inc.refused = (inc.refused or 0) + 1
            say(r.name, if inc.refused == 1 then L[kind .. "_no"] else L.leave_no2)
            if inc.truth.guilty == inc.cur then
                r.crime_arrest = true -- a lawful order refused: grounds for an arrest
            end
            inc.ordered = true
            return
        end
        say(r.name, L[kind .. "_ok"])
        inc.ordered = true
        if kind == "follow" then
            inc.following, inc.follow_t = true, 99
        elseif kind == "leave" then
            M.finish_with_release(s)
        end
    end

    -- ---------------------------------------------------------------------
    -- Menus
    -- ---------------------------------------------------------------------
    local function open_list(rows: { any }, title: string, actions: { () -> () }, back: (() -> ())?)
        local ok, err = GameUI.menu(rows, {
            title = title,
            on_select = function(index: number)
                V.talk_open = false
                local f = actions[index]
                if f ~= nil then
                    f()
                end
            end,
            on_cancel = function()
                V.talk_open = false
                if back ~= nil then
                    V.menu_next = back
                end
            end,
        })
        if ok then
            V.talk_open = true
        else
            log("incident menu: " .. tostring(err))
        end
    end

    local function evidence(inc: any, key: string, at: string)
        inc.found[key] = true
        local text = inc.truth.ev ~= nil and inc.truth.ev[key] or "Nothing out of the ordinary."
        hint("EVIDENCE", fmt(inc, text), 10)
        log("incident: evidence " .. key .. " at " .. at)
    end

    local open_actor_menu: (a: any) -> ()

    open_actor_menu = function(a: any)
        local inc = V.inc
        if inc == nil or V.talk_open or a.ped == nil or not valid(a.ped) then
            return
        end
        local me = M.player_ped()
        local rows, acts = {}, {}
        local again = function()
            V.menu_next = function()
                open_actor_menu(a)
            end
        end
        local function add(text: any, f: () -> ())
            if #rows < 11 then
                table.insert(rows, text)
                table.insert(acts, f)
            end
        end
        for _, q in (inc.def.ask[a.who] or {}) do
            local key, text = q[1], q[2]
            add(text, function()
                officer(text)
                inc.asked[a.who .. key] = true
                a.talked = true
                say(a.rec.name, line(inc, a.who, key))
                if key == "way" then
                    start_hunt(inc, me)
                else
                    again()
                end
            end)
        end
        for _, e in (inc.def.ev or {}) do
            if e[3] == a.who then
                local key = e[1]
                add(e[2], function()
                    evidence(inc, key, a.who)
                    again()
                end)
            end
        end
        add(C.INC_LINES.id_q, function()
            officer(C.INC_LINES.id_q)
            say(a.rec.name, C.INC_LINES.id_ok, 4)
            hint("ID CHECK", V.id_text(a.rec), 10)
            V.show_license(a.rec)
            again()
        end)
        for _, act in (inc.def.acts[a.role] or {}) do
            if act == "separate" and not a.separated then
                add(C.INC_LINES.sep_q, function()
                    officer(C.INC_LINES.sep_q)
                    say(a.rec.name, C.INC_LINES.sep_ok, 4)
                    a.separated = true
                    local ok_l, last = call("PLAYER::GET_PLAYERS_LAST_VEHICLE", "->h")
                    local target = vehicle_of(me) or (if ok_l and last ~= nil and valid(last) then last else me)
                    call("TASK::TASK_GO_TO_ENTITY", "h,h,i32,f32,f32->", a.ped, target, 30000, 3.0, 1.0)
                end)
            elseif act == "detain" and inc.mode == "foot" then
                add("Detain " .. a.rec.name .. " instead", function()
                    swap(inc, a, me)
                end)
            elseif act == "ems" then
                add({ text = "Call an ambulance for " .. first(a.rec.name), enabled = not inc.ems_called }, function()
                    call_ems(inc, me, a)
                end)
            elseif act == "done" and inc.phase == "witness" then
                add(C.INC_LINES.hunt, function()
                    officer(C.INC_LINES.hunt)
                    start_hunt(inc, me)
                end)
            end
        end
        add("Back", function() end)
        open_list(rows, a.label .. ": " .. a.rec.name, acts, nil)
    end

    local function subject_menu(s: Stop)
        local inc = V.inc
        if inc == nil or inc.stop ~= s or V.talk_open then
            return
        end
        local me = M.player_ped()
        local rows, acts = {}, {}
        local back = function()
            V.menu_next = function()
                V.open_foot_menu(s)
            end
        end
        local again = function()
            V.menu_next = function()
                subject_menu(s)
            end
        end
        local function add(text: any, f: () -> ())
            if #rows < 11 then
                table.insert(rows, text)
                table.insert(acts, f)
            end
        end
        for _, q in (inc.def.ask[inc.cur] or {}) do
            local key, text = q[1], q[2]
            add(text, function()
                officer(text)
                inc.asked[inc.cur .. key] = true
                say(s.record.name, line(inc, inc.cur, key))
                again()
            end)
        end
        for _, e in (inc.def.ev or {}) do
            if e[3] == inc.cur then
                local key = e[1]
                add(e[2], function()
                    evidence(inc, key, inc.cur)
                    again()
                end)
            end
        end
        for _, act in (inc.def.acts.subject or {}) do
            if act == "leave" then
                add("Order them to leave", function()
                    order(inc, s, "leave")
                    if M.stop() == s then
                        again()
                    end
                end)
            elseif act == "music" then
                add("Tell them to turn the music down", function()
                    order(inc, s, "music")
                    again()
                end)
            elseif act == "follow" then
                add({ text = "Bring them back to their family", enabled = not inc.following }, function()
                    order(inc, s, "follow")
                end)
            elseif act == "ems" then
                add({ text = "Call an ambulance for them", enabled = not inc.ems_called }, function()
                    call_ems(inc, me, nil)
                end)
            end
        end
        add("Back", back)
        open_list(rows, inc.kind.title, acts, back)
    end

    -- the foot stop menu gets one row for the call (lib/leonida_patrol_foot.luau)
    function V.incident_actions(s: Stop, actions: { any })
        local inc = V.inc
        if inc == nil or inc.stop ~= s then
            return
        end
        table.insert(actions, 2, { "About the call", function()
            V.menu_next = function()
                subject_menu(s)
            end
        end })
    end

    -- ---------------------------------------------------------------------
    -- Abandoned vehicle
    -- ---------------------------------------------------------------------
    local function car_menu()
        local inc = V.inc
        if inc == nil or inc.car == nil or V.talk_open then
            return
        end
        local me = M.player_ped()
        local again = function()
            V.menu_next = car_menu
        end
        local rows = {
            "Run the plate", "Look inside", "Feel the hood",
            { text = "Request a tow truck", enabled = not inc.tow_called },
            "Clear the call",
        }
        local acts = {
            function()
                inc.found.plate = true
                V.run_plate(inc.rec)
                again()
            end,
            function()
                evidence(inc, "inside", "car")
                again()
            end,
            function()
                evidence(inc, "hood", "car")
                again()
            end,
            function()
                V.last_arrest_car = inc.car -- the tow service takes the last arrest's car (lib/leonida_patrol_scene.luau)
                V.request_service(me, "tow")
                local sv = V.services[#V.services]
                inc.tow_called = sv ~= nil and sv.units.tow ~= nil and sv.units.tow.phase ~= "failed"
                again()
            end,
            function()
                judge(inc, if inc.tow_called then "tow" else "release")
                M.reschedule()
                V.radio_clear()
            end,
        }
        open_list(rows, inc.kind.title, acts, nil)
    end

    local function start_abandoned(me: string, kind: any, def: any, place: any?): boolean
        local mine = vehicle_of(me)
        local ok_l, last = call("PLAYER::GET_PLAYERS_LAST_VEHICLE", "->h")
        local best, best_score = nil, math.huge
        for _, v in M.nearby_vehicles(me) do
            if v ~= mine and not (ok_l and v == last) and driver_of(v) == nil and M.speed(v) < 0.5 and not V.is_cycle(v)
                and not V.is_backup_car(v) and not V.is_police_car(v) then
                local d = dist_between(me, v)
                local sc = if place ~= nil then V.place_dist(v, place) else math.abs(d - 30)
                if d >= 6 and d <= 110 and sc < best_score then
                    best, best_score = v, sc
                end
            end
        end
        if best == nil then
            hint("DISPATCH", "No sign of the car. Someone must have moved it. Call closed.", 6)
            M.reschedule()
            return true
        end
        local inc = new_inc(kind, def)
        inc.car = best
        inc.place = place
        call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", best, true, true)
        inc.car_blip = follow_blip(best, C.COLOR_YELLOW, "callout")
        local rec = make_record({ warrant = 0, contraband = 0 })
        rec.plate = if V.plate_of ~= nil then V.plate_of(best) else rec.plate
        rec.stolen = inc.truth.plate == "stolen"
        rec.registration = if inc.truth.plate == "expired" then "Expired" else "Valid"
        inc.owner_male = rand() < 0.55
        rec.owner = pick(if inc.owner_male then C.NAMES_M else C.NAMES_F) .. " " .. pick(C.LAST_NAMES)
        inc.rec = rec
        inc.names.subject = rec.owner
        V.inc = inc
        hint(string.upper(kind.title), "The car is marked in yellow. Walk up to it and check it.", 8)
        if inc.truth.arrive ~= nil then
            hint("DISPATCH", inc.truth.arrive, 7)
        end
        return true
    end

    -- ---------------------------------------------------------------------
    -- Start of the calls (wraps)
    -- ---------------------------------------------------------------------
    local function apply_subject(inc: any, s: Stop)
        local t, r = inc.truth, s.record
        name_for(s.driver, r)
        inc.names.subject = r.name
        r.crime, r.carry, r.crime_arrest = nil, nil, nil
        if t.guilty == "subject" then
            r.crime = inc.kind.crime
            r.nervous, r.honest = true, false
        else
            r.nervous, r.honest = false, true
        end
        for k, v in t.srec or {} do
            r[k] = v
        end
        r.dui = false
        local act = t.act or "comply"
        s.mind = nil
        s.foot_flee = act == "flee"
        s.mood = if act == "stall" then "stall" else "comply"
        s.mood_done = false
        if act == "fight" or act == "gun" or act == "knife" then
            inc.attack = { t = 0, weapon = if act == "gun" then "pistol" elseif act == "knife" then "knife" else nil }
        end
    end

    local base_found = V.foot_found
    V.foot_found = function(me: string, kind: any, ped: string)
        base_found(me, kind, ped)
        local def = if kind.incident ~= nil then D[kind.incident] else nil
        if def == nil or (def.mode or "foot") ~= "foot" or (V.inc ~= nil and V.inc.swapping) then
            return
        end
        local s = M.stop()
        if s == nil or s.driver ~= ped then
            return
        end
        V.end_incident(nil) -- a left-over incident (should not happen)
        local inc = new_inc(kind, def)
        inc.stop, inc.anchor = s, ped
        V.inc = inc
        apply_subject(inc, s)
        local x, y, z = pos(ped)
        if x ~= nil then
            for _, a in inc.actors do
                local sx, sy, sz = spot_near(x :: number, y :: number, z :: number, a.near_m or C.INC_NEAR_M)
                queue_actor(inc, a, sx, sy, sz)
            end
        end
        inc.opening = def.opening
        if inc.truth.arrive ~= nil then
            hint("DISPATCH", inc.truth.arrive, 7)
        end
    end

    local base_hunt = V.hunt
    V.hunt = function(me: string, kind: any, place: any?): boolean
        local def = if kind.incident ~= nil then D[kind.incident] else nil
        if def == nil or def.mode ~= "witness_car" or V.inc ~= nil then
            return base_hunt(me, kind, place)
        end
        local x, y, z
        if place ~= nil then
            x, y, z = V.street_spot(me, place)
        end
        if x == nil then
            local px, py, pz = pos(me)
            local ok, fx, fy = call("ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3", vehicle_of(me) or me)
            if px == nil or not ok or type(fx) ~= "number" or type(fy) ~= "number" then
                return base_hunt(me, kind, place)
            end
            x, y, z = (px :: number) + (fx :: number) * 18, (py :: number) + (fy :: number) * 18, pz
        end
        local inc = new_inc(kind, def)
        inc.place, inc.phase, inc.base_hunt = place, "witness", base_hunt
        inc.x, inc.y = x :: number, y :: number
        V.inc = inc
        local sx, sy, sz = spot_near(x :: number, y :: number, z :: number, 2)
        local a = inc.actors[1]
        if a ~= nil then
            queue_actor(inc, a, sx, sy, sz)
        end
        hint(string.upper(kind.title), "The victim is waiting for you. Talk to them first.", 7)
        return true
    end

    local base_suspect_found = V.suspect_found
    V.suspect_found = function(me: string, kind: any, veh: string, drv: string)
        base_suspect_found(me, kind, veh, drv)
        local inc = V.inc
        local s = M.stop()
        if inc == nil or inc.kind ~= kind or inc.mode ~= "witness_car" or s == nil then
            return
        end
        inc.stop = s
        local t = inc.truth
        for k, v in t.srec or {} do
            s.record[k] = v
        end
        s.mood = t.mood or s.mood
        inc.names.subject = s.record.name
        log("incident: suspect car found, mood " .. tostring(s.mood))
    end

    local base_scene = V.begin_scene
    V.begin_scene = function(me: string, kind: any, place: any?): boolean
        local def = if kind.incident ~= nil then D[kind.incident] else nil
        if def ~= nil and def.mode == "abandoned" then
            if V.inc ~= nil then
                return false
            end
            return start_abandoned(me, kind, def, place)
        end
        return base_scene(me, kind, place)
    end

    local base_clear_scene = V.clear_scene
    V.clear_scene = function(gone: boolean, why: string?)
        base_clear_scene(gone, why)
        if V.inc ~= nil and (gone or why == nil) then
            V.end_incident(nil, gone) -- off duty, unload
        end
    end

    -- ---------------------------------------------------------------------
    -- Every tick on duty
    -- ---------------------------------------------------------------------
    local function tick_attack(inc: any, s: Stop, me: string, dt: number)
        local at = inc.attack
        if at.done then
            return
        end
        if s.stage == "stopped" and not at.started then
            at.t += dt
            if not at.signed and at.t >= C.INC_SIGN_S then
                at.signed = true
                hint(string.upper(s.record.name), pick(C.INC_SIGNS), 3)
            elseif at.signed and at.t >= C.INC_SIGN_S + C.INC_SIGN_GAP_S then
                if at.weapon ~= nil and V.native_give ~= nil and not at.gave then
                    at.gave, at.gave_t = true, at.t
                    V.native_give(s.driver, at.weapon, { on_done = function() at.ready = true end })
                    log("incident: " .. s.record.name .. " is getting a " .. at.weapon)
                    return
                end
                if at.gave and not at.ready and at.t - at.gave_t < C.INC_GUN_WAIT_S then
                    return
                end
                if V.talk_open then
                    GameUI.close_menu()
                    V.talk_open = false
                end
                at.started = true
                if not combat(s.driver, me) then
                    at.done = true -- no combat task in this build: they stay
                    return
                end
                s.stage, s.timer, s.ai_timer = "armed_fight", 0, 0
                s.armed = { hp0 = math.max(health(s.driver), 1), gave = at.gave == true, unarmed = false }
                s.record.crime_arrest, s.record.evaded = true, true
                log("incident: " .. s.record.name .. " attacks the officer")
                hint("ARMED SUSPECT", s.record.name .. " attacks you!", 6)
            end
            return
        end
        if s.stage == "armed_fight" and at.started then
            s.timer += dt
            s.ai_timer += dt
            if s.ai_timer >= 4 then
                s.ai_timer = 0
                combat(s.driver, me)
            end
            local hp = health(s.driver)
            if (hp <= s.armed.hp0 * C.INC_GIVE_UP and hp > 0 and not s.armed.gave) or s.timer > C.INC_ATTACK_MAX_S then
                at.done = true
                clear_tasks(s.driver)
                s.stage, s.timer, s.armed, s.armed_done = "stopped", 99, nil, true
                log("incident: the attacker gives up")
                hint("STOP", s.record.name .. " gives up. Cuff them.", 6)
            end
        end
    end

    local function tick_opening(inc: any, s: Stop, me: string, dt: number)
        local o = actor_by(inc, "other")
        if o == nil or o.state ~= "ready" or o.ped == nil or not valid(o.ped) then
            return
        end
        if dist_between(me, s.driver) <= C.INC_BREAK_UP_M then
            inc.opening = nil
            clear_tasks(s.driver)
            clear_tasks(o.ped)
            officer(C.INC_LINES.broke_up)
            hint(string.upper(inc.kind.title), "They break it up when they see you. Talk to both, and to the witness.", 7)
            log("incident: the fight stops, officer close")
            return
        end
        inc.fight_t = (inc.fight_t or C.INC_FIGHT_RENEW_S) + dt
        if inc.fight_t >= C.INC_FIGHT_RENEW_S then
            inc.fight_t = 0
            combat(s.driver, o.ped)
            combat(o.ped, s.driver)
        end
    end

    local function tick_follow(inc: any, s: Stop, me: string, dt: number)
        inc.follow_t += dt
        if inc.follow_t >= C.INC_FOLLOW_S then
            inc.follow_t = 0
            local d = dist_between(me, s.driver)
            call("TASK::TASK_GO_TO_ENTITY", "h,h,i32,f32,f32->", s.driver, me, -1, 2.0, if d > 8 then 2.0 else 1.0)
        end
        local c = actor_by(inc, "caller")
        if c ~= nil and c.ped ~= nil and valid(c.ped) and dist_between(s.driver, c.ped) <= C.INC_REUNITE_M then
            inc.following, inc.reunited = false, true
            clear_tasks(s.driver)
            say(c.rec.name, C.INC_LINES.reunite, 6)
            log("incident: reunited")
            M.finish_with_release(s)
        end
    end

    local function tick_prompts(inc: any, me: string)
        local on_foot = vehicle_of(me) == nil
        local near, near_d = nil, C.INC_TALK_M
        for _, a in inc.actors do
            if a.state == "ready" and a.ped ~= nil and valid(a.ped) and not is_dead(a.ped) then
                local d = dist_between(me, a.ped)
                if on_foot and d <= near_d then
                    near, near_d = a, d
                end
                if V.talk_open or not on_foot or d > C.INC_PROMPT_M then
                    remove_prompt(a.prompt)
                    a.prompt = nil
                elseif type(a.prompt) ~= "table" or not a.prompt:exists() then
                    remove_prompt(a.prompt)
                    local who = a
                    a.prompt = GameUI.prompt_on(a.ped, "TALK", { x = 0, y = 0, z = 1 }, function()
                        open_actor_menu(who)
                    end)
                end
            end
        end
        inc.near = near
        if inc.car ~= nil and valid(inc.car) then
            local d = dist_between(me, inc.car)
            inc.car_near = on_foot and d <= 4.5
            if V.talk_open or not inc.car_near then
                remove_prompt(inc.car_prompt)
                inc.car_prompt = nil
            elseif type(inc.car_prompt) ~= "table" or not inc.car_prompt:exists() then
                remove_prompt(inc.car_prompt)
                inc.car_prompt = GameUI.prompt_on(inc.car, "CHECK", { x = 0, y = 0, z = 1 }, car_menu)
            end
        end
    end

    function V.update_incident(me: string, dt: number)
        local inc = V.inc
        if inc == nil then
            return
        end
        inc.t += dt
        step_jobs(inc, me, dt)
        inc.prompt_t = (inc.prompt_t or 0) + dt
        if inc.prompt_t >= 0.25 then
            inc.prompt_t = 0
            tick_prompts(inc, me)
        end
        local s = M.stop()
        if inc.mode == "foot" then
            if s == nil or s ~= inc.stop then
                V.end_incident(nil)
                return
            end
            if inc.opening == "fight" and s.stage == "locate" then
                tick_opening(inc, s, me, dt)
            end
            if inc.attack ~= nil and valid(s.driver) and not is_dead(s.driver) then
                tick_attack(inc, s, me, dt)
            end
            if inc.following and s.stage == "stopped" then
                tick_follow(inc, s, me, dt)
            end
            return
        end
        if inc.mode == "witness_car" and inc.phase == "hunt" then
            if inc.stop ~= nil and s ~= inc.stop then
                V.end_incident(nil) -- judged in V.incident_stop_end
                return
            elseif inc.stop == nil and V.sp == nil and inc.t - inc.hunt_t > 30 then
                V.end_incident("Dispatch lost the car. Call closed.") -- the hunt found nothing
                M.reschedule()
                return
            end
        end
        if inc.mode == "witness_car" and inc.phase == "witness" then
            local a = inc.actors[1]
            if a == nil or a.state == "gone" then
                hint("DISPATCH", "The victim could not wait. Dispatch is locating the car.", 6)
                start_hunt(inc, me)
                return
            end
        end
        if inc.mode == "abandoned" then
            if inc.car == nil or not valid(inc.car) then
                if inc.tow_called then
                    judge(inc, "tow")
                else
                    V.end_incident("The car is gone. Call closed.")
                end
                M.reschedule()
                return
            end
            local o = actor_by(inc, "owner")
            if inc.truth.owner and o ~= nil and o.state == "wait" and dist_between(me, inc.car) < 30 then
                inc.owner_t = (inc.owner_t or 0) + dt
                if inc.owner_t >= C.INC_OWNER_S then
                    local cx, cy, cz = pos(inc.car)
                    if cx ~= nil then
                        o.walk_to = inc.car
                        local sx, sy, sz = spot_near(cx :: number, cy :: number, cz :: number, C.INC_OWNER_FROM_M)
                        queue_actor(inc, o, sx, sy, sz, inc.owner_male)
                        log("incident: the owner turns up")
                    end
                end
            end
        end
        -- no stop yet (witness, abandoned car): the officer may drive off
        if s == nil then
            local ax, ay = inc.x, inc.y
            if inc.car ~= nil then
                ax, ay = pos(inc.car)
            end
            local mx, my = pos(me)
            if ax ~= nil and mx ~= nil and ((ax :: number) - (mx :: number)) ^ 2 + ((ay :: number) - (my :: number)) ^ 2 > C.INC_ABANDON_M ^ 2
                and inc.t > 30 then
                V.end_incident("You left the call. Another unit took over.")
                V.change_rep(-2, "left a call")
                M.reschedule()
            elseif inc.t > C.INC_MAX_S then
                V.end_incident("The call was handed to another unit.")
                M.reschedule()
            end
        end
    end

    -- the stop key: a person of the call (or the abandoned car) next to the officer. true = handled
    function V.incident_key(me: string): boolean
        local inc = V.inc
        if inc == nil or V.talk_open then
            return false
        end
        local a = inc.near
        if a ~= nil and a.ped ~= nil and valid(a.ped) then
            local s = M.stop()
            if s == nil or s.stage ~= "stopped" or not valid(s.driver) or dist_between(me, a.ped) < dist_between(me, s.driver) then
                open_actor_menu(a)
                return true
            end
        end
        if inc.car_near and M.stop() == nil then
            car_menu()
            return true
        end
        return false
    end

    -- the HUD block: the call's own status while there is no stop, a hint about the people while there is one
    function V.incident_hud(h: any, me: string)
        local inc = V.inc
        if inc == nil then
            return
        end
        local s = M.stop()
        if s == nil then
            h.head = string.upper(inc.kind.title)
            if inc.mode == "abandoned" then
                h.sub = "Tag " .. tostring(inc.rec.plate)
                h.dist = if inc.car ~= nil and valid(inc.car) then V.fmt_dist(dist_between(me, inc.car)) else nil
                h.status = if inc.car_near then "Check the car" else "Walk up to the car marked in yellow"
                h.prompt = if inc.car_near then { key = "stop", label = "Check the car" } else { key = "finish", label = "Leave the call" }
            else
                local a = inc.actors[1]
                h.sub = if a ~= nil and a.rec ~= nil then a.rec.name else nil
                h.status = if inc.phase == "hunt" then "Dispatch is locating the car" else "Talk to the victim"
                h.prompt = if inc.near ~= nil then { key = "stop", label = "Talk" } else { key = "finish", label = "Leave the call" }
            end
            h.prompt2 = { key = "finish", label = "Leave the call" }
            return
        end
        if inc.near ~= nil and s.foot and s.stage == "stopped" then
            h.status = "Talk to " .. inc.near.rec.name .. " (" .. string.lower(inc.near.label) .. ")"
        elseif inc.following then
            h.status = "Walk them back to their family"
        elseif s.foot and s.stage == "stopped" and #inc.actors > 0 then
            local left = 0
            for _, a in inc.actors do
                if a.state == "ready" and not a.talked then
                    left += 1
                end
            end
            if left > 0 then
                h.status = string.format("Talk to the person, and to %d more at the scene", left)
            end
        end
    end
end
