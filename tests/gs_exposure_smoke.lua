-- Nykle.win GameSense edition icin duman (smoke) testi: GameSense API'sinin sahte hali, Redis'in Lua 5.1
-- EVAL ortaminda calisir (tests/run_gs_smoke.sh). Amac: lua yuklenir mi, tick'ler ve olaylar hata vermeden
-- ("hata verdi" / "YUKLENEMEDI" satiri yok) doner mi, V1.0.22 kurallari (Safe recharge, gercek kayit
-- bekleme, govde 70+ secenegi, "gormedi" izi, sikmadi sebepleri) sahte dunyada beklendigi gibi mi.
-- ARGV[1] = script kaynagi.
local src = ARGV[1]
-- Paylasilan Redis Lua VM'inde baska bir betik string metatable'ini degistirdiyse ("%d"):format bozulur; geri al.
do
    local sm = getmetatable("")
    if sm ~= nil and sm.__index ~= string then sm.__index = string end
end
local out, fails = {}, 0
local function finite_num(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end
local function log(s) out[#out + 1] = tostring(s) end
local function check(cond, msg)
    if cond then log("PASS " .. msg) else fails = fails + 1; log("FAIL " .. msg) end
end

-------------------------------------------------------------------------------
-- Sahte dunya
-------------------------------------------------------------------------------
local W = {
    tick = 1000, interval = 1 / 64,
    lag = 0,                 -- lp m_nTickBase = tick - lag (lag 12 = DT sarji dolu)
    enemies = { 2, 3 },
    threat = 2,
    sees = { [2] = false, [3] = false }, -- dusmanin gozunden kafamiza mermi geciyor mu
    head_dmg = { [2] = 0, [3] = 0 },     -- bizim gozumuzden dusmanin kafasina
    body_dmg = { [2] = 0, [3] = 0 },     -- bizim gozumuzden dusmanin govdesine
    sim_shift = { [2] = 0, [3] = 0 },    -- dusmanin simulasyon zamani kac tick geride (sahte kayit)
    evel = { [2] = 0, [3] = 0 },         -- dusmanin x hizi
    elby = { [2] = 180, [3] = 180 },     -- dusmanin LBY'si (goz yaw 180)
    sees_ahead = { [2] = false, [3] = false }, -- 30+ birim ilerisinden (ileri bakis) kafamizi goruyor mu
    speed = 0, flags = 1, duck = 0,
    weapon_class = "CWeaponSSG08", next_attack = 0, clip = 5,
    printed = {},
}
local function now() return W.tick * W.interval end

local prints = {}
local function print(...)
    local parts = {}
    for i = 1, select("#", ...) do parts[i] = tostring((select(i, ...))) end
    prints[#prints + 1] = table.concat(parts, " ")
end
local function printed(pattern, since)
    for i = since or 1, #prints do
        if prints[i]:find(pattern, 1, true) then return prints[i], i end
    end
    return nil
end

-- Oyuncu konumlari: ben (0,0,0), dusman 2 (500,0,0), dusman 3 (0,500,0). Kafa z+70, gogus z+50, mide z+40.
local ORIGIN = { [1] = { 0, 0, 0 }, [2] = { 500, 0, 0 }, [3] = { 0, 500, 0 } }
local HITBOX_Z = { [0] = 70, [1] = 66, [2] = 40, [3] = 45, [4] = 48, [5] = 50, [6] = 52, [7] = 30, [8] = 30 }
local function who_at(x, y)
    local best, best_d = nil, 1e9
    for ent, o in pairs(ORIGIN) do
        local d = (o[1] - x) ^ 2 + (o[2] - y) ^ 2
        if d < best_d then best, best_d = ent, d end
    end
    return best_d < 200 * 200 and best or nil
end

-------------------------------------------------------------------------------
-- ui
-------------------------------------------------------------------------------
local refs_by_label = {}
local function newref(kind, label, value, items)
    local r = { kind = kind, label = label, value = value, items = items, visible = true }
    refs_by_label[#refs_by_label + 1] = r
    return r
end
local function find_ref(prefix)
    for _, r in ipairs(refs_by_label) do
        if r.label:sub(1, #prefix) == prefix then return r end
    end
    return nil
end

local ui = {}
local REFERENCE = {} -- "tab>box>name" -> { ref1, ref2, ... }
local function reference(tab, box, name, ...)
    local key = tab .. ">" .. box .. ">" .. name
    if REFERENCE[key] == nil then
        REFERENCE[key] = { ... }
    end
    return unpack(REFERENCE[key])
end
reference("AA", "Anti-aimbot angles", "Enabled", newref("checkbox", "Enabled", true))
reference("AA", "Anti-aimbot angles", "Pitch", newref("combo", "Pitch", "Off"), newref("slider", "Pitch value", 0))
reference("AA", "Anti-aimbot angles", "Yaw base", newref("combo", "Yaw base", "At targets"))
reference("AA", "Anti-aimbot angles", "Yaw", newref("combo", "Yaw", "180"), newref("slider", "Yaw offset", 0))
reference("AA", "Anti-aimbot angles", "Yaw jitter", newref("combo", "Yaw jitter", "Off"), newref("slider", "Yaw jitter offset", 0))
reference("AA", "Anti-aimbot angles", "Body yaw", newref("combo", "Body yaw", "Static"), newref("slider", "Body yaw value", 0))
reference("AA", "Anti-aimbot angles", "Freestanding body yaw", newref("checkbox", "Freestanding body yaw", false))
reference("AA", "Anti-aimbot angles", "Edge yaw", newref("checkbox", "Edge yaw", false))
reference("AA", "Anti-aimbot angles", "Freestanding", newref("checkbox", "Freestanding", false), newref("hotkey", "Freestanding key", false))
reference("AA", "Anti-aimbot angles", "Roll", newref("slider", "Roll", 0))
reference("AA", "Other", "Slow motion", newref("checkbox", "Slow motion", false), newref("hotkey", "Slow motion key", false))
reference("AA", "Other", "On shot anti-aim", newref("checkbox", "On shot anti-aim", false), newref("hotkey", "On shot anti-aim key", false))
reference("RAGE", "Aimbot", "Double tap", newref("checkbox", "Double tap", true), newref("hotkey", "Double tap key", true))
reference("RAGE", "Aimbot", "Double tap fake lag limit", newref("slider", "Double tap fake lag limit", 1))
reference("RAGE", "Other", "Duck peek assist", newref("hotkey", "Duck peek assist", false))
reference("RAGE", "Other", "Quick peek assist", newref("checkbox", "Quick peek assist", false), newref("hotkey", "Quick peek assist key", false))
reference("RAGE", "Aimbot", "Prefer safe point", newref("checkbox", "Prefer safe point", false))
-- V1.0.102: aimbot'un nokta ayarlari (sadece log satiri okur).
reference("RAGE", "Aimbot", "Target hitbox", newref("multiselect", "Target hitbox", { "Head", "Chest" }))
reference("RAGE", "Aimbot", "Multi-point", newref("multiselect", "Multi-point", { "Head" }))
reference("RAGE", "Aimbot", "Multi-point scale", newref("slider", "Multi-point scale", 55))
-- V1.0.103: kafa / govde icin guvensiz noktaya sikma (senin config'in: Head + Chest + Stomach).
reference("RAGE", "Aimbot", "Avoid unsafe hitboxes", newref("multiselect", "Avoid unsafe hitboxes", { "Head", "Chest", "Stomach" }))
reference("RAGE", "Aimbot", "Automatic fire", newref("checkbox", "Automatic fire", false))
reference("RAGE", "Aimbot", "Force safe point", newref("hotkey", "Force safe point", false))
reference("RAGE", "Aimbot", "Force body aim", newref("hotkey", "Force body aim", false))
reference("RAGE", "Aimbot", "Minimum damage", newref("slider", "Minimum damage", 100))
reference("RAGE", "Aimbot", "Minimum damage override", newref("checkbox", "Minimum damage override", false),
    newref("hotkey", "Minimum damage override key", false), newref("slider", "Minimum damage override value", 0))
reference("RAGE", "Aimbot", "Enabled", newref("checkbox", "Rage enabled", true))
reference("RAGE", "Aimbot", "Minimum hit chance", newref("slider", "Minimum hit chance", 55))
reference("MISC", "Settings", "sv_maxusrcmdprocessticks2", newref("slider", "maxshift", 16))
reference("MISC", "Miscellaneous", "Clan tag spammer", newref("checkbox", "Clan tag spammer", false))
reference("MISC", "Movement", "Air strafe", newref("checkbox", "Air strafe", true))
-- V1.0.66: ping spike (kutu + tus + ms) ve quick stop (kutu + tus + secenekler).
reference("MISC", "Miscellaneous", "Ping spike", newref("checkbox", "Ping spike", true), newref("hotkey", "Ping spike key", true),
    newref("slider", "Ping spike ms", 100))
reference("RAGE", "Other", "Quick stop", newref("checkbox", "Quick stop", true), newref("hotkey", "Quick stop key", false),
    newref("multiselect", "Quick stop options", { "Slow motion" }))
reference("AA", "Fake lag", "Enabled", newref("checkbox", "Fake lag", true))
reference("AA", "Fake lag", "Limit", newref("slider", "Fake lag limit", 14))
reference("AA", "Fake lag", "Amount", newref("combo", "Fake lag amount", "Dynamic"))

function ui.reference(tab, box, name)
    local key = tab .. ">" .. box .. ">" .. name
    if REFERENCE[key] == nil then
        error("menude yok: " .. key)
    end
    return unpack(REFERENCE[key])
end
function ui.new_checkbox(tab, box, label) return newref("checkbox", label, false) end
function ui.new_slider(tab, box, label, low, high, def) return newref("slider", label, def or low) end
function ui.new_combobox(tab, box, label, items)
    if type(items) ~= "table" then items = { items } end
    return newref("combo", label, items[1], items)
end
function ui.new_hotkey(tab, box, label) return newref("hotkey", label, false) end
function ui.new_button(tab, box, label, fn) return newref("button", label, fn) end
function ui.new_label(tab, box, label) return newref("label", label, label) end
function ui.new_color_picker(tab, box, label, r, g, b, a) return newref("color", label, { r, g, b, a }) end
-- V1.0.94: okuma sayaci (olay cagrisi ici onbellek testi).
local ui_gets = { total = 0, by = {} }
function ui.get(ref)
    if type(ref) ~= "table" then error("gecersiz ref") end
    ui_gets.total = ui_gets.total + 1
    ui_gets.by[ref] = (ui_gets.by[ref] or 0) + 1
    if ref.kind == "hotkey" then return ref.value == true, ref.mode or 1, ref.key or 0 end
    if ref.kind == "color" then return unpack(ref.value) end
    return ref.value
end
function ui.set(ref, a, b, c, d)
    if type(ref) ~= "table" then error("gecersiz ref") end
    if ref.kind == "hotkey" then
        -- "Always on" / "On hotkey" / "Toggle" / "Off hotkey", tus
        ref.mode = ({ ["Always on"] = 0, ["On hotkey"] = 1, ["Toggle"] = 2, ["Off hotkey"] = 3 })[a] or 1
        if b ~= nil then ref.key = b end
        ref.value = ref.mode == 0 or (ref.mode == 1 and ref.key ~= 0 and ref.held == true)
        return
    end
    if ref.kind == "color" then ref.value = { a, b, c, d } return end
    if ref.kind == "combo" and ref.items ~= nil then
        local ok = false
        for _, it in ipairs(ref.items) do if it == a then ok = true end end
        if not ok then error("combo degeri yok: " .. tostring(a)) end
    end
    if ref.kind == "slider" and type(a) ~= "number" then error("slider sayi degil") end
    if ref.kind == "checkbox" and type(a) ~= "boolean" then error("checkbox boolean degil") end
    ref.value = a
end
function ui.set_visible(ref, v) ref.visible = v end
function ui.set_callback(ref, fn) ref.callback = fn end
function ui.is_menu_open() return W.menu_open == true end
function ui.mouse_position() return 0, 0 end

-------------------------------------------------------------------------------
-- client / entity / globals / renderer / database / plist / cvar
-------------------------------------------------------------------------------
local callbacks = {}
local client = {}
function client.set_event_callback(name, fn)
    callbacks[name] = callbacks[name] or {}
    table.insert(callbacks[name], fn)
end
local function fire(name, ...)
    for _, fn in ipairs(callbacks[name] or {}) do fn(...) end
end
function client.trace_bullet(from_ent, x1, y1, z1, x2, y2, z2)
    local target = who_at(x2, y2)
    if target == nil then return -1, 0 end
    local head = z2 >= 60
    if from_ent == 1 then
        if target == 1 then return -1, 0 end
        -- V1.0.90: W.dmg_fn(x1, y1, hedef, kafa) verildiyse hasar atis yapilan noktaya gore (AI peek: yan adimda aci).
        if W.dmg_fn ~= nil then
            local fd = W.dmg_fn(x1, y1, target, head)
            if fd ~= nil then
                return fd > 0 and target or -1, fd
            end
        end
        local d = head and W.head_dmg[target] or W.body_dmg[target]
        return (d or 0) > 0 and target or -1, d or 0
    end
    if target == 1 then
        -- V1.0.104: W.dmg_to_me(from_ent, x2, y2, z2) verildiyse hasar merminin gittigi noktaya gore (geri cekilme: siper).
        if W.dmg_to_me ~= nil then
            local d = W.dmg_to_me(from_ent, x2, y2, z2)
            if d ~= nil then
                return d > 0 and 1 or -1, d
            end
        end
        local o = ORIGIN[from_ent]
        local moved = o ~= nil and ((x1 - o[1]) ^ 2 + (y1 - o[2]) ^ 2) >= 30 * 30
        local sees = moved and W.sees_ahead[from_ent] or W.sees[from_ent]
        return sees and 1 or -1, sees and 90 or 0
    end
    return -1, 0
end
function client.trace_line(skip, x1, y1, z1, x2, y2, z2)
    -- V1.0.80: zemin yuksekligi verildiyse kendi dikey izimiz (inis tahmini) zemine carpar.
    -- W.floor_fn(x, y): x / y'ye gore zemin (nil = zemin yok, ucurum).
    if (W.floor_z ~= nil or W.floor_fn ~= nil) and skip == 1 and x1 == x2 and y1 == y2 and z2 < z1 then
        local fz = W.floor_z
        if W.floor_fn ~= nil then fz = W.floor_fn(x1, y1) end
        if fz == nil then return 1, -1 end
        local f = (z1 - fz) / (z1 - z2)
        return (f > 0 and f < 1) and f or 1, -1
    end
    if z2 < z1 - 200 then return 0.02, -1 end -- zemin hemen altta
    if x1 == x2 and y1 == y2 and z2 < z1 then return 0.3, -1 end -- V1.0.35: kisa dikey iz (yurunebilir mi): zemin var
    -- V1.0.107: W.no_walk = cevre duvar (kendi yatay izlerimiz carpar: yurunebilir nokta yok). W.walk_fn(x2, y2) = o
    -- noktaya yurunebilir mi.
    if skip == 1 and W.no_walk then return 0.5, -1 end
    if skip == 1 and W.walk_fn ~= nil and not W.walk_fn(x2, y2) then return 0.5, -1 end
    local target = who_at(x2, y2)
    if target == 1 and skip ~= 1 then
        return W.sees[skip] and 1 or 0.5, W.sees[skip] and 1 or -1
    end
    return 1, -1
end
function client.current_threat() return W.threat end
function client.eye_position() return 0, 0, 64 end
function client.latency() return 0.03 end
function client.screen_size() return 1920, 1080 end
-- V1.0.91: W.slow_ms verildiyse bu cagri sirasinda saat o kadar ilerler (yavas bir olay fonksiyonu taklidi).
function client.userid_to_entindex(userid)
    if W.slow_ms ~= nil then
        W.clock_ms, W.slow_ms = (W.clock_ms or 0) + W.slow_ms, nil
    end
    return userid
end
function client.timestamp() return W.clock_ms or 0 end
function client.system_time() return 12, 0, 0 end
function client.key_state() return false end
local execs = {}
function client.exec(cmd) execs[#execs + 1] = cmd end
-- V1.0.35: sadece konsola yazan client.color_log; satirlar ayni listeye, ayrica sayilir.
local color_logged = 0
function client.color_log(_, _, _, msg)
    color_logged = color_logged + 1
    prints[#prints + 1] = msg
end
function client.delay_call() end
function client.set_clan_tag() end
function client.camera_angles() return 0, W.cam_yaw or 0 end
function client.create_interface() return nil end

local entity = {}
function entity.get_local_player() return 1 end
function entity.get_players(enemies_only)
    -- V1.0.94: W.slow_players verildiyse her cagri saati o kadar ilerletir (setup_command ic bolum olcumu testi).
    if W.slow_players ~= nil then W.clock_ms = (W.clock_ms or 0) + W.slow_players end
    return { 2, 3 }
end
function entity.get_all() return {} end
function entity.is_alive(ent) return (ent == 1 and not W.dead) or ((ent == 2 or ent == 3) and not (W.edead and W.edead[ent])) end -- V1.0.80: W.dead; V1.0.101: W.edead
function entity.is_dormant(ent) return W.all_dormant == true and ent ~= 1 end -- V1.0.95: W.all_dormant
function entity.is_enemy(ent) return ent == 2 or ent == 3 end
function entity.get_player_name(ent) return ({ "ben", "dusman2", "dusman3" })[ent] or "?" end
function entity.get_steam64(ent) return "7656119900000000" .. tostring(ent) end
function entity.get_player_resource() return 99 end
function entity.get_game_rules() return 98 end
function entity.get_esp_data() return { flags = W.esp or 0 } end
function entity.get_player_weapon(ent) return 10 + ent end
function entity.get_classname(ent)
    if ent == 11 then return W.weapon_class end
    if ent == 12 or ent == 13 then return "CWeaponSSG08" end
    return nil
end
function entity.get_origin(ent)
    if ent == 1 and W.z ~= nil then return 0, 0, W.z end -- V1.0.80: ucus yuksekligi
    local o = ORIGIN[ent]
    if o == nil then return nil end
    return o[1], o[2], o[3]
end
function entity.hitbox_position(ent, hb)
    local o = ORIGIN[ent]
    if o == nil then return nil end
    if ent == 1 and hb == 0 and W.head_z ~= nil then return o[1], o[2], o[3] + W.head_z end -- V1.0.104: egik kafa
    return o[1], o[2], o[3] + (HITBOX_Z[hb] or 40)
end
function entity.get_prop(ent, name, idx)
    if ent == 98 then -- gamerules (V1.0.40: donma suresi)
        if name == "m_bFreezePeriod" then return W.freeze and 1 or 0 end
        return nil
    end
    if ent == 1 then
        if name == "m_iHealth" then return 100 end
        if name == "m_nTickBase" then return W.tick - (W.tick_shift or 0) - W.lag end
        if name == "m_fFlags" then return W.flags end
        if name == "m_vecVelocity" then return W.vel or W.speed, 0, W.vz or 0 end -- V1.0.107: W.vel = tuslardan bagimsiz hiz
        if name == "m_flDuckAmount" then return W.duck end
        if name == "m_flNextAttack" then return 0 end
        if name == "m_iTeamNum" then return 2 end
        if name == "m_MoveType" then return 2 end
        if name == "m_bIsScoped" then return true end
        if name == "m_ArmorValue" then return 100 end
        if name == "m_flMaxspeed" then return 230 end
        if name == "m_angEyeAngles" then return 0, 0, 0 end
        if name == "m_totalHitsOnServer" then return W.total_hits or 0 end
        if name == "m_vecViewOffset[2]" then return 64 end
        return nil
    end
    if ent == 2 or ent == 3 then
        if name == "m_iHealth" then return (W.ehp and W.ehp[ent]) or 100 end
        if name == "m_fFlags" then return (W.eair and W.eair[ent]) and 0 or 1 end
        if name == "m_vecVelocity" then return W.evel[ent] or 0, 0, 0 end
        if name == "m_flDuckAmount" then return 0 end
        if name == "m_flSimulationTime" then return (W.tick - W.sim_shift[ent]) * W.interval end
        if name == "m_iTeamNum" then return 3 end
        if name == "m_ArmorValue" then return 100 end
        if name == "m_flMaxspeed" then return 230 end
        if name == "m_angEyeAngles" then return 0, (W.eyaw and W.eyaw[ent]) or 180, 0 end
        if name == "m_angEyeAngles[1]" then return (W.eyaw and W.eyaw[ent]) or 180 end
        if name == "m_flLowerBodyYawTarget" then return W.elby[ent] or 180 end
        if name == "m_vecViewOffset[2]" then return 64 end
        if name == "m_flPoseParameter" then return 0.5 end
        return nil
    end
    if ent == 11 or ent == 12 or ent == 13 then
        if name == "m_iClip1" then return W.clip end
        if name == "m_flNextPrimaryAttack" then return W.next_attack end
        if name == "m_iItemDefinitionIndex" then return W.item_index or 40 end
        return nil
    end
    if ent == 99 then
        if name == "m_iPing" then return 20 end
        if name == "m_bAlive" then return true end
        if name == "m_szLastPlaceName" then return "BombsiteA" end
        return nil
    end
    if ent == 98 then
        if name == "m_bWarmupPeriod" then return false end
        if name == "m_totalRoundsPlayed" then return 3 end
        return nil
    end
    return nil
end

local globals = {}
function globals.tickcount() return W.tick - (W.tick_shift or 0) end
function globals.realtime() return now() end
function globals.curtime() return now() end
function globals.frametime() return W.interval end
function globals.absoluteframetime() return W.frame_s or W.interval end -- V1.0.91: kare suresi (takilma olcumu)
function globals.tickinterval() return W.interval end
function globals.mapname() return "de_mirage" end
function globals.maxplayers() return 64 end
function globals.chokedcommands() return 0 end

local renderer = {}
-- V1.0.90: cizilen yazilar kaydedilir (duello danismani testi); liste sismesin diye 4000'de bosaltilir.
local texts = {}
function renderer.text(x, y, r, g, b, a, flags, w, str)
    if #texts >= 4000 then
        for k in pairs(texts) do texts[k] = nil end
    end
    texts[#texts + 1] = { x = x, y = y, r = r, g = g, b = b, a = a, flags = flags, str = str }
end
local indicators = {}
function renderer.indicator(r, g, b, a, text) indicators[#indicators + 1] = { r = r, g = g, text = text }; return 0 end
function renderer.measure_text() return 10, 10 end
function renderer.rectangle() end
function renderer.triangle() end
function renderer.line() end
function renderer.circle() end
function renderer.gradient() end
function renderer.circle_outline() end

-- Hafiza: hava grubunda faz 1 kotu bilinsin (20 mermi, 15 kafa) -> V1.0.23 faz atlama testi.
local db = { nykle_win_gs_memory = { version = 1, phase_v = 2, brute = {}, resolver = {}, phase_groups = {
    air = { { shots = 0, hits = 0 }, { shots = 20, hits = 15 } } },
    -- V1.0.32: GS kolu hafizada 40/45 (%89): salt on bilgiyle lby+ (0.62) one gecemez, UCB primi gecirir.
    own_res = { v = 1, arms = { gs = { shots = 45, hits = 40 } } } } }
local database = {}
function database.read(key) return db[key] end
function database.write(key, v) db[key] = v end
-- V1.0.106: GameSense database.flush (veritabanini diske yazar); kac kez cagrildigi sayilir.
W.flushes = 0
function database.flush() W.flushes = W.flushes + 1 end

local plist_store = {}
local PL_DEFAULT = { ["Override safe point"] = "-", ["Override prefer body aim"] = "-", ["Force body yaw"] = false,
    ["Force body yaw value"] = 0, ["Correction active"] = true, ["Add to whitelist"] = false }
local plist = {}
function plist.get(ent, field)
    if PL_DEFAULT[field] == nil then error("plist alani yok: " .. tostring(field)) end
    local t = plist_store[ent]
    if t == nil or t[field] == nil then return PL_DEFAULT[field] end
    return t[field]
end
function plist.set(ent, field, value)
    if PL_DEFAULT[field] == nil then error("plist alani yok: " .. tostring(field)) end
    plist_store[ent] = plist_store[ent] or {}
    plist_store[ent][field] = value
end

local righthand = { value = 1 }
-- V1.0.35: aspect ratio (float, set_raw_float) ve FPS boost'tan biri (int, set_raw_int).
local aspect, sky, notify, dev = { value = 0 }, { value = 1 }, { value = 8 }, { value = 1 }
local ragdoll = { value = 0 }
local cvar = {
    sv_gravity = { get_float = function() return 800 end }, -- V1.0.80: inis tahmini
    cl_clanid = { get_int = function() return 0 end, set_int = function() end },
    cl_righthand = { get_int = function() return righthand.value end, set_int = function(_, v) righthand.value = v end },
    r_aspectratio = { get_float = function() return aspect.value end, set_raw_float = function(_, v) aspect.value = v end },
    r_3dsky = { get_int = function() return sky.value end, set_raw_int = function(_, v) sky.value = v end },
    con_notifytime = { get_float = function() return notify.value end, set_raw_float = function(_, v) notify.value = v end },
    developer = { get_int = function() return dev.value end, set_int = function(_, v) dev.value = v end },
    cl_disable_ragdolls = { get_int = function() return ragdoll.value end, set_raw_int = function(_, v) ragdoll.value = v end },
}

-------------------------------------------------------------------------------
-- Yukle
-------------------------------------------------------------------------------
local files = { ["nykle_log.txt"] = "10:00:00 [Nykle.win] V1.0.1 (GameSense edition) yuklendi\n10:00:01 [Nykle.win] ESKI OTURUM SATIRI\n" }
-- V1.0.60: tekrarlanabilir rastgele sayi (Redis'in math.random'i calistirmalar arasinda farkli dizi verebiliyor;
-- kendi resolver'in kesif cekimi artik gercekten rastgele oldugu icin test sonucu ona bagli kalmasin).
local test_math = setmetatable({}, { __index = math })
-- V1.0.61: oyunda UCB primi "nan" cikti (math.log); test de ayni sekilde nan dondurur.
test_math.log = function() return 0 / 0 end
do
    local seed = 12345
    test_math.random = function(a, b)
        seed = (seed * 1103515245 + 12345) % 2147483648
        local r = seed / 2147483648
        if a == nil then
            return r
        elseif b == nil then
            return 1 + math.floor(r * a)
        end
        return a + math.floor(r * (b - a + 1))
    end
end
local env = {
    print = print, client = client, ui = ui, entity = entity, globals = globals, renderer = renderer,
    database = database, plist = plist, cvar = cvar, bit = bit,
    math = test_math, string = string, table = table, pairs = pairs, ipairs = ipairs, type = type, tostring = tostring,
    tonumber = tonumber, select = select, setmetatable = setmetatable, getmetatable = getmetatable, pcall = pcall,
    xpcall = xpcall, error = error, unpack = unpack, next = next, rawget = rawget, rawset = rawset, assert = assert,
    os = { clock = function() return now() end },
    -- V1.0.41: log dosyasi. Onceki surumun oturumu dosyada: yeni surumde atilmali.
    readfile = function(path) return files[path] end,
    writefile = function(path, text) files[path] = text end,
}
env._G = env
local fn, err = loadstring(src, "=Nykle.win.gamesense.lua")
if fn == nil then
    log("FAIL derlenemedi: " .. tostring(err))
    log("fails=1")
    return out
end
setfenv(fn, env)
-- V1.0.107: yeniden yukleme testi (en sonda) lua'nin kendi menu ogelerini buradan sonrasi diye ayirir.
W.refs_before = #refs_by_label
local ok, run_err = pcall(fn)
check(ok, "yuklendi: " .. tostring(run_err))
check(printed("(GameSense edition) yuklendi") ~= nil, "surum satiri")
do
    local px, py, ps = find_ref("  » Panel position X"), find_ref("  » Panel position Y"), find_ref("  » Panel size")
    check(px ~= nil and px.value == 500 and py.value == 620 and ps.value == 160,
        "V1.0.92: resolver paneli varsayilan buyuk (%160), ortada ve nisangah gostergelerinin altinda (500 / 620)")
end

local function errors_since(i)
    local found = {}
    for j = i, #prints do
        local p = prints[j]
        if p:find("hata verdi", 1, true) or p:find("YUKLENEMEDI", 1, true) or p:find("cizilemedi", 1, true)
            or p:find("olusturulamadi", 1, true) or p:find("kaydedilemedi", 1, true) or p:find("menude bulunamadi", 1, true) then
            found[#found + 1] = p
        end
    end
    return found
end
local errs = errors_since(1)
check(#errs == 0, "yuklenirken hata yok" .. (#errs > 0 and (": " .. errs[1]) or ""))
-- V1.0.81: deney motoru varsayilan acik; eski testler deney kollarindan etkilenmesin diye burada kapatilir, kendi
-- testi en sonda (bkz. "V1.0.81: deney motoru").
do
    local xp_ref = find_ref("Experiments (auto A/B test per life, keeps what wins)")
    check(xp_ref ~= nil and xp_ref.value == true, "V1.0.81: deney motoru varsayilan acik")
    local load_line = printed("deney motoru: ")
    check(load_line ~= nil and load_line:find("deney motoru: yer: peek_static, exploit: sniper_hs, def: force_off, hareket: cap_off2, koruma: fs_auto_off, hava: air_def2, atis: hc70, atis2: lowhp_off, peek: peek_self, roll: bekliyor, peekaa: bitti, peekgec: peek_delay2, siper: hit_cover | kalici: peek_defaa (0 can olculdu)", 1, true) ~= nil,
        "V1.0.81: yukleme satiri ilk adaylari yazar (V1.0.98: 11 kulvar + roll bekliyor; V1.0.106: peek_defaa hazir kararla kalici; V1.0.107: siper kulvari, retreat3 yok; V1.0.108: peek kulvarinda peek_self) ["
        .. tostring(load_line) .. "]")
    -- V1.0.106: V1.0.105 logundaki kararlar hazir karar: oyun veritabanini kaydetmeden kapansa da kaybolmaz.
    check(printed("deney: peek_defaa hazir kararla kabul edildi") ~= nil and printed("deney: fs_contact hazir kararla reddedildi") ~= nil,
        "V1.0.106: peek_defaa hazir kararla kabul, fs_contact hazir kararla ret")
    -- V1.0.107: retreat3'un kabulu geri alindi (mekanizma calismiyordu); yeni adaylar hazir kararsiz, sifirdan olculur.
    check(printed("retreat3") == nil and printed("deney: retreat4 hazir kararla") == nil and printed("deney: hit_cover hazir kararla") == nil,
        "V1.0.107: retreat3 listede yok; retreat4 ve hit_cover hazir kararsiz (olculecek)")
    check(W.flushes == 0, "V1.0.106: yuklemede veritabani diske yazilmaz (" .. W.flushes .. ")")
    -- V1.0.105: body70 adayi listeden cikti (veri: Min. damage 100 kurali dogru); secenek duruyor, varsayilan kapali.
    local eb = find_ref("  » Body 70+ while an enemy sees you")
    check(eb ~= nil and eb.value == false, "V1.0.105: 'Body 70+ while an enemy sees you' secenegi duruyor, varsayilan kapali")
    -- V1.0.105: hazir karar (preset): peek_real yuklemede reddedilmis sayilir, kulvari calismaz.
    check(printed("deney: peek_real hazir kararla reddedildi") ~= nil,
        "V1.0.105: peek_real hazir kararla reddedildi (yukleme satirinda peek: bitti)")
    check(printed("atlandi (menude salteri yok)") == nil,
        "V1.0.96: butun adaylarin ayarlari menude var (peek_defaa / peek_delay2 Peek durumunun ogelerini bulur)")
    -- V1.0.106: kabul edilen aday deney motoru kapaliyken de uygulanir; eski testler (geri cekilme, Peek AA) hazir
    -- kararlardan etkilenmesin diye sonuclar burada silinir (hazir kararlar lua yeniden yuklenene kadar gider).
    local reset_ref = find_ref("Reset experiment results")
    if reset_ref ~= nil and type(reset_ref.value) == "function" then reset_ref.value() end
    check(W.flushes == 1, "V1.0.106: 'Reset experiment results' veritabanini hemen diske yazar (" .. W.flushes .. ")")
    if xp_ref ~= nil then xp_ref.value = false end
end

-------------------------------------------------------------------------------
-- Tick surucusu
-------------------------------------------------------------------------------
local cmdno = 1
local last_cmd = nil
local function tick(n)
    for _ = 1, n or 1 do
        W.tick = W.tick + 1
        cmdno = cmdno + 1
        local cmd = { command_number = cmdno, chokedcommands = 0, in_jump = W.jump and 1 or 0, in_duck = W.in_duck and 1 or 0, in_use = 0,
            in_speed = W.in_speed and 1 or 0, -- V1.0.104: egilme / yurume tuslari (geri cekilme bunlari birakir)
            in_forward = W.speed > 0 and 1 or 0, in_back = 0, in_moveleft = 0, in_moveright = 0,
            forwardmove = W.speed > 0 and 450 or 0, sidemove = 0, yaw = 0, pitch = 0, weaponselect = 0 }
        last_cmd = cmd
        fire("run_command", cmd)
        fire("predict_command", cmd)
        fire("setup_command", cmd)
        fire("net_update_end")
        if W.tick % 16 == 0 then
            fire("paint")
            fire("paint_ui")
        end
    end
end

local before = #prints + 1
fire("level_init")
fire("round_start")
-- V1.0.37: otomatik AFK eski bolumleri bozmasin (8 sn tusa basilmiyor); kendi bolumunde acilir.
-- V1.0.75: yan duran statik rakipte body yaw zorlanmaz (varsayilan acik); eski kol / seri bolumleri icin kapali.
-- V1.0.77: body yaw hipotezleri / kendi kollar / seri varsayilan kapali; eski bolumler icin acilir.
local hyp_ref = find_ref("  » Body yaw hypotheses (Force body yaw)")
check(hyp_ref ~= nil and hyp_ref.value == false, "V1.0.77: body yaw zorlamasi (hipotez / kol / seri) varsayilan kapali")
hyp_ref.value = true
-- V1.0.78: havada LC kirma (DT / HS kapali) varsayilan acik; eski hava bolumleri icin kapali.
local airlc_ref = find_ref("Air: break LC")
check(airlc_ref ~= nil and airlc_ref.value == true, "V1.0.78: havada LC kirma secenegi var, varsayilan acik")
airlc_ref.value = false
-- V1.0.79: kafa saklayan rakibe govde varsayilan acik; eski bolumler icin kapali.
local hider_ref = find_ref("Body vs head hiders")
check(hider_ref ~= nil and hider_ref.value == false, "V1.0.105: kafa saklayana govde secenegi var, varsayilan kapali")
hider_ref.value = false
local side_ref = find_ref("Sideways static enemy: no forced body yaw")
check(side_ref ~= nil and side_ref.value == true, "V1.0.75: yan duran statik rakipte zorlama yok secenegi var, varsayilan acik")
side_ref.value = false
local auto_ref = find_ref("  » Auto AFK (no input 8 s after spawn)")
check(auto_ref ~= nil and auto_ref.value == true, "V1.0.71: otomatik AFK varsayilan acik")
if auto_ref ~= nil then auto_ref.value = false end
-- V1.0.42: defensive A/B testi eski bolumleri round sayisina bagli yapmasin; kendi bolumunde acilir.
local ab_ref = find_ref("Defensive A/B test (even rounds: no forced defensive)")
check(ab_ref ~= nil and ab_ref.value == false, "V1.0.43: A/B testi varsayilan kapali")
-- V1.0.43: gorulunce zorlanan defensive varsayilan kapali (A/B sonucu); eski Smart bolumleri icin acilir.
local force_ref = find_ref("Force defensive when seen / near (Smart)")
check(force_ref ~= nil and force_ref.value == true, "V1.0.45: gorulunce defensive zorlama yine varsayilan acik (V1.0.33 gibi)")
-- "Always use recommended settings" (64 tick'te bir varsayilana dondurur) eski bolumlerde kapali.
local rec_ref = find_ref("Always use recommended settings")
check(rec_ref ~= nil and rec_ref.value == true, "onerilen ayarlar varsayilan acik")
rec_ref.value = false; hyp_ref.value = true -- hyp
if force_ref ~= nil then force_ref.value = true end
-- V1.0.45: rastgele anti-brute sirasi ve defensive bekleme suresi eski (deterministik) bolumleri bozmasin; kendi
-- bolumlerinde test edilir.
local random_ref, cooldown_ref = find_ref("  » Random anti-brute order"), find_ref("  » Re-arm cooldown (let DT refill after defensive)")
check(random_ref ~= nil and random_ref.value == true and cooldown_ref ~= nil and cooldown_ref.value == true,
    "V1.0.45: rastgele anti-brute sirasi ve defensive bekleme suresi varsayilan acik")
random_ref.value, cooldown_ref.value = false, false
tick(200)
errs = errors_since(before)
check(#errs == 0, "200 tick hatasiz" .. (#errs > 0 and (": " .. errs[1]) or ""))

-- V1.0.28: kalici sol el: ilk paint'te cl_righthand 0; oyun geri cevirse de 0'a doner; secenek kapaninca eski deger.
check(righthand.value == 0, "kalici sol el: cl_righthand 0 (" .. tostring(righthand.value) .. ")")
righthand.value = 1
tick(16)
check(righthand.value == 0, "cl_righthand geri cevrilse de 0'a doner")
local lh_ref = find_ref("Left hand (cl_righthand 0, permanent)")
check(lh_ref ~= nil and lh_ref.value == true, "Left hand secenegi var ve varsayilan acik")
lh_ref.value = false
tick(16)
check(righthand.value == 1, "secenek kapaninca senin degerin (1) geri gelir (" .. tostring(righthand.value) .. ")")
lh_ref.value = true
tick(16)
check(righthand.value == 0, "secenek acilinca yine 0")

-- Olaylar (sahte veriyle; hata vermeden donmeleri yeter).
before = #prints + 1
fire("weapon_fire", { userid = 1, weapon = "weapon_ssg08" })
fire("aim_fire", { id = 1, target = 2, hitgroup = 1, damage = 120, hit_chance = 60, backtrack = 0, x = 500, y = 0, z = 70 })
tick(2)
fire("aim_hit", { id = 1, target = 2, hitgroup = 1, damage = 120 })
fire("weapon_fire", { userid = 1, weapon = "weapon_ssg08" })
fire("aim_fire", { id = 2, target = 2, hitgroup = 1, damage = 120, hit_chance = 60, backtrack = 0, x = 500, y = 0, z = 70 })
tick(2)
fire("aim_miss", { id = 2, target = 2, hitgroup = 1, reason = "?" })
fire("bullet_impact", { userid = 2, x = 10, y = 10, z = 70 })
fire("player_hurt", { userid = 1, attacker = 2, dmg_health = 30, hitgroup = 3, weapon = "ssg08" })
fire("player_hurt", { userid = 2, attacker = 1, dmg_health = 90, hitgroup = 1, weapon = "ssg08" })
fire("player_death", { userid = 2, attacker = 1, headshot = true, penetrated = 1, weapon = "ssg08" })
fire("round_end", { winner = 2 })
fire("round_start")
tick(10)
errs = errors_since(before)
check(#errs == 0, "olaylar hatasiz" .. (#errs > 0 and (": " .. errs[1]) or ""))


-------------------------------------------------------------------------------
-- V1.0.109: gorus (exposure) testi, N dusmanli sahte dunya. Tehdit disindaki dusmanlarin gorusu ne kadar gec fark
-- ediliyor (S1, S4), tehdit degisince eski tehdit unutuluyor mu (S2), kalabalikta kesintisiz gorus kesiliyor mu (S3),
-- seni goren dusman whitelist'te (ates yok) tutuluyor mu (S1, S2). V1.0.108'de 8'i kaliyordu.
-- Bu dosya gs_smoke.lua'nin ilk kismini (kurulum) kullanir, sonra dunyayi N dusmana cevirir; calistirma:
-- tests/run_gs_exposure.sh
-------------------------------------------------------------------------------
local NE = { 2, 3 }
local function is_en(ent)
    for _, e in ipairs(NE) do if e == ent then return true end end
    return false
end
-- n dusman: 2 .. n+1, yaricapi 1500 olan cemberde (aralari > 200 birim), hicbiri gormuyor, kayitlari normal.
local function set_enemies(n)
    for ent in pairs(ORIGIN) do if ent ~= 1 then ORIGIN[ent] = nil end end
    NE = {}
    for i = 1, n do
        local ent = i + 1
        NE[i] = ent
        local a = (i - 1) * 2 * math.pi / n
        ORIGIN[ent] = { math.floor(1500 * math.cos(a)), math.floor(1500 * math.sin(a)), 0 }
        W.sees[ent], W.sees_ahead[ent], W.head_dmg[ent], W.body_dmg[ent] = false, false, 0, 0
        W.sim_shift[ent], W.evel[ent], W.elby[ent] = 0, 0, 180
    end
    W.threat = 2
end
function entity.get_players(enemies_only)
    local t = {}
    for i, e in ipairs(NE) do t[i] = e end
    return t
end
function entity.is_alive(ent) return (ent == 1 and not W.dead) or (is_en(ent) and not (W.edead and W.edead[ent])) end
function entity.is_dormant(ent) return (W.all_dormant == true and ent ~= 1) or (W.dorm ~= nil and W.dorm[ent] == true) end
function entity.is_enemy(ent) return is_en(ent) end
function entity.get_player_name(ent) return ent == 1 and "ben" or ("dusman" .. tostring(ent)) end
function entity.get_player_weapon(ent) return 1000 + ent end
function entity.get_classname(ent)
    if ent == 1001 then return W.weapon_class end
    if ent > 1001 and ent < 1100 then return "CWeaponSSG08" end
    return nil
end
local base_get_prop = entity.get_prop
function entity.get_prop(ent, name, idx)
    if ent >= 1000 and ent < 1100 then
        if name == "m_iClip1" then return W.clip end
        if name == "m_flNextPrimaryAttack" then return W.next_attack end
        if name == "m_iItemDefinitionIndex" then return W.item_index or 40 end
        return nil
    end
    if ent ~= 1 and is_en(ent) then
        if name == "m_iHealth" then return (W.ehp and W.ehp[ent]) or 100 end
        if name == "m_fFlags" then return (W.eair and W.eair[ent]) and 0 or 1 end
        if name == "m_vecVelocity" then return W.evel[ent] or 0, 0, 0 end
        if name == "m_flDuckAmount" then return 0 end
        if name == "m_flSimulationTime" then return (W.tick - W.sim_shift[ent]) * W.interval end
        if name == "m_iTeamNum" then return 3 end
        if name == "m_ArmorValue" then return 100 end
        if name == "m_flMaxspeed" then return 230 end
        if name == "m_angEyeAngles" then return 0, (W.eyaw and W.eyaw[ent]) or 180, 0 end
        if name == "m_angEyeAngles[1]" then return (W.eyaw and W.eyaw[ent]) or 180 end
        if name == "m_flLowerBodyYawTarget" then return W.elby[ent] or 180 end
        if name == "m_vecViewOffset[2]" then return 64 end
        if name == "m_flPoseParameter" then return 0.5 end
        return nil
    end
    return base_get_prop(ent, name, idx)
end
-- Mermi izi sayaci (butce olcumu): dusmandan bana giden izler.
local traces_to_me = 0
local base_trace_bullet = client.trace_bullet
function client.trace_bullet(from_ent, x1, y1, z1, x2, y2, z2, skip)
    if from_ent ~= 1 then traces_to_me = traces_to_me + 1 end
    return base_trace_bullet(from_ent, x1, y1, z1, x2, y2, z2, skip)
end
local function wl(ent) return plist.get(ent, "Add to whitelist") end
local function calm(n)
    for _, e in ipairs(NE) do
        W.sees[e], W.sees_ahead[e], W.sim_shift[e], W.evel[e], W.head_dmg[e], W.body_dmg[e] = false, false, 0, 0, 0, 0
    end
    W.speed, W.flags, W.duck, W.lag, W.jump = 0, 1, 0, 12, nil
    tick(n or 80)
end

-- Gosterge okuma: "VIS" yazisinin alfasi (255 = now / any / soon, 90 = kimse gormuyor) ve durum yazisi.
local STATES_UP = { STANDING = true, MOVING = true, PEEK = true, AIR = true, CROUCHING = true, ["SLOW WALK"] = true,
    ["CROUCH MOVE"] = true, ["AIR CROUCH"] = true, FREESTANDING = true, ["FAKE DUCK"] = true }
local function hud()
    for k in pairs(texts) do texts[k] = nil end
    fire("paint")
    local vis, state = nil, nil
    for _, t in ipairs(texts) do
        if t.str == "VIS" then vis = t.a end
        if STATES_UP[t.str] then state = t.str end
    end
    return vis, state
end

-- S0: temel dogrulama (2 dusman): tehdit gorunce VIS 255, gormeyince 90.
set_enemies(2)
calm(40)
do
    local v0, s0 = hud()
    W.sees[2] = true
    tick(2)
    local v1 = hud()
    W.sees[2] = false
    tick(4)
    local v2 = hud()
    log(("INFO S0 VIS alfa: gormuyor %s, tehdit goruyor %s, yine gormuyor %s, durum %s"):format(tostring(v0), tostring(v1), tostring(v2), tostring(s0)))
    check(v0 == 90 and v1 == 255 and v2 == 90, "S0: VIS gostergesi gorus durumunu yansitir (olcum araci calisiyor)")
end

-- S1: tehdit olmayan K dusmani ayni anda hem kafani goruyor hem sahte kayitta (defensive'li peek). Kac tick
-- boyunca whitelist'te (aimbot ona ates edemez) ve VIS kac tick sonra yaniyor. Beklenen (README / kod yorumu:
-- "duelloda / goruluyorken beklenmez"): 0 tick.
local function s1(n)
    set_enemies(n)
    calm(80)
    local worst_wl, worst_vis, sum_wl, sum_vis, cnt = 0, 0, 0, 0, 0
    local tr0, tk0 = traces_to_me, W.tick
    for i = 2, n do              -- K = NE[i] (NE[1] = tehdit)
        local K = NE[i]
        calm(80)
        W.sees[K], W.sim_shift[K] = true, 10
        local wl_ticks, vis_at = 0, nil
        for t = 1, 30 do
            tick(1)
            if wl(K) == true then wl_ticks = wl_ticks + 1 end
            if vis_at == nil and hud() == 255 then vis_at = t end
        end
        vis_at = vis_at or 99
        worst_wl, worst_vis = math.max(worst_wl, wl_ticks), math.max(worst_vis, vis_at)
        sum_wl, sum_vis, cnt = sum_wl + wl_ticks, sum_vis + vis_at, cnt + 1
        W.sees[K], W.sim_shift[K] = false, 0
    end
    -- Karsilastirma: ayni sey tehdidin kendisine (dusman 2).
    calm(80)
    W.sees[2], W.sim_shift[2] = true, 10
    local thr_wl, thr_vis = 0, nil
    for t = 1, 30 do
        tick(1)
        if wl(2) == true then thr_wl = thr_wl + 1 end
        if thr_vis == nil and hud() == 255 then thr_vis = t end
    end
    W.sees[2], W.sim_shift[2] = false, 0
    calm(40)
    log(("INFO S1 n=%2d dusman: tehdit olmayan gorene whitelist tick ort %.1f / en cok %d; fark edilme (VIS) ort %.1f / en gec %d tick | tehdide: whitelist %d tick, VIS %s. tick"):format(
        n, sum_wl / cnt, worst_wl, sum_vis / cnt, worst_vis, thr_wl, tostring(thr_vis)))
    return worst_wl, worst_vis, thr_wl, thr_vis
end
local r = {}
for _, n in ipairs({ 3, 6, 11, 16, 25 }) do
    local a, b, c, d = s1(n)
    r[n] = { wl = a, vis = b, twl = c, tvis = d }
end
check(r[6].wl <= r[6].twl, "S1 (6 dusman): kafani goren tehdit-disi dusman tehditten uzun sure whitelist'te KALMAZ (en cok "
    .. r[6].wl .. " tick; tehdit " .. r[6].twl .. ")")
check(r[11].wl <= r[11].twl, "S1 (11 dusman): kafani goren tehdit-disi dusman tehditten uzun sure whitelist'te KALMAZ (en cok "
    .. r[11].wl .. " tick; tehdit " .. r[11].twl .. ")")
check(r[25].vis <= 4, "S1 (25 dusman): yeni goren dusman en gec 4 tick'te fark edilir (en gec " .. r[25].vis .. ". tick)")

-- S2: tehdit degisimi. Dusman 2 tehdit ve kafani 40 tick'tir goruyor. Sonra GameSense tehdidi 3'e gecer (3 gormuyor);
-- 2 hala goruyor ve ayni anda sahte kayda girer. Beklenen: 2 "goruyor" sayilmaya devam eder (whitelist 0 tick,
-- VIS sonmez). Kod: exposure.now hangi dusmana ait oldugunu tutmuyor; 2 sirasi gelene kadar "gormuyor".
local function s2(n)
    set_enemies(n)
    calm(80)
    W.sees[2] = true
    tick(40)
    local v_before = hud()
    W.threat, W.sim_shift[2] = 3, 10
    local wl_ticks, dark = 0, 0
    for t = 1, 30 do
        tick(1)
        if wl(2) == true then wl_ticks = wl_ticks + 1 end
        if hud() ~= 255 then dark = dark + 1 end
    end
    W.sees[2], W.sim_shift[2], W.threat = false, 0, 2
    calm(40)
    log(("INFO S2 n=%2d: tehdit 2 -> 3 gecince (2 hala goruyor): 2 whitelist'te %d tick, VIS sonuk %d tick (once %s)"):format(
        n, wl_ticks, dark, tostring(v_before)))
    return wl_ticks, dark
end
local s2r = {}
for _, n in ipairs({ 3, 6, 11 }) do
    local a, b = s2(n)
    s2r[n] = { wl = a, dark = b }
end
check(s2r[6].wl == 0 and s2r[6].dark == 0, "S2 (6 dusman): tehdit degisince hala goren eski tehdit unutulmaz (whitelist "
    .. s2r[6].wl .. " tick, VIS sonuk " .. s2r[6].dark .. " tick)")
check(s2r[11].wl == 0 and s2r[11].dark == 0, "S2 (11 dusman): tehdit degisince hala goren eski tehdit unutulmaz (whitelist "
    .. s2r[11].wl .. " tick, VIS sonuk " .. s2r[11].dark .. " tick)")

-- S3: surekli goren tehdit-disi dusman, cok dusman: OTHER_HOLD (12 tick) ziyaret araligindan kisa -> "any" yanip soner.
-- 200 tick boyunca K kesintisiz goruyor; VIS'in sonuk oldugu tick sayisi (beklenen 0, ilk fark edilme haric).
local function s3(n)
    set_enemies(n)
    calm(80)
    local K = NE[#NE]
    W.sees[K] = true
    tick(30) -- ilk fark edilme gecsin
    local dark, runs, prev = 0, 0, true
    for t = 1, 200 do
        tick(1)
        local lit = hud() == 255
        if not lit then
            dark = dark + 1
            if prev then runs = runs + 1 end
        end
        prev = lit
    end
    W.sees[K] = false
    calm(40)
    log(("INFO S3 n=%2d: kesintisiz goren tehdit-disi dusman, 200 tick: VIS sonuk %d tick, %d ayri kesinti"):format(n, dark, runs))
    return dark, runs
end
local s3r = {}
for _, n in ipairs({ 11, 15, 16, 20, 25 }) do
    local a, b = s3(n)
    s3r[n] = { dark = a, runs = b }
end
check(s3r[11].dark == 0, "S3 (11 dusman): kesintisiz goren dusmanda gorus kesilmez (sonuk " .. s3r[11].dark .. " tick)")
check(s3r[16].dark == 0, "S3 (16 dusman): kesintisiz goren dusmanda gorus kesilmez (sonuk " .. s3r[16].dark .. " tick, "
    .. s3r[16].runs .. " kesinti)")
check(s3r[25].dark == 0, "S3 (25 dusman): kesintisiz goren dusmanda gorus kesilmez (sonuk " .. s3r[25].dark .. " tick, "
    .. s3r[25].runs .. " kesinti)")

-- S4: olcum. Tehdit-disi K, d tick'tir kesintisiz goruyor; sonra vuruyor. "vuruldun" satiri "gordu" demeli.
local function s4(n, d)
    set_enemies(n)
    local miss, zero, total = 0, 0, 0
    for i = 2, n do
        local K = NE[i]
        calm(80)
        W.sees[K] = true
        tick(d)
        local from = #prints + 1
        fire("player_hurt", { userid = 1, attacker = K, dmg_health = 30, hitgroup = 3, weapon = "ssg08" })
        local ln = printed("vuruldun:", from)
        total = total + 1
        if ln ~= nil and ln:find("gormedi (iz: su an goruyor)", 1, true) ~= nil then miss = miss + 1 end
        if ln ~= nil and ln:find("gordu 0.00s", 1, true) ~= nil then zero = zero + 1 end
        W.sees[K] = false
        tick(100)
    end
    log(("INFO S4 n=%2d, %d tick'tir goren tehdit-disi dusman vurunca: %d / %d 'gormedi (iz: su an goruyor)', %d / %d 'gordu 0.00s'"):format(
        n, d, miss, total, zero, total))
    return miss, zero, total
end
local m6, z6, t6 = s4(6, 4)
local m11, z11, t11 = s4(11, 6)
check(m6 == 0, "S4 (6 dusman): 4 tick'tir goren dusman 'gormedi' yazilmaz (" .. m6 .. " / " .. t6 .. ")")
check(m11 == 0, "S4 (11 dusman): 6 tick'tir goren dusman 'gormedi' yazilmaz (" .. m11 .. " / " .. t11 .. ")")

errs = errors_since(1)
check(#errs == 0, "hic hata satiri yok" .. (#errs > 0 and (": " .. errs[1]) or ""))
log(fails == 0 and "ALL PASSED" or ("FAILED " .. fails))
return out
