-- Leonida Patrol: impounding vehicles (switch "x_impound" in Settings, on by default).
--   Traffic stop: once the driver is out of the car, "Impound the vehicle" takes the row of "Order out of the vehicle".
--   It is lawful with a reason the officer has checked: no valid license, no insurance, a stolen car, the driver
--   arrested, evidence found in a lawful search, or an unsafe car from the inspection. The tow truck of the
--   "Request backup" menu comes and takes the car away. A lawful impound pays XP (and duty pay with it); without a
--   reason the first try only warns, a second try impounds anyway and costs XP like an unlawful search.
--   Parked car: "Request backup" > "Tow truck" next to an empty car with no stop running. Dispatch runs the plate
--   first; a stolen or uninsured car is impounded, a clean one only when the tow is requested a second time (unlawful).
-- Pure game logic: no new natives. The tow itself is V.request_service (lib/leonida_patrol_scene.luau).

type Stop = any

return function(M: any)
    local C: any, V: any = M.C, M.V
    local log, hint, rand, add_xp, call = M.log, M.hint, M.rand, M.add_xp, M.call
    local driver_of, dist_between, nearby_vehicles = M.driver_of, M.dist_between, M.nearby_vehicles
    local vehicle_of, valid, GameUI = M.vehicle_of, M.valid, M.GameUI

    V.x_impound = vise.storage.get("x_impound") ~= false

    C.IMPOUND_XP = 40
    C.IMPOUND_BAD_XP = -30 -- as an unlawful search (lib/leonida_patrol_extras.luau)
    C.IMPOUND_NEAR_M = 6 -- a parked car this close to the officer can be impounded
    C.PARKED_STOLEN, C.PARKED_UNINSURED, C.PARKED_ABANDONED = 0.15, 0.2, 0.1 -- what the plate of a parked car comes back with

    -- Too big for the tow truck (in game 2026-12-19 a semi truck was "impounded"). MISC::GET_MODEL_DIMENSIONS
    -- (0x2FAB58182347222A, model, out min, out max) read as research/florinida-fr does: packed XYZ floats or one per
    -- 8-byte cell, whichever looks like a real box; the same limits as its tow truck (6.5 m long, 3 m wide, 3.2 m high).
    -- Unreadable sizes count as towable.
    C.TOW_MAX = { 3.0, 6.5, 3.2 }
    local lo_buf, hi_buf = buffer.create(32), buffer.create(32)
    -- the model's box: { lo = {x, y, z}, hi = {x, y, z} } around the vehicle's origin, or nil (also used by the tow hook)
    function V.model_box(car: string): any?
        local ok_m, model = call("ENTITY::GET_ENTITY_MODEL", "h->u64", car)
        if not ok_m or model == nil then
            return nil
        end
        buffer.fill(lo_buf, 0, 0)
        buffer.fill(hi_buf, 0, 0)
        if not pcall(vise.native.call, "MISC::GET_MODEL_DIMENSIONS", "u64,buf,buf->", model, lo_buf, hi_buf) then
            return nil
        end
        for _, stride in { 1, 2 } do
            local box, sane = { lo = {}, hi = {} }, true
            for i = 0, 2 do
                local lo, hi = buffer.readf32(lo_buf, i * stride * 4), buffer.readf32(hi_buf, i * stride * 4)
                sane = sane and lo < 0 and hi > 0 and hi - lo > 0.2 and hi - lo < 30
                box.lo[i + 1], box.hi[i + 1] = lo, hi
            end
            if sane then
                return box
            end
        end
        return nil
    end

    function V.too_big(car: string): boolean
        local box = V.model_box(car)
        if box == nil then
            log("impound: size not readable, counted as towable")
            return false
        end
        local w, l, h = box.hi[1] - box.lo[1], box.hi[2] - box.lo[2], box.hi[3] - box.lo[3]
        local big = w > C.TOW_MAX[1] or l > C.TOW_MAX[2] or h > C.TOW_MAX[3]
        log(string.format("impound: size %.1f x %.1f x %.1f m%s", w, l, h, if big then ", too big" else ""))
        return big
    end

    -- the reason the car of a traffic stop may be impounded, or nil (only what the officer has checked counts)
    function V.impound_reason(s: Stop): string?
        local r = s.record
        if s.cuffed then
            return "driver arrested"
        elseif r.plate_run and r.stolen then
            return "stolen vehicle"
        elseif r.checked and (r.license == "None" or r.license == "Suspended") then
            return "no valid license"
        elseif r.plate_run and r.insurance ~= "Valid" then
            return "no insurance"
        elseif r.searched and not r.search_illegal and r.contraband ~= nil and r.contraband.arrest then
            return "evidence found in the car"
        elseif r.inspected and r.defects ~= nil then
            for _, d in r.defects do
                if d.unsafe then
                    return "unsafe vehicle (" .. d.text .. ")"
                end
            end
        end
        return nil
    end

    -- one tow truck at a time (lib/leonida_patrol_scene.luau): checked before any XP is paid
    local function tow_busy(): boolean
        if V.scene ~= nil or V.service_active("tow") then
            hint("IMPOUND", "No tow truck sent: one is already on its way. Wait until it has left.", 8)
            return true
        end
        return false
    end

    local function bad_impound(what: string)
        add_xp(C.IMPOUND_BAD_XP, "unlawful impound of " .. what)
        if V.shift ~= nil then
            V.shift.mistakes += 1
        end
        if V.change_rep ~= nil and C.REP ~= nil then
            V.change_rep(C.REP.search_bad, "unlawful impound")
        end
    end

    -- "Impound the vehicle" in the traffic stop menu
    function V.impound(s: Stop)
        local r = s.record
        if s.impounded then
            hint("IMPOUND", "The tow truck is already called for this car.", 4)
            return
        end
        if not s.driver_out then
            hint("IMPOUND", "No tow truck sent: " .. r.name .. " is still in the car. Order them out, or arrest them, then impound.", 8)
            return
        end
        local me = V.tick_me
        if me == nil or tow_busy() then
            return
        end
        if V.too_big(s.vehicle) then
            hint("IMPOUND", "No tow truck sent: this vehicle is too big for a tow truck (it needs heavy recovery).", 8)
            return
        end
        local why = V.impound_reason(s)
        if why == nil and not s.impound_warned then
            s.impound_warned = true
            hint("IMPOUND", "No tow truck sent yet: no reason to impound (no valid license, no insurance, stolen, an arrest, "
                .. "evidence from a lawful search or an unsafe car). Choose it again to impound anyway (unlawful).", 10)
            return
        end
        s.impounded = true
        r.impounded = why or "no reason"
        log("impound: " .. r.name .. "'s car, " .. r.impounded)
        -- paid (or charged) once the car is really towed; no truck: the row can be used again
        V.request_service(me, "tow", s.vehicle, function(towed: boolean)
            if not towed then
                s.impounded, r.impounded = nil, nil
            elseif why ~= nil then
                add_xp(C.IMPOUND_XP, "lawful impound of " .. r.name .. "'s car: " .. why)
            else
                bad_impound(r.name .. "'s car")
            end
        end)
    end

    -- ---------------------------------------------------------------------
    -- Parked or abandoned cars: "Tow truck" in the backup menu, next to the car
    -- ---------------------------------------------------------------------
    local parked: { [string]: any } = {} -- car -> { why = reason or false, warned = bool }

    local function parked_car(me: string): string?
        local ok_l, last = call("PLAYER::GET_PLAYERS_LAST_VEHICLE", "->h")
        for _, car in nearby_vehicles(me) do
            if car ~= V.my_car and not (ok_l and car == last) and driver_of(car) == nil
                and dist_between(me, car) < C.IMPOUND_NEAR_M and not V.too_big(car) then
                local ok_m, model = call("ENTITY::GET_ENTITY_MODEL", "h->u64", car)
                if not (ok_m and V.police_models ~= nil and V.police_models[model]) then
                    return car
                end
            end
        end
        return nil
    end

    -- an empty car that is not part of a stop: dispatch runs the plate first
    local function impound_car(me: string, car: string)
        if tow_busy() then
            return
        end
        if V.too_big(car) then
            hint("IMPOUND", "No tow truck sent: this vehicle is too big for a tow truck (it needs heavy recovery).", 8)
            return
        end
        local p = parked[car]
        if p == nil then
            local roll = rand()
            p = { why = if V.last_arrest_car == car then "driver arrested"
                elseif roll < C.PARKED_STOLEN then "reported stolen"
                elseif roll < C.PARKED_STOLEN + C.PARKED_UNINSURED then "no registration or insurance"
                elseif roll < C.PARKED_STOLEN + C.PARKED_UNINSURED + C.PARKED_ABANDONED then "abandoned, owner unknown" else false }
            parked[car] = p
            log("impound: parked car, plate " .. tostring(p.why))
        end
        if p.why == false and not p.warned then
            p.warned = true
            hint("IMPOUND", "No tow truck sent yet. Plate check: registered and insured, not stolen. No reason to impound it. "
                .. "Impound again to do it anyway (unlawful).", 10)
            return
        end
        if p.why and not p.told then
            p.told = true
            hint("DISPATCH", "Plate check: " .. p.why .. ". A tow truck is sent.", 6)
        end
        parked[car] = nil
        V.request_service(me, "tow", car, function(towed: boolean)
            if not towed then
                return
            elseif p.why then
                add_xp(C.IMPOUND_XP, "lawful impound of a parked car: " .. p.why)
            else
                bad_impound("a parked car")
            end
        end)
    end

    -- "Request backup > Tow truck": true when the request was handled here (a parked car next to the officer)
    function V.impound_parked(me: string): boolean
        if not V.x_impound then
            return false
        end
        local car = parked_car(me)
        if car == nil then
            return false
        end
        impound_car(me, car)
        return true
    end

    -- ---------------------------------------------------------------------
    -- IMPOUND prompt: the game's own prompt over the nearest car next to an officer on foot (on duty). Pressing it
    -- impounds that car with the same rules: the car of a stop through V.impound, any other empty car as above,
    -- a car with someone in it is refused.
    -- ---------------------------------------------------------------------
    C.IMPOUND_PROMPT_M = 3.5
    local prompt: any, prompt_car: string? = nil, nil
    local scan_t, want: string? = 0, nil

    local function drop_prompt()
        if prompt ~= nil then
            pcall(function()
                prompt:remove()
            end)
        end
        prompt, prompt_car = nil, nil
    end

    local function nearest_car(me: string): string?
        local ok_l, last = call("PLAYER::GET_PLAYERS_LAST_VEHICLE", "->h")
        local best, best_d = nil, C.IMPOUND_PROMPT_M
        for _, car in nearby_vehicles(me) do
            if car ~= V.my_car and not (ok_l and car == last) then
                local d = dist_between(me, car)
                if d < best_d then
                    local ok_m, model = call("ENTITY::GET_ENTITY_MODEL", "h->u64", car)
                    if not (ok_m and V.police_models ~= nil and V.police_models[model]) then
                        best, best_d = car, d
                    end
                end
            end
        end
        return best
    end

    function V.update_impound(me: string, dt: number)
        if want ~= nil then
            local car = want
            want = nil
            if valid(car) then
                local st = M.stop()
                if st ~= nil and not st.foot and st.vehicle == car then
                    V.impound(st)
                elseif driver_of(car) ~= nil then
                    hint("IMPOUND", "No tow truck sent: someone is in that car. Pull it over and get the driver out first.", 8)
                else
                    impound_car(me, car)
                end
            end
        end
        scan_t -= dt
        if scan_t > 0 then
            return
        end
        scan_t = 0.5
        local car: string? = nil
        local st = M.stop()
        local at_driver = st ~= nil and valid(st.driver) and dist_between(me, st.driver) < 2.5 -- TALK goes first there
        if V.x_impound and vehicle_of(me) == nil and not V.talk_open and not at_driver and not GameUI.is_menu_open() then
            car = nearest_car(me)
        end
        if car == prompt_car and (car == nil or (prompt ~= nil and prompt:exists())) then
            return
        end
        drop_prompt()
        if car == nil then
            return
        end
        local target: string = car
        local pr, err = GameUI.prompt_on(target, "IMPOUND", { x = 0, y = 0, z = 1.2 }, function()
            want = target
        end)
        if pr == nil then
            log("impound prompt: " .. tostring(err))
        end
        prompt, prompt_car = pr, target
    end

    -- forget cars of the last shift
    local base_note = V.note
    V.note = function(event: string, a: any, b: any)
        base_note(event, a, b)
        if event == "duty" then
            table.clear(parked)
            drop_prompt()
        end
    end
end
