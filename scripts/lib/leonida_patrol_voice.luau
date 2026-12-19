-- Leonida Patrol: dispatch and officer radio voice clips.
-- Part of leonida_patrol.luau (moved out to stay under the script size
-- limit). The main script calls the returned function once, at the place
-- the code used to stand, with the helpers it needs.

type Record = any

return function(M: any)
    local C: any, V: any = M.C, M.V
    local vise = M.vise or vise -- tools/test_voice.luau passes a mock
    local log = M.log
    local player_ped = M.player_ped
    local pos = M.pos

    -- ---------------------------------------------------------------------------
    -- Dispatch voice: radio clips (Piper voice en_US-lessac-high + ffmpeg radio
    -- effect, made by tools/make_dispatch_voice.py) in leonida_patrol/voice/.
    -- vise.audio.play plays one sound at a time (a new call cuts the old one), so
    -- the clips of a message are queued and started one after another by length.
    -- ---------------------------------------------------------------------------
    C.VOICE_DIR = "leonida_patrol/voice/"
    C.VOICE_GAP_S = 0.06
    -- The officer's own lines ("j_" ids) come from VOICE_DIR/<jason|lucia>/ when that clip is listed here
    -- with its measured length; every other clip stays the one in VOICE_DIR. Never list a guessed length.
    C.VOICE_LEN_CHAR = {
        jason = {
            j_on_duty = { 3.61, 3.71 }, j_off_duty = { 4.11, 4.11 }, j_enroute = { 4.31, 4.31 }, j_stop = { 4.01, 3.91 }, j_tag = 1.15,
            j_end = { 0.96, 0.98 }, j_pursuit = { 5.01, 5.01 }, j_custody = { 4.41, 4.31 }, j_cmd_hands = { 3.41, 2.79 }, j_cmd_out = { 4.81, 4.61 },
            j_cmd_still = { 2.84, 2.83 }, j_clear = { 4.01, 4.01 }, j_place_none = 1.02, j_id_1 = 5.11, j_id_2 = 5.31,
            j_id_3 = 5.01, j_id_4 = 5.61, j_a = 0.66, j_b = 0.87, j_c = 0.67,
            j_d = 0.70, j_e = 0.56, j_f = 0.87, j_g = 0.67, j_h = 0.69,
            j_j = 0.84, j_k = 0.65, j_l = 0.66, j_m = 0.64, j_n = 0.83,
            j_p = 0.58, j_r = 0.76, j_s = 0.79, j_t = 0.72, j_u = 0.89,
            j_v = 0.76, j_w = 0.73, j_x = 0.78, j_y = 0.71, j_z = 0.74,
            j_0 = 0.75, j_1 = 0.61, j_2 = 0.50, j_3 = 0.62, j_4 = 0.65,
            j_5 = 0.67, j_6 = 0.73, j_7 = 0.67, j_8 = 0.55, j_9 = 0.71,
            j_place_ambrosia = 1.27, j_place_balsero = 1.26, j_place_big_pine = 1.27, j_place_buckskin = 1.65, j_place_capri = 1.15,
            j_place_civic = 1.83, j_place_dalton = 1.61, j_place_downtown = 1.30, j_place_draper = 1.60, j_place_gloriana = 1.63,
            j_place_grayson = 1.15, j_place_hamlet = 1.09, j_place_key_lento = 1.35, j_place_la_perle = 1.34, j_place_millport = 1.19,
            j_place_mountainside = 1.36, j_place_ocean_beach = 1.39, j_place_port_gellhorn = 1.51, j_place_ranchers = 1.14, j_place_salton = 1.15,
            j_place_vice_beach = 1.40, j_place_airport = 1.83, j_place_waning_sands = 1.63, j_place_vice_city = 1.33, j_place_vice_dale = 1.44,
            j_place_leonard = 1.46,
        },
        lucia = {
            j_on_duty = { 3.71, 3.71 }, j_off_duty = { 4.21, 4.21 }, j_enroute = { 4.11, 4.31 }, j_stop = { 3.91, 3.81 }, j_tag = 1.22,
            j_end = { 1.01, 1.03 }, j_pursuit = { 4.91, 4.81 }, j_custody = { 4.51, 4.51 }, j_cmd_hands = { 3.41, 2.85 }, j_cmd_out = { 4.71, 4.91 },
            j_cmd_still = { 2.85, 2.90 }, j_clear = { 3.91, 3.91 }, j_place_none = 1.19, j_id_1 = 5.01, j_id_2 = 5.31,
            j_id_3 = 4.91, j_id_4 = 5.51, j_a = 0.70, j_b = 0.92, j_c = 0.75,
            j_d = 0.76, j_e = 0.69, j_f = 0.93, j_g = 0.76, j_h = 0.78,
            j_j = 0.89, j_k = 0.75, j_l = 0.66, j_m = 0.67, j_n = 0.85,
            j_p = 0.57, j_r = 0.84, j_s = 0.86, j_t = 0.76, j_u = 0.93,
            j_v = 0.78, j_w = 0.79, j_x = 0.82, j_y = 0.78, j_z = 0.78,
            j_0 = 0.77, j_1 = 0.63, j_2 = 0.62, j_3 = 0.66, j_4 = 0.68,
            j_5 = 0.74, j_6 = 0.77, j_7 = 0.74, j_8 = 0.62, j_9 = 0.73,
            j_place_ambrosia = 1.47, j_place_balsero = 1.39, j_place_big_pine = 1.32, j_place_buckskin = 1.80, j_place_capri = 1.23,
            j_place_civic = 1.86, j_place_dalton = 1.72, j_place_downtown = 1.38, j_place_draper = 1.71, j_place_gloriana = 1.71,
            j_place_grayson = 1.25, j_place_hamlet = 1.20, j_place_key_lento = 1.48, j_place_la_perle = 1.44, j_place_millport = 1.30,
            j_place_mountainside = 1.44, j_place_ocean_beach = 1.45, j_place_port_gellhorn = 1.69, j_place_ranchers = 1.29, j_place_salton = 1.29,
            j_place_vice_beach = 1.48, j_place_airport = 1.89, j_place_waning_sands = 1.64, j_place_vice_city = 1.45, j_place_vice_dale = 1.54,
            j_place_leonard = 1.55,
        },
    }
    -- character hashes of PLAYER::_GET_PLAYER_CHARACTER_HASH (VISE example protagonist_switcher)
    C.VOICE_CHARS = { [0x072B3FF4] = "jason", [0xD058819F] = "lucia" }
    C.VOICE_PLACE_M = 2500 -- farther than this from every place: "near your position"
    C.VOICE_LEN = {
        intro_1 = { 1.46, 1.73 },
        intro_2 = { 1.62, 1.65 },
        kind_traffic = 1.94,
        kind_stolen = 2.27,
        kind_dui = 2.20,
        kind_fugitive = 2.25,
        kind_pursuit = 3.51,
        kind_accident = 3.41,
        j_cmd_hands = 1.71, j_cmd_out = 3.39, j_cmd_still = 1.80,
        place_none = 1.09,
        ask_1 = 2.02,
        ask_2 = 2.19,
        accept_1 = 5.71,
        accept_2 = 4.21,
        gone_1 = 5.21,
        gone_2 = 3.91,
        copy_1 = { 1.64, 1.84 },
        copy_2 = { 1.61, 1.18 },
        on_duty = { 2.73, 2.65 },
        off_duty = { 4.21, 3.61 },
        plate_clear = { 2.69, 2.57 },
        plate_issue = { 3.51, 3.21 },
        plate_stolen = { 5.01, 4.91 },
        pursuit = { 6.31, 5.71 },
        custody = { 3.11, 2.78 },
        j_on_duty = 2.45,
        j_off_duty = 3.76,
        j_enroute = 3.26,
        j_stop = 2.78,
        j_tag = 0.21,
        j_end = 0.62,
        j_pursuit = 4.16,
        j_custody = 4.55,
        j_clear = 3.09,
        j_place_none = 0.89,
        j_a = 0.26,
        j_b = 0.44,
        j_c = 0.47,
        j_d = 0.57,
        j_e = 0.40,
        j_f = 0.65,
        j_g = 0.50,
        j_h = 0.44,
        j_j = 0.45,
        j_k = 0.43,
        j_l = 0.26,
        j_m = 0.39,
        j_n = 0.57,
        j_p = 0.30,
        j_r = 0.52,
        j_s = 0.37,
        j_t = 0.48,
        j_u = 0.66,
        j_v = 0.38,
        j_w = 0.37,
        j_x = 0.55,
        j_y = 0.46,
        j_z = 0.36,
        j_0 = 0.52,
        j_1 = 0.28,
        j_2 = 0.18,
        j_3 = 0.35,
        j_4 = 0.32,
        j_5 = 0.24,
        j_6 = 0.30,
        j_7 = 0.43,
        j_8 = 0.19,
        j_9 = 0.43,
        place_ambrosia = 1.32,
        j_place_ambrosia = 0.98,
        place_balsero = 1.30,
        j_place_balsero = 0.87,
        place_big_pine = 1.24,
        j_place_big_pine = 1.04,
        place_buckskin = 1.53,
        j_place_buckskin = 1.24,
        place_capri = 1.17,
        j_place_capri = 0.91,
        place_civic = 1.67,
        j_place_civic = 1.48,
        place_dalton = 1.55,
        j_place_dalton = 1.32,
        place_downtown = 1.42,
        j_place_downtown = 1.01,
        place_draper = 1.59,
        j_place_draper = 1.29,
        place_gloriana = 1.53,
        j_place_gloriana = 1.13,
        place_grayson = 1.15,
        j_place_grayson = 0.95,
        place_hamlet = 1.11,
        j_place_hamlet = 0.81,
        place_key_lento = 1.51,
        j_place_key_lento = 0.90,
        place_la_perle = 1.35,
        j_place_la_perle = 0.91,
        place_millport = 1.19,
        j_place_millport = 0.92,
        place_mountainside = 1.27,
        j_place_mountainside = 1.05,
        place_ocean_beach = 1.38,
        j_place_ocean_beach = 1.18,
        place_port_gellhorn = 1.55,
        j_place_port_gellhorn = 1.26,
        place_ranchers = 1.15,
        j_place_ranchers = 0.83,
        place_salton = 1.08,
        j_place_salton = 0.88,
        place_vice_beach = 1.37,
        j_place_vice_beach = 1.02,
        place_airport = 1.78,
        j_place_airport = 1.39,
        place_waning_sands = 1.45,
        j_place_waning_sands = 1.17,
        place_vice_city = 1.58,
        j_place_vice_city = 1.19,
        place_vice_dale = 1.32,
        j_place_vice_dale = 1.00,
        place_leonard = 1.65,
        j_place_leonard = 1.30,
        id_clear_1 = 6.11,
        id_clear_2 = 3.41,
        id_wanted_1 = 6.91,
        id_wanted_2 = 4.71,
        id_license_1 = 4.01,
        id_clear_3 = 4.01,
        id_clear_4 = 4.11,
        id_wanted_3 = 5.61,
        id_wanted_4 = 5.11,
        id_license_2 = 5.31,
        id_license_3 = 4.21,
        id_license_4 = 4.91,
        j_id_1 = 4.68,
        j_id_2 = 5.48,
        j_id_3 = 4.81,
        j_id_4 = 5.41,
        ch_u1_1 = 3.51,
        ch_u1_2 = 5.81,
        ch_u1_3 = 3.71,
        ch_u1_4 = 4.81,
        ch_u1_5 = 3.71,
        ch_u1_6 = 3.51,
        ch_u1_7 = 3.61,
        ch_u1_8 = 4.31,
        ch_u1_9 = 3.61,
        ch_u1_10 = 5.91,
        ch_dcopy_1 = 3.11,
        ch_u2_1 = 3.21,
        ch_u2_2 = 4.71,
        ch_u2_3 = 2.72,
        ch_u2_4 = 4.31,
        ch_u2_5 = 3.31,
        ch_u2_6 = 2.77,
        ch_u2_7 = 2.91,
        ch_u2_8 = 4.01,
        ch_u2_9 = 3.11,
        ch_u2_10 = 6.41,
        ch_dcopy_2 = 2.75,
        ch_u3_1 = 3.11,
        ch_u3_2 = 4.61,
        ch_u3_3 = 2.74,
        ch_u3_4 = 4.41,
        ch_u3_5 = 6.91,
        ch_u3_6 = 2.76,
        ch_u3_7 = 5.01,
        ch_u3_8 = 3.81,
        ch_u3_9 = 3.51,
        ch_u3_10 = 4.71,
        ch_dcopy_3 = 2.61,
        ch_u4_1 = 6.71,
        ch_u4_2 = 6.21,
        ch_u4_3 = 4.01,
        ch_u4_4 = 4.81,
        ch_u4_5 = 3.81,
        ch_u4_6 = 3.91,
        ch_u4_7 = 3.61,
        ch_u4_8 = 4.61,
        ch_u4_9 = 3.61,
        ch_u4_10 = 6.11,
        ch_dcopy_4 = 3.11,
        ch_u5_1 = 2.73,
        ch_u5_2 = 4.71,
        ch_u5_3 = 2.77,
        ch_u5_4 = 4.11,
        ch_u5_5 = 2.63,
        ch_u5_6 = 2.57,
        ch_u5_7 = 2.62,
        ch_u5_8 = 4.01,
        ch_u5_9 = 2.53,
        ch_u5_10 = 5.41,
        ch_dcopy_5 = 2.74,
        ch_d1 = 3.31,
        ch_d2 = 3.91,
        ch_d3 = 3.81,
    }
    -- area names with points (districts from vise-menu's world POI catalog plus the
    -- impound places); the nearest point names the area
    C.VOICE_PLACES = {
        { "ambrosia", -2677.4, 3248.9 }, { "ambrosia", -2888.3, 4299.7 },
        { "balsero", -2863.7, 780.9 }, { "big_pine", -4700.0, -2460.5 },
        { "buckskin", -4225.3, 923.3 }, { "capri", -4377.8, -1893.2 },
        { "capri", -6477.0, 489.9 }, { "capri", -7095.4, 248.7 },
        { "civic", -1585.4, -167.4 }, { "civic", -2146.2, -776.7 },
        { "dalton", 1771.8, -887.5 }, { "downtown", 36.3, 134.9 },
        { "draper", -7412.7, 5068.4 }, { "gloriana", 672.5, -1838.8 },
        { "grayson", -5766.7, 6596.1 }, { "grayson", -7309.1, 4865.8 },
        { "hamlet", -2237.9, -3328.7 }, { "hamlet", -2678.0, -3583.6 },
        { "key_lento", -2779.9, -6201.7 }, { "la_perle", -637.0, 1944.5 },
        { "millport", -735.4, 6163.7 }, { "mountainside", -3137.5, 6953.7 },
        { "ocean_beach", 1419.7, 1321.0 }, { "port_gellhorn", -1540.5, 1195.4 },
        { "port_gellhorn", -5613.1, 5045.0 }, { "port_gellhorn", -6246.4, 3168.4 },
        { "ranchers", -1448.5, 6525.1 }, { "salton", -1327.8, -423.7 },
        { "vice_beach", 1352.7, 2245.7 }, { "vice_beach", 1344.9, 2573.6 },
        { "vice_beach", 1464.0, 381.6 }, { "airport", -2208.1, 149.9 },
        { "waning_sands", -293.0, 3651.2 }, { "vice_city", -1253.7, -1382.9 },
        { "vice_dale", -743.0, 719.2 }, { "leonard", 146.1, 4096.9 },
    }
    V.voice_enabled = vise.storage.get("dispatch_voice") ~= false
    V.voice_queue = {} :: { any } -- clip ids, or { p = path below VOICE_DIR, l = length } from V.speech
    V.voice_wait = 0.0

    -- clip id for the area around a world point
    function V.voice_place(x: number, y: number): string
        local best, best_d = "none", C.VOICE_PLACE_M
        for _, pl in C.VOICE_PLACES do
            local d = math.sqrt((pl[2] - x) ^ 2 + (pl[3] - y) ^ 2)
            if d < best_d then
                best, best_d = pl[1], d
            end
        end
        return "place_" .. best
    end

    -- one of stem_1 .. stem_n (default 2)
    function V.voice_pick(stem: string, n: number?): string
        return stem .. "_" .. tostring(math.random(1, n or 2))
    end

    -- who the player is; anything else (cop body while on duty, native failing) keeps the last one
    V.voice_char = "jason"
    V.voice_char_wait = 0.0

    local function watch_char(dt: number)
        V.voice_char_wait -= dt
        if V.voice_char_wait > 0 then
            return
        end
        V.voice_char_wait = 1.0
        local ok, hash = pcall(vise.native.call, "PLAYER::_GET_PLAYER_CHARACTER_HASH", "i32->u32", 0)
        if not ok then
            V.voice_char_wait = math.huge
            log("dispatch voice: character check off (" .. tostring(hash) .. ")")
            return
        end
        local name = C.VOICE_CHARS[hash]
        if name ~= nil and name ~= V.voice_char then
            V.voice_char = name
            log("dispatch voice: officer is " .. name)
        end
    end

    -- the character's own clip length, nil = use the default clip
    local function own_len(id: string): any
        local set = C.VOICE_LEN_CHAR[V.voice_char]
        return if set ~= nil then set[id] else nil
    end

    -- A length entry is one number, or one per take ({ take 1, take 2, ... } for the files id, id~2, ...).
    local function longest(v: any): number
        if type(v) ~= "table" then
            return v
        end
        return math.max(table.unpack(v))
    end

    -- replace whatever is being said with these clips (append = after it)
    function V.say(ids_in: { any }, append: boolean?)
        if not V.voice_enabled then
            return
        end
        -- only clips that exist (a new call without its "kind_" clip must not
        -- switch the voice off for the session)
        local ids: { any } = {}
        for _, id in ids_in do
            if type(id) == "table" or C.VOICE_LEN[id] ~= nil then
                table.insert(ids, id)
            end
        end
        if append and #V.voice_queue > 0 then
            for _, id in ids do
                table.insert(V.voice_queue, id)
            end
            return
        end
        if append and V.voice_wait > 0 then
            V.voice_queue = table.clone(ids) -- starts once the current clip is done
            return
        end
        V.voice_queue = table.clone(ids)
        V.voice_wait = 0
    end

    C.PLACE_NAMES = {
        ambrosia = "Ambrosia", balsero = "Balsero", big_pine = "Big Pine", buckskin = "Buckskin Swamp",
        capri = "Capri", civic = "Vice Civic Center", dalton = "Dalton Island", downtown = "Downtown",
        draper = "Draper Island", gloriana = "Gloriana Key", grayson = "Grayson", hamlet = "Hamlet",
        key_lento = "Key Lento", la_perle = "La Perle", millport = "Millport", mountainside = "Mountainside",
        ocean_beach = "Ocean Beach", port_gellhorn = "Port Gellhorn", ranchers = "Ranchers", salton = "Salton",
        vice_beach = "Vice Beach", airport = "Vice City Airport", waning_sands = "Waning Sands",
        vice_city = "Vice City", vice_dale = "Vice-Dale", leonard = "Leonard County",
    }

    -- the area's name around the player, for text
    function V.voice_place_name(): string
        return C.PLACE_NAMES[V.area_of(player_ped())] or "Leonida"
    end

    -- the area id around the player ("none" when far from every named place)
    function V.area_of(me: string?): string
        if me == nil then
            return "none"
        end
        local x, y = pos(me)
        if x == nil or y == nil then
            return "none"
        end
        return string.sub(V.voice_place(x :: number, y :: number), 7) -- strip "place_"
    end

    -- Jason calls the stop in (10-50, area, tag), dispatch answers with the plate
    function V.radio_stop(r: Record)
        local ids = { "j_stop", "j_place_" .. V.area_of(player_ped()), "j_tag" }
        for k = 1, #r.plate do
            local ch = string.lower(string.sub(r.plate, k, k))
            if ch ~= " " then
                table.insert(ids, "j_" .. ch)
            end
        end
        table.insert(ids, "j_end")
        table.insert(ids, V.voice_pick("copy"))
        if r.stolen then
            table.insert(ids, "plate_stolen")
        elseif r.registration ~= "Valid" or r.insurance ~= "Valid" then
            table.insert(ids, "plate_issue")
        else
            table.insert(ids, "plate_clear")
        end
        V.say(ids)
    end

    -- "Ask for ID": the officer calls a wants/warrants check (10-29) in, dispatch answers
    -- by voice (random wording), and the same words appear as text when dispatch speaks.
    V.id_reply = nil :: { wait: number, text: string }?
    function V.radio_id(r: Record)
        if r.wants_run then
            return
        end
        r.wants_run = true
        local reply, text
        if r.warrant then
            reply = V.voice_pick("id_wanted", 4)
            text = "Subject has an active warrant (" .. string.lower(r.warrant_for or "on file") .. "). Use caution."
        elseif r.license ~= "Valid" then
            reply = V.voice_pick("id_license", 4)
            text = "No warrants, but the license is " .. (if r.license == "None" then "not on file" else string.lower(r.license)) .. "."
        else
            reply = V.voice_pick("id_clear", 4)
            text = "Subject is clear. No wants or warrants."
        end
        local ask = V.voice_pick("j_id", 4)
        local wait = 3.0
        if V.voice_enabled and C.VOICE_LEN[ask] ~= nil then
            wait = longest(own_len(ask) or C.VOICE_LEN[ask]) + C.VOICE_GAP_S + 0.4
            V.say({ ask, reply })
        end
        V.id_reply = { wait = wait, text = text }
        log("radio id: " .. (if r.warrant then "wanted" else "clear/license") .. ", clips " .. ask .. " + " .. reply)
    end

    -- The Rust plugin ("voice" in lp.rs.pong) plays the clips on a worker thread: vise.audio.play stalled the tick
    -- 4-20 ms per clip.
    local rs_voice, rs_ping = false, 0.0
    local events: any = (vise :: any).events
    events.on("lp.rs.pong", function(ready: any)
        if not rs_voice and string.find(tostring(ready), "%f[%w_]voice%f[^%w_]") then
            rs_voice = true
            log("dispatch voice: rust plugin plays the clips")
        end
    end)
    events.on("lp.rs.voice.failed", function(path: any)
        log("dispatch voice: plugin could not play " .. tostring(path))
    end)

    -- every tick
    function V.update_voice(dt: number)
        if not rs_voice then
            rs_ping -= dt
            if rs_ping <= 0 then
                rs_ping = 5.0
                events.emit("lp.rs.ping")
            end
        end
        watch_char(dt)
        local pending = V.id_reply
        if pending ~= nil then
            pending.wait -= dt
            if pending.wait <= 0 then
                V.id_reply = nil
                M.hint("DISPATCH", pending.text, 7)
            end
        end
        if #V.voice_queue == 0 then
            return
        end
        V.voice_wait -= dt
        if V.voice_wait > 0 or not rs_voice then
            return -- queued until the plugin has answered
        end
        local id = table.remove(V.voice_queue, 1)
        if type(id) == "table" then
            events.emit("lp.rs.voice.play", C.VOICE_DIR .. id.p)
            V.voice_wait = id.l + C.VOICE_GAP_S
            return
        end
        local len = own_len(id)
        local own = if len ~= nil then V.voice_char .. "/" else ""
        len = len or C.VOICE_LEN[id] or 1.5
        local take = if type(len) == "table" then math.random(1, #len) else 1
        events.emit("lp.rs.voice.play", C.VOICE_DIR .. own .. id .. (if take > 1 then "~" .. take else "") .. ".opus")
        V.voice_wait = (if type(len) == "table" then len[take] else len) + C.VOICE_GAP_S
    end
    -- ---------------------------------------------------------------------------
    -- Spoken text: a line shown on screen is also spoken when every word of it is covered by
    -- recorded phrases (lib/leonida_patrol_speech.luau, made by the voice tool from the texts
    -- in these scripts). Dynamic lines are put together from fragments (names, call signs).
    -- Who speaks follows the toast: DISPATCH, RADIO "You:" / "Dispatch:" / "<unit>:",
    -- PARTNER "<name>:", OFFICER, or a person's name (an NPC, voice by first name and name).
    -- ---------------------------------------------------------------------------
    local S: any = nil
    local function speech(): any
        if S == nil then
            local ok, data = pcall(require, "leonida_patrol_speech")
            S = if ok and type(data) == "table" then data else false
            if not ok then
                log("speech: no phrase table (" .. tostring(data) .. ")")
            end
        end
        return S or nil
    end

    -- the same normalisation the voice tool uses for its phrase keys
    function V.speech_words(text: string): { string }
        local t = string.gsub(text, "%b()", " ")
        t = string.gsub(t, "%*[^%*]*%*", " ")
        t = string.lower(t)
        t = string.gsub(t, "[^a-z0-9' %-]+", " ")
        t = string.gsub(" " .. t .. " ", " %- ", " ")
        local words = {}
        for w in string.gmatch(t, "%S+") do
            table.insert(words, w)
        end
        return words
    end

    local function hash(text: string): number
        local h = 7
        for i = 1, #text do
            h = (h * 31 + string.byte(text, i)) % 1000003
        end
        return h
    end

    -- the clips that speak `text` in voice folder `dir` from the phrase sets `sets`; nil when a word is missing
    function V.speech_clips(dir: string, sets: { any }, text: string): { any }?
        local d = speech()
        local lens = d and d.len[dir]
        if lens == nil then
            return nil
        end
        local words = V.speech_words(text)
        if #words == 0 then
            return nil
        end
        local out, i = {}, 1
        while i <= #words do
            local found = nil
            for j = math.min(#words, i + 24), i, -1 do
                local key = table.concat(words, " ", i, j)
                for _, set in sets do
                    local id = set[key]
                    if id ~= nil and lens[id] ~= nil then
                        found = { id = id, j = j }
                        break
                    end
                end
                if found ~= nil then
                    break
                end
            end
            if found == nil then
                return nil
            end
            local len = lens[found.id]
            local take = if type(len) == "table" then math.random(1, #len) else 1
            table.insert(out, { p = dir .. "/" .. found.id .. (if take > 1 then "~" .. take else "") .. ".opus",
                l = if type(len) == "table" then len[take] else len })
            i = found.j + 1
        end
        return out
    end

    local function pick_voice(pool: { string }?, key: string): string?
        if pool == nil or #pool == 0 then
            return nil
        end
        return pool[hash(key) % #pool + 1]
    end

    -- speak a line as `who` ("officer", "officer_radio", "dispatch", "unit:<name>", "npc:<NAME>")
    function V.speak_as(who: string, text: string, append: boolean?): boolean
        local d = speech()
        if d == nil or not V.voice_enabled then
            return false
        end
        local clips: { any }? = nil
        if who == "officer" or who == "officer_radio" then
            clips = V.speech_clips("sp/" .. V.voice_char, { d[who] }, text)
        elseif who == "dispatch" then
            clips = V.speech_clips("sp/dispatch", { d.dispatch, d.name, d.place }, text)
        elseif string.sub(who, 1, 5) == "unit:" then
            local name = string.sub(who, 6)
            local idx = table.find(C.BACKUP_UNITS or {}, name)
            local dir = if idx ~= nil then d.voices.unit[idx] else pick_voice(d.voices.unit, name)
            if dir ~= nil then
                clips = V.speech_clips("sp/" .. dir, { d.unit }, text)
                local call = d.len["sp/" .. dir] and d.len["sp/" .. dir].call
                if clips ~= nil and idx ~= nil and call ~= nil then
                    table.insert(clips, 1, { p = "sp/" .. dir .. "/call.opus", l = call })
                end
            end
        elseif string.sub(who, 1, 4) == "npc:" then
            local name = string.sub(who, 5)
            local first = string.lower(string.match(name, "^(%S+)") or "")
            local g = d.gender[first] or (if hash(name) % 2 == 0 then "m" else "f")
            local dir = pick_voice(d.voices["npc_" .. g], name) or pick_voice(d.voices["npc_" .. (if g == "m" then "f" else "m")], name)
            if dir ~= nil then
                clips = V.speech_clips("sp/" .. dir, { d.npc, d.name }, text)
            end
        end
        if clips == nil then
            return false
        end
        V.say(clips, append)
        return true
    end

    -- called by hint() for every toast
    function V.speak_hint(title: string, body: string)
        local d = speech()
        if d == nil or not V.voice_enabled then
            return
        end
        -- quoted words are the speech, the rest is narration
        if string.find(body, '"', 1, true) then
            local said = {}
            for q in string.gmatch(body, '"([^"]*)"') do
                table.insert(said, q)
            end
            body = table.concat(said, " ")
        end
        if string.sub(title, 1, 8) == "DISPATCH" then
            V.speak_as("dispatch", body, true)
        elseif title == "RADIO" or title == "PARTNER" then
            local who, line = string.match(body, "^([^:]+):%s*(.*)$")
            if who == nil then
                return
            elseif who == "You" then
                V.speak_as("officer_radio", line, true)
            elseif who == "Dispatch" then
                V.speak_as("dispatch", line, true)
            else
                V.speak_as("unit:" .. who, line, true)
            end
        elseif title == "OFFICER" then
            if not V.speak_as("officer", body, true) and V.partner ~= nil then
                V.speak_as("unit:" .. tostring(V.partner.name), body, true)
            end
        elseif d.gender[string.lower(string.match(title, "^(%S+)") or "")] ~= nil then
            V.speak_as("npc:" .. title, body, true)
        end
    end

end
