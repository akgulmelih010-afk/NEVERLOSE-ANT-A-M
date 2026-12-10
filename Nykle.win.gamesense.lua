--[[
    Nykle.win lua V1.0.x  |  GameSense edition  |  GameSense (CS:GO) icin HvH anti-aim, exploit ve resolver lua'si

    Neverlose surumunun (Nykle.win.lua V1.0) butun ozelliklerinin GameSense API'sine tasinmis hali.
    Kurar kurmaz calisir: butun varsayilanlar ayarlanmis halde gelir ("Always use recommended
    settings" acik kaldikca en iyi bilinen degerler korunur). Menu: AA sekmesi > Anti-aimbot angles.

    Neverlose surumunden farklar (GameSense API'sinin izin verdigi kadar, bkz. README.md "GameSense edition"):
      - GameSense'te AA'nin "hidden" (defensive) acilari icin API yok: defensive penceresi tickbase'den
        anlasilir ve o tick'lerde pitch / yaw menu ayarlari degistirilir (topluluk lua'larinin yontemi).
      - Teleport: cmd.discharge_pending (Neverlose'da rage.exploit:force_teleport).
      - DT sarji icin API yok: tickbase ile tick sayisi arasindaki farktan tahmin edilir.
      - Safe recharge: GameSense'te sarji bekletme API'si yok; DT kisa sure kapatilarak sarj ertelenir.
      - Resolver: safe point ve body aim kararlari oyuncu listesinden (plist) DUSMAN BASINA verilir
        (Neverlose'da hepsi tek ayardi). GameSense'e ozel ek: NYKLE Resolver 2.5'in "body yaw
        hipotezleri" (Force body yaw): Force safe point'in de cozemedigi dusmanda sirayla +58 / -58 /
        0 / +29 / -29 denenir, kafa isabeti alan aci tutulur.
      - Rage ayarlari GameSense'te silah grubuna gore ayri ("Weapon type"): sniper'da Min. damage
        sadece o silahin grubu seciliyken degistirilir, silah degisince eski grubun degeri geri yazilir.
      - Kapatinca / config kaydederken GameSense ayarlarinin hepsi senin degerlerine geri doner.
      - Ek: Misc sekmesinde NYKLE Yaw'daki animasyonlu "Nykle.win" clan tag'i ve trash talk (NYKLE Yaw'daki
        cumlelerin Ingilizcesi; oldurunce / olunce / sadece headshot, olasilik, tum chat / takim chati,
        gecikme ayarlanir). Clan tag varsayilan acik; trash talk V1.0.48'den beri kapali.

    Kurulum, ayarlar ve degisiklikler icin README.md "GameSense edition" bolumune bak.
    Dosya adi Nykle_win_gamesense.lua kalmali: GameSense script adindaki fazladan noktalari dosya yolu
    gibi okuyabiliyor (lua acilmaz), o yuzden ad alt cizgili.
]]

-- Log kaydi (V1.0.10): konsola yazilan her satir saatiyle hafizada da tutulur. Home > Console'daki
-- dugmeler hepsini panoya kopyalar ya da konsola yeniden yazar. Ayrica nykle_log.txt'ye (CS:GO klasoru)
-- round basinda, harita degisince, her 5 dakikada ve kapanista yazilir; onceki oturumlarin loglari
-- dosyada kalir ("Clear saved logs" ile silinir). Sadece bu lua'nin satirlari tutulur.
-- V1.0.35 (istek: "loglar ekranin ustunde gozukmesin, consolda yazsin, metin belgesine yazilsin"): quiet acikken
-- satirlar client.color_log ile sadece konsola yazilir (GameSense'in print'i ekranin sol ustune de dusuyordu) ve
-- dosyaya dakikada bir yazilir (5 dk'ydi; oyun cokerse daha az kayip).
local nlog = { print = print, lines = {}, cap = 12000, trim = 1000, file = "nykle_log.txt", old = "",
    old_cap = 1000000, dirty = false, saved = -1000, save_every = 60, count = 0, quiet = true }

-- Konsola yaz: quiet acikken ve client.color_log varsa sadece konsola (gri), yoksa GameSense print'i.
nlog.raw = function(...)
    if nlog.quiet then
        local parts = {}
        for i = 1, select("#", ...) do
            parts[i] = tostring((select(i, ...)))
        end
        local ok_c, color_log = pcall(function() return client.color_log end)
        if ok_c and type(color_log) == "function" and pcall(color_log, 210, 210, 210, table.concat(parts, " ")) then
            return
        end
    end
    return nlog.print(...)
end

nlog.stamp = function()
    local ok, h, m, s = pcall(client.system_time)
    if ok and type(h) == "number" and type(m) == "number" and type(s) == "number" then
        return ("%02d:%02d:%02d"):format(h, m, s)
    end
    local ok_rt, t = pcall(globals.realtime)
    return (ok_rt and type(t) == "number") and ("%.1f"):format(t) or "--"
end

nlog.push = function(line)
    local lines = nlog.lines
    lines[#lines + 1] = nlog.stamp() .. " " .. line
    nlog.count = nlog.count + 1
    if #lines > nlog.cap + nlog.trim then
        local keep = {}
        for i = #lines - nlog.cap + 1, #lines do
            keep[#keep + 1] = lines[i]
        end
        nlog.lines = keep
    end
    nlog.dirty = true
end

-- all: onceki oturumlarin (dosyadaki) loglari da.
nlog.text = function(all)
    local body = table.concat(nlog.lines, "\n")
    if all and nlog.old ~= "" then
        return nlog.old .. "\n" .. body
    end
    return body
end

-- GameSense readfile / writefile (CS:GO klasorune gore yol). Yoksa ya da hata verirse dosya yazilmaz.
nlog.load_old = function()
    local _, read = pcall(function() return readfile end)
    if type(read) ~= "function" then
        return
    end
    local ok, text = pcall(read, nlog.file)
    if not ok or type(text) ~= "string" or text == "" then
        return
    end
    if #text > nlog.old_cap then
        text = text:sub(#text - nlog.old_cap + 1)
        text = text:gsub("^[^\n]*\n", "", 1)
    end
    nlog.old = text:gsub("\n+$", "")
end

nlog.save = function()
    local _, write = pcall(function() return writefile end)
    local ok_rt, now = pcall(globals.realtime)
    if ok_rt and type(now) == "number" then
        nlog.saved = now
    end
    if type(write) ~= "function" then
        return false
    end
    local ok = pcall(write, nlog.file, nlog.text(true) .. "\n")
    if ok then
        nlog.dirty = false
    end
    nlog.want = false
    return ok
end

-- Panoya kopyalama: CS:GO'nun VGUI_System010 arayuzu (SetClipboardText, sanal tablo 9; GameSense'in
-- clipboard kutuphanesiyle ayni). Olmazsa false ve sebep (V1.0.19: V1.0.17 logunda 17 kez "kopyalanamadi",
-- sebebi yazmiyordu).
nlog.clipboard = function(text)
    local _, create = pcall(function() return client.create_interface end)
    if type(create) ~= "function" then
        return false, "client.create_interface yok"
    end
    local ok_ffi, ffi = pcall(require, "ffi")
    if not ok_ffi or type(ffi) ~= "table" then
        return false, "FFI yok: GameSense'te Allow unsafe scripts kapali"
    end
    local ok, done = pcall(function()
        local iface = create("vgui2.dll", "VGUI_System010")
        if iface == nil then
            return "VGUI_System010 arayuzu bulunamadi"
        end
        local vt = ffi.cast("void***", iface)
        local set_text = ffi.cast("void(__thiscall*)(void*, const char*, int)", vt[0][9])
        set_text(vt, text, #text)
        return true
    end)
    if ok and done == true then
        return true
    end
    return false, ok and tostring(done) or ("hata: " .. tostring(done))
end

-- Bu oturumun butun satirlari konsola (dogrudan; tekrar kayda girmez). V1.0.19: 10 sn icinde tekrar
-- basilirsa yazilmaz (V1.0.17 logunda Copy all logs 2 sn'de 13 kez basildi; her biri 4300 satiri yeniden
-- konsola yaziyordu). Donus: yazildi mi.
nlog.dumped = -1000
nlog.dump = function()
    local ok_rt, now = pcall(globals.realtime)
    now = (ok_rt and type(now) == "number") and now or nil
    if now ~= nil and now >= nlog.dumped and now - nlog.dumped < 10 then
        nlog.raw(("[Nykle.win] loglar %.0f sn once konsola yazildi (yukari kaydir); tekrar yazmak icin 10 sn bekle"):format(
            now - nlog.dumped))
        return false
    end
    nlog.dumped = now or nlog.dumped
    local lines = nlog.lines
    nlog.raw(("[Nykle.win] ===== tum loglar: %d satir (bu oturum) ====="):format(#lines))
    for _, line in ipairs(lines) do
        nlog.raw(line)
    end
    nlog.raw("[Nykle.win] ===== loglarin sonu =====")
    return true
end

nlog.load_old()

-- Lua'nin butun print'leri buradan gecer: konsola yazilir ve kayda girer.
local function print(...)
    local parts = {}
    for i = 1, select("#", ...) do
        parts[i] = tostring((select(i, ...)))
    end
    pcall(nlog.push, table.concat(parts, " "))
    return nlog.raw(...)
end

-- Butun script tek fonksiyonda calisir: yuklenirken hata olursa en alttaki xpcall hatayi satir numarasi
-- ile konsola yazar (girinti yok; govde dosyanin sonuna kadar surer).
local function nykle_main()

local SCRIPT = "Nykle.win"
-- Her guncellemede artar; yuklenince konsola yazilir ki hangi surumun calistigi belli olsun.
local VERSION = "1.0.110"
-- V1.0.41 (istek): log dosyasi her yeni surumde sifirdan baslar; dosyada bu surumun yukleme satiri yoksa eski
-- oturumlar atilir (karisik olmasin).
-- V1.0.55: hangi surumun dosyasi oldugu veritabaninda da tutulur (uzun bir oturumda yukleme satiri 1 MB / 13000 satir
-- kirpmasiyla dosyadan dusebiliyor, o zaman bir sonraki yuklemede en uzun oturum siliniyordu). Kayit yoksa eski kural.
nlog.ok_v, nlog.ver = pcall(database.read, "nykle_win_gs_logver")
if nlog.old ~= "" and ((nlog.ok_v and type(nlog.ver) == "string" and nlog.ver ~= VERSION)
    or ((not nlog.ok_v or nlog.ver == nil) and not nlog.old:find(("] V%s (GameSense edition) yuklendi"):format(VERSION), 1, true))) then
    nlog.old, nlog.dirty = "", true
end
pcall(database.write, "nykle_win_gs_logver", VERSION)
local DEG = "\194\176"

local floor, max, min, sqrt, huge, random, abs = math.floor, math.max, math.min, math.sqrt, math.huge, math.random, math.abs
local atan2 = math.atan2 or math.atan

-------------------------------------------------------------------------------
-- Guvenli API erisimi
-------------------------------------------------------------------------------

local function finite(v)
    return type(v) == "number" and v == v and v > -huge and v < huge
end

-- Sabitler (LuaJIT'te ana govdede en fazla 200 yerel degisken olabildigi icin tek tabloda).
local K = {
    EXPOSE_EVERY = 2,        -- tick; iz cizmek ucuz degil, her tick gerekmez
    LOOKAHEAD = 0.2,         -- saniye; bu kadar sonra nerede olacagina da bakilir
    PEEK_HOLD = 8,           -- tick; gorus kesilince Peek'te bu kadar daha kalinir
    GRAVITY = 800,           -- sv_gravity
    JUMP_SPEED = 301.99,     -- ziplama hizi
    OTHER_HOLD = 12,         -- tick; tehdit disindaki bir dusmanin gorusu bu kadar gecerli
    BRUTE_RADIUS = 40,       -- birim; kafanin bu kadar yakinindan gecen mermi anti-brute'u ilerletir
    BRUTE_DEBOUNCE = 0.1,    -- sn; ayni dusmanin bu kadar icindeki ikinci mermisi ayni atis sayilir
    MISS_WINDOW = 0.15,      -- sn; kafanin yanindan gecen mermiden sonra hasar gelmezse iska
    MEMORY_LIMIT = 64,       -- hatirlanan en fazla oyuncu
    RESOLVER_WINDOW = 4,     -- son kac resolver sonucu seviyeyi belirler
    AIM_TARGET_HOLD = 1.5,   -- sn; aimbot'un son hedefi bu kadar resolver hedefi sayilir
    SHOT_MEMORY = 5,         -- sn; sonucu gelmeyen atis kaydi
    FORCE_STALL = 0.5,       -- sn; Force safe point / body aim ates engelliyorsa Prefer'e inilir
    RECHARGE_HOLD_MAX = 0.5, -- sn; Safe recharge en fazla bu kadar bekletir (V1.0.22: 1.2'ydi)
    RECHARGE_MOVE_SPEED = 100, -- birim/sn; bundan hizli yururken Safe recharge beklemez (V1.0.22)
    DT_SHOT_GRACE = 1.0,     -- sn; atistan sonra DT istatistigi sayilmaz
    DT_PAIR_MIN = 60,        -- hasar; DT ciftinin oldurucu sayilmasi icin tek govde mermisinin en azi (V1.0.26)
    MOVETYPE_LADDER = 9,
}

-- V1.0.109 (log denetimi): try() hatalari sessizdi. Sayi ve pencerenin ilk hatasi "dbg yuk" satirina yazilir
-- (bkz. K.perf.report), satirdan sonra sifirlanir.
K.tries = { fail = 0, first = nil }

-- pcall'li cagri: hata verirse nil doner (en fazla 4 deger).
local function try(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    local ok, a, b, c, d = pcall(fn, ...)
    if ok then
        return a, b, c, d
    end
    local t = K.tries
    t.fail = t.fail + 1
    if t.first == nil then
        t.first = tostring(a)
    end
    return nil
end

-- Deney motoru (V1.0.81): can basina A / B. Bir aday bir ya da birkac menu salterinin baska degeridir; B canlarinda
-- Element:get o salter icin "over"daki degeri dondurur (menudeki deger ve config degismez). V1.0.90: on kulvar ayni
-- anda calisir (her biri ayri bir alt sistem); kollar ikiser canlik bloklarda, kulvarlar birbirine dik dizilerle
-- doner (bkz. xp.arm_of), boylece birbirlerinin olcusune karismazlar. Geri kalani asagida (bkz. "Deney motoru").
K.xp = { key = "nykle_win_gs_xp", over = {}, life = 0, count = 0, s = {}, cur = {}, lifec = nil, bad = {} }

-- V1.0.91 (kullanici: "oyun donuyo fight esnasinda"; ekran goruntusunde fps 17): yuk olcumu. Her olay fonksiyonunun
-- suresi client.timestamp (ms) ile olculur: ad basina toplam ms, en uzun cagri, 8 ms ustu cagri sayisi; ayrica iki
-- kare arasinda lua'nin harcadigi toplam ve en agir cagri (bkz. K.perf.frame_end). Zaman damgasi tam ms oldugu icin
-- kisa cagrilarin cogu 0 okunur; toplam yine yansizdir (1 ms sinirini gecen cagri orani = ortalama sure). Round
-- sonunda "dbg yuk" satiri, 100 ms'den uzun karede "dbg takilma" satiri yazilir: donmanin lua'dan mi (hangi
-- parcasindan) yoksa oyundan / sunucudan mi geldigi logdan okunur.
K.perf = { t = {}, order = {}, frame = 0, frame_top = 0, frame_name = nil, stamp = nil, s = {},
    SECTIONS = { "hazirlik", "dusman kaydi", "gorus", "hareket", "resolver", "ai peek", "aa" } }
-- V1.0.94: setup_command'in ic bolumleri (ana tick isi; V1.0.93 logunda lua suresinin %60-70'i). Kullanim:
-- local t = K.perf.sec(nil, nil) ... t = K.perf.sec("bolum", t). Zaman damgasi yoksa hicbir sey yapmaz.
K.perf.sec = function(name, t0)
    local stamp = K.perf.stamp
    if stamp == nil then
        return nil
    end
    local now = stamp()
    if name ~= nil and t0 ~= nil and now > t0 then
        K.perf.s[name] = (K.perf.s[name] or 0) + (now - t0)
    end
    return now
end
-- V1.0.94 (V1.0.93 logu, ilk gercek yuk olcumu: canliyken lua toplam surenin %7-10'u, setup_command tick basina ~1.1
-- ms; sahte API'de tick basina 760 API cagrisi (5 rakip) / 1800 (25 rakip), yarisindan cogu ayni degerin ayni olay
-- cagrisi icinde yeniden okunmasi: tickcount 80-240, realtime 68-148, menu salterleri (Adaptive resolver tek basina
-- 26-126), m_fFlags / m_flDuckAmount / m_vecVelocity, Steam ID 23-103): olay cagrisi ici onbellek.
-- Kural: deger sadece AYNI olay cagrisinin icinde (protect ile sarili tek bir cagri; live = o cagrinin numarasi)
-- yeniden kullanilir; o surede oyun durumu ve menu degismez. Cagri bitince live nil olur: menu geri cagrilari,
-- dugmeler, yukleme ve gecikmeli cagrilar her zaman taze okur. Kendi yazdigimiz menu ogesi yazildigi an tazelenir
-- (Element:set). Steam ID oyuncu slotu basina ~2000 cagri (1-2 sn) tutulur.
-- Konum vektorleri (origin, goz, hitbox, hiz) de ayni cagri icinde ayni tabloyu dondurur: kod bu tablolari hicbir
-- yerde degistirmez (denetlendi), saklayanlar o anin kopyasini tutmus olur. GameSense'in kendi ayarlari (get) bizim
-- yazdigimiz her degerde (w sayaci) yeniden okunur; oyuncu listesi alani yazildigi an tazelenir.
K.c = { live = nil, gen = 0, w = 0, pg = {}, pa = {}, pb = {}, pc = {}, alive = {}, alive_g = {}, dorm = {}, dorm_g = {},
    wc = {}, wc_g = {}, pid = {}, pid_g = {}, og = {}, ov = {}, eg = {}, ev = {}, vg = {}, vv = {}, hg = {}, hv = {},
    ng = {}, nw = {}, nv = {}, plg = {}, plv = {} }
do
    local ok, now = pcall(function() return client.timestamp() end)
    if ok and type(now) == "number" then
        K.perf.stamp = client.timestamp
    end
end

-- Bir olay fonksiyonu hata verirse script sessizce durmasin ve konsol dolmasin: hata bir kez
-- yazilir, sonraki olaylarda yine calisir.
local protect
do
    local handler_errors = {}
    local perf = K.perf
    protect = function(name, fn)
        local rec = perf.t[name]
        if rec == nil then
            rec = { ms = 0, max = 0, slow = 0 }
            perf.t[name] = rec
            perf.order[#perf.order + 1] = name
        end
        return function(...)
            -- Olay cagrisi ici onbellek (bkz. K.c): bu cagrinin numarasi; ic ice cagrida distaki geri gelir.
            local C = K.c
            local outer = C.live
            C.gen = C.gen + 1
            C.live = C.gen
            local stamp = perf.stamp
            local t0 = stamp ~= nil and stamp() or nil
            local ok, err = pcall(fn, ...)
            C.live = outer
            if t0 ~= nil then
                local dt = stamp() - t0
                if dt > 0 then
                    rec.ms = rec.ms + dt
                    if dt > rec.max then
                        rec.max = dt
                    end
                    if dt >= 8 then
                        rec.slow = rec.slow + 1
                    end
                    perf.frame = perf.frame + dt
                    if dt > perf.frame_top then
                        perf.frame_top, perf.frame_name = dt, name
                    end
                end
            end
            if not ok and not handler_errors[name] then
                handler_errors[name] = true
                print(("[%s] %s hata verdi: %s"):format(SCRIPT, name, tostring(err)))
            end
            if ok then
                return err
            end
        end
    end
end

-- Olay kaydi: bir olay kaydedilemezse script yuklenmeyi birakmaz, konsola hangisi oldugu yazilir.
local function listen(name, fn)
    local ok, err = pcall(client.set_event_callback, name, fn)
    if not ok then
        print(("[%s] %s olayi kaydedilemedi: %s"):format(SCRIPT, name, tostring(err)))
    end
    return ok
end

-- GameSense'te globals fonksiyondur (Neverlose'da alan).
-- V1.0.94: ayni olay cagrisi icinde bir kez okunur (bkz. K.c).
local function tickcount()
    local C = K.c
    local live = C.live
    if live ~= nil and C.tick_g == live then
        return C.tick
    end
    local v = try(globals.tickcount)
    v = finite(v) and v or 0
    if live ~= nil then
        C.tick_g, C.tick = live, v
    end
    return v
end

local function realtime()
    local C = K.c
    local live = C.live
    if live ~= nil and C.rt_g == live then
        return C.rt
    end
    local v = try(globals.realtime)
    v = finite(v) and v or 0
    if live ~= nil then
        C.rt_g, C.rt = live, v
    end
    return v
end

local function curtime()
    local C = K.c
    local live = C.live
    if live ~= nil and C.ct_g == live then
        return C.ct
    end
    local v = try(globals.curtime)
    v = finite(v) and v or 0
    if live ~= nil then
        C.ct_g, C.ct = live, v
    end
    return v
end

local function frametime()
    local v = try(globals.frametime)
    return finite(v) and v or 0.016
end

local function tick_interval()
    local C = K.c
    local live = C.live
    if live ~= nil and C.ti_g == live then
        return C.ti
    end
    local v = try(globals.tickinterval)
    v = finite(v) and v > 0 and v or 1 / 64
    if live ~= nil then
        C.ti_g, C.ti = live, v
    end
    return v
end

local function vector(x, y, z)
    return { x = x or 0, y = y or 0, z = z or 0 }
end

-- V1.0.94: dizi indeksi verilmeyen prop'lar ayni olay cagrisi icinde bir kez okunur (bkz. K.c). Uc donus degeri de
-- saklanir (vektorler, acilar).
local function prop(ent, name, index)
    if ent == nil then
        return nil
    end
    local C = K.c
    local live = C.live
    if live == nil or index ~= nil or name == nil then
        local ok, a, b, c = pcall(entity.get_prop, ent, name, index)
        if ok then
            return a, b, c
        end
        return nil
    end
    local g = C.pg[ent]
    if g == nil then
        g = {}
        C.pg[ent], C.pa[ent], C.pb[ent], C.pc[ent] = g, {}, {}, {}
    end
    if g[name] == live then
        return C.pa[ent][name], C.pb[ent][name], C.pc[ent][name]
    end
    local ok, a, b, c = pcall(entity.get_prop, ent, name)
    if not ok then
        a, b, c = nil, nil, nil
    end
    g[name] = live
    C.pa[ent][name], C.pb[ent][name], C.pc[ent][name] = a, b, c
    return a, b, c
end

local function local_player()
    local C = K.c
    local live = C.live
    if live ~= nil and C.me_g == live then
        return C.me
    end
    local me = try(entity.get_local_player)
    if not (finite(me) and me > 0) then
        me = nil
    end
    if live ~= nil then
        C.me_g, C.me = live, me
    end
    return me
end

local function alive(ent)
    if ent == nil then
        return false
    end
    local C = K.c
    local live = C.live
    if live ~= nil and C.alive_g[ent] == live then
        return C.alive[ent]
    end
    local v = try(entity.is_alive, ent) == true
    if live ~= nil then
        C.alive_g[ent], C.alive[ent] = live, v
    end
    return v
end

local function dormant(ent)
    if ent == nil then
        return false
    end
    local C = K.c
    local live = C.live
    if live ~= nil and C.dorm_g[ent] == live then
        return C.dorm[ent]
    end
    local v = try(entity.is_dormant, ent) == true
    if live ~= nil then
        C.dorm_g[ent], C.dorm[ent] = live, v
    end
    return v
end

local function is_enemy(ent)
    return ent ~= nil and try(entity.is_enemy, ent) == true
end

local function player_name(ent)
    local name = ent ~= nil and try(entity.get_player_name, ent) or nil
    if type(name) == "string" and name ~= "" then
        return name
    end
    return "?"
end

local function origin_of(ent)
    if ent == nil then
        return nil
    end
    local C = K.c
    local live = C.live
    if live ~= nil and C.og[ent] == live then
        return C.ov[ent]
    end
    local out = nil
    local x, y, z = try(entity.get_origin, ent)
    if finite(x) and finite(y) and finite(z) then
        out = vector(x, y, z)
    else
        x, y, z = prop(ent, "m_vecOrigin")
        if finite(x) and finite(y) and finite(z) then
            out = vector(x, y, z)
        end
    end
    if live ~= nil then
        C.og[ent], C.ov[ent] = live, out
    end
    return out
end

local function hitbox_of(ent, hitbox)
    if ent == nil then
        return nil
    end
    local C = K.c
    local live = C.live
    local g = nil
    if live ~= nil and hitbox ~= nil then
        g = C.hg[ent]
        if g == nil then
            g = {}
            C.hg[ent], C.hv[ent] = g, {}
        end
        if g[hitbox] == live then
            return C.hv[ent][hitbox]
        end
    end
    local out = nil
    local x, y, z = try(entity.hitbox_position, ent, hitbox)
    if finite(x) and finite(y) and finite(z) and (x ~= 0 or y ~= 0 or z ~= 0) then
        out = vector(x, y, z)
    end
    if g ~= nil then
        g[hitbox] = live
        C.hv[ent][hitbox] = out
    end
    return out
end

local function velocity_of(ent)
    local C = K.c
    local live = C.live
    if live ~= nil and ent ~= nil and C.vg[ent] == live then
        return C.vv[ent]
    end
    local x, y, z = prop(ent, "m_vecVelocity")
    local out = vector(finite(x) and x or 0, finite(y) and y or 0, finite(z) and z or 0)
    if live ~= nil and ent ~= nil then
        C.vg[ent], C.vv[ent] = live, out
    end
    return out
end

local function speed2d(ent)
    local v = velocity_of(ent)
    return sqrt(v.x * v.x + v.y * v.y)
end

local function on_ground(ent)
    local flags = prop(ent, "m_fFlags")
    return bit.band(finite(flags) and flags or 0, 1) ~= 0
end

-- Goz konumu: kendi icin client.eye_position, dusman icin origin + m_vecViewOffset[2].
local function eye_of(ent)
    if ent == nil then
        return nil
    end
    local C = K.c
    local live = C.live
    if live ~= nil and C.eg[ent] == live then
        return C.ev[ent]
    end
    local out = nil
    if ent == local_player() then
        local x, y, z = try(client.eye_position)
        if finite(x) and finite(y) and finite(z) then
            out = vector(x, y, z)
        end
    end
    if out == nil then
        local base = origin_of(ent)
        if base ~= nil then
            local offset = prop(ent, "m_vecViewOffset[2]")
            if not finite(offset) or offset <= 0 then
                offset = 64
            end
            out = vector(base.x, base.y, base.z + offset)
        end
    end
    if live ~= nil then
        C.eg[ent], C.ev[ent] = live, out
    end
    return out
end

local function weapon_of(ent)
    local weapon = ent ~= nil and try(entity.get_player_weapon, ent) or nil
    if finite(weapon) and weapon > 0 then
        return weapon
    end
    return nil
end

-- Mermi izi (client.trace_bullet): from_ent'in silahiyla from -> to. Hasar (yoksa nil). target
-- verilirse yol uzerinde baska bir oyuncuya carpan iz sayilmaz.
local trace_available = type(client.trace_bullet) == "function"
local function bullet_damage(from_ent, from, to, target)
    if not trace_available or from_ent == nil or from == nil or to == nil then
        return nil
    end
    local ok, hit, damage = pcall(client.trace_bullet, from_ent, from.x, from.y, from.z, to.x, to.y, to.z)
    if not ok or not finite(damage) then
        return nil
    end
    if target ~= nil and finite(hit) and hit > 0 and hit ~= target then
        return 0
    end
    return damage
end

-- Duz cizgi izi (client.trace_line): fraction (0-1), carpilan entity.
local function trace_line(skip, from, to)
    local ok, fraction, hit = pcall(client.trace_line, skip or -1, from.x, from.y, from.z, to.x, to.y, to.z)
    if ok and finite(fraction) then
        return fraction, hit
    end
    return nil
end

-------------------------------------------------------------------------------
-- GameSense menu referanslari
-------------------------------------------------------------------------------

local refs = {}
do
    -- Bulunamayan bir menu yolu script'i cokertmesin, sadece konsola yazilsin. Birden fazla yol verilirse
    -- sirayla denenir (GameSense surumune gore bazi ayarlar RAGE > Aimbot / Other'da).
    local function find(paths, quiet)
        for _, path in ipairs(paths) do
            local ok, a, b, c = pcall(ui.reference, path[1], path[2], path[3])
            if ok and a ~= nil then
                return a, b, c
            end
        end
        if not quiet then
            print(("[%s] menude bulunamadi: %s"):format(SCRIPT, table.concat(paths[1], " > ")))
        end
        return nil
    end

    refs.aa_enabled = find({ { "AA", "Anti-aimbot angles", "Enabled" } })
    -- V1.0.85 hizli sarj (bkz. resolver.fast_charge): aimbot'un ana salteri.
    refs.rage_enabled = find({ { "RAGE", "Aimbot", "Enabled" } }, true)
    refs.pitch, refs.pitch_value = find({ { "AA", "Anti-aimbot angles", "Pitch" } })
    refs.yaw_base = find({ { "AA", "Anti-aimbot angles", "Yaw base" } })
    refs.yaw, refs.yaw_offset = find({ { "AA", "Anti-aimbot angles", "Yaw" } })
    refs.yaw_jitter, refs.jitter_offset = find({ { "AA", "Anti-aimbot angles", "Yaw jitter" } })
    refs.body_yaw, refs.body_value = find({ { "AA", "Anti-aimbot angles", "Body yaw" } })
    refs.body_fs = find({ { "AA", "Anti-aimbot angles", "Freestanding body yaw" } })
    refs.edge_yaw = find({ { "AA", "Anti-aimbot angles", "Edge yaw" } }, true)
    refs.freestanding, refs.freestanding_key = find({ { "AA", "Anti-aimbot angles", "Freestanding" } })
    refs.slowwalk, refs.slowwalk_key = find({ { "AA", "Other", "Slow motion" } })
    refs.hideshots, refs.hideshots_key = find({ { "AA", "Other", "On shot anti-aim" } })
    refs.doubletap, refs.doubletap_key = find({ { "RAGE", "Aimbot", "Double tap" }, { "RAGE", "Other", "Double tap" } })
    refs.dt_fakelag = find({ { "RAGE", "Aimbot", "Double tap fake lag limit" }, { "RAGE", "Other", "Double tap fake lag limit" } }, true)
    refs.fakeduck = find({ { "RAGE", "Other", "Duck peek assist" } })
    refs.peek_assist, refs.peek_assist_key = find({ { "RAGE", "Other", "Quick peek assist" } })
    -- V1.0.35 AFK: otomatik ates / durbun (yoksa atlanir).
    refs.auto_fire = find({ { "RAGE", "Aimbot", "Automatic fire" } }, true)
    refs.auto_scope = find({ { "RAGE", "Aimbot", "Automatic scope" } }, true)
    refs.prefer_safe = find({ { "RAGE", "Aimbot", "Prefer safe point" } })
    refs.force_safe = find({ { "RAGE", "Aimbot", "Force safe point" } }, true)
    refs.force_body = find({ { "RAGE", "Aimbot", "Force body aim" } }, true)
    refs.min_damage = find({ { "RAGE", "Aimbot", "Minimum damage" } })
    refs.md_override, refs.md_override_key, refs.md_override_value = find({ { "RAGE", "Aimbot", "Minimum damage override" } }, true)
    -- V1.0.27: havada sniper icin isabet sansi (abyss lua'sinin durum basina hit chance'i).
    refs.hit_chance = find({ { "RAGE", "Aimbot", "Minimum hit chance" } }, true)
    refs.weapon_type = find({ { "RAGE", "Weapon type", "Weapon type" } }, true)
    refs.maxshift = find({ { "MISC", "Settings", "sv_maxusrcmdprocessticks2" } }, true)
    refs.roll = find({ { "AA", "Anti-aimbot angles", "Roll" } }, true)
    refs.clantag_spammer = find({ { "MISC", "Miscellaneous", "Clan tag spammer" } }, true)
    -- V1.0.18: jump scout (yerinde ziplarken Air strafe kapatilir).
    refs.air_strafe = find({ { "MISC", "Movement", "Air strafe" } }, true)
    -- V1.0.66: ping spike ve quick stop (secenekler Quick stop'un ucuncu ogesi).
    refs.ping_spike, refs.ping_spike_key, refs.ping_spike_ms = find({ { "MISC", "Miscellaneous", "Ping spike" } }, true)
    refs.quick_stop, refs.quick_stop_key, refs.quick_stop_opts = find({ { "RAGE", "Other", "Quick stop" },
        { "RAGE", "Aimbot", "Quick stop" } }, true)
    -- V1.0.103: kafa / govde icin "guvensiz noktaya sikma" (silah grubuna gore).
    refs.avoid_unsafe = find({ { "RAGE", "Aimbot", "Avoid unsafe hitboxes" } }, true)
end

-- Hotkey referanslari: ui.get -> aktif mi, mod (0-3), tus. Ezerken { mode, key } verilir.
local HOTKEYS = {
    freestanding_key = true, slowwalk_key = true, hideshots_key = true, doubletap_key = true,
    fakeduck = true, peek_assist_key = true, force_safe = true, force_body = true, md_override_key = true,
}
local ALWAYS_ON = { mode = 0 }
-- Tus 0 = tus yok: "On hotkey" + tus yok asla aktif olmaz. Fake duck'i birakmanin tek yolu (GameSense'te
-- fake duck sadece hotkey'dir, kapatma kutusu yok).
local NEVER = { mode = 1, key = 0 }

local function same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then
        return a == b
    end
    for k, v in pairs(a) do
        if not same(v, b[k]) then
            return false
        end
    end
    for k, v in pairs(b) do
        if a[k] == nil and v ~= nil then
            return false
        end
    end
    return true
end

-- get: ayarin su anki hali (hotkey'de aktif mi). GameSense'te ui.set gercek degeri degistirdigi icin
-- ezdigimiz deger de buradan okunur (Neverlose'daki "effective" ile ayni).
-- V1.0.94: ayni olay cagrisi icinde, biz bir GameSense ayari yazmadigimiz surece bir kez okunur (bkz. K.c; w sayaci
-- her yazmada artar).
local function get(name)
    local ref = refs[name]
    if ref == nil then
        return false
    end
    local C = K.c
    local live = C.live
    if live ~= nil and C.ng[name] == live and C.nw[name] == C.w then
        return C.nv[name]
    end
    local out = false
    if HOTKEYS[name] then
        local ok, active = pcall(ui.get, ref)
        out = ok and active == true
    else
        local ok, value = pcall(ui.get, ref)
        if ok and value ~= nil then
            out = value
        end
    end
    if live ~= nil then
        C.ng[name], C.nw[name], C.nv[name] = live, C.w, out
    end
    return out
end

-- Ezme sistemi. overridden[anahtar] = { name, scope, original, last }. Anahtar ayar adi; silah grubuna
-- bagli rage ayarlarinda "ad@grup". original = senin degerin (kapatinca geri yazilir), last = bizim son
-- yazdigimiz. Ayar biz yazmadan degistiyse (sen, config yuklemesi, silah grubu degisimi) yeni deger senin
-- degerin sayilir. GameSense'in kabul etmedigi degerler bir kez yazilir, 5 sn sonra tekrar denenir.
local override, is_overridden, user_value, reset_overrides, forget_overrides
do
    local MODE_NAMES = { [0] = "Always on", "On hotkey", "Toggle", "Off hotkey" }
    -- Silah grubuna gore ayri tutulan rage ayarlari (GameSense "Weapon type").
    local RAGE_SCOPED = { min_damage = true, prefer_safe = true, hit_chance = true, quick_stop = true, quick_stop_opts = true,
        avoid_unsafe = true }
    local REJECT_RETRY = 5
    local overridden, rejected, reported = {}, {}, {}

    local function copy_value(v)
        if type(v) ~= "table" then
            return v
        end
        local out = {}
        for k, x in pairs(v) do
            out[k] = x
        end
        return out
    end

    -- Menudeki gercek deger. Hotkey'de { mode, key }.
    local function read_ref(name)
        local ref = refs[name]
        if ref == nil then
            return nil
        end
        if HOTKEYS[name] then
            local ok, _, mode, key = pcall(ui.get, ref)
            if not ok then
                return nil
            end
            return { mode = finite(mode) and mode or 1, key = finite(key) and key or 0 }
        end
        local ok, a, b, c, d = pcall(ui.get, ref)
        if not ok then
            return nil
        end
        if b ~= nil and type(a) ~= "table" then
            return { a, b, c, d }
        end
        return a
    end

    local function write_ref(name, value)
        local ref = refs[name]
        K.c.w = K.c.w + 1
        if HOTKEYS[name] then
            local mode = MODE_NAMES[value.mode] or "On hotkey"
            if value.key ~= nil then
                ui.set(ref, mode, value.key)
            else
                ui.set(ref, mode)
            end
            return
        end
        ui.set(ref, value)
    end

    -- Silah grubu seciciyi gecici olarak scope'a cevirip fn'i calistirir (o grubun ayarina yazmak icin),
    -- sonra geri alir. Angelwings'in yontemi: GameSense secici degisince o grubun degerlerini yukler.
    local function with_scope(scope, fn)
        if scope == nil or scope == "all" or refs.weapon_type == nil then
            return pcall(fn)
        end
        local ok_cur, current = pcall(ui.get, refs.weapon_type)
        if not ok_cur or current == scope then
            return pcall(fn)
        end
        K.c.w = K.c.w + 1
        if not pcall(ui.set, refs.weapon_type, scope) then
            return false
        end
        local ok, err = pcall(fn)
        K.c.w = K.c.w + 1
        pcall(ui.set, refs.weapon_type, current)
        K.c.w = K.c.w + 1
        return ok, err
    end

    local function release_key(key)
        local rec = overridden[key]
        if rec == nil then
            return
        end
        overridden[key] = nil
        with_scope(rec.scope, function()
            local current = read_ref(rec.name)
            -- Biz yazdiktan sonra degistiyse (sen degistirdin) dokunulmaz.
            if same(current, rec.last) and not same(current, rec.original) then
                write_ref(rec.name, rec.original)
            end
        end)
    end

    -- value nil ise o ayar senin kendi GameSense degerine birakilir. scope: silah grubu (RAGE_SCOPED
    -- ayarlarinda zorunlu; nil verilirse yazilmaz, birakilir).
    override = function(name, value, scope)
        if refs[name] == nil then
            return
        end
        if RAGE_SCOPED[name] then
            -- Baska bir gruba yazdigimiz deger varsa once o geri verilir (her zaman en fazla bir grup).
            for key, rec in pairs(overridden) do
                if rec.name == name and rec.scope ~= scope then
                    release_key(key)
                end
            end
            if scope == nil then
                return
            end
        end
        local key = RAGE_SCOPED[name] and (name .. "@" .. scope) or name
        if value == nil then
            release_key(key)
            return
        end
        local now = realtime()
        local reject_key = name .. "=" .. tostring(type(value) == "table" and (value.mode or "t") or value)
        local failed_at = rejected[reject_key]
        if failed_at ~= nil and now >= failed_at and now - failed_at < REJECT_RETRY then
            return
        end
        local current = read_ref(name)
        if current == nil then
            return
        end
        if HOTKEYS[name] and value.key == nil then
            value = { mode = value.mode, key = current.key }
        end
        local rec = overridden[key]
        if rec == nil then
            rec = { name = name, scope = scope, original = copy_value(current), last = copy_value(current) }
            overridden[key] = rec
        elseif not same(current, rec.last) then
            rec.original = copy_value(current)
        end
        if same(current, value) then
            rec.last = copy_value(current)
            rejected[reject_key] = nil
            return
        end
        local ok, err = pcall(write_ref, name, value)
        local after = read_ref(name)
        if not ok or not same(after, value) then
            rejected[reject_key] = now
            -- Onceki degerimiz takili kalmasin: ezmeyi birak, ayar senin degerine donsun.
            release_key(key)
            if not reported[reject_key] then
                reported[reject_key] = true
                print(("[%s] %s = %s ayarlanamadi: %s"):format(SCRIPT, name,
                    tostring(type(value) == "table" and (MODE_NAMES[value.mode] or "?") or value),
                    tostring(ok and "deger kabul edilmedi" or err)))
            end
            return
        end
        rejected[reject_key] = nil
        rec.last = copy_value(after)
    end

    is_overridden = function(name)
        for _, rec in pairs(overridden) do
            if rec.name == name then
                return true
            end
        end
        return false
    end

    -- Senin degerin (ezmeden onceki). Ezmiyorsak menudeki deger (hotkey'de { mode, key }).
    user_value = function(name)
        for _, rec in pairs(overridden) do
            if rec.name == name then
                return rec.original
            end
        end
        if HOTKEYS[name] then
            return read_ref(name)
        end
        return get(name)
    end

    reset_overrides = function()
        for key in pairs(overridden) do
            release_key(key)
        end
        overridden = {}
    end

    -- Config yuklendikten sonra: eski ezmeler unutulur (degerler artik config'in).
    forget_overrides = function()
        overridden = {}
    end
end

-- Exploit / fake duck durumlari (GameSense'te kutu + tus birlikte).
local function dt_on()
    return get("doubletap") == true and (refs.doubletap_key == nil or get("doubletap_key"))
end

local function hs_on()
    return get("hideshots") == true and (refs.hideshots_key == nil or get("hideshots_key"))
end

-- Fake duck: tus basili ve yerdesin. GameSense'in fake duck'i sadece yerde calisir; havada tus basili olsa
-- da DT / HS, air lag, defensive ve teleport kapatilmaz, inince fake duck her zamanki gibi (V1.0.14: logda
-- ziplayip havada fake duck'a basilinca DT kapaniyordu, "Air crouch | FD, DT yok").
-- Oluyken / oyuncu yokken tus durumu (V1.0.15: oldugunde etiket "DEF acik" gosteriyordu).
local function fd_on()
    if get("fakeduck") ~= true then
        return false
    end
    local lp = local_player()
    return not alive(lp) or on_ground(lp)
end

local function slowwalk_on()
    return get("slowwalk") == true and (refs.slowwalk_key == nil or get("slowwalk_key"))
end

-- AFK modu (V1.0.35): acikken Peek Assist tusu basili sayilir (AI peek durdugun yerden calisir), 3 sn'de bir
-- sag / sol adim, exploit'ler tam acik. Durum asagida update_ai_peek'te guncellenir.
local afk = { on = false, anchor = nil, side = 1, flip_at = -1000, blocked_at = nil, every = 3, step = 24,
    -- V1.0.37 otomatik AFK: dogduktan (donma suresinden) sonra idle sn hic tusa basmazsan acilir, basinca kapanir.
    auto = false, idle_since = nil, armed = false, idle = 8 }

-- Peek Assist tusu basili mi. AI peek yururken Peek Assist'in kutusunu kapatiriz (hareketi ezmesin);
-- tusun kendisi (basili / toggle) okunmaya devam eder, kutunun senin degeri ezmeden onceki degerdir.
-- Peek Assist tusu gercekten basili mi (AFK haric).
afk.key = function()
    if refs.peek_assist_key == nil then
        return false
    end
    return user_value("peek_assist") == true and get("peek_assist_key")
end

-- AI peek icin: tus ya da AFK. Durum (Peek) ve sahte kayit beklemesi gercek tusa bakar (bkz. afk.key):
-- AFK'da hep "basili" sayilsa bekleme hic calismazdi ve her yan adim Peek olurdu.
local function peek_key_held()
    return afk.on or afk.key()
end

-------------------------------------------------------------------------------
-- Oyuncu listesi (plist): dusman basina ayarlar
-------------------------------------------------------------------------------

-- Neverlose'da safe point / body aim tek ayardi; GameSense'in oyuncu listesinde dusman basina ezilir:
-- "Override safe point" (-, Off, On), "Override prefer body aim" (-, Off, On, Force), "Force body yaw"
-- + "Force body yaw value" (NYKLE Resolver 2.5). Senin kendi oyuncu ayarin hic dusurulmez; slot baska
-- bir oyuncuya gecince (ayni index) eski degerimiz yeni oyuncuya kalmaz.
local PL = { SAFE = "Override safe point", BODY = "Override prefer body aim", FORCE = "Force body yaw",
    VALUE = "Force body yaw value", CORRECTION = "Correction active", WHITELIST = "Add to whitelist" }

local player_id
local plist_get, plist_available, plist_override, plist_user, plist_reset, plist_release_missing
do
    local DEFAULT = { [PL.SAFE] = "-", [PL.BODY] = "-", [PL.FORCE] = false, [PL.VALUE] = 0, [PL.WHITELIST] = false }
    local recs, bad = {}, {}

    plist_get = function(ent, field)
        if type(plist) ~= "table" or bad[field] then
            return nil
        end
        -- V1.0.94: ayni olay cagrisi icinde bir kez okunur; plist_set o oyuncunun alanlarini tazeler.
        local C = K.c
        local live = C.live
        local g = nil
        if live ~= nil and ent ~= nil then
            g = C.plg[ent]
            if g == nil then
                g = {}
                C.plg[ent], C.plv[ent] = g, {}
            end
            if g[field] == live then
                return C.plv[ent][field]
            end
        end
        local ok, value = pcall(plist.get, ent, field)
        if ok then
            if g ~= nil then
                g[field] = live
                C.plv[ent][field] = value
            end
            return value
        end
        bad[field] = true
        print(("[%s] oyuncu listesinde bulunamadi: %s (bu ozellik kapali)"):format(SCRIPT, field))
        return nil
    end

    local function plist_set(ent, field, value)
        if type(plist) ~= "table" or bad[field] then
            return false
        end
        -- V1.0.94: yazilan oyuncunun butun alanlari tazelenir (bir alan digerini de degistirebilir).
        local g = ent ~= nil and K.c.plg[ent] or nil
        if g ~= nil then
            for key in pairs(g) do
                g[key] = nil
            end
        end
        local ok = pcall(plist.set, ent, field, value)
        return ok and plist_get(ent, field) == value
    end

    plist_available = function(field)
        return type(plist) == "table" and not bad[field]
    end

    local function release(key)
        local rec = recs[key]
        if rec == nil then
            return
        end
        recs[key] = nil
        local current = plist_get(rec.ent, rec.field)
        if current ~= nil and current == rec.last and current ~= rec.original then
            -- Slot baska bir oyuncuya gectiyse onun ayari degil, varsayilan yazilir.
            local restore = rec.original
            if player_id(rec.ent) ~= rec.id then
                restore = DEFAULT[rec.field]
            end
            plist_set(rec.ent, rec.field, restore)
        end
    end

    -- value nil: senin oyuncu ayarina birak. Basarili ezmede true.
    plist_override = function(ent, field, value)
        local key = tostring(ent) .. ":" .. field
        local rec = recs[key]
        if rec ~= nil and rec.id ~= player_id(ent) then
            release(key)
            rec = nil
        end
        if value == nil then
            release(key)
            return false
        end
        local current = plist_get(ent, field)
        if current == nil then
            return false
        end
        if rec == nil then
            rec = { ent = ent, field = field, original = current, last = current, id = player_id(ent) }
            recs[key] = rec
        elseif current ~= rec.last then
            rec.original = current
        end
        if current ~= value then
            plist_set(ent, field, value)
            rec.last = plist_get(ent, field)
            return rec.last == value
        end
        rec.last = current
        return true
    end

    -- Ezmeden onceki (senin) oyuncu ayarin.
    plist_user = function(ent, field)
        local rec = recs[tostring(ent) .. ":" .. field]
        if rec ~= nil then
            return rec.original
        end
        return plist_get(ent, field)
    end

    -- forget: yazmadan unut (harita degisti, liste sifirlandi).
    plist_reset = function(forget)
        for key in pairs(recs) do
            if forget then
                recs[key] = nil
            else
                release(key)
            end
        end
    end

    -- Listeden cikan / olen / dormant dusmanlardaki ezmeleri birakir.
    plist_release_missing = function(present)
        for key, rec in pairs(recs) do
            if not present[rec.ent] then
                release(key)
            end
        end
    end
end


-- Hangi durumda vuruldugunu gormek icin istatistikler. Menudeki sifirlama dugmesi de kullandigi icin
-- menuden once tanimli.
local stats, pending_misses = {}, {}

-- Ogrenilen dusman bellegini siler; bellek menuden sonra tanimlandigi icin sonradan atanir.
local forget_enemies

-- Senin aimbot atislarinin sonuclari (GameSense aim_hit / aim_miss nedenleri).
local function new_aim_stats()
    return { shots = 0, hits = 0, correction = 0, spread = 0, other = 0,
        ai_peeks = 0, ai_shots = 0, ai_hits = 0, ai_empty = 0, ai_hurt = 0,
        lag_shots = 0, lag_hits = 0, clean_shots = 0, clean_hits = 0,
        rated = 0, rated_spread = 0, rated_other = 0,
        kd = {} }
end
local aim_stats = new_aim_stats()

-------------------------------------------------------------------------------
-- Menu (AA sekmesi > Anti-aimbot angles, NYKLE Yaw gibi)
-------------------------------------------------------------------------------

-- Menu ogeleri ve gorunurluk (LuaJIT'in 200 yerel degisken siniri icin menu kurulumu tek blokta).
local menu, builder = {}, {}
local STATES
local on, update_visibility, apply_recommended, recommended_state, set_native_visible
do
-- NYKLE Yaw, luasense ve angelwings gibi menu AA sekmesinde, GameSense'in AA ayarlarinin yerinde
-- (lua acikken GameSense'in kendi AA ayarlari gizlenir; lua bunlari zaten kendisi yaziyor).
local MENU_TAB, MENU_CONTAINER = "AA", "Anti-aimbot angles"

local function default_first(items, first)
    local list = { first }
    for _, item in ipairs(items) do
        if item ~= first then
            list[#list + 1] = item
        end
    end
    return list
end
local ACCENT_HEX = "\a96BEFFFF"
local DIM_HEX = "\aB4B4B4FF"

local style = {}
style.title = function(text)
    return ACCENT_HEX .. text
end
-- Loglar ve onerilen ayar raporlari icin bicimsiz ad.
style.plain = function(text)
    local out = tostring(text):gsub("\a%x%x%x%x%x%x%x%x", ""):gsub("\n.*$", "")
    out = out:gsub("^[%s»]+", ""):gsub("%s+$", "")
    return out
end

-- Element: GameSense referansinin uzerine kucuk bir sarmalayici (Neverlose'daki :get / :set / :visibility).
local Element = {}
Element.__index = Element

-- V1.0.81: deney motorunun B kolu bu salteri eziyorsa o deger (bkz. K.xp); menudeki gercek deger icin :raw().
function Element:get()
    local o = K.xp.over[self]
    if o ~= nil then
        return o
    end
    return self:raw()
end

-- V1.0.94: ayni olay cagrisi icinde bir kez okunur (bkz. K.c); :set o an tazeler.
function Element:raw()
    local live = K.c.live
    if live ~= nil and self.live == live then
        return self.cached
    end
    local ok, a, b, c, d = pcall(ui.get, self.ref)
    local value = nil
    if ok then
        value = a
        if self.kind == "color" then
            value = { r = a or 255, g = b or 255, b = c or 255, a = d or 255 }
        end
    end
    if live ~= nil then
        self.live, self.cached = live, value
    end
    return value
end

function Element:set(value)
    self.live = nil
    if self.kind == "color" then
        return pcall(ui.set, self.ref, value.r, value.g, value.b, value.a)
    end
    return pcall(ui.set, self.ref, value)
end

function Element:visibility(visible)
    if self.shown ~= visible then
        self.shown = visible
        pcall(ui.set_visible, self.ref, visible)
    end
end

function Element:set_callback(fn)
    pcall(ui.set_callback, self.ref, fn)
end

-- GameSense ayni kutuda ayni adi iki kez kabul etmez (config anahtari) ve AA kutusu GameSense'in kendi
-- ayarlari ve baska lua'larla paylasilir: her ada gorunmeyen bir ek ("\n" sonrasi gorunmez) eklenir ki
-- GameSense'in "Pitch"i ya da baska bir lua'nin ayari ile carpismasin; ayni ad tekrar gelirse sayi eklenir.
local used_names = {}
local function unique(name)
    local base = name:find("\n", 1, true) and (name .. "_nw") or (name .. "\nnw")
    local out, n = base, 1
    while used_names[out] do
        n = n + 1
        out = base .. n
    end
    used_names[out] = true
    return out
end

local all_elements = {}
local menu_failures = 0

-- column ("A" / "B") Neverlose'daki iki sutunun izi: GameSense'te hepsi tek kutuda, olusturulma sirasiyla
-- alt alta.
local function create(column, kind, name, ...)
    local label = unique(name)
    local tab, box = MENU_TAB, MENU_CONTAINER
    local ok, ref
    if kind == "checkbox" then
        ok, ref = pcall(ui.new_checkbox, tab, box, label)
    elseif kind == "slider" then
        local low, high, def, unit, tooltips, scale = ...
        ok, ref = pcall(ui.new_slider, tab, box, label, low, high, def, true, unit, scale or 1, tooltips)
    elseif kind == "combo" then
        local items = ...
        ok, ref = pcall(ui.new_combobox, tab, box, label, items)
    elseif kind == "hotkey" then
        ok, ref = pcall(ui.new_hotkey, tab, box, label, false)
    elseif kind == "button" then
        local fn = ...
        ok, ref = pcall(ui.new_button, tab, box, label, fn)
    elseif kind == "color" then
        local c = ...
        ok, ref = pcall(ui.new_color_picker, tab, box, label, c.r, c.g, c.b, c.a)
    else
        ok, ref = pcall(ui.new_label, tab, box, label)
    end
    if not ok or ref == nil then
        -- Konsol dolmasin: ilk uc hata nedeniyle yazilir, toplam menu kurulunca.
        menu_failures = menu_failures + 1
        if menu_failures <= 3 then
            print(("[%s] menu ogesi olusturulamadi: %s (%s)"):format(SCRIPT, style.plain(name), tostring(ref)))
        end
        return nil
    end
    local element = setmetatable({ ref = ref, kind = kind, name = style.plain(name), shown = true }, Element)
    all_elements[#all_elements + 1] = element
    return element
end

-- "Always use recommended settings": GameSense lua ayarlarini config'e kaydeder; eski bir config eski
-- degerleri geri getirir. AA, exploit, builder ve resolver ayarlarinin varsayilanlari kaydedilir ve acik
-- oldugu surece bu degerlerde tutulur. Bind'ler (manual, freestanding, inverter), builder'daki durum
-- secici, loglar ve gorsel tercihler bu listeye girmez.
local recommended = {}
local label_prefix = ""

local function remember(element, value)
    if element ~= nil then
        recommended[#recommended + 1] = { element = element, value = value, label = label_prefix .. element.name }
    end
    return element
end

-- Grup: bir sekmenin bir sutunu. vis: elemanin ek gorunurluk kosulu (fonksiyon). tracked gruplarda
-- varsayilanlar onerilen ayar listesine girer. Olusturulan her elemana varsayilan degeri hemen yazilir
-- (GameSense'te checkbox'in varsayilan parametresi yok).
local TAB_NAMES = { "Home", "Anti-Aim", "Exploits", "Builder", "Ragebot", "Visuals", "Misc" }

local function group(tab, column, title, is_tracked)
    local g = { tab = tab, column = column }
    local function register(element, vis)
        if element ~= nil then
            element.tab, element.vis = tab, vis
        end
        return element
    end
    -- Baslik ilk eleman eklenirken olusturulur: GameSense ogeleri olusturulma sirasiyla gosterir.
    local raw_create = create
    local function create(col, kind, name, ...)
        if title ~= nil and g.header == nil then
            g.header = register(raw_create(col, "label", style.title(title)))
        end
        return raw_create(col, kind, name, ...)
    end
    function g:switch(name, def, vis)
        local e = register(create(column, "checkbox", name), vis)
        if e ~= nil then
            e:set(def == true)
            if is_tracked then
                remember(e, def == true)
            end
        end
        return e
    end
    function g:combo(name, items, vis)
        local e = register(create(column, "combo", name, items), vis)
        if e ~= nil then
            e:set(items[1])
            if is_tracked then
                remember(e, items[1])
            end
        end
        return e
    end
    function g:slider(name, low, high, def, unit, vis, tooltips, scale)
        local e = register(create(column, "slider", name, low, high, def, unit, tooltips, scale), vis)
        if e ~= nil then
            e:set(def)
            if is_tracked then
                remember(e, def)
            end
        end
        return e
    end
    function g:hotkey(name, vis)
        return register(create(column, "hotkey", name), vis)
    end
    function g:label(text, vis)
        return register(create(column, "label", text), vis)
    end
    function g:button(name, fn, vis)
        return register(create(column, "button", name, fn), vis)
    end
    function g:color(name, c, vis)
        return register(create(column, "color", name, c), vis)
    end
    return g
end

-- Ust kisim (Enable kapaliyken de gorunur).
menu.header  = create("A", "label", style.title(("%s  V%s  " .. DIM_HEX .. "| GameSense edition"):format(SCRIPT, VERSION)))
menu.enabled = create("A", "checkbox", "Enable Nykle.win")
if menu.enabled ~= nil then
    menu.enabled:set(true)
end
menu.tab     = create("A", "combo", "Nykle.win tab", TAB_NAMES)

local grp = {}
-- V1.0.55: izlenmeyen grup ("onerilen ayarlar kapali" raporu kendi anahtarini fark diye sayiyordu).
grp.info      = group("Home", "A", nil, false)
grp.data      = group("Home", "B", "Memory", false)
grp.console   = group("Home", "B", "Console", false)
grp.aa        = group("Anti-Aim", "A", "Main", true)
grp.aa_raw    = group("Anti-Aim", "A", nil, false)
-- Baslik tek kutuda Freestanding tusunun ustunde kalsin diye protect_raw'da (ilk o olusturuluyor).
grp.protect_raw = group("Anti-Aim", "B", "Protection", false)
grp.protect   = group("Anti-Aim", "B", nil, true)
grp.exploits  = group("Exploits", "A", "Exploits", true)
grp.peek      = group("Exploits", "A", "Peek", true)
-- V1.0.40: AFK secenekleri "onerilen ayarlar"in disinda (izlenen grupta AFK 1 sn sonra kendiliginden kapaniyordu).
grp.peek_raw  = group("Exploits", "A", nil, false)
grp.defensive = group("Exploits", "B", "Defensive", true)
grp.angles_raw = group("Builder", "A", "Angles", false)
grp.angles    = group("Builder", "A", nil, true)
-- Exploit basligi durum basina (asagida "<durum> exploit"): tek kutuda ortak baslik yanlis yerde kalirdi.
grp.bexploit_raw = group("Builder", "B", nil, false)
grp.bexploit  = group("Builder", "B", nil, true)
grp.resolver  = group("Ragebot", "A", "Resolver", true)
grp.indicators = group("Visuals", "A", "Indicators", false)
grp.panel     = group("Visuals", "B", "Resolver panel", false)
grp.clantag   = group("Misc", "A", "Clan tag", false)
grp.trash     = group("Misc", "A", "Trash talk", false)
grp.movement  = group("Misc", "B", "Movement", false)

STATES = {
    "Global", "Standing", "Moving", "Slow walk", "Crouching", "Crouch move", "Peek", "Air", "Air crouch",
    "Fake duck", "Manual", "Freestanding", "Safe head",
}
local MOVEMENT_STATES = 10

local SPECIAL_INFO = {
    ["Global"]       = "Used by states whose Override is off.",
    ["Fake duck"]    = "Used while fake ducking. DT/HS do not work here.",
    ["Manual"]       = "Used while manual yaw is active.",
    ["Freestanding"] = "Used while freestanding hides your head.",
    ["Safe head"]    = "Used while a safe head condition matches.",
}

-- AA varsayilanlari: { yaw sol, yaw sag, jitter gecikmesi, sol limit, sag limit } (Neverlose V1.0 ile ayni;
-- topluluk jitter preset'lerinden, loglarla dogrulanmis).
local DEFAULTS = {
    ["Global"]       = { -20, 40, 1, 60, 60 },
    ["Standing"]     = { -23, 51, 1, 60, 60 },
    ["Moving"]       = { -20, 50, 1, 58, 58 },
    ["Slow walk"]    = { -23, 51, 2, 58, 58 },
    ["Crouching"]    = { -20, 30, 1, 58, 58 },
    ["Crouch move"]  = { -20, 30, 1, 58, 58 },
    ["Peek"]         = { -20, 45, 1, 58, 58 },
    ["Air"]          = { -13, 34, 1, 58, 58 },
    ["Air crouch"]   = { -15, 44, 1, 58, 58 },
    ["Fake duck"]    = { 0, 0, 1, 58, 58 },
    ["Manual"]       = { 0, 0, 1, 60, 60 },
    ["Freestanding"] = { 0, 0, 1, 60, 60 },
    ["Safe head"]    = { 0, 0, 1, 30, 30 },
}

-- Exploit varsayilanlari: { exploit, defensive, hidden pitch, hidden yaw } (Neverlose V1.0 ile ayni).
-- Dururken / egilip dururken ve Peek'te hidden aci yok (V1.0): kafayi siperin / freestanding'in
-- arkasindan cikariyordu. Yururken ve havada kalir (havada spin).
-- V1.0.25: dururken / egilirken / freestanding'de / manuelde de "Smart" (yakinda dusman varken defensive;
-- hidden aci yine yok). V1.0.24 logunda bu durumlardaki kafa mermilerinin cogu defensive kapaliyken geldi
-- ("DT dolu, DEF yok"), "On peek" gorunmeyen dusmana karsi hic zorlamiyordu.
local EXPLOIT_DEFAULTS = {
    ["Standing"]     = { "Double tap", "Smart",     "Off",    "Off" },
    ["Moving"]       = { "Double tap", "Smart",     "Up",     "Random" },
    ["Slow walk"]    = { "Double tap", "Smart",     "Up",     "Random" },
    ["Crouching"]    = { "Double tap", "Smart",     "Off",    "Off" },
    ["Crouch move"]  = { "Double tap", "Smart",     "Up",     "Random" },
    ["Peek"]         = { "Double tap", "Smart",     "Off",    "Off" },
    ["Air"]          = { "Double tap", "Smart",     "Up",     "Spin" },
    ["Air crouch"]   = { "Double tap", "Smart",     "Up",     "Random" },
    ["Manual"]       = { "Double tap", "Smart",     "Off",    "Off" },
    ["Freestanding"] = { "Double tap", "Smart",     "Off",    "Off" },
    ["Safe head"]    = { "Double tap", "On peek",   "Off",    "Off" },
}

local WAY_DEFAULTS = { -30, 0, 30, -15, 15 }

-- Yaw modifier: Off / Center / Offset / Random / Skitter GameSense'in kendi "Yaw jitter"i; Spin, 3-Way,
-- 5-Way GameSense'te yok, lua her gonderilen pakette yaw'a ekler (Neverlose'daki modifier'larin aynisi).
local MODIFIERS = { "Off", "Center", "Offset", "Random", "Skitter", "Spin", "3-Way", "5-Way" }
local EXPLOITS = { "Double tap", "Hide shots", "Binds" }
local DEF_MODES = { "Off", "On peek", "Smart", "Always on", "Tick based" }
local HIDDEN_PITCHES = { "Off", "Down", "Up", "Zero", "Switch", "Random", "Custom" }
local HIDDEN_YAWS = { "Off", "Sideways", "Spin", "Random", "Forward", "Custom" }

on = function(element)
    return element ~= nil and element:get() == true
end

-- Home
menu.recommended = grp.info:switch("Always use recommended settings", true)
menu.home_info   = grp.info:label(DIM_HEX .. "Ayarlara dokunmana gerek yok. Bind'ler: Anti-Aim sekmesi")
menu.home_info2  = grp.info:label(DIM_HEX .. "(manual yaw, freestanding, static inverter).")
-- V1.0.93 (istek: "rollu aktiflestirirsem en iyi roll ayarinda acilip direkt luaya entegre oluyor mu; home'a bir tus
-- ekleyip rollu aktif et yazar misin, oradan acinca roll acilsin"): roll salteri Home'a tasindi (eskiden Anti-Aim >
-- Protection'da "Extended desync (roll)"). Acinca en iyi ayarla gelir ve AA'ya baglidir: Roll 45 (en buyuk yatma),
-- sadece yerde ve yavasken (duran / egik / slow walk, hiz < 100), tarafi desync tarafinda, roll'luyken kafa yiyince
-- taraf ters cevrilir; kosarken, havada, merdivende 0. Varsayilan KAPALI ve lua kendiliginden hic acmaz (kullanici:
-- "sunucuda roll yasak"); izlenmeyen grupta oldugu icin "onerilen ayarlar" da kapatmaz. Gecmisi asagida (V1.0.47 notu).
menu.roll        = grp.info:switch("Roll'u aktif et (extended desync)", false)
menu.roll_value  = grp.info:slider("  » Roll", 10, 45, 45, "°", function() return on(menu.roll) end)
menu.roll_info   = grp.info:label(DIM_HEX .. "Roll: acinca en iyi ayar (45, yerde ve yavasken).")
menu.roll_warn   = grp.info:label(DIM_HEX .. "Roll yasak sunucuda acma (ban / untrusted).")
menu.forget      = grp.data:button("Forget learned enemies", function()
    if forget_enemies ~= nil then
        forget_enemies()
        -- V1.0.90: duello danismaninin rakip basina kill / olum sayimi da (bkz. K.adv.hist).
        if K.adv ~= nil then
            K.adv.hist = {}
        end
        print(("[%s] ogrenilen dusmanlar silindi (hafiza dahil)"):format(SCRIPT))
    end
end)
menu.stats_reset = grp.data:button("Reset stats", function()
    stats, pending_misses, aim_stats = {}, {}, new_aim_stats()
end)
menu.resolver_log = grp.console:switch("Resolver log", true)
menu.shot_log     = grp.console:switch("Shot log", true)
menu.hit_log      = grp.console:switch("Hit log", true)
menu.brute_log    = grp.console:switch("Anti-brute log", false)
-- V1.0.10: oyun loglarindan gelistirmek icin detayli log (konum, mesafe, hiz, defensive, duello ozeti,
-- "gordu ama sikmadi" sebebi). Varsayilan acik; satirlar "dbg" ile baslar.
menu.debug_log    = grp.console:switch("Detailed log (for analysis)", true)
-- V1.0.35: loglar ekranda gorunmez (sadece konsol + nykle_log.txt); CS:GO'nun sol ust bildirimi (con_notifytime) de
-- kapanir, kapatinca eski degeri doner.
menu.log_quiet    = grp.console:switch("Logs only in console + file (not on screen)", true)
menu.log_copy     = grp.console:button("Copy all logs", function()
    local text = nlog.text(true)
    local count = select(2, text:gsub("\n", "\n")) + (text ~= "" and 1 or 0)
    local file = nlog.save() and ("; dosya: %s (CS:GO klasoru)"):format(nlog.file) or ""
    local copied, why = nlog.clipboard(text)
    if copied then
        print(("[%s] %d satir log panoya kopyalandi (Ctrl+V ile yapistir)%s"):format(SCRIPT, count, file))
    else
        print(("[%s] panoya kopyalanamadi (%s): loglar asagida konsolda%s"):format(SCRIPT, tostring(why), file))
        nlog.dump()
    end
end)
menu.log_print    = grp.console:button("Print all logs to console", function()
    nlog.dump()
end)
menu.log_clear    = grp.console:button("Clear saved logs", function()
    nlog.lines, nlog.old = {}, ""
    -- V1.0.54: surum isareti yeniden yazilir; yoksa bir sonraki yuklemede (GS lua'yi birkac kez yukler) tum dosya
    -- "eski surum" sanilip siliniyordu.
    print(("[%s] V%s (%s edition) yuklendi (loglar silindi)"):format(SCRIPT, VERSION, "GameSense"))
    nlog.save()
    print(("[%s] kayitli loglar silindi (%s)"):format(SCRIPT, nlog.file))
end)

-- Anti-Aim
menu.pitch          = grp.aa:combo("Pitch", { "Down", "Minimal", "Off" })
menu.yaw_base       = grp.aa:combo("Yaw base", { "At Target", "Local View" })
menu.manual_left    = grp.aa_raw:hotkey("Manual left")
menu.manual_right   = grp.aa_raw:hotkey("Manual right")
menu.manual_forward = grp.aa_raw:hotkey("Manual forward")
menu.inverter       = grp.aa_raw:hotkey("Static inverter")
menu.avoid_backstab = grp.aa:switch("Avoid backstab", true)
-- V1.0.18 (XYESOSENSE / luasense): bicakli dusman yakinken DT defensive'i de zorlanir (bicak da lag
-- compensation'li; LC kirilinca eski kaydina vurur).
menu.backstab_def   = grp.aa:switch("  » Defensive while knife is close", true, function() return on(menu.avoid_backstab) end)
menu.legit_use      = grp.aa:switch("Legit AA on use", true)
menu.spin           = grp.aa:switch("Spin when idle", true)
-- HvH sunucularinda warmup'ta da savasiliyor, o yuzden varsayilan kapali.
menu.spin_warmup    = grp.aa:switch("  » Spin in warmup", false, function() return on(menu.spin) end)
menu.spin_enemies   = grp.aa:switch("  » Spin: no enemies alive", true, function() return on(menu.spin) end)
menu.spin_pitch     = grp.aa:combo("  » Spin pitch", { "Off", "Down" }, function() return on(menu.spin) end)
menu.spin_speed     = grp.aa:slider("  » Spin speed", 1, 20, 6, nil, function() return on(menu.spin) end)

menu.freestanding   = grp.protect_raw:hotkey("Freestanding")
menu.fs_air         = grp.protect:switch("  » FS: disable in air", true)
menu.fs_crouch      = grp.protect:switch("  » FS: disable while crouching", false)
menu.fs_slow        = grp.protect:switch("  » FS: disable while slow walking", false)
menu.fs_moving      = grp.protect:switch("  » FS: disable while moving", false)
-- Freestanding tusun kapaliyken de ayakta / egilip dururken (aci tutarken) acilir.
menu.fs_auto        = grp.protect:switch("  » FS: auto when standing still", true)
menu.safe_head      = grp.protect:switch("Safe head", true)
menu.safe_knife     = grp.protect:switch("  » Safe head: knife/zeus in air crouch", true, function() return on(menu.safe_head) end)
menu.safe_air       = grp.protect:switch("  » Safe head: any air crouch", false, function() return on(menu.safe_head) end)
-- Yuksekte sabit kafa varsayilan kapali (v4.8 loglari: alttaki dusman kafani gorurken 5 kafa mermisinin 4'u).
menu.safe_high      = grp.protect:switch("  » Safe head: high ground", false, function() return on(menu.safe_head) end)
menu.anti_brute     = grp.protect:switch("Anti-bruteforce", true)
menu.brute_reset    = grp.protect:slider("  » Anti-brute reset after", 1, 15, 6, "s", function() return on(menu.anti_brute) end)
menu.brute_random   = grp.protect:switch("  » Random anti-brute order", true, function() return on(menu.anti_brute) end)
-- V1.0.47 (istek: "extended var mi"; rakipler z ekseninde extended basiyor = sunucu roll'a izin veriyor): GameSense'in
-- AA > Roll ayari lua acikken gizliydi ve hic yazilmiyordu. Yerde ve yavasken (duran / egik / slow walk, hiz < 100)
-- govde desync tarafina gore +-roll yazilir; kosarken, havada, merdivende 0 (roll hareketi bozar). Valve
-- sunucularinda kullanma (untrusted). Vurulma satirlarinda "roll N" yazar: kafa orani roll acik / kapali karsilastirilir.
-- Varsayilan KAPALI: kullanici "sunucuda roll yasak, extended degil" dedi; roll'a izin veren sunucuda elle ac.
-- V1.0.57: izlenmeyen grupta ("Always use recommended settings" acikken acilan roll 1 sn icinde geri kapatiliyordu).
-- Acilinca en iyi ayarla gelir: Roll 45 (en buyuk), tarafi desync tarafinda, kafa yiyince taraf ters cevrilir.
-- V1.0.93: salter ve deger Home sekmesinde (menu.roll, menu.roll_value; bkz. yukarida).
-- V1.0.53 (internet arastirmasi + Valve animstate formulu): desync hiz ve egilmeyle kuculur (tam hizda egik yurume
-- ~29°, logda <=30° desync'te kafa %27, ustunde %17). Hepsi varsayilan KAPALI: logda "maxdsy" ile olculecek.
-- V1.0.57: izlenmeyen grupta (onerilen ayarlar acikken acilabilsinler).
-- V1.0.58: varsayilan ACIK. V1.0.57 logunda "maxdsy" (vuruldugun an tahmini en buyuk desync) <= 30 iken 15 mermide 5
-- kafa, 46-58'de 12'de 1; V1.0.45-50'de <= 30 %27 / ustunde %17. Tam hizda egik yurume 29°, 38 u/s'de ~42°.
menu.crouch_cap     = grp.protect_raw:switch("Desync keeper: slow crouch-walk when seen", true)
menu.crouch_speed   = grp.protect_raw:slider("  » Crouch speed", 20, 78, 38, " u/s", function() return on(menu.crouch_cap) end)
menu.walk_cap       = grp.protect_raw:switch("Desync keeper: slow walk when seen (<=115 u/s)", false)
menu.contact_stop   = grp.protect_raw:switch("Stop before contact when decelerating", false)
menu.fs_contact     = grp.protect_raw:switch("Invert freestanding side at first contact", false)
menu.no_jump_seen   = grp.protect_raw:switch("Block jump while seen (not jump-scout)", false)
-- V1.0.99: bkz. own.aa.blocks_jump ve own.aa.retreat (deney motorunda olculur).
menu.no_jump_all    = grp.protect_raw:switch("  » Block jump while seen: also jump scout", false)
menu.auto_retreat   = grp.protect_raw:switch("After a scout / AWP shot: run to the nearest safe spot (until the bolt is ready)", false)
-- V1.0.107: bkz. own.aa.retreat (vurulunca tetikleyici; deney hit_cover olcer).
menu.hit_cover      = grp.protect_raw:switch("After a hit you cannot answer (scout / AWP): run to the nearest safe spot", false)
menu.fd_guard       = grp.protect:switch("Release fake duck near knife", true)
-- V1.0.10 oyun logu: 22 olumun 10'u fake duck'ta; 3'unde ilk sniper mermisinden sonra fake duck'ta kalinip
-- ikinci mermiyle olundu. Sniper (scout / AWP) ile vurulunca o seni gordukce (en az 1.25, en fazla 3 sn)
-- fake duck birakilir: hiz, DT ve defensive geri gelir; sniper'in ikinci mermisi en erken 1.25 sn sonra.
menu.fd_hit         = grp.protect:switch("Release fake duck when hit by sniper", true)
-- V1.0.14 oyun logu: zipla-bicakla gelen dusman 37-78 birimdeyken 1 sn vurulabilir goruldu ama ates yok
-- ("hasar 87 < MD 100"), uc bicakla olum. Bicak / zeus tutan dusman yakinken Min. damage gecici dusurulur.
menu.knife_md       = grp.protect:switch("Lower Min. damage vs close knife/zeus", true)
-- V1.0'da varsayilan kapali: fake duck'i bilerek bunny hop + ani peek icin kullaniyorsun.
menu.fd_still       = grp.protect:switch("Fake duck only when standing still", false)

-- Exploits
menu.auto_exploit   = grp.exploits:switch("Auto exploit", true)
-- V1.0.24: varsayilan "Same as state" (durumun exploit'i, yani DT): loglarda HS'de kafa orani DT'den yuksek ve
-- HS ile zorlanan defensive / teleport / peek korumasi calismiyor (bkz. sniper tablosu).
menu.sniper_exploit = grp.exploits:combo("Snipers (SSG08/AWP/R8)", { "Same as state", "Auto (learn)", "Hide shots" },
    function() return on(menu.auto_exploit) end)
menu.safe_recharge  = grp.exploits:switch("Safe recharge", true)
-- V1.0.45: varsayilan KAPALI (20 mermilik veri; V1.0.22'de Peek'te bekleme 179 mermide 70 kafa yedirmisti).
menu.crouch_recharge = grp.exploits:switch("  » Also while crouched (peek / crouch move)", false, function() return on(menu.safe_recharge) end)
-- V1.0.36 (v30-v33b, 193 dusman mermisi): DT yarim sarjdayken (atistan / teleporttan sonra sunucuda donuyorsun) gelen
-- mermilerin %50'si kafa (24/48), DT dolu / bosken %17. En az kafa yenen poz statik body + freestanding body yaw
-- (Freestanding durumunda 2/25): sarj dolana kadar o poz.
-- V1.0.41: varsayilan KAPALI. V1.0.36-1.0.39 oturumlarinda DT dolu degilken poz aciksa 16 merminin 9'u kafa (%56),
-- poz yokken (jitter) 28'in 9'u (%32): donukken statik desync tahmin edilebilir oluyor.
menu.recharge_pose  = grp.exploits:switch("Recharge pose (static + freestanding body while DT charges)", false)
menu.hidden_spin    = grp.exploits:slider("Hidden spin speed", 1, 30, 10)
menu.exploit_info   = grp.exploits:label(DIM_HEX .. "Per-state exploit settings are in the Builder.")
menu.auto_peek      = grp.peek:switch("Auto peek", true)
menu.ai_peek        = grp.peek:switch("AI peek (hold Quick peek assist)", true)
menu.peek_defensive = grp.peek:switch("  » Defensive during AI peek", true, function() return on(menu.ai_peek) end)
-- V1.0.35 (istek: "afk modu: oldugum yerde ai peek, 3 sn'de bir saga sola, exploit full, vurulma zor olsun").
menu.afk            = grp.peek_raw:switch("AFK mode (AI peek here + strafe, full exploits)", false)
-- V1.0.37 (istek: "afk oldugumu anlasin, kendi kendine aktiflessin"): dogduktan sonra hareket / ziplama / egilme tusuna
-- 8 sn basmazsan AFK modu kendiliginden acilir; bir tusa basinca kapanir (bir sonraki dogusa kadar).
-- V1.0.45: varsayilan KAPALI (V1.0.42'de 43 roundda 19 kez acildi; acikken DT / defensive zorlar, cikista yuruyor).
-- V1.0.71 (istek: "oto afk varsayilan acik kalsin, afk kalirsam afk modu acilsin"): varsayilan ACIK; kayitli config'te
-- kapaliysa ilk yuklemede bir kez acilir (nykle_win_gs_afkauto71).
menu.afk_auto       = grp.peek_raw:switch("  » Auto AFK (no input 8 s after spawn)", true)
-- V1.0.108 (istek: "quick peek tusunu arada sirada kendin de devreye sokabilirsin"): kendiliginden AI peek (bkz. ai_peek,
-- "kendiliginden"). Deney motorunun adayi (peek_self); varsayilan kapali, motor acip kapatir.
menu.peek_self      = grp.peek_raw:switch("AI peek by itself while you stand hidden (scout / AWP, no key)", false)
-- V1.0.66: varsayilan ACIK, izlenmeyen grupta (bkz. resolver.quick_stop).
menu.qs_early       = grp.peek_raw:switch("Quick stop: Early for scout / AWP", true)
menu.anti_peek      = grp.defensive:switch("Defensive vs enemy peeks", true)
-- V1.0.43: A/B sonucu (V1.0.42, 40 dusman mermisi): A (zorlanan defensive) 18 mermi 7 kafa (%39), %17 iska, 10 olum;
-- B (zorlanmaz) 22 mermi 6 kafa (%27), %32 iska, 7 olum. V1.0.36'da da daha cok defensive -> daha cok kafa. Varsayilan
-- artik B: gorulme / yakin dusman / peek / havada icin defensive zorlanmaz (silah degisimi, bicakli yakin, AFK kalir).
-- V1.0.45: yine ACIK (V1.0.33 gibi). V1.0.42 A/B gecersizdi: A kolunda defensive 19 dusman mermisi satirinin sadece
-- 1'inde zorlanmisti, yani karsilastirma zorlanan / zorlanmayan degildi. V1.0.30-33 (bu acik) duello kazanma %51,
-- V1.0.36-43 %35. Yerine defensive bitisinden sonra 1 sn yeniden acmama (asagida "re-arm cooldown") geldi.
menu.smart_force    = grp.defensive:switch("Force defensive when seen / near (Smart)", true)
-- V1.0.45: gorulmeye devam ederken (ilk gorus / peek / hava / silah degisimi degil) defensive bittikten sonra 1 sn
-- yeniden zorlanmaz: DT dolsun. V1.0.30-33'te atis yokken DT yarim sarjda gelen mermilerin 13/28'i kafa (%46),
-- DT doluyken 13/68 (%19); V1.0.36-42'de defensive bitisinden sonraki 1 sn'de gelenlerin 14/34'u kafa.
menu.def_cooldown   = grp.defensive:switch("  » Re-arm cooldown (let DT refill after defensive)", true)
-- A/B testi yeniden acilabilir: tek roundlarda zorlar, cift roundlarda zorlamaz; satirlarda "test A" / "test B".
menu.def_ab         = grp.defensive:switch("Defensive A/B test (even rounds: no forced defensive)", false)
-- V1.0.80: "Air: break LC" ile birlikte acikken DT durumlarinda teleport inise zamanlanir (bkz. teleport.land_fire);
-- kapaliyken eski hava teleportu yok, V1.0.78/79 hava kurallari.
menu.air_teleport   = grp.defensive:switch("Teleport in air when seen", true)
-- V1.0.84 (istek: "oto stop da olmasi lazim, beni yere indirmesi lazim, yoksa yere isinlanip sonra tekrar yukari
-- zipliyor ve oluyorum"): inis teleportundan sonra ziplama sadece 2 komut bastiriliyordu; bosluk basiliyken 3. tick'te
-- yeniden havalaniyordun, DT de teleporta gittigi icin havada korumasiz kaliyordun. Acikken teleporttan sonra yerde
-- tutulursun: ziplama engellenir ve hizin tersine girdiyle durdurulursun (en fazla 0.5 sn; ates edince ya da kimse
-- gormuyorken daha erken biter). Bkz. teleport.hold.
menu.land_hold      = grp.defensive:switch("  » After landing teleport: stay on ground (no jump + stop)", true,
    function() return on(menu.air_teleport) end)
-- V1.0.44: havadayken biri seni goruyorsa (ya da birazdan gorecekse) egil. Tum GameSense loglarinda havada
-- egikken %33 kafa (6/18), duz havada %58 (18/31); egik + teleport 1/9.
-- V1.0.45: varsayilan KAPALI. Duruma gore yeniden sayildi: havada egik 17/32 kafa, duz havada 55/85 (p=0.29, fark yok);
-- V1.0.44'teki %33 / %58 olmus oyuncularin satirlarini da sayiyordu.
menu.air_duck       = grp.defensive:switch("Air duck when seen", false)
menu.air_lag        = grp.defensive:switch("Air lag (defensive every tick)", true)
-- V1.0.36'da kapatilmisti, V1.0.37'de geri ACIK: V1.0.36 oturumunda defensive daha cok acilip kapandikca DT her
-- bitiste yeniden sarj oldu ("DT %0, defbitti 0.00s"): sana gelen mermilerin 16/28'i yarim / bos sarjda (onceki 48/193),
-- kafa orani %26 -> %36.
menu.clean_shot     = grp.defensive:switch("Clean shot (no lag while shooting)", true)
-- V1.0.18 (enderphobia "Weapon switch" tetigi, luasense defensive'i): silah cekilirken zaten ates edemiyorsun.
menu.switch_def     = grp.defensive:switch("Defensive while switching weapons", true)
menu.sniper_air_dt  = grp.defensive:switch("Snipers use DT in the air", false)
-- V1.0.27 (abyss lua'sinin durum basina hit chance'i; bes logda 254 "sikmadi"nin 75'i "sen havadasin", hepsi hc 55):
-- havada sniper tutarken Minimum hit chance gecici bu deger (0 = kapali). Sadece oldurecek atis kurali havada da gecerli;
-- loglarda havadan giden atislar %67-89 tuttu (bunlar hc >= 55 olanlardi).
-- V1.0.47: varsayilan 0 (havada da senin hc'n). Bu ayarin actigi hc < 55 havada scout atislari (V1.0.30-46): 12 atis,
-- 3 govde isabeti, 0 kafa, 0 oldurme; v46'da 4/4 spread (hc >= 55 havada: 3/5 isabet). Bedeli: havada hc 55 altinda yine sikmaz (V1.0.27 oncesi gibi).
menu.air_hc         = grp.defensive:slider("In-air hit chance (snipers, 0 = off)", 0, 100, 0, "%")

-- Ragebot. GameSense'in kendi resolver'i acilari cozmeye devam eder; bu katman bir dusmana resolver
-- yuzunden ("?" iskasi) iska gectikce sadece o dusmana karsi safe point'i yukseltir.
menu.resolver       = grp.resolver:switch("Adaptive resolver", true)
-- V1.0.46: cani 30 ve alti dusmana Force safe point (her cozumde gecerli nokta): her isabet olduruyor, resolver tahminine
-- gerek yok. V1.0.45 logunda 8 canli dusmana 3 takip atisi "correction" ile iskaladi (tum loglarda 40 atista 6).
-- Safe point bulunamazsa 0.5 sn sonra birakilir (ates kilitlenmez).
menu.low_hp_safe    = grp.resolver:switch("  » Finish low HP (<=30) with safe point", true, function() return on(menu.resolver) end)
-- GameSense'e ozel (NYKLE Resolver 2.5): Force safe point'in de cozemedigi dusmanda Force body yaw ile
-- aci hipotezleri denenir.
-- V1.0.77 (tum loglar, kafaya nisanli atislar: GameSense'in kendi resolver'i 1788 atista %51 kafa / %23 correction;
-- bizim zorladigimiz body yaw: kollar 60 atista %43 / %43, seri 8 atista %25 / %75, brute 7 atista %28 / %57; son
-- loglarda statik rakipte GS %60 / %18, kollar %28 / %52): varsayilan KAPALI. Kafa her rakipte GameSense'te; govde
-- yedegi (extended / yan durus) ve Force safe point seviyeleri calismaya devam eder. Kayitli config'te acik kaldiysa
-- ilk yuklemede bir kez kapatilir (nykle_win_gs_hyp77); onerilen ayarlar acikken zaten varsayilana doner.
menu.hypotheses     = grp.resolver:switch("  » Body yaw hypotheses (Force body yaw)", false, function() return on(menu.resolver) end)
menu.hyp_angle      = grp.resolver:slider("  » Hypothesis yaw limit", 10, 60, 58, DEG,
    function() return on(menu.resolver) and on(menu.hypotheses) end)
menu.hyp_chance     = grp.resolver:slider("  » Hypothesis min hit chance", 50, 100, 70, "%",
    function() return on(menu.resolver) and on(menu.hypotheses) end)
-- V1.0.29: kendi resolver (bkz. hypothesis.own): LBY / duvar tarafindan aci, GameSense'e karsi olculur.
menu.own_res        = grp.resolver:switch("  » Own resolver (LBY / cover side, measured vs GS)", true,
    function() return on(menu.resolver) and on(menu.hypotheses) end)
menu.own_explore    = grp.resolver:slider("  » Own resolver exploration", 0, 40, 15, "%",
    function() return on(menu.resolver) and on(menu.hypotheses) and on(menu.own_res) end)
menu.smart_baim     = grp.resolver:switch("Smart body aim", true)
menu.head_only      = grp.resolver:switch("Head unless body kills (snipers)", true)
-- V1.0.22 (V1.0.16-1.0.21 logu): 94 olumun 2 sn oncesinde "sikmadi" vardi, 71'inde govdeye 70+ (scout 85-87)
-- vurulabilirdi; 369 kafa olumunun 183'unde hic ates edilmemisti. Istek Min. damage 100 kalsin oldugu icin
-- varsayilan KAPALI: acarsan biri kafani gorurken ve kafa olduremezken govde 70+ icin Min. damage gecici 70.
menu.exposed_body   = grp.resolver:switch("  » Body 70+ while an enemy sees you", false, function() return on(menu.head_only) end)
-- V1.0.108 (istek: "deneyebilirsin"): siperli govde atisi (bkz. K.cover.rule). Yukaridaki secenegin siper sartli hali:
-- govde 70+ aliyor ama oldurmuyor, aimbot kafaya sikmadi ve yakininda guvenli nokta var -> Min. damage gecici 70, atistan
-- sonra sipere donus zorunlu. Varsayilan kapali. V1.0.109: deney listesinden cikti (bkz. K.xp.init, cover_body
-- yorumu); sadece sen acarsan calisir.
menu.cover_body     = grp.resolver:switch("  » Body 70+ when cover is near (then run to it)", false, function() return on(menu.head_only) end)
-- V1.0.26: scout DT iki mermi atar; govde 86 x 2 >= can ise cift oldurucudur, kafa beklenmez (bkz. apply_body_aim).
-- V1.0.45: geri geldi. V1.0.34'te "ikinci mermi yok" diye kaldirilmisti; ama V1.0.30-33'te 9 cift govde atisinin 7'si
-- oldurmeyle bitti (ikinci scout atisi ~1 sn sonra 8-27 canli dusmana), duello ortalamasi %51. Kaldirirken ornek
-- verilen v30 17:13:35 olum degil oldurmeydi.
-- V1.0.59: varsayilan KAPALI (kayitli config'te acik kaldiysa ilk config yuklemesinde bir kez kapatilir,
-- nykle_win_gs_dtpair59). Scout / AWP'de GameSense DT ikinci mermiyi hemen atmiyor (surgu ~1 sn; ayni saniyede ikinci
-- atis 90'da 1). V1.0.45'ten beri 27 cift govde atisi: ilk atista 0 oldurme, 2 sn icinde 23 olum (v58: 8/8 olum, 5'i
-- kafa, dusman 0.13-0.37 sn sonra vurdu). Ustelik senin Min. damage 100'unu 72-86'ya indiriyordu. Acarsan eski davranis.
menu.dt_pair        = grp.resolver:switch("  » DT pair counts as lethal (body x2 >= HP)", false, function() return on(menu.head_only) end)
menu.fake_body      = grp.resolver:switch("Snipers: lethal body on fake records", true)
-- V1.0.67: varsayilan ACIK, izlenmeyen grupta (bkz. apply_body_aim ext_md).
menu.ext_body       = grp.protect_raw:switch("Body vs extended/roll (all head angles missed)", true)
-- V1.0.79: kafa payi <= %35 (12+ sniper atisi, hafizada) olan rakibe sniper ile govde; izlenmeyen grup.
-- V1.0.105: varsayilan KAPALI (kayitli config'te acik kaldiysa ilk config yuklemesinde bir kez kapatilir,
-- nykle_win_gs_hider105). Kapali kolda can basina kill 0.48 -> 0.58 (90 / 91 can, z +1.7); ayni isi yapan ext_body
-- kapatilinca kill ikiye katlanmisti (z +2.6); 7 logda oldurmeyen isabetten sonraki 2 sn'de olum %57. Uc bulgu ayni
-- yonde: oldurmeyen govde atisi surgu boyunca seni acikta birakiyor. Acarsan eski davranis.
menu.hider_body     = grp.protect_raw:switch("Body vs head hiders (head share <= 35% over 12+ shots)", false)
-- V1.0.75: varsayilan ACIK (bkz. apply_resolver).
-- V1.0.78: varsayilan ACIK (bkz. apply_exploit, current.air_lc).
-- V1.0.80: DT durumlarinda (havada teleport acikken) DT havada kapanmaz, sarj inis teleportuna (current.air_dt); etiket
-- kayitli config anahtari oldugu icin degismedi. HS / DT'siz Binds durumlarinda V1.0.79 aynen.
menu.air_lc         = grp.protect_raw:switch("Air: break LC (DT / HS off in air, full fake lag)", true)
menu.side_gs        = grp.protect_raw:switch("Sideways static enemy: no forced body yaw (head to GS resolver)", true)
-- V1.0.81 (istek: "sonsuza kadar fix mi aticaz", "en mukemmel seyi bulana kadar devam edelim"): deney motoru. Acikken
-- her can bir kol (A = simdiki ayar, B = aday); aday olculerek kabul ya da reddedilir, kabul edilen kalici olur
-- (database). Izlenmeyen grupta: "Always use recommended settings" kapatmaz, eski config'te yoksa acik gelir.
menu.experiments    = grp.protect_raw:switch("Experiments (auto A/B test per life, keeps what wins)", true)
menu.xp_reset       = grp.protect_raw:button("Reset experiment results", function()
    if K.xp.reset ~= nil then
        K.xp.reset()
    end
end)
-- V1.0.81 (senin cfg'n: SSG 08 hit chance 55; paketteki 5 cfg'de 60-80, cogu 72-75. Tum GS loglari, yerdeki hedefe
-- scout: hc < 60 %55 isabet (209 atis), 60-69 %59 (268), 70-79 %71 (220), 90+ %75 (694); atislarin %28'i 70'in altinda):
-- yerdeyken scout'un Minimum hit chance'i en az bu deger (senin degerin daha yuksekse dokunulmaz). 0 = kapali; once
-- deney olarak olculur (aday "hc70"), kazanirsa kalici olur.
menu.scout_hc       = grp.protect_raw:slider("Scout hit chance floor on ground (0 = off)", 0, 100, 0, "%")
-- V1.0.102: seni goren biri varken taban (0 = ustteki taban); bkz. resolver.air_hitchance ve deney duel_hc70.
menu.duel_hc        = grp.protect_raw:slider("  » While an enemy sees you (0 = same floor)", 0, 100, 0, "%")
-- V1.0.102: scout / AWP'de iska olmadan da Prefer safe point (V1.0.47 kurali); deney sp_floor_off kapatip olcer.
menu.sniper_sp      = grp.protect_raw:switch("Snipers: Prefer safe point before any miss", true)
-- V1.0.103: bkz. resolver.unsafe_head ve deney unsafe_head.
menu.unsafe_head    = grp.protect_raw:switch("Snipers: shoot unsafe head points (Head off in Avoid unsafe hitboxes)", false)
-- V1.0.85 (butun GameSense loglari, mermi yedigin anlar: kendi atisindan 0.3-0.6 sn sonra DT'nin dolu oldugu an %7,
-- 0.6-1.0 sn'de %40, 1-2 sn'de %67; teleporttan sonra %7 / %29 / %55. Sarj 14 tick'te (0.22 sn) dolabilirken
-- GameSense vurulabilir hedef varken sarji erteliyor; DT bosken defensive de yok. Paylastigin paketteki iki lua
-- (gay-yaw, king) bunu havada aimbot'u kisa sure kapatarak asiyor.) Scout / AWP'de surgu cekilirken zaten ates
-- edemezsin: o sirada (silahin hazir olmasina 0.2 sn'den fazla varken) ve DT dolu degilken aimbot kapatilir, DT
-- dolunca ya da silah hazirlanirken geri acilir. Varsayilan kapali.
-- V1.0.86 SONUC: ise yaramiyor. Oyunda 21 olcum: aimbot kapaliyken de sarj ortalama 44 tick'te (0.69 sn) doldu, yani
-- GameSense'in atis sonrasi gecikmesi aimbot'a bagli degil; deney kolunda zarar da artti (0.48 -> 0.69). Aday listeden
-- cikarildi, secenek kapali kaliyor (acma).
menu.fast_charge    = grp.protect_raw:switch("Fast recharge: aimbot off while the bolt cycles and DT is empty (scout / AWP)", false)
-- V1.0.87 (istek: "aa egilirken daha iyi olmali", "hs yeme oranini dusurmeye calismaya devam etmeliyiz". V1.0.45+
-- GameSense loglari, yerde yenen 818 mermi: egik + yavasken (hiz <= 40) isabetlerin %22'si kafa, zarar 0.46 (276
-- mermi); egik + 41-90 hizda %39 / 0.49; ayakta hiz 0-40'ta %46 / 0.57, 41-90'da %54 / 0.69, 161+ kosarken %46 /
-- 0.50. Peek durumunda egik 371 mermi %33 kafa, ayakta 222 mermi %48. Kendi atisindan sonraki 1 sn'de egik %38 /
-- 0.53, ayakta %51 / 0.64.) Acikken: yerdeyken biri seni goruyorsa (ya da birazdan gorecekse) ve yavassan (yatay hiz
-- < 130; kosuyu kesmez) egilirsin; gorus bitince 12 tick sonra birakilir. Ziplama tusu, AI peek / Peek Assist tusu,
-- AFK, fake duck, merdiven ve silahsiz (bicak / bomba) durumlarda dokunmaz. Varsayilan kapali.
-- V1.0.89 SONUC: deney reddetti (25 / 25 can, mermi basina zarar 0.44 -> 0.53, kill dustu; egilen kolda neredeyse
-- hic sikamadin). Tablodaki fark kendi egildigin anlarin secilmis olmasindan geliyormus. Secenek kapali kaliyor (acma).
menu.seen_duck      = grp.protect_raw:switch("Duck when seen and slow (crouched + slow: 22% of hits to the head, standing 46%)", false)
-- V1.0.90 (istek: "ai peekin peekleyip olmesi, sikmamasi". Denetim, 315 AI peek: duellolarin %73'u kazaniliyor (genel
-- %46), isabetli peek'te olum %6, iskalida %34, atissizda %17. Rakibin defensive payi %0 iken kazanma %84, %51+ iken
-- %49 ve peek basina olum %40. Son alti logda atissiz peek %22 -> %38, cogu yola cikar cikmaz "aci kapandi".) Acikken
-- AI peek, rakibin kaydi sahteyken (defensive'in icinde) yola cikmaz; ilk gercek kayitta aci hala oradaysa cikar.
-- Deney motorunun adayi (peek_real); varsayilan kapali, motor acip kapatir.
menu.peek_real      = grp.protect_raw:switch("AI peek: start only on a real record (not while the enemy is in defensive)", false)
-- Dusman defensive'deyken (sahte kayit) aimbot gercek kayit gelene kadar (en fazla 14 tick) o dusmana ates
-- etmez. V1.0.8-1.0.21 varsayilan kapaliydi ("sikamiyor" sikayeti). V1.0.22: 956 atislik logda sahte kayda
-- giden 178 atis %57, gercek kayda giden %75 tuttu (correction iskasi %25'e karsi %9); scout'ta her iska
-- 1.25 sn. Varsayilan ACIK; duelloda / goruluyorken yine beklemez, 14 tick sinir ve 32 tick serbest ayni.
menu.wait_real      = grp.resolver:switch("Wait for real record (enemy defensive)", true)
menu.resolver_info  = grp.resolver:label(DIM_HEX .. "Per-enemy safe point / body aim from the player list.")

-- Builder
menu.state = grp.angles_raw:combo("State", STATES)

local AA_KEYS = {
    yaw_mode = true, yaw_left = true, yaw_right = true, ways = true,
    way1 = true, way2 = true, way3 = true, way4 = true, way5 = true,
    yaw_random = true, modifier = true, mod_random = true, mod_offset = true,
    body_yaw = true, body_fs = true, delay_random = true, limit_random = true,
    delay = true, left_limit = true, right_limit = true,
}

-- Builder ogeleri gorunurlugu kendisi yonetir (bkz. update_visibility); vis = false.
local function hidden_vis() return false end

for i, state in ipairs(STATES) do
    label_prefix = state .. " "
    local d = DEFAULTS[state]
    local special = i > MOVEMENT_STATES
    local id = "\n" .. state
    local s = {}
    if SPECIAL_INFO[state] ~= nil then
        s.info = grp.angles_raw:label(DIM_HEX .. SPECIAL_INFO[state] .. id, hidden_vis)
    end
    if i > 1 and not special then
        s.override = grp.angles:switch("Override" .. id, true, hidden_vis)
    end
    s.yaw_mode      = grp.angles:combo("Yaw mode" .. id, { "L&R", "X-Way" }, hidden_vis)
    s.yaw_left      = grp.angles:slider("Yaw left" .. id, -180, 180, d[1], DEG, hidden_vis)
    s.yaw_right     = grp.angles:slider("Yaw right" .. id, -180, 180, d[2], DEG, hidden_vis)
    s.ways          = grp.angles:slider("Ways" .. id, 3, 5, 3, nil, hidden_vis)
    for n = 1, 5 do
        s["way" .. n] = grp.angles:slider("Way " .. n .. id, -180, 180, WAY_DEFAULTS[n], DEG, hidden_vis)
    end
    -- Fake duck: paket ~14 tick bogulu, her pakette rastgele yaw (20) ve desync miktari (10) + rastgele taraf.
    local fd_state = state == "Fake duck"
    s.yaw_random    = grp.angles:slider("Yaw randomize" .. id, 0, 30, fd_state and 20 or 0, DEG, hidden_vis)
    s.modifier      = grp.angles:combo("Yaw modifier" .. id, MODIFIERS, hidden_vis)
    s.mod_random    = grp.angles:slider("Modifier randomize" .. id, 0, 60, 0, DEG, hidden_vis)
    s.mod_offset    = grp.angles:slider("Modifier offset" .. id, -180, 180, 0, DEG, hidden_vis)
    local static_default = special or fd_state
    local body_items
    if fd_state or state == "Safe head" then
        body_items = { "Random", "Static", "Jitter", "Off" }
    elseif static_default then
        body_items = { "Static", "Jitter", "Random", "Off" }
    else
        body_items = { "Jitter", "Static", "Random", "Off" }
    end
    s.body_yaw      = grp.angles:combo("Body yaw" .. id, body_items, hidden_vis)
    -- GameSense'in tek body freestanding modu var ("Freestanding body yaw"); sadece Static'te.
    s.body_fs       = grp.angles:combo("Body freestanding" .. id, fd_state and { "On", "Off" } or { "Off", "On" }, hidden_vis)
    -- Tam sirayla donen jitter'i resolver'lar yakalar; her donuste 0-1 paket rastgele bekleme bozar.
    s.delay_random  = grp.angles:slider("Delay randomize" .. id, 0, 5, static_default and 0 or 1, "t", hidden_vis)
    s.limit_random  = grp.angles:slider("Limit randomize" .. id, 0, 30, fd_state and 10 or 0, DEG, hidden_vis)
    s.delay         = grp.angles:slider("Jitter delay" .. id, 1, 10, d[3], "t", hidden_vis)
    s.left_limit    = grp.angles:slider("Left limit" .. id, 0, 60, d[4], DEG, hidden_vis)
    s.right_limit   = grp.angles:slider("Right limit" .. id, 0, 60, d[5], DEG, hidden_vis)

    local e = EXPLOIT_DEFAULTS[state]
    if e ~= nil then
        s.exploit_label      = grp.bexploit_raw:label(style.title(state .. " exploit") .. id, hidden_vis)
        s.exploit            = grp.bexploit:combo("Exploit" .. id, default_first(EXPLOITS, e[1]), hidden_vis)
        s.def_mode           = grp.bexploit:combo("Defensive" .. id, default_first(DEF_MODES, e[2]), hidden_vis)
        s.def_ticks          = grp.bexploit:slider("Defensive every" .. id, 2, 22, 14, "t", hidden_vis)
        s.hidden_pitch       = grp.bexploit:combo("Hidden pitch" .. id, default_first(HIDDEN_PITCHES, e[3]), hidden_vis)
        s.hidden_pitch_value = grp.bexploit:slider("Pitch value" .. id, -89, 89, 0, DEG, hidden_vis)
        s.hidden_yaw         = grp.bexploit:combo("Hidden yaw" .. id, default_first(HIDDEN_YAWS, e[4]), hidden_vis)
        s.hidden_yaw_value   = grp.bexploit:slider("Yaw value" .. id, -180, 180, 90, DEG, hidden_vis)
    end
    builder[state] = s
end
label_prefix = ""
-- Global ve Fake duck'in exploit ayari yok (Global AA'yi paylasir, fake duck'ta DT/HS calismaz).
menu.no_exploit  = grp.bexploit_raw:label(DIM_HEX .. "This state has no exploit settings.", hidden_vis)
menu.no_exploit2 = grp.bexploit_raw:label(DIM_HEX .. "(Global shares AA only, fake duck turns DT/HS off.)", hidden_vis)

-- Visuals (tercih; onerilen ayarlara girmez).
menu.indicators  = grp.indicators:switch("Crosshair indicators", true)
-- V1.0.90: duello danismani (bkz. K.adv): nisangahin ustunde SALDIR / DENK / SAVUN, kazanma tahmini ve sebebi.
menu.advisor     = grp.indicators:switch("Duel advisor (SALDIR / SAVUN + win chance)", true)
-- V1.0.92 (istek: "sag tarafta kalsin bundan sonra ... saldir saldirma seyini de azicik buyut"): gosterge hep
-- nisangahin sag ustunde; varsayilan boyut Medium (buyuk yazi; Small = V1.0.90'daki kucuk yazi).
menu.advisor_size = grp.indicators:combo("  » Advisor size", { "Medium", "Small", "Large" }, function() return on(menu.advisor) end)
menu.accent      = grp.indicators:color("Indicator color", { r = 150, g = 190, b = 255, a = 255 })
menu.arrows      = grp.indicators:switch("Manual arrows", true)
menu.arrow_color = grp.indicators:color("Arrow color", { r = 150, g = 190, b = 255, a = 255 })
menu.stats_panel = grp.indicators:switch("Stats panel", false)
-- V1.0.76 (istek: "solda neyin acik oldugunu goreyim, DT mi ne var, yesil yaziyordu, GS'ye ozel"): GameSense'in sol
-- gosterge listesi (renderer.indicator). Varsayilan acik.
menu.left_ind    = grp.indicators:switch("Left indicators (GameSense list: DT / HS / FD / DEF / MD ...)", true)
menu.res_panel   = grp.panel:switch("Resolver panel", true)
-- V1.0.39 (istek): varsayilan buyuk ve ekranin ortasinin biraz sag ustunde (binde 560 / 380).
-- V1.0.92 (istek: "orta biraz alt kisma al resolver olcumunu"): varsayilan ekranin ortasinda, nisangah gostergelerinin
-- altinda (binde 500 / 620). X tam 500 iken panel yatayda ortalanir (genisligi isme gore degisir); suruklenince
-- eskisi gibi sol kenarindan konumlanir.
menu.panel_size  = grp.panel:slider("  » Panel size", 70, 200, 160, "%", function() return on(menu.res_panel) end)
menu.panel_x     = grp.panel:slider("  » Panel position X", 0, 1000, 500, nil, function() return on(menu.res_panel) end)
menu.panel_y     = grp.panel:slider("  » Panel position Y", 0, 1000, 620, nil, function() return on(menu.res_panel) end)

-- Misc: clan tag (NYKLE Yaw'daki animasyonlu "Nykle.win") ve trash talk (NYKLE Yaw'daki cumlelerin
-- Ingilizcesi). Tercih: onerilen ayarlara girmez (kapatirsan kapali kalir); ikisi de varsayilan acik.
menu.clantag     = grp.clantag:switch("Clan tag: Nykle.win (animated)", true)
local function tt_on() return on(menu.trash_talk) end
-- V1.0.48: varsayilan KAPALI (istek). Kayitli config'te acik kaldiysa ilk config yuklemesinde bir kez kapatilir.
menu.trash_talk  = grp.trash:switch("Trash talk", false)
menu.tt_kill     = grp.trash:switch("  » On kill", true, tt_on)
menu.tt_headshot = grp.trash:switch("  » Kills: headshots only", false, function() return tt_on() and on(menu.tt_kill) end)
menu.tt_death    = grp.trash:switch("  » On death", true, tt_on)
menu.tt_chance   = grp.trash:slider("  » Chance", 1, 100, 100, "%", tt_on)
menu.tt_chat     = grp.trash:combo("  » Chat", { "All chat", "Team chat" }, tt_on)
-- Satirlar arasi bekleme: cumle uzunluguna gore (NYKLE Yaw: 2.3 sn, uzunluk / 24 (kill), / 20 (olum)).
menu.tt_delay    = grp.trash:slider("  » Message delay", 5, 50, 23, "s", tt_on, nil, 0.1)
menu.tt_info     = grp.trash:label(DIM_HEX .. "English lines; one message set at a time.", tt_on)

-- V1.0.18 (yOndery paketindeki jumpscout.lua): scout'la yerinde ziplarken GameSense'in Air strafe'i kapatilir.
-- Onerilen ayarlara girmez (kapatirsan kapali kalir).
menu.jump_scout  = grp.movement:switch("Jump scout (no air strafe on standing jump)", true)
-- V1.0.70 (istek: "bomba sis molotof alsin"): round basinda (DM'de dogusta) HE + sis + molotof (CT'de yangin bombasi)
-- satin alinir. Para yetmezse / alim kapaliysa oyun reddeder, zarari yok. Varsayilan acik.
menu.auto_buy    = grp.movement:switch("Auto buy grenades (HE + smoke + molotov)", true)
-- V1.0.71 (istek: "moly / bomba elimdeyken mouse'u adama tutunca ona atsin; molyde kalirsam sisi altima atsin"):
-- varsayilan acik.
-- V1.0.74 (kullanici: "granat yardimcisi kotu"): ikisi de varsayilan KAPALI; kayitli config'te acik kaldiysa bir kez kapatilir.
menu.nade_aim    = grp.movement:switch("Grenade helper: throw molly / HE at enemy under crosshair", false)
menu.nade_smoke  = grp.movement:switch("Grenade helper: smoke at feet when standing in fire", false)
-- V1.0.28: kalici sol el. Lua yuklenir yuklenmez cl_righthand 0 yazilir ve acik kaldikca oyle tutulur (oyun ya da
-- config geri cevirse de); kapatinca / script kaldirilinca senin eski degerin geri gelir.
menu.left_hand   = grp.movement:switch("Left hand (cl_righthand 0, permanent)", true)
-- V1.0.35 (istek: "aspect ratio 4:3, fps artsin"): r_aspectratio goruntuyu 4:3'e ceker (modeller genis gorunur).
-- Not: r_aspectratio tek basina FPS artirmaz (cozunurluk degismez); FPS'i "FPS boost" artirir (golgeler, 3D sky,
-- post-process, kirilan parca ve namlu isigi kapali). Ikisi de kapatinca / script kaldirilinca eski degerine doner.
menu.aspect      = grp.movement:combo("Aspect ratio", { "4:3", "Off", "5:4", "16:10" })
menu.fps_boost   = grp.movement:switch("FPS boost (shadows / 3D sky / post-process off)", true)
-- V1.0.59 (istek: "fps arttirma"): istege bagli, varsayilan KAPALI. cl_disable_ragdolls 1: olen oyuncular yere
-- yigilmadan kaybolur (coklu oldurme / round sonu fizik yukunu siler, 1% low'u iyilestirir). Hile bayrakli bir cvar
-- (set_raw ile yazilir); kapatinca / unload'da senin degerin geri yazilir.
-- V1.0.66: varsayilan ACIK (bkz. resolver.ping_spike).
menu.ping_off = grp.movement:switch("Disable ping spike (backtrack always 0t, more prediction misses)", true)
menu.fps_ragdolls = grp.movement:switch("  » Disable ragdolls (bodies vanish)", false, function() return on(menu.fps_boost) end)

-- GameSense'in kendi AA ayarlari: lua acikken gizli (lua bunlari kendisi yaziyor, menusu de ayni kutuda),
-- kapaliyken ve unload'da geri gorunur (angelwings'in yontemi).
local NATIVE_AA = {
    "aa_enabled", "pitch", "pitch_value", "yaw_base", "yaw", "yaw_offset", "yaw_jitter", "jitter_offset",
    "body_yaw", "body_value", "body_fs", "edge_yaw", "freestanding", "freestanding_key", "roll",
}
local native_shown = nil
set_native_visible = function(visible)
    if native_shown == visible then
        return
    end
    native_shown = visible
    for _, name in ipairs(NATIVE_AA) do
        if refs[name] ~= nil then
            pcall(ui.set_visible, refs[name], visible)
        end
    end
end

update_visibility = function()
    local enabled = on(menu.enabled)
    set_native_visible(not enabled)
    local tab = menu.tab ~= nil and menu.tab:get() or "Home"
    if menu.tab ~= nil then
        menu.tab:visibility(enabled)
    end
    for _, element in ipairs(all_elements) do
        if element.tab ~= nil and element.vis ~= hidden_vis then
            local shown = enabled and element.tab == tab and (element.vis == nil or element.vis())
            element:visibility(shown)
        end
    end
    if menu.accent ~= nil then
        menu.accent:visibility(enabled and tab == "Visuals" and on(menu.indicators))
    end
    if menu.arrow_color ~= nil then
        menu.arrow_color:visibility(enabled and tab == "Visuals" and on(menu.arrows))
    end

    local in_builder = enabled and tab == "Builder"
    local selected = menu.state ~= nil and menu.state:get() or "Global"
    local no_exploit = in_builder and builder[selected] ~= nil and builder[selected].def_mode == nil
    if menu.no_exploit ~= nil then
        menu.no_exploit:visibility(no_exploit)
        menu.no_exploit2:visibility(no_exploit)
    end
    for _, state in ipairs(STATES) do
        local s = builder[state]
        local shown = in_builder and state == selected
        local active = shown and (s.override == nil or s.override:get())
        for key, element in pairs(s) do
            if AA_KEYS[key] then
                element:visibility(active)
            else
                element:visibility(shown)
            end
        end
        if active then
            local xway = s.yaw_mode:get() == "X-Way"
            s.yaw_left:visibility(not xway)
            s.yaw_right:visibility(not xway)
            s.ways:visibility(xway)
            for n = 1, 5 do
                s["way" .. n]:visibility(xway and n <= (s.ways:get() or 3))
            end
            local body = s.body_yaw:get()
            local modded = s.modifier:get() ~= "Off"
            local desync = body ~= "Off"
            s.mod_offset:visibility(modded)
            s.mod_random:visibility(modded)
            s.delay:visibility(body == "Jitter" or body == "Random")
            s.delay_random:visibility(body == "Jitter" or body == "Random")
            s.left_limit:visibility(desync)
            s.right_limit:visibility(desync)
            s.limit_random:visibility(desync)
            s.body_fs:visibility(body == "Static")
        end
        if shown and s.def_mode ~= nil then
            local mode = s.def_mode:get()
            local hidden = mode ~= "Off"
            s.exploit:visibility(on(menu.auto_exploit))
            s.def_ticks:visibility(mode == "Tick based")
            s.hidden_pitch:visibility(hidden)
            s.hidden_pitch_value:visibility(hidden and s.hidden_pitch:get() == "Custom")
            s.hidden_yaw:visibility(hidden)
            s.hidden_yaw_value:visibility(hidden and s.hidden_yaw:get() == "Custom")
        end
    end
end

for _, element in ipairs({ menu.enabled, menu.tab, menu.auto_exploit, menu.ai_peek, menu.indicators, menu.arrows,
    menu.state, menu.spin, menu.safe_head, menu.anti_brute, menu.resolver, menu.hypotheses, menu.res_panel,
    menu.trash_talk, menu.tt_kill,
    -- V1.0.54: alt secenekleri olan diger anahtarlar (kapatinca alt ayarlar hemen gizlensin / acilsin).
    menu.avoid_backstab, menu.roll, menu.crouch_cap, menu.safe_recharge, menu.own_res, menu.head_only, menu.fps_boost }) do
    if element ~= nil then
        element:set_callback(function() pcall(update_visibility) end)
    end
end
for _, s in pairs(builder) do
    for _, key in ipairs({ "override", "yaw_mode", "ways", "modifier", "body_yaw", "def_mode", "hidden_pitch", "hidden_yaw" }) do
        if s[key] ~= nil then
            s[key]:set_callback(function() pcall(update_visibility) end)
        end
    end
end
update_visibility()

-- Kaydedilmis varsayilanlara don. Script yuklenince, her config yuklemesinden sonra ve acik oldugu surece
-- 64 tick'te bir: onerilen degerden farkli olan ayar geri alinir. Kapaliyken hicbir sey degistirilmez;
-- yuklemede kac ayarin farkli oldugu yazilir.
recommended_state = { every = 64, report = 30, pending = true, tick = -1000, reported = -huge, report_off = false }

apply_recommended = function()
    local rec = recommended_state
    rec.pending, rec.tick = false, tickcount()
    local enabled = on(menu.recommended)
    if not enabled and not rec.report_off then
        return
    end
    rec.report_off = false
    local count, example = 0, nil
    for _, item in ipairs(recommended) do
        -- V1.0.81: menudeki gercek deger (deneyin ezdigi deger "farkli ayar" sayilmasin).
        local value = item.element:raw()
        if value ~= nil and not same(value, item.value) then
            count = count + 1
            example = example or ("%s %s, onerilen %s"):format(item.label, tostring(value), tostring(item.value))
            if enabled then
                item.element:set(item.value)
            end
        end
    end
    if count == 0 then
        return
    end
    if not enabled then
        print(("[%s] Always use recommended settings kapali: %d ayar onerilenden farkli (orn. %s)"):format(
            SCRIPT, count, example))
        return
    end
    pcall(update_visibility)
    local now = realtime()
    if now < rec.reported or now - rec.reported >= rec.report then
        rec.reported = now
        print(("[%s] %d ayar onerilen degerine donduruldu (orn. %s)"):format(SCRIPT, count, example))
    end
end

if menu.recommended ~= nil then
    menu.recommended:set_callback(function()
        if on(menu.recommended) then
            pcall(apply_recommended)
        end
    end)
end
apply_recommended()
recommended_state.pending, recommended_state.report_off = true, true
if menu_failures > 0 then
    print(("[%s] toplam %d menu ogesi olusturulamadi"):format(SCRIPT, menu_failures))
end
end

-- Config yuklenince onerilen ayarlar yeniden kontrol edilir (asagida, olaylar bolumunde).

-------------------------------------------------------------------------------
-- Durum tespiti
-------------------------------------------------------------------------------

-- GameSense'te komut tuslari sayidir (0 / 1).
local function pressed(value)
    return value == true or value == 1
end

local function index_of(ent)
    if finite(ent) and ent > 0 then
        return ent
    end
    return nil
end

-- Canli, dormant olmayan dusmanlar (GameSense entity.get_players(true) olu ve dormant oyunculari vermez).
-- V1.0.54: tick basina bir kez kurulur (tick'te 7-10 cagri vardi); net_update_end / round / olum / dogusta silinir.
-- Cagiranlar donen tabloyu degistirmemeli.
K.enemy_cache = { tick = nil, list = nil }
local function enemy_list()
    local c, tk = K.enemy_cache, tickcount()
    if c.list ~= nil and c.tick == tk and tk > 0 then
        return c.list
    end
    local list = try(entity.get_players, true)
    local out = {}
    c.tick, c.list = tk, out
    if type(list) == "table" then
        for _, ent in ipairs(list) do
            if finite(ent) and alive(ent) and not dormant(ent) then
                out[#out + 1] = ent
            end
        end
    end
    return out
end
for _, event in ipairs({ "net_update_end", "level_init", "round_start", "player_death", "player_spawn" }) do
    pcall(client.set_event_callback, event, function() K.enemy_cache.list = nil end)
end

-- Diger dusmanlar: her guncellemede tehdit disindaki iki dusman sirayla kontrol edilir; bir dusmanin
-- gorusu K.OTHER_HOLD tick gecerli sayilir. Log icin: sight[index] = { first, last } = bir dusmanin kafani
-- kesintisiz gordugu ilk ve son tick (gap tick'ten uzun kesilen gorus yeni gorus, keep tick sonra unutulur).
K.SIGHT = { gap = 24, keep = 64, recent = 32 }

-- others[index] = dusmanin kafani en son gordugu tick; any = kisa sure icinde biri gordu; peeked = bir
-- dusman hareket ederek kafani gorecegi yere geliyor; edge = kafa kenari (birim); peeking = AI peek'in
-- su an peek attigi dusman; enemy_peek = kafani goren dusman sana peek atiyor; duel = aimbot'un en son
-- ates ettigi dusman.
local exposure = { available = trace_available, tick = -1000, now = false, soon = false,
    any = false, peeked = false, others = {}, turn = 0, sight = {}, facing = nil, edge = 3.5, peeking = nil,
    enemy_peek = false, fresh = 16, peek_speed = 120, duel = nil, duel_hold = 1.0 }
-- AA'nin baktigi tehdit (GameSense client.current_threat); tick basina bir kez okunur.
local current_threat, aa_threat
do
local threat_cache = { tick = nil, value = nil }
current_threat = function()
    local tick = tickcount()
    if threat_cache.tick ~= tick then
        local threat = try(client.current_threat)
        threat_cache.tick = tick
        threat_cache.value = (finite(threat) and threat > 0 and alive(threat)) and threat or nil
    end
    return threat_cache.value
end

-- GameSense'in tehdidi yoksa en yakin canli, dormant olmayan dusman (oyun loglarinda "tehdit yok" iken
-- havada kafadan vuruldun: AA hicbir dusmana gore donmuyordu).
aa_threat = function()
    local threat = current_threat()
    if threat ~= nil and not dormant(threat) then
        return threat
    end
    local tick = tickcount()
    if threat_cache.near_tick ~= tick then
        threat_cache.near_tick, threat_cache.near = tick, nil
        local mine = origin_of(local_player())
        if mine ~= nil then
            local best = huge
            for _, enemy in ipairs(enemy_list()) do
                local pos = origin_of(enemy)
                if pos ~= nil then
                    local dx, dy, dz = pos.x - mine.x, pos.y - mine.y, pos.z - mine.z
                    local distance = dx * dx + dy * dy + dz * dz
                    if distance < best then
                        best, threat_cache.near = distance, enemy
                    end
                end
            end
        end
    end
    return threat_cache.near or threat
end
end

-- Bir noktanin iki yani: from'dan bakis cizgisine dik, yatayda edge birim (kafanin kenarlari).
local function side_points(point, from, edge)
    local sx, sy = point.x - from.x, point.y - from.y
    local length = sqrt(sx * sx + sy * sy)
    if length < 1 then
        return {}
    end
    local ex, ey = -sy / length * edge, sx / length * edge
    return { vector(point.x + ex, point.y + ey, point.z), vector(point.x - ex, point.y - ey, point.z) }
end

-- Dusman kafana mermi gecirebiliyor mu. Merkez gorunmuyorsa kafanin iki yan kenarina da (exposure.edge
-- birim) iz atilir: dusmanin aimbot'u kafanin kenarina da ates eder.
local function head_visible_to(threat, eye, head, dx, dy, dz)
    local me = local_player()
    local point = vector(head.x + dx, head.y + dy, head.z + dz)
    local function hits(p)
        local damage = bullet_damage(threat, eye, p, me)
        return damage ~= nil and damage > 0
    end
    if hits(point) then
        return true
    end
    for _, p in ipairs(side_points(point, eye, exposure.edge)) do
        if hits(p) then
            return true
        end
    end
    return false
end

local update_exposure
do
-- K.LOOKAHEAD sonra kafa ne kadar yukari / asagi gidecek.
local function vertical_lookahead(lp, cmd)
    local vz
    if not on_ground(lp) then
        vz = velocity_of(lp).z
    elseif pressed(cmd.in_jump) then
        vz = K.JUMP_SPEED
    else
        return 0
    end
    local t = K.LOOKAHEAD
    return vz * t - 0.5 * K.GRAVITY * t * t
end

-- Dusmanin K.LOOKAHEAD sn sonraki goz konumu (yatay hiziyla); durgunsa nil.
-- V1.0.24 (V1.0.23 logu): kafaya gelen "gormedi" mermilerinin 22/23'unde vurulma aninda onun gozunden kafana
-- iz kapaliydi, 13'unde kaydi sahteydi (DEF geri): defensive'li dusman gordugumuz yerden degil, kaydinin
-- gerisinde kaldigi kadar ilerisinden ates ediyor. Kaydi sahteyse bakis o kadar (saniye) daha ileri alinir.
local function enemy_eye_ahead(enemy, eye)
    local v = velocity_of(enemy)
    if v.x * v.x + v.y * v.y < 400 then
        return nil
    end
    local ahead = K.LOOKAHEAD + (exposure.record_lag ~= nil and exposure.record_lag(enemy) or 0)
    return vector(eye.x + v.x * ahead, eye.y + v.y * ahead, eye.z)
end

    local function mark_sight(index, now)
        local s = exposure.sight[index]
        if s == nil or now < s.last or now - s.last > K.SIGHT.gap then
            exposure.sight[index] = { first = now, last = now }
        else
            s.last = now
        end
    end

    -- Bize peek atan dusman: kafani goruyor ve ya yeni gorundu ya da hizla hareket ediyor.
    local function peeking_us(enemy, index, now)
        local s = exposure.sight[index]
        if s ~= nil and now >= s.first and now - s.first <= exposure.fresh then
            return true
        end
        return speed2d(enemy) >= exposure.peek_speed
    end

    -- Kafa noktasi. Fake duck'ta kafa egilip kalkar; dusman kafayi ayakta yuksekliginde de gorur.
    local function own_head(lp)
        local head = hitbox_of(lp, 0)
        if head == nil then
            return nil
        end
        local base = fd_on() and origin_of(lp) or nil
        if base ~= nil and head.z < base.z + 64 then
            head = vector(head.x, head.y, base.z + 64)
        end
        return head
    end

    -- Tehdit disindaki bir dusmana bakis: kafani goruyorsa (ya da hiziyla birazdan gorecekse) others / sight
    -- isaretlenir, gormuyorsa kaydi silinir.
    local function visit(pick, head, now)
        local eye = eye_of(pick)
        if eye ~= nil and head_visible_to(pick, eye, head, 0, 0, 0) then
            exposure.others[pick] = now
            mark_sight(pick, now)
            exposure.enemy_peek = exposure.enemy_peek or peeking_us(pick, pick, now)
            return
        end
        local ahead = eye ~= nil and enemy_eye_ahead(pick, eye) or nil
        if ahead ~= nil and head_visible_to(pick, ahead, head, 0, 0, 0) then
            exposure.others[pick] = now
            exposure.peeked = true
        else
            exposure.others[pick] = nil
        end
    end

    -- V1.0.109: tek dusmana dogrudan bakis (sirasi beklenmez; whitelist beklemesi kullanir, bkz. resolver.wait_apply).
    -- Donus: kafani simdi goruyor mu. Gorduyse others / sight isaretlenir.
    exposure.check = function(enemy)
        local lp = local_player()
        local head = (exposure.available and lp ~= nil) and own_head(lp) or nil
        local eye = head ~= nil and eye_of(enemy) or nil
        if eye == nil or not head_visible_to(enemy, eye, head, 0, 0, 0) then
            return false
        end
        local now = tickcount()
        exposure.others[enemy] = now
        mark_sight(enemy, now)
        exposure.any = true
        return true
    end

    update_exposure = function(lp, cmd)
        if not exposure.available then
            return
        end
        local now = tickcount()
        if now >= exposure.tick and now - exposure.tick < K.EXPOSE_EVERY then
            return
        end
        exposure.tick = now
        exposure.now, exposure.soon, exposure.peeked, exposure.enemy_peek = false, false, false, false
        local head = own_head(lp)
        if head == nil then
            exposure.any, exposure.others = false, {}
            return
        end

        local threat = aa_threat()
        local threat_index = index_of(threat)
        if threat ~= nil and not dormant(threat) then
            local eye = eye_of(threat)
            if eye ~= nil then
                exposure.now = head_visible_to(threat, eye, head, 0, 0, 0)
                if exposure.now and threat_index ~= nil then
                    mark_sight(threat_index, now)
                    exposure.enemy_peek = peeking_us(threat, threat_index, now)
                end
                if not exposure.now then
                    local velocity = velocity_of(lp)
                    exposure.soon = head_visible_to(threat, eye, head, velocity.x * K.LOOKAHEAD,
                        velocity.y * K.LOOKAHEAD, vertical_lookahead(lp, cmd))
                end
                if not exposure.now and not exposure.soon then
                    local ahead = enemy_eye_ahead(threat, eye)
                    exposure.peeked = ahead ~= nil and head_visible_to(threat, ahead, head, 0, 0, 0)
                    exposure.soon = exposure.peeked
                end
            end
        end

        local present, candidates = {}, {}
        for _, enemy in ipairs(enemy_list()) do
            if enemy ~= threat_index then
                present[enemy] = true
                candidates[#candidates + 1] = enemy
            end
        end
        -- V1.0.109 (C6 benzetimi): tehdit disindaki dusmanlar guncelleme basina ikiser sirayla bakiliyordu; seni gormeye
        -- baslayan dusman 6 dusmanda 5, 11'de 9, 16'da 15 tick gec fark ediliyordu (tehdit 1 tick'te) ve vurdugunda log
        -- "gormedi" diyordu. Simdi guncelleme basina adaylarin ucte biri (en az 3, en fazla 5): tam tur 6 dusmanda 4,
        -- 11'de 6, 16+'da 6-10 tick. Tehdit degistiyse eski tehdide ilk bakilir: seni hala goruyorsa (2 -> 3 gecisinde 2
        -- goruyorken) 2-8 tick "kimse gormuyor" sayilmaz.
        local count = #candidates
        local budget = min(count, max(3, min(5, floor((count + 2) / 3))))
        local prev = exposure.prev_threat
        exposure.prev_threat = threat_index
        if prev ~= nil and prev ~= threat_index and present[prev] and budget > 0 then
            visit(prev, head, now)
            budget = budget - 1
        end
        for _ = 1, budget do
            exposure.turn = exposure.turn % count + 1
            visit(candidates[exposure.turn], head, now)
        end
        exposure.any = false
        for index, seen in pairs(exposure.others) do
            if not present[index] or now < seen or now - seen > K.OTHER_HOLD then
                exposure.others[index] = nil
            else
                exposure.any = true
            end
        end
        for index, s in pairs(exposure.sight) do
            if now < s.last or now - s.last > K.SIGHT.keep then
                exposure.sight[index] = nil
            end
        end
    end
end

-- Herhangi bir dusman kafani goruyor ya da tehdit birazdan gorecek. Kafanin yanindan mermi atan dusman
-- (bkz. bullet_impact) izler onu gormese bile seni goruyor demektir.
local seen_by_enemy, recent_shooter, duel_target
do
    local function shot_recently(hold)
        local now = tickcount()
        return exposure.shot ~= nil and now >= exposure.shot.tick and now - exposure.shot.tick <= hold
    end

    seen_by_enemy = function()
        return exposure.now or exposure.soon or exposure.any or shot_recently(32)
    end

    -- Tehdit seni gormuyorken son 1 sn icinde kafana ates eden dusman; yoksa nil.
    recent_shooter = function()
        if exposure.now or exposure.soon or not shot_recently(64) then
            return nil
        end
        local ent = exposure.shot.index
        if alive(ent) and not dormant(ent) then
            return ent
        end
        return nil
    end

    -- Aimbot'un son duel_hold sn icinde ates ettigi dusman, hayattaysa ve kafani goruyorsa; yoksa nil.
    duel_target = function()
        local d = exposure.duel
        local now = realtime()
        if d == nil or now < d.time or now - d.time > exposure.duel_hold then
            return nil
        end
        local ent = d.index
        if not alive(ent) or dormant(ent) then
            return nil
        end
        local tick, seen = tickcount(), exposure.others[ent]
        local sees = seen ~= nil and tick >= seen and tick - seen <= K.OTHER_HOLD
        local threat = aa_threat()
        if threat ~= nil and threat == ent then
            sees = exposure.now or exposure.soon
        end
        return sees and ent or nil
    end
end

-- Tehdit seni gormuyor ama baska bir dusman goruyorsa, en son goren o dusman; yoksa nil.
local function seeing_flanker()
    if exposure.now or exposure.soon or not exposure.any then
        return nil
    end
    local best, best_tick = nil, nil
    for index, seen in pairs(exposure.others) do
        if best_tick == nil or seen > best_tick then
            best, best_tick = index, seen
        end
    end
    if best ~= nil and alive(best) then
        return best
    end
    return nil
end

local detect_movement
do
    -- Histerezis: girme ve cikma esikleri farkli, boylece sinirda durum titremez.
    local MOVE_ENTER, MOVE_LEAVE = 10, 5
    local DUCK_ENTER, DUCK_LEAVE = 0.7, 0.5
    -- Yere indikten sonra bu kadar tick daha "havada" sayilir.
    local LANDING_TICKS = 3

    local motion = { ground_ticks = 64, moving = false, ducked = false }
    local peek = { until_tick = -1000 }

    detect_movement = function(lp, cmd)
        motion.ground_ticks = on_ground(lp) and min(motion.ground_ticks + 1, 64) or 0
        -- V1.0.79 (inceleme): gercek hava durumu (AA durumu Manual / Safe head / Freestanding olsa da, zipla engeli
        -- tusu iptal etse de); havada LC kirma buna bakar.
        exposure.airborne = motion.ground_ticks < LANDING_TICKS

        local speed = speed2d(lp)
        if speed > MOVE_ENTER then
            motion.moving = true
        elseif speed < MOVE_LEAVE then
            motion.moving = false
        end

        local duck = prop(lp, "m_flDuckAmount")
        duck = finite(duck) and duck or 0
        if duck > DUCK_ENTER then
            motion.ducked = true
        elseif duck < DUCK_LEAVE then
            motion.ducked = false
        end
        exposure.ducked = motion.ducked

        local crouching = motion.ducked or fd_on()
        if pressed(cmd.in_jump) or motion.ground_ticks < LANDING_TICKS then
            return crouching and "Air crouch" or "Air"
        end
        -- Fake duck peek'ten de once gelir: exploit calismadigi icin AA tek basina korur.
        if fd_on() then
            return "Fake duck"
        end
        -- Peek Assist tusu basili: sadece gercekten peek atarken (hareket ediyorsun ya da AI peek yuruyor /
        -- noktada bekliyor) Peek. Dururken tus basili olsa da durusun AA'si kalir (V1.0).
        -- V1.0.108: exposure.peeking sadece AI peek yururken / noktada beklerken dolu (tus, AFK ya da kendiliginden).
        if (afk.key() and motion.moving) or exposure.peeking ~= nil then
            return "Peek"
        end
        -- Hareket ederken tehdidin gorus alanina girmek = peek.
        if on(menu.auto_peek) and motion.moving then
            if seen_by_enemy() then
                peek.until_tick = tickcount() + K.PEEK_HOLD
            end
            local now = tickcount()
            if now >= peek.until_tick - K.PEEK_HOLD and now <= peek.until_tick then
                return "Peek"
            end
        end
        if crouching then
            return motion.moving and "Crouch move" or "Crouching"
        end
        if motion.moving then
            return slowwalk_on() and "Slow walk" or "Moving"
        end
        return "Standing"
    end
end

local function settings_for(state)
    local s = builder[state]
    if s.override ~= nil and not s.override:get() then
        return builder["Global"]
    end
    return s
end

local MELEE = { CKnife = true, CKnifeGG = true, CWeaponTaser = true }

-- Silahin sinif adi. R8, Desert Eagle ile ayni sinifi (CDEagle) kullandigi icin item index'ine (64)
-- bakilip "Revolver" olarak ayrilir.
-- V1.0.94: ayni olay cagrisi icinde oyuncu basina bir kez okunur (bkz. K.c).
local function weapon_class(ent)
    local C = K.c
    local live = C.live
    if live ~= nil and ent ~= nil and C.wc_g[ent] == live then
        return C.wc[ent]
    end
    local class = nil
    local weapon = weapon_of(ent)
    if weapon ~= nil then
        class = try(entity.get_classname, weapon)
        if type(class) ~= "string" then
            class = nil
        elseif class == "CDEagle" then
            local index = prop(weapon, "m_iItemDefinitionIndex")
            if finite(index) and bit.band(index, 0xFFFF) == 64 then
                class = "Revolver"
            end
        end
    end
    if live ~= nil and ent ~= nil then
        C.wc_g[ent], C.wc[ent] = live, class
    end
    return class
end

local function is_grenade(class)
    return class ~= nil and (class:find("Grenade", 1, true) ~= nil or class:find("Flashbang", 1, true) ~= nil
        or class:find("Molotov", 1, true) ~= nil or class:find("Decoy", 1, true) ~= nil
        or class:find("Incendiary", 1, true) ~= nil)
end

-- Silah lead sn icinde ates edebilecek mi: surgu, R8, sarjor degisimi ya da yeni alinmis silah. Okunamazsa
-- evet (hicbir sey engellenmez).
local function weapon_ready(lp, lead)
    local weapon = weapon_of(lp)
    if weapon == nil then
        return true
    end
    local clip = prop(weapon, "m_iClip1")
    if finite(clip) and clip == 0 then
        return false
    end
    local next_attack, player_next = prop(weapon, "m_flNextPrimaryAttack"), prop(lp, "m_flNextAttack")
    local at = max(finite(next_attack) and next_attack or 0, finite(player_next) and player_next or 0)
    return at - curtime() <= lead
end

-- V1.0.18: silah cekiliyor: oyuncunun m_flNextAttack'i lead sn'den ileride (GameSense / Source silah
-- cekerken kurar; sarjor degisiminde de kuruluyorsa orada da). Surgu (m_flNextPrimaryAttack) sayilmaz.
local function weapon_switching(lp, lead)
    local player_next = prop(lp, "m_flNextAttack")
    return finite(player_next) and player_next - curtime() > lead
end

-- Silah grubu (GameSense "Weapon type" adlari): rage ayarlarini sadece elindeki silahin grubu seciliyken
-- degistirmek icin.
local rage_scope
do
local WEAPON_TYPES = {
    CWeaponSSG08 = "SSG 08", CWeaponAWP = "AWP", Revolver = "R8 Revolver", CDEagle = "Desert Eagle",
    CWeaponSCAR20 = "G3SG1 / SCAR-20", CWeaponG3SG1 = "G3SG1 / SCAR-20", CWeaponTaser = "Zeus",
    CWeaponGlock = "Pistol", CWeaponHKP2000 = "Pistol", CWeaponP250 = "Pistol", CWeaponElite = "Pistol",
    CWeaponFiveSeven = "Pistol", CWeaponTec9 = "Pistol", CWeaponUSP = "Pistol", CWeaponCZ75a = "Pistol",
    CAK47 = "Rifle", CWeaponM4A1 = "Rifle", CWeaponAug = "Rifle", CWeaponSG556 = "Rifle", CWeaponFamas = "Rifle",
    CWeaponGalilAR = "Rifle", CWeaponNOVA = "Shotgun", CWeaponXM1014 = "Shotgun", CWeaponSawedoff = "Shotgun",
    CWeaponMag7 = "Shotgun", CWeaponMAC10 = "SMG", CWeaponMP7 = "SMG", CWeaponMP9 = "SMG", CWeaponP90 = "SMG",
    CWeaponBizon = "SMG", CWeaponUMP45 = "SMG", CWeaponM249 = "Machine gun", CWeaponNegev = "Machine gun",
}

-- Elindeki silahin grubu menude seciliyse onun adi ("all": GameSense surumunde silah grubu yok); degilse
-- nil (o tick rage ayarina yazilmaz: menude baska bir grubu inceliyor olabilirsin).
rage_scope = function(class)
    if refs.weapon_type == nil then
        return "all"
    end
    local expected = class ~= nil and WEAPON_TYPES[class] or nil
    local selected = try(ui.get, refs.weapon_type)
    if expected ~= nil and selected == expected then
        return selected
    end
    -- V1.0.109 (denetim C7): menu kapaliyken secici baska gruptaysa grup ayarli kurallar (Min. damage, hit chance,
    -- safe point, quick stop, avoid unsafe) sessizce yazilmiyordu. Dakikada en fazla bir satir, atlanan cagri sayisiyla.
    if expected ~= nil and type(selected) == "string" and on(menu.enabled) and try(ui.is_menu_open) ~= true then
        local note = K.scope_note
        note.n = note.n + 1
        local now = realtime()
        if note.at == nil or now < note.at or now - note.at >= 60 then
            print(("[%s] silah grubu: menude '%s' secili, elindeki silahin grubu '%s'; grup ayarli kurallar (Min. damage, hit chance, safe point, quick stop) bu sirada yazilmiyor (%d cagri)"):format(
                SCRIPT, selected, expected, note.n))
            note.at, note.n = now, 0
        end
    end
    return nil
end
end
K.scope_note = { at = nil, n = 0 }

-- Hedeften en az 35 birim yukaridaysak kafa onun icin acikta kalir.
local safe_head_active
do
    local function on_high_ground(lp)
        local threat = aa_threat()
        if threat == nil then
            return false
        end
        local mine, theirs = origin_of(lp), origin_of(threat)
        return mine ~= nil and theirs ~= nil and mine.z - 35 > theirs.z
    end

    local HIGH_GROUND_STATES = {
        ["Standing"] = true, ["Moving"] = true, ["Slow walk"] = true,
        ["Crouching"] = true, ["Crouch move"] = true, ["Peek"] = true,
    }

    safe_head_active = function(lp, move_state, class)
        if not on(menu.safe_head) then
            return false
        end
        if move_state == "Air crouch" then
            if on(menu.safe_air) then
                return true
            end
            if on(menu.safe_knife) and MELEE[class] then
                return true
            end
        end
        return HIGH_GROUND_STATES[move_state] == true and on(menu.safe_high) and on_high_ground(lp)
            and (not exposure.available or exposure.now)
    end
end

local function freestanding_allowed(move_state)
    local auto = on(menu.fs_auto) and (move_state == "Standing" or move_state == "Crouching")
    if not on(menu.freestanding) and not auto then
        return false
    end
    if (move_state == "Air" or move_state == "Air crouch") and on(menu.fs_air) then
        return false
    end
    if (move_state == "Crouching" or move_state == "Crouch move" or move_state == "Fake duck") and on(menu.fs_crouch) then
        return false
    end
    if move_state == "Slow walk" and on(menu.fs_slow) then
        return false
    end
    if (move_state == "Moving" or move_state == "Peek") and on(menu.fs_moving) then
        return false
    end
    return true
end

-- Freestanding kafayi saklayamadiysa (kafa yine de aciktaysa) normal hareket durumunun jitter'i kullanilir.
-- GameSense freestanding'in bir duvar bulup bulmadigini lua'ya vermez; gorus izi karar verir.
local function freestanding_has_target()
    return not (exposure.available and exposure.now)
end

-- DT sarji (GameSense'te API yok). Sarjliyken tickbase tick sayisinin sarj kadar gerisinde kalir: sarjsiz
-- (DT kapali ya da atistan hemen sonra) fark en yuksek; sarj doldukca fark azalir. base = sarjsiz fark
-- (en yuksek gorulen; DT kapaliyken tam olarak olculur), shift = base - simdiki fark. Beklenen sarj:
-- sv_maxusrcmdprocessticks - DT fake lag limit - 1 (varsayilan 14). value 0-1.
local charge = { base = nil, shift = 0, value = 0, expected = 14, offset = 0, round_no = 1 }

charge.update = function(lp, quiet)
    local tb = prop(lp, "m_nTickBase")
    if not finite(tb) then
        return
    end
    local offset = tb - tickcount()
    charge.offset = offset
    local latency = try(client.latency)
    local guess = floor((finite(latency) and latency or 0) / tick_interval() + 0.5) + 1
    if charge.base == nil or abs(offset - charge.base) > 64 then
        charge.base = max(offset, guess)
    end
    local maxshift = refs.maxshift ~= nil and get("maxshift") or 16
    local fakelag = refs.dt_fakelag ~= nil and get("dt_fakelag") or 1
    maxshift = finite(maxshift) and maxshift or 16
    fakelag = finite(fakelag) and fakelag or 1
    charge.expected = max(6, min(16, maxshift - fakelag - 1))
    if not dt_on() or offset > charge.base then
        charge.base = offset
        charge.flat_full = nil
        charge.low_n = 0
    end
    local shift = charge.base - offset
    -- Ping dustuyse base eskidi: sarj beklenenden fazla gorunmesin.
    if shift > charge.expected + 3 then
        charge.base = offset + charge.expected
        shift = charge.expected
        charge.flat_full = nil
    end
    charge.shift = max(0, shift)
    -- V1.0.43: sunucunun gercek sarj tavani gozlemden ogrenilir. V1.0.45: son 30 sn'deki en yuksek shift, en az 6
    -- (5 sn / 4 yogun anlarda yarim sarji "dolu" okuyordu: "DT %25 sh 1/14"); her roundda sifirlanir. V1.0.42 logunda (ping ~30) DT doluyken bile "DT %60" gorunuyordu: hayat boyu 7500 tick "yarim sarj",
    -- AI peek "DT sarj oluyor" diye bekliyordu.
    -- Saniye basina en yuksek shift tutulur, tavan son 5 saniyenin en yuksegi (sunucu degisince 5 sn'de uyar).
    -- V1.0.47 (v46: 10 roundun 5'i bastan sona "DT %70 sh 7/14", o roundlarda zorlanan defensive 0, teleport ve
    -- DT cifti kapali): tavan anlik shift'ten degil, 24 tick (~0.4 sn) TUTULAN shift'ten ogrenilir. Defensive
    -- tickbase dususu ve kirpma tick'i (<=15t) tavani 10'a cikarip duz 7'yi "yarim" okutuyordu.
    if dt_on() then
        local ring = charge.ring or {}
        charge.ring = ring
        charge.ring_i = (charge.ring_i or 0) % 24 + 1
        ring[charge.ring_i] = charge.shift
        local held = charge.shift
        for i = 1, 24 do
            local v = ring[i]
            if v ~= nil and v < held then
                held = v
            end
        end
        -- V1.0.48 (v42-v47: roundun ilk atisindan once sebepsiz okumalar 63 dolu / 133 yarim, sh 4-9'da 10-20 sn
        -- duz; atistan sonra 54 dolu / 9 yarim): taban (sarjsiz fark) yalnizca sarj harcaninca yukari duzeliyor,
        -- dogusta kayinca dolu DT "%60" okunuyordu. Sarj olan DT tick basina 1 artar: bosaltma sebebi (atis / aim
        -- 1.5 sn, teleport / DT acilisi 1 sn) yokken tutulan shift 32 tick +-1 duz kaldiysa o deger doludur.
        -- Sadece tavani dusurur; sebep penceresinde, taban yukari duzelince ve her round silinir.
        if not quiet then
            charge.flat_full, charge.flat_at, charge.flat_n = nil, nil, 0
            charge.low_n = 0
        elseif held >= 3 then
            charge.low_n = 0
            if charge.flat_at ~= nil and abs(held - charge.flat_at) <= 1 then
                charge.flat_n = charge.flat_n + 1
            else
                -- V1.0.50: tutulan shift ogrenilen "dolu"nun ustune ciktiysa o deger dolu degildi.
                if charge.flat_full ~= nil and held > charge.flat_full + 1 then
                    charge.flat_full = nil
                    charge.flat_clears = (charge.flat_clears or 0) + 1
                end
                charge.flat_at, charge.flat_n = held, 1
            end
            if charge.flat_n >= 32 then
                charge.flat_full = min(held, charge.flat_at)
            end
        else
            charge.flat_at, charge.flat_n = nil, 0
            -- V1.0.64 (denetim, v63b round 7: tum round "DT %0 sh 0/14", zorlanan defensive 0, yarim sarj 1700 tick):
            -- taban DT doluyken kayarsa shift 0-2'de takili kalir; onu duzeltecek bosaltmalar (zorlanan defensive,
            -- havada teleport) de dolu sarj istedigi icin hic olmaz. Calisan DT ~0.25 sn'de dolar: bosaltma sebebi
            -- yokken 2 sn (128 tick) boyunca tutulan shift 0-2 kaldiysa taban eskimistir, sarj beklenen degere alinir.
            charge.low_n = (charge.low_n or 0) + 1
            if charge.low_n >= 128 then
                charge.base = offset + charge.expected
                charge.shift = charge.expected
                charge.low_n = 0
                charge.low_fixes = (charge.low_fixes or 0) + 1
                for i = 1, 24 do
                    ring[i] = charge.expected
                end
            end
        end
        local sec = floor(realtime())
        local hist = charge.hist or {}
        charge.hist = hist
        hist[sec] = max(hist[sec] or 0, held)
        local peak = 0
        for k, v in pairs(hist) do
            if k < sec - 29 or k > sec then
                hist[k] = nil
            elseif v > peak then
                peak = v
            end
        end
        charge.peak = peak
    else
        charge.ring = nil
    end
    local full = max(1, min(10, charge.expected - 2, max(6, charge.peak or 10)))
    if charge.flat_full ~= nil then
        full = max(1, min(full, charge.flat_full))
    end
    charge.full = full
    charge.value = dt_on() and max(0, min(1, charge.shift / full)) or 0
    -- V1.0.36 log: DT ne zaman acildi (atissiz yarim sarjin kaynagi icin).
    local dt = dt_on()
    if dt and not charge.dt_was then
        charge.dt_since = realtime()
    end
    charge.dt_was = dt
end

-- Neverlose'daki rage.exploit:get() karsiligi: DT acikken 0-1 sarj, kapaliyken nil.
local function dt_charge()
    if not dt_on() then
        return nil
    end
    return charge.value
end

local function exploit_active()
    if hs_on() then
        return true
    end
    if not dt_on() then
        return false
    end
    return charge.value >= 1
end

local spin_active
do
    local enemies = { tick = -1000, alive = true }

    -- Dormant dusmanlar da sayilir; gorunmuyorlar diye spin'e gecmek tehlikeli.
    local function enemies_alive()
        local now = tickcount()
        if now >= enemies.tick and now - enemies.tick < 16 then
            return enemies.alive
        end
        enemies.tick = now
        local resource = try(entity.get_player_resource)
        local count = try(globals.maxplayers) or 64
        if resource == nil then
            enemies.alive = true
            return true
        end
        enemies.alive = false
        for i = 1, count do
            local state = prop(resource, "m_bAlive", i)
            if (state == 1 or state == true) and is_enemy(i) then
                enemies.alive = true
                break
            end
        end
        return enemies.alive
    end

    spin_active = function()
        if not on(menu.spin) then
            return false
        end
        if on(menu.spin_warmup) then
            local rules = try(entity.get_game_rules)
            local warmup = rules ~= nil and prop(rules, "m_bWarmupPeriod") or nil
            if warmup == 1 or warmup == true then
                return true
            end
        end
        return on(menu.spin_enemies) and not enemies_alive()
    end
end

local legit_use_active
do
    local OBJECTIVE_RANGE = 100

    -- CT olarak kurulu bombanin ya da bir rehinenin yanindaysak E'ye basili tutmak gercekten gerekli.
    local function near_objective(lp)
        if prop(lp, "m_iTeamNum") ~= 3 then
            return false
        end
        local mine = origin_of(lp)
        if mine == nil then
            return false
        end
        for _, class in ipairs({ "CPlantedC4", "CHostage" }) do
            local list = try(entity.get_all, class)
            if type(list) == "table" then
                for _, ent in ipairs(list) do
                    local pos = origin_of(ent)
                    if pos ~= nil then
                        local dx, dy, dz = mine.x - pos.x, mine.y - pos.y, mine.z - pos.z
                        if dx * dx + dy * dy + dz * dz < OBJECTIVE_RANGE * OBJECTIVE_RANGE then
                            return true
                        end
                    end
                end
            end
        end
        return false
    end

    local use = { start = nil }

    -- E'ye basili tutarken AA calismaya devam etsin (GameSense +use'ta AA'yi kapatir). Ilk tick'ler oyuna
    -- gecer ki kapi acma / silah alma bozulmasin; defuse ve rehine tasimaya hic karisilmaz.
    legit_use_active = function(lp, cmd)
        if not on(menu.legit_use) or not pressed(cmd.in_use) or near_objective(lp) then
            use.start = nil
            return false
        end
        local now = tickcount()
        if use.start == nil or use.start > now then
            use.start = now
        end
        if now - use.start >= 2 then
            pcall(function() cmd.in_use = 0 end)
        end
        return true
    end
end

-------------------------------------------------------------------------------
-- Anti-aim: anti-bruteforce
-------------------------------------------------------------------------------

local MANUAL_YAW = { Left = -90, Right = 90, Forward = 180 }

-- Anti-brute fazlari (Neverlose V1.0 ile ayni): her isabet / yakin kacan mermide bir sonrakine gecer.
-- Faz 1: Static'te tarafi cevirir, jitter'da desync'i yaw sirasinin tersine kaydirir. 2-3: kafa +-15
-- derece kayar. 4: desync tarafi her flip'te rastgele. 5: sabit desync, tarafi GameSense'in "Freestanding
-- body yaw"i secer (gercek kafa duvar tarafinda).
-- V1.0.23 (V1.0.16-1.0.21 logu, 1 100 mermi): 0-5 fazlarinin hepsi ayni kafa oranini yedi (Peek'te %32-43,
-- hepsinde %32-43): taraf / +-15 derece degistirmek resolver'in yazi-tura tahminini bozmuyor, cunku desync
-- hep 58-60 ve resolver +-58'i deniyor. 6-7: desync dusuk (32 / 41 derece): +-58 tahmininin ikisi de kafayi
-- bulmaz. Hangi fazin ise yaradigini grup basina ogrenme secer (yeni fazlar "denenmemis" sayilir, ilk firsatta
-- denenir); Stats > AA FAZ'da 6 ve 7 sutunlari.
local BRUTE_PHASES = {
    { invert = true,  scale = 1.0,  shift = 0 },
    { invert = false, scale = 1.0,  shift = 15 },
    { invert = true,  scale = 0.85, shift = -15 },
    { invert = false, scale = 1.0,  shift = 0, random = true },
    { invert = false, scale = 1.0,  shift = 0, freestand = true },
    { invert = false, scale = 0.55, shift = 0 },
    { invert = true,  scale = 0.7,  shift = 10 },
    -- V1.0.27 (abyss lua'sinin "Switch" body jitter'i): taraflar esit surmez, bir taraf asym paket daha uzun
    -- tutulur ve uzun taraf her 4 cevirmede yer degistirir; "her N tick'te bir ceviriyor" diye brute eden
    -- resolver periyodu tutturamaz. Digerleri gibi ogrenmeyle secilir.
    { invert = false, scale = 1.0,  shift = 0, asym = 2 },
}

-- enemies[key] = { stage, time, base, learned, last, shot_stage, name, seen }; anahtar Steam ID.
-- phases[grup][faz] = { shots, hits }; default[grup] = verisi olmayan dusmanlara uygulanan faz.
local brute = { enemies = {}, recent = nil, hurt = {}, phases = {}, default = {},
    groups = { "still", "move", "peek", "air" },
    group_of = { Moving = "move", ["Slow walk"] = "move", ["Crouch move"] = "move", Peek = "peek",
        Air = "air", ["Air crouch"] = "air" },
    group_label = { still = "yerde", move = "hareket", peek = "peek", air = "hava" },
    migrate = { peek = "move" } }

brute.reset_phases = function()
    for _, grp_name in ipairs(brute.groups) do
        brute.phases[grp_name], brute.default[grp_name] = {}, 0
        for phase = 0, #BRUTE_PHASES do
            brute.phases[grp_name][phase] = { shots = 0, hits = 0 }
        end
    end
end
brute.reset_phases()

brute.group_for = function(state)
    return brute.group_of[state] or "still"
end
-- Ogrenilenler GameSense'in database deposuna yazilir (Neverlose surumunden ayri anahtar).
local persist = { key = "nykle_win_gs_memory", every = 60, dirty = false, saved = -huge, session = 1 }

-- Oran (isabet + 2) / (mermi + 4) (sniper exploit icin).
brute.rate = function(stat)
    return (stat.hits + 2) / (stat.shots + 4)
end

-- Fazlar icin (V1.0): on bilgi 0.3, agirlik 8; ~%40'in ustunde vurulan faz yerine denenmemis olan denenir.
brute.phase_rate = function(stat)
    return (stat.hits + 2.4) / (stat.shots + 8)
end

local function brute_default(grp_name)
    local list, current_default = brute.phases[grp_name], brute.default[grp_name]
    local best, best_rate = 0, huge
    for phase = 0, #BRUTE_PHASES do
        local rate = brute.phase_rate(list[phase])
        if rate < best_rate - 1e-9 then
            best, best_rate = phase, rate
        end
    end
    if best ~= current_default and best_rate < brute.phase_rate(list[current_default]) - 0.1 - 1e-9 then
        return best
    end
    return current_default
end

-- Sayilar 40'i gecince yarilanir: son karsilasmalar agir basar.
brute.count = function(stat, hit)
    stat.shots = stat.shots + 1
    if hit then
        stat.hits = stat.hits + 1
    end
    if stat.shots > 40 then
        stat.shots, stat.hits = stat.shots / 2, stat.hits / 2
    end
    persist.dirty = true
end

local function record_phase(grp_name, phase, hit)
    local list = brute.phases[grp_name]
    if list == nil or list[phase] == nil then
        return
    end
    brute.count(list[phase], hit)
    local best = brute_default(grp_name)
    local previous = brute.default[grp_name]
    if best ~= previous then
        brute.default[grp_name] = best
        if on(menu.hit_log) then
            local chosen, left = list[best], list[previous]
            -- V1.0.20: hic mermi yememis faz "en az vurulan" degil, denenmemis (eskiden "0/0 kafa isabeti").
            if chosen.shots < 0.5 then
                print(("[%s] AA (%s): faz %d cok kafa yiyor (%d/%d kafa isabeti) -> verisi olmayan dusmanlara denenmemis faz %d"):format(
                    SCRIPT, brute.group_label[grp_name], previous, floor(left.hits + 0.5), floor(left.shots + 0.5), best))
            else
                print(("[%s] AA (%s): en az vurulan faz %d (%d/%d kafa isabeti) -> verisi olmayan dusmanlara faz %d"):format(
                    SCRIPT, brute.group_label[grp_name], best, floor(chosen.hits + 0.5), floor(chosen.shots + 0.5), best))
            end
        end
    end
end

-- V1.0.23: grupta kotu bilinen faz (en az bad_shots mermi, bad_rate ustu kafa; logda havada faz 1: 16/25 = %64,
-- faz 0: %35) dusman basina ilerlemede ve ogrenilen baslangicta atlanir, bir sonrakine gecilir. Grup
-- varsayilani zaten en az vurulan fazdir.
brute.bad_shots, brute.bad_rate = 12, 0.55
-- V1.0.52: faz istatistigi olcusu surumu (2 = kafa / tum kafa yakini mermiler, govde dahil).
brute.phase_v = 2

brute.known_bad = function(grp_name, phase)
    local list = brute.phases[grp_name]
    local stat = list ~= nil and list[phase] or nil
    return stat ~= nil and stat.shots >= brute.bad_shots and stat.hits / stat.shots >= brute.bad_rate
end

-- V1.0.45 (rakip "anti brute Claude'a bagli, randomize" diyordu): siradaki faz sabit +1 degil, rastgele (su anki
-- haric). allow_zero: taban icin 0 (varsayilan) da secilebilir. "Random anti-brute order" kapaliyken eski +1.
brute.next = function(current_phase, allow_zero)
    local n = #BRUTE_PHASES
    if menu.brute_random == nil or not on(menu.brute_random) then
        return allow_zero and (current_phase + 1) % (n + 1) or current_phase % n + 1
    end
    -- V1.0.52: 0'dan (allow_zero kapali) adimda son faz hic secilemiyordu (random(1, n-1), +1 kaymasi yok):
    -- V1.0.45-50 loglarinda faz 8 258 mermide 17 kez. Su anki faz aralik disindaysa tum aralik.
    local low = allow_zero and 0 or 1
    local inside = current_phase >= low and current_phase <= n
    local pick = random(low, inside and (n - 1) or n)
    if inside and pick >= current_phase then
        pick = pick + 1
    end
    return pick
end

brute.skip_bad = function(grp_name, phase)
    for _ = 0, #BRUTE_PHASES do
        if not brute.known_bad(grp_name, phase) then
            return phase
        end
        phase = (phase + 1) % (#BRUTE_PHASES + 1)
    end
    return phase
end

local function brute_entry_stage(entry, grp_name)
    if entry == nil then
        return brute.default[grp_name]
    end
    local now = realtime()
    local reset_after = menu.brute_reset ~= nil and menu.brute_reset:get() or 6
    if entry.stage > 0 and now >= entry.time and now - entry.time <= reset_after then
        return brute.skip_bad(grp_name, entry.stage)
    end
    if entry.learned then
        return brute.skip_bad(grp_name, entry.base)
    end
    return brute.default[grp_name]
end

-- Scout / AWP / R8 (tek atisli silahlar).
local SNIPERS = { CWeaponSSG08 = true, CWeaponAWP = true, Revolver = true }

-- Sniper'da hangi exploit daha az kafadan vurduruyor (Auto learn): kullanilan exploit en az 8 mermi gormeden degismez,
-- digerinin orani 0.1 daha iyiyse ona gecer.
-- V1.0.9: GameSense'te once DT. HS ile defensive zorlanamiyor (DT sarji yok; oyun logu: scout'ta HS iken
-- olumlerin hepsinde "HS LC, DEF yok"): scout'ta peek'e karsi defensive, havada air lag ve teleport hic
-- calismiyordu; DT ile calisir. Kesif: kullanilan exploit'te 8+ mermide kafa orani %40+ ve oteki hic
-- denenmemisse (4 mermiden az) oteki denenir (eskiden denenmemisin 0.5 on bilgisi yuzunden takili kaliyordu).
-- V1.0.15: "mermi" = dusmanin sana attigi her mermi: iska, govde ya da kafa (eskiden govde sayilmiyordu).
-- V1.0.16: kendi 4 mermisi olmayan exploit'e oran karsilastirmasiyla gecilmez, sadece kesifle (oyun logu:
-- "Hide shots 0/0, Double tap 4/4 -> Hide shots"; denenmemisin 0.5 on bilgisi 4 mermide DT'yi kapatiyordu).
-- V1.0.17: kullanilan exploit kendi 8 mermisini gormeden birakilmaz (oyun logu: hafizada DT 4/4, HS 27 mermide
-- 10 kafa kalmisti; DT secilmedigi icin 4 mermisi hic artmadi, her yuklemede yine Hide shots). Yuklemede once
-- DT secilir, 8 mermiye kadar veri toplar, sonra karsilastirilir.
-- V1.0.24 (V1.0.16-1.0.23 loglari, 1 100 mermi): HS acikken kafa orani %45 (208 mermi), DT'de %36 (898);
-- Peek'te %45 / %38, havada %76 / %52. Ogrenme 60 mermilik kendi sayimiyla ("DT 19/28 -> Hide shots") butun
-- oturumu HS'ye cevirdi (V1.0.23 logu: 70 mermi, %43 kafa, zorlanan defensive / teleport / peek korumasi
-- hic calismadi). Varsayilan artik "Same as state" (DT); Auto secilirse esikler yuksek: oteki en az 16, kendisi
-- en az 24 mermi, gecis farki 0.15.
local sniper = { stats = { hs = { shots = 0, hits = 0 }, dt = { shots = 0, hits = 0 } }, choice = "dt", min_shots = 16,
    stay_shots = 24, explore_shots = 24, explore_rate = 0.45, margin = 0.15 }

sniper.mode = function(class)
    if not SNIPERS[class] or fd_on() then
        return nil
    end
    if dt_on() then
        return "dt"
    end
    if hs_on() then
        return "hs"
    end
    return nil
end

sniper.decide = function()
    local mine = sniper.stats[sniper.choice]
    if mine.shots < sniper.stay_shots then
        return sniper.choice, false
    end
    local other = sniper.choice == "hs" and "dt" or "hs"
    if sniper.stats[other].shots < sniper.min_shots then
        if mine.shots >= sniper.explore_shots and mine.hits / mine.shots >= sniper.explore_rate then
            return other, true
        end
        return sniper.choice, false
    end
    local hs, dt = brute.rate(sniper.stats.hs), brute.rate(sniper.stats.dt)
    if sniper.choice == "hs" and dt < hs - sniper.margin then
        return "dt"
    elseif sniper.choice == "dt" and hs < dt - sniper.margin then
        return "hs"
    end
    return sniper.choice
end

-- Sunucu exploit'li atisi reddediyor mu (V1.0.8, oyun logu: Hide shots acikken arka arkaya "damage
-- rejection"): lua'nin kendi lag'i yokken ayni exploit'le (HS / DT) atilan son 4 atisin 3'u 120 sn icinde
-- damage rejection / unregistered shot ise ve en az 2 farkli dusmanda -> sniper'larda (Auto) o exploit 5 dk
-- kullanilmaz, oteki secilir.
-- V1.0.19 (V1.0.17 logu, 3 saat): eski kural "60 sn'de 2 ret" idi. Ret orani HS'de %9 (311 atista 28), DT'de
-- %14 (35'te 5); yani HS'ye ozgu degil. 4 kez tetiklenip sniper'i toplam 20 dk DT'de birakti; o sirada
-- dusman mermilerinin %64'u kafaya geldi (HS'de %38). Tetiklerin 3'u ayni dusmana 1-3 sn arayla iki ret
-- (o dusmanin kaydi / pingi; V1.0.17'de Haise, bu logda Elmaci 43 atista 9 ret). Yeni kural V1.0.10-1.0.17 loglarinin
-- hicbirinde tetiklenmiyor; sunucu HS'yi gercekten reddediyorsa 3 atista yakalar.
sniper.recent, sniper.avoid = { hs = {}, dt = {} }, { hs = -1000, dt = -1000 }
sniper.REJECT = { last = 4, need = 3, window = 120, distinct = 2 }

sniper.avoided = function(mode)
    local until_time, now = sniper.avoid[mode], realtime()
    return until_time ~= nil and now < until_time and now >= until_time - 300
end

-- Her atisin sonucu (reason nil = isabet). Olum ("death") cagrilmaz.
sniper.reject = function(mode, reason, target)
    local list = sniper.recent[mode]
    if list == nil then
        return
    end
    local rule, now = sniper.REJECT, realtime()
    list[#list + 1] = { time = now, rejected = reason == "damage rejection" or reason == "unregistered shot",
        who = target ~= nil and player_id(target) or "?" }
    while #list > rule.last do
        table.remove(list, 1)
    end
    local count, distinct, seen = 0, 0, {}
    for _, shot in ipairs(list) do
        if shot.rejected and now >= shot.time and now - shot.time <= rule.window then
            count = count + 1
            if not seen[shot.who] then
                seen[shot.who], distinct = true, distinct + 1
            end
        end
    end
    if count >= rule.need and distinct >= rule.distinct and not sniper.avoided(mode) then
        sniper.avoid[mode], sniper.recent[mode] = now + 300, {}
        if on(menu.shot_log) then
            print(("[%s] sunucu %s ile atilan atislari reddediyor (son %d atisin %d'i, %d dusmanda, son: %s) -> sniper'da 5 dk %s"):format(
                SCRIPT, mode == "hs" and "Hide shots" or "Double tap", #list, count, distinct, reason,
                mode == "hs" and "Double tap" or "Hide shots"))
        end
    end
end

sniper.summary = function()
    local hs, dt = sniper.stats.hs, sniper.stats.dt
    return ("Hide shots %d/%d, Double tap %d/%d kafa isabeti -> %s"):format(floor(hs.hits + 0.5),
        floor(hs.shots + 0.5), floor(dt.hits + 0.5), floor(dt.shots + 0.5),
        sniper.choice == "hs" and "Hide shots" or "Double tap")
end

sniper.record = function(mode, hit)
    local stat = mode ~= nil and sniper.stats[mode] or nil
    if stat == nil then
        return
    end
    brute.count(stat, hit)
    local choice, exploring = sniper.decide()
    if choice ~= sniper.choice then
        sniper.choice = choice
        if on(menu.hit_log) then
            -- V1.0.59: secim sadece "Auto (learn)"da uygulanir; baska ayarda satir etkisiz oldugunu soyler.
            local setting = menu.sniper_exploit:get()
            print(("[%s] sniper exploit: %s%s%s"):format(SCRIPT, sniper.summary(),
                exploring and " (deneme: oteki hic denenmedi)" or "",
                setting ~= "Auto (learn)" and (" (ayar: %s, etkisiz)"):format(tostring(setting)) or ""))
        end
    end
end

-- Kalici oyuncu kimligi: Steam ID (entity.get_steam64). Bot ya da okunamayan Steam ID'de isim, o da
-- yoksa slot.
-- V1.0.94: slot basina ~2000 olay cagrisi (1-2 sn) saklanir (25 rakipte tick basina 103 kez okunuyordu); oyuncu
-- baglaninca / ayrilinca ve harita degisince silinir (asagida "kimlik onbellegi").
player_id = function(ent)
    if ent == nil then
        return nil
    end
    local C = K.c
    local live = C.live
    local g = C.pid_g[ent]
    if live ~= nil and g ~= nil and live >= g and live - g < 2000 then
        return C.pid[ent]
    end
    local id = nil
    local steam = try(entity.get_steam64, ent)
    if steam ~= nil then
        local text = type(steam) == "number" and ("%.0f"):format(steam) or tostring(steam)
        if #text > 4 and text ~= "0" and not text:find("BOT", 1, true) then
            id = "s:" .. text
        end
    end
    if id == nil then
        local name = player_name(ent)
        id = name ~= "?" and ("n:" .. name) or ("i:" .. tostring(ent))
    end
    if live ~= nil then
        C.pid_g[ent], C.pid[ent] = live, id
    end
    return id
end
for _, event in ipairs({ "player_connect_full", "player_disconnect", "level_init" }) do
    listen(event, protect("kimlik onbellegi", function()
        local C = K.c
        C.pid_g = {}
        if event == "level_init" then
            -- Harita degisince varlik numaralari yeniden dagitilir: varlik basina tutulan tablolar buyumesin.
            C.pg, C.pa, C.pb, C.pc = {}, {}, {}, {}
            C.hg, C.hv, C.plg, C.plv = {}, {}, {}, {}
        end
    end))
end

local function memory_entry(map, id, ent, make)
    local entry = map[id]
    if entry == nil then
        local count, oldest_id, oldest = 0, nil, huge
        for key, value in pairs(map) do
            count = count + 1
            if value.seen < oldest then
                oldest_id, oldest = key, value.seen
            end
        end
        if count >= K.MEMORY_LIMIT and oldest_id ~= nil then
            map[oldest_id] = nil
        end
        entry = make()
        map[id] = entry
    end
    entry.name, entry.seen = player_name(ent), realtime()
    return entry
end

local function brute_entry(ent, fallback_key)
    local key = player_id(ent) or fallback_key
    return key, memory_entry(brute.enemies, key, ent, function()
        return { stage = 0, time = 0, base = 0, learned = false, last = nil, shot_stage = nil }
    end)
end

-- Faz, kafani goren dusmana gore secilir (bkz. face_target: AA de ona doner).
local function brute_target()
    return duel_target() or recent_shooter() or seeing_flanker() or aa_threat()
end

local function threat_stage(grp_name)
    local threat = brute_target()
    local key = threat ~= nil and player_id(threat) or nil
    if key == nil then
        return brute_entry_stage(brute.recent ~= nil and brute.enemies[brute.recent] or nil, grp_name)
    end
    local entry = brute.enemies[key]
    if entry ~= nil then
        entry.seen = realtime()
    end
    return brute_entry_stage(entry, grp_name)
end

-------------------------------------------------------------------------------
-- Adaptive resolver
-------------------------------------------------------------------------------

-- Acilari GameSense'in kendi resolver'i cozer. Bu katman aim_hit / aim_miss sonuclarina bakar: "?" iskasi
-- (GameSense'te nedeni bilinmeyen iska = resolver; Neverlose'da "correction") sayilir. Bir dusmana karsi,
-- ATES ANINDAKI hareket durumunda son K.RESOLVER_WINDOW sonuctaki resolver iskasi sayisi seviyedir:
--   1 -> "Prefer safe point" (silahin rage ayari, tek ayar: Neverlose'daki gibi hedefin seviyesine gore)
--   2 -> oyuncu listesinde SADECE o dusmana "Override safe point: On" (Force)
--   3 -> (GameSense'e ozel, NYKLE Resolver 2.5) Force'ta da 3+ iska ya da Force ates engelliyorsa: o
--        dusmana Force body yaw hipotezleri (+limit / -limit / 0 / +limit/2 / -limit/2); kafa isabeti alan
--        aci tutulur, iskalayan aci birakilir, hepsi denenince GameSense'in resolver'ina donulur.
local SAFE_POINT_LEVELS = { [0] = "Default", "Prefer", "Force", "Hypothesis" }

local resolver = { players = {}, shots = {}, aim_target = nil, aim_time = -1000, stalls = {}, prior_logged = {},
    jittery = {}, body_stalls = {}, open_cache = {},
    -- Kendi lag'imiz sirasinda (DEF / LC / TP) sunucuda gecmeyen atislar: ayni turden ikisi 10 sn icinde
    -- olursa o lag 10 sn durur.
    unreg = { DEF = {}, LC = {}, TP = {} }, unreg_window = 10, unreg_pause = 10, tp_window = 0.3,
    pause = { DEF = -1000, LC = -1000, TP = -1000 },
    lag_names = { DEF = { "defensive", "zorlanan defensive" }, LC = { "Break LC", "Hide shots Break LC" },
        TP = { "teleport", "teleport sonrasi" } } }

resolver.paused = function(kind)
    local stop, real = resolver.pause[kind], realtime()
    return stop ~= nil and real >= stop - resolver.unreg_pause and real < stop
end

-- Dusman takibi: simulasyon zamani, konum ve bakis yonu her tick izlenir (Neverlose V1.0 ile ayni):
--  defensive: simulasyon zamani gordugumuz en yuksek degerin gerisine dustu (sahte kayit).
--  lc: iki guncelleme arasinda 64 birimden fazla yer degistirdi.
--  jitter: son gercek guncellemeler arasindaki ortalama yaw degisimi (sadece gercek kayitlardan).
--  pattern: yaw degisimlerinin YONUNE gore AA deseni (NYKLE Resolver 2.5'teki gibi isaretli farklar):
--    "jitter" 25+ derecelik degisimler sirayla saga-sola (gecikmeli jitter'daki aradaki kucuk farklar
--    sayilmaz), "spin" hep ayni yone (yavas spin: toplam 60+), "xway" son 8 acida 3-5 ayri aci kumesi
--    (3-way / 5-way, 30+ derece aralik), "random" buyuk degisimler duzensiz (skitter / random jitter),
--    "static" hic buyuk degisim yok; ayni sonuc iki guncelleme ust uste cikinca desen degisir. Jitter, xway
--    ve random cok tarafli desenlerdir (MULTI): sabit bir body yaw onlarin ancak bir kismini tutar.
--  fakeduck: yerde, egilme yarim ve paketler bogulu iki guncelleme ust uste.
local enemy_watch = { list = {}, hold = 16, samples = 6, jitter_memory = 60, pattern_big = 25,
    yaw_samples = 8, group_gap = 12, fd_low = 0.05, fd_high = 0.95, fd_choke = 6, fd_hold = 32,
    multi = { jitter = true, xway = true, random = true },
    patterns = { "jitter", "static", "spin", "xway", "random" } }
do
    local function eye_yaw(ent)
        local _, yaw = prop(ent, "m_angEyeAngles")
        if finite(yaw) then
            return yaw
        end
        yaw = prop(ent, "m_angEyeAngles[1]")
        if finite(yaw) then
            return yaw
        end
        return nil
    end

    -- Hafizada fake duck yaptigi bilinen dusman tek guncellemede isaretlenir (digerleri iki guncelleme ust uste).
    local function fresh(sim, enemy)
        local key = player_id(enemy)
        local habit = key ~= nil and resolver.habit(resolver.players[key]) or nil
        return { sim = sim, max_sim = sim, origin = origin_of(enemy), yaw = eye_yaw(enemy), deltas = {},
            def_tick = -1000, lc_tick = -1000, fd_tick = -1000, fd_count = 0,
            fd_need = (habit ~= nil and habit.fd >= 0.15) and 1 or 2,
            yaws = {}, pattern = nil, proposal = nil, proposal_n = 0 }
    end

    -- Son acilarin kac ayri kumede toplandigi (aralarinda group_gap'ten buyuk bosluk) ve araligi.
    local function yaw_groups(yaws)
        if #yaws < 6 then
            return nil
        end
        local base, rel = yaws[#yaws], {}
        for i, y in ipairs(yaws) do
            rel[i] = (y - base + 180) % 360 - 180
        end
        table.sort(rel)
        local groups, last = 0, nil
        for _, v in ipairs(rel) do
            if last == nil or v - last > enemy_watch.group_gap then
                groups = groups + 1
            end
            last = v
        end
        return groups, rel[#rel] - rel[1]
    end

    local function classify(t)
        local deltas = t.deltas
        if #deltas < 4 then
            return nil
        end
        local big, flips, same, prev, pos, neg, total = 0, 0, 0, nil, 0, 0, 0
        for _, d in ipairs(deltas) do
            total = total + abs(d)
            if d > 0 then
                pos = pos + 1
            elseif d < 0 then
                neg = neg + 1
            end
            if abs(d) >= enemy_watch.pattern_big then
                big = big + 1
                local sign = d > 0
                if prev ~= nil then
                    if sign ~= prev then
                        flips = flips + 1
                    else
                        same = same + 1
                    end
                end
                prev = sign
            end
        end
        if big >= 3 and (flips >= big - 1 or (big >= 5 and flips >= big - 2)) then
            return "jitter"
        end
        if big >= 3 and same >= big - 1 then
            return "spin"
        end
        if (pos == #deltas or neg == #deltas) and total >= 60 then
            return "spin"
        end
        local groups, span = yaw_groups(t.yaws)
        if groups ~= nil and groups >= 3 and groups <= 5 and span >= 30 then
            return "xway"
        end
        if big >= 3 then
            return "random"
        end
        if big == 0 then
            return "static"
        end
        return nil
    end

    -- Karar verilemeyen guncelleme (tek bir donus gibi) deseni degistirmez.
    local function observe(t)
        local proposal = classify(t)
        if proposal == nil then
            return
        end
        if proposal == t.proposal then
            t.proposal_n = t.proposal_n + 1
        else
            t.proposal, t.proposal_n = proposal, 1
        end
        if t.proposal_n >= 2 then
            t.pattern = proposal
        end
    end

    local function ducking_fake(enemy, choked)
        local flags, duck = prop(enemy, "m_fFlags"), prop(enemy, "m_flDuckAmount")
        return finite(flags) and bit.band(flags, 1) ~= 0 and finite(duck)
            and duck > enemy_watch.fd_low and duck < enemy_watch.fd_high and choked >= enemy_watch.fd_choke
    end

    enemy_watch.update = function()
        local now = tickcount()
        local present = {}
        for _, enemy in ipairs(enemy_list()) do
            local sim = prop(enemy, "m_flSimulationTime")
            if finite(sim) then
                present[enemy] = true
                local t = enemy_watch.list[enemy]
                if t == nil or abs(sim - t.max_sim) > 1 then
                    enemy_watch.list[enemy] = fresh(sim, enemy)
                elseif sim ~= t.sim then
                    -- Log icin: iki guncelleme arasi tick (1 = bogma yok, 4 = 3 tick bogma, eksi = geri / defensive).
                    t.step = floor((sim - t.sim) / tick_interval() + 0.5)
                    local fake = sim < t.max_sim
                    if fake then
                        t.def_tick = now
                    else
                        t.max_sim = sim
                    end
                    if ducking_fake(enemy, (sim - t.sim) / tick_interval() - 0.5) then
                        t.fd_count = t.fd_count + 1
                        if t.fd_count >= t.fd_need then
                            t.fd_tick = now
                        end
                    else
                        t.fd_count = 0
                    end
                    local origin = origin_of(enemy)
                    if origin ~= nil and t.origin ~= nil then
                        local dx, dy, dz = origin.x - t.origin.x, origin.y - t.origin.y, origin.z - t.origin.z
                        if dx * dx + dy * dy + dz * dz > 64 * 64 then
                            t.lc_tick = now
                        end
                    end
                    local yaw = eye_yaw(enemy)
                    if not fake then
                        if yaw ~= nil and t.yaw ~= nil then
                            t.deltas[#t.deltas + 1] = (yaw - t.yaw + 180) % 360 - 180
                            if #t.deltas > enemy_watch.samples then
                                table.remove(t.deltas, 1)
                            end
                            t.yaws[#t.yaws + 1] = yaw
                            if #t.yaws > enemy_watch.yaw_samples then
                                table.remove(t.yaws, 1)
                            end
                            observe(t)
                        end
                        t.yaw = yaw
                    end
                    t.sim, t.origin = sim, origin
                    t.prof = nil
                end
            end
        end
        for index in pairs(enemy_watch.list) do
            if not present[index] then
                enemy_watch.list[index] = nil
            end
        end
    end

    -- Dusmanin kaydi gordugumuz en yeni kaydin kac saniye gerisinde (sahte kayit degilse 0). Gorus
    -- sisteminin ileri bakisi icin (bkz. enemy_eye_ahead, V1.0.24).
    exposure.record_lag = function(ent)
        local t = ent ~= nil and enemy_watch.list[ent] or nil
        if t == nil or not finite(t.sim) or not finite(t.max_sim) then
            return 0
        end
        return max(0, min(0.25, t.max_sim - t.sim))
    end

    -- { defensive, defensive_now, lc, fakeduck, jitter, pattern } ya da hic veri yoksa nil.
    enemy_watch.profile = function(ent)
        local t = ent ~= nil and enemy_watch.list[ent] or nil
        if t == nil then
            return nil
        end
        local now = tickcount()
        -- V1.0.91 (bellek olcumu: bu tablo tick basina dusman basi ~6 kez yeniden kuruluyordu, 6 rakipte tick basina
        -- 8 KB cop): ayni tick'te ayni dusmana tek tablo. Kayit guncellenince (enemy_watch.update) silinir. Cagiranlar
        -- tabloyu degistirmez; saklayan (atis kaydi) o tick'in kopyasini tutmus olur.
        if t.prof ~= nil and t.prof_tick == now then
            return t.prof
        end
        local jitter = nil
        if #t.deltas >= 4 then
            local sum = 0
            for _, d in ipairs(t.deltas) do
                sum = sum + abs(d)
            end
            jitter = sum / #t.deltas
        end
        local profile = {
            defensive = now >= t.def_tick and now - t.def_tick <= enemy_watch.hold,
            defensive_now = t.sim < t.max_sim,
            lc = now >= t.lc_tick and now - t.lc_tick <= enemy_watch.hold,
            fakeduck = now >= t.fd_tick and now - t.fd_tick <= enemy_watch.fd_hold,
            jitter = jitter,
            pattern = t.pattern,
        }
        t.prof, t.prof_tick = profile, now
        return profile
    end
end

-- Okunamayan alanlar "Standing" sayilir. Fake duck yapan dusman ayri durum ("Fakeduck").
local function enemy_state(ent)
    local flags = prop(ent, "m_fFlags")
    if finite(flags) and bit.band(flags, 1) == 0 then
        return "Air"
    end
    local profile = enemy_watch.profile(ent)
    if profile ~= nil and profile.fakeduck then
        return "Fakeduck"
    end
    local duck = prop(ent, "m_flDuckAmount")
    if finite(duck) and duck > 0.6 then
        return "Crouch"
    end
    local speed = speed2d(ent)
    if speed > 6 then
        -- Yavas yurume (silahin en yuksek hizinin %52'si, yurume hizi alti) ayri durum: desync orada tam,
        -- kosarken azaliyor; resolver hatalari farkli oldugu icin ayri ogrenilir.
        local top = prop(ent, "m_flMaxspeed")
        local walk = (finite(top) and top > 100 and top <= 320) and top * 0.52 or 120
        return speed < walk and "Slow walk" or "Moving"
    end
    return "Standing"
end

-- Bu dusman su an kafani goruyor mu (izlere gore).
local function sees_me(enemy)
    local threat = aa_threat()
    if threat ~= nil and enemy == threat then
        return exposure.now or exposure.soon
    end
    local seen, tick = exposure.others[enemy], tickcount()
    return seen ~= nil and tick >= seen and tick - seen <= K.OTHER_HOLD
end

-- Log icin saldiran: hareket durumu, AA'nin baktigi dusman mi ve izlere gore kafani ne kadar suredir goruyordu.
local function attacker_info(ent)
    local parts = { enemy_state(ent) }
    if exposure.facing == nil then
        parts[#parts + 1] = "AA hedefi yok"
    elseif exposure.facing == ent then
        parts[#parts + 1] = "AA hedefi"
    else
        parts[#parts + 1] = "AA hedefi degil"
    end
    if exposure.available then
        local s = exposure.sight[ent]
        local now = tickcount()
        if s ~= nil and now >= s.last and now - s.last <= K.SIGHT.recent then
            parts[#parts + 1] = ("gordu %.2fs"):format((s.last - s.first) * tick_interval())
        else
            -- V1.0.22: logda 85 kafa mermisi "gormedi" idi (50'si duvardan). Su an onun gozunden kafana iz:
            -- goruyor mu, duvardan mi, hic mi (izleme hangi durumda kacirmis, loga yazilir).
            local me = local_player()
            local eye, head = eye_of(ent), me ~= nil and hitbox_of(me, 0) or nil
            local how = "iz yok"
            if eye ~= nil and head ~= nil then
                if head_visible_to(ent, eye, head, 0, 0, 0) then
                    local _, hit = trace_line(ent, eye, head)
                    how = (hit ~= nil and hit == me) and "iz: su an goruyor" or "iz: duvardan goruyor"
                else
                    how = "iz: kapali"
                end
            end
            parts[#parts + 1] = "gormedi (" .. how .. ")"
        end
    end
    return table.concat(parts, ", ")
end

local function resolver_entry(ent)
    local key = player_id(ent)
    if key == nil then
        return nil
    end
    return memory_entry(resolver.players, key, ent, function() return { results = {}, states = {} } end)
end

-- Kisi profili (kalici, Steam ID ile): dusman gorundukce saniyede bir ornek: AA deseni (jitter / statik /
-- spin / xway / random), son 1 sn'de defensive, fake duck. 240 ornekte hepsi yariya iner (eski aliskanlik
-- silinir). Aliskanlik: 10+ ornek; desen 8+ bilinen ornegin %60'i ayniysa. Aliskanlik sadece canli desen
-- henuz olculmemisken kullanilir; canli desen gelince dogrulanir ya da duzeltilir (bkz. resolver.observe).
resolver.habit = function(entry)
    local p = entry ~= nil and entry.profile or nil
    if p == nil or p.n < 10 then
        return nil
    end
    local pattern, best, known = nil, 0, 0
    for _, name in ipairs(enemy_watch.patterns) do
        local count = p[name] or 0
        known = known + count
        if count > best then
            pattern, best = name, count
        end
    end
    if known < 8 or best < known * 0.6 then
        pattern = nil
    end
    return { pattern = pattern, def = p.def / p.n, fd = p.fd / p.n }
end

local function window_push(list, result)
    list[#list + 1] = result
    if #list > K.RESOLVER_WINDOW then
        table.remove(list, 1)
    end
end

local function window_misses(list)
    local misses = 0
    for _, r in ipairs(list) do
        if r == "c" then
            misses = misses + 1
        end
    end
    return misses
end

-- Force (seviye 2) icin bu oturumda (bu haritada) o durumda en az bir resolver iskasi gerekir: hafizadan
-- gelen eski iskalar en fazla Prefer'e cikarir (dusman AA'sini degistirmis olabilir; ilk peek'te Force
-- safe point atisi geciktirmesin).
local function entry_level(entry, state)
    local list = entry.states[state]
    if list ~= nil and #list > 0 then
        local cap = (entry.fresh ~= nil and entry.fresh[state]) and 2 or 1
        return min(window_misses(list), cap)
    end
    return min(window_misses(entry.results), 1)
end

-- Aimbot'un hedefi: az once ates ettigi dusman, yoksa kafani goren dusman, yoksa tehdit.
local function resolver_target()
    local target = resolver.aim_target
    local since = realtime() - resolver.aim_time
    if target ~= nil and since >= 0 and since <= K.AIM_TARGET_HOLD and alive(target) then
        return target
    end
    return brute_target()
end

resolver.distance = function(target)
    local mine, theirs = origin_of(local_player()), origin_of(target)
    if mine == nil or theirs == nil then
        return nil
    end
    local dx, dy, dz = theirs.x - mine.x, theirs.y - mine.y, theirs.z - mine.z
    return sqrt(dx * dx + dy * dy + dz * dz)
end

-- Seviye, anahtar, durum, kayit, jitter on bilgisi mi ve o durumdaki resolver iskasi sayisi. Dusmanin o
-- durumda hic sonucu yoksa ve AA deseni jitter'se (bkz. enemy_watch) ilk atistan "Prefer".
local function resolver_level(target)
    if target == nil then
        return 0
    end
    local key = player_id(target)
    local entry = key ~= nil and resolver.players[key] or nil
    local state = enemy_state(target)
    local level, data, misses = 0, false, 0
    if entry ~= nil then
        entry.seen = realtime()
        level = entry_level(entry, state)
        local list = entry.states[state]
        data = list ~= nil and #list > 0
        misses = data and window_misses(list) or 0
    end
    local prior = false
    local profile = enemy_watch.profile(target)
    local now = realtime()
    if key ~= nil and profile ~= nil and enemy_watch.multi[profile.pattern] then
        resolver.jittery[key] = now
    end
    local seen = key ~= nil and resolver.jittery[key] or nil
    local jittery = seen ~= nil and now >= seen and now - seen <= enemy_watch.jitter_memory
    -- Canli desen henuz yoksa hafizadaki aliskanlik: bilinen jitter'ciye ilk atistan Prefer.
    local habit = resolver.habit(entry)
    local remembered = not jittery and (profile == nil or profile.pattern == nil)
        and habit ~= nil and enemy_watch.multi[habit.pattern] == true
    if not data and level < 1 and (jittery or remembered) then
        level, prior = 1, true
        if key ~= nil and not resolver.prior_logged[key] and on(menu.resolver_log) then
            resolver.prior_logged[key] = true
            local amount = (profile ~= nil and profile.jitter ~= nil) and (" %d%s"):format(floor(profile.jitter + 0.5), DEG) or ""
            local name = remembered and habit.pattern or (profile ~= nil and profile.pattern) or "jitter"
            print(("[%s] resolver: %s %s%s -> safe points Prefer (veri yok, %s)"):format(
                SCRIPT, player_name(target), name, amount, remembered and "hafizadan, dogrulanacak" or "on bilgi"))
        end
    end
    return level, key, state, entry, prior, misses
end

-- Force'un ates engelleyip engellemedigini izler (dusman basina); takildiysa 1 dondurur.
local function stall_level(enemy, level, key, state, entry)
    local stall = resolver.stalls[enemy]
    if level < 2 then
        resolver.stalls[enemy] = nil
        return level, false
    end
    if stall == nil or stall.key ~= key or stall.state ~= state then
        stall = { key = key, state = state, visible = 0, last = nil, relaxed = false }
        resolver.stalls[enemy] = stall
    end
    local now = realtime()
    -- V1.0.55: sadece ates edebiliyorken sayilir (sarjor / bicak / bomba / silah degisimi Force'u "takildi" saymasin).
    if stall.last ~= nil and sees_me(enemy) and not stall.relaxed and resolver.can_fire ~= false then
        stall.visible = stall.visible + max(0, min(0.1, now - stall.last))
        if stall.visible >= K.FORCE_STALL then
            stall.relaxed = true
            if on(menu.resolver_log) and entry ~= nil then
                print(("[%s] resolver: %s %s safe point bulunamadi, ates yok -> safe points Prefer"):format(
                    SCRIPT, entry.name, state))
            end
        end
    end
    stall.last = now
    return stall.relaxed and 1 or level, stall.relaxed
end

local NON_BULLET_DAMAGE = {
    inferno = true, molotov = true, incgrenade = true, hegrenade = true,
    decoy = true, flashbang = true, smokegrenade = true,
}

local HITGROUPS = {
    [0] = "generic", [1] = "head", [2] = "chest", [3] = "stomach", [4] = "left arm",
    [5] = "right arm", [6] = "left leg", [7] = "right leg", [8] = "neck", [10] = "gear",
}

local function stat_for(state)
    local entry = stats[state]
    if entry == nil then
        entry = { hits = 0, head = 0, misses = 0, dt_ticks = 0, dt_full = 0, def_ticks = 0, def_on = 0 }
        stats[state] = entry
    end
    return entry
end

-- V1.0.109 (denetim C11): force = olum aninda bekleyenlerin hepsi islenir. Olmeden hemen once (MISS_WINDOW icinde)
-- kafanin yanindan gecen baska dusmanin mermisi round sunucusunda hic sayilmiyordu (round basi listeyi siliyordu);
-- seni olduren dusmaninki player_hurt'te zaten dusulur.
local function process_pending_misses(force)
    local now = realtime()
    for i = #pending_misses, 1, -1 do
        local miss = pending_misses[i]
        if force or now < miss.time or now - miss.time > K.MISS_WINDOW then
            table.remove(pending_misses, i)
            if now >= miss.time then
                local entry = stat_for(miss.state)
                entry.misses = entry.misses + 1
                K.xp.bullet(0, miss.state)
                if not miss.frozen then
                    record_phase(miss.group, miss.applied, false)
                end
                sniper.record(miss.sniper, false)
                if on(menu.hit_log) then
                    local w = miss.enemy_weapon
                    w = w ~= nil and (w == "Revolver" and "r8" or w:gsub("^CWeapon", ""):gsub("^C", ""):lower()) or "?"
                    -- V1.0.52: uygulanan faz (AA'nin dondugu dusmaninki) yazilir; atanin kendi fazi farkliysa ekte.
                    local applied = miss.applied or miss.stage
                    print(("[%s] iska: %s | faz %d%s | %s | %s | %s | %s (%s) | silah %s%s"):format(
                        SCRIPT, miss.state, applied, applied ~= miss.stage and (" (dusmanin %d)"):format(miss.stage) or "",
                        miss.aa, miss.exploit, miss.weapon, miss.name, miss.attacker, w, miss.move or ""))
                end
            end
        end
    end
end

-- Rastgele degerler -1..1 (limit icin 0..1) olarak tutulur ve o anki durumun araligiyla carpilir.
local flip = { side = false, packets = 0, extra = 0, step = 0, yaw_n = 0, mod_n = 0, limit_n = 0, rand_side = false }

local current = { state = "Global", side = false, limit = 60, freestand = false, defensive = false, forced = false, lc = false,
    brute = 0, phase_group = "still", resolver = 0, res_state = nil, res_prior = false, weapon = nil, lethal = false,
    head_only = false, clean = false, hyp = nil, anti = false, fake_body = false, switching = false, knife_def = false,
    backstab = nil }

-- Istatistigin yazilacagi grup; AA'si hareket durumundan farkli olan ozel durumlarda nil.
-- V1.0.66 (denetim): merdiven / Legit (E) / Spin'de faz uygulanmiyor; oradaki vurulmalar faz istatistigine girmez.
brute.unlearned = { ["Safe head"] = true, Manual = true, ["Fake duck"] = true, Ladder = true, Legit = true, Spin = true }
brute.stat_group = function()
    if brute.unlearned[current.state] then
        return nil
    end
    return current.phase_group
end

-- Sahte kayit (defensive) icin sniper govde kurali (bkz. apply_body_aim).
resolver.fake = { ticks = 0, max = 12, cooldown = 0.5, free_until = -1000, logged = -1000, index = nil }

-- Hedefin govdesine (gogus ya da mide) gozumuzden mermi gecer mi. Iz ya da hitbox okunamazsa evet.
-- Dusman basina 4 tick onbellek.
resolver.body_open = function(target)
    if not trace_available or target == nil then
        return true
    end
    local tick = tickcount()
    local cached = resolver.open_cache[target]
    if cached ~= nil and tick >= cached.tick and tick - cached.tick < 4 then
        return cached.value
    end
    local lp = local_player()
    local eye = eye_of(lp)
    local value = true
    if eye ~= nil then
        local readable = false
        value = false
        for _, hitbox in ipairs({ 5, 3 }) do
            local point = hitbox_of(target, hitbox)
            if point ~= nil then
                readable = true
                local damage = bullet_damage(lp, eye, point, target)
                if damage ~= nil and damage > 0 then
                    value = true
                    break
                end
            end
        end
        if not readable then
            value = true
        end
    end
    resolver.open_cache[target] = { tick = tick, value = value }
    return value
end

-- "Force" sadece govdenin guvenli noktalarina ates edilebiliyorsa; yoksa en fazla "Prefer" (sniper sadece
-- oldurecek atis yaparken ya da sadece kafa gorunuyorken Force atisi tamamen keserdi).
resolver.cap = function(level, target)
    if level > 1 and ((on(menu.head_only) and SNIPERS[current.weapon] and current.weapon ~= "Revolver")
        or not resolver.body_open(target)) then
        return 1
    end
    return level
end

-- Body yaw hipotezleri (NYKLE Resolver 2.5'ten, GameSense'e ozel): store[anahtar][durum] = { candidate,
-- visited, outcomes, attempts, cooldown, feedback }. Aday 0 = GameSense'in kendi resolver'i.
-- V1.0.15: desen 20 sn'de 3 kez degisirse kararsiz sayilir (oyun logu: Vice Luaaa static / jitter / xway /
-- spin arasinda saniyede bir; her degisimde "hipotezler sifirlandi", hemen ardindan yine "3 resolver iskasi
-- -> body yaw 58"). Kararsizken hipotez yok (Force safe point kalir); yeni desen 1.5 sn oturmadan baslamaz.
local hypothesis = { store = {}, candidates = 5, attempts = 5, cooldown = 4, memory = 30,
    settle = 1.5, flip_window = 20, flip_max = 3, cur = {} }

-- V1.0.17: jitter / x-way / random tek aile (hipotez yok, Force safe point); aralarindaki gecis desen
-- degisimi ve kararsizlik sayilmaz (oyun logu: Haise jitter 50 <-> x-way 85 arasinda okunuyordu, 9 dk'da
-- 5 kez "AA deseni kararsiz" yazildi; hicbir etkisi yoktu).
hypothesis.family = function(pattern)
    return enemy_watch.multi[pattern] and "multi" or pattern
end

hypothesis.yaw = function(candidate)
    local limit = menu.hyp_angle ~= nil and menu.hyp_angle:get() or 58
    if candidate == 1 then return limit end
    if candidate == 2 then return -limit end
    if candidate == 3 then return 0 end
    local half = floor(limit / 2 + 0.5)
    return candidate == 4 and half or -half
end

hypothesis.get = function(key, state, make)
    if key == nil or state == nil then
        return nil
    end
    local by_state = hypothesis.store[key]
    if by_state == nil then
        if not make then
            return nil
        end
        by_state = {}
        hypothesis.store[key] = by_state
    end
    local h = by_state[state]
    if h == nil and make then
        h = { candidate = 0, visited = {}, outcomes = {}, attempts = 0, cooldown = -1000, feedback = realtime() }
        by_state[state] = h
    end
    return h
end

-- Taraf bilgisi (dusman basina 4 tick onbellek), donus: taraf ("L" / "R" / "open") ve tur:
--  "side": duvar (anti-freestand): bizim gozumuzden dusmanin kafasinin iki yanina (gorus cizgisine dik
--          24 birim) iz; tek taraf kapaliysa freestanding AA gercek kafayi o tarafa saklar.
--  "lby":  acik alanda yerdeki dusmanda goz yaw ile LBY (alt govde yaw'i, sunucudan gelir) arasindaki fark
--          35+ ise tarafi o belirler (statik desync / LBY breaker; V1.0.30'dan beri hareketlide de).
--  "open": bilgi yok.
-- Adaylar "kanonik" tutulur: kapali taraf L sayilir, R'de aday aynalanir (+aci <-> -aci). Boylece duvarin
-- bir tarafinda kafadan vuran aci, dusman siperin obur tarafina gecince aynalanmis haliyle kullanilir.
hypothesis.wall = { cache = {}, radius = 24, every = 4, mirror = { 2, 1, 3, 5, 4 } }

-- Ucuncu donus (V1.0.29): "lby" turunde goz yaw - LBY farkinin buyuklugu (derece), digerlerinde nil.
hypothesis.wall_side = function(enemy)
    local wall, tick = hypothesis.wall, tickcount()
    local cached = wall.cache[enemy]
    if cached ~= nil and tick >= cached.tick and tick - cached.tick < wall.every then
        return cached.side, cached.kind, cached.mag
    end
    local side, kind, mag = "open", "open", nil
    local lp = local_player()
    local eye, head = eye_of(lp), hitbox_of(enemy, 0)
    if eye ~= nil and head ~= nil then
        local dx, dy = head.x - eye.x, head.y - eye.y
        local len = sqrt(dx * dx + dy * dy)
        if len > 1 then
            local px, py = -dy / len * wall.radius, dx / len * wall.radius
            local lf, lhit = trace_line(lp, eye, vector(head.x + px, head.y + py, head.z))
            local rf, rhit = trace_line(lp, eye, vector(head.x - px, head.y - py, head.z))
            local left = lf ~= nil and lf < 0.97 and lhit ~= enemy
            local right = rf ~= nil and rf < 0.97 and rhit ~= enemy
            if left and not right then
                side, kind = "L", "side"
            elseif right and not left then
                side, kind = "R", "side"
            end
        end
    end
    -- V1.0.30: hareket eden dusmanda da. LBY sunucunun gercek goz yaw'ina 0.22 sn'de bir guncellenir; gordugumuz
    -- goz yaw'i (sahte) ile fark desync'in kendisidir. V1.0.29 logunda 30 atisin 28'i hareketli hedefeydi ve
    -- kol sadece durana secildigi icin hicbir atista uygulanamadi (hepsi "res gs").
    if kind == "open" and on_ground(enemy) then
        local _, eye_yaw = prop(enemy, "m_angEyeAngles")
        local lby = prop(enemy, "m_flLowerBodyYawTarget")
        if finite(eye_yaw) and finite(lby) then
            local delta = (eye_yaw - lby + 180) % 360 - 180
            -- Histerezis: LBY kolu seciliyken esik 25, yoksa 35 (esik etrafinda titreyip kolu dusurmesin).
            local threshold = cached ~= nil and cached.kind == "lby" and 25 or 35
            -- 150 ustu (V1.0.32): LBY goz yaw'inin neredeyse tersi; desync en cok ~58, bu LBY kirici / bayat
            -- LBY'dir, tarafin isareti anlamsiz (V1.0.31 logunda 178, 122, 111, 102 derecelik "farklar").
            if abs(delta) >= threshold and abs(delta) <= 150 then
                side, kind, mag = delta > 0 and "L" or "R", "lby", abs(delta)
            end
        end
    end
    wall.cache[enemy] = { tick = tick, side = side, kind = kind, mag = mag }
    return side, kind, mag
end

-- Kanonik aday -> o anki duvar tarafindaki gercek aday.
hypothesis.actual = function(candidate, side)
    if side == "R" and candidate > 0 then
        return hypothesis.wall.mirror[candidate]
    end
    return candidate
end

-- Kalici aci sonuclari: entry.angles["Durum|desen|taraf turu"] = { {kafa, iska} x 5 } (kanonik aday
-- sirasiyla; tur "side" / "lby" / "open"). Hipotez o durum, desen ve taraf turu icin bunlarla baslar: daha
-- once kafadan vuran aci once denenir.
hypothesis.slot = function(state, key)
    return tostring(state) .. "|" .. (key or "unknown|open")
end

hypothesis.seed = function(h, entry, state, slot_key)
    local stored = entry ~= nil and entry.angles ~= nil and entry.angles[hypothesis.slot(state, slot_key)] or nil
    h.outcomes = {}
    if stored ~= nil then
        for c = 1, hypothesis.candidates do
            local o = stored[c]
            if o ~= nil and (o[1] > 0 or o[2] > 0) then
                h.outcomes[c] = { heads = o[1], misses = o[2] }
            end
        end
    end
    h.seeded = slot_key or "unknown|open"
end

-- Bilinen iyi aci: en az 2 kafa isabeti ve skoru artida olan en iyi aday.
hypothesis.known_good = function(outcomes)
    local best, best_score = nil, 0
    for c, o in pairs(outcomes) do
        local score = o.heads * 3 - o.misses
        if o.heads >= 2 and score > best_score then
            best, best_score = c, score
        end
    end
    return best
end

-- Denenmemis adaylardan en iyi skorlu (kafa * 3 - iska); yoksa nil.
hypothesis.choose = function(h)
    local best, best_score = nil, nil
    for candidate = 1, hypothesis.candidates do
        if not h.visited[candidate] then
            local o = h.outcomes[candidate] or { heads = 0, misses = 0 }
            local score = o.heads * 3 - o.misses
            if best == nil or score > best_score then
                best, best_score = candidate, score
            end
        end
    end
    return best
end

hypothesis.advance = function(h, why, name, state)
    local now = realtime()
    local nxt = h.attempts < hypothesis.attempts and hypothesis.choose(h) or nil
    if nxt == nil then
        h.candidate, h.visited, h.attempts, h.cooldown = 0, {}, 0, now + hypothesis.cooldown
    else
        h.candidate, h.visited[nxt], h.attempts = nxt, true, h.attempts + 1
    end
    -- Brute siradaki adaya gecti: artik kendi resolver'in kolu degil (V1.0.29).
    h.own_arm = nil
    h.feedback = now
    if on(menu.resolver_log) then
        local what = h.candidate == 0 and "GameSense resolver'ina donuldu (hepsi denendi)"
            or ("body yaw %d%s denenecek%s"):format(hypothesis.yaw(hypothesis.actual(h.candidate, h.side)), DEG,
                (h.kind == "side" and " (duvar " .. h.side .. ")") or (h.kind == "lby" and " (lby " .. h.side .. ")") or "")
        print(("[%s] resolver: %s %s %s -> %s"):format(SCRIPT, name or "?", state or "?", why, what))
    end
end

-- Bu dusmana su an uygulanacak hipotez yaw'i (yoksa nil). raw: takilma korumasindan onceki seviye.
-- Jitter'li dusmana hipotez yok: Force body yaw sabit bir aci yazar, her pakette taraf degistiren jitter'a
-- karsi ancak yarisini tutar; orada Force safe point (her iki taraftaki ortak noktalar) daha iyi. Dusmanin
-- deseni degisince (statik -> jitter gibi) o dusmanin o durumdaki hipotez sonuclari silinir (NYKLE
-- Resolver 2.5: "oruntu degisince sifirla").
hypothesis.update = function(enemy, key, state, raw, misses, stalled, entry)
    if not on(menu.resolver) or not on(menu.hypotheses) or not plist_available(PL.FORCE) then
        return nil
    end
    -- Kendi resolver acikken kayit ilk gorusten itibaren tutulur (kol secimi iska beklemez).
    local h = hypothesis.get(key, state, raw >= 2 or on(menu.own_res))
    if h == nil then
        return nil
    end
    local now = realtime()
    if h.candidate > 0 and now - h.feedback > hypothesis.memory then
        h.candidate, h.visited, h.attempts = 0, {}, 0
    end
    local profile = enemy_watch.profile(enemy)
    local pattern = profile ~= nil and profile.pattern or nil
    -- V1.0.64 (denetim: "deseni degisti / kararsiz" olaylarinin yaklasik yarisi durum degisiminden hemen sonra; desen
    -- penceresi dusman basina, karsilastirma durum basina; onceki durumun deseni bu durumun degisimi sayiliyor ve
    -- kendi resolver / hipotezler o durumda 20 sn kapaniyordu): dusman bu duruma gecince settle sn dolmadan desen
    -- degisimi sayilmaz ve durumun deseni yazilmaz.
    local cur = hypothesis.cur[key]
    if cur == nil or cur.state ~= state or now < cur.since then
        cur = { state = state, since = now }
        hypothesis.cur[key] = cur
    end
    if pattern ~= nil and now - cur.since >= hypothesis.settle then
        local changed = h.pattern ~= nil and hypothesis.family(pattern) ~= hypothesis.family(h.pattern)
        if changed then
            h.pattern_since = now
            local flips = {}
            for _, t in ipairs(h.flips or {}) do
                if now >= t and now - t <= hypothesis.flip_window then
                    flips[#flips + 1] = t
                end
            end
            flips[#flips + 1] = now
            h.flips = flips
            if #flips >= hypothesis.flip_max then
                if now >= (h.unstable or -1000) and on(menu.resolver_log) then
                    print(("[%s] resolver: %s %s AA deseni kararsiz (%d sn'de %d degisim): hipotez yok, GS resolver (safe point seviyesi degismez)"):format(
                        SCRIPT, entry ~= nil and entry.name or player_name(enemy), state, hypothesis.flip_window, #flips))
                end
                h.unstable = now + hypothesis.flip_window
            end
        end
        if changed and (h.candidate > 0 or next(h.outcomes) ~= nil) then
            if on(menu.resolver_log) and now >= (h.unstable or -1000) then
                print(("[%s] resolver: %s %s AA deseni degisti (%s -> %s): hipotezler sifirlandi"):format(SCRIPT,
                    entry ~= nil and entry.name or player_name(enemy), state, h.pattern, pattern))
            end
            h.candidate, h.visited, h.outcomes, h.attempts, h.seeded = 0, {}, {}, 0, nil
        end
        h.pattern = pattern
    end
    -- V1.0.64 (inceleme): cok tarafli desende / kararsizken aday her tick birakilir (durum oturmasini beklemez).
    if pattern ~= nil and (enemy_watch.multi[pattern] or now < (h.unstable or -1000)) and h.candidate > 0 then
        h.candidate, h.visited, h.attempts = 0, {}, 0
    end
    -- Canli desen yoksa hafizadaki aliskanlik; o desen ve duvar durumunun kalici aci sonuclari yuklenir.
    local habit = resolver.habit(entry)
    local guess = pattern or (habit ~= nil and habit.pattern) or nil
    h.side, h.kind, h.mag = hypothesis.wall_side(enemy)
    -- Kendi resolver'in karari dusman basina tutulur (entry.own), durum basina degil (V1.0.32): V1.0.31 logunda
    -- kol "Standing"de secildi, atis 1 sn sonra "Slow walk"ta gitti ve o durumun hipotezi bos oldugu icin 43
    -- atisin hepsi "res gs" kaldi. Karar, dusman hangi duruma gecerse gecsin o durumun hipotezine yazilir
    -- (havada yazilmaz, orada Force safe point). Kol secildigi taraf bilgisine baglidir (lby+ = LBY tarafina
    -- dogru): bilgi grace sn kesintisiz yoksa ya da turu degisirse (lby -> open / duvar) kol birakilir
    -- (V1.0.30/31); anlik kayipta secildigi taraf (L/R) korunur, aci aynalanmaz kalmasin.
    if entry ~= nil and entry.own ~= nil and not on(menu.own_res) then
        -- Secenek kapatildi: karar silinir, durum hipotezleri asagida kendiliginden birakilir.
        entry.own, entry.own_choice = nil, nil
    end
    local own = entry ~= nil and entry.own or nil
    -- V1.0.64 (denetim: "taraf bilgisi 248 sn'dir yok" - abs kollari turu hep "open" oldugu icin hic birakilmiyordu):
    -- atis gitmeyen karar hold sn sonra birakilir ve o kola deneme sayilir; atis gitmis (isabet etmis) karar kalir.
    if own ~= nil and not own.vis and sees_me(enemy) then
        own.vis = true
    end
    if own ~= nil and not own.fired and (now < (own.time or now) or now - (own.time or now) > hypothesis.own.hold) then
        -- V1.0.64 (inceleme): deneme sadece dusman o surede seni gorduyse (atis firsati olduysa) sayilir.
        if own.vis then
            hypothesis.own.try(own.arm)
        end
        entry.own, entry.own_choice, own = nil, nil, nil
    end
    if own ~= nil then
        if h.kind == own.kind then
            own.seen, own.side, own.mag = now, h.side, h.mag
        elseif now - own.seen <= hypothesis.own.grace then
            h.side = own.side
        else
            if on(menu.resolver_log) then
                print(("[%s] resolver: %s %s | taraf bilgisi %.1f sn'dir yok (%s -> %s): %s kolu birakildi, GS resolver'i"):format(SCRIPT,
                    entry.name or player_name(enemy), state, now - own.seen, own.kind, h.kind, own.arm))
            end
            -- V1.0.62 (ozellik denetimi: lby- karari 23/23 kez atis gitmeden 1 sn icinde birakildi, 0 atisli kol UCB'de
            -- ve kesifte hep yeniden secildi): atissiz birakilan karar o kola "deneme" sayilir (oturum ici), kolun
            -- primi azalir, sira diger kollara / GS'ye gecer.
            if not own.fired then
                hypothesis.own.try(own.arm)
            end
            -- Bilgi geri gelince bekletmeden yeni karar verilsin.
            entry.own, entry.own_choice, own = nil, nil, nil
        end
    end
    -- Bu durumun hipotezi dusmanin karariyla uyumlu tutulur: karar kalktiysa / degistiyse aday birakilir.
    if h.own_arm ~= nil and (own == nil or own.stamp ~= h.own_stamp) then
        h.candidate, h.visited, h.attempts, h.own_arm = 0, {}, 0, nil
    end
    local slot_key = (guess or "unknown") .. "|" .. h.kind
    if h.candidate == 0 and h.seeded ~= slot_key then
        hypothesis.seed(h, entry, state, slot_key)
    end
    -- Kendi resolver (V1.0.29): taraf bilgisi varsa (LBY ya da duvar) ilk atistan itibaren olculen kola gore
    -- aci; GS'ye birakmak da bir koldur ("gs"). Karar bir kez verilir, o dusmana atis sonucu gelene (ya da
    -- hold sn gecene) kadar tutulur. Jitter'li / kararsiz desende ve havada yok (orada Force safe point).
    local own_ok = on(menu.own_res) and entry ~= nil and state ~= "Air" and now >= h.cooldown
        and not enemy_watch.multi[guess] and now >= (h.unstable or -1000)
        and now - (h.pattern_since or -1000) >= hypothesis.settle
    if own_ok and own ~= nil and h.candidate == 0 then
        -- Var olan karar bu duruma da yazilir (durum degisti ya da aday zaman asimina ugradi).
        local c = hypothesis.own.candidate(own.arm, own.kind, own.mag)
        h.candidate, h.visited, h.attempts, h.feedback = c, { [c] = true }, 1, now
        h.own_arm, h.own_stamp = own.arm, own.stamp
    elseif own_ok and own == nil and h.candidate == 0 and (h.kind ~= "open" or guess == "static") then
        local choice = entry.own_choice
        if choice == nil or choice.kind ~= h.kind or now < choice.time or now - choice.time > hypothesis.own.hold then
            local arm, exploring = hypothesis.own.choose(entry, h.kind, guess)
            -- V1.0.60: ayni GS karari (taraf turu titreyince yeniden verilen) tekrar yazilmaz.
            local repeat_gs = arm == "gs" and choice ~= nil and choice.arm == "gs" and choice.exploring == exploring
            entry.own_choice = { arm = arm, kind = h.kind, time = now, exploring = exploring }
            if arm ~= "gs" then
                hypothesis.own.stamp = hypothesis.own.stamp + 1
                entry.own = { arm = arm, kind = h.kind, side = h.side, mag = h.mag, seen = now, time = now, stamp = hypothesis.own.stamp }
                local c = hypothesis.own.candidate(arm, h.kind, h.mag)
                h.candidate, h.visited, h.attempts, h.feedback = c, { [c] = true }, 1, now
                h.own_arm, h.own_stamp = arm, hypothesis.own.stamp
                if on(menu.resolver_log) then
                    local where = h.kind == "lby" and ("lby %s%s"):format(h.side, h.mag ~= nil and (" %d%s"):format(floor(h.mag + 0.5), DEG) or "")
                        or h.kind == "side" and ("duvar %s"):format(h.side) or "statik desync, taraf bilgisi yok"
                    print(("[%s] resolver: %s %s | bizim %s (%s) body yaw %d%s%s | kollar: %s%s"):format(SCRIPT,
                        entry.name or player_name(enemy), state, arm, where,
                        hypothesis.yaw(hypothesis.actual(c, h.side)), DEG, exploring and " (deneme)" or "",
                        hypothesis.own.summary(entry), hypothesis.own.why(exploring)))
                end
            elseif on(menu.resolver_log) and not repeat_gs then
                -- V1.0.60: GS'nin tercih edildigi kararlar da yazilir (eskiden sessizdi).
                print(("[%s] resolver: %s %s | GS resolver'i (%s) | kollar: %s%s"):format(SCRIPT,
                    entry.name or player_name(enemy), state, exploring and "deneme" or "tercih",
                    hypothesis.own.summary(entry), hypothesis.own.why(exploring)))
            end
        end
    end
    -- Baslama: Force'ta da 3+ resolver iskasi ya da Force ates engelliyor, ya da bu kiside bu durum ve desende
    -- daha once kafadan vuran bir aci var (hemen o aciyla). Jitter'li dusmanda degil.
    local known = hypothesis.known_good(h.outcomes)
    if h.candidate == 0 and raw >= 2 and (misses >= 3 or stalled or known ~= nil) and now >= h.cooldown
        and not enemy_watch.multi[guess] and now >= (h.unstable or -1000)
        and now - (h.pattern_since or -1000) >= hypothesis.settle then
        local why = stalled and "Force ates engelliyor" or (misses >= 3 and ("%d resolver iskasi"):format(misses))
            or ("hafizada kafadan vuran aci (%d kafa), dogrulanacak"):format(h.outcomes[known].heads)
        hypothesis.advance(h, why, entry ~= nil and entry.name or player_name(enemy), state)
        -- Hafizadaki aci ilk uygun atisla sinanir (dogrulandi / tutmadi).
        h.from_memory = h.candidate > 0 and not (misses >= 3 or stalled) or nil
    end
    if h.candidate > 0 then
        return hypothesis.yaw(hypothesis.actual(h.candidate, h.side)), h
    end
    return nil, h
end

-- Atis sonucunu hipoteze yazar (sadece uygun atislar: kafaya nisan, backtrack yok, teleport /
-- extrapolation / interpolation / oncelikli (ates eden) kayit yok, isabet sansi yeterli; ates aninda ayni
-- aday oyuncu listesinde gercekten uygulaniyordu, bkz. aim_fire).
-- Resolver olcumune uygun atis: kafaya nisan, backtrack yok, teleport / extrapolation / interpolation /
-- oncelikli kayit yok, isabet sansi yeterli.
hypothesis.eligible = function(shot)
    return shot.hitgroup == 1 and (shot.backtrack or 0) == 0 and not shot.teleported and not shot.extrapolated
        and not shot.interpolated and not shot.high_priority
        and (shot.hitchance or 0) >= (menu.hyp_chance ~= nil and menu.hyp_chance:get() or 70)
end

hypothesis.result = function(shot, target, hit_head, miss)
    if shot == nil or shot.hyp_key == nil or shot.hyp_candidate == nil or shot.hyp_candidate == 0 then
        return
    end
    local h = hypothesis.get(shot.hyp_key, shot.state, false)
    if h == nil or h.candidate ~= shot.hyp_candidate then
        return
    end
    if not hypothesis.eligible(shot) then
        return
    end
    local o = h.outcomes[h.candidate] or { heads = 0, misses = 0 }
    h.outcomes[h.candidate] = o
    h.feedback = realtime()
    if h.from_memory and (hit_head or miss) then
        h.from_memory = nil
        if on(menu.resolver_log) then
            print(("[%s] resolver: %s %s hafizadaki aci (body yaw %d%s) %s"):format(SCRIPT, player_name(target),
                shot.state, shot.hyp_yaw or 0, DEG, hit_head and "dogrulandi: kafa isabeti" or "tutmadi, siradaki denenecek"))
        end
    end
    -- Kalici sonuc: kisi + durum + (atis anindaki) desen ve duvar, kanonik aday.
    local entry = resolver.players[shot.hyp_key]
    local stored
    if entry ~= nil and (hit_head or miss) then
        entry.angles = entry.angles or {}
        local slot = hypothesis.slot(shot.state, shot.hyp_slot or h.seeded)
        stored = entry.angles[slot]
        if stored == nil then
            stored = {}
            for c = 1, hypothesis.candidates do
                stored[c] = { 0, 0 }
            end
            entry.angles[slot] = stored
        end
        persist.dirty = true
    end
    if hit_head then
        o.heads = min(20, o.heads + 1)
        if stored ~= nil then
            stored[h.candidate][1] = min(20, stored[h.candidate][1] + 1)
        end
    elseif miss then
        o.misses = min(40, o.misses + 1)
        if stored ~= nil then
            stored[h.candidate][2] = min(40, stored[h.candidate][2] + 1)
        end
        if h.own_arm ~= nil then
            -- V1.0.34: kendi kolumuz iskaladi: brute dongusu (Force + 3 iska kapisi) baslamaz, aday birakilir ve kol
            -- olcumune gore yeniden secilir (karsi kol dahil). Eskiden tek iskada brute baslayip 30 sn kol karari
            -- engelleniyordu.
            h.candidate, h.visited, h.attempts, h.own_arm = 0, {}, 0, nil
            h.feedback = realtime()
        else
            hypothesis.advance(h, ("body yaw %d%s iskaladi"):format(shot.hyp_yaw or 0, DEG),
                player_name(target), shot.state)
        end
    end
end

-------------------------------------------------------------------------------
-- Kendi resolver (V1.0.29)
-------------------------------------------------------------------------------
-- GameSense Lua'da aciyi dogrudan belirleyen tek arac oyuncu listesindeki Force body yaw. Hipotezler onu
-- ancak Force'ta 3+ iskadan sonra sirayla deniyordu; burada taraf bilgisi (LBY ya da duvar) olan dusmanda
-- ILK atistan itibaren olculen bir "kol" secilir:
--   gs     : GameSense'in resolver'i (aci yazilmaz)            - taban, her zaman aday
--   lby+/- : duran dusmanda goz yaw ile LBY farki 35+ derece: gercek ayak yaw'i LBY'dedir (LBY guncellemesi
--            ayak yaw'ini goz yaw'ina getirir, desync abuse eden bunu kirar ama yon kalir). "+" teoride dogru
--            yon (kanonik aday 1 / 4), "-" tersi (2 / 5): GameSense'in isaret kurali belgesiz, iki kol olcer.
--   wall+/-: duvarli dusman (anti-freestand): tek tarafi kapaliysa freestanding gercek kafayi oraya saklar.
-- Olcum: her uygun atis (bkz. hypothesis.eligible) kolun hesabina yazilir: isabet = isabet, resolver iskasi
-- ("correction", sahte kayit / LC haric) = iska. Oran (isabet + onbilgi * k) / (atis + k): genel sayim (k = 8,
-- kalici hafiza) ve dusman basina sayim (k = 4, genel orana dogru cekilir). En iyi kol secilir; yuzde
-- menu.own_explore ile en az denenmis kol denenir (deneme sayisi 30'u gecen kol artik denenmez). Kol kaybederse
-- kendiliginden GS'ye doner: hicbir dusmanda GS'den kotu kalmaz.
hypothesis.own = {
    -- abs+ / abs- (V1.0.33): taraf bilgisi yokken statik desync'li dusmanda dogrudan +lim / -lim. Statik
    -- desync'te gercek kafa sahte yaw'in hep ayni tarafinda; hangi taraf oldugu dusman basina ogrenilir
    -- (entry.arms, kalici). V1.0.32 logunda 36 atisin 28'inde LBY farki 0, 20 dakikada 3 kol karari: LBY /
    -- duvar bilgisi nadir, statik dusman atislarin 15/36'si.
    arms = { "gs", "lby+", "lby-", "wall+", "wall-", "abs+", "abs-" },
    prior = { gs = 0.55, ["lby+"] = 0.62, ["lby-"] = 0.45, ["wall+"] = 0.60, ["wall-"] = 0.45,
        ["abs+"] = 0.50, ["abs-"] = 0.50 },
    stats = {}, k_global = 8, k_enemy = 4, explore_max = 30, hold = 10, cap_global = 60, cap_enemy = 20,
    -- Taraf bilgisi bu kadar sn kesintisiz kaybolursa kol birakilir (V1.0.31). LBY farki anlik olculur: dusman
    -- yururken LBY her guncellemede goz yaw'ina esitlenir, fark bir an 0 olup geri gelir. V1.0.30 logunda 8 kol
    -- secimi ayni saniye "lby -> open" ile birakildi, hicbir atis kolla gitmedi.
    grace = 1.0,
    -- UCB1 kesif primi (V1.0.32): skor + ucb * sqrt(ln(toplam atis + 1) / (kolun atisi + 1)). GS %85 tutarken
    -- hic denenmemis kol salt on bilgiyle (0.62) asla one gecemiyor, %15 deneme de durum degisimine
    -- yeniyordu; prim denenmemis kolu ilk 4-8 atista one alir, tutmuyorsa kendiliginden soner.
    ucb = 0.25,
    -- Her yeni karar ayri damga tasir; durum hipotezleri bu damgayla dusmanin karariyla eslesir.
    stamp = 0,
}

hypothesis.own.reset = function()
    hypothesis.own.stats = {}
    for _, arm in ipairs(hypothesis.own.arms) do
        hypothesis.own.stats[arm] = { shots = 0, hits = 0 }
    end
end
hypothesis.own.reset()

hypothesis.own.rate = function(stat, prior, k)
    if stat == nil then
        return prior
    end
    return (stat.hits + prior * k) / (stat.shots + k)
end

-- Kolun bu dusman icin skoru: genel oran on bilgi, dusman basina sayim ustune.
hypothesis.own.score = function(entry, arm)
    local own = hypothesis.own
    local global = own.rate(own.stats[arm], own.prior[arm] or 0.5, own.k_global)
    local mine = entry ~= nil and entry.arms ~= nil and entry.arms[arm] or nil
    return own.rate(mine, global, own.k_enemy), global
end

hypothesis.own.applicable = function(kind, pattern)
    if kind == "lby" then
        return { "gs", "lby+", "lby-" }
    elseif kind == "side" then
        return { "gs", "wall+", "wall-" }
    elseif pattern == "static" then
        return { "gs", "abs+", "abs-" }
    end
    return { "gs" }
end

-- V1.0.60: kesif cekimi aralikli random ile. (Not: V1.0.60 logunda iki cekim de 0-1 arasi dagiliyor; "hep deneme"nin
-- asil sebebi random degil, nan UCB primiydi, bkz. own.ln.)
hypothesis.own.draw = function()
    return random(0, 999999) / 1000000
end

-- V1.0.61: dogal logaritma math.log'a dayanmadan (V1.0.60 logu: oyunda UCB primi "nan" cikti, "gs 0.728+nan"; nan
-- skor hicbir kolu GS'nin onune gecirmedigi icin kendi kollar sadece kesifle seciliyordu: 183 kararin hepsi "deneme").
-- x > 0: x = m * 2^k (m 1-2 arasi), ln m = 2 * atanh((m - 1) / (m + 1)) serisi.
hypothesis.own.ln = function(x)
    if not finite(x) or x <= 0 then
        return 0
    end
    local k = 0
    while x >= 2 do
        x, k = x / 2, k + 1
    end
    while x < 1 do
        x, k = x * 2, k - 1
    end
    local y = (x - 1) / (x + 1)
    local y2, term, sum = y * y, y, 0
    for n = 1, 19, 2 do
        sum = sum + term / n
        term = term * y2
    end
    return 2 * sum + k * 0.69314718055994531
end

-- V1.0.64 (inceleme): atissiz birakilan karar sayaci en fazla 10 (sinirsiz artip kesfi oturum boyu kapatmasin).
hypothesis.own.try = function(arm)
    local st = hypothesis.own.stats[arm]
    if st ~= nil then
        st.tries = min(10, (st.tries or 0) + 1)
    end
end

-- Kesif / UCB icin kolun denenme sayisi: atis + atissiz birakilan karar (V1.0.62).
hypothesis.own.tried = function(arm)
    local st = hypothesis.own.stats[arm]
    return st ~= nil and (st.shots + (st.tries or 0)) or 0
end

-- Donus: kol, deneme mi. Son karar own.last'ta (log icin): r, esik, skorlar.
hypothesis.own.choose = function(entry, kind, pattern)
    local own = hypothesis.own
    local list = own.applicable(kind, pattern)
    local explore = menu.own_explore ~= nil and (menu.own_explore:get() or 0) / 100 or 0
    local r = own.draw()
    own.last = { r = r, explore = explore, parts = {} }
    if explore > 0 and r < explore then
        local least, least_shots = nil, nil
        for _, arm in ipairs(list) do
            local shots = own.tried(arm)
            if shots < own.explore_max and (least == nil or shots < least_shots) then
                least, least_shots = arm, shots
            end
        end
        if least ~= nil then
            return least, true
        end
    end
    local total = 0
    for _, arm in ipairs(list) do
        total = total + own.tried(arm)
    end
    local best, best_score = "gs", -1
    for _, arm in ipairs(list) do
        local shots = own.tried(arm)
        local base = own.score(entry, arm)
        local bonus = own.ucb * sqrt(own.ln(total + 1) / (shots + 1))
        if not finite(bonus) then
            bonus = 0
        end
        local score = base + bonus
        own.last.parts[#own.last.parts + 1] = ("%s %.3f+%.3f"):format(arm, base, bonus)
        if score > best_score + 1e-9 then
            best, best_score = arm, score
        end
    end
    return best, false
end

hypothesis.own.probe = function()
    local a_lo, a_hi, b_lo, b_hi = 1, 0, 1, 0
    for _ = 1, 32 do
        local a, b = random(), hypothesis.own.draw()
        a_lo, a_hi, b_lo, b_hi = min(a_lo, a), max(a_hi, a), min(b_lo, b), max(b_hi, b)
    end
    print(("[%s] dbg random: random() 32x min %.3f max %.3f | random(0,999999)/1e6 32x min %.3f max %.3f"):format(
        SCRIPT, a_lo, a_hi, b_lo, b_hi))
end

-- V1.0.60: karar logu eki: " | r 0.412/0.15 tercih | gs 0.668+0.081 abs+ ..."
hypothesis.own.why = function(exploring)
    local last = hypothesis.own.last
    if last == nil then
        return ""
    end
    return (" | r %.3f/%.2f %s%s"):format(last.r, last.explore, exploring and "deneme" or "tercih",
        #last.parts > 0 and (" | " .. table.concat(last.parts, " ")) or "")
end

-- Kolun kanonik adayi: "+" taraf yonunde (tam aci; LBY farki 45 derecenin altindaysa yarim), "-" tersi.
hypothesis.own.candidate = function(arm, kind, mag)
    local full = kind ~= "lby" or mag == nil or mag >= 45
    if arm:sub(-1) == "+" then
        return full and 1 or 4
    end
    return full and 2 or 5
end

hypothesis.own.count = function(arm, entry, hit)
    local own = hypothesis.own
    local stat = own.stats[arm]
    if stat == nil then
        stat = { shots = 0, hits = 0 }
        own.stats[arm] = stat
    end
    stat.shots, stat.hits = stat.shots + 1, stat.hits + (hit and 1 or 0)
    if stat.shots > own.cap_global then
        stat.shots, stat.hits = stat.shots / 2, stat.hits / 2
    end
    if entry ~= nil then
        entry.arms = entry.arms or {}
        local mine = entry.arms[arm] or { shots = 0, hits = 0 }
        entry.arms[arm] = mine
        mine.shots, mine.hits = mine.shots + 1, mine.hits + (hit and 1 or 0)
        if mine.shots > own.cap_enemy then
            mine.shots, mine.hits = mine.shots / 2, mine.hits / 2
        end
    end
    persist.dirty = true
end

-- Atis sonucu: kol hesabina yazilir, o dusmanin kol karari serbest kalir (bir sonraki tick yeniden secilir).
hypothesis.own.result = function(shot, target, hit, miss)
    if shot == nil or shot.res_arm == nil or shot.hyp_key == nil then
        return
    end
    local entry = resolver.players[shot.hyp_key]
    if entry ~= nil then
        -- Karar serbest kalir; isabet eden kol dusmanda kalir, resolver iskasinda birakilir (yeniden secilir).
        entry.own_choice = nil
        if miss then
            entry.own = nil
        end
    end
    if not (hit or miss) or not hypothesis.eligible(shot) or hypothesis.own.stats[shot.res_arm] == nil then
        return
    end
    hypothesis.own.count(shot.res_arm, resolver.players[shot.hyp_key], hit)
end

-- "GS 12/20 LBY+ 5/7 ..." (entry verilirse dusman basina sayimlar da).
hypothesis.own.summary = function(entry)
    local own, parts = hypothesis.own, {}
    for _, arm in ipairs(own.arms) do
        local s = own.stats[arm] or { shots = 0, hits = 0 }
        local mine = entry ~= nil and entry.arms ~= nil and entry.arms[arm] or nil
        parts[#parts + 1] = ("%s %d/%d%s"):format(arm:upper(), floor(s.hits + 0.5), floor(s.shots + 0.5),
            mine ~= nil and (" (%d/%d)"):format(floor(mine.hits + 0.5), floor(mine.shots + 0.5)) or "")
    end
    return table.concat(parts, "  ")
end

-- Force body yaw'i oyuncu listesine yazar (yaw nil: birak). Senin kendi Force body yaw'in varsa ya da
-- "Correction active" kapaliysa dokunulmaz (NYKLE Resolver 2.5'teki sahiplik kurali).
hypothesis.apply = function(enemy, yaw)
    if yaw ~= nil then
        local user_force = plist_user(enemy, PL.FORCE)
        if plist_get(enemy, PL.CORRECTION) == false or user_force == true then
            yaw = nil
        end
    end
    if yaw == nil then
        plist_override(enemy, PL.FORCE, nil)
        plist_override(enemy, PL.VALUE, nil)
        return false
    end
    -- Once aci, sonra kutu: arada eski aci uygulanmasin.
    if not plist_override(enemy, PL.VALUE, yaw) then
        return false
    end
    return plist_override(enemy, PL.FORCE, true)
end

-- V1.0.49 (dominik: 25 atis, kafa 1/16, 14 correction; iskalar 5 duruma dagildi, durum basina 3 iska kapisi,
-- havada / "AA deseni kararsiz" engeli yuzunden atislar "res gs" kaldi): dusman basina resolver iskasi serisi,
-- durum ve desenden bagimsiz. need iska (son iskadan window sn icinde) olunca GS'ye birakilan atislarda Force
-- body yaw: once -lim (loglarda kafaya -58 8/11, +58 1/6). GS'nin kafa isabeti seriyi kapatir; zorlanan aciyla kafa
-- isabeti seriyi acik tutar. Correction kapali / senin Force body yaw'in varsa yazilmaz (apply). Kendi kol / brute
-- once gelir (yalnizca GS'ye kalan atislar).
-- V1.0.49b (tum loglar, 705 scout atisi): statik AA'li dusman yan duruyorken (|bak| 45-135) GS kafa correction %29,
-- arkasi donukken %15; jitter / x-way / random'da yan durus fark etmiyor ve zorlanan aci hic denenmemis (GS %73 isabet).
-- Bu yuzden: statik + yan durusta 2 iska seriyi acar (sadece hala yan dururken uygulanir); coklu desende seri ne sayar
-- ne uygulanir (GS'ye birakilir).
-- V1.0.60 (kent.apk: statik, yan duruyor, lby+0; seri -58 / +58, GS ve abs+ / abs- hepsi kafada correction, 15 atista 9;
-- kullanici: "fake yaw kullaniyor"): seride iki taraf da tam aciyla iskalarsa sonra body yaw 0, o da iskalarsa -lim/2 ve
-- +lim/2 denenir, sonra yine tam aci. s.step: 0 = +-lim, 1 = 0, 2 = +-lim/2; s.fail = tam acida iskalayan isaretler.
resolver.streak = { list = {}, need = 3, side_need = 2, window = 300 }

-- V1.0.67: seri merdiveni butun acilari kafada iskaladiysa (extended / roll suphesi), pencere icinde.
resolver.streak.is_extended = function(key)
    local s = key ~= nil and resolver.streak.list[key] or nil
    local now = realtime()
    -- V1.0.68 (inceleme): supheli isareti en fazla 180 sn (kendi kendini canli tutmasin).
    return s ~= nil and s.extended == true and now >= s.last and now - s.last <= resolver.streak.window
        and now >= (s.ext_at or now) and now - (s.ext_at or now) <= 180
end

-- Dusmanin bize gore bakisi (log'daki "bak" ile ayni), mutlak deger 0-180; okunamazsa nil.
resolver.streak.bak = function(enemy)
    local lp = local_player()
    local mine, o = lp ~= nil and origin_of(lp) or nil, origin_of(enemy)
    local _, yaw = prop(enemy, "m_angEyeAngles")
    if mine == nil or o == nil or not finite(yaw) then
        return nil
    end
    local rel = (yaw - math.deg(atan2(mine.y - o.y, mine.x - o.x)) + 180) % 360 - 180
    return abs(rel)
end

resolver.streak.side_on = function(enemy)
    local b = resolver.streak.bak(enemy)
    return b ~= nil and b >= 45 and b <= 135
end

resolver.streak.armed = function(s)
    return s ~= nil and (s.n >= resolver.streak.need or (s.side or 0) >= resolver.streak.side_need)
end

-- pattern: dusmanin canli AA deseni; enemy: yan durus kontrolu icin (sadece yandan acilmis seride).
resolver.streak.yaw = function(key, pattern, enemy)
    local S = resolver.streak
    local s = key ~= nil and S.list[key] or nil
    local now = realtime()
    if not S.armed(s) or now < s.last or now - s.last > S.window then
        return nil
    end
    if pattern ~= nil and enemy_watch.multi[pattern] then
        if not s.held and on(menu.resolver_log) then
            print(("[%s] resolver: %s seri: desen %s -> GS (seri bekliyor)"):format(SCRIPT,
                enemy ~= nil and player_name(enemy) or "?", tostring(pattern)))
        end
        s.held = true
        return nil
    end
    s.held = nil
    if s.n < S.need and enemy ~= nil and not S.side_on(enemy) then
        return nil
    end
    local lim = menu.hyp_angle ~= nil and menu.hyp_angle:get() or 58
    if s.step == 1 then
        return 0
    elseif s.step == 2 then
        return s.sign * floor(lim / 2 + 0.5)
    end
    return s.sign * lim
end

resolver.streak.result = function(shot, head_hit, miss)
    local key = shot ~= nil and shot.hyp_key or nil
    -- V1.0.68 (inceleme): zemin kafa iskasi sayaci ardisik; her isabet (govde dahil) onu sifirlar.
    if key ~= nil and not miss and resolver.streak.list[key] ~= nil and shot.hit_any then
        resolver.streak.list[key].gmiss = 0
    end
    if key == nil or not (head_hit or miss) then
        return
    end
    -- Coklu desende atilan atis ne sayilir ne seriyi bitirir (o fazdaki isabet statik fazi anlatmaz).
    local pattern = shot.profile ~= nil and shot.profile.pattern or nil
    if pattern ~= nil and enemy_watch.multi[pattern] then
        return
    end
    local S, now = resolver.streak, realtime()
    local s = S.list[key]
    local name = shot.target ~= nil and player_name(shot.target) or "?"
    local lim = menu.hyp_angle ~= nil and menu.hyp_angle:get() or 58
    local function say(text)
        if on(menu.resolver_log) then
            print(("[%s] resolver: %s seri: %s"):format(SCRIPT, name, text))
        end
    end
    local half = floor(lim / 2 + 0.5)
    if miss then
        if s == nil then
            s = { n = 0, side = 0, last = now, sign = -1, bad = 0, step = 0, fail = {} }
            S.list[key] = s
        elseif now < s.last or now - s.last > S.window then
            s.n, s.side, s.sign, s.bad, s.step, s.fail = 0, 0, -1, 0, 0, {}
            s.gmiss, s.extended = 0, nil
        end
        s.step, s.fail = s.step or 0, s.fail or {}
        local was_on = S.armed(s)
        s.n, s.last = s.n + 1, now
        -- V1.0.68 (kisi bazli analiz: dominik / kent.apk / John Pork yerde kafaya 0 isabet; V1.0.67 merdiveni sadece
        -- "seri" atislarinda ilerledigi icin John Pork'ta hic tetiklenmedi): hangi kol atarsa atsin, statik desenli ve
        -- yerdeki hedefe kafaya nisanli, yeterli hc'li 3 correction iskasi ust uste -> extended suphesi (govde).
        if pattern == "static" and shot.ground and shot.hitgroup == 1
            and (shot.hitchance or 0) >= (menu.hyp_chance ~= nil and menu.hyp_chance:get() or 70) then
            s.gmiss = (s.gmiss or 0) + 1
            -- V1.0.74 (tum loglar: V1.0.57'den beri statik + yan duran (|bak| 45-135) + yerdeki rakibe kafa nisani 27 atista
            -- %18 isabet / %77 correction; eskiden %64 / %25; govde nisani %78): yan duruyorsa 1 iska yeter.
            -- V1.0.75: yan durusta kafa artik GS'de (zorlama yok, %50 kafa): 2 iska, digerinde 3.
            local need = shot.side_on and 2 or 3
            if s.gmiss >= need and not s.extended then
                s.extended, s.ext_at = true, now
                say(("%d zemin kafa iskasi (statik%s): extended / yan durus taktigi -> bu rakibe govde"):format(s.gmiss,
                    shot.side_on and ", yan duruyor" or (on(menu.hypotheses) and ", kollar denendi" or ", GS kafa iskalari")))
            end
        end
        if pattern == "static" and shot.side_on then
            s.side = (s.side or 0) + 1
        end
        -- Isaret sadece zorlanan aciyla (seri ya da kendi kol / brute, serinin isaretinde) atilan, kafaya nisanli,
        -- yeterli hit chance'li iskada degisir: -58'de 2 iska ust uste -> +58; +58'de 1 iska -> -58
        -- (tum zorlanan atislar: -58 13 isabet / 5 iska, +58 3 / 8).
        local hc = shot.hitchance or 0
        local forced = shot.streak_yaw or shot.hyp_yaw
        local fair = shot.hitgroup == 1 and hc >= (menu.hyp_chance ~= nil and menu.hyp_chance:get() or 70)
        local ladder = shot.streak_yaw ~= nil and fair and was_on
        if ladder and s.step == 1 and shot.streak_yaw == 0 then
            s.step, s.sign, s.bad = 2, -1, 0
            say(("body yaw 0 iskaladi -> body yaw -%d"):format(half))
        elseif ladder and s.step == 2 and abs(shot.streak_yaw) == half and (shot.streak_yaw > 0) == (s.sign > 0) then
            if s.sign < 0 then
                s.sign = 1
                say(("-%d iskaladi -> body yaw +%d"):format(half, half))
            else
                s.step, s.sign, s.bad, s.fail = 0, -1, 0, {}
                -- V1.0.67 (John Pork / kent.apk: GS, kollar, seri +-58, 0, +-29 hepsi kafada iskaladi): butun acilar
                -- denendi; extended / roll desync kafayi kaydiriyor -> bu rakibe govde (apply_body_aim, menu.ext_body).
                s.extended, s.ext_at = true, now
                say(("+%d iskaladi -> butun acilar kafada iskaladi (extended / roll desync): bu rakibe govde"):format(half))
            end
        elseif forced ~= nil and forced ~= 0 and (forced > 0) == (s.sign > 0) and fair and s.step == 0 then
            if ladder and abs(forced) == lim then
                s.fail[s.sign] = true
            end
            if s.sign < 0 then
                s.bad = s.bad + 1
                if s.bad >= 2 then
                    s.sign, s.bad = 1, 0
                    if was_on then
                        say(("-%d iki kez iskaladi -> body yaw +%d"):format(lim, lim))
                    end
                end
            else
                s.sign, s.bad = -1, 0
                if was_on then
                    say(("+%d iskaladi -> body yaw -%d"):format(lim, lim))
                end
            end
            if s.fail[-1] and s.fail[1] then
                s.step, s.bad, s.fail = 1, 0, {}
                say(("-%d ve +%d ikisi de iskaladi (fake yaw / kucuk desync) -> body yaw 0"):format(lim, lim))
            end
        end
        -- V1.0.79 (inceleme): hipotezler kapaliyken body yaw zorlanmaz; "GS yerine body yaw" satiri yazilmaz.
        if not was_on and S.armed(s) and on(menu.hypotheses) then
            say((s.n >= S.need and "%d resolver iskasi (durumdan bagimsiz)" or "%d iska, yan duruyor (statik)")
                :format(s.n) .. (" -> GS yerine body yaw %s%d"):format(s.sign < 0 and "-" or "+", lim))
        end
    elseif s ~= nil then
        local forced = shot.streak_yaw or shot.hyp_yaw
        -- V1.0.60 (inceleme): suresi dolmus seride basamak / iska kaydi tasinmaz.
        if now < s.last or now - s.last > S.window then
            s.step, s.fail, s.gmiss, s.extended = 0, {}, 0, nil
        end
        -- V1.0.68: kafa isabeti zemin kafa iskasi sayacini sifirlar.
        s.gmiss = 0
        if forced ~= nil then
            -- Zorlanan aciyla kafa (0 dahil): o aci dogru; seri kapanmaz. Tam aciyla kafa merdiveni ve eski
            -- iskalari sifirlar (o taraf calisiyor); 0 / yarim aciyla kafa o basamakta tutar.
            if forced ~= 0 then
                s.sign = forced > 0 and 1 or -1
            end
            s.bad = 0
            if abs(forced) == lim then
                s.step, s.fail = 0, {}
            end
            s.extended = nil
            if S.armed(s) then
                s.last = now
            end
        else
            if S.armed(s) and on(menu.hypotheses) then
                say("bitti (GS kafadan vurdu)")
            end
            s.n, s.side, s.bad, s.step, s.fail, s.extended, s.gmiss = 0, 0, 0, 0, {}, nil, 0
        end
    end
end

-- V1.0.79 (tum loglar, kisi bazli: dominik 1/16, Вася 1/13, John Pork 2/13, aimlarp 6/29, PhytoCannaBinoide 8/30 kafa;
-- ayni oyunculara govde nisani %72-76 isabet, %0 correction). Scout govdesi 2 isabette oldurur: kafa payi govde
-- isabetinin yarisinin (~%37) altindaysa govde daha az atista oldurur. Dusman basina, hafizada kalan sayac: yerdeki
-- hedefe sniper ile kafaya nisanli, yeterli hc'li atislarin sonucu (isabet ya da correction). n >= 12 ve kafa payi
-- <= %35 -> govde (apply_body_aim ext yolu). Her 4. atis kafaya serbest (prob): rakip taktigi birakirsa sayac duzelir.
resolver.hider = { min_n = 12, share = 0.35, cap = 30 }

resolver.hider.raw = function(key)
    local entry = key ~= nil and resolver.players[key] or nil
    local d = entry ~= nil and entry.hider or nil
    return d ~= nil and d.n >= resolver.hider.min_n and d.h <= d.n * resolver.hider.share, d
end

resolver.hider.is = function(key)
    local raw, d = resolver.hider.raw(key)
    return raw and floor(d.b or 0) % 4 ~= 3
end

resolver.hider.count = function(shot, target, head_hit, result, hit)
    if shot == nil or not shot.sniper or not shot.ground or shot.hitgroup ~= 1 or target == nil or shot.target ~= target
        or (shot.hitchance or 0) < (menu.hyp_chance ~= nil and menu.hyp_chance:get() or 70) then
        return
    end
    if not hit and result ~= "c" then
        return
    end
    local entry = resolver_entry(target)
    if entry == nil then
        return
    end
    local d = entry.hider or { n = 0, h = 0, b = 0 }
    entry.hider = d
    local was = resolver.hider.raw(player_id(target))
    d.n, d.h = d.n + 1, d.h + (head_hit and 1 or 0)
    if d.n > resolver.hider.cap then
        local k = resolver.hider.cap / d.n
        d.n, d.h = d.n * k, d.h * k
    end
    persist.dirty = true
    local now_on = resolver.hider.raw(player_id(target))
    if now_on ~= was and on(menu.resolver_log) then
        print(("[%s] resolver: %s kafa payi %d/%d (%d%%): %s"):format(SCRIPT, player_name(target), floor(d.h + 0.5),
            floor(d.n + 0.5), floor(d.h / d.n * 100 + 0.5),
            now_on and "kafa saklayan rakip -> sniper ile govde (her 4. atis kafa denemesi)" or "kafa tekrar tutuyor -> normal"))
    end
end

-- Kisi profili ornegi (saniyede bir) ve hafizadan taninan dusman icin haritada bir kez log.
resolver.observe = function(enemy)
    local key = player_id(enemy)
    if key == nil then
        return
    end
    local entry = resolver.players[key]
    local profile = enemy_watch.profile(enemy)
    -- Hafiza canli desenle dogrulanir (canli desen olculur olculmez): ayni (ya da ayni cok tarafli aile) ->
    -- dogrulandi; farkli -> tutmadi, eski desen sayilari yariya iner ki aliskanlik canli davranisa cabuk
    -- uysun. Haritada bir kez yazilir.
    if entry ~= nil and entry.remembered and entry.verified == nil and profile ~= nil and profile.pattern ~= nil then
        local habit = resolver.habit(entry)
        if habit ~= nil and habit.pattern ~= nil then
            local multi = enemy_watch.multi
            local same = habit.pattern == profile.pattern or (multi[habit.pattern] and multi[profile.pattern]) or false
            entry.verified = same
            if not same then
                for _, name in ipairs(enemy_watch.patterns) do
                    entry.profile[name] = (entry.profile[name] or 0) / 2
                end
            end
            if on(menu.resolver_log) then
                print(("[%s] resolver: %s hafiza %s: genelde %s, simdi %s%s"):format(SCRIPT,
                    entry.name or player_name(enemy), same and "dogrulandi" or "tutmadi", habit.pattern,
                    profile.pattern, same and "" or " (canli desen kullaniliyor, aliskanlik duzeltildi)"))
            end
        end
    end
    local now = realtime()
    if entry ~= nil and entry.sampled ~= nil and now >= entry.sampled and now - entry.sampled < 1 then
        return
    end
    if profile == nil then
        return
    end
    entry = entry or resolver_entry(enemy)
    if entry == nil then
        return
    end
    entry.sampled = now
    local p = entry.profile
    if p == nil then
        p = { n = 0, jitter = 0, static = 0, spin = 0, xway = 0, random = 0, def = 0, fd = 0 }
        entry.profile = p
    end
    p.n = p.n + 1
    if profile.pattern ~= nil then
        p[profile.pattern] = (p[profile.pattern] or 0) + 1
    end
    if profile.defensive then
        p.def = p.def + 1
    end
    if profile.fakeduck then
        p.fd = p.fd + 1
    end
    if p.n > 240 then
        for field, value in pairs(p) do
            p[field] = value / 2
        end
    end
    persist.dirty = true
    if entry.remembered and not entry.announced then
        entry.announced = true
        local habit = resolver.habit(entry)
        local parts = {}
        if habit ~= nil and habit.pattern ~= nil then
            parts[#parts + 1] = "genelde " .. (habit.pattern == "static" and "statik" or habit.pattern)
                .. " (dogrulanacak)"
        end
        if habit ~= nil and habit.def >= 0.2 then
            parts[#parts + 1] = ("defensive %%%d"):format(floor(habit.def * 100 + 0.5))
        end
        if habit ~= nil and habit.fd >= 0.1 then
            parts[#parts + 1] = ("fake duck %%%d"):format(floor(habit.fd * 100 + 0.5))
        end
        for slot, list in pairs(entry.angles or {}) do
            local outcomes = {}
            for c, o in ipairs(list) do
                outcomes[c] = { heads = o[1], misses = o[2] }
            end
            local best = hypothesis.known_good(outcomes)
            if best ~= nil then
                local state, pattern, wall = slot:match("^([^|]+)|(%a+)|(%a+)$")
                parts[#parts + 1] = ("%s %s%s aci %d%s"):format(state or slot, pattern or "?",
                    (wall == "side" and " duvarli") or (wall == "lby" and " lby") or "", hypothesis.yaw(best), DEG)
            end
        end
        if #parts > 0 and on(menu.resolver_log) then
            print(("[%s] resolver: %s tanindi (hafiza): %s"):format(SCRIPT, entry.name or player_name(enemy),
                table.concat(parts, ", ")))
        end
    end
end

-- Her tick butun gorunen dusmanlar icin: seviye, Force safe point (oyuncu listesi), hipotez. Hedefin
-- seviyesi "Prefer safe point" (silahin rage ayari) ve gostergeler icin dondurulur. Senin kendi safe point
-- ayarin hic dusurulmez.
local function apply_resolver(class, present)
    local lp_r = local_player()
    resolver.can_fire = class ~= nil and not MELEE[class] and class ~= "CC4" and not is_grenade(class)
        and lp_r ~= nil and weapon_ready(lp_r, 0)
    local target = resolver_target()
    local target_level, target_raw = 0, 0
    current.resolver, current.res_state, current.res_prior, current.hyp = 0, nil, false, nil
    for _, enemy in ipairs(enemy_list()) do
        present[enemy] = true
        local level, raw, state, prior, key, entry, misses, stalled = 0, 0, nil, false, nil, nil, 0, false
        if on(menu.resolver) then
            resolver.observe(enemy)
            raw, key, state, entry, prior, misses = resolver_level(enemy)
            level, stalled = stall_level(enemy, resolver.cap(raw, enemy), key, state, entry)
        end
        local yaw = hypothesis.update(enemy, key, state, raw, misses, stalled, entry)
        if yaw == nil and on(menu.resolver) and on(menu.hypotheses) and plist_available(PL.FORCE) then
            local prof = enemy_watch.profile(enemy)
            yaw = resolver.streak.yaw(key, prof ~= nil and prof.pattern or nil, enemy)
        end
        -- V1.0.75 (tum loglar, statik + yerde + yan duran (|bak| 45-135) rakibe kafa nisani: GameSense'in kendi resolver'i
        -- yeni loglarda %50 kafa / %37 correction, eskilerde %57 / %21; bizim zorladigimiz body yaw (kol / seri / brute,
        -- +-58) yeni loglarda 19 atista %0 kafa / %94 correction, eskilerde %44 / %44): bu rakipte body yaw zorlanmaz,
        -- kafa GameSense'e birakilir.
        if yaw ~= nil and on(menu.side_gs) and on_ground(enemy) and resolver.streak.side_on(enemy) then
            local prof_s = enemy_watch.profile(enemy)
            if prof_s ~= nil and prof_s.pattern == "static" then
                yaw = nil
                local now_s = realtime()
                resolver.side_logged = resolver.side_logged or {}
                local last_s = resolver.side_logged[enemy] or -1000
                if on(menu.resolver_log) and (now_s < last_s or now_s - last_s > 10) then
                    resolver.side_logged[enemy] = now_s
                    print(("[%s] resolver: %s yan duruyor (statik): body yaw zorlanmaz, kafa GS'de"):format(SCRIPT,
                        player_name(enemy)))
                end
            end
        end
        if not hypothesis.apply(enemy, yaw) then
            yaw = nil
        end
        if yaw ~= nil then
            -- Aci secildi: Force safe point o aciyi gereksiz kilar, Prefer yeter.
            level = 1
        end
        -- Dusuk can: Force safe point (V1.0.46), takilirsa (gorulurken 0.5 sn ates yok) birakilir.
        local hp = prop(enemy, "m_iHealth")
        local low = resolver.low or {}
        resolver.low = low
        if on(menu.resolver) and on(menu.low_hp_safe) and finite(hp) and hp > 0 and hp <= 30 and level < 2 then
            local l = low[enemy]
            local now_rt = realtime()
            if l == nil or l.hp ~= hp then
                l = { hp = hp, visible = 0, last = now_rt, relaxed = false }
                low[enemy] = l
            end
            if sees_me(enemy) and not l.relaxed and resolver.can_fire ~= false then
                l.visible = l.visible + max(0, min(0.1, now_rt - l.last))
                l.relaxed = l.visible >= K.FORCE_STALL
            end
            l.last = now_rt
            -- V1.0.50: aci secildiyse (hipotez / seri) ya da sadece kafa aciksa Force yazilmaz: Force safe point o
            -- aciyi gereksiz kilar, sadece kafa acikken atisi kilitleyebilir (resolver.cap ile ayni gerekce).
            if not l.relaxed and yaw == nil and resolver.body_open(enemy) then
                level = 2
            end
        else
            low[enemy] = nil
        end
        local user_sp = plist_user(enemy, PL.SAFE)
        if level >= 2 and user_sp ~= "On" then
            plist_override(enemy, PL.SAFE, "On")
        else
            plist_override(enemy, PL.SAFE, nil)
        end
        if enemy == target then
            target_level, target_raw = level, raw
            current.resolver = yaw ~= nil and 3 or level
            current.res_state, current.res_prior, current.hyp = state, prior == true, yaw
        end
    end
    -- Prefer safe point: hedefin seviyesi 1+ ise (Neverlose'daki gibi tek ayar, silahin grubunda).
    -- V1.0.47 (rakipler "extended yaw"; tum loglarda kafa atisi SP Prefer 110/144 %76, SP Default 12/19 %63): scout / AWP
    -- ile seviye 0'da da Prefer (bilinmeyen desync'e karsi; Prefer atisi engellemez, safe nokta varsa onu secer).
    local scope = rage_scope(class)
    local sniper_floor = (class == "CWeaponSSG08" or class == "CWeaponAWP") and on(menu.sniper_sp)
    if (target_level >= 1 or sniper_floor) and on(menu.resolver) and user_value("prefer_safe") ~= true then
        override("prefer_safe", true, scope)
    else
        override("prefer_safe", nil, scope)
    end
    return target, target_raw
end

-- Sahte kayit beklemesi: dusman defensive acinca simulasyon zamani geri gider (gordugumuz en yuksegin
-- gerisine); sunucu o zamani dusmanin ESKI konumuyla eslestirir, o kayda giden mermi (DT'nin iki mermisi
-- dahil) bosa gider. Kayit sahteyken o dusman oyuncu listesinde kisa sure "Add to whitelist" yapilir:
-- aimbot gercek kayit gelene kadar ona ates etmez, DT sarji gercek kayda kalir. Bir pencerede en fazla
-- max tick (GameSense'in defensive kaymasi kadar). Senin kendi whitelist'in hic degistirilmez.
-- V1.0.7 (oyun logu: surekli defensive acan dusmana neredeyse hic ates edilmedi, AI peek bos dondu):
--  - Duelloda beklenmez: dusman kafani goruyorsa ya da sen peek atiyorsan (Peek durumu, Quick peek tusu)
--    ates serbest, kayit secimi GameSense'in. Beklemek sadece aciyi sen tutarken (dusman seni gormezken)
--    bedava.
--  - Her beklemeden sonra (gercek kayit gelse de sinir dolsa da) cooldown tick ates serbest: surekli
--    defensive acan dusmana da duzenli sikilir.
-- V1.0.22 (V1.0.16-1.0.21 logu, 956 atis): sahte kayda giden atis %57 tuttu, gercek kayda giden %75; defensive
-- bittikten 0-2 tick sonra giden atis da %58 (ilk gercek kayit daha oturmadan). Varsayilan ACIK (kurallari
-- aynen: duelloda / goruluyorken beklenmez, en fazla max tick, sonra cooldown tick serbest) ve gercek kayit
-- geldikten sonra after tick daha beklenir.
-- V1.0.62 (kullanici: northgard "predictlemiyorsun" dedi): tum loglarda sahte kayda "bekleme yok: duello / peek" ile giden
-- 31 scout atisinin havadaki hedefe giden 8'inde 6 correction (%75; gercek kayitta havadaki hedef %25), yerdekilerde
-- correction %22 (normal %23 ile ayni; kalan iskalar spread / olum, beklemek onlari duzeltmez). Bu yuzden sen peek
-- atarken dusman seni GORMUYORSA ve HEDEF HAVADAYSA en fazla duel_max tick gercek kayit beklenir; yerde ya da seni
-- goruyorsa eskisi gibi beklenmez.
resolver.wait = { max = 14, after = 3, cooldown = 32, enemies = {}, log_every = 5, duel_max = 4 }

resolver.wait_apply = function(class, present)
    local gun = class ~= nil and not MELEE[class] and class ~= "CC4" and not is_grenade(class)
    local enabled = on(menu.resolver) and on(menu.wait_real) and gun and plist_available(PL.WHITELIST)
    local wait, now = resolver.wait, tickcount()
    wait.enabled = enabled
    local duel = current.state == "Peek" or afk.key()
    current.waiting = nil
    for _, enemy in ipairs(enemy_list()) do
        present[enemy] = true
        local w = wait.enemies[enemy]
        if w == nil then
            w = { ticks = 0, after = 0, free_until = -1000, logged = {} }
            wait.enemies[enemy] = w
        end
        local profile = enabled and enemy_watch.profile(enemy) or nil
        local cooling = now >= w.free_until - wait.cooldown and now < w.free_until
        local seen = sees_me(enemy)
        local mine = plist_user(enemy, PL.WHITELIST) == true
        local air = false
        if duel and not seen and profile ~= nil and profile.defensive_now then
            local st = enemy_state(enemy)
            air = st == "Air"
        end
        local free = profile == nil or cooling or seen or mine or (duel and (not air or w.ticks >= wait.duel_max))
        local fake = profile ~= nil and profile.defensive_now
        -- V1.0.109 (C6 benzetimi): tehdit disindaki dusmanin gorusu sirayla bakildigi icin gec gelir; seni goren dusman
        -- bu arada whitelist'te tutuluyordu (6 dusmanda ort. 1.6, en fazla 4 tick; 11 dusmanda 4 / 8 tick ates yok).
        -- Tutulacak dusmana iki tick'te bir dogrudan bakilir.
        if not free and (fake or w.ticks > 0) and exposure.check ~= nil
            and (w.checked == nil or now < w.checked or now - w.checked >= 2) then
            w.checked = now
            if exposure.check(enemy) then
                seen, free = true, true
            end
        end
        -- V1.0.47 (v46: sahte kayda giden atislar "bekleme yok" sebebi bilinmeden gitti): kayit sahteyken beklenmiyorsa
        -- sebebi tutulur; atis satirina "bekleme yok: <sebep>" yazilir.
        if fake and free then
            -- V1.0.62: ayni sahte kayit penceresinde birakilmanin asil sebebi (gorulme / peek siniri) sonraki
            -- cooldown tick'lerinde "cooldown" ile ezilmez.
            if not (cooling and w.why ~= nil) then
                -- V1.0.62: peek'te havadaki hedefe beklenip birakildiysa "peek: N tick beklendi" (bekleme vardi).
                w.why = (cooling and "cooldown")
                    or (duel and not seen and air and ("peek: %d tick beklendi"):format(w.ticks))
                    or (duel and not seen and "duello / peek")
                    or (duel and seen and "duello, seni goruyor")
                    or (seen and "seni goruyor") or (mine and "senin whitelist") or "?"
            end
            w.why_tick = now
        elseif not fake then
            w.why = nil
        end
        -- Sahte kayitta; ya da sahte kayit yeni bitti: ilk gercek kayittan sonra after tick daha (V1.0.22).
        local hold = not free and (fake or (w.ticks > 0 and w.after < wait.after))
        if hold then
            if not fake then
                w.after = w.after + 1
            end
            w.ticks = w.ticks + 1
            if w.ticks > wait.max then
                hold = false
            end
        end
        local written = hold and plist_override(enemy, PL.WHITELIST, true)
        if written then
            current.waiting = current.waiting or enemy
        else
            if w.ticks > 0 then
                w.free_until = now + wait.cooldown
                if fake then
                    w.why = w.ticks > wait.max and "sinir doldu" or (hold and "whitelist yazilamadi") or w.why
                    w.why_tick = now
                end
            end
            if w.ticks > 0 and on(menu.resolver_log) then
                -- Iki tur ayri hiz sinirli (surekli defensive'de konsol dolmasin).
                -- V1.0.47: bitis sebebi ayri yazilir (eskiden goruldugu / peek attigin icin birakilan bekleme de
                -- "gercek kayit geldi" diye yaziliyordu).
                local capped, real = w.ticks > wait.max, realtime()
                local label
                if capped then
                    label = fake and "sinir doldu, kayit hala sahte, ates serbest"
                        or "sinir doldu (gercek kayit gelmisti, sonrasi kesildi)"
                elseif hold then
                    label = "whitelist yazilamadi, ates serbest"
                elseif fake then
                    label = ("serbest birakildi (%s), kayit hala sahte"):format(w.why or "?")
                else
                    label = "gercek kayit geldi"
                end
                local kind = capped and "cap" or (fake and "free" or "real")
                local last = w.logged[kind] or -1000
                if real < last or real - last >= wait.log_every then
                    w.logged[kind] = real
                    print(("[%s] resolver: %s sahte kayitta (defensive): %d tick gercek kayit beklendi, %s"):format(
                        SCRIPT, player_name(enemy), min(w.ticks, wait.max), label))
                end
            end
            w.ticks, w.after = 0, 0
            plist_override(enemy, PL.WHITELIST, nil)
        end
    end
    for index in pairs(wait.enemies) do
        if not present[index] then
            wait.enemies[index] = nil
        end
    end
end

-- Sadece kafa kurali ogrenmesi (V1.0.8, oyun logu: scout gövdeyi 72 ile gorup kafa beklerken ates etmeden
-- olum): dusman seni gorurken scout "HP + 1" ile sadece oldurecek yere ates eder. Bir dusman seni sen bu
-- kuralla ates etmeden beklerken oldurduyse bu haritada ona karsi kural gevser (aimbot senin Min. damage'inle
-- govdeye de sikar); haritada 2 boyle olumde herkese karsi gevser. Yeni haritada sifirlanir.
-- V1.0.21: V1.0.19'un "seni gorurken gecici 70" gevsemesi kaldirildi (istek: Min. damage 100 kalsin; logda
-- 87 / 86 / 75 / 89 / 90 hasarli oldurmeyen govde atislari). Gevseme sadece HP + 1 kuralini kaldirir, senin
-- Min. damage'in yazilir.
resolver.held = { total = 0, enemies = {} }

resolver.head_relaxed = function(target)
    local held = resolver.held
    if held.total >= 2 then
        return true
    end
    local key = target ~= nil and player_id(target) or nil
    return key ~= nil and held.enemies[key] ~= nil
end

resolver.held_death = function(attacker)
    local key = player_id(attacker)
    if key == nil then
        return
    end
    local held = resolver.held
    held.enemies[key] = (held.enemies[key] or 0) + 1
    held.total = held.total + 1
    if on(menu.resolver_log) then
        local note = ""
        print(("[%s] ogrenildi: %s seni sen kafa beklerken (sniper, ates etmeden) oldurdu -> bu haritada %s govde de atilacak%s"):format(
            SCRIPT, player_name(attacker), held.total >= 2 and "herkese karsi" or "ona karsi", note))
    end
end

-- HvH silahlari: { hasar, zirh orani, menzil carpani, tek atis } (CS:GO silah dosyalari).
local apply_body_aim
do
    local WEAPONS = {
        CWeaponSSG08  = { 88, 1.7, 0.98, true },
        CWeaponAWP    = { 115, 1.95, 0.99, true },
        -- V1.0.47: R8 "tek atis" (sniper kurali / scout Body Aim dallari) sayilmaz: R8'de senin ayarlarin gecer.
        Revolver      = { 86, 1.864, 0.94, false },
        CWeaponSCAR20 = { 80, 1.65, 0.98, false },
        CWeaponG3SG1  = { 80, 1.65, 0.98, false },
        CDEagle       = { 63, 1.864, 0.81, false },
    }

    local function dt_ready()
        return dt_on() and charge.value >= 1
    end

    -- Once gercek hasar: gozumuzden hedefin gogsune mermi izi (duvar, mesafe, zirh dahil). Iz atilamazsa
    -- silah degerleri ve mesafeyle hesaplanir. Dusman basina 4 tick onbellek (hedef 2 tick).
    local chest_cache = {}
    local function chest_damage(lp, target, info, is_target)
        local tick = tickcount()
        local cached = chest_cache[target]
        if cached ~= nil and cached.info == info and tick >= cached.tick and tick - cached.tick < (is_target and 2 or 4) then
            return cached.value
        end
        local value
        local eye, chest = eye_of(lp), hitbox_of(target, 5)
        if eye ~= nil and chest ~= nil then
            value = bullet_damage(lp, eye, chest, target)
        end
        if value == nil then
            value = info[1]
            local mine, theirs = origin_of(lp), origin_of(target)
            if mine ~= nil and theirs ~= nil then
                local dx, dy, dz = theirs.x - mine.x, theirs.y - mine.y, theirs.z - mine.z
                value = value * info[3] ^ (sqrt(dx * dx + dy * dy + dz * dz) / 500)
            end
            local armor = prop(target, "m_ArmorValue")
            if not finite(armor) or armor > 0 then
                value = value * info[2] / 2
            end
        end
        chest_cache[target] = { tick = tick, value = value, info = info }
        return value
    end

    -- "Force" govde ates engelleyebilir: dusman seni goruyorken K.FORCE_STALL sn o hedefe ates edilmediyse
    -- "Prefer"e inilir; o hedefe bir atis gelince yeniden "Force" denenir.
    local function body_stall(target)
        local stall = resolver.body_stalls[target]
        local key = player_id(target)
        if stall == nil or stall.key ~= key then
            stall = { key = key, visible = 0, last = nil, relaxed = false }
            resolver.body_stalls[target] = stall
        end
        local now = realtime()
        if stall.last ~= nil and (exposure.now or exposure.any) and not stall.relaxed and resolver.can_fire ~= false then
            stall.visible = stall.visible + max(0, min(0.1, now - stall.last))
            if stall.visible >= K.FORCE_STALL then
                stall.relaxed = true
            end
        end
        stall.last = now
        return stall.relaxed and "Prefer" or "Force"
    end

    -- Bir dusman icin Body Aim karari (Neverlose V1.0 kurallari). Donus: istenen ("Prefer" / "Force" /
    -- "Default" / nil), oldurucu mu, takilma izleniyor mu.
    -- Donus: istenen body aim, oldurucu mu, takilma izleniyor mu, DT ciftiyle oldurucu govde hasari (yoksa nil).
    local function decide(lp, class, enemy, level, is_target, sniper_rule)
        local wanted, lethal, stalled = nil, false, false
        local info = WEAPONS[class]
        local health = prop(enemy, "m_iHealth")
        if sniper_rule then
            wanted = "Prefer"
            local chest = chest_damage(lp, enemy, info, is_target)
            lethal = finite(health) and health > 0 and health <= chest
            -- V1.0.26 "DT cifti": govde x 2 >= can ise oldurucu sayilir (ilk govde, ikincisi ~1 sn sonra). V1.0.34'te
            -- kaldirilmisti, V1.0.45'te geri (V1.0.30-33: 9 cift atisin 7'si oldurme).
            local pair = nil
            if not lethal and on(menu.dt_pair) and dt_ready() and finite(health) and health > 0 and finite(chest)
                and chest >= K.DT_PAIR_MIN and health <= 2 * chest then
                lethal, pair = true, chest
            end
            local since = realtime() - resolver.aim_time
            if lethal and enemy == resolver.aim_target and since >= 0 and since <= K.AIM_TARGET_HOLD then
                wanted, stalled = body_stall(enemy), true
            end
            return wanted, lethal, stalled, pair
        end
        if info ~= nil and finite(health) and health > 0 then
            local chest = chest_damage(lp, enemy, info, is_target)
            if health <= chest then
                wanted, lethal, stalled = body_stall(enemy), true, true
            elseif not info[4] and dt_ready() and health <= 2 * chest then
                wanted = "Prefer"
            elseif info[4] then
                -- V1.0.35: kimse seni gormezken (sniper kurali yok) scout kafa isabeti %55 (48/88), gorulurken %84
                -- (16/19); iki grup arasindaki tek ayar farki Body Aim (Prefer / Default). Senin Min. damage'in 90+
                -- ise govde tam canliya zaten ates edilmez (oldurmeyen govde atisi olmaz): Prefer. Daha dusukse eski
                -- davranis (Default: 87-93 govde vuruslarindan sonra dusman hayatta kaliyordu).
                local user_md = user_value("min_damage")
                if get("md_override") == true and get("md_override_key") == true then
                    -- Min. damage override tusu basiliysa aimbot o degeri kullanir.
                    local v = get("md_override_value")
                    user_md = finite(v) and v or user_md
                end
                wanted = (finite(user_md) and user_md >= 90) and "Prefer" or "Default"
            end
        end
        local gun = class ~= nil and not MELEE[class] and class ~= "CC4" and not is_grenade(class)
        if wanted == nil and level >= 2 and gun and not (info ~= nil and info[4]) then
            wanted = "Prefer"
        end
        local profile = enemy_watch.profile(enemy)
        -- Sahte kayit, fake duck ya da LC kirma (GameSense yerini tahmin eder): genis govde hatayi tolere eder.
        if wanted == nil and gun and not (info ~= nil and info[4]) and profile ~= nil
            and (profile.defensive_now or profile.fakeduck or profile.lc) then
            wanted = "Prefer"
        end
        return wanted, lethal, stalled
    end

    local PLIST_BODY_VALUE = { Prefer = "On", Force = "Force", Default = "Off" }
    local HP_PLUS_ONE = 101
    -- Bicak / zeus tutan dusman bu kadar yakinken (V1.0.14): oldurmese de vurulur, Min. damage en fazla 30.
    -- Oyun logunda ilk atis (bacak -37 / mide -51) ikinci govde atisini (75+) oldurucu yapti; yuksek tutmak
    -- ilk atisi geciktirir. Log yaklasma basina bir kez (V1.0.15: yakinda durdukca 5 sn'de bir yaziyordu).
    local KNIFE_MD = { dist = 320, value = 30, who = nil, seen = -1000 }
    -- V1.0.22: biri kafani gorurken kafa olduremiyorsa govde 70+ (scout zirhli gogse 85-87) icin gecici 70.
    local EXPOSED_BODY = { value = 70, who = nil, seen = -1000 }
    -- V1.0.26: DT cifti govdeyi olduruyor: log hiz siniri.
    local DT_PAIR = { who = nil, seen = -1000 }

    apply_body_aim = function(lp, class, target, level, present)
        local exposed = not exposure.available or exposure.now or exposure.soon or exposure.any
        local info = WEAPONS[class]
        -- V1.0.47: R8 bu kurala girmez (v46: R8 82 govde hasariyla 0.45 sn bekledi, deagle'a oldun; R8 olumleri scout
        -- kuralini "ogrenildi" diye kapatiyordu). R8'de senin kendi Min. damage'in gecer. Kural SSG08 / AWP.
        -- V1.0.51: "ogrenildi" gevsemesi sadece HP + 1'i kaldirir; DT cifti ve sahte kayitta govde kurali kalir
        -- (v46b/v47d/v50: gevsemeden sonra harita sonuna kadar hic "DT cifti" yok, MD 100 ile scout sadece kafa).
        local sniper_kind = on(menu.head_only) and info ~= nil and info[4] and exposed
        local sniper_rule = sniper_kind and not resolver.head_relaxed(target)
        -- Senin baim tusun (Force body aim) basiliyken oyuncu ayarlarina dokunulmaz.
        local user_force = get("force_body") == true
        local target_lethal, target_wanted, target_pair = false, nil, nil

        -- Sahte kayda kafa atisi yok (sniper): hedefin kaydi defensive'de ve govde olduruyorsa o hedefe
        -- "Force" body aim (Neverlose'da gogus + mide hitbox'lari). En fazla 12 tick, sonra 0.5 sn serbest.
        local f = resolver.fake
        local now = realtime()
        if target ~= f.index then
            f.index, f.ticks = target, 0
        end
        local fake_body = false
        local mine = on(menu.knife_md) and origin_of(lp) or nil
        local melee_near = nil

        for _, enemy in ipairs(enemy_list()) do
            present[enemy] = true
            if mine ~= nil and melee_near == nil and MELEE[weapon_class(enemy)] then
                local pos = origin_of(enemy)
                if pos ~= nil then
                    local dx, dy, dz = pos.x - mine.x, pos.y - mine.y, pos.z - mine.z
                    -- V1.0.66 (denetim): duvar / kat arkasindaki bicakli MD'yi dusurmesin; gorus cizgisi ve kat farki.
                    if dx * dx + dy * dy + dz * dz < KNIFE_MD.dist * KNIFE_MD.dist and abs(dz) < 128 then
                        local e1, e2 = eye_of(lp), eye_of(enemy)
                        local fr, hit = nil, nil
                        if e1 ~= nil and e2 ~= nil then
                            fr, hit = trace_line(lp, e1, e2)
                        end
                        if fr ~= nil and (fr >= 0.97 or hit == enemy) then
                            melee_near = enemy
                        end
                    end
                end
            end
            local wanted, lethal, stalled, pair = nil, false, false, nil
            if on(menu.smart_baim) then
                -- Seviye 2 kurali her dusmanin kendi seviyesiyle (oyuncu basina karar).
                local enemy_level = enemy == target and level or 0
                if enemy ~= target and on(menu.resolver) then
                    local key = player_id(enemy)
                    local entry = key ~= nil and resolver.players[key] or nil
                    enemy_level = entry ~= nil and entry_level(entry, enemy_state(enemy)) or 0
                end
                wanted, lethal, stalled, pair = decide(lp, class, enemy, enemy_level, enemy == target, sniper_kind)
            end
            if not stalled then
                resolver.body_stalls[enemy] = nil
            end
            if enemy == target then
                target_lethal, target_wanted, target_pair = lethal, wanted, pair
                local profile = enemy_watch.profile(enemy)
                local cooling = now >= f.free_until - f.cooldown and now < f.free_until
                local body_only = sniper_kind and profile ~= nil and profile.defensive_now and lethal and pair == nil
                    and on(menu.fake_body) and not cooling
                if body_only then
                    f.ticks = f.ticks + 1
                    if f.ticks > f.max then
                        f.free_until, body_only = now + f.cooldown, false
                    end
                end
                if not body_only then
                    f.ticks = 0
                end
                if body_only then
                    fake_body, wanted = true, "Force"
                    if on(menu.resolver_log) and (now < f.logged or now - f.logged > 5) then
                        f.logged = now
                        print(("[%s] resolver: %s sahte kayitta (defensive): sniper oldurecek govdeye, kafa gercek kayda"):format(
                            SCRIPT, player_name(enemy)))
                    end
                end
            end
            local user_plist = plist_user(enemy, PL.BODY)
            local value = wanted ~= nil and PLIST_BODY_VALUE[wanted] or nil
            if user_force or (user_plist ~= nil and user_plist ~= "-") or value == nil then
                plist_override(enemy, PL.BODY, nil)
            else
                plist_override(enemy, PL.BODY, value)
            end
        end
        current.fake_body = fake_body
        if sniper_kind then
            current.lethal = target_lethal
        else
            current.lethal = target_wanted == "Prefer" or target_wanted == "Force"
        end

        -- Kafa ya da oldurucu atis: tek atisli silahta Min. damage "HP + 1" (GameSense'te 101), aimbot sadece
        -- oldurecek yere ates eder. Senin daha yuksek minimum hasarin ve Minimum damage override tusun
        -- dusurulmez (istisnalar asagida: yakindaki bicak / zeus ve sen acarsan DT cifti; V1.0.59'dan beri
        -- varsayilan kapali). Sadece elindeki silahin grubu seciliyken yazilir.
        local scope = rage_scope(class)
        local min_damage = nil
        local user_md = user_value("min_damage")
        local md_override = get("md_override") == true and get("md_override_key") == true
        if sniper_rule then
            min_damage = HP_PLUS_ONE
            if (finite(user_md) and user_md >= min_damage) or md_override then
                min_damage = nil
            end
        end
        -- DT cifti olduruyor (V1.0.26): Min. damage gecici olarak govde hasarinin 1 altina iner ki aimbot ilk
        -- mermiyi govdeye atsin; ikincisi scout / AWP'de surguden sonra (~1 sn) gelir. Override tusun basiliysa
        -- dokunulmaz. V1.0.59: secenek varsayilan kapali (loglarda 27 cift atista 23 olum).
        local pair_md = false
        if sniper_kind and target_pair ~= nil and not md_override then
            local value = max(1, floor(target_pair) - 1)
            if not finite(user_md) or user_md > value then
                pair_md, min_damage = true, value
                local fresh = DT_PAIR.who ~= target or now < DT_PAIR.seen or now - DT_PAIR.seen > 5
                DT_PAIR.who, DT_PAIR.seen = target, now
                if on(menu.hit_log) and fresh then
                    print(("[%s] %s: DT cifti olduruyor (govde %d x 2 >= can %d), Min. damage gecici %d"):format(
                        SCRIPT, player_name(target), floor(target_pair + 0.5), prop(target, "m_iHealth") or 0, value))
                end
            end
        end
        -- Bicak / zeus tutan dusman yakin: senin yuksek Min. damage'in da gecici en fazla 30'a iner (override
        -- tusun basiliysa onun degeri kalir). Bicakla gelen 1 sn icinde olduruyor; 30 + govde 75 = olu.
        local knife_md = melee_near ~= nil and (target == nil or target == melee_near) and class ~= nil and not MELEE[class] and class ~= "CC4" and not is_grenade(class)
            and not md_override
        -- V1.0.68 (inceleme): zeus tutan hedefe sonraki kurallar (govde 70+, extended govde) oldurmeyen MD yazamaz.
        local zeus_near = knife_md and weapon_class(melee_near) == "CWeaponTaser"
        if knife_md then
            -- V1.0.68 (tum loglar, kisi bazli analiz): zeus tutana MD 30 zarar verdi (oldurmeyen 21 isabetten sonra 17 olum,
            -- 2 kill; zeus tek vurusta olduruyor, yarali birakmak isabet degil). Zeus'a sadece oldurucu atis (MD = cani);
            -- bicakta MD 30 kalir (14 kill / 15 olum, ise yariyor).
            local zeus = weapon_class(melee_near) == "CWeaponTaser"
            local value = KNIFE_MD.value
            if zeus then
                local hp = prop(melee_near, "m_iHealth")
                value = (finite(hp) and hp > 0) and hp or nil
            end
            if zeus and not (value ~= nil and finite(user_md) and user_md > value) then
                -- Can MD'den az degil: normal kural (kafa / HP + 1) aynen kalir.
                knife_md = false
            else
                min_damage = (value ~= nil and finite(user_md) and user_md > value) and value or nil
            end
            local fresh = KNIFE_MD.who ~= melee_near or now < KNIFE_MD.seen or now - KNIFE_MD.seen > 2
            if knife_md then
                KNIFE_MD.who, KNIFE_MD.seen = melee_near, now
            end
            if knife_md and min_damage ~= nil and on(menu.hit_log) and fresh then
                if zeus then
                    print(("[%s] %s zeus ile yakinda: sadece oldurucu (MD %d)"):format(SCRIPT, player_name(melee_near), min_damage))
                else
                    print(("[%s] %s bicak ile yakinda: Min. damage gecici %d (oldurmese de vur)"):format(
                        SCRIPT, player_name(melee_near), KNIFE_MD.value))
                end
            end
        end
        -- Biri kafani goruyor, hedefin kafasi olduremiyor ama govdesi 70+ aliyor: gecici 70 (V1.0.22, secenek).
        local body_md = false
        if not knife_md and not zeus_near and not md_override and on(menu.head_only) and on(menu.exposed_body) and info ~= nil and info[4]
            and target ~= nil and not target_lethal and (exposure.now or exposure.any)
            and (not finite(user_md) or user_md > EXPOSED_BODY.value) then
            local chest = chest_damage(lp, target, info, true)
            if chest ~= nil and chest >= EXPOSED_BODY.value then
                body_md, min_damage = true, EXPOSED_BODY.value
                local fresh = EXPOSED_BODY.who ~= target or now < EXPOSED_BODY.seen or now - EXPOSED_BODY.seen > 5
                EXPOSED_BODY.who, EXPOSED_BODY.seen = target, now
                if on(menu.hit_log) and fresh then
                    print(("[%s] %s seni goruyor, kafa olduremiyor: govde %d icin Min. damage gecici %d"):format(
                        SCRIPT, player_name(target), floor(chest + 0.5), EXPOSED_BODY.value))
                end
            end
        end
        -- V1.0.67: extended / roll suphesi (seri butun acilari kafada iskaladi): o rakibe govde zorlanir ve Min. damage
        -- govde hasarinin 1 altina iner (kafasi hicbir acidan vurulamayan rakip icin MD 100'un tek istisnasi).
        local ext_md = false
        local ext_why = nil
        if target ~= nil and on_ground(target) then
            local tkey = player_id(target)
            ext_why = (on(menu.ext_body) and resolver.streak.is_extended(tkey) and "extended / roll suphesi (butun acilar kafada iskaladi)")
                or (on(menu.hider_body) and resolver.hider.is(tkey) and "kafa saklayan rakip (kafa payi <= %35)") or nil
        end
        if not knife_md and not zeus_near and not md_override and ext_why ~= nil and info ~= nil and info[4] and target ~= nil
            and not target_lethal then
            local chest = chest_damage(lp, target, info, true)
            if chest ~= nil and chest >= 60 then
                local value = max(1, floor(chest) - 1)
                if not finite(user_md) or user_md > value then
                    ext_md, min_damage = true, value
                end
                if plist_user(target, PL.BODY) == nil or plist_user(target, PL.BODY) == "-" then
                    plist_override(target, PL.BODY, "Force")
                end
                if on(menu.hit_log) and (resolver.ext_logged ~= target or now - (resolver.ext_at or -1000) > 5) then
                    resolver.ext_logged, resolver.ext_at = target, now
                    print(("[%s] %s: %s: govde %d, Min. damage gecici %d"):format(
                        SCRIPT, player_name(target), ext_why, floor(chest + 0.5), value))
                end
            end
        end
        -- V1.0.108: siperli govde atisi (bkz. K.cover.rule): kosullar saglaninca Min. damage gecici 70. Govdesi oldurmeyen
        -- rakiplerde govde tercihi kapatilir: kafa vurulabiliyorsa aimbot kafayi secer, 70'lik govde ancak kafa yokken.
        local cover_md = false
        if K.cover ~= nil and scope ~= nil and on(menu.head_only) and info ~= nil and info[4] and target ~= nil
            and not target_lethal and not knife_md and not zeus_near and not md_override and not pair_md and not body_md
            and not ext_md and (not finite(user_md) or user_md > K.COVER.value) then
            cover_md = K.cover.rule(lp, target, chest_damage(lp, target, info, true))
            if cover_md then
                min_damage = K.COVER.value
                if not user_force then
                    for _, enemy in ipairs(enemy_list()) do
                        local ehp, own_plist = prop(enemy, "m_iHealth"), plist_user(enemy, PL.BODY)
                        if (own_plist == nil or own_plist == "-") and finite(ehp)
                            and ehp > chest_damage(lp, enemy, info, enemy == target) then
                            plist_override(enemy, PL.BODY, "Off")
                        end
                    end
                end
            end
        elseif K.cover ~= nil then
            K.cover.since = nil
        end
        current.head_only = min_damage ~= nil and scope ~= nil and not knife_md and not body_md and not pair_md and not ext_md
            and not cover_md
        override("min_damage", min_damage, scope)
    end

    -- Havada sniper: Minimum hit chance gecici menu.air_hc (V1.0.27). Yerde ya da baska silahta senin degerin
    -- geri gelir; senin degerin zaten daha dusukse dokunulmaz. Silah grubu seciliyken yazilir (rage_scope).
    -- V1.0.66 (exploit arastirmasi + loglar): ping spike kapali. GameSense surumundeki tum atislarda backtrack 0t (genis
-- backtrack penceresi hic kullanilmadi), spike acikken skor tablosu pingi ~90 (kapaliyken 5-10), isabet ayni (%63.6 /
-- %62), tahmin (prediction error) iskasi %6.9 / %1. Script kapaninca / unload'da senin ayarin geri gelir.
resolver.ping_spike = function()
    if on(menu.ping_off) then
        override("ping_spike", false)
        local map = try(globals.mapname)
        if user_value("ping_spike") == true and resolver.ps_map ~= map and on(menu.hit_log) then
            resolver.ps_map = map
            print(("[%s] ping spike kapatildi (backtrack hep 0t; spike'ta tahmin iskasi %%6.9, kapaliyken %%1)"):format(SCRIPT))
        end
    else
        override("ping_spike", nil)
    end
end

-- V1.0.66: scout / AWP'de quick stop "Early" (isabet gorunmeden once frenlemeye baslar). Loglarda peek'te oldurucu
-- hasar gorulmesinden atisa medyan 0.09 sn (~6 tick fren); "once gordum ama oldum" 40 olumun 36'si tek mermi. Senin
-- diger secimlerin korunur, "Duck" eklenmez (kafani indirir). R8 haric.
resolver.quick_stop = function(class)
    local scope = rage_scope(class)
    -- V1.0.103 (V1.0.102 logu: geri cekilmede 0.6 sn'de 7-8 birim): atistan sonra siperine donerken GameSense'in quick
    -- stop'u kapali; yoksa hedef hala gorunurken hareketi frenliyordu. Surgu cekilirken ates zaten yok.
    local R = K.retreat
    if R ~= nil and R.dest ~= nil and scope ~= nil then
        override("quick_stop", false, scope)
        override("quick_stop_opts", nil, scope)
        return
    end
    local opts, qs_on = nil, nil
    if on(menu.qs_early) and scope ~= nil and (class == "CWeaponSSG08" or class == "CWeaponAWP") then
        local user = user_value("quick_stop_opts")
        if type(user) == "table" then
            local has = false
            for _, v in ipairs(user) do
                if v == "Early" then
                    has = true
                end
            end
            if not has then
                opts = { "Early" }
                for _, v in ipairs(user) do
                    opts[#opts + 1] = v
                end
            end
        end
        if user_value("quick_stop") == false then
            qs_on = true
        end
        if opts ~= nil and on(menu.hit_log) and resolver.qs_logged ~= scope then
            resolver.qs_logged = scope
            print(("[%s] quick stop: %s icin Early eklendi (senin: %s)"):format(SCRIPT, tostring(scope),
                #user > 0 and table.concat(user, "+") or "-"))
        end
    end
    override("quick_stop", qs_on, scope)
    override("quick_stop_opts", opts, scope)
end

-- V1.0.103 (V1.0.102 logu, ilk kez senin aimbot ayarlarin): scout'ta "Avoid unsafe hitboxes" Head + Chest + Stomach.
-- Rakibin desync'i yuzunden kafasi "guvenli" degilse (butun aci tahminlerinde ayni yere dusmuyorsa) aimbot o kafaya
-- hic sikmaz: ince gorunen kafaya ates yok, tam acilana kadar bekleme. Salter acikken scout / AWP'de bu listeden
-- sadece Head cikarilir (gogus / mide ayni kalir); kapaliyken senin ayarin. Deney unsafe_head olcer.
resolver.unsafe_head = function(class)
    local scope = rage_scope(class)
    local wanted = nil
    if scope ~= nil and refs.avoid_unsafe ~= nil and (class == "CWeaponSSG08" or class == "CWeaponAWP") then
        -- Senin listen (bu silah grubunun; ezdiysek ezmeden onceki). V1.0.104: listede Head var mi, deneyin kosulu
        -- icin hatirlanir (K.xp.user_unsafe_head): kosul yalnizca scout / AWP elindeyken okunan degere bakar.
        local user = user_value("avoid_unsafe")
        if type(user) == "table" then
            local rest, had = nil, false
            for _, v in ipairs(user) do
                if v == "Head" then
                    had = true
                end
            end
            K.xp.user_unsafe_head = had
            if had and on(menu.unsafe_head) then
                rest = {}
                for _, v in ipairs(user) do
                    if v ~= "Head" then
                        rest[#rest + 1] = v
                    end
                end
                wanted = rest
            end
        end
    end
    override("avoid_unsafe", wanted, scope)
end

resolver.air_hitchance = function(lp, class)
        local value = menu.air_hc ~= nil and menu.air_hc:get() or 0
        local scope = rage_scope(class)
        local wanted = nil
        if finite(value) and value > 0 and SNIPERS[class] and lp ~= nil and not on_ground(lp) then
            local user_hc = user_value("hit_chance")
            if not finite(user_hc) or user_hc > value then
                wanted = value
            end
        end
        -- V1.0.81: yerde scout icin taban (bkz. menu.scout_hc). Havadaki atislar senin degerinde kalir.
        local floor_hc = menu.scout_hc ~= nil and menu.scout_hc:get() or 0
        -- V1.0.102: seni goren biri varken (duello) taban daha dusuk olabilir: aimbot daha erken ates eder.
        local duel = menu.duel_hc ~= nil and menu.duel_hc:get() or 0
        if finite(duel) and duel > 0 and finite(floor_hc) and floor_hc > duel and (exposure.now or exposure.any) then
            floor_hc = duel
        end
        if wanted == nil and finite(floor_hc) and floor_hc > 0 and class == "CWeaponSSG08" and lp ~= nil and on_ground(lp) then
            local user_hc = user_value("hit_chance")
            if finite(user_hc) and user_hc < floor_hc then
                wanted = floor_hc
            end
        end
        override("hit_chance", wanted, scope)
    end

    -- V1.0.85: hizli sarj (bkz. menu.fast_charge). Her tick yazilir; kosul bitince senin ayarin geri gelir (kapaninca /
    -- unload'da da: ezme sistemi). Guvenlik: sadece surgulu silah elindeyken ve atese 0.2 sn'den fazla varken; silah
    -- hazirlanirken aimbot her durumda acik.
    resolver.fc = { on = false, from = nil, n = 0, full = 0, ticks = 0 }
    resolver.fast_charge = function(lp, class)
        local F = resolver.fc
        local want = on(menu.fast_charge) and refs.rage_enabled ~= nil and lp ~= nil
            and (class == "CWeaponSSG08" or class == "CWeaponAWP") and not afk.on and not fd_on()
            and dt_on() and charge.value < 0.99 and not weapon_ready(lp, 0.2) and #enemy_list() > 0
            and user_value("rage_enabled") ~= false
        if want then
            if not F.on then
                F.on, F.from = true, tickcount()
            end
            override("rage_enabled", false)
            return
        end
        if F.on then
            local took = tickcount() - (F.from or tickcount())
            local filled = dt_on() and charge.value >= 0.99
            F.on, F.from = false, nil
            if took >= 0 and took < 256 then
                F.n, F.ticks = F.n + 1, F.ticks + took
                F.full = F.full + (filled and 1 or 0)
            end
            if on(menu.debug_log) then
                print(("[%s] dbg hizli sarj: %d tick aimbot kapali, %s (toplam %d kez, %d doldu, ort %.0f tick)"):format(
                    SCRIPT, took, filled and "DT doldu" or "DT dolmadan bitti", F.n, F.full, F.ticks / max(1, F.n)))
            end
        end
        override("rage_enabled", nil)
    end
end

local function update_flip(s, exploit, choked)
    -- Bir onceki paket gonderildiyse yeni bir choke dongusu basliyor demektir.
    if choked ~= 0 then
        return
    end
    flip.packets = flip.packets + 1
    local target = exploit and s.delay:get() + flip.extra or 1
    -- Faz 8 (V1.0.27): bir taraf asym paket daha uzun; uzun taraf her 4 cevirmede degisir.
    local phase = BRUTE_PHASES[current.brute]
    if exploit and phase ~= nil and phase.asym ~= nil and flip.side == (flip.step % 8 < 4) then
        target = target + phase.asym
    end
    if flip.packets < target then
        return
    end
    if s.body_yaw:get() == "Random" then
        flip.side = random(0, 1) == 1
    else
        flip.side = not flip.side
    end
    flip.packets = 0
    flip.step = flip.step + 1
    local spread = s.delay_random:get() or 0
    flip.extra = spread > 0 and random(0, spread) or 0
    flip.yaw_n = random() * 2 - 1
    flip.mod_n = random() * 2 - 1
    flip.limit_n = random()
    flip.rand_side = random(0, 1) == 1
end

local function round(x)
    return floor(x + 0.5)
end

local function normalize_yaw(yaw)
    yaw = (yaw + 180) % 360 - 180
    if yaw == -180 then
        yaw = 180
    end
    return yaw
end

local function clamp(x, low, high)
    return max(low, min(high, x))
end

local PITCHES = { Down = "Down", Minimal = "Minimal", Off = "Off" }
local NATIVE_MODIFIERS = { Center = true, Offset = true, Random = true, Skitter = true }

-- GameSense'te desync miktari ayri bir ayar degil: Body yaw "Static" degeri ~2 x desync (luasense
-- formulu: 60 derece desync = 120+), en buyuk 180. Tam desync (58+) icin 180 yazilir.
local function body_amount(limit)
    if limit >= 58 then
        return 180
    end
    return clamp(round(limit * 2), 0, 180)
end

-- Kendi body yaw pose parametremizden gercek taraf (body freestanding'de tarafi GameSense secer).
local function pose_side(lp)
    local pose = prop(lp, "m_flPoseParameter", 11)
    if finite(pose) then
        -- V1.0.52: apply()'in kurali (true = sag = negatif body yaw = logda negatif dsy); eskiden ters (fs modunda
        -- "sol/sag" ve gosterge V1.0.36-51 boyunca tersti).
        return pose * 120 - 60 < 0
    end
    return nil
end

-- AA'yi GameSense ayarlarina yazar. side true = sag (GameSense'te negatif body yaw; luasense'in
-- eslesmesi: negatif body yaw <-> sag yaw). hidden_pitch / hidden_yaw: defensive penceresinde gonderilen
-- sahte acilar (nil: yok).
local function apply(v, lp)
    -- V1.0.72: granat yardimcisi atarken (pim + birakis) GameSense AA kapali: atis acisini ezmesin.
    override("aa_enabled", not current.nade_throw)
    if v.hidden_pitch ~= nil and refs.pitch_value ~= nil then
        override("pitch", "Custom")
        override("pitch_value", clamp(round(v.hidden_pitch), -89, 89))
    else
        override("pitch", PITCHES[v.pitch] or "Down")
        override("pitch_value", nil)
    end
    override("yaw_base", v.yaw_base == "Local View" and "Local view" or "At targets")
    override("yaw", "180")
    local yaw = v.yaw_offset
    if v.hidden_yaw ~= nil then
        yaw = yaw + v.hidden_yaw
    end
    override("yaw_offset", normalize_yaw(round(yaw)))
    if NATIVE_MODIFIERS[v.modifier] then
        override("yaw_jitter", v.modifier)
        override("jitter_offset", clamp(round(v.mod_offset), -180, 180))
    else
        override("yaw_jitter", "Off")
    end
    local side = v.side
    if v.body == "Off" then
        override("body_yaw", "Off")
    else
        local limit = side and v.right or v.left
        override("body_yaw", "Static")
        override("body_value", side and -body_amount(limit) or body_amount(limit))
    end
    local body_fs = v.body == "Static" and v.body_fs == "On"
    override("body_fs", body_fs)
    if body_fs and lp ~= nil then
        local actual = pose_side(lp)
        if actual ~= nil then
            side = actual
        end
    end
    override("freestanding", v.freestand == true)
    if v.freestand then
        override("freestanding_key", ALWAYS_ON)
    else
        override("freestanding_key", nil)
    end
    override("edge_yaw", false)
    -- V1.0.47: extended desync (roll). Sadece yerde ve yavasken; govde desync yoksa da 0.
    local roll = nil
    local roll_on = on(menu.roll)
    -- V1.0.57: roll acildigi anda en iyi deger (45, en buyuk yatma) yazilir; sonra elle degistirirsen dokunulmaz.
    -- V1.0.62 (ozellik denetimi): ilk tick'te (yukleme / reload) sadece durum kaydedilir; kayitli ozel Roll degerin her
    -- yuklemede 45'e ezilmesin, sadece senin kapali -> acik gecisinde yazilsin.
    if current.roll_was == nil then
        current.roll_was = roll_on
    end
    if roll_on and not current.roll_was and menu.roll_value ~= nil then
        pcall(menu.roll_value.set, menu.roll_value, 45)
    end
    current.roll_was = roll_on
    if refs.roll ~= nil and roll_on then
        roll = 0
        if v.body ~= "Off" and lp ~= nil and on_ground(lp) and speed2d(lp) < 100 and prop(lp, "m_MoveType") ~= 9 then
            local amount = menu.roll_value ~= nil and menu.roll_value:get() or 45
            amount = finite(amount) and clamp(round(amount), 0, 45) or 45
            -- Taraf desync tarafinda; roll'luyken kafa yenince ters cevrilir (roll resolver'i tarafi tahmin eder).
            local lean = side
            if current.roll_flip then
                lean = not lean
            end
            roll = lean and amount or -amount
        end
    end
    override("roll", roll)
    current.roll = roll

    current.side = side
    current.freestand = v.freestand
    if v.body == "Off" then
        current.limit = 0
    elseif side then
        current.limit = v.right
    else
        current.limit = v.left
    end
end

-- Bicak / zeus / bomba ile exploit degismez, son silahinki korunur.
local NON_GUNS = { CKnife = true, CKnifeGG = true, CWeaponTaser = true, CC4 = true }
local exploit_memory = { choice = nil }

-- Safe recharge (GameSense'te sarji bekletme API'si yok): DT sarj olurken oyuncu sunucuda ~14 tick yerinde
-- donar. Biri kafani goruyorken (ya da birazdan gorecekken) ve atistan / fake duck'tan sonra en fazla
-- K.RECHARGE_HOLD_MAX sn, DT kisa sure kapatilir: sarj baslamaz; siperin arkasina gecince DT acilir ve
-- dolar. Sadece DT'de (GameSense'te HS sarji olculemiyor).
-- V1.0.22 (V1.0.16-1.0.21 logu): beklerken DT kapali ve defensive yok, yani ciplaksin. "sarj bekle" ile 179
-- mermi / 70 kafa yendi, 57'si Peek'te ve cogu atistan sonraki 0.3 sn icinde. Peek'te ve yururken (siper
-- yok, zaten goruluyorsun) beklenmez: DT hemen dolar, defensive geri gelir. Bekleme ust siniri 1.2 -> 0.5 sn.
local own = { last_shot = -1000, round = nil }
local recharge = { held = false, fakeduck = false, released = -1000 }

-- Beklemenin bir sey kazandirmadigi durumlar: Peek ve yurume (V1.0.22).
recharge.exposed_anyway = function()
    -- V1.0.35 (istek: "egilirken vurulmam daha zor olsun"; v30-v33b, egik 84 vurulma): egikken DT yarim sarjda
    -- (%10-%90, sarj olurken sunucuda donuyorsun) gelen mermilerin %55'i kafa (11/20), DT dolu ya da 0'dayken %17
    -- (10/59). Defensive egikken kafayi korumuyor (26% / 29%). Egikken Peek'te ve egik yururken de sarj bekletilir
    -- (gorulurken, en fazla 0.5 sn); ayakta Peek'te V1.0.22 kurali kalir (orada bekleme 70 kafa yedirmisti).
    if exposure.ducked and on(menu.crouch_recharge) and current.state ~= "Air crouch" and current.state ~= "Air" then
        return false
    end
    if current.state == "Peek" then
        return true
    end
    local lp = local_player()
    return lp ~= nil and speed2d(lp) > K.RECHARGE_MOVE_SPEED
end

-- Sniper mermisiyle fake duck birakildi (V1.0.14): o sniper'in ikinci mermisi en erken 1.25 sn sonra.
-- Sarj beklemeden hemen dolarsa DT ve defensive o mermiden once geri gelir (V1.0.12 logu: birakildiktan
-- 1 sn sonra DT %10 iken ikinci mermiyle olum).
recharge.after_hit = function(now)
    local h = own.fd_hit
    return h ~= nil and on(menu.fd_hit) and now >= h.time and now - h.time <= 3
end

-- V1.0.68 (kisi bazli analiz): "sarj bekle" sirasinda (DT kapali, defensive yok) bicak / zeus olumleri ve oto sniper
-- kafalari (bekleme sirasinda oto isabetlerinin 8/15'i kafa, digerlerinde 19/128). Yakinda bicak (260u) / zeus (420u)
-- varsa ya da elinde SCAR-20 / G3SG1 olan biri seni goruyorsa sarj bekletilmez. Donus: sebep metni ya da nil.
recharge.threat = function()
    local lp = local_player()
    local mine = lp ~= nil and origin_of(lp) or nil
    if mine == nil then
        return nil
    end
    for _, enemy in ipairs(enemy_list()) do
        local cls = weapon_class(enemy)
        if cls == "CKnife" or cls == "CKnifeGG" or cls == "CWeaponTaser" then
            local pos = origin_of(enemy)
            if pos ~= nil then
                local dx, dy, dz = pos.x - mine.x, pos.y - mine.y, pos.z - mine.z
                local lim = cls == "CWeaponTaser" and 420 or 260
                if dx * dx + dy * dy + dz * dz < lim * lim and abs(dz) < 128 then
                    return cls == "CWeaponTaser" and "zeus yakin" or "bicak yakin"
                end
            end
        elseif cls == "CWeaponSCAR20" or cls == "CWeaponG3SG1" then
            -- Seni goruyor ya da son 32 tick'te sana ates etti (mermi kafanin yanindan gecti).
            local sh, t = exposure.shot, tickcount()
            if sees_me(enemy) or (sh ~= nil and sh.index == enemy and t >= sh.tick and t - sh.tick <= 32) then
                return "oto goruyor"
            end
        end
    end
    return nil
end

recharge.decide = function(wants_dt)
    local fakeduck = fd_on()
    if recharge.fakeduck and not fakeduck then
        recharge.released = realtime()
    end
    recharge.fakeduck = fakeduck
    local hold = false
    recharge.no_hold = nil
    if wants_dt and on(menu.safe_recharge) and exposure.available and not fakeduck
        and not recharge.after_hit(realtime()) and not recharge.exposed_anyway() then
        local since = realtime() - max(own.last_shot, recharge.released)
        -- Tutulurken DT kapali, tahmini sarj 0: sinir yine 1.2 sn.
        hold = charge.value < 1 and since >= 0 and since <= K.RECHARGE_HOLD_MAX and seen_by_enemy()
        if hold then
            -- V1.0.68: sadece gercek bekleme adayinda bakilir (her tick degil).
            recharge.no_hold = recharge.threat()
            hold = recharge.no_hold == nil
        end
    end
    recharge.held = hold
    return hold
end

-- Durumun exploit secimi.
-- Fake duck: DT ve HS fake duck'la birlikte calismaz. DT acikken GameSense fake lag'i "Double tap fake lag
-- limit"e ceker, fake duck'in 14 tick choke'u bozulur; DT fake duck sirasinda sarj olmaya calisir ve atis
-- sunucuyla farkli egilme / isabet hesabiyla gider ("spread" iskasi, kafa acikta). Auto exploit acikken
-- fake duck boyunca ikisi de kapatilir (eskiden senin bind'lerine birakiliyordu); birakinca durumun
-- exploit'i doner.
local function apply_exploit(s, class)
    if fd_on() and on(menu.auto_exploit) then
        recharge.decide(false)
        override("doubletap", false)
        override("doubletap_key", nil)
        override("hideshots", false)
        override("hideshots_key", nil)
        return
    end
    local choice = s ~= nil and s.exploit ~= nil and s.exploit:get() or "Binds"
    if not on(menu.auto_exploit) then
        choice = "Binds"
    end
    -- V1.0.35 AFK: exploit tam acik, her silahta DT.
    if afk.on then
        choice = "Double tap"
    end
    if choice ~= "Binds" and not afk.on then
        local holding_gun = class ~= nil and not NON_GUNS[class] and not is_grenade(class)
        local sniper_setting = menu.sniper_exploit:get()
        local sniper_hs = SNIPERS[class] and (sniper_setting == "Hide shots" or (sniper_setting == "Auto (learn)" and sniper.choice == "hs"))
        -- Auto: sunucunun reddettigi exploit birakilir (bkz. sniper.reject).
        if SNIPERS[class] and sniper_setting == "Auto (learn)" then
            if sniper.avoided("hs") and not sniper.avoided("dt") then
                sniper_hs = false
            elseif sniper.avoided("dt") and not sniper.avoided("hs") then
                sniper_hs = true
            end
        end
        if sniper_hs and on(menu.sniper_air_dt) and exposure.airborne == true then
            sniper_hs = false
        end
        if sniper_hs then
            choice = "Hide shots"
        elseif not holding_gun and exploit_memory.choice ~= nil then
            choice = exploit_memory.choice
        end
        if holding_gun then
            exploit_memory.choice = choice
        end
    end
    local user_dt = choice == "Binds" and user_value("doubletap") == true and get("doubletap_key")
    -- V1.0.79 (inceleme): AA durumuna degil gercek hava durumuna bakar; sadece biri seni goruyorken (ya da birazdan
    -- gorecekken) ve bir kez basladiysa inene kadar. Kimse gormuyorsa DT acik kalir: inince yeniden sarj yok.
    -- V1.0.80 (northgard: "hala havada isinlaniyon, kirdigin an inmen lazim"; loglar: teleporttan sonraki 1.5 sn'de yenen
    -- ilk mermilerin 90/128'i (%70) hala havadayken): DT durumunda havada DT hic kapanmaz (havada / takeoff'ta dolu DT'yi
    -- kapatmak = "hala isinlaniyom" suphelisi); sarj inise saklanir ve tek discharge batch yerde bitecek sekilde atilir
    -- (bkz. teleport.land_fire). V1.0.78'in dayanagi ("havada DT %0 daha az kafa") silah karisikligiydi: teleportsuz hava
    -- isabetleri, atan ssg08/awp: DT %0 5/13, DT dolu 82/145; diger silahlar: DT %0 0/13. HS / DT'siz Binds durumlari ve
    -- havada teleport kapaliyken V1.0.79 aynen.
    local airborne = exposure.airborne == true
    local dt_choice = choice == "Double tap" or user_dt == true
    local L = exposure.land
    L.dt = dt_choice
    -- V1.0.80 (inceleme): yerde "Block jump while seen" ziplamayi iptal ediyorsa (bosluk basili, durum Air) ucus yok;
    -- V1.0.79 gibi Smart / air_lag defensive zorlanir.
    current.air_dt = (L.policy and dt_choice and (airborne or ((L.air_move == true or current.state == "Air"
        or current.state == "Air crouch") and not L.jump_blocked))) or nil
    current.air_lc = on(menu.air_lc) and not afk.on and airborne and not (dt_choice and on(menu.air_teleport))
        and (recharge.air_latch == true or seen_by_enemy())
    recharge.air_latch = current.air_lc or nil
    local hold = recharge.decide(dt_choice and not current.air_lc)
    -- V1.0.78 (northgard: "havada bt takiliyor, fl girip cikiyor, dt kapa ac yapinca normal"; hilesinin logu seni havada
    -- delta=28t backtrack ile vurdu; tum loglar, havada yenen mermi (oto haric): DT dolu 189'da %52 kafa, DT %0 64'te %33,
    -- HS 44'te %81): DT / HS acikken GameSense fake lag'i "DT fake lag limit"e (1) ceker, havada LC kirilmaz, kayit
    -- geride takili kalir. Havadayken DT ve HS kapali: fake lag senin tam degerinde, LC kirilir. Yere inince geri acilir.
    if current.air_lc then
        override("doubletap", false)
        override("doubletap_key", nil)
        override("hideshots", false)
        override("hideshots_key", nil)
        return
    end
    if choice == "Double tap" then
        override("doubletap", not hold)
        override("doubletap_key", ALWAYS_ON)
        override("hideshots", false)
        override("hideshots_key", nil)
    elseif choice == "Hide shots" then
        override("doubletap", false)
        override("doubletap_key", nil)
        override("hideshots", true)
        override("hideshots_key", ALWAYS_ON)
    else
        if hold then
            override("doubletap", false)
        else
            override("doubletap", nil)
        end
        override("doubletap_key", nil)
        override("hideshots", nil)
        override("hideshots_key", nil)
    end
end

-- Temiz atis (V1.0): silah ates edebiliyorken ve hedefe gozumuzden Min. damage'i gecen mermi gidiyorsa
-- kendi lag'imiz durur (Break LC, zorlanan defensive, hidden acilar, havada teleport). Acilinca 6 tick acik
-- kalir; aimbot ates edince 14 tick (DT'nin ikinci mermisi ve hemen arkasindaki atis lag'e denk gelmesin).
-- Ani peek icin: biri seni goruyorken (ya da birazdan gorecekken) iz her tick atilir (yoksa 2 tick'te bir),
-- kafa / gogus / mide / ust gogus / kalca / uyluklara bakilir ve hareket ediyorsan 0.1 sn sonraki gozden de
-- (kafa, gogus, mide): defensive atistan once kesilir, atis anina denk gelmez.
-- V1.0.26: fire_hold 14 -> 6. V1.0.25 logunda kafa mermilerinin 12'si kendi DT atisindan 0.4 sn icinde geldi;
-- 14 tick, DT sarjinin geri gelmesi kadar surup defensive'i bir o kadar daha geciktiriyordu. DT'nin ikinci
-- mermisi 1-2 tick sonra gider, 6 tick ona yeter.
local clean_shot = { every = 2, hold = 6, fire_hold = 6, checked = -1000, index = nil, until_tick = -1000,
    from_tick = -1000, boxes = { 0, 5, 3, 6, 2, 7, 8 }, ahead = 0.1, ahead_boxes = 3, ahead_speed = 50,
    FLAG = 2048, flag_until = -1000, by = nil }

-- V1.0.21: GameSense'in kendi "vurulabilir" bayragi (ESP flags, bit 11; wraith / Etterance / Multi-Tools bunu
-- kullanir): ragebot o dusmani su an vurabiliyor. Iz tek basina yetmiyordu: V1.0.17 logunda 364 scout
-- atisinin 205'i defensive zorlanirken gitti (%47-51 isabet; temiz atislar %64) ve "spread" iskalari
-- neredeyse sadece bunlarda. Herhangi bir dusmanda bayrak varsa temiz atis (hedef secili olmasa da).
-- Bayragi tasiyan dusman ya da false; API yoksa nil.
clean_shot.flagged = function()
    if type(entity.get_esp_data) ~= "function" then
        return nil
    end
    for _, enemy in ipairs(enemy_list()) do
        local ok, data = pcall(entity.get_esp_data, enemy)
        local flags = (ok and type(data) == "table") and data.flags or nil
        if finite(flags) then
            local ok_bit, hit = pcall(bit.band, flags, clean_shot.FLAG)
            if ok_bit and hit ~= 0 then
                return enemy
            end
        end
    end
    return false
end

-- Aimbot'un su an kullandigi Min. damage (override tusu basiliysa override degeri).
local function active_min_damage()
    if get("md_override") == true and get("md_override_key") == true and refs.md_override_value ~= nil then
        local v = get("md_override_value")
        if finite(v) then
            return v
        end
    end
    local md = get("min_damage")
    return finite(md) and md or 0
end

-- Aimbot'un ates etmesi icin gereken hasar: Min. damage; 100 ustu can + fark (101 = can + 1).
clean_shot.need = function(target)
    local md = active_min_damage()
    if md > 100 then
        local hp = prop(target, "m_iHealth")
        return (finite(hp) and hp or 100) + md - 100
    end
    return max(1, md)
end

clean_shot.shootable = function(lp, target)
    if not trace_available or dormant(target) then
        return false
    end
    local eye = eye_of(lp)
    if eye == nil then
        return false
    end
    local need = clean_shot.need(target)
    local eyes = { eye }
    local vel = velocity_of(lp)
    if vel.x * vel.x + vel.y * vel.y > clean_shot.ahead_speed * clean_shot.ahead_speed then
        eyes[2] = vector(eye.x + vel.x * clean_shot.ahead, eye.y + vel.y * clean_shot.ahead, eye.z)
    end
    for n, from in ipairs(eyes) do
        for b, hitbox in ipairs(clean_shot.boxes) do
            local point = (n == 1 or b <= clean_shot.ahead_boxes) and hitbox_of(target, hitbox) or nil
            if point ~= nil then
                local points = { point }
                if hitbox == 0 then
                    for _, side in ipairs(side_points(point, from, exposure.edge)) do
                        points[#points + 1] = side
                    end
                end
                for _, p in ipairs(points) do
                    local damage = bullet_damage(lp, from, p, target)
                    if damage ~= nil and damage >= need then
                        return true
                    end
                end
            end
        end
    end
    return false
end

-- Aimbot ates etti (aim_fire): o hedefe fire_hold tick temiz atis.
clean_shot.fired = function(target)
    local tick = tickcount()
    clean_shot.by = clean_shot.by or "atis"
    clean_shot.fire_until = tick + clean_shot.fire_hold
    clean_shot.index, clean_shot.checked = target, tick
    clean_shot.from_tick, clean_shot.until_tick = tick, max(clean_shot.until_tick, tick + clean_shot.fire_hold)
end

clean_shot.update = function(lp, target, armed)
    local tick = tickcount()
    clean_shot.by = nil
    -- V1.0.56: harita / sunucu degisince tickcount bastan baslar; eski haritanin pencereleri (bayrak, iz, atis) temizlenir
    -- (yoksa yeni haritada dakikalarca "bayrak" temiz atis sayilip defensive kesiliyordu).
    if tick < (clean_shot.checked or -1000) - 1 or tick < (clean_shot.flag_until or -1000) - clean_shot.hold - 1 then
        clean_shot.flag_until, clean_shot.trace_until, clean_shot.fire_until = -1000, -1000, -1000
        clean_shot.until_tick, clean_shot.from_tick, clean_shot.checked = -1000, -1000, -1000
        clean_shot.index, clean_shot.trace_index = nil, nil
    end
    if not on(menu.clean_shot) or not armed then
        clean_shot.until_tick = -1000
        return false
    end
    -- V1.0.21: V1.0.9'un "ayna defensive"i (hedef sahte kayittayken temiz atis yok) kaldirildi. 3 atisa
    -- dayaniyordu; V1.0.10-1.0.19 loglarinda sahte kayittaki dusmana giden 132 scout atisinin hepsi bu
    -- yuzden kendi defensive'imiz zorlanirken gitti ve %47-52 tuttu; sahte kaydin kendi maliyeti ~4 puan
    -- (lag'li atislarda %51'e karsi %47), kendi defensive'imizin maliyeti ~15 puan.
    if clean_shot.flagged() then
        if not (tick <= clean_shot.until_tick and tick >= clean_shot.from_tick) then
            clean_shot.from_tick = tick
        end
        clean_shot.until_tick = max(clean_shot.until_tick, tick + clean_shot.hold)
        clean_shot.flag_until = tick + clean_shot.hold
    end
    if target == nil then
        if tick <= clean_shot.flag_until then
            clean_shot.by = "bayrak"
            return true
        end
        clean_shot.until_tick = -1000
        return false
    end
    local index = target
    local every = (exposure.now or exposure.soon or exposure.any) and 1 or clean_shot.every
    if index ~= clean_shot.index or tick < clean_shot.checked or tick - clean_shot.checked >= every then
        -- Hedef degisti: izin tuttugu sure sifirlanir (bayragin tuttugu sure degil).
        if index ~= clean_shot.index and tick > clean_shot.flag_until then
            clean_shot.until_tick = -1000
        end
        clean_shot.index, clean_shot.checked = index, tick
        if index ~= clean_shot.trace_index then
            clean_shot.trace_until, clean_shot.trace_index = -1000, index
        end
        if clean_shot.shootable(lp, target) then
            if not (tick <= clean_shot.until_tick and tick >= clean_shot.from_tick) then
                clean_shot.from_tick = tick
            end
            clean_shot.until_tick = max(clean_shot.until_tick, tick + clean_shot.hold)
            clean_shot.trace_until = tick + clean_shot.hold
        end
    end
    local clean = tick <= clean_shot.until_tick and tick >= clean_shot.from_tick
    if clean then
        -- V1.0.55: kaynaklar ayri (eskiden bayrak izi, atis penceresi de "iz" yaziliyordu): bayrak / iz / ikisi / atis.
        local flag, trace = tick <= clean_shot.flag_until, tick <= (clean_shot.trace_until or -1000)
        clean_shot.by = (flag and trace and "bayrak+iz") or (flag and "bayrak") or (trace and "iz")
            or (tick <= (clean_shot.fire_until or -1000) and "atis") or "iz"
    end
    return clean
end

-- cmd / pmax / pdiff / ptick: predict_command olcumu (asagida).
local tickbase = { max = 0, left = 0, sent = nil, since_sent = 0, jump = false, cmd = nil, pmax = 0, pdiff = 0,
    ptick = -1000 }

-- Defensive penceresi iki yoldan anlasilir: tickbase gordugumuz en yuksek degerin gerisine kaydirildiysa;
-- ya da DT doluyken iki paket arasinda tickbase geri gittiyse veya aradaki komut sayisindan fazla ileri
-- sicradiysa.
local function update_tickbase(lp, choked)
    local tb = prop(lp, "m_nTickBase")
    if not finite(tb) then
        tickbase.left, tickbase.jump, tickbase.sent, tickbase.since_sent = 0, false, nil, 0
        return
    end
    if abs(tb - tickbase.max) > 64 then
        tickbase.max = 0
    end
    if tb > tickbase.max then
        tickbase.max = tb
        tickbase.left = 0
    else
        tickbase.left = min(14, max(0, tickbase.max - tb))
    end
    tickbase.since_sent = tickbase.since_sent + 1
    local c = dt_charge()
    if c ~= nil and c < 1 then
        tickbase.jump = false
    elseif choked == 0 and tickbase.sent ~= nil then
        local diff = tb - tickbase.sent
        tickbase.jump = diff < 0 or diff > tickbase.since_sent
    end
    if choked == 0 then
        tickbase.sent = tb
        tickbase.since_sent = 0
    end
end

-- V1.0.12: GameSense'te defensive'i gosteren olcum (luasense ve hysteria'nin yontemi): run_command'in komutu
-- tahmin edilince (predict_command; eski komutlarin yeniden tahmini sayilmaz) tickbase gordugumuz en yuksek
-- degerin 3-14 tick gerisindeyse defensive acik. setup_command'daki olcum gercek oyunda defensive'i hic
-- gormedi (V1.0.10-1.0.11 loglarinda hic "DEF acik" yok); hidden pitch / yaw o yuzden hic uygulanmiyordu.
listen("run_command", protect("tickbase", function(cmd)
    tickbase.cmd = cmd.command_number
end))

listen("predict_command", protect("tickbase", function(cmd)
    if cmd.command_number == nil or cmd.command_number ~= tickbase.cmd then
        return
    end
    local tb = prop(local_player(), "m_nTickBase")
    if not finite(tb) then
        return
    end
    if abs(tb - tickbase.pmax) > 64 then
        tickbase.pmax = tb
    end
    tickbase.pdiff = tickbase.pmax - tb
    tickbase.pmax = max(tickbase.pmax, tb)
    tickbase.ptick = tickcount()
end))

-- predict_command son 2 tick icinde defensive gorduyse.
tickbase.predicted = function()
    local tick = tickcount()
    return tick >= tickbase.ptick and tick - tickbase.ptick <= 2 and tickbase.pdiff >= 3 and tickbase.pdiff <= 14
end

-- Fake duck'ta DT / HS kapali: defensive olamaz (V1.0.10 logunda fake duck'ta bir kez yanlis "DEF acik").
local function defensive_active()
    if fd_on() then
        return false
    end
    return tickbase.left > 0 or tickbase.jump or tickbase.predicted()
end

local apply_defensive
do
    local function hidden_pitch_value(s)
        local mode = s.hidden_pitch:get()
        if mode == "Down" then return 89 end
        if mode == "Up" then return -89 end
        if mode == "Zero" then return 0 end
        if mode == "Switch" then return flip.side and 89 or -89 end
        if mode == "Random" then return random(-89, 89) end
        if mode == "Custom" then return s.hidden_pitch_value:get() end
        return nil
    end

    local function hidden_yaw_value(s)
        local mode = s.hidden_yaw:get()
        if mode == "Sideways" then return flip.side and 90 or -90 end
        if mode == "Spin" then return normalize_yaw(tickcount() * menu.hidden_spin:get() * 3) end
        if mode == "Random" then return random(-180, 180) end
        if mode == "Forward" then return 180 end
        if mode == "Custom" then return s.hidden_yaw_value:get() end
        return nil
    end

    -- HS icin "On peek" emulasyonu: Break LC acildiktan sonra bu kadar tick acik kalir.
    local HS_LC_HOLD = 32
    local hs_lc = { until_tick = -1000 }

    -- "Smart" + DT: biri kafani gordugu (ya da 0.2 sn icinde gorecegi) surece ve gorus kesildikten sonra
    -- SMART_HOLD tick daha defensive zorlanir.
    -- V1.0.25 (V1.0.24 logu, 75 isabet / 48 kafa): kafa mermilerinin 36'sinda saldiran "gormedi" idi, 32'sinde
    -- vurulma aninda bile izi kapaliydi, 16'sinda kaydi sahteydi: defensive'li dusman ekranda gorunmeden ates
    -- ediyor, gorus sistemi onu hic yakalayamiyor. Defensive penceresi acikken kafa %38, kapaliyken %53-69.
    -- Bu yuzden Smart, SMART_NEAR birim icinde (dormant olmayan) bir dusman varken de zorlar: gorunmesi
    -- beklenmez (gormeden vuranlarin mesafesi 245-1991, yarisi 1600+: uzak scout). Temiz atis yine kazanir.
    local SMART_HOLD = 8
    local SMART_NEAR = 1800
    local smart = { last = -1000 }

    local function enemy_near()
        local mine = origin_of(local_player())
        if mine == nil then
            return false
        end
        for _, enemy in ipairs(enemy_list()) do
            local pos = origin_of(enemy)
            if pos ~= nil then
                local dx, dy, dz = pos.x - mine.x, pos.y - mine.y, pos.z - mine.z
                if dx * dx + dy * dy + dz * dz <= SMART_NEAR * SMART_NEAR then
                    return true
                end
            end
        end
        return false
    end

    local function smart_window(now)
        if seen_by_enemy() or enemy_near() then
            smart.last = now
        end
        return now >= smart.last and now - smart.last <= SMART_HOLD
    end

    -- "Defensive vs enemy peeks": "On peek" durumlarinda bir dusman sana dogru peek atarken DT defensive'i
    -- zorlanir ve ANTI_HOLD tick daha surer.
    -- V1.0.23: kafani gorurken peek atiyorsa (ya da seni yeni gordu) silahin hazirken de zorlanir. Eskiden
    -- "ates edemiyorken" sartı vardi; logda kafa mermilerinin %42'si dusman seni gordukten < 0.1 sn sonra
    -- geldi (1 sn+ gorenlerde %17), dururken %53 / freestanding'de %54. Temiz atis varsa (hedefe mermi geciyor)
    -- zorlama zaten kalkar (apply_defensive: not clean), yani atisini geciktirmez.
    local ANTI_HOLD = 16
    local anti = { last = -1000 }

    local function anti_window(now)
        if exposure.peeked or exposure.enemy_peek then
            anti.last = now
        end
        return now >= anti.last and now - anti.last <= ANTI_HOLD
    end

    -- V1.0.18 (enderphobia "Weapon switch" tetigi; luasense / XYESOSENSE defensive'i: weaponselect): silah
    -- cekilirken (ya da o tick silah secilirken) zaten ates edemiyorsun, DT defensive'i zorlanir. Silah
    -- 0.15 sn icinde hazir olacaksa birakilir (temiz atis, armed ile ayni sinir). Canli dusman yokken yok.
    -- Bicakli dusman yakinken de (Avoid backstab'in buldugu, XYESOSENSE) zorlanir.
    local SWITCH_LEAD = 0.15

    local function switch_window(cmd)
        if not on(menu.switch_def) then
            return false
        end
        local ok, select = pcall(function() return cmd.weaponselect end)
        local selecting = ok and finite(select) and select ~= 0
        if not selecting and not weapon_switching(local_player(), SWITCH_LEAD) then
            return false
        end
        return #enemy_list() > 0
    end

    -- GameSense: defensive cmd.force_defensive ile zorlanir (Neverlose'daki Lag Options / HS "Break LC" yerine).
    -- "On peek": GameSense'in kendi davranisi (zorlama yok) + Smart / anti-peek / AI peek zorlamalari.
    -- Hidden acilar: defensive penceresi tickbase'den gorulurken pitch / yaw menu ayarina yazilir.
    -- Donus: hidden pitch, hidden yaw (o tick yoksa nil).
    apply_defensive = function(cmd, s, class, state, moving, armed, clean)
        local dt, hs = dt_on(), hs_on()
        local mode = s ~= nil and s.def_mode ~= nil and s.def_mode:get() or "Off"
        if afk.on and (mode == "Off" or mode == "On peek") then
            mode = "Smart"
        end
        if not (dt or hs) or mode == "Off" or is_grenade(class) or fd_on() then
            return nil, nil
        end
        local now = tickcount()
        local paused = resolver.paused
        local lc_ok = not paused("LC")
        local on_peek = mode == "On peek" or mode == "Smart"
        if on_peek and hs and (state == "Peek" or moving or seen_by_enemy() or exposure.peeking ~= nil) then
            hs_lc.until_tick = now + HS_LC_HOLD
        end
        local hs_peek = on_peek and hs and lc_ok and not clean and now <= hs_lc.until_tick
            and now >= hs_lc.until_tick - HS_LC_HOLD
        local airborne = state == "Air" or state == "Air crouch"
        -- V1.0.51 (V1.0.45-48: havada her mermide kafa %31, yerde %20; havada DEF acik 2/14, kapali 14/38; DT dolu ama
        -- DEF yok havada vurulmalarin 7/8'i "temiz (bayrak)"): scout / AWP ile havadayken GameSense'in "vurulabilir"
        -- bayragi tek basina hava defensive'ini kesmez (havada aimbot ancak hit chance tutarsa sikar). Iz ya da gercek
        -- atis (aim_fire) yine keser.
        -- V1.0.55 notu: bayrak acikken iz de tutsa hava defensive'i surer (V1.0.52 incelemesi: izi one almak V1.0.51
        -- duzeltmesini geri alirdi); "bayrak+iz" etiketiyle ikisinin birlikte ne siklikla oldugu olculecek.
        if clean and airborne and on(menu.air_lag) and SNIPERS[class] and class ~= "Revolver"
            and tickcount() <= clean_shot.flag_until then
            clean = false
            current.air_keep = true
        else
            current.air_keep = nil
        end
        local window = mode == "Smart" and (smart_window(now) or (airborne and on(menu.air_lag)))
        local guard = mode == "On peek" and on(menu.anti_peek) and anti_window(now)
        local peeking = on_peek and exposure.peeking ~= nil and on(menu.peek_defensive)
        local switching = on_peek and switch_window(cmd)
        local knife = on_peek and current.backstab ~= nil and on(menu.backstab_def)
        local use_force = on(menu.smart_force)
        if on(menu.def_ab) then
            use_force = charge.round_no % 2 == 1
        end
        if not use_force then
            window, guard, peeking = false, false, false
        end
        -- V1.0.80: DT'li ucusta (kalkis tick'inden yerde 2. tick'e kadar) defensive zorlanmaz: sarj inis teleportuna
        -- saklanir, discharge ile ayni komuta denk gelmez. Veri: teleportsuz hava isabetleri, DT dolu, DEF acik 38/75
        -- kafa, kapali 49/92 (fark yok).
        if current.air_dt then
            window, guard, peeking, switching, knife = false, false, false, false, false
        end
        -- Re-arm cooldown (V1.0.45): gorulmeye devam ederken defensive bittiyse 1 sn yeniden zorlanmaz, DT dolar. Ilk
        -- gorus / dusman peek'i, hava, AI peek, silah degisimi, bicakli yakin ve AFK haric.
        if window and on(menu.def_cooldown) and not (guard or peeking or switching or knife or afk.on or airborne
            or exposure.peeked or exposure.enemy_peek) then
            local since = realtime() - (charge.def_end or -1000)
            if since >= 0 and since < 1.0 then
                window = false
            end
        end
        local forced = (window or guard or peeking or switching or knife or afk.on) and dt and exploit_active()
            and not paused("DEF") and not clean
        current.defensive = (not on_peek and not clean) or hs_peek or forced
        current.forced = forced
        -- V1.0.52: "(hava, bayrak)" sadece defensive gercekten zorlandiysa.
        current.air_keep = (current.air_keep and forced) or nil
        current.anti = forced and guard
        current.switching = forced and switching
        current.knife_def = forced and knife

        -- Break LC sadece DT kapaliyken gecerli (DT, HS'den once gelir).
        local break_lc = on_peek and hs_peek or (not on_peek and hs and lc_ok and not clean)
        current.lc = break_lc and not dt
        local force
        if on_peek then
            force = forced or current.lc
        elseif mode == "Always on" then
            force = not clean and (dt or current.lc)
        else
            local ticks = s.def_ticks:get() or 14
            local number = cmd.command_number or now
            force = not clean and number % ticks == 0
        end
        -- V1.0.80: "Always on" / "Tick based" de DT'li ucusta zorlamaz (sarj inis teleportuna).
        if force and not on_peek and current.air_dt then
            force = false
        end
        if force then
            pcall(function() cmd.force_defensive = true end)
        end

        if clean or not current.defensive or not defensive_active() then
            current.hidden = false
            return nil, nil
        end
        local hp, hy = hidden_pitch_value(s), hidden_yaw_value(s)
        -- V1.0.51: gizli aci gercekten gonderildi mi (vurulma satirinda "gizli Nt").
        current.hidden = (hp ~= nil and refs.pitch_value ~= nil) or hy ~= nil
        if current.hidden then
            current.hidden_tick = tickcount()
        end
        return hp, hy
    end
end

-- Sen ates etmezken (atistan sonraki 1 sn haric) durum basina DT dolu orani ve defensive penceresi orani.
local function sample_exploit(state)
    local dt, hs = dt_on(), hs_on()
    if not (dt or hs) then
        return
    end
    local since = realtime() - own.last_shot
    if since >= 0 and since <= K.DT_SHOT_GRACE then
        return
    end
    local entry = stat_for(state)
    if recharge.held then
        return
    end
    if dt then
        entry.dt_ticks = entry.dt_ticks + 1
        if charge.value < 1 then
            return
        end
        entry.dt_full = entry.dt_full + 1
    end
    entry.def_ticks = entry.def_ticks + 1
    if defensive_active() then
        entry.def_on = entry.def_on + 1
    end
end

-- Fake duck korumasi: bicak ya da zeus tutan canli bir dusman KNIFE_NEAR birimden yakinsa fake duck
-- birakilir (GameSense'te fake duck sadece tus: tus gecici olarak bosaltilir); KNIFE_FAR'dan uzaklasinca
-- ya da silah degistirince tusun yine senin.
local update_fd_guard
do
    local KNIFE_NEAR, KNIFE_FAR = 260, 360
    -- Zeus ~180 birimden oldurur ve tutan kosarak gelir: daha erken (V1.0.8, oyun logu: 178 birimde
    -- birakildi, hemen zeus'landin).
    local ZEUS_NEAR, ZEUS_FAR = 420, 520
    local FD_MOVE, FD_STOP, FD_GRACE = 40, 10, 10
    -- Sniper mermisinden sonra: en az FD_HIT_MIN sn, saldiran seni gordukce en fazla FD_HIT_MAX sn.
    local FD_HIT_MIN, FD_HIT_MAX, FD_HIT_SIGHT = 1.25, 3, 32
    local fd = { why = nil, logged = -1000, moving = 0 }

    -- own.fd_hit (player_hurt'te yazilir) hala gecerli mi.
    local function hit_release()
        local h = own.fd_hit
        if h == nil or not on(menu.fd_hit) then
            return false
        end
        local now = realtime()
        if now < h.time or now - h.time > FD_HIT_MAX then
            own.fd_hit = nil
            return false
        end
        if now - h.time < FD_HIT_MIN then
            return true
        end
        local s, tick = exposure.sight[h.attacker], tickcount()
        if alive(h.attacker) and s ~= nil and tick >= s.last and tick - s.last <= FD_HIT_SIGHT then
            return true
        end
        own.fd_hit = nil
        return false
    end

    local function fd_pointless(lp)
        if not on(menu.fd_still) then
            return false
        end
        if not on_ground(lp) then
            return true
        end
        local speed = speed2d(lp)
        if fd.why == "move" then
            return speed > FD_STOP
        end
        fd.moving = speed > FD_MOVE and fd.moving + 1 or 0
        return fd.moving >= FD_GRACE
    end

    local function knife_enemy(lp, radius)
        local mine = origin_of(lp)
        if mine == nil then
            return nil
        end
        local best, best_dist = nil, huge
        for _, enemy in ipairs(enemy_list()) do
            local class = weapon_class(enemy)
            if MELEE[class] then
                local pos = origin_of(enemy)
                if pos ~= nil then
                    local dx, dy, dz = pos.x - mine.x, pos.y - mine.y, pos.z - mine.z
                    local dist = sqrt(dx * dx + dy * dy + dz * dz)
                    local limit = class == "CWeaponTaser" and (radius == KNIFE_NEAR and ZEUS_NEAR or ZEUS_FAR) or radius
                    if dist < limit and dist < best_dist then
                        best, best_dist = enemy, dist
                    end
                end
            end
        end
        return best, best ~= nil and best_dist or nil
    end

    update_fd_guard = function(lp)
        local pointless = fd_pointless(lp)
        if is_overridden("fakeduck") then
            if fd.why == "move" then
                if not pointless then
                    override("fakeduck", nil)
                    fd.why = nil
                end
            elseif fd.why == "hit" then
                if not hit_release() then
                    override("fakeduck", nil)
                    fd.why = nil
                end
            elseif not on(menu.fd_guard) or knife_enemy(lp, KNIFE_FAR) == nil then
                override("fakeduck", nil)
                fd.why = nil
            end
            return
        end
        fd.why = nil
        if not get("fakeduck") then
            return
        end
        if pointless then
            override("fakeduck", NEVER)
            if is_overridden("fakeduck") then
                fd.why = "move"
                local now = realtime()
                if on(menu.hit_log) and (now < fd.logged or now - fd.logged > 10) then
                    fd.logged = now
                    print(("[%s] fake duck birakildi: %s (fake duck DT/HS'yi kapatir; yerinde dururken calisir)"):format(
                        SCRIPT, on_ground(lp) and "hareket ediyorsun" or "havadasin"))
                end
            end
            return
        end
        if hit_release() then
            override("fakeduck", NEVER)
            if is_overridden("fakeduck") then
                fd.why = "hit"
                if on(menu.hit_log) then
                    print(("[%s] fake duck birakildi: %s sniper ile vurdu (fake duck'ta DT / defensive yok; o seni gordukce en fazla %d sn)"):format(
                        SCRIPT, own.fd_hit.name or "?", FD_HIT_MAX))
                end
            end
            return
        end
        if not on(menu.fd_guard) then
            return
        end
        local enemy, dist = knife_enemy(lp, KNIFE_NEAR)
        if enemy ~= nil then
            override("fakeduck", NEVER)
            if is_overridden("fakeduck") then
                fd.why = "knife"
                if on(menu.hit_log) then
                    print(("[%s] fake duck birakildi: %s bicak/zeus ile %d birim yakinda"):format(
                        SCRIPT, player_name(enemy), round(dist)))
                end
            end
        end
    end
end

-- Komutun bakis yonu (GameSense setup_command'da cmd.yaw, AA'dan once).
local function view_yaw(cmd)
    local ok, view = pcall(function() return cmd.yaw end)
    if ok and finite(view) then
        return view
    end
    local _, yaw = try(client.camera_angles)
    return finite(yaw) and yaw or nil
end

local function yaw_to(from, to)
    return math.deg(atan2(to.y - from.y, to.x - from.x))
end

-- AA hedefi. GameSense'in "At targets"i tehdide bakar. Tehdit yoksa en yakin dusmana, tehdit seni
-- gormuyor ama yandan biri goruyorsa ona gore donulur: "Local view" + o dusmanin yonu.
local function face_target(cmd, lp, yaw_base, yaw_offset, freestand)
    local threat = current_threat()
    exposure.facing = threat
    if yaw_base ~= "At Target" or freestand then
        return yaw_base, yaw_offset
    end
    local target
    local peeking = exposure.peeking ~= nil and alive(exposure.peeking) and exposure.peeking or nil
    if peeking ~= nil and peeking ~= threat then
        target = peeking
    elseif peeking ~= nil and threat ~= nil and peeking == threat then
        return yaw_base, yaw_offset
    else
        local duel = duel_target()
        if duel ~= nil and threat ~= nil and duel == threat then
            duel = nil
        end
        target = duel or recent_shooter() or seeing_flanker() or (threat == nil and aa_threat() or nil)
    end
    local mine, theirs = origin_of(lp), target ~= nil and origin_of(target) or nil
    local view = view_yaw(cmd)
    if mine == nil or theirs == nil or view == nil then
        return yaw_base, yaw_offset
    end
    exposure.facing = target
    return "Local View", yaw_offset + yaw_to(mine, theirs) - view
end

-- Avoid backstab (GameSense'in AA'sinda yok; NYKLE Yaw'daki gibi): bicakli dusman 250 birimden yakin ve
-- goz goze ise yuzun ona doner.
-- V1.0.18 (wraith 16 tick, XYESOSENSE 9 tick tahmini): iki oyuncunun hizindan 6 ve 12 tick (0.1 / 0.19 sn)
-- sonraki yerleri de denenir; kosarak gelen bicakli 250 birime girmeden yakalanir. Goz gozelik simdiki ya
-- da tahmini yerden (koseden cikmak uzere olan). Yaklasma basina bir log.
local backstab = { range = 250, steps = { 0, 6, 12 }, who = nil, seen = -1000 }

local function backstab_target(lp)
    if not on(menu.avoid_backstab) then
        return nil
    end
    local mine, eye = origin_of(lp), eye_of(lp)
    if mine == nil or eye == nil then
        return nil
    end
    local interval = tick_interval()
    local my_vel = velocity_of(lp)
    local range2 = backstab.range * backstab.range
    for _, enemy in ipairs(enemy_list()) do
        local class = weapon_class(enemy)
        if class == "CKnife" or class == "CKnifeGG" then
            local pos = origin_of(enemy)
            if pos ~= nil then
                local their_vel = velocity_of(enemy)
                local their_eye = eye_of(enemy) or pos
                for _, step in ipairs(backstab.steps) do
                    local t = step * interval
                    local mx, my, mz = mine.x + my_vel.x * t, mine.y + my_vel.y * t, mine.z + my_vel.z * t
                    local px, py, pz = pos.x + their_vel.x * t, pos.y + their_vel.y * t, pos.z + their_vel.z * t
                    local dx, dy, dz = px - mx, py - my, pz - mz
                    local dist2 = dx * dx + dy * dy + dz * dz
                    if dist2 <= range2 then
                        local from = vector(eye.x + my_vel.x * t, eye.y + my_vel.y * t, eye.z + my_vel.z * t)
                        local to = vector(their_eye.x + their_vel.x * t, their_eye.y + their_vel.y * t,
                            their_eye.z + their_vel.z * t)
                        local fraction, hit = trace_line(lp, from, to)
                        if fraction ~= nil and (fraction >= 0.97 or hit == enemy) then
                            local now = realtime()
                            if on(menu.hit_log) and (backstab.who ~= enemy or now < backstab.seen or now - backstab.seen > 2) then
                                local cx, cy, cz = pos.x - mine.x, pos.y - mine.y, pos.z - mine.z
                                print(("[%s] backstab: %s bicakli, %d birimde%s -> yuz ona%s"):format(SCRIPT,
                                    player_name(enemy), round(sqrt(cx * cx + cy * cy + cz * cz)),
                                    step > 0 and (" (%.2f sn sonra %d)"):format(t, round(sqrt(dist2))) or "",
                                    (on(menu.backstab_def) and dt_on()) and ", defensive" or ""))
                            end
                            backstab.who, backstab.seen = enemy, now
                            return enemy
                        end
                    end
                end
            end
        end
    end
    return nil
end


-- Havada teleport (GameSense: cmd.discharge_pending): havadayken bir dusman kafani gorurken (ya da birazdan
-- gorecekken) DT doluysa biriken tick'ler bir anda oynanir. Ziplama basina 1 kez (V1.0), inise 0.35 sn'den
-- az kaldiysa yok, yatay hiz en az 150. GameSense'te sadece DT ile (HS sarji olculemiyor).
-- V1.0.13: her teleportun sonucu tutulur (1.5 sn icinde mermi yedin mi). Bir haritada son 3 teleportun
-- 2'si vurulmayla bittiyse o harita boyunca havada teleport kapanir: sarj havada air lag'e, inince DT'ye
-- kalir (loglarda teleportlarin yarisi hemen vurulma ve %0 DT ile bitiyordu).
local teleport = { last = -1000, count = 0, min_speed = 150, max_jump = 1, land_guard = 0.35, refilled = false,
    pending = nil, watch = nil, window = 1.5, result_min = 0.12, results = {}, keep = 3, limit = 2, off = false, kind = nil }

-- V1.0.80: inise zamanlanan teleport (northgard: "kirdigin an inmen lazim"). Paylasilan durum exposure'da:
-- apply_exploit / apply_defensive bu blogun ustunde, 'teleport' local'ini goremez. policy = bu tick inis teleportu
-- gecerli mi; lt / h = inise kalan tick / yukseklik (tahmin); gt = yerde gecen tick; seen_at = son gorulme tick'i;
-- margin = batch'in yerde bitmesi icin pay; min_d3 = 3D LC esigi; nojump_until = ziplama bastirma; pred = bu ucusun
-- inis tahmini; res = son inis teleportunun sonucu (ilk paket, yerde mi, tekrar ziplama); err_* = tahmin sapmasi.
exposure.land = { policy = false, lt = nil, h = nil, gt = 64, seen_at = -1000, seen_hold = 24, margin = 3,
    min_d3 = 64, nojump_until = -1000, fired_at = -1000, fire_lt = nil, fire_d2 = nil, fire_d3 = nil,
    landed_at = nil, pred = nil, seen_flight = false, reason = nil, res = nil,
    err_n = 0, err_sum = 0, err_abs = 0, dt = false, air_move = false, jump_blocked = false,
    -- V1.0.84 yerde tutma: HOLD_AIR = teleporttan sonra yere degmesi icin taninan tick, HOLD = yerde en fazla tutma,
    -- HOLD_MIN = en az (bundan once "kimse gormuyor" ile bitmez), CLEAN_SPEED = temiz atisin teleportu engelledigi en
    -- yuksek yatay hiz (yerinde ziplama; hizli ucusta scout zaten isabetli sikamaz).
    HOLD_AIR = 16, HOLD = 32, HOLD_MIN = 8, CLEAN_SPEED = 60,
    hold_from = nil, hold_until = nil, hold_ground = nil, hold_jumps = 0, hold_v0 = 0, hold_rt = 0 }

-- Teleportun sonucunu yazar; son 3'te 2 vurulma olunca bu harita icin kapatir.
teleport.judge = function(hit)
    teleport.watch = nil
    local results = teleport.results
    results[#results + 1] = hit
    while #results > teleport.keep do
        table.remove(results, 1)
    end
    local hits = 0
    for _, value in ipairs(results) do
        hits = hits + (value and 1 or 0)
    end
    if on(menu.hit_log) then
        print(("[%s] teleport sonucu: %s (son %d: %d vurulma)"):format(SCRIPT,
            hit and "1.5 sn icinde vuruldun" or "vurulmadin", #results, hits))
    end
    if hits >= teleport.limit and not teleport.off then
        teleport.off = true
        print(("[%s] teleport: son %d isinlanmanin %d'sinde hemen vuruldun, bu harita boyunca havada teleport kapali (sarj air lag / DT icin kalir)"):format(
            SCRIPT, #results, hits))
    end
end

-- player_hurt (dusman mermisi): teleporttan sonraki 1.5 sn icindeyse vurulma sayilir. V1.0.34: ilk 0.12 sn'de gelen
-- mermi isinlanmadan once atilmisti, sayilmaz (Neverlose V1.1.8 ile ayni; v31 17:24:21 "tp 0.13s").
-- V1.0.44: sadece KAFA vurusu teleport'un basarisizligi sayilir (teleport kafayi korumak icin). Tum GameSense
-- loglarinda havada teleporttan sonra %33 kafa, teleportsuz %58; "kapat" kurali 6 kez, cogu govde vurusuyla tetiklendi.
teleport.hurt = function(now)
    if teleport.watch ~= nil and now >= teleport.watch + teleport.result_min and now - teleport.watch <= teleport.window then
        teleport.judge(true)
    end
end

teleport.reset = function()
    teleport.watch, teleport.results, teleport.off = nil, {}, false
    -- V1.0.80: yeni haritada tickcount bastan baslar; eski tick'ler silinir.
    local L = exposure.land
    L.seen_at, L.nojump_until, L.fired_at, L.gt = -1000, -1000, -1000, 64
    L.pred, L.seen_flight, L.reason, L.res, L.landed_at = nil, false, nil, nil, nil
    L.hold_from, L.hold_until, L.hold_ground = nil, nil, nil
end

teleport.land_time = function(lp)
    local origin = origin_of(lp)
    if origin == nil then
        return huge
    end
    local vz = velocity_of(lp).z
    local fraction = trace_line(lp, origin, vector(origin.x, origin.y, origin.z - 400))
    if fraction == nil or fraction >= 1 then
        return huge
    end
    return (vz + sqrt(max(0, vz * vz + 2 * K.GRAVITY * 400 * fraction))) / K.GRAVITY
end

-- V1.0.80: inise kac tick kaldi (ve dusulecek yukseklik). Zemin 5 dikey izle (orta + 15 birim koseler) bulunur;
-- inise 32 tick'ten az kaldiysa inis noktasinin altina da bakilir (orada zemin yoksa = ucurum, tahmin yok). nil = bilinmiyor.
-- V1.0.80 (inceleme): her hava tick'inde calisir; kose ofsetleri sabit, yercekimi okuyucu tek fonksiyon (tick basina
-- tablo / closure ayrilmaz).
teleport.CORNERS = { 0, 0, 15, 15, 15, -15, -15, 15, -15, -15 }
teleport.read_gravity = function()
    return cvar.sv_gravity:get_float()
end

-- (x, y) altindaki en yuksek zemin (5 dikey iz, top -> bottom); hic carpmazsa nil.
teleport.floor_at = function(lp, x, y, top, bottom)
    local best, c = nil, teleport.CORNERS
    for i = 1, #c, 2 do
        local f = trace_line(lp, vector(x + c[i], y + c[i + 1], top), vector(x + c[i], y + c[i + 1], bottom))
        if f ~= nil and f > 0 and f < 1 then
            local hz = top - (top - bottom) * f
            if best == nil or hz > best then
                best = hz
            end
        end
    end
    return best
end

-- Zemin fz'ye dusus: tick sayisi ve yukseklik.
teleport.fall_ticks = function(oz, vz, fz, g, ti)
    local h = max(0, oz - fz - 2)
    local t = (vz + sqrt(max(0, vz * vz + 2 * g * h))) / g
    return max(0, math.ceil(t / ti - 1e-3)), h
end

teleport.land_ticks = function(lp)
    local okg, gv = pcall(teleport.read_gravity)
    local g = (okg and finite(gv) and gv > 0) and gv or K.GRAVITY
    local ti = tick_interval()
    local o = origin_of(lp)
    if o == nil then
        return nil
    end
    local v = velocity_of(lp)
    local top = o.z + 2 + (v.z > 0 and v.z * v.z / (2 * g) or 0)
    local bottom = o.z - 512
    local fz = teleport.floor_at(lp, o.x, o.y, top, bottom)
    if fz == nil then
        return nil
    end
    local k, h = teleport.fall_ticks(o.z, v.z, fz, g, ti)
    if k <= 32 then
        local fz2 = teleport.floor_at(lp, o.x + v.x * k * ti, o.y + v.y * k * ti, top, bottom)
        if fz2 == nil then
            return nil
        end
        k, h = teleport.fall_ticks(o.z, v.z, fz2, g, ti)
    end
    return k, h
end

-- V1.0.80: ucusun sonu: inis teleportunun sonucu ya da atilmadiysa sebebi, sonra ucus durumu silinir (yerde 3. tick'te
-- ya da bhop'ta yeniden havalaninca).
teleport.land_flush = function(L)
    if on(menu.hit_log) then
        local res = L.res
        if res ~= nil then
            local sent = res.sent
            print(("[%s] teleport sonucu: tahmin %d, sapma %s tick, ilk paket 2D %s / 3D %s u, paket yerde %s, inis tick %s, tekrar ziplama %s"):format(
                SCRIPT, L.fire_lt or -1, res.err ~= nil and ("%+d"):format(res.err) or "?",
                sent ~= nil and ("%d"):format(round(sent.d2 or 0)) or "?",
                sent ~= nil and ("%d"):format(round(sent.d3 or 0)) or "?",
                sent == nil and "?" or (sent.ground and "evet" or "hayir"),
                res.ground_tick ~= nil and ("+%d"):format(res.ground_tick - L.fired_at) or "yok",
                res.rejump and "evet" or "hayir"))
        elseif L.seen_flight and L.reason ~= nil then
            print(("[%s] teleport: inise yok (%s)"):format(SCRIPT, L.reason))
        end
    end
    L.pred, L.seen_flight, L.reason, L.res = nil, false, nil, nil
end

-- V1.0.80: her tick (tick_prepare, detect_movement'tan hemen sonra, ozel durumlardan once): politika, gorulme, inis tahmini.
teleport.plan = function(lp, cmd, move_state)
    local L = exposure.land
    local now = tickcount()
    local ladder = prop(lp, "m_MoveType") == K.MOVETYPE_LADDER
    -- V1.0.85: teleport bu harita icin kapatildiysa (son isinlanmalarin cogunda hemen vuruldun) sarj da saklanmaz:
    -- yoksa ucusta ne teleport ne defensive kaliyordu (V1.0.84 logu: boyle bir ucusta AWP ile oldun).
    L.policy = on(menu.air_lc) and on(menu.air_teleport) and not afk.on and not fd_on() and not ladder
        and not teleport.off
    L.air_move = move_state == "Air" or move_state == "Air crouch"
    if seen_by_enemy() then
        L.seen_at = now
    end
    L.lt, L.h = nil, nil
    local grounded = on_ground(lp)
    if L.res ~= nil and L.res.ground_tick == nil and now > L.fired_at and grounded then
        L.res.ground_tick = now
    end
    if grounded then
        L.gt = min(L.gt + 1, 64)
        if L.gt == 1 then
            L.landed_at = now
            L.lt = 0
            local e = L.pred ~= nil and now - L.pred.target or nil
            -- V1.0.80 (inceleme): 64 tick'ten fazla sapma = ucus kesildi (olum / dogus / isinlanma), istatistige girmez.
            if e ~= nil and not L.pred.done and abs(e) <= 64 then
                L.pred.done = true
                L.err_n, L.err_sum, L.err_abs = L.err_n + 1, L.err_sum + e, L.err_abs + abs(e)
                if L.err_n % 10 == 0 and on(menu.hit_log) then
                    print(("[%s] inis tahmini: %d ziplama, ort %+.1f, mutlak %.1f tick"):format(SCRIPT, L.err_n,
                        L.err_sum / L.err_n, L.err_abs / L.err_n))
                end
            end
            if L.res ~= nil and now - L.fired_at >= 0 and now - L.fired_at <= 40 then
                L.res.err = now - (L.fired_at + (L.fire_lt or 0))
            end
        elseif L.gt == 3 then
            teleport.land_flush(L)
        end
    elseif not ladder then
        -- Bhop: yere degip (1-2 tick) yeniden havalandin; onceki ucus burada biter.
        if L.gt >= 1 and L.gt < 3 then
            -- V1.0.80 (inceleme): "tekrar ziplama" = inis teleportundan sonra yere degip 1-2 tick icinde gercekten
            -- yeniden havalanmak (havada basili tutulan bosluk degil).
            if L.res ~= nil then
                L.res.rejump = true
            end
            teleport.land_flush(L)
        end
        L.gt = 0
        -- V1.0.80 (inceleme): tahmini kullanan yoksa (inis teleportu gecersiz, log kapali) izler atilmaz.
        if L.policy or on(menu.hit_log) then
            L.lt, L.h = teleport.land_ticks(lp)
        end
        if L.pred == nil and L.lt ~= nil and L.lt <= 16 then
            L.pred = { target = now + L.lt }
        end
        if seen_by_enemy() then
            L.seen_flight = true
        end
    end
end

-- V1.0.80 (inceleme): atilmama sebebi. Yerde 1. tick yedeginde (h yok, 3D = 2D) havada yazilan sebep korunur;
-- yoksa "tahmin yok" / "gorulmedi" gibi ucus sebepleri hep "yavas 3D" gorunurdu.
teleport.land_why = function(L, why)
    if L.gt ~= 1 or L.reason == nil then
        L.reason = why
    end
end

-- V1.0.80: DT'li ucusta tek discharge, batch yerde bitecek sekilde (inise S - margin tick ya da daha az kala; yerde
-- 1. tick yedek). Sira: hak / pencere / gorulme / temiz atis / durdurma / sarj / 3D mesafe.
teleport.land_fire = function(cmd, lp)
    local L = exposure.land
    if teleport.count >= teleport.max_jump or teleport.off then
        return
    end
    local S = max(charge.full or 1, min(charge.expected, charge.shift))
    local lt = L.lt
    local eligible = (L.gt == 0 and lt ~= nil and lt >= 1 and lt <= S - L.margin) or L.gt == 1
    if not eligible then
        if lt == nil and L.gt == 0 then
            teleport.land_why(L, "tahmin yok")
        end
        return
    end
    local now = tickcount()
    local since_seen = now - L.seen_at
    if not (seen_by_enemy() or (since_seen >= 0 and since_seen <= L.seen_hold)) then
        teleport.land_why(L, "gorulmedi")
        return
    end
    -- V1.0.84: temiz atis sadece yerinde ziplarken (jump scout) engeller. Ilk logda gorulen 20 ucusun 11'inde teleport
    -- "temiz atis" yuzunden atilmadi; hizli ucusta scout isabetli sikamadigi icin o pencere bosa gidiyordu.
    if current.clean and speed2d(lp) < L.CLEAN_SPEED then
        teleport.land_why(L, "temiz atis")
        return
    end
    if resolver.paused("TP") then
        teleport.land_why(L, "durduruldu")
        return
    end
    if not dt_on() or charge.value < 1 then
        teleport.land_why(L, ("sarj %d/%d"):format(charge.shift, charge.expected))
        return
    end
    local d2 = speed2d(lp) * (S + 1) * tick_interval()
    local hz = L.h or 0
    local d3 = sqrt(d2 * d2 + hz * hz)
    if d3 < L.min_d3 then
        teleport.land_why(L, ("yavas 3D %d u"):format(round(d3)))
        return
    end
    pcall(function() cmd.discharge_pending = true end)
    pcall(function() cmd.in_jump = 0 end)
    L.nojump_until = now + 2
    L.fired_at, L.fire_lt, L.fire_d2, L.fire_d3, L.reason = now, (L.gt == 1 and 0 or lt), d2, d3, nil
    L.res = { sent = nil, ground_tick = nil, rejump = false }
    local rt = realtime()
    if on(menu.land_hold) then
        L.hold_from, L.hold_until, L.hold_ground, L.hold_jumps, L.hold_rt = now, now + L.HOLD_AIR + L.HOLD, nil, 0, rt
    end
    teleport.count, teleport.last, teleport.watch, teleport.kind = teleport.count + 1, rt, rt, "inis"
    teleport.pending = { tick = now }
    if on(menu.hit_log) then
        print(("[%s] teleport: inise %d tick kala (S %d, hiz %d, 2D %d / 3D %d u, h %d)%s%s"):format(SCRIPT,
            L.fire_lt, S, round(speed2d(lp)), round(d2), round(d3), round(hz),
            d3 > 64 and " LC kirilir(3D)" or "", d2 > 64 and " 2D kirik" or ""))
    end
end

-- V1.0.84: inis teleportundan sonra yerde tutma (bkz. menu.land_hold). own.aa.move'un basinda her tick cagrilir;
-- true donerse o tick'in hareketi burada yazilmistir.
teleport.hold_end = function(why)
    local L = exposure.land
    if L.hold_until == nil then
        return
    end
    if on(menu.hit_log) then
        local lp = local_player()
        print(("[%s] teleport: yerde tutma bitti (%s): yerde %s tick, ziplama %d kez engellendi, hiz %d -> %d"):format(
            SCRIPT, why, L.hold_ground ~= nil and tostring(tickcount() - L.hold_ground) or "0", L.hold_jumps,
            round(L.hold_v0 or 0), lp ~= nil and round(speed2d(lp)) or 0))
    end
    L.hold_from, L.hold_until, L.hold_ground = nil, nil, nil
end

teleport.hold = function(cmd, lp)
    local L = exposure.land
    if L.hold_until == nil then
        return false
    end
    local now = tickcount()
    if now < L.hold_from or now > L.hold_until then
        teleport.hold_end(L.hold_ground ~= nil and "sure" or "yere inmedi")
        return false
    end
    if not on(menu.land_hold) or fd_on() or prop(lp, "m_MoveType") == K.MOVETYPE_LADDER then
        teleport.hold_end("kapali")
        return false
    end
    -- Ziplama butun tutma boyunca engellenir (havadaki son tick'lerde basili bosluk da inince hemen ziplatir).
    if pressed(cmd.in_jump) then
        pcall(function() cmd.in_jump = 0 end)
        L.hold_jumps = L.hold_jumps + 1
    end
    if not on_ground(lp) then
        return true
    end
    if L.hold_ground == nil then
        L.hold_ground, L.hold_v0 = now, speed2d(lp)
        L.hold_until = min(L.hold_until, now + L.HOLD)
    end
    -- Erken bitis: ates ettin (atis cikti, hareket sana doner) ya da en az sure doldu ve kimse gormuyor.
    if own.last_shot > L.hold_rt then
        teleport.hold_end("ates ettin")
        return false
    end
    if now - L.hold_ground >= L.HOLD_MIN and not seen_by_enemy() then
        teleport.hold_end("kimse gormuyor")
        return false
    end
    -- Oto stop: hizin tersine tam girdi (surtunmeden hizli durur), durunca girdi sifir.
    local v = velocity_of(lp)
    local speed = sqrt(v.x * v.x + v.y * v.y)
    local yaw = view_yaw(cmd)
    if speed > 15 and yaw ~= nil then
        local r = math.rad(yaw)
        local vf = v.x * math.cos(r) + v.y * math.sin(r)
        local vs = v.x * math.sin(r) - v.y * math.cos(r)
        pcall(function() cmd.forwardmove, cmd.sidemove = -vf / speed * 450, -vs / speed * 450 end)
    else
        pcall(function() cmd.forwardmove, cmd.sidemove = 0, 0 end)
    end
    return true
end

teleport.update = function(cmd, lp, move_state)
    local now = realtime()
    -- V1.0.80: inis teleportundan sonraki 2 komutta ziplama bastirilir (batch yerde bitsin, hemen yeniden havalanma).
    local nj = exposure.land.nojump_until - tickcount()
    if nj >= 0 and nj <= 2 and pressed(cmd.in_jump) then
        pcall(function() cmd.in_jump = 0 end)
    end
    if teleport.watch ~= nil and (now < teleport.watch or now - teleport.watch > teleport.window) then
        teleport.judge(false)
    end
    -- Bir onceki tick'te tetiklendiyse sarj harcandi mi (GameSense'te dogrulama icin).
    local pending = teleport.pending
    if pending ~= nil and tickcount() > pending.tick + 1 then
        teleport.pending = nil
        if charge.value >= 0.99 and on(menu.hit_log) and not teleport.warned then
            teleport.warned = true
            print(("[%s] teleport: sarj harcanmadi (bu GameSense surumunde discharge calismiyor olabilir)"):format(SCRIPT))
        end
    end
    if move_state ~= "Air" and move_state ~= "Air crouch" then
        if teleport.count > 0 and on(menu.hit_log) then
            print(("[%s] teleport: bu ziplamada %d kez%s"):format(SCRIPT, teleport.count,
                teleport.refilled and "" or " (sarj havada tekrar dolmadi)"))
        end
        teleport.count, teleport.refilled = 0, false
        return
    end
    if teleport.count > 0 and charge.value >= 1 then
        teleport.refilled = true
    end
    -- V1.0.80: DT durumunda (havada LC + havada teleport acik) inise zamanlanan teleport; asagidaki eski yol (havada
    -- ilk gorulmede, land_guard) sadece biri kapaliyken.
    if exposure.land.policy and (current.air_dt or exposure.land.dt == true) then
        return teleport.land_fire(cmd, lp)
    end
    if teleport.count >= teleport.max_jump or teleport.off or not on(menu.air_teleport) or resolver.paused("TP")
        or current.clean then
        return
    end
    if not (exposure.now or exposure.soon or exposure.any) or fd_on() then
        return
    end
    if not dt_on() or charge.value < 1 then
        return
    end
    if speed2d(lp) < teleport.min_speed or teleport.land_time(lp) < teleport.land_guard then
        return
    end
    pcall(function() cmd.discharge_pending = true end)
    teleport.count, teleport.last, teleport.watch, teleport.kind = teleport.count + 1, now, now, "hava"
    teleport.pending = { tick = tickcount() }
    if on(menu.hit_log) then
        print(("[%s] teleport: havada goruldun, DT ile isinlanildi (%d. kez)"):format(SCRIPT, teleport.count))
    end
end

-------------------------------------------------------------------------------
-- AI peek
-------------------------------------------------------------------------------

-- Quick peek assist tusunu basili tutup hareket tuslarina basmiyorsan script yanlari tarar: tehdide dik,
-- sola ve saga 18 / 32 / 46 / 60 birim. Bir noktaya yurunebiliyorsa (yolda duvar yok, altinda zemin var)
-- ve o noktadan dusmanin kafasina ya da gogsune ates etsen aimbot'un minimum hasari geciyorsa (scout'ta
-- canini, yani oldurecek atis), en yakin boyle noktaya script yurur ve ates edilince (ya da edilmezse
-- bekleyip) baslangic noktana geri yurur. Yururken GameSense'in Quick peek assist'i gecici olarak kapatilir
-- (kutusu; tusun okunmaya devam eder). Neverlose V1.0'daki butun kurallar (teyit, takip, baska dusmanin
-- gormesi, sahte kayit, iki bos peek, yukaridaki dusmana geri-capraz) aynen.
-- V1.0.108, kendiliginden (menu.peek_self; deney peek_self). Istek: "quick peek tusunu arada sirada kendin de devreye
-- sokabilirsin". Lua tusa basamaz; tusun yaptigi isi kendisi baslatir. Tus basili degilken de, hepsi dogruysa:
--   1. Elinde scout / AWP var, yerdesin, hareket tuslarina basmiyorsun ve self.still sn'dir duruyorsun (hiz < 15).
--   2. Kimse kafani gormuyor (exposure) ve taramadan sonra bir kez daha, butun rakipler icin, durdugun noktada kafana
--      mermi ulasmadigi dogrulanir: peek saklandigin yerden baslar, atistan sonra oraya donulur.
--   3. Tusla baslayan peek'in butun kurallari: silah hazir, DT sarjli, son atistan 0.8 sn gecmis, yanda (60 birime
--      kadar) OLDURUCU atis var, o noktada baska bir rakip kafani gormuyor, iki tarama ust uste ayni sonucu verdi.
-- Bir hareket tusuna basarsan peek o an iptal olur (kontrol sende). 2 bos peek'ten sonra o rakibe yer degistirene
-- kadar yeniden cikilmaz. Tarama tusla peek'in yarisi siklikta (self.every tick).
-- Deney olayi: baslama kosullari saglandi (K.xp.event("peek"); bekleyen olaya katilir). A kolunda yurunmez, "olcum"
-- satiri yazilir ve olayin penceresi bitene kadar taranmaz. B kolunda 2 bos peek kilidi varken de olay yazilir
-- (yurunmez): olay tanimi iki kolda ayni kalsin diye kilit taramadan sonra uygulanir.
local ai_peek = { mode = nil, home = nil, target = nil, side = nil, until_time = -1000, scan_tick = -1000,
    rest = -1000, fails = 0, blocked = nil, reached = 0, step = 0, enemy = nil, name = nil, shots = {},
    held_since = nil, reported = false, why = nil, quiet = 1.0, candidate = nil, lost = 0, started = -1000,
    steps = { 18, 32, 46, 60 }, every = 4, confirm_every = 2, walk_every = 2, lost_max = 3, reach = 74, high = 32,
    lead = 0.15, def_wait = 0.2, extended = false,
    hold = 0.5, hold_r8 = 0.75, after_shot = 0.8, back_time = 0.6,
    self = { still = 0.3, speed = 15, every = 8, log_every = 3 }, how = nil, still_since = nil, dry_until = -1000,
    self_logged = -1000 }
local update_ai_peek
do
    ai_peek.available = trace_available and type(client.trace_line) == "function"

    -- Oraya yurunebilir misin: diz ve goz hizasinda, govdenin iki yaninda cizgiler (GameSense'te hull izi
    -- yok) ve noktanin altinda zemin (ucurumdan dusmezsin). Iz atilamazsa hayir.
    local function walkable(lp, from, to)
        local dx, dy = to.x - from.x, to.y - from.y
        local length = sqrt(dx * dx + dy * dy)
        if length < 1 then
            return true
        end
        local px, py = -dy / length * 14, dx / length * 14
        for _, height in ipairs({ 24, 60 }) do
            for _, off in ipairs({ 0, 1, -1 }) do
                local a = vector(from.x + px * off, from.y + py * off, from.z + height)
                local b = vector(to.x + px * off, to.y + py * off, to.z + height)
                local fraction = trace_line(lp, a, b)
                if fraction == nil or fraction < 1 then
                    return false
                end
            end
        end
        local ground = trace_line(lp, vector(to.x, to.y, to.z + 18), vector(to.x, to.y, to.z - 40))
        return ground ~= nil and ground < 1
    end
    -- V1.0.107: sipere donus de cevredeki noktalar icin ayni izi kullanir (bkz. K.retreat.plan).
    ai_peek.walkable = walkable

    -- Dusmanin kafasi, gogsu ve midesi (hitbox okunamazsa goz, govde ortasi ve bel) ve kafanin iki kenari.
    local function aim_points(enemy, from)
        local health = prop(enemy, "m_iHealth")
        local points = { health = finite(health) and health > 0 and health or 100 }
        local head = hitbox_of(enemy, 0) or eye_of(enemy)
        if head ~= nil then
            points[#points + 1] = { pos = head, head = true }
        end
        local edges = head ~= nil and from ~= nil and side_points(head, from, exposure.edge) or {}
        for _, body in ipairs({ { 5, 50 }, { 3, 40 } }) do
            local point = hitbox_of(enemy, body[1])
            if point == nil then
                local base = origin_of(enemy)
                point = base ~= nil and vector(base.x, base.y, base.z + body[2]) or nil
            end
            if point ~= nil then
                points[#points + 1] = { pos = point, head = false }
            end
        end
        for _, edge in ipairs(edges) do
            points[#points + 1] = { pos = edge, head = true }
        end
        return points
    end

    -- Bu goz noktasindan sayilan en iyi hasar. Govde noktasi sadece olduruyorsa sayilir (DT'li silahta iki
    -- mermiyle).
    local function best_damage(lp, eye, points, need, enemy)
        local shots = (dt_on() and not SNIPERS[current.weapon]) and 2 or 1
        local best = 0
        for _, point in ipairs(points) do
            local damage = bullet_damage(lp, eye, point.pos, enemy)
            if damage ~= nil then
                if not point.head and damage * shots < points.health then
                    damage = 0
                end
                if damage > best then
                    best = damage
                    if need ~= nil and best >= need then
                        return best
                    end
                end
            end
        end
        return best
    end

    -- Aimbot'un ates edecegi en dusuk hasar: Min. damage (100 ustu = can + fazlasi), en fazla dusmanin cani.
    local function required_damage(enemy)
        local health = prop(enemy, "m_iHealth")
        if not finite(health) or health <= 0 then
            health = 100
        end
        if on(menu.head_only) and SNIPERS[current.weapon] and current.weapon ~= "Revolver" then
            return health + 1
        end
        local md = active_min_damage()
        if md > 100 then
            return health + md - 100
        end
        return max(1, min(md, health))
    end

    local function eye_height(lp, mine)
        local eye = eye_of(lp)
        if eye ~= nil and eye.z > mine.z then
            return eye.z - mine.z
        end
        return 64
    end

    -- O noktada kafani peek atilan dusman disinda goren canli dusman; yoksa nil.
    local function seen_by_other(spot, height, enemy)
        local head = vector(spot.x, spot.y, spot.z + height)
        for _, other in ipairs(enemy_list()) do
            if other ~= enemy then
                local eye = eye_of(other)
                if eye ~= nil and head_visible_to(other, eye, head, 0, 0, 0) then
                    return other
                end
            end
        end
        return nil
    end

    -- "here": buradan zaten vurulabiliyor; nil: yan noktalarin hicbiri olmuyor (ikinci deger: oldurecek nokta
    -- vardi ama baska bir dusman da kafani gorurdu); yoksa en yakin nokta.
    local function scan(lp, mine, enemy)
        local theirs = origin_of(enemy)
        if theirs == nil then
            return nil
        end
        local dx, dy = theirs.x - mine.x, theirs.y - mine.y
        local length = sqrt(dx * dx + dy * dy)
        if length < 1 then
            return nil
        end
        dx, dy = dx / length, dy / length
        local height, need, points = eye_height(lp, mine), required_damage(enemy), aim_points(enemy, mine)
        if #points == 0 then
            return nil
        end
        if best_damage(lp, vector(mine.x, mine.y, mine.z + height), points, need, enemy) >= need then
            return "here"
        end
        local found, watcher
        local dirs = { { -dy, dx, "sol" }, { dy, -dx, "sag" } }
        if theirs.z - mine.z >= ai_peek.high then
            local r = 0.7071
            dirs[3] = { (-dy - dx) * r, (dx - dy) * r, "sol", true }
            dirs[4] = { (dy - dx) * r, (-dx - dy) * r, "sag", true }
        end
        for _, side in ipairs(dirs) do
            for _, step in ipairs(ai_peek.steps) do
                if found ~= nil and step >= found.step then
                    break
                end
                local spot = vector(mine.x + side[1] * step, mine.y + side[2] * step, mine.z)
                if not walkable(lp, mine, spot) then
                    break
                end
                local damage = best_damage(lp, vector(spot.x, spot.y, spot.z + height), points, need, enemy)
                if damage >= need then
                    local other = seen_by_other(spot, height, enemy)
                    if other == nil then
                        found = { spot = spot, step = step, side = side[3], damage = damage, back = side[4] }
                        break
                    end
                    watcher = watcher or other
                end
            end
        end
        if found == nil then
            return nil, watcher
        end
        return found
    end

    local function spot_damage(lp, mine, spot, enemy)
        local points, need = aim_points(enemy, spot), required_damage(enemy)
        if #points == 0 then
            return 0, need
        end
        return best_damage(lp, vector(spot.x, spot.y, spot.z + eye_height(lp, mine)), points, need, enemy), need
    end

    -- Hedefe dogru tam hizla (son 12 birimde yavaslayarak) yurur; uzakligi dondurur.
    local function move_to(cmd, mine, dest)
        local dx, dy = dest.x - mine.x, dest.y - mine.y
        local distance = sqrt(dx * dx + dy * dy)
        local view = view_yaw(cmd)
        if view == nil or distance < 1 then
            return distance
        end
        local angle = math.rad(math.deg(atan2(dy, dx)) - view)
        local speed = distance > 12 and 450 or distance * 30
        local forward, side = math.cos(angle) * speed, -math.sin(angle) * speed
        pcall(function()
            cmd.forwardmove, cmd.sidemove = forward, side
            cmd.in_forward, cmd.in_back = forward > 1 and 1 or 0, forward < -1 and 1 or 0
            cmd.in_moveright, cmd.in_moveleft = side > 1 and 1 or 0, side < -1 and 1 or 0
        end)
        return distance
    end

    local function stand(cmd)
        pcall(function()
            cmd.forwardmove, cmd.sidemove = 0, 0
            cmd.in_forward, cmd.in_back, cmd.in_moveright, cmd.in_moveleft = 0, 0, 0, 0
        end)
    end

    local function user_moving(cmd)
        local ok, moving = pcall(function()
            return (tonumber(cmd.forwardmove) or 0) ~= 0 or (tonumber(cmd.sidemove) or 0) ~= 0
                or pressed(cmd.in_forward) or pressed(cmd.in_back) or pressed(cmd.in_moveleft) or pressed(cmd.in_moveright)
        end)
        return not ok or moving
    end

    -- Donus: "key" (Peek Assist tusu basili ya da AFK), "auto" (kendiliginden: tus yok, "AI peek" acik, scout / AWP,
    -- secenek acik ya da deney olcuyor) ya da nil (AI peek calismaz).
    local function allowed(lp, cmd, class)
        -- V1.0.110 (denetim): donma suresinde (freeze time) yurunemez; peek "sure doldu" ile bos sayiliyor, iki kezde o
        -- rakibe kilit koyuyordu, kendiliginden modda deney olayi da yaziliyordu. ai_peek.frozen update_ai_peek'te.
        if not ai_peek.available or ai_peek.frozen then
            return nil
        end
        local how = nil
        if peek_key_held() then
            how = (on(menu.ai_peek) or afk.on) and "key" or nil
        elseif on(menu.ai_peek) and (class == "CWeaponSSG08" or class == "CWeaponAWP")
            and (on(menu.peek_self) or (K.xp.measuring ~= nil and K.xp.measuring("peek"))) then
            -- "AI peek" kapaliysa kendiliginden de calismaz (lua seni hic yurutmez).
            how = "auto"
        end
        if how == nil or not on_ground(lp) or pressed(cmd.in_jump) or pressed(cmd.in_use)
            or prop(lp, "m_MoveType") == K.MOVETYPE_LADDER or fd_on() then
            return nil
        end
        if class == nil or MELEE[class] or class == "CC4" or is_grenade(class) then
            return nil
        end
        return how
    end

    local function usable(enemy)
        if enemy == nil or dormant(enemy) or not alive(enemy) then
            return nil
        end
        return enemy
    end

    local function enemy_target()
        return usable(aa_threat())
    end

    local function peek_enemy()
        return usable(ai_peek.enemy)
    end

    ai_peek.reset = function()
        ai_peek.mode, ai_peek.home, ai_peek.target, ai_peek.fails, ai_peek.blocked = nil, nil, nil, 0, nil
        ai_peek.held_since, ai_peek.reported, ai_peek.why, ai_peek.shot = nil, false, nil, false
        ai_peek.candidate, ai_peek.lost = nil, 0
        -- Kendiliginden mod: durma sayaci ve tarama molasi da sifirlanir (yer degistirdin: 2 bos peek kilidiyle birlikte
        -- molasi da kalkar; A kolunda bekleyen olay xp.event'te durur, yeni tarama ona katilir).
        ai_peek.how, ai_peek.still_since, ai_peek.dry_until = nil, nil, -1000
        override("peek_assist", nil)
    end

    local function report_idle(now)
        if ai_peek.reported or ai_peek.held_since == nil or now - ai_peek.held_since < ai_peek.quiet
            or ai_peek.why == nil then
            return
        end
        ai_peek.reported = true
        if on(menu.shot_log) then
            print(("[%s] ai peek: peek yok, %s"):format(SCRIPT, ai_peek.why))
        end
    end

    -- Bos peek sayaci geri donus bitince artar (V1.0.15): donerken atis olursa peek bos sayilmaz.
    local function give_up(cmd, mine, now, reason)
        ai_peek.mode, ai_peek.until_time = "back", now + ai_peek.back_time
        move_to(cmd, mine, ai_peek.home or mine)
        if on(menu.shot_log) then
            print(("[%s] ai peek: atis olmadi, %s (%d/%d birim gidildi) -> geri"):format(SCRIPT, reason,
                floor(ai_peek.reached + 0.5), ai_peek.step))
        end
    end

    local function cancelled(cmd)
        if ai_peek.mode ~= "go" and ai_peek.mode ~= "hold" then
            return
        end
        if on(menu.shot_log) then
            local why = user_moving(cmd) and "hareket tusu"
                or (ai_peek.how == "key" and not peek_key_held() and "Peek Assist birakildi") or "kosul degisti"
            print(("[%s] ai peek: iptal, %s"):format(SCRIPT, why))
        end
    end

    -- aim_fire istemcide hemen gelir; weapon_fire (own.last_shot) sunucudan gec gelir (V1.0.15: arada peek
    -- "atis olmadi" deyip bos sayiliyordu, isabetli peek'ten sonra "2 bos peek" kilidi). Donerken atis da sayilir.
    ai_peek.fired = function(id, target)
        if ai_peek.mode == nil or id == nil then
            return
        end
        ai_peek.shot = true
        aim_stats.ai_shots = aim_stats.ai_shots + 1
        ai_peek.shots[id] = { name = player_name(target), reached = floor(ai_peek.reached + 0.5) }
    end

    -- reason nil = isabet.
    ai_peek.result = function(id, reason, hitgroup, damage, target_name)
        local shot = id ~= nil and ai_peek.shots[id] or nil
        if shot == nil then
            return
        end
        ai_peek.shots[id] = nil
        local what
        if reason == nil then
            aim_stats.ai_hits = aim_stats.ai_hits + 1
            what = ("isabet %s -%d"):format(HITGROUPS[hitgroup] or "?", tonumber(damage) or 0)
        else
            what = ("iska (%s)"):format(tostring(reason))
        end
        if on(menu.shot_log) then
            print(("[%s] ai peek sonucu: %s -> %s (%d birim)"):format(SCRIPT, what, target_name or shot.name,
                shot.reached))
        end
    end

    ai_peek.hurt = function(hitgroup, damage, attacker_name)
        if ai_peek.mode == nil then
            return
        end
        aim_stats.ai_hurt = aim_stats.ai_hurt + 1
        if on(menu.shot_log) then
            print(("[%s] ai peek: peek sirasinda vuruldun (%s -%d, %s)"):format(SCRIPT, HITGROUPS[hitgroup] or "?",
                tonumber(damage) or 0, attacker_name))
        end
    end

    local step

    -- AFK sag / sol adim: AI peek bosken capanin (acildigi yer) iki yanina afk.step birim, afk.every sn'de bir yon
    -- degisir. Yon dusmana (yoksa bakisa) dik. Duvar / ucurum varsa o yan atlanir. Sen tusa basinca durur, biraktigin
    -- yer yeni capa olur.
    local function afk_strafe(lp, cmd, user_input)
        local mine = origin_of(lp)
        local now = realtime()
        if mine == nil or user_input or not on_ground(lp) or pressed(cmd.in_jump) or pressed(cmd.in_use)
            or prop(lp, "m_MoveType") == K.MOVETYPE_LADDER then
            afk.anchor = nil
            return
        end
        if afk.anchor == nil then
            afk.anchor, afk.flip_at = mine, now + afk.every
        else
            local ax, ay = mine.x - afk.anchor.x, mine.y - afk.anchor.y
            if ax * ax + ay * ay > 160 * 160 or abs(mine.z - afk.anchor.z) > 18 then
                -- dogdun / isinlandin / basamaktan dustun: yeni capa
                afk.anchor, afk.flip_at = mine, now + afk.every
            end
        end
        -- 2 bos peek kilidi AFK'da tus yeniden basilmadigi icin 10 sn sonra kalkar.
        if ai_peek.blocked ~= nil then
            afk.blocked_at = afk.blocked_at or now
            if now - afk.blocked_at > 10 then
                ai_peek.blocked, ai_peek.fails, afk.blocked_at = nil, 0, nil
            end
        else
            afk.blocked_at = nil
        end
        if ai_peek.mode ~= nil then
            afk.flip_at = max(afk.flip_at, now + 0.5)
            return
        end
        if now >= afk.flip_at or now < afk.flip_at - afk.every - 1 then
            afk.side, afk.flip_at = -afk.side, now + afk.every
        end
        local threat = aa_threat()
        local theirs = threat ~= nil and not dormant(threat) and origin_of(threat) or nil
        local yaw = theirs ~= nil and yaw_to(afk.anchor, theirs) or view_yaw(cmd)
        if yaw == nil then
            return
        end
        local r = math.rad(yaw)
        local px, py = -math.sin(r), math.cos(r)
        local dest = vector(afk.anchor.x + px * afk.step * afk.side, afk.anchor.y + py * afk.step * afk.side, afk.anchor.z)
        -- AI peek'in yurunebilir kontrolu 40 birim asagidaki zemini de kabul eder; AFK adimi basamak yuksekligi (18)
        -- icinde kalir, kenardan dusmez.
        local floor_hit = trace_line(lp, vector(dest.x, dest.y, dest.z + 18), vector(dest.x, dest.y, dest.z - 18))
        if not walkable(lp, afk.anchor, dest) or floor_hit == nil or floor_hit >= 1 then
            dest = afk.anchor
        end
        if move_to(cmd, mine, dest) < 4 then
            stand(cmd)
        end
    end

    update_ai_peek = function(lp, cmd, class)
        local was = afk.on
        -- Otomatik AFK: donma suresi bitince sayac baslar; tusa basinca sayac durur ve bu dogusta bir daha acilmaz.
        local now_rt = realtime()
        -- V1.0.40: hareket / ziplama / egilme disinda ates, durbun, E, R, silah secimi ve fare de girdi sayilir;
        -- menu acikken ya da isinmada sayac ilerlemez; donma suresindeki tus sadece sayaci sifirlar.
        local why = (user_moving(cmd) or pressed(cmd.in_jump) or pressed(cmd.in_duck)) and "tus"
            or ((pressed(cmd.in_attack) or pressed(cmd.in_attack2)) and "ates / durbun")
            or ((pressed(cmd.in_use) or pressed(cmd.in_reload) or (finite(cmd.weaponselect) and cmd.weaponselect ~= 0)) and "E / R / silah")
            or nil
        local cam_p, cam_y = try(client.camera_angles)
        if finite(cam_y) and afk.cam_y ~= nil
            and (abs((cam_y - afk.cam_y + 180) % 360 - 180) > 0.5 or abs((cam_p or 0) - (afk.cam_p or 0)) > 0.5) then
            why = why or "fare"
        end
        afk.cam_p, afk.cam_y = cam_p, cam_y
        local rules = try(entity.get_game_rules)
        local freeze = rules ~= nil and prop(rules, "m_bFreezePeriod") or nil
        local warmup = rules ~= nil and prop(rules, "m_bWarmupPeriod") or nil
        local frozen_period = freeze == 1 or freeze == true
        local paused_count = frozen_period or warmup == 1 or warmup == true or try(ui.is_menu_open) == true
        if why ~= nil and frozen_period then
            afk.idle_since = nil
        elseif why ~= nil then
            if afk.auto and on(menu.hit_log) then
                print(("[%s] otomatik afk kapandi: %s"):format(SCRIPT, why))
            end
            afk.auto, afk.armed, afk.idle_since = false, false, nil
        elseif paused_count then
            afk.idle_since = nil
        elseif not on(menu.afk_auto) then
            afk.idle_since = nil
        elseif afk.armed then
            afk.idle_since = afk.idle_since or now_rt
            if not afk.auto and on(menu.afk_auto) and now_rt - afk.idle_since >= afk.idle then
                afk.auto = true
                if on(menu.hit_log) then
                    print(("[%s] otomatik afk: dogduktan sonra %d sn tusa basmadin"):format(SCRIPT, afk.idle))
                end
            end
        end
        if not on(menu.afk_auto) then
            afk.auto = false
        end
        afk.on = on(menu.enabled) and (on(menu.afk) or afk.auto) and alive(lp)
        if afk.on ~= was then
            afk.anchor, afk.blocked_at = nil, nil
            if on(menu.hit_log) then
                print(("[%s] afk modu %s"):format(SCRIPT, afk.on
                    and "acik: AI peek burada, 3 sn'de bir sag / sol, DT + defensive tam" or "kapali"))
            end
        end
        local user_input = user_moving(cmd)
        ai_peek.frozen = frozen_period
        step(lp, cmd, class)
        if afk.on then
            afk_strafe(lp, cmd, user_input)
            override("auto_fire", true)
            override("auto_scope", true)
        else
            override("auto_fire", nil)
            override("auto_scope", nil)
        end
        if ai_peek.mode ~= nil then
            override("peek_assist", false)
        else
            override("peek_assist", nil)
        end
        exposure.peeking = (ai_peek.mode == "go" or ai_peek.mode == "hold") and ai_peek.enemy or nil
    end

    step = function(lp, cmd, class)
        local mine = origin_of(lp)
        local how = mine ~= nil and allowed(lp, cmd, class) or nil
        -- Tusla baslayan peek tus birakilinca iptal olur (kendiliginden mod acik olsa da: birakmak "vazgectim" demek).
        if how == nil or user_moving(cmd) or (ai_peek.mode ~= nil and ai_peek.how == "key" and how ~= "key") then
            cancelled(cmd)
            ai_peek.reset()
            return
        end
        local now, tick = realtime(), tickcount()
        if ai_peek.held_since == nil then
            ai_peek.held_since = now
        end
        if (ai_peek.mode == "go" or ai_peek.mode == "hold") and (ai_peek.shot or own.last_shot >= ai_peek.started) then
            ai_peek.mode, ai_peek.target, ai_peek.fails, ai_peek.blocked = "back", nil, 0, nil
            ai_peek.until_time, ai_peek.shot = now + ai_peek.back_time, true
        end
        if (ai_peek.mode == "go" or ai_peek.mode == "hold") and ai_peek.home ~= nil then
            local rx, ry = mine.x - ai_peek.home.x, mine.y - ai_peek.home.y
            ai_peek.reached = max(ai_peek.reached, sqrt(rx * rx + ry * ry))
        end

        if ai_peek.mode == "back" then
            local left = ai_peek.home ~= nil and move_to(cmd, mine, ai_peek.home) or 0
            if ai_peek.home == nil or left < 6 or now > ai_peek.until_time then
                -- V1.0.110 (denetim): eve donulemediyse yazilir. walkable 40 birime kadar alcalan zemini kabul ediyor
                -- (rampa); 18 birimden yuksek bir kenardan inildiyse geri cikilamaz. Ne siklikla oldugunu log soyleyecek.
                if left >= 12 and on(menu.shot_log) then
                    print(("[%s] ai peek: eve donulemedi, %d birim kaldi, yukseklik farki %+d"):format(SCRIPT,
                        floor(left + 0.5), floor(mine.z - ai_peek.home.z + 0.5)))
                end
                stand(cmd)
                ai_peek.mode, ai_peek.rest = nil, now + 0.3
                if ai_peek.shot or own.last_shot >= ai_peek.started then
                    ai_peek.shot, ai_peek.fails, ai_peek.blocked = false, 0, nil
                    return
                end
                aim_stats.ai_empty = aim_stats.ai_empty + 1
                ai_peek.fails = ai_peek.fails + 1
                if ai_peek.fails >= 2 then
                    ai_peek.blocked = ai_peek.enemy
                    if on(menu.shot_log) then
                        print(("[%s] ai peek: 2 bos peek, bu dusmana %s kadar peek yok"):format(SCRIPT,
                            ai_peek.how == "auto" and "sen yer degistirene" or "Peek Assist tusuna yeniden basana"))
                    end
                end
            end
            return
        end

        local walking = ai_peek.mode == "go" or ai_peek.mode == "hold"
        local gap = walking and ai_peek.walk_every or (ai_peek.candidate ~= nil and ai_peek.confirm_every)
            or (how == "auto" and ai_peek.self.every) or ai_peek.every
        local due = tick < ai_peek.scan_tick or tick - ai_peek.scan_tick >= gap
        local hold = class == "Revolver" and ai_peek.hold_r8 or ai_peek.hold
        if walking then
            local enemy = peek_enemy()
            if enemy ~= nil and ai_peek.mode == "hold" and not ai_peek.extended then
                local profile = enemy_watch.profile(enemy)
                if profile ~= nil and profile.defensive_now then
                    ai_peek.until_time, ai_peek.extended = ai_peek.until_time + ai_peek.def_wait, true
                end
            end
            if enemy == nil or now > ai_peek.until_time then
                give_up(cmd, mine, now, enemy == nil and "hedef yok" or "sure doldu")
                return
            end
            if due then
                ai_peek.scan_tick = tick
                local result
                local damage, need = spot_damage(lp, mine, mine, enemy)
                if damage >= need then
                    result = "here"
                else
                    if ai_peek.mode == "go" and ai_peek.target ~= nil then
                        local at_spot = spot_damage(lp, mine, ai_peek.target, enemy)
                        damage = max(damage, at_spot)
                        if at_spot >= need then
                            result = { spot = ai_peek.target, side = ai_peek.side }
                        end
                    end
                    result = result or scan(lp, mine, enemy)
                end
                local why, far = nil, 0
                if type(result) == "table" and result.side ~= ai_peek.side then
                    why, result = "aci sadece diger tarafta", nil
                elseif type(result) == "table" and ai_peek.home ~= nil then
                    local fx, fy = result.spot.x - ai_peek.home.x, result.spot.y - ai_peek.home.y
                    far = sqrt(fx * fx + fy * fy)
                    if far > ai_peek.reach then
                        why, result = ("aci %d birimden uzakta"):format(ai_peek.reach), nil
                    end
                end
                local profile = enemy_watch.profile(enemy)
                local faked = profile ~= nil and (profile.defensive_now or profile.defensive or profile.lc)
                if result == nil and faked then
                    ai_peek.faked = true
                elseif result == nil then
                    ai_peek.lost = ai_peek.lost + 1
                    if ai_peek.lost >= ai_peek.lost_max then
                        give_up(cmd, mine, now, (why or ("aci kapandi, hasar %d/%d"):format(floor(damage + 0.5), need))
                            .. (ai_peek.faked and ", dusman defensive kullandi" or ""))
                        return
                    end
                elseif result == "here" then
                    ai_peek.lost = 0
                    if ai_peek.mode == "go" then
                        ai_peek.mode, ai_peek.until_time = "hold", now + hold
                    end
                else
                    if ai_peek.mode == "hold" then
                        ai_peek.mode, ai_peek.until_time = "go", max(ai_peek.until_time, now + 0.25)
                    end
                    ai_peek.lost, ai_peek.target, ai_peek.step = 0, result.spot, max(ai_peek.step, floor(far + 0.5))
                end
            end
            if ai_peek.mode == "hold" then
                stand(cmd)
            elseif move_to(cmd, mine, ai_peek.target) < 4 then
                stand(cmd)
                ai_peek.mode, ai_peek.until_time = "hold", now + hold
            end
            return
        end

        local enemy = enemy_target()
        if ai_peek.home == nil then
            ai_peek.home = mine
        end
        local hx, hy = mine.x - ai_peek.home.x, mine.y - ai_peek.home.y
        if hx * hx + hy * hy > 64 then
            ai_peek.home = mine
        end
        -- Exploit sarjli olmadan peek yok (DT'de). GameSense'te HS sarji olculemiyor.
        local charging_dt = dt_on() and charge.value < 1
        local armed = weapon_ready(lp, ai_peek.lead)
        local auto = how == "auto"
        local auto_live = auto and on(menu.peek_self)
        if auto then
            -- Kendiliginden: self.still sn'dir duruyorsun ve kimse kafani gormuyor (kesin kontrol taramadan sonra).
            -- Yurunmeyen olaydan (A kolu / 2 bos peek kilidi) sonra olayin penceresi bitene kadar taranmaz.
            -- Sipere donus surerken (hareket onun) ve menu acikken (ayar yapiyorsun) baslamaz.
            local S = ai_peek.self
            if speed2d(lp) >= S.speed or exposure.now or exposure.soon or exposure.any or K.retreat.dest ~= nil
                or try(ui.is_menu_open) == true then
                ai_peek.still_since = nil
            elseif ai_peek.still_since == nil or now < ai_peek.still_since then
                ai_peek.still_since = now
            end
            if ai_peek.still_since == nil or now - ai_peek.still_since < S.still
                or (now >= ai_peek.dry_until - 10 and now < ai_peek.dry_until) then
                ai_peek.candidate = nil
                return
            end
        else
            if enemy == nil then
                ai_peek.why = "hedef yok"
            elseif charging_dt then
                ai_peek.why = "DT sarj oluyor"
            elseif not armed then
                ai_peek.why = "silah hazir degil (surgu / sarjor)"
            end
            report_idle(now)
        end
        if enemy == nil or charging_dt or not armed or now < ai_peek.rest or now - own.last_shot < ai_peek.after_shot or not due then
            return
        end
        -- 2 bos peek kilidi: tusla peek'te taramadan once; kendiliginden peek'te taramadan sonra (olay iki kolda ayni).
        if not auto and ai_peek.blocked ~= nil and enemy == ai_peek.blocked then
            return
        end
        -- V1.0.90 (peek_real; bkz. menu.peek_real): rakibin kaydi sahteyken (defensive'in icinde) yola cikilmaz. Sahte
        -- kayitta hitbox'lar gercek yerinde degil: oradan gorulen aci gercek kayitta olmayabilir ("aci kapandi") ve
        -- aimbot zaten gercek kaydi bekler. Tarama da atlanir; her tick yeniden bakilir, ilk gercek kayitta taranir.
        local rec = enemy_watch.list[enemy]
        local fake = rec ~= nil and finite(rec.sim) and finite(rec.max_sim) and rec.sim < rec.max_sim
        if fake and on(menu.peek_real) then
            ai_peek.why = ("%s defensive'de (sahte kayit), gercek kayit bekleniyor"):format(player_name(enemy))
            return
        end
        ai_peek.scan_tick = tick
        local result, watcher = scan(lp, mine, enemy)
        if type(result) ~= "table" then
            ai_peek.candidate = nil
            if result == "here" then
                ai_peek.why = ("%s buradan vurulabiliyor, aimbot ates etmeli"):format(player_name(enemy))
            elseif watcher ~= nil then
                ai_peek.why = ("%s icin nokta var ama %s de kafani gorurdu"):format(player_name(enemy), player_name(watcher))
            else
                ai_peek.why = ("%s icin 60 birime kadar oldurecek atis yok"):format(player_name(enemy))
            end
            return
        end
        local candidate = ai_peek.candidate
        if candidate == nil or candidate.enemy ~= enemy or candidate.side ~= result.side
            or tick - candidate.tick > 3 * ai_peek.confirm_every then
            ai_peek.candidate = { enemy = enemy, side = result.side, tick = tick }
            return
        end
        ai_peek.candidate = nil
        if auto then
            -- Durdugun noktada kafani goren var mi (butun rakipler; exposure oteki rakipleri sirayla, ikiser ikiser yoklar).
            if seen_by_other(mine, eye_height(lp, mine), nil) ~= nil then
                ai_peek.still_since = nil
                return
            end
            local left = nil
            if K.xp.event ~= nil then
                local _
                _, left = K.xp.event("peek", nil)
            end
            local held = (not auto_live and "A kolu, yurunmedi")
                or (ai_peek.blocked ~= nil and enemy == ai_peek.blocked and "2 bos peek kilidi, yurunmedi") or nil
            if held ~= nil then
                ai_peek.dry_until = now + (left or ai_peek.self.log_every)
                if on(menu.shot_log) and (now < ai_peek.self_logged or now - ai_peek.self_logged >= ai_peek.self.log_every) then
                    ai_peek.self_logged = now
                    print(("[%s] ai peek olcum (%s): %s %d birim -> %s (hasar %d)"):format(SCRIPT, held,
                        result.side .. (result.back and "-geri" or ""), result.step, player_name(enemy),
                        floor(result.damage + 0.5)))
                end
                return
            end
        end
        ai_peek.reported = true
        if enemy ~= ai_peek.enemy then
            ai_peek.fails = 0
        end
        ai_peek.how = how
        ai_peek.mode, ai_peek.target, ai_peek.side, ai_peek.started = "go", result.spot, result.side, now
        ai_peek.extended, ai_peek.shot = false, false
        ai_peek.enemy, ai_peek.reached, ai_peek.step, ai_peek.lost, ai_peek.faked = enemy, 0, result.step, 0, false
        aim_stats.ai_peeks = aim_stats.ai_peeks + 1
        ai_peek.until_time = now + 0.25 + result.step / 120
        move_to(cmd, mine, result.spot)
        -- V1.0.90: deney motorunun "peek" olcusu (peek basina puan) ve baslangictaki kayit durumu (log).
        if K.xp.peek_start ~= nil then
            K.xp.peek_start()
        end
        if on(menu.shot_log) then
            print(("[%s] ai peek%s: %s %d birim -> %s (hasar %d) | kayit %s"):format(SCRIPT,
                auto and " (kendiliginden)" or "", result.side .. (result.back and "-geri" or ""), result.step,
                player_name(enemy), floor(result.damage + 0.5), fake and "sahte" or "gercek"))
        end
    end
end

-- Manuel yaw: uc tus (GameSense'te bind'lenebilen combo yok). Tusa basinca o yon, ayni tusa tekrar basinca
-- kapanir. Tuslar "On hotkey" modunda tutulur (basma anini yakalamak icin).
local manual = { dir = "Off", last = {} }
local update_manual
do
    local MANUAL_KEYS = { { "manual_left", "Left" }, { "manual_right", "Right" }, { "manual_forward", "Forward" } }

    update_manual = function()
        for _, item in ipairs(MANUAL_KEYS) do
            local element = menu[item[1]]
            if element ~= nil then
                local ok, active, mode, key = pcall(ui.get, element.ref)
                if ok and finite(mode) and mode ~= 1 then
                    element.live = nil
                    pcall(ui.set, element.ref, "On hotkey", key)
                end
                local down = ok and active == true
                if down and not manual.last[item[1]] then
                    manual.dir = manual.dir == item[2] and "Off" or item[2]
                end
                manual.last[item[1]] = down
            end
        end
    end
end

-- Lua-tarafli yaw modifier'lari (GameSense'te olmayan Spin / 3-Way / 5-Way): her gonderilen pakette adim.
local emulated_modifier
do
    local modstep = { n = 0 }
    emulated_modifier = function(mode, amount, choked)
        if choked == 0 then
            modstep.n = modstep.n + 1
        end
        local m = abs(amount)
        if m < 1 then
            return 0
        end
        if mode == "Spin" then
            local span = 2 * m
            return (tickcount() * 6) % span - m
        elseif mode == "3-Way" then
            local ways = { -m, 0, m }
            return ways[modstep.n % 3 + 1]
        elseif mode == "5-Way" then
            local ways = { -m, -m / 2, 0, m / 2, m }
            return ways[modstep.n % 5 + 1]
        end
        return 0
    end
end

-- Tick akisi uc adimda (LuaJIT'te bir fonksiyon en fazla 60 dis degiskene dokunabilir):
--  tick_prepare: oyuncu, gorus, durum, resolver, body aim, AI peek. Oyun disi / kapaliysa nil.
--  tick_special: merdiven, legit AA, spin (kendi AA'lari olan durumlar); uyguladiysa true.
--  tick_aa: normal durum secimi, builder AA'si, anti-brute fazi, defensive, teleport.
-- Olunce temizlik. V1.0.54: GameSense olukken setup_command cagirmiyor, bu yuzden player_death'ten de cagrilir
-- (logda "afk modu kapali: oldun" hic yoktu; dogus tick'i "defensive bitti" sayiyordu).
own.dead_cleanup = function()
    -- AFK (V1.0.35): olukken capa birakilir (dogdugun yer yeni capa), otomatik ates / durbun geri verilir
    -- (olukken AFK'yi kapatirsan da takili kalmasin).
    if afk.on and on(menu.hit_log) then
        print(("[%s] afk modu kapali: oldun"):format(SCRIPT))
    end
    afk.on, afk.anchor, afk.blocked_at = false, nil, nil
    -- Otomatik AFK bir sonraki dogusta yeniden olculur.
    afk.auto, afk.armed, afk.idle_since = false, true, nil
    afk.cam_y, afk.cam_p = nil, nil
    -- V1.0.40: olukken defensive / DT gecisleri izlenmez; dogusta eski deger "defensive bitti" saymasin.
    charge.def_was, charge.dt_was = false, false
    override("auto_fire", nil)
    override("auto_scope", nil)
    override("fakeduck", nil)
    recharge.held = false
    -- V1.0.80 (inceleme): havada olunce ucus durumu silinir (tahmin / sonuc / sebep); yoksa dogus tick'i "inis" sayilir,
    -- sapma istatistigine yuzlerce tick girer ve onceki ucusun sonuc satiri dogusta yazilir. err_* toplamlari kalir.
    local L = exposure.land
    L.pred, L.res, L.reason, L.seen_flight, L.gt, L.lt, L.h = nil, nil, nil, false, 64, nil, nil
    L.hold_from, L.hold_until, L.hold_ground = nil, nil, nil
    -- Olunce oyuncu listesi ezmeleri (safe point, body aim, hipotez, sahte kayit bekleme whitelist'i)
    -- geri verilir; dogunca yeniden kurulur.
    plist_reset(false)
end

local function tick_prepare(cmd)
    current.defensive, current.forced, current.lc, current.anti, current.clean = false, false, false, false, false
    current.switching, current.knife_def, current.backstab, current.air_keep = false, false, nil, nil
    current.air_lc, current.air_dt = false, nil
    own.aa.slowed, own.aa.stopped, own.aa.nojump, own.aa.inverted = nil, nil, nil, nil
    local rec, tick = recommended_state, tickcount()
    if rec.pending or tick < rec.tick or tick - rec.tick >= rec.every then
        apply_recommended()
    end
    if not on(menu.enabled) then
        afk.on, afk.anchor, afk.blocked_at, afk.auto = false, nil, nil, false
        reset_overrides()
        plist_reset(false)
        return nil
    end
    local lp = local_player()
    if lp == nil or not alive(lp) then
        own.dead_cleanup()
        return nil
    end
    local choked = finite(cmd.chokedcommands) and cmd.chokedcommands or 0
    exposure.facing = nil
    local t_sec = K.perf.sec(nil, nil)
    -- V1.0.80: dolu DT kapaninca tickbase sicradi mi (GameSense kapatirken discharge ediyor mu): 4 tick izlenir.
    local was_full = charge.dt_was and charge.value >= 0.99
    local off0 = charge.offset
    charge.update(lp, not recharge.discharged(realtime()))
    if was_full and not dt_on() then
        charge.probe = { tick = tick, offset = off0, max = 0, state = current.state }
    end
    local probe = charge.probe
    if probe ~= nil then
        local age = tick - probe.tick
        if age >= 1 and age <= 4 then
            probe.max = max(probe.max, charge.offset - probe.offset)
        end
        if age >= 4 or age < 0 then
            charge.probe = nil
            charge.probe_n = (charge.probe_n or 0) + 1
            if charge.probe_n <= 8 and on(menu.hit_log) then
                print(("[%s] DT kapandi (sarj dolu): tickbase %+d tick (durum %s)"):format(SCRIPT, probe.max,
                    tostring(probe.state)))
            end
        end
    end
    update_tickbase(lp, choked)
    update_fd_guard(lp)
    t_sec = K.perf.sec("hazirlik", t_sec)
    enemy_watch.update()
    t_sec = K.perf.sec("dusman kaydi", t_sec)
    update_exposure(lp, cmd)
    t_sec = K.perf.sec("gorus", t_sec)
    update_manual()
    local move_state = detect_movement(lp, cmd)
    teleport.plan(lp, cmd, move_state)
    local class = weapon_class(lp)
    current.weapon = class
    t_sec = K.perf.sec("hareket", t_sec)

    process_pending_misses()
    current.phase_group = brute.group_for(move_state)
    current.brute = on(menu.anti_brute) and threat_stage(current.phase_group) or 0
    local present = {}
    local aim_target, resolver_raw = apply_resolver(class, present)
    apply_body_aim(lp, class, aim_target, resolver_raw, present)
    resolver.air_hitchance(lp, class)
    resolver.ping_spike()
    resolver.quick_stop(class)
    resolver.unsafe_head(class)
    resolver.fast_charge(lp, class)
    resolver.wait_apply(class, present)
    plist_release_missing(present)
    t_sec = K.perf.sec("resolver", t_sec)
    update_ai_peek(lp, cmd, class)
    K.perf.sec("ai peek", t_sec)
    -- V1.0.80 (inceleme): yerde ziplama engeli bu tick ziplamayi iptal edecekse (own.aa.move, sonra) "Air" durumu
    -- DT'li ucus sayilmaz (apply_exploit current.air_dt).
    exposure.land.jump_blocked = own.aa.blocks_jump(cmd, lp, class)
    return lp, choked, move_state, class, aim_target
end

local function tick_special(cmd, lp, move_state, class)
    -- Merdivende yerde degiliz ama "havada" da sayilmamaliyiz; acilara GameSense kendisi karisir.
    if prop(lp, "m_MoveType") == K.MOVETYPE_LADDER then
        current.state = "Ladder"
        if refs.roll ~= nil and on(menu.roll) then
            override("roll", 0)
            current.roll = 0
        end
        apply_exploit(builder["Standing"], class)
        sample_exploit(current.state)
        return true
    end
    -- Legit AA ve spin'de de hareket durumunun exploit'i korunur; DT'yi kapatip acmak yeniden sarj demek.
    if legit_use_active(lp, cmd) then
        current.state = "Legit"
        apply_exploit(builder[move_state], class)
        sample_exploit(current.state)
        apply({
            pitch = "Off", yaw_base = "Local View", yaw_offset = 180, modifier = "Off", mod_offset = 0,
            body = "Static", side = on(menu.inverter), left = 60, right = 60, body_fs = "Off", freestand = false,
        }, lp)
        return true
    end
    if spin_active() then
        current.state = "Spin"
        apply_exploit(builder[move_state], class)
        sample_exploit(current.state)
        apply({
            pitch = menu.spin_pitch:get() == "Down" and "Down" or "Off", yaw_base = "Local View",
            yaw_offset = tickcount() * menu.spin_speed:get() * 3, modifier = "Off", mod_offset = 0,
            body = "Off", side = false, left = 60, right = 60, body_fs = "Off", freestand = false,
        }, lp)
        return true
    end
    return false
end

-- Durumun builder ayarlarindan (anti-brute fazi dahil) yaw ve desync.
local function builder_angles(s, choked)
    local body = s.body_yaw:get()
    local yaw_side
    if body == "Jitter" or body == "Random" then
        yaw_side = flip.side
    else
        yaw_side = on(menu.inverter)
    end
    local side = yaw_side

    local left, right = s.left_limit:get(), s.right_limit:get()
    local phase = BRUTE_PHASES[current.brute]
    if phase ~= nil then
        if phase.invert then
            side = not side
            -- Static'te kafa desync ile birlikte doner; jitter'da sadece desync kayar, cozulen desen bozulur.
            if body ~= "Jitter" and body ~= "Random" then
                yaw_side = side
            end
        end
        if phase.random then
            side = flip.rand_side
        end
        left = round(left * phase.scale)
        right = round(right * phase.scale)
    end
    local limit_cut = round(flip.limit_n * s.limit_random:get())
    left = max(0, left - limit_cut)
    right = max(0, right - limit_cut)

    local yaw_offset
    if s.yaw_mode:get() == "X-Way" then
        yaw_offset = s["way" .. (flip.step % s.ways:get() + 1)]:get()
    elseif yaw_side then
        yaw_offset = s.yaw_right:get()
    else
        yaw_offset = s.yaw_left:get()
    end
    yaw_offset = yaw_offset + round(flip.yaw_n * s.yaw_random:get())
    if phase ~= nil then
        yaw_offset = yaw_offset + phase.shift
    end
    local modifier = s.modifier:get()
    local mod_offset = s.mod_offset:get() + round(flip.mod_n * s.mod_random:get())
    if not NATIVE_MODIFIERS[modifier] and modifier ~= "Off" then
        yaw_offset = yaw_offset + emulated_modifier(modifier, mod_offset, choked)
    end
    return { body = body, side = side, left = left, right = right, yaw_offset = yaw_offset,
        modifier = modifier, mod_offset = mod_offset, phase = phase }
end

-- Sarj pozu (V1.0.36): DT acik ama dolu degil ve son 1.5 sn'de ates ettin (aim_fire ya da weapon_fire) ya da son 1 sn'de
-- isinlandin. Kendi AA'si olan durumlarda (Manual, Safe head, Fake duck) yok.
-- V1.0.40: sarjin gercekten dolmakta oldugunun sebebi (son 1.5 sn'de atis / aimbot atisi, son 1 sn'de teleport,
-- defensive bitisi ya da DT'nin acilmasi); yoksa nil. charge.value bir tahmin: sebep yokken %70-90'da durabiliyor
-- (V1.0.36 logu: "DT %90, sh 9/14, atis yok, defbitti 3.41s").
recharge.cause = function(now)
    local shot = now - own.last_shot
    local aim = now - resolver.aim_time
    if (shot >= 0 and shot <= 1.5) then
        return "atis"
    end
    if aim >= 0 and aim <= 1.5 then
        return "aim"
    end
    local tp = now - teleport.last
    if tp >= 0 and tp <= 1.0 then
        return "tp"
    end
    local def = now - (charge.def_end or -1000)
    if def >= 0 and def <= 1.0 then
        return "def"
    end
    local on_for = now - (charge.dt_since or -1000)
    if on_for >= 0 and on_for <= 1.0 then
        return "dtac"
    end
    return nil
end

-- Sarj pozu (V1.0.36; V1.0.40: defensive bitisi ve DT acilisi da). Kendi AA'si olan durumlarda (Manual, Safe head,
-- Fake duck) yok. Donus: sebep ya da nil.
recharge.pose = function(state)
    if not on(menu.recharge_pose) or not dt_on() or charge.value >= 1 or state == "Manual" or state == "Safe head"
        or state == "Fake duck" then
        return nil
    end
    return recharge.cause(realtime())
end

-- Faz ogrenmesine sayilmayan mermi (V1.0.40): DT gercekten sarj oluyordu ya da sarj pozu fazin yerine gecmisti.
recharge.frozen = function()
    if current.pose then
        return true
    end
    return dt_on() and charge.value < 1 and recharge.cause(realtime()) ~= nil
end

-- V1.0.48: sarji gercekten bosaltan / dolduran sebep (defensive bitisi haric): atis, aimbot atisi, teleport, DT acilisi.
recharge.discharged = function(now)
    local shot, aim, tp = now - own.last_shot, now - resolver.aim_time, now - teleport.last
    local on_for = now - (charge.dt_since or -1000)
    return (shot >= 0 and shot <= 1.5) or (aim >= 0 and aim <= 1.5) or (tp >= 0 and tp <= 1.0)
        or (on_for >= 0 and on_for <= 1.0) or weapon_switching(local_player(), 0)
end

-- V1.0.53: AA arastirmasi. own.aa: tahmini en buyuk desync (Valve CCSGOPlayerAnimState: yaw modifier =
-- ((walk_to_run * -0.3 - 0.2) * kosu orani) + 1, egikken += duck * egik orani * (0.5 - modifier); x 58), havada
-- gonderilen kayitlar arasi mesafe (LC 64 birim), ilk temas penceresi ve kendi LBY'nin tarafi ele verip vermedigi.
own.aa = { wtr = 0, max_dsy = 58, sent = nil, last_choked = 0, lc = 0, seen_was = false, contact_at = -1000,
    stop_until = -1000, lby_n = 0, lby_same = 0, lby_at = -1000, now_was = false, now_off = -1000, inv_side = nil,
    -- Silahin en buyuk hizi (animstate kosu / egik oranlari buna bolunur; oyuncunun m_flMaxspeed'i degil).
    speed = { CWeaponSSG08 = 230, CWeaponAWP = 200, Revolver = 220, CDEagle = 230, CWeaponG3SG1 = 215,
        CWeaponSCAR20 = 215, CAK47 = 215, CWeaponM4A1 = 225, CWeaponAug = 220, CWeaponSG556 = 210,
        CWeaponTaser = 220, CKnife = 250, CC4 = 250 } }

own.aa.update = function(cmd, lp, choked)
    local A = own.aa
    local dt = tick_interval()
    local speed = speed2d(lp)
    -- V1.0.53b: kosu / egik oranlari silah hizina bolunur (AWP durbunluyken 100); kosu->yuruyus gecisi Valve'da sabit
    -- 260 x 0.52 = 135.2 ve havada da ilerler.
    local class = weapon_class(lp)
    local maxspeed = class ~= nil and A.speed[class] or 250
    if class == "CWeaponAWP" and (prop(lp, "m_bIsScoped") == true or prop(lp, "m_bIsScoped") == 1) then
        maxspeed = 100
    end
    if speed > 135.2 then
        A.wtr = min(1, A.wtr + dt * 2)
    else
        A.wtr = max(0, A.wtr - dt * 2)
    end
    local run = clamp(speed / (maxspeed * 0.52), 0, 1)
    local crouch = clamp(speed / (maxspeed * 0.34), 0, 1)
    local mod = ((A.wtr * -0.3) - 0.2) * run + 1
    local duck = prop(lp, "m_flDuckAmount")
    if finite(duck) and duck > 0 then
        mod = mod + duck * crouch * (0.5 - mod)
    end
    A.max_dsy = 58 * clamp(mod, 0, 1)
    -- Gonderilen paket: choke sayaci dustu (onceki komut gitti). Ardisik gonderilen kayitlar arasi mesafe.
    if choked < (A.last_choked or 0) or choked == 0 then
        local o = origin_of(lp)
        if o ~= nil then
            if A.sent ~= nil then
                -- Valve LC isinlanma kontrolu 2D (Length2DSqr > 64^2).
                local dx, dy, dz = o.x - A.sent.x, o.y - A.sent.y, o.z - A.sent.z
                A.lc = sqrt(dx * dx + dy * dy)
                -- V1.0.80: 3D (dz dahil; supremacy / Astra / acid ve bu script'in kendi kontrolu 3D).
                A.lc3 = sqrt(dx * dx + dy * dy + dz * dz)
            end
            A.sent = o
            -- V1.0.80: inis teleportundan sonraki ilk gonderilen paket.
            local L = exposure.land
            local res = L.res
            if res ~= nil and res.sent == nil and tickcount() > L.fired_at then
                res.sent = { d2 = A.lc, d3 = A.lc3 or A.lc, ground = on_ground(lp), tick = tickcount() }
            end
        end
    end
    A.last_choked = choked
    -- Ilk temas: gorulmeye basladigi an.
    local seen = seen_by_enemy()
    if seen and not A.seen_was then
        A.contact_at = realtime()
    end
    A.seen_was = seen
    -- Freestanding ters cevirme icin ilk temas: tehdidin kafani gercekten gordugu an (exposure.now yukselen kenari,
    -- 0.5 sn gorulmeden sonra yeni temas sayilir).
    local rt = realtime()
    if exposure.now and not A.now_was and rt - A.now_off >= 0.5 then
        A.now_at, A.inv_side = rt, nil
    end
    if not exposure.now and A.now_was then
        A.now_off = rt
    end
    A.now_was = exposure.now
    -- Kendi LBY'mizin tarafi gercek desync tarafiyla ayni mi (dururken, 0.25 sn'de bir ornek).
    local now = realtime()
    if on_ground(lp) and speed < 1.1 and now - A.lby_at >= 0.25 then
        local _, eye = prop(lp, "m_angEyeAngles")
        local lby = prop(lp, "m_flLowerBodyYawTarget")
        local pose = prop(lp, "m_flPoseParameter", 11)
        if finite(eye) and finite(lby) and finite(pose) then
            local d = (lby - eye + 180) % 360 - 180
            local dsy = pose * 120 - 60
            if abs(d) > 20 and abs(dsy) > 15 then
                A.lby_at = now
                A.lby_n = A.lby_n + 1
                if (d > 0) == (dsy > 0) then
                    A.lby_same = A.lby_same + 1
                end
            end
        end
    end
end

-- Log eki: tahmini en buyuk desync, kosudan yuruyuse gecis, havadaysa son gonderilen iki kayit arasi mesafe.
own.aa.text = function(lp)
    local A = own.aa
    local parts = { (" | maxdsy %d wtr %d%%"):format(round(A.max_dsy), round(A.wtr * 100)) }
    if lp ~= nil and not on_ground(lp) then
        parts[#parts + 1] = (" lc %d%s"):format(round(A.lc), A.lc > 64 and " kirik" or "")
    end
    -- V1.0.80: ucus modu (DT saklanip inise teleport / DT-HS kapali LC) ve inis tahmini.
    if exposure.airborne == true or (lp ~= nil and not on_ground(lp)) then
        if current.air_dt then
            parts[#parts + 1] = " ucus DT"
        elseif current.air_lc then
            parts[#parts + 1] = " ucus LC"
        end
        if exposure.land.lt ~= nil then
            parts[#parts + 1] = (" lt %d"):format(exposure.land.lt)
        end
    end
    return table.concat(parts)
end

-- Gorulurken ziplama engeli bu tick ziplamayi iptal edecek mi (scout / AWP ates etmeye hazirsa = jump scout, engel yok).
-- V1.0.80 (inceleme): tick_prepare'de de sorulur; iptal edilen ziplama (yerde, bosluk basili) DT'li ucus sayilmaz,
-- yoksa yerde gorulurken defensive hic zorlanmazdi.
own.aa.blocks_jump = function(cmd, lp, class)
    if not on(menu.no_jump_seen) or not pressed(cmd.in_jump) or not on_ground(lp) or fd_on() or ai_peek.mode ~= nil
        or afk.on or afk.key() or prop(lp, "m_MoveType") == K.MOVETYPE_LADDER then
        return false
    end
    if not (exposure.now or exposure.soon or exposure.any) then
        return false
    end
    -- V1.0.99 (4 log): havadayken K/D 0.26 (12 kill / 46 olum), yerde 1.11; havadaki olumlerin cogunda silah hazirdi
    -- (jump scout serbestti). no_jump_all acikken jump scout da engellenir.
    if on(menu.no_jump_all) then
        return true
    end
    return not ((class == "CWeaponSSG08" or class == "CWeaponAWP") and weapon_ready(lp, 0))
end

-- Hareket: egik / yuruyus hiz siniri, temastan once durma, gorulurken ziplama engeli. Hepsi menuden.
own.aa.move = function(cmd, lp, class)
    local A = own.aa
    A.slowed, A.stopped, A.nojump, A.ducked = nil, nil, nil, nil
    -- V1.0.84: inis teleportundan sonra yerde tutma (havadaki son tick'lerde de ziplamayi keser).
    if teleport.hold(cmd, lp) then
        A.stopped, A.nojump = true, true
        return
    end
    if not on_ground(lp) or fd_on() or ai_peek.mode ~= nil or afk.on or afk.key()
        or prop(lp, "m_MoveType") == K.MOVETYPE_LADDER then
        return
    end
    local now = realtime()
    local seen = exposure.now or exposure.soon or exposure.any
    local f, sd = cmd.forwardmove, cmd.sidemove
    if not finite(f) or not finite(sd) then
        return
    end
    -- Gorulurken ziplama: scout / AWP ates etmeye hazirsa (jump scout) engellenmez.
    if own.aa.blocks_jump(cmd, lp, class) then
        pcall(function() cmd.in_jump = 0 end)
        A.nojump = true
    end
    -- V1.0.87: gorulunce ve yavasken egil (bkz. menu.seen_duck). Baslamak icin yavas olmak gerekir (kosuyu kesmez);
    -- egildikten sonra gorus surdukce ve 12 tick sonrasina kadar tutulur.
    if on(menu.seen_duck) and class ~= nil and not NON_GUNS[class] and not is_grenade(class) and not pressed(cmd.in_jump) then
        local tick_now = tickcount()
        if seen and (speed2d(lp) < 130 or (A.duck_until ~= nil and tick_now <= A.duck_until)) then
            A.duck_until = tick_now + 12
        end
        if A.duck_until ~= nil and tick_now <= A.duck_until and tick_now >= A.duck_until - 12 then
            pcall(function() cmd.in_duck = 1 end)
            A.ducked = true
        end
    end
    -- Girdinin (istenen yonun) dunyadaki yonu ve tehdide gore: geri cekilme / karsi strafe yavaslatilmaz.
    local yaw = view_yaw(cmd)
    local threat = current_threat() or (aa_threat ~= nil and aa_threat()) or nil
    local mine, theirs = origin_of(lp), threat ~= nil and origin_of(threat) or nil
    local toward = nil
    if yaw ~= nil and mine ~= nil and theirs ~= nil then
        local r = math.rad(yaw)
        local wx = f * math.cos(r) + sd * math.sin(r)
        local wy = f * math.sin(r) - sd * math.cos(r)
        toward = wx * (theirs.x - mine.x) + wy * (theirs.y - mine.y) >= 0
    end
    local after_shot = now - own.last_shot >= 0 and now - own.last_shot < 0.6
    local v = velocity_of(lp)
    local speed = sqrt(v.x * v.x + v.y * v.y)
    -- Temastan once durma: birazdan gorulecek (henuz gormuyor), kosudan yavasliyorsun (dar desync), tehdide dogru
    -- gidiyorsun. 0.3 sn hizin tersine girdi (surtunmeden hizli durur); tam durunca 58° geri gelir.
    if on(menu.contact_stop) then
        -- (Gorus alanina yuruyunce durum "Peek" olur; kasitli peek tusu yukarida afk.key() ile zaten haric.)
        if exposure.soon and not exposure.now and A.wtr > 0.3 and speed > 20 and toward == true and not after_shot then
            A.stop_until = max(A.stop_until, now + 0.3)
        end
        if now < A.stop_until and yaw ~= nil then
            if speed > 15 then
                local r = math.rad(yaw)
                local vf = v.x * math.cos(r) + v.y * math.sin(r)
                local vs = v.x * math.sin(r) - v.y * math.cos(r)
                pcall(function() cmd.forwardmove, cmd.sidemove = -vf / speed * 450, -vs / speed * 450 end)
            else
                pcall(function() cmd.forwardmove, cmd.sidemove = 0, 0 end)
            end
            A.stopped = true
            return
        end
    end
    local m = sqrt(f * f + sd * sd)
    if not seen or after_shot or toward ~= true or m < 1 then
        return
    end
    local duck = prop(lp, "m_flDuckAmount")
    local lim = nil
    if on(menu.crouch_cap) and finite(duck) and duck >= 0.9 then
        local target = menu.crouch_speed ~= nil and menu.crouch_speed:get() or 38
        lim = (finite(target) and target or 38) / 0.34
    elseif on(menu.walk_cap) and (not finite(duck) or duck < 0.1) and not pressed(cmd.in_speed) then
        lim = 115
    end
    if lim ~= nil and m > lim then
        local k = lim / m
        pcall(function() cmd.forwardmove, cmd.sidemove = f * k, sd * k end)
        A.slowed = true
    end
end

-- Sipere donus: atistan sonra (menu.auto_retreat; deney retreat4) ve vurulunca (menu.hit_cover; deney hit_cover).
-- V1.0.99 (4 log, 188 olum): olumlerin %30'u kendi atisindan sonraki 1.25 sn'de. Peek tusu basiliyken (GameSense /
-- AI peek atistan sonra geri dondurur) K/D 1.53, basili degilken 0.84.
-- V1.0.104 (7 log, 376 atis): hedefi oldurmeyen atistan sonraki 2 sn'de olum %62 (122 atisin 76'si); o olumlerin
-- %70'i atistan 0.3 sn'den SONRA geliyor (kacmaya zaman var). O surum: son 3 sn'de durdugun noktalardan, atis hedefinin
-- ve AA hedefinin mermisinin ulasmadigi ilkine ayakta donus.
-- V1.0.107 (V1.0.105 logu: 98 uygun atis, 45'i oldurmedi): geri cekilme o 45 atisin 4'unde noktaya vardi.
--   14'unde "gecmisteki noktalarin hicbiri guvenli degil" (son 3 sn hep aciktaydin; 15 aramada 8 deneme siniri doldu),
--   9'unda "burada kafana mermi ulasmiyor" denip baslamadi (4'unde 2 sn icinde oldun: vuran ucuncu bir rakipti ya da
--     hedef yer degistirip duvardan vurdu),
--   6'sinda bastigin yon tusu 0.02-0.5 sn icinde iptal etti (3 olum), 4'unde yolda oldun, 5'inde havadaydin.
--   Yani retreat3'un kabulu (30 -> 52 kill, z +2.4) mekanizmadan gelmis olamaz; dogrudan olcu de (oldurmeyen atistan
--   sonraki 2 sn'de olum B %58 / A %37) tersini soyluyordu. Ozellik yeniden yazildi ve dogrudan olcuyle sifirdan olculur.
-- Yeni hali:
--   1. Tehlike butun rakiplere gore olculur (en fazla 8: once atis hedefi / vuran, sonra AA hedefi, sonra otekiler):
--      biri burada kafana ya da gogsune mermi ulastirabiliyorsa (duvardan dahil) geri cekilme gerekir.
--   2. Aday noktalar: son 4 sn'de durdugun yerler (en fazla 16) + cevrendeki noktalar (ana rakibe gore yanlar, arka
--      caprazlar, tam arka, on caprazlar x 40 / 80 / 120 birim). Hepsine duz cizgide yurunebilmeli (AI peek'in
--      yurunebilirlik izi; yol bulma yok) ve cevre noktasinin zemini basamaktan (18 birim) fazla asagida olmamali.
--      Yakindan uzaga denenir; ilk guvenli nokta secilir: hicbir rakibin mermisi oradaki kafana (ortasi ve iki
--      kenari) ve gogsune ulasmiyor (client.trace_bullet, oyuncular yok sayilarak). Guvenli nokta yoksa ve buradaki
--      kafa atisi oldurucuyse, kafa atisinin oldurmedigi (duvardan zayiflamis) en iyi nokta.
--   3. Nokta ayakta da guvenliyse ayaga kalkilir (egilme, yavas yurume ve GameSense quick stop / slow motion o surede
--      kapali): egik donus 1 sn'de ~30 birim, ayakta 100+. Sadece egikken guvenliyse egik kalinir.
--   4. Yon tuslarin geri cekilmeyi iptal etmez (eskiden ediyordu: baslayan 37 geri cekilmenin 11'i boyle bitti).
--      Ziplarsan iptal olur. Noktanin 12 birim arkasina varinca, silah yeniden hazir olunca (surgu ~1.1 sn), hedef
--      olup kimse gormuyorsa ya da takilinca (0.25 sn boyunca 30 birim/sn alti; noktadaysan "varildi") biter. En
--      fazla 1.3 sn.
--   5. Vurulunca (oldurmeyen mermi, scout / AWP elindeyken): silah hazir degilse ya da vurana oldurucu atisin yoksa
--      hemen, varsa 0.25 sn icinde ates edemediysen ayni arama calisir (8 log: oldurmeyen 228 isabetten sonraki
--      2 sn'de olum %50; vurani olduremedigin durumda sen onu %23 olduruyorsun, o seni %45).
-- Deney olcusu (iki tetikleyici icin ayri aday): plan bulunan olaydan sonraki 3 sn'nin puani (kill +1, olum -1).
-- A kolunda plan kurulur ama uygulanmaz ("olcum" satiri), B kolunda uygulanir: olay tanimi iki kolda ayni.
-- Peek tusu basiliyken, AI peek / AFK'de, havada, merdivende ve fake duck'ta calismaz. Baslamazsa sebebi loga yazilir.
K.RETREAT = { every = 4, keep = 64, window = 4.0, min = 8, max = 160, extra = 12, cap = 1.3, level = 24, tries = 16,
    gap = 12, stand = 72, ready = 0.15, lethal = 3.4, enemies = 8, budget = 220, ring = { 40, 80, 120 }, answer = 0.25,
    stuck = 0.25, stuck_speed = 30, stuck_after = 0.15, hit_keep = 1.0 }
K.retreat = { shot = -1000, dest = nil, from = nil, until_t = -1000, target = nil, start = nil, stand = false,
    hist = {}, hist_i = 0, hist_tick = -1000, hist_cut = -1000, last_call = -1000, list = { n = 0 }, cands = { n = 0 },
    traces = 0, hit = nil, slow_since = nil, by = nil, keep_ready = false }

-- Geri cekilmeyi bitirir: durum sifirlanir, ezdigimiz GameSense ayarlari (quick stop, slow motion) geri verilir.
K.retreat.clear = function(reason, mine)
    local R = K.retreat
    if R.dest == nil then
        return
    end
    if on(menu.enabled) and on(menu.debug_log) then
        local gone = 0
        if mine ~= nil and R.from ~= nil then
            local gx, gy = mine.x - R.from.x, mine.y - R.from.y
            gone = sqrt(gx * gx + gy * gy)
        end
        print(("[%s] dbg geri cekilme bitti: %s (%d birim gidildi, %.2f sn)"):format(SCRIPT, reason, round(gone),
            max(0, realtime() - (R.start or realtime()))))
    end
    R.dest, R.from, R.target, R.start, R.slow_since, R.forced = nil, nil, nil, nil, nil, nil
    override("slowwalk", nil)
    override("quick_stop", nil, nil)
    override("quick_stop_opts", nil, nil)
end

-- Rakip listesi (R.list): once ana rakip (atis hedefi / vuran), sonra AA hedefi, sonra otekiler; canli, dormant
-- degil, goz konumu okunuyor. En fazla P.enemies.
K.retreat.enemies = function(primary)
    local R, P = K.retreat, K.RETREAT
    local list = R.list
    list.n = 0
    local function add(enemy)
        if not enemy or list.n >= P.enemies or not alive(enemy) or dormant(enemy) then
            return
        end
        for i = 1, list.n do
            if list[i].ent == enemy then
                return
            end
        end
        local eye = eye_of(enemy)
        if eye ~= nil then
            list.n = list.n + 1
            local e = list[list.n] or {}
            list[list.n] = e
            e.ent, e.eye = enemy, eye
        end
    end
    add(primary)
    add(aa_threat())
    for _, enemy in ipairs(enemy_list()) do
        add(enemy)
    end
    return list
end

-- Ayaklarin (x, y, z)'deyken kafana (z + head) ve gogsune (20 birim alti) ulasan en buyuk mermi hasari; oyuncular yok
-- sayilir (ham hasar). edges: kafa ve gogus temizse kafanin iki kenari da denenir (rakibin bakisina dik exposure.edge
-- birim: aimbot kenara da sikar). stop: bu hasara ulasinca arama kesilir (nokta zaten elendi). Iz okunamazsa ya da iz
-- butcesi (R.traces) bittiyse nil.
K.retreat.danger = function(x, y, z, head, stop, edges)
    local R = K.retreat
    local list, worst = R.list, 0
    for pass = 1, edges and 3 or 2 do
        if pass == 3 and worst > 0 then
            break
        end
        local pz = z + head - (pass == 2 and 20 or 0)
        for i = 1, list.n do
            local e = list[i]
            for side = (pass == 3 and -1 or 0), (pass == 3 and 1 or 0), 2 do
                local px, py = x, y
                if side ~= 0 then
                    local sx, sy = x - e.eye.x, y - e.eye.y
                    local len = sqrt(sx * sx + sy * sy)
                    if len >= 1 then
                        px, py = x - sy / len * exposure.edge * side, y + sx / len * exposure.edge * side
                    end
                end
                if R.traces <= 0 then
                    return nil
                end
                R.traces = R.traces - 1
                local ok, _, damage = pcall(client.trace_bullet, e.ent, e.eye.x, e.eye.y, e.eye.z, px, py, pz, true)
                if not ok or not finite(damage) then
                    return nil
                end
                if damage > worst then
                    worst = damage
                    if worst >= stop then
                        return worst
                    end
                end
            end
        end
    end
    return worst
end

-- Vurana simdi oldurucu atisin var mi: kafa / gogus / mide hasari aimbot'un ates edecegi hasara (Min. damage; 100
-- ustu can + fark, en fazla cani) ulasiyor mu.
K.retreat.answer = function(lp, enemy)
    local eye = eye_of(lp)
    if eye == nil or not alive(enemy) or dormant(enemy) then
        return false
    end
    local hp, md = prop(enemy, "m_iHealth"), active_min_damage()
    hp = (finite(hp) and hp > 0) and hp or 100
    local need = md > 100 and (hp + md - 100) or max(1, min(md, hp))
    for _, hitbox in ipairs({ 0, 5, 3 }) do
        local point = hitbox_of(enemy, hitbox)
        local damage = point ~= nil and bullet_damage(lp, eye, point, enemy) or nil
        if damage ~= nil and damage >= need then
            return true
        end
    end
    return false
end

-- Plan: buradaki tehlike ve en yakin guvenli nokta. Donus: plan tablosu ({ dest, stand, text, safe }) ya da nil + sebep
-- (+ true: burada zaten guvendesin, hicbir rakibin mermisi kafana / gogsune ulasmiyor). safe: secilen nokta tam guvenli
-- (zayif nokta degil). budget: iz butcesi (verilmezse P.budget; siperli govde kurali daha kucugunu verir).
K.retreat.plan = function(lp, mine, primary, budget)
    local R, P = K.retreat, K.RETREAT
    local list = R.enemies(primary)
    if list.n == 0 then
        return nil, "rakip yok / gorunmuyor"
    end
    R.traces = budget or P.budget
    local now = realtime()
    local head_pos = hitbox_of(lp, 0)
    local head_now = head_pos ~= nil and clamp(head_pos.z - mine.z, 30, 80) or 64
    local head_stand = max(head_now, P.stand)
    local crouched = head_now < P.stand - 8
    local hp = prop(lp, "m_iHealth")
    hp = (finite(hp) and hp > 0) and hp or 100
    -- Kafa atisini oldurucu yapan ham hasar: bunun ustu aranmaz (nokta zaten "zayif" bile olamaz).
    local stop = hp / P.lethal
    local here = R.danger(mine.x, mine.y, mine.z, head_now, stop, false)
    if here == nil then
        return nil, "mermi izi okunamadi"
    elseif here <= 0 then
        return nil, ("burada kafana / gogsune mermi ulasmiyor (%d rakip)"):format(list.n), true
    end
    -- Adaylar (tablolar yeniden kullanilir). ray: cevre noktasinin isini (gecmis noktasinda nil).
    local cands = R.cands
    cands.n = 0
    local function add(x, y, z, dist, ray)
        cands.n = cands.n + 1
        local c = cands[cands.n] or {}
        cands[cands.n] = c
        c.x, c.y, c.z, c.dist, c.ray = x, y, z, dist, ray
    end
    -- Gecmis: en yeniden eskiye, birbirinden en az gap birim uzak noktalar. hist_cut: olmeden / dogmadan onceki
    -- noktalar (baska bir yer) kullanilmaz.
    local last, taken = nil, 0
    for k = 0, P.keep - 1 do
        local h = R.hist[(R.hist_i - 1 - k) % P.keep + 1]
        if h == nil or h.t == nil or now < h.t or now - h.t > P.window or h.t < R.hist_cut or taken >= P.tries then
            break
        end
        local dx, dy = h.x - mine.x, h.y - mine.y
        local dist = sqrt(dx * dx + dy * dy)
        local apart = last == nil and huge or sqrt((h.x - last.x) ^ 2 + (h.y - last.y) ^ 2)
        if dist >= P.min and dist <= P.max and abs(h.z - mine.z) <= P.level and apart >= P.gap then
            taken, last = taken + 1, h
            add(h.x, h.y, h.z, dist, nil)
        end
    end
    -- Cevre: ana rakibe (listenin ilki) gore yanlar, arka caprazlar, tam arka, on caprazlar. Rakibe dogru duz gidilmez.
    if ai_peek.walkable ~= nil then
        local eye = list[1].eye
        local ux, uy = mine.x - eye.x, mine.y - eye.y
        local len = sqrt(ux * ux + uy * uy)
        if len >= 1 then
            ux, uy = ux / len, uy / len
            local r = 0.7071
            local dirs = { { -uy, ux }, { uy, -ux }, { (ux - uy) * r, (uy + ux) * r }, { (ux + uy) * r, (uy - ux) * r },
                { ux, uy }, { (-ux - uy) * r, (ux - uy) * r }, { (uy - ux) * r, (-uy - ux) * r } }
            for _, step in ipairs(P.ring) do
                for ray, d in ipairs(dirs) do
                    add(mine.x + d[1] * step, mine.y + d[2] * step, mine.z, step, ray)
                end
            end
        end
    end
    -- Yakindan uzaga (esit mesafede gecmis once: oraya yurunebildigi kesin).
    for i = 2, cands.n do
        local c = cands[i]
        local j = i - 1
        while j >= 1 and cands[j].dist > c.dist do
            cands[j + 1] = cands[j]
            j = j - 1
        end
        cands[j + 1] = c
    end
    local pick, pick_stand, pick_d = nil, false, nil
    local best, best_stand, best_d = nil, false, nil
    local tried, closed = 0, {}
    for i = 1, cands.n do
        local c = cands[i]
        local usable = true
        if c.ray ~= nil then
            -- Cevre noktasi: isini daha yakinda kapandiysa ya da oraya (varis payiyla) duz yurunemiyorsa atlanir ve
            -- isin kapanir (devami da ayni engelin arkasinda).
            if closed[c.ray] then
                usable = false
            else
                local k = (c.dist + P.extra) / c.dist
                local far = vector(mine.x + (c.x - mine.x) * k, mine.y + (c.y - mine.y) * k, mine.z)
                -- Noktanin zemini (egimde kafa yuksekligi dogru olsun). Zemin yoksa ya da basamaktan (18 birim) fazla
                -- asagidaysa oraya gidilmez: duserken havada kalirsin (geri cekilme iptal olur; havadayken rakiplerin
                -- isabeti %81).
                local top = mine.z + 18
                local f = ai_peek.walkable(lp, mine, far)
                    and trace_line(lp, vector(c.x, c.y, top), vector(c.x, c.y, top - 58)) or nil
                if f == nil or f >= 1 or top - f * 58 < mine.z - 18 then
                    closed[c.ray], usable = true, false
                else
                    c.z = top - f * 58
                end
            end
        elseif ai_peek.walkable ~= nil and not ai_peek.walkable(lp, mine, c) then
            -- Gecmis noktasi: oraya duz cizgide yurunemiyorsa (koseyi donmustun, arada duvar var) atlanir; yol bulma
            -- yok, duvara yuruyup acikta kalma.
            usable = false
        end
        if usable then
            tried = tried + 1
            local ds = R.danger(c.x, c.y, c.z, head_stand, stop, true)
            if ds == nil then
                break
            end
            if ds <= 0 then
                pick, pick_stand, pick_d = c, true, 0
                break
            end
            local dc = crouched and R.danger(c.x, c.y, c.z, head_now, stop, true) or nil
            if dc ~= nil and dc <= 0 then
                pick, pick_stand, pick_d = c, false, 0
                break
            end
            local d, st = ds, true
            if dc ~= nil and dc < ds then
                d, st = dc, false
            end
            if best == nil or d < best_d then
                best, best_stand, best_d = c, st, d
            end
        end
    end
    if pick == nil and best ~= nil and best_d * P.lethal < hp and here * P.lethal >= hp then
        pick, pick_stand, pick_d = best, best_stand, best_d
    end
    if pick == nil then
        return nil, tried == 0 and "gidilecek nokta yok (son 4 sn'de durdugun baska yer yok, cevre kapali)"
            or ("%d noktanin hicbiri guvenli degil%s"):format(tried, R.traces <= 0 and " (iz butcesi bitti)" or "")
    end
    local dx, dy = pick.x - mine.x, pick.y - mine.y
    local dist = sqrt(dx * dx + dy * dy)
    local k = (dist + P.extra) / dist
    return { dest = vector(mine.x + dx * k, mine.y + dy * k, pick.z), stand = pick_stand, safe = pick_d <= 0,
        text = ("%d birim %s, %s, %s (burada kafana %d hasar ulasiyor, %d rakip)"):format(round(dist),
            pick.ray ~= nil and "yana" or "geri", pick_stand and "ayakta" or "egik",
            pick_d <= 0 and "guvenli nokta" or ("zayif nokta (kafana %d)"):format(round(pick_d)), round(here), list.n) }
end

-- Tetikleyici (by: "atis" / "vuruldun"): plan kurar. Secenek aciksa yurutur; sadece deney olcuyorsa (A kolu) plan
-- kurulur, olay yazilir, hareket edilmez.
-- forced (V1.0.108): siperli govde kuraliyla atilan oldurmeyen atis (bkz. K.cover): donus secenekten bagimsiz yurutulur
-- (kuralin sarti buydu) ve retreat4'un olayi sayilmaz (iki kolunda da ayni davranis: olcusune bir sey katmaz).
K.retreat.trigger = function(lp, mine, by, primary, busy, ground, note, forced)
    local R, P = K.retreat, K.RETREAT
    local shot = by == "atis"
    local kind = shot and "shot" or "hit"
    local live = forced or on(shot and menu.auto_retreat or menu.hit_cover)
    if not live and not (K.xp.measuring ~= nil and K.xp.measuring(kind)) then
        return
    end
    local log = on(menu.enabled) and on(menu.debug_log)
    local tag = (note ~= nil and (" | vuruldun: " .. note) or "") .. (forced and " | siperli govde atisi" or "")
    local plan, why
    if busy then
        why = (not ground and "yerde degilsin / fake duck") or "peek tusu / AI peek / AFK"
    elseif not trace_available then
        why = "mermi izi yok"
    else
        plan, why = R.plan(lp, mine, primary)
    end
    if plan == nil then
        if log then
            print(("[%s] dbg geri cekilme yok: %s%s"):format(SCRIPT, tostring(why), tag))
        end
        return
    end
    -- Deney olayi: iki kolda da ayni kosulla (plan bulundu).
    if K.xp.event ~= nil and not forced then
        K.xp.event(kind, primary)
    end
    if not live then
        if log then
            print(("[%s] dbg geri cekilme olcum (A kolu, hareket yok): %s%s"):format(SCRIPT, plan.text, tag))
        end
        return
    end
    local now = realtime()
    R.dest, R.from, R.start, R.until_t, R.target = plan.dest, mine, now, now + P.cap, primary
    R.stand, R.by, R.slow_since, R.forced = plan.stand, by, nil, forced == true
    -- Vurulunca baslayan geri cekilme: silah zaten hazirsa "silah hazir" ile bitmez (noktaya kadar surer).
    R.keep_ready = not shot and weapon_ready(lp, P.ready)
    if log then
        print(("[%s] dbg geri cekilme: %s%s"):format(SCRIPT, plan.text, tag))
    end
end

own.aa.retreat = function(cmd, lp, class)
    local R, P = K.retreat, K.RETREAT
    own.aa.retreating = nil
    local mine = origin_of(lp)
    if mine == nil then
        return
    end
    local now, tick_now = realtime(), tickcount()
    -- Bu fonksiyon bir sure cagrilmadiysa (oldun, tur bitti, dusman kalmadi: spin) yarim kalan geri cekilme atilir.
    if R.dest ~= nil and (now < R.last_call or now - R.last_call > 0.25) then
        R.clear("yarida kaldi (oldun ya da tur bitti)", nil)
    end
    R.last_call = now
    local ground = on_ground(lp) and not fd_on() and prop(lp, "m_MoveType") ~= K.MOVETYPE_LADDER
    -- Konum gecmisi: yerdeyken 4 tick'te bir (tablolar yeniden kullanilir).
    if ground and (tick_now < R.hist_tick or tick_now - R.hist_tick >= P.every) then
        R.hist_tick = tick_now
        R.hist_i = R.hist_i % P.keep + 1
        local h = R.hist[R.hist_i]
        if h == nil then
            h = {}
            R.hist[R.hist_i] = h
        end
        h.x, h.y, h.z, h.t = mine.x, mine.y, mine.z, now
    end
    local busy = not ground or ai_peek.mode ~= nil or afk.on or afk.key()
    local sniper = class == "CWeaponSSG08" or class == "CWeaponAWP"

    -- Tetikleyici 1: yeni aimbot atisi (aim_fire resolver.aim_time / aim_target'i yazar).
    local shot = resolver.aim_time
    if finite(shot) and shot > R.shot then
        R.shot = shot
        -- Ates ettin: bekleyen "vuruldun" tetikleyicisi duser (karsilik verildi; gerisi atis tetikleyicisinin isi).
        R.hit = nil
        if sniper then
            -- V1.0.108: siperli govde kuraliyla atilan oldurmeyen atis (aim_fire K.cover.shot'i yazar): donus zorunlu.
            R.trigger(lp, mine, "atis", resolver.aim_target, busy, ground, nil, abs(K.cover.shot - shot) < 0.001)
        end
    end
    -- Tetikleyici 2: oldurmeyen mermi yedin (player_hurt R.hit'i yazar). Geri cekilme surerken yenen mermi yeni
    -- tetikleyici degildir.
    local hit = R.hit
    if hit ~= nil then
        local age = now - hit.at
        if age < 0 or age > P.hit_keep or not sniper or R.dest ~= nil
            or not (on(menu.hit_cover) or (K.xp.measuring ~= nil and K.xp.measuring("hit"))) then
            R.hit = nil
        else
            local note = nil
            if hit.wait == nil then
                if not weapon_ready(lp, P.ready) then
                    note = "silah hazir degil"
                elseif not R.answer(lp, hit.attacker) then
                    note = "vurana oldurucu atis yok"
                else
                    hit.wait = now + P.answer
                end
            elseif now >= hit.wait then
                note = ("%.2f sn'de ates edemedin"):format(P.answer)
            end
            if note ~= nil then
                R.hit = nil
                R.trigger(lp, mine, "vuruldun", hit.attacker, busy, ground, note)
            end
        end
    end
    if R.dest == nil then
        return
    end
    local dx, dy = R.dest.x - mine.x, R.dest.y - mine.y
    local dist = sqrt(dx * dx + dy * dy)
    local target_gone = R.target == nil or not alive(R.target)
    local seen = exposure.now or exposure.any
    local live = R.forced or on(R.by == "vuruldun" and menu.hit_cover or menu.auto_retreat)
    -- Takilma: baslangictan 0.15 sn sonra hiz 30 birim/sn'nin altinda 0.25 sn kalirsa biter. Hedefe 12 birimden
    -- yakinsa (varis payinin icinde: aday noktanin kendisine gelindi, arkasi duvar) bu "noktaya varildi"dir.
    if now - R.start >= P.stuck_after and speed2d(lp) < P.stuck_speed then
        R.slow_since = R.slow_since or now
    else
        R.slow_since = nil
    end
    -- V1.0.107: yon tuslarin iptal etmez (bkz. yukarida 4. madde).
    local done = ((busy or not live) and "iptal (zipladin / peek tusu)") or (now > R.until_t and "sure doldu")
        or (dist < 6 and "noktaya varildi")
        or (not R.keep_ready and now - R.start >= 0.4 and weapon_ready(lp, P.ready) and "silah hazir")
        or (target_gone and not seen and "hedef oldu, kimse gormuyor")
        or (R.slow_since ~= nil and now - R.slow_since >= P.stuck and (dist > 12 and "takildin" or "noktaya varildi"))
        or nil
    if done then
        R.clear(done, mine)
        return
    end
    local view = view_yaw(cmd)
    if view == nil then
        return
    end
    local angle = math.rad(math.deg(atan2(dy, dx)) - view)
    local speed = dist > 12 and 450 or dist * 30
    local forward, side = math.cos(angle) * speed, -math.sin(angle) * speed
    local stand = R.stand
    pcall(function()
        cmd.forwardmove, cmd.sidemove = forward, side
        cmd.in_forward, cmd.in_back = forward > 1 and 1 or 0, forward < -1 and 1 or 0
        cmd.in_moveright, cmd.in_moveleft = side > 1 and 1 or 0, side < -1 and 1 or 0
        cmd.in_speed = 0
        if stand then
            cmd.in_duck = 0
        end
    end)
    -- GameSense'in slow motion'u hareketi kismasin (quick stop: bkz. resolver.quick_stop).
    override("slowwalk", false)
    own.aa.retreating = true
end

-- V1.0.108: siperli govde atisi (menu.cover_body; deney cover_body). Istek: "deneyebilirsin".
-- Min. damage 100 kuralinin (scout / AWP: sadece oldurecek atis) yeni, onayli istisnasi. Sebep (8 log): rakipler senden
-- 1.4 kat fazla mermi atiyor (seni ezen 13 kisi 2.25 kat, isabetleri %87); sen kafa beklerken hic sikmadan oluyorsun.
-- Eski deneme (body70: biri kafani gorurken govde 70+ icin Min. damage 70) reddedildi: can basina kill 0.66 -> 0.39;
-- 14 devreye giristen sonraki 3 sn'de 9 olum, 6 govde atisinin hepsi rakibi ~10 canla birakti (sen surgu cekerken
-- acikta kaldin). Bu kuralin farki: sadece atistan sonra saklanacak yer varken calisir ve atisin ardindan oraya kosar;
-- kafayi da gercekten yoklar (eski kural kafaya hic bakmiyordu: govde tercihi acikken vurulabilecek kafanin yerine
-- govdeye sikabiliyordu).
-- Kosullar (hepsi):
--   1. Scout / AWP, "Head unless body kills" acik, silah grubu menude secili, senin Min. damage'in 70'in ustunde;
--      override tusu, bicak / zeus, DT cifti, eski govde 70+ ve extended kurallari devrede degil (bkz. apply_body_aim).
--   2. Hedefin govdesi 70+ aliyor ama oldurmuyor (oldurseydi normal kural zaten sikardi).
--   3. Yerdesin (fake duck / merdiven degil); peek tusu, AI peek, AFK ve geri cekilme yok; silah hazir.
--   4. Sabir: 2 ve 3 kesintisiz dogru ve aimbot bu surede sikmadi. Kendi izimize gore hedefin kafasi oldurucu
--      vurulabiliyorsa wait_head (0.4 sn: aimbot oldurucu hasari gorunce medyan 0.09 sn'de sikiyor; 4 katinda
--      sikmadiysa hit chance / guvensiz nokta yuzunden sikmiyor demektir), vurulamiyorsa wait (0.15 sn).
--   5. Siper: K.retreat.plan burada kafana / gogsune hicbir rakibin mermisinin ulasmadigini soyluyor (donus gerekmez)
--      ya da tam guvenli bir nokta buluyor (zayif nokta sayilmaz). Sonuc keep sn (ya da moved birim yuruyene kadar)
--      onbellekte; iz butcesi budget.
-- Uygulama (B kolu / secenek acik): Min. damage gecici 70 (silah grubuna yazilir: o an 70+ govde veren baska bir rakibe
-- de sikilabilir) ve govdesi oldurmeyen butun rakiplerde govde tercihi kapatilir (plist "Off": kafa vurulabiliyorsa
-- aimbot yine kafayi secer; 70'lik govde ancak kafa yokken). Kural canliyken atilan oldurmeyen atistan sonra sipere
-- donus secenekten bagimsiz yurutulur (bkz. K.retreat.trigger, forced). Hedef artik yarali: sonraki govde atisi
-- oldurucu (normal kural).
-- Deney olayi: kosullar saglandikca K.xp.event("body") (bekleyen olaya katilir; bkz. xp.event). A kolunda Min. damage
-- degismez, "olcum" satiri yazilir ve olayin penceresi bitene kadar siper yeniden aranmaz.
K.COVER = { value = 70, wait = 0.15, wait_head = 0.4, keep = 0.5, moved = 16, budget = 120, live = 0.1, log_every = 5,
    gap = 0.1 }
K.cover = { since = nil, target = nil, cache = nil, live_at = -1000, shot = -1000, who = nil, seen = -1000,
    head = 0, head_tick = -1000, head_for = nil, dry_until = -1000, at = -1000 }

-- Donus: kural bu tick canli mi (apply_body_aim Min. damage'i K.COVER.value yapar). chest: hedefin gogus hasari.
K.cover.rule = function(lp, target, chest)
    local C, P = K.cover, K.COVER
    local live = on(menu.cover_body)
    if not live and not (K.xp.measuring ~= nil and K.xp.measuring("body")) then
        C.since, C.cache = nil, nil
        return false
    end
    local now = realtime()
    -- Sureklilik: kural gap sn'den uzun suredir hic cagrilmadiysa (olukken / lua kapaliyken apply_body_aim calismaz)
    -- sabir bastan baslar ve kuru olcum molasi kalkar. Yoksa dogdugun tick'te kosullar ayni hedefte hazirsa eski
    -- "since" yuzunden sabir atlanirdi; olum bekleyen olayi kapattigi icin A kolundaki mola da yeni cana tasinmamali
    -- (B kolunda mola yok: iki kol yeni canda ayni anda olay acabilsin).
    if now < C.at or now - C.at > P.gap then
        C.since, C.dry_until = nil, -1000
    end
    C.at = now
    local hp = prop(target, "m_iHealth")
    local mine = origin_of(lp)
    local ok = trace_available and mine ~= nil and finite(hp) and hp > 0 and finite(chest) and chest >= P.value
        and chest < hp and alive(target) and not dormant(target)
        and on_ground(lp) and not fd_on() and prop(lp, "m_MoveType") ~= K.MOVETYPE_LADDER
        and ai_peek.mode == nil and not afk.on and not afk.key() and K.retreat.dest == nil
        and weapon_ready(lp, 0)
    if not ok then
        C.since = nil
        return false
    end
    if C.target ~= target or C.since == nil or now < C.since then
        C.target, C.since, C.cache = target, now, nil
    end
    -- Kuru olcum (A kolu): bekleyen olayin penceresi bitene kadar yeniden hesaplanmaz.
    if not live and now >= C.dry_until - 10 and now < C.dry_until then
        return false
    end
    -- Hedefin kafasi (kendi izimiz), 2 tick'te bir.
    local tick = tickcount()
    if C.head_for ~= target or tick < C.head_tick or tick - C.head_tick >= 2 then
        local eye, head = eye_of(lp), hitbox_of(target, 0)
        C.head = (eye ~= nil and head ~= nil) and bullet_damage(lp, eye, head, target) or 0
        C.head_tick, C.head_for = tick, target
    end
    if now - C.since < (C.head >= hp and P.wait_head or P.wait) then
        return false
    end
    -- Siper (onbellekli).
    local cache = C.cache
    if cache == nil or now < cache.at or now - cache.at > P.keep
        or (mine.x - cache.x) ^ 2 + (mine.y - cache.y) ^ 2 > P.moved * P.moved then
        local plan, why, safe_here = K.retreat.plan(lp, mine, target, P.budget)
        cache = { at = now, x = mine.x, y = mine.y, ok = safe_here == true or (plan ~= nil and plan.safe == true),
            text = plan ~= nil and plan.text or tostring(why) }
        C.cache = cache
    end
    if not cache.ok then
        return false
    end
    -- Deney olayi: iki kolda da ayni kosulla.
    local _, left = false, nil
    if K.xp.event ~= nil then
        _, left = K.xp.event("body", target)
    end
    local fresh = C.who ~= target or now < C.seen or now - C.seen > P.log_every
    if fresh then
        C.who, C.seen = target, now
    end
    if not live then
        C.dry_until = now + (left or 0)
        if fresh and on(menu.debug_log) then
            print(("[%s] dbg siperli govde olcum (A kolu, Min. damage degismedi): %s govde %d, kafa %d / can %d | siper: %s"):format(
                SCRIPT, player_name(target), floor(chest + 0.5), floor(C.head + 0.5), hp, cache.text))
        end
        return false
    end
    C.live_at = now
    if fresh and on(menu.hit_log) then
        print(("[%s] %s: siper var, aimbot kafaya sikmadi (kafa %d / can %d): govde %d icin Min. damage gecici %d | siper: %s"):format(
            SCRIPT, player_name(target), floor(C.head + 0.5), hp, floor(chest + 0.5), P.value, cache.text))
    end
    return true
end

local function tick_aa(cmd, lp, choked, move_state, class, aim_target)
    own.aa.update(cmd, lp, choked)
    local manual_dir = manual.dir
    local freestand = freestanding_allowed(move_state)
    local state
    if manual_dir ~= "Off" then
        state = "Manual"
    elseif safe_head_active(lp, move_state, class) then
        state = "Safe head"
        -- Freestanding kafayi duvara cevirir; safe head ise dusmana gore sabit tutmali.
        freestand = false
    elseif freestand and freestanding_has_target() then
        state = "Freestanding"
    else
        state = move_state
    end
    current.state = state

    -- Exploit ve defensive her zaman o anki durumun kendisinden gelir.
    apply_exploit(builder[state], class)
    local s = settings_for(state)
    update_flip(s, exploit_active(), choked)
    local a = builder_angles(s, choked)

    local yaw_base, yaw_offset = menu.yaw_base:get(), a.yaw_offset
    if state == "Manual" then
        yaw_base = "Local View"
        yaw_offset = yaw_offset + MANUAL_YAW[manual_dir]
        freestand = false
        exposure.facing = nil
    else
        local knife = backstab_target(lp)
        current.backstab = knife
        local view = knife ~= nil and view_yaw(cmd) or nil
        local mine, theirs = origin_of(lp), knife ~= nil and origin_of(knife) or nil
        if view ~= nil and mine ~= nil and theirs ~= nil then
            -- Yuzun bicakliya donuk (yaw "180" + offset = view + 180 + offset).
            yaw_base, yaw_offset, freestand = "Local View", yaw_to(mine, theirs) - view - 180, false
            exposure.facing = knife
        else
            yaw_base, yaw_offset = face_target(cmd, lp, yaw_base, yaw_offset, freestand)
        end
    end

    -- Faz 5: desync sabit, tarafi GameSense'in body freestanding'i secer. Kendi AA'si olan ozel durumlarda
    -- (Fake duck, Safe head, Manual) uygulanmaz.
    local body, body_fs = a.body, s.body_fs:get()
    if a.phase ~= nil and a.phase.freestand and not brute.unlearned[state] then
        body, body_fs = "Static", "On"
    end
    current.pose_reason = recharge.pose(state)
    current.pose = current.pose_reason ~= nil
    if current.pose then
        body, body_fs = "Static", "On"
    end
    -- V1.0.53: ilk temasta (gorulmenin ilk 0.4 sn'si) freestanding tarafinin tersi (resolver ilk atista iz tabanli
    -- freestand tahmini yapar). Varsayilan kapali.
    own.aa.inverted = nil
    local since_now = realtime() - (own.aa.now_at or -1000)
    if on(menu.fs_contact) and body == "Static" and body_fs == "On" and exposure.now and since_now >= 0 and since_now < 0.4 then
        -- Taraf pencerenin basinda bir kez kilitlenir (her tick okunursa uygulanan taraf geri okunup sallanirdi).
        if own.aa.inv_side == nil then
            local actual = pose_side(lp)
            if actual ~= nil then
                own.aa.inv_side = not actual
            end
        end
        if own.aa.inv_side ~= nil then
            body_fs = "Off"
            a.side = own.aa.inv_side
            own.aa.inverted = true
        end
    end
    current.body_mode = (body == "Static" and body_fs == "On") and "fs" or (body == "Static" and "sta")
        or ((body == "Jitter" or body == "Random") and "jit") or nil
    local armed = weapon_ready(lp, 0.15)
    -- Fake duck senin tusun ve kendisi lag'dir: temiz atis o sirada yok.
    current.clean = clean_shot.update(lp, aim_target, armed and class ~= nil and not NON_GUNS[class]
        and not is_grenade(class) and not fd_on())
    local hidden_pitch, hidden_yaw = apply_defensive(cmd, builder[state], class, state,
        move_state ~= "Standing" and move_state ~= "Crouching" and move_state ~= "Fake duck", armed, current.clean)
    local def = defensive_active()
    if charge.def_was and not def then
        charge.def_end = realtime()
    end
    charge.def_was = def
    apply({
        pitch = menu.pitch:get(), yaw_base = yaw_base, yaw_offset = yaw_offset,
        modifier = a.modifier, mod_offset = a.mod_offset,
        body = body, side = a.side, left = a.left, right = a.right, body_fs = body_fs, freestand = freestand,
        hidden_pitch = hidden_pitch, hidden_yaw = hidden_yaw,
    }, lp)
    teleport.update(cmd, lp, move_state)
    if on(menu.air_duck) and not on_ground(lp) and seen_by_enemy() and prop(lp, "m_MoveType") ~= K.MOVETYPE_LADDER then
        pcall(function() cmd.in_duck = 1 end)
    end
    own.aa.move(cmd, lp, class)
    own.aa.retreat(cmd, lp, class)
    sample_exploit(state)
end

listen("setup_command", protect("setup_command", function(cmd)
    local lp, choked, move_state, class, aim_target = tick_prepare(cmd)
    if lp == nil or tick_special(cmd, lp, move_state, class) then
        return
    end
    local t_sec = K.perf.sec(nil, nil)
    tick_aa(cmd, lp, choked, move_state, class, aim_target)
    K.perf.sec("aa", t_sec)
end))

-- V1.0.28: kalici sol el (cl_righthand 0). Her karede kontrol edilir: acikken deger 0 degilse 0 yazilir (ilk
-- yazimda senin degerin saklanir), kapatinca ya da script kaldirilinca saklanan deger geri yazilir. cvar nesnesi
-- yoksa client.exec ile.
do
    local lefthand = { original = nil, applied = false }

    local function read()
        local ok, c = pcall(function() return cvar.cl_righthand end)
        if not ok or c == nil then
            return nil
        end
        local ok_v, v = pcall(c.get_int, c)
        return (ok_v and finite(v)) and v or nil
    end

    local function write(value)
        local ok, c = pcall(function() return cvar.cl_righthand end)
        if ok and c ~= nil and pcall(c.set_int, c, value) then
            return
        end
        pcall(client.exec, "cl_righthand " .. tostring(value))
    end

    local function update()
        if on(menu.enabled) and on(menu.left_hand) then
            local v = read()
            if v ~= 0 then
                if not lefthand.applied then
                    lefthand.original = v
                end
                write(0)
                lefthand.applied = true
            end
        elseif lefthand.applied then
            write(lefthand.original or 1)
            lefthand.applied, lefthand.original = false, nil
        end
    end

    listen("paint", protect("left hand", update))
    listen("shutdown", protect("left hand", function()
        if lefthand.applied then
            write(lefthand.original or 1)
            lefthand.applied = false
        end
    end))
end

-- V1.0.35: aspect ratio ve FPS boost. Deger farkliysa yazilir (ilk yazimda senin degerin saklanir), kapatinca /
-- kaldirilinca geri yazilir. Saniyede bir kontrol (oyun ya da config geri cevirse de). set_raw_* sv_cheats
-- korumasini atlar; yoksa set_*, o da yoksa client.exec.
do
    local ASPECT = { ["4:3"] = 4 / 3, ["5:4"] = 5 / 4, ["16:10"] = 16 / 10 }
    local FPS_CVARS = { "r_3dsky", "r_shadows", "cl_csm_shadows", "cl_csm_rope_shadows", "cl_csm_sprite_shadows",
        "cl_csm_static_prop_shadows", "cl_csm_viewmodel_shadows", "cl_csm_world_shadows", "cl_foot_contact_shadows",
        "mat_postprocess_enable", "func_break_max_pieces", "muzzleflash_light", "r_dynamic" }
    -- V1.0.40: senin orijinal degerlerin veritabaninda da tutulur: oyun cokup shutdown calismazsa config.cfg'ye 4:3 /
    -- golgesiz yazilmis olur, sonraki yuklemede "eski deger" artik bizimkiyle ayni gorunurdu. Geri yazilinca silinir.
    local DB_KEY = "nykle_win_gs_cvars"
    local saved, last, dirty = {}, -1000, false
    do
        local ok, stored = pcall(database.read, DB_KEY)
        if ok and type(stored) == "table" then
            for k, v in pairs(stored) do
                if type(k) == "string" and finite(v) then
                    saved[k] = v
                end
            end
        end
    end
    local function persist_saved()
        local copy = {}
        for k, v in pairs(saved) do
            copy[k] = v
        end
        pcall(database.write, DB_KEY, next(copy) ~= nil and copy or nil)
        dirty = true
    end

    local function obj(name)
        local ok, c = pcall(function() return cvar[name] end)
        return (ok and c ~= nil) and c or nil
    end

    local function read(name, float)
        local c = obj(name)
        if c == nil then
            return nil
        end
        local ok, v = pcall(float and c.get_float or c.get_int, c)
        return (ok and finite(v)) and v or nil
    end

    -- Once normal yazim (degisim geri cagrisi calissin), tutmadiysa set_raw_* (sv_cheats korumali cvar'lar), o da
    -- tutmadiysa konsol komutu. Her adimdan sonra geri okunur.
    local function write(name, value, float)
        local c = obj(name)
        if c == nil then
            return
        end
        for _, method in ipairs(float and { "set_float", "set_raw_float" } or { "set_int", "set_raw_int" }) do
            if type(c[method]) == "function" and pcall(c[method], c, value) then
                local v = read(name, float)
                if v ~= nil and math.abs(v - value) <= 0.001 then
                    return
                end
            end
        end
        pcall(client.exec, ("%s %s"):format(name, float and ("%.4f"):format(value) or tostring(value)))
    end

    -- want nil: senin degerine don.
    local function hold(name, want, float)
        if want == nil then
            if saved[name] ~= nil then
                write(name, saved[name], float)
                saved[name] = nil
                persist_saved()
            end
            return
        end
        local v = read(name, float)
        -- Okunamayan cvar'a dokunulmaz: yanlis "eski deger" geri yazilmasin.
        if v ~= nil and math.abs(v - want) > 0.001 then
            if saved[name] == nil then
                saved[name] = v
                persist_saved()
            end
            write(name, want, float)
        end
    end

    -- Okunamayan (gelistirici) cvar icin konsol komutu; bilinen varsayilan geri yazilir. V1.0.38: con_notifytime
    -- GameSense'te okunamadigi icin hold hic yazmiyordu, loglar ekranin sol ustunde kaliyordu.
    local blind = {}
    local function hold_blind(name, want, default)
        if want == nil then
            if blind[name] then
                pcall(client.exec, ("%s %s"):format(name, tostring(default)))
                blind[name] = nil
            else
                hold(name, nil, true)
            end
            return
        end
        if read(name, true) ~= nil then
            hold(name, want, true)
        elseif not blind[name] then
            pcall(client.exec, ("%s %s"):format(name, tostring(want)))
            blind[name] = true
        end
    end

    local function update()
        local now = realtime()
        if now >= last and now - last < 1 then
            return
        end
        last = now
        local enabled = on(menu.enabled)
        hold("r_aspectratio", enabled and ASPECT[menu.aspect:get()] or nil, true)
        local boost = enabled and on(menu.fps_boost)
        for _, name in ipairs(FPS_CVARS) do
            hold(name, boost and 0 or nil, false)
        end
        hold("cl_disable_ragdolls", (boost and on(menu.fps_ragdolls)) and 1 or nil, false)
        nlog.quiet = on(menu.log_quiet)
        -- Sol ust bildirim alani sadece developer 1 iken konsol satirlarini cizer: sessiz modda developer 0.
        -- V1.0.56: ana anahtar kapaliyken de geri verilir (Enable kapatinca bildirimler geri gelsin).
        local quiet = enabled and nlog.quiet
        hold("developer", quiet and 0 or nil, false)
        hold_blind("con_notifytime", quiet and 0 or nil, 8)
        -- V1.0.109 (denetim C7): senin eski degerlerin ancak oyun duzgun kapaninca diske yaziliyordu; oyun cokerse
        -- (bu kaydin var olma sebebi) kayboluyordu. Kayit degistiyse bu turun sonunda bir kez diske yazilir (nadir).
        if dirty then
            dirty = false
            local ok, flush = pcall(function() return database.flush end)
            if ok and type(flush) == "function" then
                pcall(flush)
            end
        end
    end

    listen("paint", protect("aspect / fps", update))
    listen("shutdown", protect("aspect / fps", function()
        hold("r_aspectratio", nil, true)
        hold_blind("con_notifytime", nil, 8)
        hold("developer", nil, false)
        for _, name in ipairs(FPS_CVARS) do
            hold(name, nil, false)
        end
        hold("cl_disable_ragdolls", nil, false)
    end))
end

-- V1.0.18 (yOndery paketindeki jumpscout.lua): scout'la yerinde (yatay hiz < 10) ziplarken GameSense'in
-- Air strafe'i kapatilir: havada fareyle nisan alirken auto strafe yana kaydirip isabeti bozmasin. Inene
-- kadar kapali kalir; hareketli ziplamada, baska silahta ve yerde senin ayarin geri gelir.
local jump_scout = { active = false, speed = 10 }

listen("setup_command", protect("jump_scout", function(cmd)
    local lp = local_player()
    if on(menu.enabled) and on(menu.jump_scout) and refs.air_strafe ~= nil and lp ~= nil and alive(lp)
        and user_value("air_strafe") == true then
        if on_ground(lp) then
            jump_scout.active = pressed(cmd.in_jump) and weapon_class(lp) == "CWeaponSSG08"
                and speed2d(lp) < jump_scout.speed
        end
    else
        jump_scout.active = false
    end
    if jump_scout.active then
        override("air_strafe", false)
    else
        override("air_strafe", nil)
    end
end))

-------------------------------------------------------------------------------
-- Loglar ve olaylar
-------------------------------------------------------------------------------

-- Log icin: o anki exploit durumu. DEF acik = defensive penceresi gercekten aktif; (zorla) = script o tick
-- defensive istedi. sarj bekle = Safe recharge DT'yi bekletiyor.
local function exploit_status()
    local c = dt_charge()
    local kind, exploit
    if dt_on() then
        kind = "DT"
        exploit = (c ~= nil and c < 1) and ("DT %%%d"):format(round(max(0, c) * 100)) or "DT dolu"
    elseif hs_on() then
        kind = "HS"
        exploit = "HS" .. (current.lc and " LC" or "")
    else
        kind = "none"
        exploit = recharge.held and "DT %0" or "DT yok"
    end
    local by_bind
    if kind == "HS" then
        by_bind = not is_overridden("hideshots")
    elseif kind == "none" then
        by_bind = not is_overridden("doubletap") and not is_overridden("hideshots")
    else
        by_bind = not is_overridden("doubletap")
    end
    if by_bind then
        exploit = exploit .. " (bind)"
    end
    local parts = {}
    if fd_on() then
        parts[#parts + 1] = "FD"
    end
    parts[#parts + 1] = exploit
    local hid_age = current.hidden_tick ~= nil and tickcount() - current.hidden_tick or nil
    parts[#parts + 1] = (defensive_active() and "DEF acik" or "DEF yok") .. (current.forced and " (zorla)" or "")
        .. ((hid_age ~= nil and hid_age >= 0 and hid_age <= 16) and (" gizli %dt"):format(hid_age) or "")
        .. (current.air_keep and " (hava, bayrak)" or "")
        .. (own.aa.slowed and " yavas" or "") .. (own.aa.stopped and " dur" or "") .. (own.aa.inverted and " fs ters" or "")
        .. (own.aa.nojump and " zipla yok" or "") .. (own.aa.ducked and " egil" or "")
    if resolver.fc ~= nil and resolver.fc.on then
        parts[#parts + 1] = "hizli sarj"
    end
    if recharge.held then
        parts[#parts + 1] = "sarj bekle"
    elseif recharge.no_hold ~= nil and charge.value < 1 then
        parts[#parts + 1] = "sarj bekleme yok: " .. recharge.no_hold
    end
    if current.pose then
        parts[#parts + 1] = "sarj pozu (" .. tostring(current.pose_reason) .. ")"
    end
    if on(menu.def_ab) then
        parts[#parts + 1] = charge.round_no % 2 == 0 and "test B" or "test A"
    end
    local now = realtime()
    local shot = now - own.last_shot
    parts[#parts + 1] = (shot >= 0 and shot < 5) and ("atis %.2fs"):format(shot) or "atis yok"
    -- V1.0.40: aimbot'un atisi istemcide hemen gelir, weapon_fire sunucudan gec (ya da olursen hic).
    local aim = now - resolver.aim_time
    if aim >= 0 and aim < 5 and (shot < 0 or shot >= 5 or aim < shot - 0.05) then
        parts[#parts + 1] = ("aim %.2fs"):format(aim)
    end
    -- V1.0.36: atissiz yarim sarjin kaynagi: DT ne zaman acildi, defensive ne zaman bitti, sarj kac tick.
    local c_now = dt_charge()
    if c_now ~= nil and c_now < 1 then
        local on_for, def_end = now - (charge.dt_since or -1000), now - (charge.def_end or -1000)
        parts[#parts + 1] = ("sh %d/%d"):format(charge.shift, charge.expected)
        if on_for >= 0 and on_for < 5 then
            parts[#parts + 1] = ("dtac %.2fs"):format(on_for)
        end
        if def_end >= 0 and def_end < 5 then
            parts[#parts + 1] = ("defbitti %.2fs"):format(def_end)
        end
    end
    local since_tp = now - teleport.last
    if since_tp >= 0 and since_tp < 2 then
        parts[#parts + 1] = ("tp %.2fs"):format(since_tp) .. (teleport.kind == "inis" and " inis" or "")
    end
    return table.concat(parts, ", ")
end

-- V1.0.36: ayarlanan desync'in yaninda modelde gercekten olusan aci (body yaw pose parametresi) ve body modu.
local function aa_status()
    local text = ("%s %d"):format(current.side and "sag" or "sol", current.limit)
    local lp = local_player()
    local pose = lp ~= nil and prop(lp, "m_flPoseParameter", 11) or nil
    local extra = {}
    if finite(pose) then
        extra[#extra + 1] = ("gercek %d"):format(round(abs(pose * 120 - 60)))
    end
    if current.body_mode ~= nil then
        extra[#extra + 1] = current.body_mode
    end
    if #extra > 0 then
        text = text .. " (" .. table.concat(extra, ", ") .. ")"
    end
    return text
end

-- Log icin kendi silahin: "CWeaponSSG08" -> "ssg08", "CAK47" -> "ak47".
local function weapon_label()
    local class = current.weapon
    if class == nil then
        return "sen ?"
    end
    if class == "Revolver" then
        return "sen r8"
    end
    return "sen " .. class:gsub("^CWeapon", ""):gsub("^C", ""):lower()
end

local function userid_index(userid)
    local ent = try(client.userid_to_entindex, userid)
    if finite(ent) and ent > 0 then
        return ent
    end
    return nil
end

do
    -- p noktasinin a -> b dogru parcasina en kisa uzakligi
    local function distance_to_segment(p, a, b)
        local abx, aby, abz = b.x - a.x, b.y - a.y, b.z - a.z
        local len_sq = abx * abx + aby * aby + abz * abz
        if len_sq == 0 then
            return huge
        end
        local t = ((p.x - a.x) * abx + (p.y - a.y) * aby + (p.z - a.z) * abz) / len_sq
        t = max(0, min(1, t))
        local dx = a.x + abx * t - p.x
        local dy = a.y + aby * t - p.y
        local dz = a.z + abz * t - p.z
        return sqrt(dx * dx + dy * dy + dz * dz)
    end

    listen("bullet_impact", protect("bullet_impact", function(e)
        if not on(menu.enabled) then
            return
        end
        local lp = local_player()
        if lp == nil or not alive(lp) then
            return
        end
        local shooter = userid_index(e.userid)
        if shooter == nil or shooter == lp or not is_enemy(shooter) then
            return
        end
        local key, entry = brute_entry(shooter, "u" .. tostring(e.userid))
        local now = realtime()
        if entry.last ~= nil and now >= entry.last and now - entry.last < K.BRUTE_DEBOUNCE then
            return
        end
        local head = hitbox_of(lp, 0)
        local eye = eye_of(shooter)
        if head == nil or eye == nil or not finite(e.x) then
            return
        end
        if distance_to_segment(head, eye, vector(e.x, e.y, e.z)) > K.BRUTE_RADIUS then
            return
        end
        entry.last = now
        entry.shot_counted = nil
        exposure.shot = { index = shooter, tick = tickcount() }
        local shot_stage = on(menu.anti_brute) and brute_entry_stage(entry, current.phase_group) or 0
        entry.shot_stage = shot_stage
        entry.shot_applied, entry.shot_group, entry.shot_sniper = current.brute, brute.stat_group(),
            sniper.mode(current.weapon)
        -- V1.0.36: mermi geldiginde DT yarim sarjdaydi (sunucuda donuyordun): faz ogrenmesine sayilmaz.
        entry.shot_frozen = recharge.frozen()

        local hurt = brute.hurt[e.userid]
        if hurt == nil or now < hurt or now - hurt >= K.MISS_WINDOW then
            pending_misses[#pending_misses + 1] = {
                userid = e.userid, time = now, state = current.state, stage = shot_stage, name = player_name(shooter),
                aa = aa_status(), exploit = exploit_status(), weapon = weapon_label(), attacker = attacker_info(shooter),
                applied = current.brute, group = brute.stat_group(), sniper = sniper.mode(current.weapon),
                frozen = entry.shot_frozen, enemy_weapon = weapon_class(shooter),
                -- V1.0.51: mermi anindaki hizin ve egilme (iska satiri sonra yazilir).
                move = (" | v%d duck%d"):format(round(speed2d(lp)), round((finite(prop(lp, "m_flDuckAmount")) and prop(lp, "m_flDuckAmount") or 0) * 100))
                    .. own.aa.text(lp),
            }
        end

        if not on(menu.anti_brute) then
            return
        end
        entry.stage = brute.next(shot_stage, false)
        entry.time = now
        brute.recent = key
        if on(menu.brute_log) then
            print(("[%s] anti-brute: %s faz %d"):format(SCRIPT, player_name(shooter), entry.stage))
        end
    end))
end

-- Round ozeti: round boyunca sana gelen mermiler durum, faz, exploit ve gorus basina sayilir.
own.count = function(state, stage, head, unseen)
    local r = own.round or { hits = 0, head = 0, states = {}, order = {}, phases = {}, exploits = {}, unseen = 0 }
    own.round = r
    r.hits = r.hits + 1
    r.head = r.head + (head and 1 or 0)
    r.unseen = r.unseen + (unseen and 1 or 0)
    local st = r.states[state]
    if st == nil then
        st = { hits = 0, head = 0 }
        r.states[state], r.order[#r.order + 1] = st, state
    end
    st.hits, st.head = st.hits + 1, st.head + (head and 1 or 0)
    if head then
        r.phases[stage] = (r.phases[stage] or 0) + 1
    end
    -- Safe recharge DT'yi gecici kapattiysa o an yine DT sayilir.
    local kind = fd_on() and "FD" or ((dt_on() or recharge.held) and "DT") or (hs_on() and "HS") or "yok"
    r.exploits[kind] = (r.exploits[kind] or 0) + 1
end

own.summary = function()
    local r = own.round
    own.round = nil
    if r == nil or not on(menu.hit_log) then
        return
    end
    local states = {}
    for _, state in ipairs(r.order) do
        local st = r.states[state]
        states[#states + 1] = ("%s %d/%d"):format(state, st.head, st.hits)
    end
    local phases = {}
    for phase = 0, #BRUTE_PHASES do
        if r.phases[phase] ~= nil then
            phases[#phases + 1] = ("%d:%d"):format(phase, r.phases[phase])
        end
    end
    local exploits = {}
    for _, kind in ipairs({ "DT", "HS", "FD", "yok" }) do
        if r.exploits[kind] ~= nil then
            exploits[#exploits + 1] = ("%s %d"):format(kind, r.exploits[kind])
        end
    end
    print(("[%s] round ozeti: %d mermi, %d kafa | %s | kafa fazlari %s | %s | gormedi %d"):format(SCRIPT, r.hits, r.head,
        table.concat(states, ", "), #phases > 0 and table.concat(phases, " ") or "-", table.concat(exploits, ", "), r.unseen))
end

-- Round sonu senin atislarin: mermi, isabet, temiz / lag'li atislarin isabeti ve iska sebepleri.
own.shot_summary = function()
    local r = own.shots_round
    own.shots_round = nil
    if r == nil or not on(menu.shot_log) then
        return
    end
    local reasons = {}
    for reason, n in pairs(r.misses) do
        reasons[#reasons + 1] = { reason = tostring(reason), n = n }
    end
    table.sort(reasons, function(a, b)
        if a.n ~= b.n then
            return a.n > b.n
        end
        return a.reason < b.reason
    end)
    local parts = {}
    for _, item in ipairs(reasons) do
        parts[#parts + 1] = ("%s %d"):format(item.reason, item.n)
    end
    print(("[%s] atis ozeti: %d mermi, %d isabet | temiz %d/%d, lag %d/%d | iska: %s"):format(SCRIPT, r.shots, r.hits,
        r.clean_hits, r.clean, r.lag_hits, r.lag, #parts > 0 and table.concat(parts, ", ") or "yok"))
end

listen("player_hurt", protect("player_hurt", function(e)
    if not on(menu.enabled) then
        return
    end
    local lp = local_player()
    local hurt_index = userid_index(e.userid)
    -- Senin verdigin hasar: "?" iskasinda sunucudaki isabet sayaci arttiysa hasar baska oyuncuya mi gitti.
    if lp ~= nil and hurt_index ~= nil and hurt_index ~= lp and userid_index(e.attacker) == lp then
        own.dealt = { time = realtime(), victim = hurt_index }
        own.dealt_n = (own.dealt_n or 0) + 1
    end
    if lp == nil or hurt_index ~= lp then
        return
    end
    local attacker = userid_index(e.attacker)
    if attacker == nil or attacker == lp or not is_enemy(attacker) then
        return
    end
    if NON_BULLET_DAMAGE[tostring(e.weapon)] then
        return
    end

    local now = realtime()
    brute.hurt[e.attacker] = now
    teleport.hurt(now)
    -- Fake duck'tayken sniper mermisi: fake duck korumasi bir sure birakir (bkz. update_fd_guard).
    if fd_on() and (e.weapon == "ssg08" or e.weapon == "awp") then
        own.fd_hit = { attacker = attacker, time = now, name = player_name(attacker) }
    end
    ai_peek.hurt(e.hitgroup, e.dmg_health, player_name(attacker))
    for i = #pending_misses, 1, -1 do
        if pending_misses[i].userid == e.attacker then
            table.remove(pending_misses, i)
        end
    end

    -- Vuruldugumuz faz: mermi geldiginde gercekten uygulanan faz (AA'nin dondugu dusmaninki).
    local _, enemy = brute_entry(attacker, "u" .. tostring(e.attacker))
    local phase, grp_name, shot_sniper = nil, nil, sniper.mode(current.weapon)
    local frozen, matched
    if enemy.shot_stage ~= nil and enemy.last ~= nil and now >= enemy.last and now - enemy.last < K.MISS_WINDOW then
        matched = true
        phase, grp_name, shot_sniper, frozen = enemy.shot_applied, enemy.shot_group, enemy.shot_sniper, enemy.shot_frozen
    else
        phase = on(menu.anti_brute) and threat_stage(current.phase_group) or 0
        grp_name = brute.stat_group()
        frozen = recharge.frozen()
    end
    local weapon = tostring(e.weapon or "?")
    local melee = weapon:find("knife", 1, true) ~= nil or weapon == "bayonet" or weapon == "taser"
    -- V1.0.36: yarim sarjda (donukken) yenen kafa fazin hatasi degil: kalici taban ve faz istatistigi degismez
    -- (sira yine ilerler). Bu mermiler kafa kayitlarinin yarisiydi ve fazlari yanlis "kotu" gosteriyordu.
    -- V1.0.45: taban ogrenmesi yine kosulsuz (V1.0.33 gibi; atistan hemen sonra seni oldurenler de tabani tasir); sira
    -- rastgele (ogrenen bir anti-resolver "bir sonraki faz"i tahmin edemesin). Faz istatistigi yarim sarjsiz kalir.
    -- V1.0.57: roll uygulanirken kafa yendiyse roll tarafi ters cevrilir.
    if e.hitgroup == 1 and not melee and current.roll ~= nil and current.roll ~= 0 then
        current.roll_flip = not current.roll_flip
        if on(menu.hit_log) then
            print(("[%s] roll: kafa yendi (roll %+d) -> roll tarafi ters"):format(SCRIPT, round(current.roll)))
        end
    end
    if e.hitgroup == 1 and not melee and on(menu.anti_brute) and not brute.unlearned[current.state] then
        enemy.base, enemy.learned = brute.next(phase, true), true
    end
    -- V1.0.52: kafa yakinindaki mermi govdeye gelince de faz istatistigine "kafa degil" mermi olarak girer
    -- (eskiden govde isabeti hic sayilmiyordu: oran kafa / (kafa + iska) ~%44-50, mermi basina %22-28; ortalama fazlar
    -- "kotu" isaretleniyordu). Bir mermi bir kez sayilir (DT'nin ikinci mermisi / sacma ayni darbeye).
    if not melee and not frozen then
        if e.hitgroup == 1 then
            record_phase(grp_name, phase, true)
            if matched then
                enemy.shot_counted = true
            end
        elseif matched and not enemy.shot_counted and e.hitgroup ~= 0 then
            enemy.shot_counted = true
            record_phase(grp_name, phase, false)
        end
    end
    -- Sniper exploit: govde isabeti de mermi sayilir, kafa degil (V1.0.15; oyun logu: DT'de yenen 33 isabetin
    -- 17'si govde, HS'de 21'in hepsi kafa; govde sayilmayinca HS daha iyi gorunup 30 dk DT / defensive kapali kaldi).
    if not melee then
        sniper.record(shot_sniper, e.hitgroup == 1)
    end

    local info = attacker_info(attacker)
    if not melee then
        -- V1.0.81: deney motoru (AFK mermisi sayilmaz). V1.0.88: govde isabeti sabit 0.5 degil gercek can kaybi
        -- (hasar / 100): bacaga 18 ile mideye 92 ayni sayiliyordu ve egilme gibi "isabet daha az aciyor" farklarini
        -- kucuk gosteriyordu (V1.0.87 logu: kaba olcu 0.46 / 0.44, gercek hasar 37 / 32). Kafa hep 1 (oldurucu; canin
        -- azken dusuk yazilan hasar yaniltmasin).
        local dmg_x = tonumber(e.dmg_health)
        K.xp.bullet(e.hitgroup == 1 and 1 or max(0.05, min(1, (dmg_x ~= nil and dmg_x or 50) / 100)), current.state)
        local entry = stat_for(current.state)
        entry.hits = entry.hits + 1
        if e.hitgroup == 1 then
            entry.head = entry.head + 1
        end
        own.count(current.state, phase, e.hitgroup == 1, info:find("gormedi", 1, true) ~= nil)
    end
    if on(menu.hit_log) then
        local lp_now = local_player()
        local duck = lp_now ~= nil and prop(lp_now, "m_flDuckAmount") or nil
        -- V1.0.81: AFK'dayken yenen mermi isaretlenir (analizde ve deneylerde sayilmaz).
        print(("[%s] vuruldun: %s -%d %s | %s | faz %d | %s | %s | %s | %s (%s) | v%d duck%d%s%s"):format(
            SCRIPT, HITGROUPS[e.hitgroup] or "?", tonumber(e.dmg_health) or 0, weapon,
            current.state, phase, aa_status(), exploit_status(), weapon_label(), player_name(attacker), info,
            lp_now ~= nil and round(speed2d(lp_now)) or 0, round((finite(duck) and duck or 0) * 100),
            lp_now ~= nil and own.aa.text(lp_now) or "", afk.on and " | AFK" or ""))
    end
end))

listen("weapon_fire", protect("weapon_fire", function(e)
    local lp = local_player()
    if lp ~= nil and userid_index(e.userid) == lp then
        own.last_shot = realtime()
    end
end))

-- V1.0.104: olunce yarim kalan geri cekilme hemen kapatilir (ezilen quick stop / slow motion ayarlari geri gelir).
-- Olum ve dogus konum gecmisini de keser (eski yerdeki noktalara donulmez).
listen("player_death", protect("geri cekilme death", function(e)
    local lp = local_player()
    if lp ~= nil and userid_index(e.userid) == lp then
        K.retreat.clear("oldun", nil)
        K.retreat.hist_cut, K.retreat.hit = realtime(), nil
    end
end))
listen("player_spawn", protect("geri cekilme spawn", function(e)
    local lp = local_player()
    if lp ~= nil and userid_index(e.userid) == lp then
        K.retreat.clear("yeniden dogdun", nil)
        K.retreat.hist_cut, K.retreat.hit = realtime(), nil
    end
end))
-- V1.0.107: oldurmeyen mermi yedin (bicak / zeus / bomba degil): "vuruldun" tetikleyicisi bir sonraki tick'te
-- own.aa.retreat'te degerlendirilir.
listen("player_hurt", protect("geri cekilme hurt", function(e)
    local lp = local_player()
    if lp == nil or userid_index(e.userid) ~= lp then
        return
    end
    local attacker = userid_index(e.attacker)
    local weapon = tostring(e.weapon or "?")
    if attacker == nil or attacker == lp or not is_enemy(attacker) or NON_BULLET_DAMAGE[weapon]
        or weapon:find("knife", 1, true) ~= nil or weapon == "bayonet" or weapon == "taser" then
        return
    end
    local left = tonumber(e.health)
    if left ~= nil and left <= 0 then
        return
    end
    K.retreat.hit = { at = realtime(), attacker = attacker, weapon = weapon }
end))

-- Atis loglari ve sonuclari (aim_fire / aim_hit / aim_miss).
do
local function event_number(e, name)
    local ok, value = pcall(function() return e[name] end)
    if ok and finite(value) then
        return value
    end
    return nil
end

-- Dusmanin ates anindaki AA deseni: "AA jitter 80", "AA spin", "AA statik" ya da "AA ?"; defensive ve LC
-- kirma varsa eklenir.
local function profile_text(profile)
    if profile == nil then
        return "AA ?"
    end
    local pattern = profile.pattern
    local parts = { (pattern == "jitter" and ("AA jitter %d"):format(round(profile.jitter or 0)))
        or (pattern == "xway" and "AA x-way") or (pattern == "random" and "AA random")
        or (pattern == "spin" and "AA spin") or (pattern == "static" and "AA statik") or "AA ?" }
    if profile.defensive_now then
        parts[#parts + 1] = "def (sahte kayit)"
    elseif profile.defensive then
        parts[#parts + 1] = "def"
    end
    if profile.lc then
        parts[#parts + 1] = "LC"
    end
    return table.concat(parts, ", ")
end

-- Ates anindaki safe point / body aim (oyuncu listesi + rage ayari), log icin.
local function safe_label(target)
    if get("force_safe") == true or (target ~= nil and plist_get(target, PL.SAFE) == "On") then
        return "Force"
    end
    if get("prefer_safe") == true then
        return "Prefer"
    end
    return "Default"
end

local function body_label(target)
    if get("force_body") == true then
        return "Force"
    end
    local value = target ~= nil and plist_get(target, PL.BODY) or nil
    if value == "Force" then
        return "Force"
    elseif value == "On" then
        return "Prefer"
    elseif value == "Off" then
        return "Off"
    end
    return "Default"
end

local function shot_line(e, shot, target, reason)
    local name = target ~= nil and player_name(target) or "?"
    local state = shot ~= nil and shot.state or (target ~= nil and enemy_state(target)) or "?"
    local health = shot ~= nil and shot.health or nil
    local wanted = shot ~= nil and shot.hitgroup or nil
    local wanted_damage = shot ~= nil and shot.damage or 0
    local aimed = wanted ~= nil and ("hedef %s %d"):format(HITGROUPS[wanted] or "?", round(wanted_damage)) or "hedef ?"
    local result
    if reason == nil then
        result = ("isabet %s -%d"):format(HITGROUPS[event_number(e, "hitgroup") or -1] or "?",
            round(event_number(e, "damage") or 0))
    else
        result = "iska " .. tostring(reason):sub(1, 32)
    end
    local safe = shot ~= nil and shot.safe or safe_label(target)
    local body = shot ~= nil and shot.body or body_label(target)
    local min_damage = shot ~= nil and shot.md or active_min_damage()
    local backtrack = shot ~= nil and shot.backtrack or nil
    local hitchance = shot ~= nil and shot.hitchance or event_number(e, "hit_chance")
    local profile = shot ~= nil and shot.profile or enemy_watch.profile(target)
    local hyp = (shot ~= nil and shot.hyp_candidate ~= nil and shot.hyp_candidate > 0)
        and (" | BY %d%s%s"):format(shot.hyp_yaw or 0, DEG, (shot.hyp_side ~= nil and shot.hyp_side ~= "open")
            and (" (%s %s)"):format(shot.hyp_kind == "lby" and "lby" or "duvar", shot.hyp_side) or "")
        or (shot ~= nil and shot.streak_yaw ~= nil and (" | BY %d%s"):format(shot.streak_yaw, DEG)) or ""
    if shot ~= nil and shot.res_arm ~= nil and on(menu.own_res) then
        hyp = (" | res %s"):format(shot.res_arm) .. hyp
    end
    if shot ~= nil and shot.wait_why ~= nil then
        hyp = hyp .. (shot.wait_why:find("tick beklendi", 1, true) and " | bekleme: " or " | bekleme yok: ") .. shot.wait_why
    end
    if shot ~= nil and shot.relaxed then
        hyp = hyp .. " | kafa kurali gevsek"
    end
    return ("[%s] atis: %s | %s | HP %s | %s | %s | SP %s | BA %s | MD %s | bt %s | hc %s | %s | %s%s"):format(SCRIPT, name,
        state, finite(health) and tostring(round(health)) or "?", aimed, result, tostring(safe), tostring(body),
        finite(min_damage) and tostring(round(min_damage)) or "?",
        backtrack ~= nil and ("%dt"):format(round(backtrack)) or "?",
        hitchance ~= nil and ("%d%%"):format(round(hitchance)) or "?",
        shot ~= nil and shot.weapon or weapon_label(), profile_text(profile), hyp)
end

listen("aim_fire", protect("aim_fire", function(e)
    local target = finite(e.target) and e.target or nil
    if target == nil then
        return
    end
    local now = realtime()
    resolver.aim_target, resolver.aim_time = target, now
    exposure.duel = { index = target, time = now }
    -- V1.0.108: siperli govde kurali canliyken atilan oldurmeyen atis: ardindan sipere donus zorunlu (bkz. K.cover,
    -- K.retreat.trigger). Aimbot'un tahmini hasari hedefi olduruyorsa (kafa cikti) normal akis.
    local cover_age = now - K.cover.live_at
    if cover_age >= 0 and cover_age <= K.COVER.live then
        local hp, predicted = prop(target, "m_iHealth"), event_number(e, "damage")
        if not (finite(hp) and predicted ~= nil and predicted >= hp) then
            K.cover.shot = now
        end
    end
    for id, shot in pairs(resolver.shots) do
        if now < shot.time or now - shot.time > K.SHOT_MEMORY then
            resolver.shots[id] = nil
        end
    end
    local state = enemy_state(target)
    ai_peek.fired(e.id, target)
    clean_shot.fired(target)
    -- Atis anindaki kendi lag'imiz: TP / DEF / LC / FD.
    local since_tp = now - teleport.last
    local lag = (since_tp >= 0 and since_tp <= resolver.tp_window and "TP") or (current.forced and "DEF")
        or (current.lc and "LC") or (fd_on() and "FD") or nil
    if e.id ~= nil then
        local key = player_id(target)
        local h = hypothesis.get(key, state, false)
        -- Aday ancak ates aninda oyuncu listesinde gercekten yaziliysa o atis adaya sayilir (Correction
        -- kapali ya da senin Force body yaw'in varken aday uygulanmaz; NYKLE Resolver 2.5'teki kontrol).
        local hyp_yaw = h ~= nil and h.candidate > 0 and hypothesis.yaw(hypothesis.actual(h.candidate, h.side)) or nil
        if hyp_yaw ~= nil and not (plist_get(target, PL.FORCE) == true and plist_get(target, PL.VALUE) == hyp_yaw) then
            hyp_yaw = nil
        end
        local lp = local_player()
        -- Kendi resolver kolu (V1.0.29): aci bizimse kolun adi, brute ise "brute", GS'ye birakildiysa "gs".
        local res_arm = "gs"
        if hyp_yaw ~= nil then
            res_arm = h.own_arm or "brute"
            local pe = key ~= nil and resolver.players[key] or nil
            if pe ~= nil and pe.own ~= nil and pe.own.arm == res_arm then
                pe.own.fired = true
            end
        end
        local prof_now = enemy_watch.profile(target)
        local streak_yaw = hyp_yaw == nil and on(menu.hypotheses) and resolver.streak.yaw(key, prof_now ~= nil and prof_now.pattern or nil, target) or nil
        if streak_yaw ~= nil and not (plist_get(target, PL.FORCE) == true and plist_get(target, PL.VALUE) == streak_yaw) then
            streak_yaw = nil
        end
        if streak_yaw ~= nil then
            res_arm = "seri"
        end
        resolver.shots[e.id] = { target = target, state = state, time = now, safe = safe_label(target), body = body_label(target),
            res_arm = res_arm,
            md = active_min_damage(), health = prop(target, "m_iHealth"),
            weapon = weapon_label() .. (lag ~= nil and " " .. lag or (current.clean and " temiz" or "")), lag = lag,
            profile = enemy_watch.profile(target), hitgroup = event_number(e, "hitgroup"),
            damage = event_number(e, "damage"), hitchance = event_number(e, "hit_chance"),
            backtrack = event_number(e, "backtrack"), teleported = e.teleported == true,
            extrapolated = e.extrapolated == true, interpolated = e.interpolated == true,
            high_priority = e.high_priority == true,
            total_hits = lp ~= nil and prop(lp, "m_totalHitsOnServer") or nil, dealt_n = own.dealt_n or 0,
            exploit = not fd_on() and ((dt_on() and "dt") or (hs_on() and "hs")) or nil,
            hyp_key = key, hyp_candidate = hyp_yaw ~= nil and h.candidate or 0, hyp_yaw = hyp_yaw, streak_yaw = streak_yaw, side_on = resolver.streak.side_on(target),
            -- V1.0.68: ates aninda hedef yerde mi / duruyor mu (extended sayaci, sabit hedefin sahte kaydi).
            ground = on_ground(target), still = on_ground(target) and speed2d(target) < 5,
            -- V1.0.79: kafa saklayan sayaci sadece sniper atislarini sayar.
            sniper = SNIPERS[current.weapon] == true and current.weapon ~= "Revolver",
            hyp_slot = h ~= nil and h.seeded or nil,
            -- V1.0.50: ates anindaki canli taraf (brute acisi duvar tarafina gore aynalanir; log icin).
            hyp_side = hyp_yaw ~= nil and h.side or nil, hyp_kind = hyp_yaw ~= nil and h.kind or nil,
            -- V1.0.51: "ogrenildi" gevsemesi bu hedefe acik mi (scout / AWP kafa kurali yerine senin MD'n).
            relaxed = (on(menu.head_only) and SNIPERS[current.weapon] and current.weapon ~= "Revolver"
                and resolver.head_relaxed(target)) or nil }
        -- V1.0.47: sahte kayda giden atista gercek kayit beklemesi neden yoktu (ates aninda).
        local shot = resolver.shots[e.id]
        -- V1.0.79: kafa saklayan rakibe atilan sniper atislari (her 4. atis kafa denemesi).
        local hraw, hd = resolver.hider.raw(key)
        if hraw and shot.sniper then
            hd.b = floor(hd.b or 0) + 1
        end
        if shot.profile ~= nil and shot.profile.defensive_now then
            local w = resolver.wait.enemies[target]
            shot.wait_why = not resolver.wait.enabled and "kapali" or (w ~= nil and w.why) or "?"
        end
    end
    local stall = resolver.stalls[target]
    if stall ~= nil then
        stall.visible = 0
    end
    local body = resolver.body_stalls[target]
    if body ~= nil then
        body.visible, body.relaxed = 0, false
    end
    -- V1.0.55: dusuk can Force'u da atis gelince sayaci sifirlar (ates ederken 0.5 sn'de birakiliyordu).
    local low = resolver.low and resolver.low[target]
    if low ~= nil then
        low.visible, low.last = 0, realtime()
    end
end))

-- Atis sonucu (GameSense aim_hit / aim_miss). reason nil = isabet; "?" -> "correction" (resolver) ya da
-- sunucudaki isabet sayisi degistiyse "damage rejection" (angelwings'in yontemi).
local function aim_result(e, reason)
    if not on(menu.enabled) then
        return
    end
    local shot = e.id ~= nil and resolver.shots[e.id] or nil
    if shot ~= nil then
        resolver.shots[e.id] = nil
    end
    -- V1.0.10: hedef asagidaki "baska oyuncuya isabet" karsilastirmasindan once okunur (V1.0.8-1.0.9'da
    -- sonra tanimliydi; karsilastirma bos degere yapiliyordu ve hedefin kendi hasari da "baska oyuncu" sayiliyordu).
    local target = finite(e.target) and e.target or nil
    if reason == "?" then
        reason = "correction"
        local lp = local_player()
        local total = lp ~= nil and prop(lp, "m_totalHitsOnServer") or nil
        -- V1.0.55: sayactaki artis bu atistan sonra verilen hasarlarla (DT'nin ilk mermisi gibi) aciklaniyorsa iska
        -- yine resolver'in (eskiden DT ciftinin ikinci mermisinin resolver iskasi "damage rejection" yaziliyordu).
        local explained = (own.dealt_n or 0) - (shot ~= nil and shot.dealt_n or 0)
        if shot ~= nil and finite(shot.total_hits) and finite(total) and total ~= shot.total_hits
            and total - shot.total_hits > explained then
            -- Sayac artti: mermi sunucuda birine isabet etti. O sirada baska bir oyuncu senden hasar aldiysa
            -- isabet ona gitti; almadiysa sunucu hasari reddetti.
            local dealt = own.dealt
            if dealt ~= nil and dealt.time >= shot.time and dealt.victim ~= target then
                reason = "baska oyuncuya isabet"
            else
                reason = "damage rejection"
            end
        end
    end
    local result, excluded
    aim_stats.shots = aim_stats.shots + 1
    -- V1.0.10 logu: nisan alinan oyuncu iskalandi, mermi arkadaki baska bir dusmana isabet etti (GameSense
    -- aim_hit'te vurulan oyuncuyu verir). Kimsenin resolver'ina / hipotezine sayilmaz.
    local stray = reason == nil and shot ~= nil and shot.target ~= nil and target ~= nil and shot.target ~= target
    if reason == nil then
        aim_stats.hits = aim_stats.hits + 1
        -- Kafaya nisan alinip baska yere isabet: resolver'a isabet sayilmaz, seviyeyi dusurmez.
        local wanted = shot ~= nil and shot.hitgroup or nil
        local hit = event_number(e, "hitgroup")
        if stray then
            result, excluded = nil, ("mermi baska oyuncuya gitti (nisan: %s)"):format(player_name(shot.target))
        elseif (wanted == 1 or wanted == 8) and hit ~= nil and hit ~= 1 and hit ~= 8 then
            result = nil
        else
            result = "h"
        end
    elseif reason == "correction" then
        -- Bu iska resolver'in hatasi degil, ogrenilmez: ates aninda dusman LC kiriyordu ya da kayit defensive
        -- (sahte) kaydiydi (bizim takibimiz), ya da GameSense kaydin yerini tahmin etmisti (aim_fire'daki
        -- teleport / extrapolation bayraklari; NYKLE Resolver 2.5 de bunlari saymaz).
        local profile = shot ~= nil and shot.profile or nil
        -- V1.0.68 (kisi bazli analiz): duran hedefin sahte kaydinda correction orani %25, genel %27 ile ayni; sahte kayit
        -- istisnasi sadece hedef hareketli / havadayken (duran hedefte seri / extended hic ilerleyemiyordu).
        excluded = (profile ~= nil and profile.lc and "LC")
            or (profile ~= nil and profile.defensive_now and not (shot ~= nil and shot.still) and "sahte kayit")
            or (shot ~= nil and shot.teleported and "teleport") or (shot ~= nil and shot.extrapolated and "extrapolation")
            or nil
        if excluded ~= nil then
            aim_stats.other = aim_stats.other + 1
        else
            aim_stats.correction = aim_stats.correction + 1
            result = "c"
        end
    elseif reason == "spread" then
        aim_stats.spread = aim_stats.spread + 1
    else
        aim_stats.other = aim_stats.other + 1
    end
    if on(menu.shot_log) then
        print(shot_line(e, shot, target, reason) .. (excluded ~= nil and (" | resolver'a sayilmadi: " .. excluded) or ""))
    end
    -- Detayli log: ates anindaki konum / kayit / aimbot bayraklari (bkz. nlog.fire_info).
    if shot ~= nil and shot.dbg ~= nil then
        print(shot.dbg .. " | sonuc " .. (reason == nil and ("isabet %s"):format(HITGROUPS[event_number(e, "hitgroup") or -1] or "?")
            or tostring(reason)))
    end
    ai_peek.result(e.id, reason, event_number(e, "hitgroup"), event_number(e, "damage"),
        target ~= nil and player_name(target) or nil)
    -- Hipotez: kafa isabeti adayi tutar, resolver iskasi sonrakine gecirir.
    if not stray then
        hypothesis.result(shot, target, reason == nil and event_number(e, "hitgroup") == 1, result == "c")
        -- V1.0.34: kafaya nisan alinip gogse giden isabet kolun basarisi degil (v33b 18:33:58 "hedef head 288 |
        -- isabet chest -72 | res gs"); resolver penceresiyle ayni kural.
        hypothesis.own.result(shot, target, reason == nil and event_number(e, "hitgroup") == 1, result == "c")
        if shot ~= nil then shot.hit_any = reason == nil end
        resolver.streak.result(shot, reason == nil and event_number(e, "hitgroup") == 1, result == "c")
        if on(menu.hider_body) then
            resolver.hider.count(shot, target, reason == nil and event_number(e, "hitgroup") == 1, result, reason == nil)
        end
    end
    -- Kendi lag'imiz sirasinda sunucuda gecmeyen / kayan atislar: ayni turden ikincisinde o lag 10 sn durur.
    local lag = shot ~= nil and shot.lag or nil
    -- Lag yokken exploit'li (HS / DT) atisin sonucu exploit'e yazilir (bkz. sniper.reject; V1.0.19'dan beri
    -- reddedilmeyenler de: son 4 atis).
    if lag == nil and shot ~= nil and shot.exploit ~= nil and reason ~= "death" and reason ~= "player death" then
        sniper.reject(shot.exploit, reason, shot.target or target)
    end
    if (reason == "unregistered shot" or reason == "damage rejection" or reason == "prediction error")
        and lag ~= nil and resolver.unreg[lag] ~= nil then
        local now = realtime()
        local list = {}
        for _, t in ipairs(resolver.unreg[lag]) do
            if now >= t and now - t <= resolver.unreg_window then
                list[#list + 1] = t
            end
        end
        list[#list + 1] = now
        resolver.unreg[lag] = list
        if #list >= 2 then
            resolver.unreg[lag], resolver.pause[lag] = {}, now + resolver.unreg_pause
            if on(menu.shot_log) then
                local names = resolver.lag_names[lag]
                print(("[%s] %s %d sn durduruldu: %s sirasinda %d atis bozuk gitti (son: %s)"):format(SCRIPT,
                    names[1], resolver.unreg_pause, names[2], #list, reason))
            end
        end
    end
    local counted = reason ~= "death" and reason ~= "player death"
    if counted and shot ~= nil then
        local hit = reason == nil and 1 or 0
        if lag ~= nil then
            aim_stats.lag_shots, aim_stats.lag_hits = aim_stats.lag_shots + 1, aim_stats.lag_hits + hit
        else
            aim_stats.clean_shots, aim_stats.clean_hits = aim_stats.clean_shots + 1, aim_stats.clean_hits + hit
        end
    end
    if counted then
        local r = own.shots_round or { shots = 0, hits = 0, clean = 0, clean_hits = 0, lag = 0, lag_hits = 0,
            misses = {} }
        own.shots_round = r
        r.shots = r.shots + 1
        if reason == nil then
            r.hits = r.hits + 1
        else
            r.misses[reason] = (r.misses[reason] or 0) + 1
        end
        if shot ~= nil then
            local hit = reason == nil and 1 or 0
            if lag ~= nil then
                r.lag, r.lag_hits = r.lag + 1, r.lag_hits + hit
            else
                r.clean, r.clean_hits = r.clean + 1, r.clean_hits + hit
            end
        end
        aim_stats.rated = aim_stats.rated + 1
        if reason == "spread" then
            aim_stats.rated_spread = aim_stats.rated_spread + 1
        elseif reason ~= nil and result == nil then
            aim_stats.rated_other = aim_stats.rated_other + 1
        end
    end
    local entry = target ~= nil and resolver_entry(target) or nil
    if entry ~= nil and counted then
        entry.shots = (entry.shots or 0) + 1
        if reason == "spread" then
            entry.spread = (entry.spread or 0) + 1
        elseif reason ~= nil and result == nil then
            entry.other = (entry.other or 0) + 1
        end
    end
    if result == nil or entry == nil or not on(menu.resolver) then
        return
    end
    local enemy = shot ~= nil and shot.state or enemy_state(target)
    local before = entry_level(entry, enemy)
    if result == "h" then
        entry.hits = (entry.hits or 0) + 1
    else
        entry.misses = (entry.misses or 0) + 1
    end
    window_push(entry.results, result)
    entry.states[enemy] = entry.states[enemy] or {}
    window_push(entry.states[enemy], result)
    -- Bu oturumdaki iska: o durumda Force'a (seviye 2) izin verir (bkz. entry_level).
    if result == "c" then
        entry.fresh = entry.fresh or {}
        entry.fresh[enemy] = true
    end
    persist.dirty = true
    local level = entry_level(entry, enemy)
    local stall = resolver.stalls[target]
    if stall ~= nil and stall.state == enemy then
        resolver.stalls[target] = nil
    end
    if on(menu.resolver_log) and level ~= before then
        local what = result == "c" and "iska (correction)"
            or ("isabet %s -%d"):format(HITGROUPS[event_number(e, "hitgroup")] or "?", tonumber(event_number(e, "damage")) or 0)
        -- V1.0.48: scout / AWP'de "Head unless body kills" acikken resolver.cap (~3331) Force'u 1'e indirir; log
        -- uygulanani yazsin (v47'de "safe points Force" yazip atis Prefer gidiyordu). cap'in body_open yarisi
        -- (iz atar) burada bilerek yok; cap degisirse burasi da degismeli.
        local applied = (level > 1 and on(menu.head_only) and SNIPERS[current.weapon]
            and current.weapon ~= "Revolver") and 1 or level
        print(("[%s] resolver: %s %s %s | seviye %d -> safe points %s%s"):format(
            SCRIPT, entry.name, enemy, what, level, SAFE_POINT_LEVELS[applied],
            applied ~= level and " (sniper kafa kurali: Prefer uygulanir)" or ""))
    end
end

listen("aim_hit", protect("aim_hit", function(e)
    aim_result(e, nil)
end))

listen("aim_miss", protect("aim_miss", function(e)
    aim_result(e, tostring(e.reason or "?"))
end))

end

-- Round / olum sonrasi aktif fazlar biter, ogrenilen kalici fazlar kalir.
local function reset_brute()
    for _, entry in pairs(brute.enemies) do
        entry.stage, entry.time, entry.last, entry.shot_stage = 0, 0, nil, nil
    end
    brute.recent, brute.hurt = nil, {}
end

-- Kalici hafiza (GameSense database): Steam ID'si olan oyuncularin kalici anti-brute fazi ve resolver
-- sonuclari, faz istatistikleri ve sniper verisi. Script yuklenirken bir kez okunur; round basinda en
-- fazla dakikada bir, harita degisirken ve script kapanirken yazilir. Body yaw hipotezleri oturumluk.
local function steam_key(key)
    return type(key) == "string" and key:sub(1, 2) == "s:"
end

persist.save = function(force)
    local now = realtime()
    if not persist.dirty or (not force and now >= persist.saved and now - persist.saved < persist.every) then
        return
    end
    -- V1.0.64 (denetim: hafiza 64'te dolu, yuklemede kim atilacagi tablo sirasina kalmisti): her kayit son goruldugu
    -- oturumu tasir; yukleme en yeniden eskiye gider, oturum icinde de en eski hatirlanan once atilir.
    local function last_of(entry)
        return (entry.seen or 0) > 0 and persist.session or entry.mem_last or 0
    end
    local data = { version = 1, phase_v = brute.phase_v, brute = {}, resolver = {}, phase_groups = {}, session = persist.session,
        sniper = { v = 2, hs = { shots = sniper.stats.hs.shots, hits = sniper.stats.hs.hits },
            dt = { shots = sniper.stats.dt.shots, hits = sniper.stats.dt.hits } },
        own_res = { v = 1, arms = {} } }
    for arm, stat in pairs(hypothesis.own.stats) do
        data.own_res.arms[arm] = { shots = stat.shots, hits = stat.hits }
    end
    for key, entry in pairs(brute.enemies) do
        if steam_key(key) and entry.learned then
            data.brute[key] = { base = entry.base, name = entry.name, last = last_of(entry) }
        end
    end
    for _, grp_name in ipairs(brute.groups) do
        local list = {}
        for phase = 0, #BRUTE_PHASES do
            local stat = brute.phases[grp_name][phase]
            list[phase + 1] = { shots = stat.shots, hits = stat.hits }
        end
        data.phase_groups[grp_name] = list
    end
    local function copy(list)
        local out = {}
        for i, v in ipairs(list) do
            out[i] = v
        end
        return out
    end
    for key, entry in pairs(resolver.players) do
        local p = entry.profile
        local has_profile = p ~= nil and p.n >= 1
        if steam_key(key) and (#entry.results > 0 or has_profile or entry.angles ~= nil or entry.arms ~= nil) then
            local states = {}
            for state, list in pairs(entry.states) do
                states[state] = copy(list)
            end
            local arms
            if entry.arms ~= nil then
                arms = {}
                for arm, stat in pairs(entry.arms) do
                    arms[arm] = { shots = stat.shots, hits = stat.hits }
                end
            end
            local angles
            if entry.angles ~= nil then
                angles = {}
                for slot, list in pairs(entry.angles) do
                    angles[slot] = {}
                    for c, o in ipairs(list) do
                        angles[slot][c] = { o[1], o[2] }
                    end
                end
            end
            data.resolver[key] = { name = entry.name, last = last_of(entry), results = copy(entry.results), states = states,
                hits = entry.hits, misses = entry.misses, angles = angles, arms = arms,
                hider = entry.hider ~= nil and { n = entry.hider.n, h = entry.hider.h, b = entry.hider.b } or nil,
                profile = has_profile and { n = p.n, jitter = p.jitter, static = p.static, spin = p.spin,
                    xway = p.xway or 0, random = p.random or 0, def = p.def, fd = p.fd } or nil }
        end
    end
    persist.saved = now
    if type(database) == "table" and pcall(database.write, persist.key, data) then
        persist.dirty = false
    end
end

-- V1.0.64: kayitli tablonun anahtarlari son gorulme oturumuna gore (yeniden eskiye; esitlikte anahtar sirasi).
persist.order = function(tbl, plain)
    local keys = {}
    for key, e in pairs(tbl) do
        if plain or type(e) == "table" then
            keys[#keys + 1] = key
        end
    end
    local function last(k)
        local e = tbl[k]
        if plain then
            return tonumber(e) or 0
        end
        return tonumber(e.last) or 0
    end
    table.sort(keys, function(a, b)
        local la, lb = last(a), last(b)
        if la ~= lb then
            return la > lb
        end
        return tostring(a) < tostring(b)
    end)
    return keys
end

-- V1.0.64: yuklenecek oyuncular: brute ve resolver kayitlarinin birlesimi, son gorulme oturumuna gore en fazla 64.
persist.allowed = function(data)
    local best = {}
    for _, tbl in ipairs({ data.brute, data.resolver }) do
        if type(tbl) == "table" then
            for key, e in pairs(tbl) do
                if type(e) == "table" and steam_key(key) then
                    best[key] = max(best[key] or 0, tonumber(e.last) or 0)
                end
            end
        end
    end
    local keys = persist.order(best, true)
    local out = {}
    for i = 1, min(#keys, K.MEMORY_LIMIT) do
        out[keys[i]] = true
    end
    return out
end

-- Hatirlanan oyuncunun "seen" degeri: kac oturum once goruldu (eksi; memory_entry en kucugu atar). Hic gorulmediyse 0.
persist.age = function(e)
    local last = tonumber(e.last)
    if last == nil or last <= 0 then
        return -(persist.session or 1)
    end
    return min(0, last - (persist.session or 1))
end

-- Kalici kisi profili ve aci sonuclari (bozuk / eski veri atlanir).
persist.stored_profile = function(p)
    if type(p) ~= "table" then
        return nil
    end
    local out = {}
    for _, field in ipairs({ "n", "jitter", "static", "spin", "xway", "random", "def", "fd" }) do
        local v = p[field]
        if v == nil and (field == "xway" or field == "random") then
            v = 0
        end
        if not finite(v) or v < 0 or v > 1000 then
            return nil
        end
        out[field] = v
    end
    return out.n >= 1 and out or nil
end

persist.states = { "Standing", "Moving", "Slow walk", "Crouch", "Air", "Fakeduck" }

-- Kendi resolver kol sayimlari (V1.0.29): { kol = { shots, hits } }, bozuk / bilinmeyen kol atlanir.
persist.stored_arms = function(a, cap)
    if type(a) ~= "table" then
        return nil
    end
    local out, any = {}, false
    for _, arm in ipairs(hypothesis.own.arms) do
        local s = a[arm]
        if type(s) == "table" and finite(s.shots) and finite(s.hits) and s.hits >= 0 and s.hits <= s.shots
            and s.shots <= cap * 2 then
            out[arm], any = { shots = s.shots, hits = s.hits }, true
        end
    end
    return any and out or nil
end

persist.stored_angles = function(a)
    if type(a) ~= "table" then
        return nil
    end
    local states = {}
    for _, state in ipairs(persist.states) do
        states[state] = true
    end
    local patterns = { jitter = true, static = true, spin = true, xway = true, random = true, unknown = true }
    local walls = { side = true, lby = true, open = true }
    local out, any = {}, false
    for slot, list in pairs(a) do
        local state, pattern, wall = tostring(slot):match("^([^|]+)|(%a+)|(%a+)$")
        if state ~= nil and states[state] and patterns[pattern] and walls[wall] and type(list) == "table" then
            local clean = {}
            for c = 1, hypothesis.candidates do
                local o = list[c]
                local heads, misses = type(o) == "table" and o[1] or nil, type(o) == "table" and o[2] or nil
                if finite(heads) and finite(misses) and heads >= 0 and heads <= 20 and misses >= 0 and misses <= 40 then
                    clean[c] = { floor(heads), floor(misses) }
                else
                    clean[c] = { 0, 0 }
                end
            end
            out[slot], any = clean, true
        end
    end
    return any and out or nil
end

local function stored_window(list)
    local out = {}
    if type(list) == "table" then
        for i = max(1, #list - K.RESOLVER_WINDOW + 1), #list do
            if list[i] == "c" or list[i] == "h" then
                out[#out + 1] = list[i]
            end
        end
    end
    return out
end

persist.load = function()
    if type(database) ~= "table" then
        return 0
    end
    local ok, data = pcall(database.read, persist.key)
    if not ok or type(data) ~= "table" or data.version ~= 1 then
        return 0
    end
    persist.session = (finite(data.session) and data.session or 0) + 1
    -- V1.0.64 (inceleme): 64 kisilik sinir iki tablonun birlesimine, en yeni gorulenden baslayarak uygulanir.
    local allowed = persist.allowed(data)
    local players, count = {}, 0
    local function add(key)
        if not players[key] then
            players[key], count = true, count + 1
        end
    end
    if type(data.brute) == "table" then
        for _, key in ipairs(persist.order(data.brute)) do
            local e = data.brute[key]
            if allowed[key] and steam_key(key) and type(e) == "table" and finite(e.base)
                and e.base >= 0 and e.base <= #BRUTE_PHASES and e.base == floor(e.base) then
                brute.enemies[key] = { stage = 0, time = 0, base = e.base, learned = true, name = tostring(e.name or "?"),
                    seen = persist.age(e), mem_last = finite(e.last) and e.last or nil }
                add(key)
            end
        end
    end
    -- v2 (V1.0.15): govde isabetleri de sayiliyor; eski (govdesiz, HS'yi iyi gosteren) sayilar alinmaz.
    if type(data.sniper) == "table" and data.sniper.v == 2 then
        for _, mode in ipairs({ "hs", "dt" }) do
            local e = data.sniper[mode]
            if type(e) == "table" and finite(e.shots) and finite(e.hits)
                and e.hits >= 0 and e.hits <= e.shots and e.shots <= 1000 then
                sniper.stats[mode] = { shots = e.shots, hits = e.hits }
            end
        end
        sniper.choice = "dt"
        local choice, exploring = sniper.decide()
        sniper.choice = choice
        -- V1.0.17: hangi exploit'le baslandigi yuklemede gorunsun.
        if sniper.stats.hs.shots + sniper.stats.dt.shots > 0 and on(menu.hit_log) then
            local setting = menu.sniper_exploit:get()
            print(("[%s] sniper exploit (hafiza): %s%s%s"):format(SCRIPT, sniper.summary(),
                exploring and " (deneme: oteki hic denenmedi)" or "",
                setting ~= "Auto (learn)" and (" (ayar: %s, etkisiz)"):format(tostring(setting)) or ""))
        end
    end
    for _, grp_name in ipairs(brute.groups) do
        local groups = type(data.phase_groups) == "table" and data.phase_groups or nil
        local list = groups ~= nil and (groups[grp_name] or groups[brute.migrate[grp_name]]) or data.phases
        if type(list) == "table" then
            for phase = 0, #BRUTE_PHASES do
                local e = list[phase + 1]
                if type(e) == "table" and finite(e.shots) and finite(e.hits)
                    and e.hits >= 0 and e.hits <= e.shots and e.shots <= 1000 then
                    local shots, hits = e.shots, e.hits
                    -- V1.0.52: eski olcu (govde sayilmadan) mermi basina olcuye cevrilir ve agirligi "kotu" esiginin
                    -- altinda tutulur: eski veriden hicbir faz kotu isaretli gelmez, yeni mermiler karar verir.
                    if data.phase_v ~= brute.phase_v and shots > 0 then
                        local cap = min(shots, brute.bad_shots - 1)
                        hits, shots = hits * 0.55 * cap / shots, cap
                    end
                    brute.phases[grp_name][phase] = { shots = shots, hits = hits }
                end
            end
            brute.default[grp_name] = 0
            brute.default[grp_name] = brute_default(grp_name)
        end
    end
    if type(data.own_res) == "table" and data.own_res.v == 1 then
        local arms = persist.stored_arms(data.own_res.arms, hypothesis.own.cap_global)
        if arms ~= nil then
            for arm, s in pairs(arms) do
                hypothesis.own.stats[arm] = s
            end
        end
    end
    if type(data.resolver) == "table" then
        for _, key in ipairs(persist.order(data.resolver)) do
            local e = data.resolver[key]
            if allowed[key] and steam_key(key) and type(e) == "table" then
                local entry = { results = stored_window(e.results), states = {}, name = tostring(e.name or "?"),
                    seen = persist.age(e), mem_last = finite(e.last) and e.last or nil }
                for _, field in ipairs({ "hits", "misses" }) do
                    local n = e[field]
                    if finite(n) and n >= 0 and n <= 100000 then
                        entry[field] = floor(n)
                    end
                end
                if type(e.states) == "table" then
                    for _, state in ipairs(persist.states) do
                        local list = stored_window(e.states[state])
                        if #list > 0 then
                            entry.states[state] = list
                        end
                    end
                end
                entry.profile, entry.angles = persist.stored_profile(e.profile), persist.stored_angles(e.angles)
                entry.arms = persist.stored_arms(e.arms, hypothesis.own.cap_enemy)
                local hd = e.hider
                if type(hd) == "table" and finite(hd.n) and finite(hd.h) and hd.n >= 0 and hd.n <= 1000
                    and hd.h >= 0 and hd.h <= hd.n then
                    entry.hider = { n = hd.n, h = hd.h, b = finite(hd.b) and hd.b >= 0 and hd.b <= 100000 and floor(hd.b) or 0 }
                end
                if #entry.results > 0 or entry.profile ~= nil or entry.angles ~= nil or entry.arms ~= nil then
                    entry.remembered = true
                    resolver.players[key] = entry
                    add(key)
                end
            end
        end
    end
    return count
end

forget_enemies = function()
    brute.enemies, brute.recent, brute.hurt = {}, nil, {}
    brute.reset_phases()
    hypothesis.own.reset()
    sniper.stats = { hs = { shots = 0, hits = 0 }, dt = { shots = 0, hits = 0 } }
    sniper.choice = "dt"
    resolver.players, resolver.shots, resolver.aim_target, resolver.prior_logged = {}, {}, nil, {}
    resolver.jittery, resolver.stalls = {}, {}
    hypothesis.store, hypothesis.cur = {}, {}
    resolver.streak.list = {}
    pending_misses = {}
    if type(database) == "table" then
        pcall(database.write, persist.key, nil)
    end
    persist.dirty = false
end

-- V1.0.64 (denetim: DM haritasinda round_start hic gelmiyor; 8 dk boyunca round ozeti, periyodik hafiza kaydi ve round
-- sifirlamalari hic calismadi): round baslangic isi bir fonksiyonda; round_start ve DM'de dogus (en fazla dakikada bir)
-- onu cagirir.
own.round_begin = function()
    own.round_at = realtime()
    -- V1.0.73 (v72 logu: Строго: Вася 22 atista 13 correction, iskalar roundlara dagildigi icin sayac round basinda
    -- sifirlanip extended hic tetiklenmedi): zemin kafa iskasi sayaci round basinda SIFIRLANMAZ; seri penceresi
    -- (300 sn) ve isabetler sifirlar.
    own.summary()
    own.shot_summary()
    reset_brute()
    exposure.shot = nil
    ai_peek.reset()
    -- Yeni round = yeni dogus: otomatik AFK yeniden olculur, capa birakilir.
    afk.auto, afk.armed, afk.idle_since, afk.anchor = false, true, nil, nil
    -- Defensive A/B testi (V1.0.42): round sayaci; satirlarda "test A" / "test B".
    charge.round_no = charge.round_no + 1
    charge.hist, charge.peak, charge.ring = {}, nil, nil
    charge.flat_full, charge.flat_at, charge.flat_n = nil, nil, 0
    if on(menu.def_ab) and on(menu.hit_log) then
        print(("[%s] defensive testi: bu round %s"):format(SCRIPT,
            charge.round_no % 2 == 0 and "B (zorlanan defensive yok)" or "A (defensive normal)"))
    end
    pending_misses = {}
    recharge.held = false
    persist.save(false)
end

-- V1.0.70: bomba alimi. Round basinda oyuncu dogup parasi yazilsin diye kisa gecikmeyle; tek komutta hepsi.
own.buy_cmd = "buy hegrenade; buy smokegrenade; buy molotov; buy incgrenade"
own.buy_nades = function()
    if not on(menu.enabled) or not on(menu.auto_buy) then
        return
    end
    local now = realtime()
    if own.bought_at ~= nil and now >= own.bought_at and now - own.bought_at < 3 then
        return
    end
    own.bought_at = now
    local function go()
        local lp = local_player()
        if lp ~= nil and alive(lp) then
            pcall(client.exec, own.buy_cmd)
        end
    end
    if not pcall(client.delay_call, 0.3, go) then
        go()
    end
end

-- V1.0.71: granat yardimcisi. Atis acisi CS:GO ThrowGrenade'e gore: hiz 750 * 0.9 = 675 (tam guc), + oyuncu hizi *
-- 1.25, yer cekimi 0.4 * sv_gravity, atis pitch'i bakistan (90 - |p|) * 10 / 90 derece yukarida. Dusuk kavis; carpismasiz
-- simulasyonda dusus hatasi < 5 birim, menzil ~1400 birim. Atis: pim 2 tick (sol tik), birakinca 12 tick acida tutulur.
own.nade = { stage = nil, until_tick = 0, pitch = 0, yaw = 0, next_at = -1000, burn_at = -1000, use_at = -1000, logged = -1000 }
own.nade.solve = function(dx, dy, dz, pv)
    local d = sqrt(dx * dx + dy * dy)
    if d < 1 then
        return nil
    end
    local okg, gv = pcall(function() return cvar.sv_gravity:get_float() end)
    local g = 0.4 * ((okg and finite(gv) and gv > 0) and gv or 800)
    local ux, uy = dx / d, dy / d
    local ph = (pv.x * ux + pv.y * uy) * 1.25
    local best = nil
    for th10 = -400, 800, 5 do
        local th = math.rad(th10 / 10)
        local vh = 675 * math.cos(th) + ph
        local vz = 675 * math.sin(th) + pv.z * 1.25
        if vh > 1 then
            local t = d / vh
            if vz * t - 0.5 * g * t * t >= dz then
                best = th10 / 10
                break
            end
        end
    end
    if best == nil then
        return nil
    end
    local tp = -best
    local pitch = tp >= -10 and (9 * tp + 90) / 10 or (9 * tp + 90) / 8
    return max(-89, min(89, pitch)), math.deg(atan2(dy, dx)), d
end

-- Nisangahin 8 derece icindeki, 150-1400 birimdeki en yakin (aciya gore) dusman ve atis acisi.
own.nade.target = function(lp)
    local eye = eye_of(lp)
    local cp, cy = try(client.camera_angles)
    if eye == nil or not finite(cp) or not finite(cy) then
        return nil
    end
    local best, best_fov = nil, 8
    for _, enemy in ipairs(enemy_list()) do
        local o = origin_of(enemy)
        if o ~= nil then
            local v = velocity_of(enemy)
            local dx, dy = o.x - eye.x, o.y - eye.y
            local dist = sqrt(dx * dx + dy * dy)
            if dist >= 150 and dist <= 1400 then
                local ay = math.deg(atan2(dy, dx))
                local ap = -math.deg(atan2(o.z + 40 - eye.z, dist))
                local fy = abs((ay - cy + 180) % 360 - 180)
                local fov = sqrt(fy * fy + (ap - cp) * (ap - cp))
                if fov < best_fov then
                    -- Molotof yere degince yanar: ucus suresi kadar onune (hareket ediyorsa).
                    local lead = dist / 600
                    best, best_fov = { x = o.x + v.x * lead - eye.x, y = o.y + v.y * lead - eye.y, z = o.z + 2 - eye.z, ent = enemy }, fov
                end
            end
        end
    end
    return best
end

own.nade.has_smoke = function(lp)
    for i = 0, 63 do
        local w = prop(lp, "m_hMyWeapons", i)
        if w ~= nil and finite(w) and w > 0 and try(entity.get_classname, w) == "CSmokeGrenade" then
            return true
        end
    end
    return false
end

listen("setup_command", protect("grenade helper", function(cmd)
    local N = own.nade
    local lp = local_player()
    current.nade_throw = N.stage ~= nil
    if not on(menu.enabled) or lp == nil or not alive(lp) then
        N.stage, current.nade_throw = nil, false
        return
    end
    local now, tick = realtime(), tickcount()
    local class = weapon_class(lp)
    -- Atis devam ediyor: pim cekiliyor ya da birakildi, acilar tutuluyor.
    if N.stage == "pull" then
        cmd.in_attack = 1
        if tick >= N.until_tick then
            N.stage, N.until_tick = "release", tick + 12
        end
        return
    elseif N.stage == "release" then
        cmd.in_attack = 0
        cmd.pitch, cmd.yaw = N.pitch, N.yaw
        if tick >= N.until_tick then
            N.stage, N.next_at = nil, now + 1.5
        end
        return
    end
    if pressed(cmd.in_attack) then
        return
    end
    local weapon = weapon_of(lp)
    local next_attack = weapon ~= nil and prop(weapon, "m_flNextPrimaryAttack") or nil
    local ready = not finite(next_attack) or next_attack <= try(globals.curtime)
    -- Molotofun icinde (ates hasari): sis eldeyse ona gec, ayaginin dibine at.
    if on(menu.nade_smoke) and now >= N.burn_at and now - N.burn_at < 1.5 then
        if class ~= "CSmokeGrenade" then
            if now - N.use_at > 0.5 and own.nade.has_smoke(lp) then
                N.use_at = now
                pcall(client.exec, "use weapon_smokegrenade")
            end
            return
        end
        if ready then
            local _, cy = try(client.camera_angles)
            N.stage, N.until_tick, N.pitch, N.yaw = "pull", tick + 2, 89, finite(cy) and cy or 0
            current.nade_throw = true
            N.burn_at = -1000
            cmd.in_attack = 1
            if on(menu.hit_log) then
                print(("[%s] granat: molotofun icindesin -> sis ayagina"):format(SCRIPT))
            end
        end
        return
    end
    -- Molotof / HE elde, nisangahta dusman: ona dogru hesaplanmis aciyla at.
    if on(menu.nade_aim) and ready and now >= N.next_at and (class == "CMolotovGrenade" or class == "CIncendiaryGrenade" or class == "CHEGrenade") then
        local t = own.nade.target(lp)
        if t ~= nil then
            local pitch, yaw, d = own.nade.solve(t.x, t.y, t.z, velocity_of(lp))
            if pitch ~= nil then
                N.stage, N.until_tick, N.pitch, N.yaw = "pull", tick + 2, pitch, yaw
                current.nade_throw = true
                cmd.in_attack = 1
                if on(menu.hit_log) then
                    print(("[%s] granat: %s -> %s (%d birim, pitch %.1f)"):format(SCRIPT,
                        class == "CHEGrenade" and "bomba" or "molotof", player_name(t.ent), floor(d + 0.5), pitch))
                end
            end
        end
    end
end))

-- V1.0.76: sol gosterge listesi. Yesil = acik / hazir, sari = sarj oluyor / gecici, kirmizi = bos.
own.ind = { GREEN = { 124, 195, 13 }, YELLOW = { 230, 200, 40 }, RED = { 230, 70, 70 }, WHITE = { 220, 220, 220 } }
own.ind.put = function(col, text)
    pcall(renderer.indicator, col[1], col[2], col[3], 255, text)
end
listen("paint", protect("left indicators", function()
    if not on(menu.enabled) or not on(menu.left_ind) or type(renderer.indicator) ~= "function" then
        return
    end
    local lp = local_player()
    if lp == nil or not alive(lp) then
        return
    end
    local I = own.ind
    if fd_on() then
        I.put(I.WHITE, "FD")
    elseif dt_on() then
        local v = charge.value or 0
        I.put(v >= 1 and I.GREEN or (v > 0 and I.YELLOW or I.RED), "DT")
    elseif hs_on() then
        I.put(I.GREEN, "HS")
    end
    if current.forced then
        I.put(I.GREEN, "DEF")
    end
    local since_fire = tickcount() - exposure.land.fired_at
    if since_fire >= 0 and since_fire <= 32 then
        I.put(I.GREEN, "INIS TP")
    elseif current.air_dt and seen_by_enemy() then
        I.put(I.YELLOW, "AIR TP")
    elseif current.air_lc then
        I.put(I.GREEN, "AIR LC")
    elseif current.lc then
        I.put(I.YELLOW, "LC")
    end
    local md, umd = active_min_damage(), user_value("min_damage")
    if finite(md) and finite(umd) and md ~= umd then
        I.put(I.YELLOW, ("MD %d"):format(md))
    elseif get("md_override") == true and get("md_override_key") == true then
        I.put(I.WHITE, ("MD %d"):format(finite(md) and md or 0))
    end
    if get("force_body") == true then
        I.put(I.WHITE, "BAIM")
    end
    if get("force_safe") == true then
        I.put(I.WHITE, "SAFE")
    end
    if current.freestand then
        I.put(I.GREEN, "FS")
    end
    if afk.on then
        I.put(I.YELLOW, "AFK")
    elseif get("peek_assist") == true and get("peek_assist_key") == true then
        I.put(I.WHITE, "PEEK")
    end
end))

listen("player_hurt", protect("grenade helper hurt", function(e)
    local lp = local_player()
    if lp ~= nil and userid_index(e.userid) == lp and tostring(e.weapon) == "inferno" then
        own.nade.burn_at = realtime()
    end
end))

listen("round_start", protect("round_start", function()
    -- V1.0.64 (inceleme): bu haritada round_start geldiyse DM yedegi devre disi (normal haritada dogus round_start'tan
    -- once gelir; uzun roundlardan sonra round isleri iki kez calisiyordu).
    own.round_seen = true
    own.round_begin()
    own.buy_nades()
end))

-- V1.0.70: DM'de (round_start yok) her dogusta bomba alimi.
listen("player_spawn", protect("dm buy", function(e)
    local lp = local_player()
    if own.round_seen or lp == nil or userid_index(e.userid) ~= lp then
        return
    end
    own.buy_nades()
end))

-- Harita degisince slot numaralari degisir; Steam ID ile ogrenilenler korunur. Oyuncu listesi ezmeleri
-- geri verilir (HvH sunucularinda oyuncular haritalar arasi kalir; slotu degisen oyuncuya varsayilan yazilir).
listen("level_init", protect("level_init", function()
    -- V1.0.64: haritanin son roundunun ozeti yeni haritanin verisine karismadan yazilir.
    own.summary()
    own.shot_summary()
    own.round_at, own.round_seen = nil, false
    reset_brute()
    pending_misses = {}
    -- Yeni harita yeni oturum: Force icin yine bu haritada bir resolver iskasi gerekir; hafizadan taninan
    -- dusmanlar yeni haritada yine bir kez yazilir.
    for _, entry in pairs(resolver.players) do
        entry.fresh, entry.announced, entry.verified = nil, nil, nil
    end
    resolver.held = { total = 0, enemies = {} }
    hypothesis.wall.cache = {}
    resolver.shots, resolver.aim_target, resolver.prior_logged, resolver.jittery = {}, nil, {}, {}
    resolver.stalls, resolver.body_stalls, resolver.open_cache = {}, {}, {}
    -- V1.0.50: resolver serisi yeni haritada sifirdan (forget_enemies'te de).
    resolver.streak.list = {}
    exposure.shot, exposure.duel = nil, nil
    ai_peek.reset()
    teleport.reset()
    enemy_watch.list = {}
    plist_reset(false)
    charge.base = nil
    persist.save(true)
end))

local function count_kd(field)
    local entry = aim_stats.kd[current.state]
    if entry == nil then
        entry = { kills = 0, deaths = 0 }
        aim_stats.kd[current.state] = entry
    end
    entry[field] = entry[field] + 1
end

listen("player_death", protect("player_death", function(e)
    local lp = local_player()
    if lp == nil then
        return
    end
    local victim, attacker = userid_index(e.userid), userid_index(e.attacker)
    if victim == lp then
        process_pending_misses(true)
        if on(menu.enabled) and attacker ~= nil and attacker ~= lp and is_enemy(attacker) then
            count_kd("deaths")
            -- Sniper "sadece kafa" kuraliyla ates etmeden beklerken olduysen ogrenilir (bkz. resolver.held).
            -- V1.0.34: senin Min. damage'in 90+ ise (100 kalsin istegi) gevseme govdeyi zaten actirmaz, sadece sniper
            -- kuralini (sahte kayitta govde, olduren govdeye Force) haritanin geri kalaninda kapatiyordu; v33b'de iki
            -- "0.00 sn vurulabilir" olumle 20 dk kapali kaldi. O durumda sayilmaz.
            local since_shot = realtime() - own.last_shot
            if current.head_only and (since_shot < 0 or since_shot > 1.5) then
                resolver.held_death(attacker)
            end
        end
        reset_brute()
        -- V1.0.66 (denetim): recharge.held burada silinmez; detayli olum satiri "sarj bekle"yi gorsun (own.dead_cleanup
        -- olum satirindan sonra siler).
        ai_peek.reset()
    elseif attacker == lp and victim ~= nil and on(menu.enabled) and is_enemy(victim) then
        count_kd("kills")
    end
end))

-- Trash talk (NYKLE Yaw'daki killsay / deathsay cumlelerinin birebir Ingilizcesi). Oldurunce ve / veya olunce
-- rastgele bir cumle seti yazilir; her satir uzunluguna gore gecikmeli gider (NYKLE Yaw'daki gibi). Ayarlar:
-- Misc -> Trash talk (oldurunce, olunce, sadece headshot kill, olasilik, tum chat / takim chati, gecikme).
-- Bir set bitmeden yenisi baslamaz (chat dolmasin).
do
    local KILL_LINES = {
        { "1", "How smart are you, fuck." },
        { "Sleep, fuck you", "sleep, you dickhead." },
        { "Holy fuck", "look at this player." },
        { "1-0 loser", "that was easy." },
        { "Where are you going", "you fucking brat?" },
        { "Nice anti-aim dickhead", "did you work hard on it?" },
        { "Whoa what was that", "how did I kill you, man?" },
        { "NYKLE is superior to all of them, fuck." },
        { "What a brilliant mind", "you idiot." },
        { "1-0 loser", "you're miserable without NYKLE." },
        { "Lol", "how hard did I fuck you though." },
        { "What Lua are you using, man?" },
        { "Whose CFG are you using, man?" },
        { "Nice brain", "dickhead." },
        { "Hahahaha", "look how you died." },
        { "Oh man", "holy fuck", "nice fucking CFG." },
        { "Oh", "I was AFK tweaking my cheat hahahaha." },
        { "What a cringe nickname you have, man." },
        { "Weeb dickhead", "you thought I wouldn't kill you?" },
        { "Fucking loser", "who are you trying to kill?" },
        { "Are you raging because you play bad?", "Hahaha idiot." },
        { "Learn while I'm still alive, moron." },
        { "Stupid dude", "turn your monitor on, fuck." },
        { "1", "dead again, loser." },
        { "Ez", "oops", "sorry, fuck." },
        { "Hahaha how I fucked you." },
        { "Big brain", "you straight up threw." },
        { "That was easy, bitch", "what the fuck happened?" },
        { "Take this, motherfucker", "fuck off." },
        { "I don't even care", "fuck off, idiot." },
        { "Easy, loser", "I'm laughing at you, what a funny guy you are." },
        { "Crushed easily", "weak dog and rat." },
        { "Holy fuck, what an easy bot you are." },
        { "1", "am I not replying?", "I don't give a fuck." },
        { "I don't even give a fuck about you", "bot." },
        { "Moron", "a plain fucking bot." },
        { "\226\153\149 N Y K L E > A L L \226\153\149" },
        { "Get NYKLE for skeet, you fucking loser." },
    }

    local DEATH_LINES = {
        { "Holy fuck what a shitty thing I bought", "wish I had bought NYKLE, fuck." },
        { "Ew", "dickhead." },
        { "What are you doing", "you messed-up loser?" },
        { "Fuck", "did I even shoot?" },
        { "The cheat shat itself." },
        { "HOLY FUCK", "you pissed me off so much." },
        { "Why did you do that", "should've given me a clip", "look at this clown, fuck." },
        { "Ahahaha", "yeah", "the son of a bitch killed me again, stupid dude." },
        { "Huh", "I see", "nice cheat." },
        { "Fuck", "which jitter should I turn on, man?" },
        { "Ew", "filthy dude", "fuck you." },
        { "Fuck", "where are my teammates", "they piss me off so much." },
        { "Fuck", "missed again." },
        { "Fuck", "hello", "am I going to shoot or what?" },
        { "Heh", "did you even get how you killed me?" },
        { "Fuck", "that fucking desync thing again." },
        { "Fuck", "the client froze", "you're lucky." },
        { "I see", "how do you even play", "you idiot?" },
        { "Fuck", "the guy just walked straight", "holy fuck." },
        { "What is this", "where did you kill me from?" },
        { "Fucked", "fuck you", "WHAT ARE YOU DOING MAN?" },
        { "What can I say", "dickhead", "you play well." },
        { "Fucking guy", "you pissed me off so much", "what are you doing?" },
        { "You're shit without skeet", "how are you killing me with that pasted cheat?" },
        { "Beer-drinking fucker", "how did you beat me?" },
        { "Fuck", "I admit it, you beat me." },
        { "How are you killing me", "fucking owosh?" },
        { "Defectus what are you doing man", "holy fuck." },
        { "Weeb dickhead", "how are you killing me", "holy fuck." },
        { "Fuck bro", "look at my team", "it's a disgrace, man." },
        { "The useless dickheads on my team." },
        { "Fuck off, bitch." },
        { "Fucking scumbag", "why do you piss me off so much?" },
        { "Fuck", "shot in the back again." },
        { "Is this all you're good at, man", "motherfucker?" },
        { "Why do you keep talking shit to me", "bitch?" },
        { "You got lucky", "what's next, dickhead?" },
        { "Fucking scumbag", "ruined everything." },
        { "My God", "look at this miserable scum." },
        { "Hahaha fuck", "the cheat has a good freestand." },
        { "Fuck, I'm sick of you." },
        { "Not bad." },
        { "Good tracking", "scumbag." },
        { "What happened", "hide shots on fake duck doesn't work anymore?" },
    }

    local talk = { busy_until = -1000 }

    -- Konsol komutunu bozabilecek karakterler cikarilir.
    local function clean(line)
        return (tostring(line):gsub("[\";\r\n]", ""))
    end

    local function send(line)
        if not on(menu.enabled) or not on(menu.trash_talk) or local_player() == nil then
            return
        end
        local command = menu.tt_chat ~= nil and menu.tt_chat:get() == "Team chat" and "say_team " or "say "
        pcall(client.exec, command .. clean(line))
    end

    -- per_char: NYKLE Yaw'daki bolen (oldurunce 24, olunce 20).
    local function speak(lines, per_char)
        local now = realtime()
        if now >= talk.busy_until - 30 and now < talk.busy_until then
            return
        end
        local chance = menu.tt_chance ~= nil and menu.tt_chance:get() or 100
        if random(1, 100) > chance then
            return
        end
        local base = (menu.tt_delay ~= nil and menu.tt_delay:get() or 23) / 10
        local block = lines[random(1, #lines)]
        local delay = 0
        for _, line in ipairs(block) do
            delay = delay + #line / per_char * base
            pcall(client.delay_call, delay, send, line)
        end
        talk.busy_until = now + delay + 0.5
    end

    listen("player_death", protect("trash_talk", function(e)
        if not on(menu.enabled) or not on(menu.trash_talk) then
            return
        end
        local lp = local_player()
        if lp == nil then
            return
        end
        local victim, attacker = userid_index(e.userid), userid_index(e.attacker)
        if attacker == lp and victim ~= nil and victim ~= lp and is_enemy(victim) then
            if on(menu.tt_kill) and (not on(menu.tt_headshot) or e.headshot == true or e.headshot == 1) then
                speak(KILL_LINES, 24)
            end
        elseif victim == lp and attacker ~= nil and attacker ~= lp then
            if on(menu.tt_death) then
                speak(DEATH_LINES, 20)
            end
        end
    end))
end

-- Clan tag (NYKLE Yaw'dan): "Nykle.win" harf harf yazilir (N, Ny, ... Nykle.win), her kare 0.45 sn, tam ad
-- 1.2 sn tutulur. Acikken GameSense'in kendi "Clan tag spammer"i kapatilir; kapatinca / unload'da eski
-- etiket geri yazilir (Steam grubunun etiketi gamesense/steamworks varsa okunur, yoksa etiket bosaltilir).
do
    local clantag = {}
    local TEXT, FRAME_TIME, HOLD_TIME = "Nykle.win", 0.45, 1.2
    local FRAMES = {}
    for i = 1, #TEXT do
        FRAMES[i] = TEXT:sub(1, i)
    end
    local state = { active = false, frame = #FRAMES, next_at = 0, shown = nil, original = "" }

    local function original_tag()
        local ok, steamworks = pcall(require, "gamesense/steamworks")
        local friends = ok and type(steamworks) == "table" and steamworks.ISteamFriends or nil
        local clan_id = try(function()
            return cvar.cl_clanid:get_int()
        end)
        if friends == nil or not finite(clan_id) or clan_id == 0 then
            return ""
        end
        local count = try(friends.GetClanCount)
        for i = 0, (finite(count) and count or 0) - 1 do
            local group_id = try(friends.GetClanByIndex, i)
            if group_id ~= nil and group_id == clan_id then
                local tag = try(friends.GetClanTag, group_id)
                return type(tag) == "string" and tag or ""
            end
        end
        return ""
    end

    local function set_tag(text)
        if text == state.shown then
            return true
        end
        if not pcall(client.set_clan_tag, text) then
            return false
        end
        state.shown = text
        return true
    end

    clantag.restore = function()
        if state.active then
            state.active = false
            pcall(client.set_clan_tag, state.original or "")
            state.shown = nil
        end
        override("clantag_spammer", nil)
    end

    clantag.step = function()
        if not on(menu.enabled) or not on(menu.clantag) then
            clantag.restore()
            return
        end
        override("clantag_spammer", false)
        if not state.active then
            state.active = true
            state.original = original_tag()
            state.frame, state.next_at, state.shown = #FRAMES, 0, nil
        end
        local now = realtime()
        -- Once tam ad gosterilir ve harflerden daha uzun tutulur; realtime geri giderse (harita) hemen yazilir.
        if now >= state.next_at or state.next_at - now > HOLD_TIME + 1 then
            if not set_tag(FRAMES[state.frame]) then
                return
            end
            state.next_at = now + (state.frame == #FRAMES and HOLD_TIME or FRAME_TIME)
            state.frame = state.frame % #FRAMES + 1
        end
    end

    -- Sunucuya baglaninca animasyon bastan (tam ad) baslar.
    clantag.reset = function()
        state.shown, state.next_at, state.frame = nil, 0, #FRAMES
    end

    -- NYKLE Yaw gibi: paket gonderilen tick'te (chokedcommands 0) ve iki tick'te bir paint'te.
    listen("run_command", protect("clan tag", function(e)
        if local_player() ~= nil and e ~= nil and e.chokedcommands == 0 then
            clantag.step()
        end
    end))
    listen("paint", protect("clan tag", function()
        if local_player() ~= nil and tickcount() % 2 == 0 then
            clantag.step()
        elseif state.active and not (on(menu.enabled) and on(menu.clantag)) then
            clantag.restore()
        end
    end))
    listen("player_connect_full", protect("clan tag", function(e)
        if e ~= nil and userid_index(e.userid) == local_player() then
            clantag.reset()
        end
    end))
    listen("shutdown", protect("clan tag", clantag.restore))
end

-- Config kaydedilirken GameSense ayarlarinin senin degerleri kaydedilir (ezmeler geri verilir, sonraki tick
-- yeniden uygulanir). Config yuklenince ezmeler unutulur ve onerilen ayarlar yeniden kontrol edilir.
listen("pre_config_save", protect("pre_config_save", function()
    reset_overrides()
end))
listen("pre_config_load", protect("pre_config_load", function()
    reset_overrides()
end))
listen("post_config_load", protect("post_config_load", function()
    forget_overrides()
    -- V1.0.62: config yuklemesi roll'u "acildi" saymasin (kayitli ozel Roll degeri 45'e ezilmesin).
    current.roll_was = nil
    recommended_state.pending, recommended_state.report_off = true, true
    pcall(update_visibility)
end))

-------------------------------------------------------------------------------
-- Detayli log (V1.0.10; Home > Console > "Detailed log (for analysis)", varsayilan acik)
-------------------------------------------------------------------------------
-- Oyun loglarindan gelistirmek icin "dbg" satirlari. Konum: @YerAdi(x,y,z) (haritadaki bolge adi ve
-- koordinat), mesafe birim (1 m ~ 52 birim), h = yukseklik farki (+ = dusman ustte), v = yatay hiz,
-- bak = dusmanin yaw'inin sana gore acisi (0 = sana bakiyor, 180 = arkasi donuk), lby = LBY ile yaw farki,
-- p = pitch. Kayit: DEF geri Nt = sahte (defensive) kayit, bogma N = paket bogma, AA deseni, resolver seviyesi.
--  dbg atis-detay:    her atis sonucunun altinda: hedefin konumu, kaydi, plist, aimbot bayraklari, sen.
--  dbg sikmadi:       dusmana mermi gecerken 0.4 sn ates yoksa bir kez: tahmini hasar, MD, silah, sebep.
--  dbg duello:        bir dusmanla karsilasma bitince: kim once gordu, defensive suresi, hiz, atislar.
--  dbg vurulma-detay / olum-detay / kill-detay: konumlar, mesafe, duvardan mi, son iki atisi arasi (DT).
--  dbg def ozeti:     round sonunda dusman basina defensive sayisi ve suresi.
--  dbg sen ozeti:     round sonunda senin tarafin: zorlanan defensive tick'i, defensive'i goren olcumler
--                     (setup_command / predict_command / net_update tickbase; zorlanip gorulen), teleportlar
--                     ve sonrasi vurulma.
--  dbg round / harita / ayarlar: baslik satirlari.
do
-- min_damage: bundan az hasar (cok duvar arkasi, 1-4 hasar) "vurulabilir" sayilmaz.
local D = { vis = {}, duel = {}, def = {}, round_def = {}, last_def = {}, shots = {}, scan_tick = -1000,
    every = 4, see_after = 0.4, vis_gap = 16, duel_gap = 48, sight_hold = 12, refs = {}, min_damage = 10,
    my = nil, tb = { net_max = 0, net = false } }

D.on = function()
    return on(menu.enabled) and on(menu.debug_log)
end

D.short = function(class)
    if type(class) ~= "string" then
        return "?"
    end
    if class == "Revolver" then
        return "r8"
    end
    return (class:gsub("^CWeapon", ""):gsub("^C", ""):lower())
end

D.norm = function(yaw)
    return (yaw + 180) % 360 - 180
end

-- GameSense menu ayari (yol bulunamazsa "?").
D.setting = function(tab, box, name, alt_box)
    local key = tab .. ">" .. box .. ">" .. name
    local ref = D.refs[key]
    if ref == nil then
        local ok, found = pcall(ui.reference, tab, box, name)
        if not (ok and found ~= nil) and alt_box ~= nil then
            ok, found = pcall(ui.reference, tab, alt_box, name)
        end
        ref = (ok and found ~= nil) and found or false
        D.refs[key] = ref
    end
    if ref == false then
        return "?"
    end
    local ok, value = pcall(ui.get, ref)
    if not ok or value == nil then
        return "?"
    end
    -- V1.0.54: coklu secim tablo doner ("table: 0x..." yazmasin).
    if type(value) == "table" then
        return #value > 0 and table.concat(value, "+") or "-"
    end
    return tostring(value)
end

-- V1.0.66 (denetim): ayni satirdaki tum ogeler (onay kutusu + tus + coklu secim / kaydirici). ui.reference birden cok
-- deger doner; "Quick stop options" diye ayri bir oge yok, secenekler Quick stop'un ucuncu ogesi.
D.setting_all = function(tab, box, name, alt_box)
    local key = "all>" .. tab .. ">" .. box .. ">" .. name
    local refs_ = D.refs[key]
    if refs_ == nil then
        local r = { pcall(ui.reference, tab, box, name) }
        if not (r[1] and r[2] ~= nil) and alt_box ~= nil then
            r = { pcall(ui.reference, tab, alt_box, name) }
        end
        refs_ = (r[1] and r[2] ~= nil) and { r[2], r[3], r[4] } or false
        D.refs[key] = refs_
    end
    if refs_ == false then
        return "?"
    end
    local parts = {}
    for i = 1, 3 do
        local ref = refs_[i]
        if ref ~= nil then
            local ok, value = pcall(ui.get, ref)
            if ok and value ~= nil then
                if type(value) == "table" then
                    parts[#parts + 1] = "[" .. (#value > 0 and table.concat(value, "+") or "-") .. "]"
                elseif i == 2 and type(value) == "boolean" then
                    parts[#parts + 1] = "tus " .. tostring(value)
                elseif type(value) == "number" and i == 3 then
                    parts[#parts + 1] = ("%dms"):format(value)
                else
                    parts[#parts + 1] = tostring(value)
                end
            end
        end
    end
    return #parts > 0 and table.concat(parts, " ") or "?"
end

D.ping = function(ent)
    local res = try(entity.get_player_resource)
    local ping = res ~= nil and prop(res, "m_iPing", ent) or nil
    return finite(ping) and ping or nil
end

-- Konum, mesafe, hareket, bakis, can, silah, ping. lp verilmezse mesafe / bakis yazilmaz.
D.where = function(ent, lp)
    local o = origin_of(ent)
    if o == nil then
        return "@?"
    end
    local place = prop(ent, "m_szLastPlaceName")
    local parts = { ("@%s(%d,%d,%d)"):format((type(place) == "string" and place ~= "") and place or "?",
        round(o.x), round(o.y), round(o.z)) }
    local mine = (lp ~= nil and lp ~= ent) and origin_of(lp) or nil
    if mine ~= nil then
        local dx, dy, dz = o.x - mine.x, o.y - mine.y, o.z - mine.z
        parts[#parts + 1] = ("%du h%+d"):format(round(sqrt(dx * dx + dy * dy + dz * dz)), round(dz))
    end
    local v = velocity_of(ent)
    parts[#parts + 1] = ("v%d"):format(round(sqrt(v.x * v.x + v.y * v.y)))
    -- V1.0.64 (denetim): olen oyuncunun yerde bayragi silinir; olumcul vurulmada "havada vz+0" yanlis yaziliyordu.
    local hp_now = prop(ent, "m_iHealth")
    if not on_ground(ent) and not (finite(hp_now) and hp_now <= 0) then
        parts[#parts + 1] = ("havada vz%+d"):format(round(v.z))
    end
    local duck = prop(ent, "m_flDuckAmount")
    if finite(duck) and duck > 0.05 then
        parts[#parts + 1] = ("duck%d"):format(round(duck * 100))
    end
    if mine ~= nil then
        local pitch, yaw, eye_roll = prop(ent, "m_angEyeAngles")
        -- V1.0.47: rakibin roll'u ag uzerinden gelirse yazilir. CS:GO normalde sadece pitch / yaw gonderir; istemcideki
        -- hitbox'lar da roll'suz kurulur, yani roll'lu rakip ancak iskalardan (duran hedefe kafa "?" / correction) anlasilir.
        if finite(eye_roll) and abs(eye_roll) >= 1 then
            parts[#parts + 1] = ("roll%+d"):format(round(eye_roll))
        end
        if finite(yaw) then
            local to_me = math.deg(atan2(mine.y - o.y, mine.x - o.x))
            parts[#parts + 1] = ("bak%+d"):format(round(D.norm(yaw - to_me)))
            local lby = prop(ent, "m_flLowerBodyYawTarget")
            if finite(lby) then
                parts[#parts + 1] = ("lby%+d"):format(round(D.norm(lby - yaw)))
            end
        end
        if finite(pitch) then
            parts[#parts + 1] = ("p%d"):format(round(pitch))
        end
    end
    local hp = prop(ent, "m_iHealth")
    if finite(hp) then
        parts[#parts + 1] = ("hp%d"):format(round(hp))
    end
    parts[#parts + 1] = D.short(weapon_class(ent))
    local ping = D.ping(ent)
    if ping ~= nil then
        parts[#parts + 1] = ("ping%d"):format(round(ping))
    end
    return table.concat(parts, " ")
end

-- Dusmanin kaydi: sahte kayit (defensive), bogma, LC, fake duck, AA deseni, resolver seviyesi.
D.rec = function(ent)
    local t = enemy_watch.list[ent]
    if t == nil then
        return "kayit ?"
    end
    local parts = {}
    if t.sim < t.max_sim then
        parts[#parts + 1] = ("DEF geri %dt"):format(round((t.max_sim - t.sim) / tick_interval()))
    else
        local last, now = D.last_def[ent], tickcount()
        if last ~= nil and now >= last and now - last <= 64 then
            parts[#parts + 1] = ("def %dt once bitti"):format(now - last)
        end
    end
    if finite(t.step) then
        parts[#parts + 1] = t.step > 0 and ("bogma %d"):format(t.step - 1) or ("adim %d"):format(t.step)
    end
    local profile = enemy_watch.profile(ent)
    if profile ~= nil then
        if profile.lc then
            parts[#parts + 1] = "LC"
        end
        if profile.fakeduck then
            parts[#parts + 1] = "FD"
        end
        parts[#parts + 1] = ("AA %s%s"):format(profile.pattern or "?",
            profile.jitter ~= nil and ("/%d"):format(round(profile.jitter)) or "")
    end
    local key = player_id(ent)
    local entry = key ~= nil and resolver.players[key] or nil
    if entry ~= nil then
        parts[#parts + 1] = ("seviye %d"):format(entry_level(entry, enemy_state(ent)))
    end
    return #parts > 0 and table.concat(parts, " ") or "kayit normal"
end

D.plist = function(ent)
    local parts = {}
    local sp, ba = plist_get(ent, PL.SAFE), plist_get(ent, PL.BODY)
    if sp ~= nil and sp ~= "-" then
        parts[#parts + 1] = "SP " .. tostring(sp)
    end
    if ba ~= nil and ba ~= "-" then
        parts[#parts + 1] = "BA " .. tostring(ba)
    end
    if plist_get(ent, PL.FORCE) == true then
        parts[#parts + 1] = "BY " .. tostring(plist_get(ent, PL.VALUE))
    end
    if plist_get(ent, PL.WHITELIST) == true then
        parts[#parts + 1] = "WHITELIST"
    end
    return #parts > 0 and ("plist " .. table.concat(parts, " ")) or "plist -"
end

-- Senin durumun: konum, AA durumu, manual / FS / peek tusu, exploit.
-- foe verilirse (V1.0.39): AA'nin saldirana gore yonu: "yon" = gonderdigin yaw ile saldirana yon arasi (0 = ona
-- bakiyorsun, 180 = sirtin donuk), "dsy" = modeldeki isaretli desync (body yaw pose), "body" = o anki body modu.
D.aim_text = function(lp, foe)
    local mine, theirs = origin_of(lp), origin_of(foe)
    if mine == nil or theirs == nil then
        return nil
    end
    local parts = {}
    local _, yaw = prop(lp, "m_angEyeAngles")
    if finite(yaw) then
        local to_foe = math.deg(atan2(theirs.y - mine.y, theirs.x - mine.x))
        parts[#parts + 1] = ("yon %+d"):format(round(D.norm(yaw - to_foe)))
    end
    local pose = prop(lp, "m_flPoseParameter", 11)
    if finite(pose) then
        parts[#parts + 1] = ("dsy %+d"):format(round(pose * 120 - 60))
    end
    if current.body_mode ~= nil then
        parts[#parts + 1] = "body " .. current.body_mode
    end
    -- V1.0.47: extended desync (roll) o an kac derece (kafa orani roll acik / kapali karsilastirmasi icin).
    if current.roll ~= nil then
        parts[#parts + 1] = ("roll %+d"):format(round(current.roll))
    end
    return #parts > 0 and ("aa " .. table.concat(parts, " ")) or nil
end

D.me = function(lp, foe)
    local parts = { "ben " .. D.where(lp, nil), current.state }
    local aim = foe ~= nil and D.aim_text(lp, foe) or nil
    if aim ~= nil then
        parts[#parts + 1] = aim
    end
    if manual.dir ~= "Off" then
        parts[#parts + 1] = "manual " .. manual.dir
    end
    if current.freestand then
        parts[#parts + 1] = "FS"
    end
    if afk.key() then
        parts[#parts + 1] = "peek tusu"
    elseif afk.on then
        parts[#parts + 1] = "afk"
    end
    parts[#parts + 1] = exploit_status()
    -- V1.0.21: kendi choke'umuz (fake lag) ve temiz atisin kaynagi (iz / bayrak / atis).
    local choked = try(globals.chokedcommands)
    if finite(choked) then
        parts[#parts + 1] = ("bogma %d"):format(choked)
    end
    if current.clean then
        parts[#parts + 1] = "temiz" .. (clean_shot.by ~= nil and (" (" .. clean_shot.by .. ")") or "")
    end
    return table.concat(parts, " | ")
end

D.ready = function(lp)
    local weapon = weapon_of(lp)
    if weapon == nil then
        return "silah ?"
    end
    local clip = prop(weapon, "m_iClip1")
    if finite(clip) and clip == 0 then
        return "sarjor bos"
    end
    local next_attack, player_next = prop(weapon, "m_flNextPrimaryAttack"), prop(lp, "m_flNextAttack")
    local wait = max(finite(next_attack) and next_attack or 0, finite(player_next) and player_next or 0) - curtime()
    if wait > 0.02 then
        return ("silah %.2fs sonra hazir"):format(wait)
    end
    local scoped = prop(lp, "m_bIsScoped")
    return "silah hazir" .. ((SNIPERS[current.weapon] and current.weapon ~= "Revolver" and (scoped == 0 or scoped == false))
        and " (durbun kapali)" or "")
end

-- Ates aninda (aim_fire): sonuc satirinin altina yazilir.
D.fire_info = function(e, target)
    local lp = local_player()
    local function num(name)
        local ok, v = pcall(function() return e[name] end)
        return (ok and finite(v)) and v or nil
    end
    local flags = {}
    local bt, hc, z = num("backtrack"), num("hit_chance"), num("z")
    if bt ~= nil then
        flags[#flags + 1] = ("bt %dt"):format(round(bt))
    end
    if hc ~= nil then
        flags[#flags + 1] = ("hc %d%%"):format(round(hc))
    end
    for _, name in ipairs({ "teleported", "extrapolated", "interpolated", "high_priority" }) do
        if e[name] == true then
            flags[#flags + 1] = name
        end
    end
    local o = origin_of(target)
    if z ~= nil and o ~= nil then
        flags[#flags + 1] = ("nisan z%+d"):format(round(z - o.z))
    end
    -- V1.0.54: ilk atis gecikmesi (o gorunurlukte ilk atis): vurulabilir oldugundan, oldurecek hasar gorundugunden ve
    -- onun seni gordugunden beri ("aim" alani atis aninda hep 0.00s'ti).
    local v, E, tk, ti = D.vis[target], D.duel[target], tickcount(), tick_interval()
    if v ~= nil and v.fired == 1 and tk >= v.last and tk - v.last <= D.vis_gap then
        flags[#flags + 1] = ("vurulabilir %.2fs"):format((tk - v.first) * ti)
        flags[#flags + 1] = v.lethal ~= nil and ("ates-hakki %.2fs"):format((tk - v.lethal) * ti) or "ates-hakki yok"
    elseif v == nil then
        flags[#flags + 1] = "vurulabilir yok"
    end
    if E ~= nil and E.he ~= nil and tk >= E.he then
        flags[#flags + 1] = ("o-gordu %.2fs"):format((tk - E.he) * ti)
    end
    return ("[%s] dbg atis-detay: %s %s | %s | %s | aimbot %s | %s"):format(SCRIPT, player_name(target),
        D.where(target, lp), D.rec(target), D.plist(target), #flags > 0 and table.concat(flags, " ") or "-",
        lp ~= nil and D.me(lp) or "ben ?")
end

-- V1.0.109: sikmama sebepleri tek yerde (dbg sikmadi ve dbg vurulma-detay ayni listeyi yazar). Doner: metin, MD.
D.why = function(enemy, v, lp)
    local reasons = {}
    local md = active_min_damage()
    local best = max(v.dh or 0, v.db or 0)
    if D.setting("RAGE", "Aimbot", "Enabled") == "false" then
        reasons[#reasons + 1] = "rage kapali"
    end
    if current.head_only then
        reasons[#reasons + 1] = "sniper kurali: sadece oldurecek atis"
    end
    -- V1.0.50: MD 100 ustu "can + fazlasi" demek; gercek esik canla yazilir (logda "hasar 74 < MD 101" denip
    -- 54 canli dusman oldurulebilirdi).
    local need, hp = md, prop(enemy, "m_iHealth")
    if finite(md) and finite(hp) and hp > 0 then
        -- V1.0.52: MD 100 ve alti da dusmanin caniyla sinirli (aimbot oldurecek atisi alir).
        need = md > 100 and min(md, hp + md - 100) or min(md, hp)
    end
    if finite(need) and best < need then
        reasons[#reasons + 1] = (need ~= md and md > 100) and ("hasar %d < can+%d = %d (hp%d)"):format(round(best), round(md - 100), round(need), round(hp))
            or (need ~= md and ("hasar %d < can %d (MD %d)"):format(round(best), round(need), round(md)))
            or ("hasar %d < MD %d"):format(round(best), round(md))
    end
    if (v.dh or 0) <= 0 then
        reasons[#reasons + 1] = "kafa kapali"
    end
    if v.other > 0 then
        reasons[#reasons + 1] = ("aimbot baska hedefe %d ates"):format(v.other)
    end
    local t = enemy_watch.list[enemy]
    if t ~= nil and t.sim < t.max_sim then
        reasons[#reasons + 1] = "onun kaydi sahte (DEF)"
    end
    -- V1.0.17: LC kiran (isinlanan) kayit; oyun logunda "sebep bilinmiyor" yaziyordu (v3681, LC).
    local profile = enemy_watch.profile(enemy)
    if profile ~= nil and profile.lc then
        reasons[#reasons + 1] = "onun kaydi LC kiriyor (isinlaniyor)"
    end
    if not on_ground(lp) then
        reasons[#reasons + 1] = "sen havadasin"
    elseif fd_on() then
        reasons[#reasons + 1] = "fake duck (ates sadece kalkarken)"
    elseif speed2d(lp) > 100 then
        reasons[#reasons + 1] = ("sen hareketlisin v%d (isabet sansi)"):format(round(speed2d(lp)))
    end
    if not weapon_ready(lp, 0) then
        local since = realtime() - own.last_shot
        reasons[#reasons + 1] = (since >= 0 and since < 1.5) and ("silah hazir degil (surgu, son atis %.2fs once)"):format(since)
            or "silah hazir degil"
    end
    -- V1.0.22: logda 22 "sebep bilinmiyor" vardi. Aimbot'un tehdidi baska biri, gercek kayit bekleniyor
    -- (whitelist) ya da Force safe point guvenli nokta bulamiyor olabilir.
    local threat = current_threat()
    if threat ~= nil and threat ~= enemy then
        reasons[#reasons + 1] = ("aimbot tehdidi baska: %s"):format(player_name(threat))
    end
    -- V1.0.110 (denetim): current.waiting sadece bu tick bekletilen ILK rakibi tutar; ayni anda birden fazla rakip
    -- whitelist'teyken digerleri icin bu sebep yazilmiyordu. Rakibin kendi bekleme sayaci (bekletiliyorsa > 0) bakilir.
    local held = resolver.wait.enemies[enemy]
    if current.waiting == enemy or (held ~= nil and held.ticks > 0) then
        reasons[#reasons + 1] = "gercek kayit bekleniyor (whitelist)"
    end
    if get("force_safe") == true or plist_get(enemy, PL.SAFE) == "On" then
        reasons[#reasons + 1] = "safe point Force (guvenli nokta yoksa ates yok)"
    end
    return #reasons > 0 and table.concat(reasons, ", ") or "sebep bilinmiyor", md
end

D.no_shot = function(enemy, v, lp, now)
    local why, md = D.why(enemy, v, lp)
    return ("[%s] dbg sikmadi: %s %.2fs vurulabilir (kafa %d, govde %d hasar), ates yok | %s | MD %s hc %s | %s | %s | %s | %s | %s"):format(
        SCRIPT, player_name(enemy), (now - v.first) * tick_interval(), round(v.dh or 0), round(v.db or 0),
        why, finite(md) and tostring(round(md)) or "?",
        D.setting("RAGE", "Aimbot", "Minimum hit chance"), D.ready(lp), D.where(enemy, lp), D.rec(enemy),
        D.plist(enemy), D.me(lp))
end

-- Gozunden dusmanin kafasina / govdesine mermi geciyor mu (her every tick'te bir).
D.scan = function(lp, now)
    local eye, class = eye_of(lp), current.weapon
    if eye == nil or class == nil or MELEE[class] or class == "CC4" or is_grenade(class) then
        return
    end
    -- Fake duck'ta aimbot ayakta goz yuksekliginden sikar (egik gozden iz atmak yanlis "vuramiyordun" verir).
    local base = fd_on() and origin_of(lp) or nil
    if base ~= nil and eye.z < base.z + 64 then
        eye = vector(eye.x, eye.y, base.z + 64)
    end
    -- V1.0.54: dusmanlar tick'lere yayilir (hepsi ayni tick'te degil; her dusman yine 4 tick'te bir).
    D.nxt = D.nxt or {}
    for i, enemy in ipairs(enemy_list()) do
      local due = D.nxt[enemy]
      if due == nil then
        D.nxt[enemy] = now + (i - 1) % D.every
      elseif now < due - D.every or now >= due then
        D.nxt[enemy] = now + D.every
        local head = hitbox_of(enemy, 0)
        local dh = head ~= nil and bullet_damage(lp, eye, head, enemy) or nil
        local db = nil
        for _, hitbox in ipairs({ 5, 3 }) do
            local point = hitbox_of(enemy, hitbox)
            local d = point ~= nil and bullet_damage(lp, eye, point, enemy) or nil
            if d ~= nil and (db == nil or d > db) then
                db = d
            end
            if db ~= nil and db > 0 then
                break
            end
        end
        local v = D.vis[enemy]
        if (dh or 0) >= D.min_damage or (db or 0) >= D.min_damage then
            if v == nil or now < v.last or now - v.last > D.vis_gap then
                v = { first = now, last = now, fired = 0, other = 0, logged = false }
                D.vis[enemy] = v
            end
            v.last, v.dh, v.db = now, dh or 0, db or 0
            -- Oldurecek hasar ilk ne zaman gorundu (MD 100 ustu can + fark; alti canla sinirli).
            if v.lethal == nil then
                local md, hp = active_min_damage(), prop(enemy, "m_iHealth")
                if finite(md) and finite(hp) and hp > 0 then
                    local need = md > 100 and min(md, hp + md - 100) or min(md, hp)
                    if max(dh or 0, db or 0) >= need then
                        v.lethal = now
                    end
                end
            end
            if not v.logged and v.fired == 0 and (now - v.first) * tick_interval() >= D.see_after then
                v.logged = true
                print(D.no_shot(enemy, v, lp, now))
            end
        elseif v ~= nil and (now < v.last or now - v.last > D.vis_gap) then
            D.vis[enemy] = nil
        end
      end
    end
end

D.open = function(enemy, lp, now)
    local E = D.duel[enemy]
    if E == nil then
        E = { start = now, last = now, ticks = 0, name = player_name(enemy), where = D.where(enemy, lp), def_ticks = 0,
            def_n = 0, in_def = false, top = 0, air = false, his_shots = 0, his_hits = 0, his_dmg = 0, our_shots = 0,
            our_hits = 0 }
        D.duel[enemy] = E
    end
    return E
end

D.close = function(enemy, result)
    local E = D.duel[enemy]
    if E == nil then
        return
    end
    D.duel[enemy] = nil
    local ti = tick_interval()
    local first
    if E.he ~= nil and E.we ~= nil then
        local diff = (E.we - E.he) * ti
        first = abs(diff) < 0.02 and "ayni anda" or (diff > 0 and ("o %.2fs once"):format(diff) or ("sen %.2fs once"):format(-diff))
    elseif E.he ~= nil then
        first = "sadece o gordu"
    elseif E.we ~= nil then
        first = "sadece sen gordun"
    else
        first = "?"
    end
    -- V1.0.90: sona duello danismaninin bu karsilasmadaki ilk ve son onerisi eklenir (" | oneri SAVUN %38, son DENK
    -- %47"; bkz. K.adv).
    print(("[%s] dbg duello: %s %s | %.2fs | ilk goren: %s | def %d kez %dt (%%%d) | hiz max %d%s | o: %d ates %d isabet -%d | sen: %d ates %d isabet | %s%s"):format(
        SCRIPT, E.name, E.where, max(1, E.last - E.start) * ti, first, E.def_n, E.def_ticks,
        round(100 * E.def_ticks / max(1, E.ticks)), round(E.top), E.air and ", havada" or "", E.his_shots, E.his_hits,
        round(E.his_dmg), E.our_shots, E.our_hits, result, K.adv ~= nil and K.adv.note ~= nil and K.adv.note(enemy) or ""))
end

D.close_all = function(result)
    for enemy in pairs(D.duel) do
        D.close(enemy, result)
    end
end

-- Her tick: dusmanlarin defensive bolumleri ve duellolar.
-- Defensive bolumu biter: sure bolumun son goruldugu tick'e kadar (dormant'ta gecen sure sayilmaz).
D.end_def = function(enemy, ep, now)
    D.def[enemy], D.last_def[enemy] = nil, now
    local r = D.round_def[ep.name] or { n = 0, ticks = 0, longest = 0, moving = 0 }
    D.round_def[ep.name] = r
    local length = max(1, ep.last - ep.start + 1)
    r.n, r.ticks, r.longest = r.n + 1, r.ticks + length, max(r.longest, length)
    if ep.speed >= 100 then
        r.moving = r.moving + 1
    end
end

-- Senin tarafin (round boyunca): zorlanan defensive ve uc ayri olcumle gorulen defensive tick'leri,
-- teleportlar ve teleporttan sonraki 1.5 sn icinde vurulma.
D.mine = function()
    local m = D.my
    if m == nil then
        m = { ticks = 0, forced = 0, setup = 0, pred = 0, both = 0, net = 0, dt = 0, tp = 0, tp_hit = 0,
            tp_last = teleport.last, switching = 0, knife = 0, partial = 0, partial_seen = 0, pose = 0, def_ends = 0,
            def_end_at = charge.def_end, st = {}, st_seen = {}, st_order = {} }
        D.my = m
    end
    return m
end

D.track = function(lp, now)
    local m = D.mine()
    m.ticks = m.ticks + 1
    m.forced = m.forced + (current.forced and 1 or 0)
    -- V1.0.18: zorlananin icinde silah degisirken / bicakli yakinken olanlar.
    m.switching = m.switching + (current.switching and 1 or 0)
    m.knife = m.knife + (current.knife_def and 1 or 0)
    local pred = tickbase.predicted()
    m.setup = m.setup + ((tickbase.left > 0 or tickbase.jump) and 1 or 0)
    m.pred = m.pred + (pred and 1 or 0)
    m.both = m.both + ((pred and current.forced) and 1 or 0)
    m.net = m.net + (D.tb.net and 1 or 0)
    m.dt = m.dt + (dt_on() and 1 or 0)
    -- V1.0.39: DT yarim sarjda (sunucuda donuk) gecen tick'ler, bunlarin goruluyorken olanlari, sarj pozu, defensive
    -- bitisleri (her biri bir sarj demek).
    local partial = dt_on() and charge.value > 0 and charge.value < 1
    local seen = seen_by_enemy()
    m.partial = m.partial + (partial and 1 or 0)
    m.partial_seen = m.partial_seen + ((partial and seen) and 1 or 0)
    -- V1.0.109 (log denetimi): AA durumu basina canli tick ve goruluyorken tick (olum satirlarindaki durum dagilimini
    -- okumak icin payda; "Moving'de cok oluyoruz" ancak Moving'de ne kadar gorulduguyle karsilastirilinca anlamli).
    local state = current.state
    if state ~= nil then
        if m.st[state] == nil then
            m.st[state], m.st_seen[state] = 0, 0
            m.st_order[#m.st_order + 1] = state
        end
        m.st[state] = m.st[state] + 1
        if seen then
            m.st_seen[state] = m.st_seen[state] + 1
        end
    end
    m.pose = m.pose + (current.pose and 1 or 0)
    if charge.def_end ~= nil and charge.def_end ~= m.def_end_at then
        m.def_end_at, m.def_ends = charge.def_end, m.def_ends + 1
    end
    if teleport.last ~= m.tp_last then
        m.tp_last, m.tp = teleport.last, m.tp + 1
    end
    local present = {}
    for _, enemy in ipairs(enemy_list()) do
        local t = enemy_watch.list[enemy]
        local in_def = t ~= nil and t.sim < t.max_sim
        present[enemy] = true
        local ep = D.def[enemy]
        if in_def and ep == nil then
            D.def[enemy] = { start = now, last = now, speed = speed2d(enemy), name = player_name(enemy) }
        elseif in_def then
            ep.last = now
        elseif ep ~= nil then
            D.end_def(enemy, ep, now)
        end
        local s = exposure.sight[enemy]
        local sees = s ~= nil and now >= s.last and now - s.last <= D.sight_hold
        local v = D.vis[enemy]
        local we = v ~= nil and now >= v.last and now - v.last <= D.every * 2
        local E = D.duel[enemy]
        if E == nil and (sees or we) then
            E = D.open(enemy, lp, now)
        end
        if E ~= nil then
            E.ticks = E.ticks + 1
            if sees or we then
                E.last = now
            end
            if sees and E.he == nil then
                E.he = now
            end
            if we and E.we == nil then
                E.we = now
            end
            if in_def then
                E.def_ticks = E.def_ticks + 1
                if not E.in_def then
                    E.def_n = E.def_n + 1
                end
            end
            E.in_def = in_def
            E.top = max(E.top, speed2d(enemy))
            E.air = E.air or not on_ground(enemy)
        end
    end
    for enemy, ep in pairs(D.def) do
        if not present[enemy] then
            D.end_def(enemy, ep, now)
        end
    end
    for enemy, E in pairs(D.duel) do
        if now < E.last or now - E.last > D.duel_gap then
            D.close(enemy, "ayrildi")
        end
    end
end

-- net_update_end'de tickbase en yuksek degerinin 2+ tick gerisinde mi (NYKLE Yaw'in yeri; karsilastirma icin).
D.tb_check = function(field)
    local lp = local_player()
    local tb = lp ~= nil and prop(lp, "m_nTickBase") or nil
    if not finite(tb) then
        return
    end
    local key = field .. "_max"
    if abs(tb - D.tb[key]) > 64 then
        D.tb[key] = tb
    end
    D.tb[field] = D.tb[key] - tb >= 2
    D.tb[key] = max(D.tb[key], tb)
end

D.header = function()
    local rules = try(entity.get_game_rules)
    local played = rules ~= nil and prop(rules, "m_totalRoundsPlayed") or nil
    local lp = local_player()
    local team = lp ~= nil and prop(lp, "m_iTeamNum") or nil
    local latency = try(client.latency)
    return ("[%s] dbg ===== round %s | %s | sen %s | ping %s ====="):format(SCRIPT,
        finite(played) and tostring(round(played) + 1) or "?", tostring(try(globals.mapname) or "?"),
        team == 2 and "T" or (team == 3 and "CT" or "?"), finite(latency) and ("%dms"):format(round(latency * 1000)) or "?")
end

D.settings = function()
    return ("[%s] dbg ayarlar: tick %d | rage %s, hc %s, MD %s (%s) | DT %s, HS %s, DT fake lag %s | fake lag %s / %s | maxshift %s | lua: onerilen %s, sniper %s, auto exploit %s, gercek kayit bekle %s | air strafe %s, jump scout %s | accuracy boost %s, delay shot %s, quick stop %s, ping spike %s"):format(
        SCRIPT, round(1 / tick_interval()), D.setting("RAGE", "Aimbot", "Enabled"),
        D.setting("RAGE", "Aimbot", "Minimum hit chance"), tostring(get("min_damage")), tostring(get("weapon_type")),
        tostring(get("doubletap")), tostring(get("hideshots")), tostring(get("dt_fakelag")),
        D.setting("AA", "Fake lag", "Amount"), D.setting("AA", "Fake lag", "Limit"), tostring(get("maxshift")),
        tostring(on(menu.recommended)), tostring(menu.sniper_exploit ~= nil and menu.sniper_exploit:get() or "?"),
        tostring(on(menu.auto_exploit)), tostring(on(menu.wait_real)),
        refs.air_strafe ~= nil and tostring(user_value("air_strafe")) or "?", tostring(on(menu.jump_scout)),
        -- V1.0.54: GameSense'in dogruluk ayarlari ve ping spike (loglarda backtrack hep 0t: GS'nin kendi degeri).
        D.setting("RAGE", "Other", "Accuracy boost", "Aimbot"), D.setting("RAGE", "Other", "Delay shot", "Aimbot"),
        D.setting_all("RAGE", "Other", "Quick stop", "Aimbot"), D.setting_all("MISC", "Miscellaneous", "Ping spike"))
        -- V1.0.102 (istek: "ince yerlerden vurabileyim"): aimbot'un hangi noktalara bakabildigi senin config'inden gelir
        -- (lua dokunmuyor); hangi silah grubunun degeri oldugu ayni satirdaki parantezde.
        .. (" | hitbox %s, multipoint %s (%s), unsafe %s, autowall %s, prefer body %s, body on peek %s, prefer safe (senin) %s, fake peek %s"):format(
            D.setting("RAGE", "Aimbot", "Target hitbox"), D.setting("RAGE", "Aimbot", "Multi-point"),
            D.setting("RAGE", "Aimbot", "Multi-point scale"), D.setting("RAGE", "Aimbot", "Avoid unsafe hitboxes"),
            D.setting("RAGE", "Aimbot", "Automatic penetration"), D.setting("RAGE", "Aimbot", "Prefer body aim", "Other"),
            D.setting("RAGE", "Aimbot", "Force body aim on peek"), tostring(user_value("prefer_safe")),
            D.setting_all("AA", "Other", "Fake peek"))
end

D.reset = function()
    D.vis, D.duel, D.def, D.round_def, D.last_def, D.shots, D.my, D.nxt = {}, {}, {}, {}, {}, {}, nil, {}
end

listen("setup_command", protect("detailed log", function()
    if not D.on() then
        return
    end
    local lp = local_player()
    if lp == nil or not alive(lp) then
        return
    end
    local now = tickcount()
    -- V1.0.54: her tick cagrilir; her dusman kendi siranda 4 tick'te bir taranir (D.nxt).
    D.scan_tick = now
    D.scan(lp, now)
    D.track(lp, now)
end))

listen("net_update_end", protect("detailed log net_update_end", function()
    if D.on() then
        D.tb_check("net")
    end
end))

listen("aim_fire", protect("detailed log aim_fire", function(e)
    if not D.on() then
        return
    end
    local target = finite(e.target) and e.target or nil
    if target == nil then
        return
    end
    for enemy, v in pairs(D.vis) do
        if enemy == target then
            v.fired = v.fired + 1
        else
            v.other = v.other + 1
        end
    end
    local lp = local_player()
    if lp ~= nil then
        local now = tickcount()
        local E = D.open(target, lp, now)
        E.our_shots, E.last, E.we = E.our_shots + 1, now, E.we or now
        E.pend = (E.pend or 0) + 1
    end
    local shot = e.id ~= nil and resolver.shots[e.id] or nil
    if shot ~= nil then
        shot.dbg = D.fire_info(e, target)
    end
end))

listen("aim_hit", protect("detailed log aim_hit", function(e)
    local E = finite(e.target) and D.duel[e.target] or nil
    if E ~= nil then
        E.our_hits = E.our_hits + 1
        E.pend = max(0, (E.pend or 0) - 1)
    end
end))

-- V1.0.60: sonucu bekleyen atis sayisi (olduren isabet ancak bekleyen atis varken sayilir).
listen("aim_miss", protect("detailed log aim_miss", function(e)
    local E = finite(e.target) and D.duel[e.target] or nil
    if E ~= nil then
        E.pend = max(0, (E.pend or 0) - 1)
    end
end))

listen("weapon_fire", protect("detailed log weapon_fire", function(e)
    if not D.on() then
        return
    end
    local shooter = userid_index(e.userid)
    if shooter == nil or shooter == local_player() or not is_enemy(shooter) then
        return
    end
    local last = D.shots[shooter]
    D.shots[shooter] = { prev = last ~= nil and last.last or nil, last = realtime() }
    local E = D.duel[shooter]
    if E ~= nil then
        E.his_shots = E.his_shots + 1
    end
end))

listen("player_hurt", protect("detailed log player_hurt", function(e)
    if not D.on() then
        return
    end
    local lp = local_player()
    if lp == nil or userid_index(e.userid) ~= lp then
        return
    end
    local attacker = userid_index(e.attacker)
    if attacker == nil or attacker == lp or not is_enemy(attacker) or NON_BULLET_DAMAGE[tostring(e.weapon)] then
        return
    end
    local damage = tonumber(e.dmg_health) or 0
    local m = D.mine()
    local since_tp = realtime() - teleport.last
    if since_tp >= 0 and since_tp <= 1.5 then
        m.tp_hit = m.tp_hit + 1
    end
    local E = D.duel[attacker]
    if E ~= nil then
        E.his_hits, E.his_dmg = E.his_hits + 1, E.his_dmg + damage
    end
    local gap = ""
    local shots = D.shots[attacker]
    if shots ~= nil and shots.prev ~= nil and shots.last >= shots.prev and shots.last - shots.prev < 1 then
        local d = shots.last - shots.prev
        gap = (" | son iki atisi arasi %.2fs%s"):format(d, d < 0.2 and " (DT)" or "")
    end
    local v, now = D.vis[attacker], tickcount()
    local mine = "sen onu vuramiyordun"
    if v ~= nil and now >= v.last and now - v.last <= D.vis_gap then
        mine = ("sen onu %.2fs vurulabilir gordun, %d ates"):format((v.last - v.first) * tick_interval(), v.fired)
        -- V1.0.109 (log denetimi): vurulabilirken hic sikmadiysan sebebi bu satirda (dbg sikmadi satiri ancak
        -- D.see_after sn sonra ve gorunurluk basina bir kez yaziliyordu; vuruldugun andaki sebep yoktu).
        if v.fired == 0 then
            mine = mine .. " | sikmama sebebi: " .. D.why(attacker, v, lp)
        end
    end
    -- V1.0.50: her vurulmada duvardan mi geldi (iz): duvardan kafa olumlerinin payini olcmek icin payda (acik / duvar).
    local wall = ""
    if trace_available then
        local eye = eye_of(attacker)
        local spot = hitbox_of(lp, e.hitgroup == 1 and 0 or (e.hitgroup == 3 and 2 or 5))
        if eye ~= nil and spot ~= nil then
            local fraction, hit = trace_line(attacker, eye, spot)
            if finite(fraction) then
                wall = (fraction < 0.97 and hit ~= lp) and " | iz duvardan" or " | iz acik"
            end
        end
    end
    print(("[%s] dbg vurulma-detay: %s %s -%d %s%s | %s | %s%s | %s | %s"):format(SCRIPT, player_name(attacker),
        HITGROUPS[e.hitgroup] or "?", round(damage), tostring(e.weapon or "?"), wall, D.where(attacker, lp), D.rec(attacker), gap,
        mine, D.me(lp, attacker)))
end))

listen("player_death", protect("detailed log player_death", function(e)
    if not D.on() then
        return
    end
    local lp = local_player()
    if lp == nil then
        return
    end
    local victim, attacker = userid_index(e.userid), userid_index(e.attacker)
    local function yes(v)
        return v == true or v == 1
    end
    local tags = {}
    if yes(e.headshot) then
        tags[#tags + 1] = "headshot"
    end
    if finite(e.penetrated) and e.penetrated > 0 then
        tags[#tags + 1] = ("duvardan (%d)"):format(e.penetrated)
    end
    if yes(e.noscope) then
        tags[#tags + 1] = "noscope"
    end
    if yes(e.thrusmoke) then
        tags[#tags + 1] = "smoke icinden"
    end
    if yes(e.attackerblind) then
        tags[#tags + 1] = "kor"
    end
    local tag = #tags > 0 and (" " .. table.concat(tags, ", ")) or ""
    if victim == lp then
        if attacker ~= nil and attacker ~= lp then
            print(("[%s] dbg olum-detay: %s %s%s | %s | %s | %s"):format(SCRIPT, player_name(attacker),
                tostring(e.weapon or "?"), tag, D.where(attacker, lp), D.rec(attacker), D.me(lp, attacker)))
            D.close(attacker, "oldun")
        end
        D.close_all("sen oldun")
        D.vis = {}
    elseif attacker == lp and victim ~= nil then
        print(("[%s] dbg kill-detay: %s %s%s | %s"):format(SCRIPT, player_name(victim), tostring(e.weapon or "?"), tag,
            D.where(victim, lp)))
        -- V1.0.60: player_death aim_hit'ten once gelir; olduren isabet duello kapanmadan sayilir (v58'de 9/9
        -- "oldurdun" duellosu "0 isabet" yaziyordu). Sadece sonucu bekleyen aimbot atisi varken ve mermili silahla.
        local E = D.duel[victim]
        local gun = tostring(e.weapon or "")
        gun = gun ~= "" and not gun:find("grenade", 1, true) and not gun:find("inferno", 1, true)
            and not gun:find("molotov", 1, true) and not gun:find("knife", 1, true) and not gun:find("bayonet", 1, true)
            and not gun:find("taser", 1, true)
        if E ~= nil and gun and (E.pend or 0) > 0 and E.our_shots > E.our_hits then
            E.our_hits = E.our_hits + 1
        end
        D.close(victim, "oldurdun")
    elseif victim ~= nil then
        D.close(victim, "baskasi oldurdu")
    end
end))

-- V1.0.54: olum aninda temizlik (detayli log olum satirindan sonra, AFK / fake duck durumu o satirda dogru kalsin).
listen("player_death", protect("dead cleanup", function(e)
    local lp = local_player()
    if lp ~= nil and userid_index(e.userid) == lp then
        own.dead_cleanup()
    end
end))

listen("round_end", protect("detailed log round_end", function(e)
    if not D.on() then
        return
    end
    local lp = local_player()
    local team = lp ~= nil and prop(lp, "m_iTeamNum") or nil
    local winner = tonumber(e.winner)
    if winner ~= 2 and winner ~= 3 then
        print(("[%s] dbg round sonu: kazanan yok (oyun basi / yeniden baslatma)"):format(SCRIPT))
        return
    end
    print(("[%s] dbg round sonu: %s kazandi%s"):format(SCRIPT, winner == 2 and "T" or "CT",
        (finite(team) and winner == team) and " (senin takimin)" or ""))
end))

-- V1.0.64: round ozeti / sifirlama tek fonksiyonda (round_start, DM dogusu, harita degisimi); no_header: baslik yazilmaz.
D.round_begin = function(no_header)
    if D.on() then
        D.close_all("round bitti")
        for enemy, ep in pairs(D.def) do
            D.end_def(enemy, ep, tickcount())
        end
        for name, r in pairs(D.round_def) do
            print(("[%s] dbg def ozeti: %s %d kez, toplam %dt, ort %.1ft, en uzun %dt, %d tanesi hareketliyken"):format(
                SCRIPT, name, r.n, r.ticks, r.ticks / r.n, r.longest, r.moving))
        end
        local m = D.my
        if m ~= nil and m.ticks > 0 then
            local extra = ""
            if m.switching > 0 or m.knife > 0 then
                extra = (" (silah degisirken %d, bicakli yakinken %d)"):format(m.switching, m.knife)
            end
            -- V1.0.109: AA durumu basina tick (toplam/goruluyorken), cok olandan aza.
            local states = {}
            for _, state in ipairs(m.st_order or {}) do
                states[#states + 1] = state
            end
            table.sort(states, function(a, b)
                return m.st[a] > m.st[b] or (m.st[a] == m.st[b] and a < b)
            end)
            for i, state in ipairs(states) do
                states[i] = ("%s %d/%d"):format(state, m.st[state], m.st_seen[state])
            end
            print(("[%s] dbg sen ozeti: %d tick canli, DT acik %d | defensive zorlanan %d tick%s, gorulen: setup %d / predict %d / net_update %d, zorlanip gorulen %d | teleport %d, sonrasi 1.5 sn icinde vurulma %d%s | yarim sarj %d tick (goruluyorken %d), sarj pozu %d, defensive bitisi %d | sarj tavani %d, taban farki %d%s | lby taraf %d/%d%s"):format(
                SCRIPT, m.ticks, m.dt, m.forced, extra, m.setup, m.pred, m.net, m.both, m.tp, m.tp_hit,
                teleport.off and " (teleport bu harita kapali)" or "", m.partial, m.partial_seen, m.pose, m.def_ends,
                charge.full or 0, (charge.base or charge.offset or 0) - (charge.offset or 0),
                (charge.low_fixes or 0) > 0 and (", taban duzeltildi %d kez"):format(charge.low_fixes) or "",
                own.aa.lby_same, own.aa.lby_n,
                #states > 0 and (" | durum tick (toplam/goruluyorken): " .. table.concat(states, ", ")) or ""))
            charge.low_fixes = 0
            -- V1.0.53: LBY taraf uyumu round basina (yakin %50 = sizinti yok; %90+ ya da %10- = LBY tarafi ele veriyor).
            own.aa.lby_same, own.aa.lby_n = 0, 0
        end
        -- V1.0.20: harita basinda round_start arka arkaya iki kez geliyor; arada satir yoksa ayni baslik
        -- ikinci kez yazilmaz.
        if not no_header then
            local header = D.header()
            if header ~= D.last_header or nlog.count ~= D.header_count then
                print(header)
            end
            D.last_header, D.header_count = header, nlog.count
        end
    end
    D.reset()
    if D.on() then
        K.perf.report()
    end
    -- V1.0.91: dosya burada hemen yazilmaz. DM'de round isleri dogus aninda calisir (60 sn'de bir): 1-3 MB'lik log
    -- dosyasinin tamami tam fight baslarken bastan yaziliyordu. Istek birakilir; olunce / donma suresinde hemen,
    -- canliyken en gec 5 dakikada bir yazilir (bkz. "log save").
    nlog.want = true
end

listen("round_start", protect("detailed log round_start", function()
    D.round_begin(false)
end))

-- V1.0.64: DM (round_start yok): yerel oyuncu dogdugunda, son round baslangicindan 60 sn gectiyse round isleri calisir.
listen("player_spawn", protect("dm round", function(e)
    local lp = local_player()
    if own.round_seen or lp == nil or userid_index(e.userid) ~= lp then
        return
    end
    local now = realtime()
    if own.round_at ~= nil and now >= own.round_at and now - own.round_at <= 60 then
        return
    end
    own.round_begin()
    D.round_begin(false)
end))

listen("level_init", protect("detailed log level_init", function()
    D.round_begin(true)
    if D.on() then
        print(("[%s] dbg ===== harita %s ====="):format(SCRIPT, tostring(try(globals.mapname) or "?")))
        print(D.settings())
    end
    nlog.save()
end))

-- Dosya: degisiklik varsa en gec save_every sn'de bir (menu kapaliyken de), kapanista hemen.
-- V1.0.40: canliyken (round icinde) 5 dk'da bir; oluyken / donma suresinde dakikada bir (buyuk dosyayi her dakika
-- yazmak oyun icinde takilma yapiyordu).
listen("paint_ui", protect("log save", function()
    local now = realtime()
    local lp = local_player()
    local rules = try(entity.get_game_rules)
    local freeze = rules ~= nil and prop(rules, "m_bFreezePeriod") or nil
    local live = lp ~= nil and alive(lp) and freeze ~= 1 and freeze ~= true
    local every = live and 300 or nlog.save_every
    -- V1.0.95 (V1.0.94 logu: dosya 700 KB olunca tek yazim 120-470 ms; canliyken 5 dakika kurali iki kez fight
    -- ortasinda 120 / 208 ms'lik takilma yapti): canliyken sadece ortada gorunen (dormant olmayan) rakip yokken
    -- yazilir. Olunce, donma suresinde, harita degisince ve kapanista eskisi gibi hemen.
    if live and nlog.dirty and now >= nlog.saved and now - nlog.saved >= every then
        for _, enemy in ipairs(try(entity.get_players, true) or {}) do
            if alive(enemy) and not dormant(enemy) then
                return
            end
        end
    end
    if nlog.dirty and (now < nlog.saved or now - nlog.saved >= every or (nlog.want and not live)) then
        nlog.save()
    end
end))

listen("shutdown", protect("log save", function()
    nlog.save()
end))

if D.on() then
    print(("[%s] detayli log acik: hepsini almak icin Home > Console > Copy all logs (panoya) ya da Print all logs (konsola); dosya: %s (CS:GO klasoru)"):format(
        SCRIPT, nlog.file))
    print(D.settings())
end
end

-------------------------------------------------------------------------------
-- Yuk olcumu (V1.0.91): kare suresi, lua'nin payi, takilmalar (bkz. K.perf, protect)
-------------------------------------------------------------------------------
K.perf.init = function()
    local P = K.perf
    P.frames, P.sum, P.max, P.over50, P.over200, P.lua, P.since, P.last_hitch = 0, 0, 0, 0, 0, 0, realtime(), -1000
    -- V1.0.94: can ozeti icin hic sifirlanmayan toplamlar (round ozeti sayaclari sifirlayinca "kare ort 0.0" yaziyordu).
    P.tf, P.ts, P.t50 = 0, 0, 0

    -- Son karenin suresi (sn).
    -- V1.0.97 (V1.0.96 logu: "kare 100 ms | lua 296 ms": lua o karede tek basina 296 ms surdugu halde kare 100 ms
    -- gorunuyordu): motorun kare suresi ~100 ms'de kesiliyor, 100 ms'den uzun her donma 100 ms sayiliyordu ve
    -- "200 ms ustu" hic dolmuyordu. Artik iki paint arasindaki duvar saati (client.timestamp) kullanilir; saat yoksa
    -- ya da ilerlemediyse eskisi gibi absoluteframetime, o da yoksa frametime. Harita yuklenirken sayilmaz.
    local function frame_seconds()
        local stamp = P.stamp
        if stamp ~= nil then
            local now = stamp()
            local last = P.last_paint
            P.last_paint = now
            if last ~= nil and finite(now) and now > last then
                return (now - last) / 1000
            end
        end
        local v = try(globals.absoluteframetime)
        if finite(v) and v > 0 then
            return v
        end
        return frametime()
    end

    listen("level_init", protect("yuk olcumu level_init", function()
        P.last_paint = nil
    end))

    -- Her karede bir kez: gecen karenin suresi ve o karede lua'nin harcadigi sure.
    P.frame_end = function()
        local ms = frame_seconds() * 1000
        local lua, top, name = P.frame, P.frame_top, P.frame_name
        P.frame, P.frame_top, P.frame_name = 0, 0, nil
        if not finite(ms) or ms <= 0 or ms > 5000 then
            return
        end
        P.frames, P.sum, P.lua = P.frames + 1, P.sum + ms, P.lua + lua
        P.tf, P.ts = P.tf + 1, P.ts + ms
        if ms > P.max then
            P.max = ms
        end
        if ms >= 50 then
            P.over50 = P.over50 + 1
            P.t50 = P.t50 + 1
        end
        if ms >= 200 then
            P.over200 = P.over200 + 1
        end
        -- Takilma: 100 ms'den uzun kare, en fazla 5 sn'de bir satir. Menu acikken / oluyken yazilmaz.
        local now = realtime()
        local lp = local_player()
        if ms >= 100 and on(menu.enabled) and on(menu.debug_log) and lp ~= nil and alive(lp) and try(ui.is_menu_open) ~= true
            and (now < P.last_hitch or now - P.last_hitch >= 5) then
            P.last_hitch = now
            print(("[%s] dbg takilma: kare %d ms | lua %d ms%s | %d dusman, durum %s"):format(SCRIPT, round(ms), round(lua),
                (name ~= nil and top >= 4) and (" (en agir: %s %d ms)"):format(name, round(top)) or "",
                #enemy_list(), tostring(current.state)))
        end
    end

    -- Round ozeti ve sifirlama.
    P.report = function()
        local seconds = realtime() - P.since
        if P.frames >= 64 and seconds > 1 then
            -- En cok sure harcayan uc olay fonksiyonu ve 8 ms ustu cagrilar.
            local a, b, c = nil, nil, nil
            local slow, slow_name, slow_max = 0, nil, 0
            for _, name in ipairs(P.order) do
                local rec = P.t[name]
                if a == nil or rec.ms > P.t[a].ms then
                    a, b, c = name, a, b
                elseif b == nil or rec.ms > P.t[b].ms then
                    b, c = name, b
                elseif c == nil or rec.ms > P.t[c].ms then
                    c = name
                end
                slow = slow + rec.slow
                if rec.max > slow_max then
                    slow_name, slow_max = name, rec.max
                end
            end
            local function part(name)
                return (name ~= nil and P.t[name].ms > 0) and ("%s %d"):format(name, round(P.t[name].ms)) or nil
            end
            local tops = {}
            for _, name in ipairs({ a, b, c }) do
                local text = part(name)
                if text ~= nil then
                    tops[#tops + 1] = text
                end
            end
            local ok_m, kb = pcall(collectgarbage, "count")
            local avg = P.sum / P.frames
            -- V1.0.94: setup_command'in ic bolumleri (ms).
            local inner = {}
            for _, name in ipairs(P.SECTIONS) do
                if (P.s[name] or 0) > 0 then
                    inner[#inner + 1] = ("%s %d"):format(name, round(P.s[name]))
                end
            end
            -- V1.0.109: try() hatalari (bkz. K.tries).
            local tries = K.tries
            local fails = tries.fail > 0 and (" | api hatasi %d (ilk: %s)"):format(tries.fail,
                tostring(tries.first or "?"):sub(1, 120)) or ""
            tries.fail, tries.first = 0, nil
            print(("[%s] dbg yuk: %d kare, ort %.1f ms (%d fps), en uzun %d ms, 50 ms ustu %d, 200 ms ustu %d | lua %d ms / %d sn (%%%.1f) | en agir: %s | 8 ms ustu cagri %d%s%s%s%s"):format(
                SCRIPT, P.frames, avg, round(1000 / max(0.001, avg)), round(P.max), P.over50, P.over200, round(P.lua),
                round(seconds), P.lua / (seconds * 10), #tops > 0 and table.concat(tops, ", ") or "olculemedi",
                slow, slow_name ~= nil and (" (en uzun: %s %d ms)"):format(slow_name, round(slow_max)) or "",
                (ok_m and finite(kb)) and (" | bellek %.1f MB"):format(kb / 1024) or "",
                #inner > 0 and (" | setup_command ici: " .. table.concat(inner, ", ")) or "", fails))
        end
        for _, name in ipairs(P.SECTIONS) do
            P.s[name] = 0
        end
        for _, name in ipairs(P.order) do
            local rec = P.t[name]
            rec.ms, rec.max, rec.slow = 0, 0, 0
        end
        P.frames, P.sum, P.max, P.over50, P.over200, P.lua, P.since = 0, 0, 0, 0, 0, 0, realtime()
    end

    listen("paint", protect("yuk olcumu", function()
        P.frame_end()
    end))
end
K.perf.init()

-------------------------------------------------------------------------------
-- Duello danismani (V1.0.90)
-------------------------------------------------------------------------------
-- Istek: "ne zaman savunma ne zaman saldiri yaptigimi anlamasi lazim hilenin; karsimdaki kisiyi oldurebileceksem saldir
-- desin, olduremeyeceksem savunmaya gecmelisin onerisinde bulunmali; bunu da guzel bir hud'da planlarsan guzel olur".
-- Veri: 5196 GameSense duellosu (3039'u kill ya da olumle bitti). Kazanma orani: sadece sen onu gorduysen %74, ikiniz
-- de gorduyseniz %51 (kimin once gordugu fark etmiyor), sadece o seni gorduyse 0 kill / 432 olum; rakip duruyorsa %61,
-- hareketliyse %45; rakip 40+ birim yukaridaysa %40, ayni seviyede %49; rakibin defensive payi %0 iken %58, %51+ iken
-- %30; rakibin cani eksikse artar, daha once seni oldurduyse duser. Bunlardan lojistik regresyon (K.adv.W). Dosya
-- bazinda 5 kat capraz dogrulama: tahmin %35 alti -> gercek %26, %35-45 -> %44, %45-55 -> %49, %55-65 -> %59, %65
-- ustu -> %72. Sonradan gelen loglarda (egitimde olmayan 342 duello): SAVUN dedigi yerde gercek %35, DENK %49,
-- SALDIR %56.
-- Gosterge: SALDIR (tahmin >= %55), DENK, SAVUN (< %45) + tahmin + en agir iki sebep. Silah hazir degilse (surgu,
-- sarjor, silah degisimi, elde bicak / bomba) her zaman SAVUN. Sadece gosterir; hicbir ayari degistirmez. Her
-- "dbg duello" satirina o karsilasmadaki ilk oneri yazilir ("oneri"): sonraki loglarda tutup tutmadigi olculur.
K.adv = { enc = {}, hist = {}, out = nil, can = nil, EVERY = 4, SIGHT = 12, CAN = 8, GAP = 64, MIN_DAMAGE = 10,
    HIGH = 0.55, LOW = 0.45,
    W = { bias = 0.10, his = -0.28, mine = 0.18, none = -0.13, near = -0.13, far = 0.13, high = -0.23, still = 0.60,
        fast = 0.09, hurt = 0.51, weak = 0.26, taser = -0.17, knife = 0.53, other = 0.34, def_some = -0.25,
        def_most = -0.87, hist = 0.36 },
    TEXT = { his = "SENI GORUYOR, SEN VURAMIYORSUN", mine = "SEN GORUYORSUN, O GORMUYOR", near = "COK YAKIN",
        far = "UZAK", high = "RAKIP YUKARDA", still = "RAKIP DURUYOR", hurt = "RAKIBIN CANI EKSIK",
        weak = "RAKIBIN CANI 50 ALTI", taser = "ZEUS'LU", knife = "BICAKLI", other = "SNIPER'I YOK",
        def_some = "RAKIP DEFENSIVE KULLANIYOR", def_most = "RAKIP DEFENSIVE'DE",
        unready = "SILAH HAZIR DEGIL", lethal = "OLDURECEK ATIS VAR" },
    SNIPER = { CWeaponSSG08 = true, CWeaponAWP = true, CWeaponSCAR20 = true, CWeaponG3SG1 = true } }
K.adv.init = function()
    local A = K.adv
    local W, TEXT = A.W, A.TEXT
    -- V1.0.91 (kullanici: "oyun donuyo fight esnasinda"): danisman tick basina bellek ayirmaz. Katkilar iki sabit dizide
    -- (agirlik, yazi), sonuc tablosu ve sebep dizisi yeniden kullanilir, siralama yerine en agir iki katki dogrudan
    -- secilir; degerlendirme 4 tick'te bir (iz taramasiyla ayni tick), aradaki tick'lerde sadece sayaclar ilerler.
    local pw, pt, pn = {}, {}, 0
    local out = { label = "DENK", model = "DENK", p = 0.5, reasons = {}, rn = 0, unready = false, enemy = nil, contact = false }
    local f = {}
    local hist_text = { k = -1, d = -1, text = nil }

    local function add(w, text)
        pn = pn + 1
        pw[pn], pt[pn] = w, text
        return w
    end

    -- Onerinin yonundeki en agir katki (skip: daha once secilen).
    local function heaviest(label, skip)
        local best, best_score = 0, 0
        for i = 1, pn do
            if i ~= skip then
                local w = pw[i]
                local score = label == "SALDIR" and w or (label == "SAVUN" and -w or abs(w))
                if score > best_score then
                    best, best_score = i, score
                end
            end
        end
        return best
    end

    -- f: { state = "none" | "his" | "mine" | "both", dist, h, speed, hp, class, share (0-1 ya da nil), def_hint, k, d,
    --      ready, lethal }. Donus: yeniden kullanilan sonuc tablosu { label, p, reasons, unready }.
    A.eval = function(f)
        pn = 0
        local z = W.bias
        if f.state == "his" then
            z = z + add(W.his, TEXT.his)
        elseif f.state == "mine" then
            z = z + add(W.mine, TEXT.mine)
        elseif f.state ~= "both" then
            z = z + W.none
        end
        if f.dist < 300 then
            z = z + add(W.near, TEXT.near)
        elseif f.dist >= 700 then
            z = z + add(W.far, TEXT.far)
        end
        if f.h >= 40 then
            z = z + add(W.high, TEXT.high)
        end
        if f.speed < 5 then
            z = z + add(W.still, TEXT.still)
        elseif f.speed >= 100 then
            z = z + W.fast
        end
        if f.hp < 50 then
            z = z + add(W.hurt + W.weak, TEXT.weak)
        elseif f.hp < 100 then
            z = z + add(W.hurt, TEXT.hurt)
        end
        local class = f.class
        if class == "CWeaponTaser" then
            z = z + add(W.taser, TEXT.taser)
        elseif class == "CKnife" or class == "CKnifeGG" then
            z = z + add(W.knife, TEXT.knife)
        elseif class ~= nil and not A.SNIPER[class] then
            z = z + add(W.other, TEXT.other)
        end
        if f.share ~= nil and f.share > 0.5 then
            z = z + add(W.def_most, TEXT.def_most)
        elseif (f.share ~= nil and f.share > 0) or (f.share == nil and f.def_hint) then
            z = z + add(W.def_some, TEXT.def_some)
        end
        local k, d = f.k or 0, f.d or 0
        if k ~= d then
            if hist_text.k ~= k or hist_text.d ~= d then
                hist_text.k, hist_text.d = k, d
                hist_text.text = k > d and ("ONA KARSI %d-%d ONDESIN"):format(k, d)
                    or ("SENI %d KEZ OLDURDU (%d-%d)"):format(d, k, d)
            end
            z = z + add(W.hist * hypothesis.own.ln((k + 1) / (d + 1)), hist_text.text)
        end
        -- 1 / (1 + e^-z); math.exp'e dayanmadan (bkz. hypothesis.own.ln notu).
        local p = 1 / (1 + 2.718281828459045 ^ (-z))
        local label = p >= A.HIGH and "SALDIR" or (p < A.LOW and "SAVUN" or "DENK")
        -- model: tahminin kendi etiketi (loga bu yazilir; "silah hazir degil" zorlamasi gostergede kalir).
        out.model = label
        local reasons, rn = out.reasons, 0
        if not f.ready then
            label, rn = "SAVUN", 1
            reasons[1] = TEXT.unready
        elseif f.lethal and label ~= "SAVUN" then
            rn = 1
            reasons[1] = TEXT.lethal
        end
        -- Sebepler: onerinin yonundeki en agir katkilar (DENK'te buyuklugune gore), toplam en fazla iki satir.
        local first = heaviest(label, 0)
        if first > 0 then
            rn = rn + 1
            reasons[rn] = pt[first]
            if rn < 2 then
                local second = heaviest(label, first)
                if second > 0 then
                    rn = rn + 1
                    reasons[rn] = pt[second]
                end
            end
        end
        for i = rn + 1, out.rn do
            reasons[i] = nil
        end
        out.label, out.p, out.rn, out.unready = label, p, rn, not f.ready
        return out
    end

    A.key = function(ent)
        return player_id(ent) or player_name(ent)
    end

    A.reset = function()
        A.enc, A.out, A.can, A.keys = {}, nil, nil, {}
    end
    A.keys = {}

    -- Su an gozunden rakibe mermi geciyor mu (kafa, gogus, mide). Sonuc A.can'da tutulur.
    local HITBOXES = { 0, 5, 3 }
    local function reach(lp, enemy, now, hp)
        local c = A.can
        if c == nil then
            c = { enemy = nil, at = -1000, lethal = false }
            A.can = c
        end
        if c.enemy ~= enemy then
            c.enemy, c.at, c.lethal = enemy, -1000, false
        end
        local eye, class = eye_of(lp), current.weapon
        local best = 0
        if eye ~= nil and class ~= nil and not MELEE[class] and class ~= "CC4" and not is_grenade(class) then
            for i = 1, 3 do
                local point = hitbox_of(enemy, HITBOXES[i])
                local damage = point ~= nil and bullet_damage(lp, eye, point, enemy) or nil
                if damage ~= nil and damage > best then
                    best = damage
                end
                if best >= hp then
                    break
                end
            end
        end
        if best >= A.MIN_DAMAGE then
            c.at = now
        end
        c.lethal = best >= hp
    end

    A.update = function(lp)
        local now = tickcount()
        -- Eski karsilasmalar 64 tick'te bir temizlenir.
        if now >= (A.sweep or 0) or now < (A.sweep or 0) - 128 then
            A.sweep = now + 64
            for enemy, e in pairs(A.enc) do
                if now < e.last or now - e.last > A.GAP then
                    A.enc[enemy] = nil
                end
            end
        end
        local enemy = aa_threat()
        if enemy == nil or dormant(enemy) or not alive(enemy) then
            A.out = nil
            return
        end
        local e = A.enc[enemy]
        if e ~= nil and (now < e.last or now - e.last > A.GAP) then
            A.enc[enemy], e = nil, nil
        end
        -- Degerlendirme tick'i: 4 tick'te bir ya da hedef degisince.
        local due = out.enemy ~= enemy or now >= (A.next or 0) or now < (A.next or 0) - 2 * A.EVERY
        local hp
        if due then
            hp = prop(enemy, "m_iHealth")
            hp = (finite(hp) and hp > 0) and hp or 100
            reach(lp, enemy, now, hp)
        end
        local c = A.can
        local can = c ~= nil and c.enemy == enemy and now >= c.at and now - c.at <= A.CAN
        local s = exposure.sight[enemy]
        local sees = s ~= nil and now >= s.last and now - s.last <= A.SIGHT
        local fresh = false
        if e == nil and (sees or can) then
            e = { last = now, ticks = 0, def = 0, top = 0 }
            A.enc[enemy] = e
            fresh = true
        end
        local rec = enemy_watch.list[enemy]
        local in_def = rec ~= nil and finite(rec.sim) and finite(rec.max_sim) and rec.sim < rec.max_sim
        if e ~= nil then
            if sees or can then
                e.last = now
                -- Canli durum: ikiniz de -> both, sadece o -> his, sadece sen -> mine. Arada ikisi de yoksa (siperin
                -- arkasina gecti) son durum kalir.
                e.state = (sees and can) and "both" or (sees and "his" or "mine")
            end
            e.ticks = e.ticks + 1
            e.def = e.def + (in_def and 1 or 0)
        end
        if not due and not fresh then
            A.out = out
            return
        end
        if hp == nil then
            hp = prop(enemy, "m_iHealth")
            hp = (finite(hp) and hp > 0) and hp or 100
        end
        A.next = now + A.EVERY
        local mine, theirs = origin_of(lp), origin_of(enemy)
        if mine == nil or theirs == nil then
            A.out = nil
            return
        end
        local speed, state, share = speed2d(enemy), "none", nil
        if e ~= nil then
            e.top = max(e.top, speed)
            state, speed = e.state or "none", e.top
            if e.ticks >= 8 then
                share = e.def / e.ticks
            end
        end
        local class = current.weapon
        local armed = class ~= nil and not MELEE[class] and class ~= "CC4" and not is_grenade(class)
        -- Rakibin kimligi (Steam ID) 512 tick'te bir yenilenir.
        local kc = A.keys[enemy]
        if kc == nil or now < kc.tick or now - kc.tick > 512 then
            kc = { key = A.key(enemy), tick = now }
            A.keys[enemy] = kc
        end
        local h = kc.key ~= nil and A.hist[kc.key] or nil
        local dx, dy, dz = theirs.x - mine.x, theirs.y - mine.y, theirs.z - mine.z
        f.state, f.dist, f.h, f.speed, f.hp = state, sqrt(dx * dx + dy * dy + dz * dz), dz, speed, hp
        f.class, f.share = weapon_class(enemy), share
        f.def_hint = in_def or (rec ~= nil and finite(rec.def_tick) and now >= rec.def_tick
            and now - rec.def_tick <= enemy_watch.hold)
        f.k, f.d = h ~= nil and h.k or 0, h ~= nil and h.d or 0
        f.ready, f.lethal = armed and weapon_ready(lp, 0.2), can and c.lethal
        A.eval(f)
        out.enemy, out.contact = enemy, state ~= "none"
        A.out = out
        -- Karsilasmadaki ilk oneri (ilk temas tick'inde verilen) ve en son oneri: duello satirina yazilir.
        -- V1.0.92 (V1.0.90 logu): "son" her kill'de SAVUN cikiyordu, cunku atistan sonra surgu cekilirken gosterge
        -- "silah hazir degil" diye SAVUN'a zorlanir (son SALDIR 1 kill / 11 olum, son SAVUN 75 / 50 gibi ters bir tablo).
        -- Loga modelin kendi etiketi yazilir ve "son", silah hazirken verilen en son oneridir.
        if e ~= nil then
            if e.first_label == nil then
                e.first_label, e.first_p = out.model, out.p
            end
            if not out.unready then
                e.final_label, e.final_p = out.model, out.p
            end
        end
    end

    -- "dbg duello" satirinin eki.
    A.note = function(enemy)
        local e = A.enc[enemy]
        if e == nil or e.first_label == nil then
            return ""
        end
        return (" | oneri %s %%%d, son %s %%%d"):format(e.first_label, floor(e.first_p * 100 + 0.5),
            e.final_label or e.first_label, floor((e.final_p or e.first_p) * 100 + 0.5))
    end

    listen("setup_command", protect("danisman", function()
        local lp = local_player()
        if not on(menu.enabled) or lp == nil or not alive(lp) then
            -- stale: gosterge yeniden dogunca eski oneriyi bir an gostermesin (cizim tarafinda sifirlanir).
            A.out, A.stale = nil, true
            return
        end
        A.update(lp)
    end))

    -- Bu oturumda rakibe karsi kill / olum (isim degisse de Steam ID ile).
    listen("player_death", protect("danisman death", function(e)
        local lp = local_player()
        if lp == nil then
            return
        end
        local victim, attacker = userid_index(e.userid), userid_index(e.attacker)
        local other, field
        if victim == lp and attacker ~= nil and attacker ~= lp and is_enemy(attacker) then
            other, field = attacker, "d"
        elseif attacker == lp and victim ~= nil and victim ~= lp and is_enemy(victim) then
            other, field = victim, "k"
        end
        if other == nil then
            return
        end
        local key = A.key(other)
        if key == nil then
            return
        end
        local h = A.hist[key]
        if h == nil then
            h = { k = 0, d = 0 }
            A.hist[key] = h
        end
        h[field] = h[field] + 1
        -- Sayim degisti: siradaki tick'te yeniden degerlendirilsin.
        A.next = 0
    end))

    listen("level_init", protect("danisman level_init", function()
        A.reset()
    end))
end
K.adv.init()

-------------------------------------------------------------------------------
-- Indikatorler (GameSense renderer)
-------------------------------------------------------------------------------

do
-- Renkler tek tabloda (LuaJIT'in 200 yerel degisken siniri).
local COLOR = {
    WHITE = { r = 255, g = 255, b = 255, a = 255 },
    DIM = { r = 255, g = 255, b = 255, a = 90 },
    CHARGING = { r = 255, g = 200, b = 80, a = 255 },
    SHADOW = { r = 0, g = 0, b = 0, a = 150 },
}
-- "-": GameSense'in kucuk piksel fontu (buyuk harf), indikatorlerin klasik gorunumu.
local FONT = "-"

local anim = { scope = 0, failed = {},
    labels = { Standing = "STAND", Moving = "MOVE", Crouch = "DUCK", Air = "AIR", Fakeduck = "FD" } }

local function text(x, y, col, flags, str)
    renderer.text(x, y, col.r, col.g, col.b, col.a, flags or "", 0, str)
end

local function text_width(flags, str)
    local w = try(renderer.measure_text, flags, str)
    if finite(w) then
        return w
    end
    return #str * 5
end

local function rect(x, y, w, h, col)
    renderer.rectangle(floor(x), floor(y), floor(w), floor(h), col.r, col.g, col.b, col.a)
end

local function color_of(element, fallback)
    local c = element ~= nil and element:get() or nil
    if type(c) == "table" and finite(c.r) then
        return c
    end
    return fallback
end

local function draw_indicators(lp, cx, cy)
    local accent = color_of(menu.accent, COLOR.WHITE)
    local scoped = prop(lp, "m_bIsScoped")
    local target = (scoped == 1 or scoped == true) and 1 or 0
    anim.scope = anim.scope + (target - anim.scope) * min(1, frametime() * 12)

    local x = cx + round(anim.scope * 34)
    local y = cy + 22
    local flags = "c" .. FONT
    text(x, y, accent, flags, SCRIPT:upper())

    y = y + 9
    local width = 36
    local fill = round(width * current.limit / 60)
    rect(x - width / 2 - 1, y - 1, width + 2, 4, COLOR.SHADOW)
    if fill > 0 then
        rect(x - width / 2, y, fill, 2, accent)
    end

    y = y + 7
    text(x, y, COLOR.WHITE, flags, current.state:upper())

    y = y + 9
    local dt_color = COLOR.DIM
    if dt_on() then
        dt_color = charge.value >= 1 and COLOR.WHITE or COLOR.CHARGING
    elseif recharge.held then
        dt_color = COLOR.CHARGING
    end
    local hs_color = hs_on() and COLOR.WHITE or COLOR.DIM
    local def_color = COLOR.DIM
    if defensive_active() then
        def_color = accent
    elseif current.defensive then
        def_color = COLOR.WHITE
    end
    local items = {
        { "DT", dt_color },
        { "HS", hs_color },
        { "FS", current.freestand and COLOR.WHITE or COLOR.DIM },
        { "DEF", def_color },
    }
    if exposure.available then
        local vis_color = COLOR.DIM
        if exposure.now or exposure.any then
            vis_color = accent
        elseif exposure.soon then
            vis_color = COLOR.WHITE
        end
        items[#items + 1] = { "VIS", vis_color }
    end
    local gap, total = 5, -5
    for _, item in ipairs(items) do
        item.w = text_width(FONT, item[1])
        total = total + item.w + gap
    end
    local px = x - total / 2
    for _, item in ipairs(items) do
        text(px + item.w / 2, y, item[2], flags, item[1])
        px = px + item.w + gap
    end

    local function line(str, col)
        y = y + 9
        text(x, y, col or accent, flags, str)
    end
    if current.brute > 0 then
        line(("BRUTE %d"):format(current.brute))
    end
    -- Hedefe karsi resolver seviyesi (1 = Prefer, 2 = Force, 3 = body yaw hipotezi) ve neden.
    if current.resolver > 0 then
        local why = current.res_prior and "JIT" or (anim.labels[current.res_state] or "")
        if current.resolver >= 3 and current.hyp ~= nil then
            why = ("BY %d"):format(current.hyp)
        end
        line(("RES %d %s"):format(current.resolver, why))
    end
    if current.lethal then
        line("BAIM")
    elseif current.head_only then
        line("HEAD")
    end
    if current.fake_body then
        line("DEF BODY", COLOR.CHARGING)
    end
    if current.clean then
        line("CLEAN SHOT")
    end
    if current.waiting ~= nil then
        line("WAIT REAL", COLOR.CHARGING)
    end
    if current.anti then
        line("ANTI-PEEK")
    end
    if ai_peek.mode == "go" or ai_peek.mode == "hold" then
        line("AI PEEK")
    end
end

local STAT_ORDER = {}
for _, state in ipairs(STATES) do
    STAT_ORDER[#STAT_ORDER + 1] = state
end
for _, state in ipairs({ "Legit", "Spin", "Ladder" }) do
    STAT_ORDER[#STAT_ORDER + 1] = state
end

local function draw_stats(sw, sh)
    local accent = color_of(menu.accent, COLOR.WHITE)
    local x, y = 12, floor(sh * 0.45)
    text(x, y, accent, FONT, "AA STATS   HIT / HEAD / MISS / DT / DEF")
    for _, state in ipairs(STAT_ORDER) do
        local entry = stats[state]
        if entry ~= nil then
            y = y + 10
            local dt = entry.dt_ticks > 0 and ("%d%%"):format(floor(100 * entry.dt_full / entry.dt_ticks)) or "-"
            local def = entry.def_ticks > 0 and ("%d%%"):format(floor(100 * entry.def_on / entry.def_ticks)) or "-"
            text(x, y, COLOR.WHITE, FONT, ("%s   %d / %d / %d / %s / %s"):format(state:upper(), entry.hits, entry.head,
                entry.misses, dt, def))
        end
    end
    if aim_stats.shots > 0 then
        y = y + 16
        text(x, y, accent, FONT, "AIM   SHOT / HIT / CORR / SPREAD / OTHER")
        y = y + 10
        text(x, y, COLOR.WHITE, FONT, ("ALL   %d / %d / %d / %d / %d"):format(
            aim_stats.shots, aim_stats.hits, aim_stats.correction, aim_stats.spread, aim_stats.other))
        y = y + 10
        text(x, y, COLOR.WHITE, FONT, ("LAG   %d / %d   TEMIZ   %d / %d"):format(
            aim_stats.lag_hits, aim_stats.lag_shots, aim_stats.clean_hits, aim_stats.clean_shots))
    end
    local any_kd = next(aim_stats.kd) ~= nil
    if any_kd then
        y = y + 16
        text(x, y, accent, FONT, "KD   OLDURDUN / OLDUN")
        for _, state in ipairs(STAT_ORDER) do
            local entry = aim_stats.kd[state]
            if entry ~= nil then
                y = y + 10
                text(x, y, COLOR.WHITE, FONT, ("%s   %d / %d"):format(state:upper(), entry.kills, entry.deaths))
            end
        end
    end
    if aim_stats.ai_peeks > 0 then
        y = y + 16
        text(x, y, accent, FONT, "AI PEEK   PEEK / ATIS / ISABET / BOS / VURULDUN")
        y = y + 10
        text(x, y, COLOR.WHITE, FONT, ("AI PEEK   %d / %d / %d / %d / %d"):format(aim_stats.ai_peeks,
            aim_stats.ai_shots, aim_stats.ai_hits, aim_stats.ai_empty, aim_stats.ai_hurt))
    end
    y = y + 16
    text(x, y, accent, FONT, "AA FAZ   KAFA ISABETI / MERMI")
    for _, grp_name in ipairs(brute.groups) do
        local parts = { brute.group_label[grp_name]:upper() }
        for phase = 0, #BRUTE_PHASES do
            local stat = brute.phases[grp_name][phase]
            -- * = verisi olmayan dusmanlara uygulanan faz; x = kotu bilinen, ilerlemede atlanan faz (V1.0.23).
            parts[#parts + 1] = ("%d%s %d/%d"):format(phase, phase == brute.default[grp_name] and "*"
                or (brute.known_bad(grp_name, phase) and "x" or ""), floor(stat.hits + 0.5), floor(stat.shots + 0.5))
        end
        y = y + 10
        text(x, y, COLOR.WHITE, FONT, table.concat(parts, "   "))
    end
    if on(menu.own_res) then
        y = y + 10
        text(x, y, COLOR.WHITE, FONT, "RESOLVER   " .. hypothesis.own.summary())
    end
    local hs, dt = sniper.stats.hs, sniper.stats.dt
    y = y + 10
    text(x, y, COLOR.WHITE, FONT, ("SNIPER   HS%s %d/%d   DT%s %d/%d"):format(
        sniper.choice == "hs" and "*" or "", floor(hs.hits + 0.5), floor(hs.shots + 0.5),
        sniper.choice == "dt" and "*" or "", floor(dt.hits + 0.5), floor(dt.shots + 0.5)))
end

-- V1.0.90: duello danismani (bkz. K.adv). Nisangahin sag ustunde: oneri + kazanma tahmini, altinda tahmin cubugu
-- (ortadaki cizgi %50) ve en agir iki sebep. Tehdit yokken solar; temas yokken (on tahmin) soluk, temasta tam parlak.
anim.adv = { alpha = 0, p = 0.5, out = nil, enemy = nil, main = "", main_key = nil,
    col = { r = 0, g = 0, b = 0, a = 0 }, shadow = { r = 0, g = 0, b = 0, a = 0 }, dim = { r = 255, g = 255, b = 255, a = 0 },
    GREEN = { r = 120, g = 225, b = 130 }, YELLOW = { r = 255, g = 205, b = 90 }, RED = { r = 255, g = 100, b = 100 } }
anim.advisor = function(lp, cx, cy)
    local a = anim.adv
    if K.adv.stale then
        K.adv.stale, a.alpha, a.out = false, 0, nil
    end
    local out = K.adv.out
    local k = min(1, frametime() * 10)
    a.alpha = a.alpha + ((out == nil and 0 or (out.contact and 1 or 0.55)) - a.alpha) * k
    if out ~= nil then
        -- Hedef degisince cubuk eski hedefin degerinden kaymaz.
        if a.out == nil or a.enemy ~= out.enemy then
            a.p, a.enemy = out.p, out.enemy
        end
        a.out = out
        a.p = a.p + (out.p - a.p) * k
    end
    out = a.out
    if out == nil or a.alpha < 0.04 then
        return
    end
    local tint = out.label == "SALDIR" and a.GREEN or (out.label == "SAVUN" and a.RED or a.YELLOW)
    -- V1.0.91: renk tablolari ve ana yazi yeniden kullanilir (kare basina bellek ayrilmaz).
    local col, shadow, dim = a.col, a.shadow, a.dim
    col.r, col.g, col.b, col.a = tint.r, tint.g, tint.b, floor(255 * a.alpha)
    shadow.a, dim.a = floor(170 * a.alpha), floor(190 * a.alpha)
    -- V1.0.92 (istek: "sag tarafta kalsin bundan sonra", "azicik buyut"): blok hep nisangahin sag ustunde, sola dayali
    -- (durbun cizgisine ve nisangaha binmez). Boyut: Small = kalin kucuk yazi + piksel font sebepler (V1.0.90),
    -- Medium = buyuk yazi + normal font sebepler, Large = buyuk yazi + kalin sebepler.
    local size = menu.advisor_size ~= nil and menu.advisor_size:get() or "Medium"
    local big = size ~= "Small"
    local main_font = big and "+" or "b"
    local reason_font = size == "Large" and "b" or (big and "" or FONT)
    local main_h, line_h, width, bar_h = big and 27 or 13, big and 13 or 9, big and 120 or 84, big and 3 or 2
    local x = cx + 46
    local y = cy - (big and 136 or 112)
    local lines = out.rn or #out.reasons
    -- Arka plan: soldan saga solan koyu serit (yazi her zeminde okunsun).
    if type(renderer.gradient) == "function" then
        renderer.gradient(x - 8, y - 4, width + 130, main_h + 14 + lines * line_h, 0, 0, 0, floor(130 * a.alpha), 0, 0, 0, 0, true)
    end
    local pct = out.unready and -1 or floor(a.p * 100 + 0.5)
    local key = pct * 4 + (out.label == "SALDIR" and 1 or (out.label == "SAVUN" and 2 or 3))
    if a.main_key ~= key then
        a.main_key = key
        a.main = out.unready and out.label or ("%s  %d%%"):format(out.label, pct)
    end
    text(x + 1, y + 1, shadow, main_font, a.main)
    text(x, y, col, main_font, a.main)
    local by = y + main_h + 2
    rect(x - 1, by - 1, width + 2, bar_h + 2, shadow)
    local fill = round(width * max(0, min(1, a.p)))
    if fill > 0 then
        rect(x, by, fill, bar_h, col)
    end
    rect(x + floor(width / 2), by - 1, 1, bar_h + 2, dim)
    local ry = by + bar_h + 4
    for i = 1, lines do
        if big then
            text(x + 1, ry + 1, shadow, reason_font, out.reasons[i])
        end
        text(x, ry, dim, reason_font, out.reasons[i])
        ry = ry + line_h
    end
end

local function draw_arrows(cx, cy)
    local col = color_of(menu.arrow_color, COLOR.WHITE)
    local off = { r = col.r, g = col.g, b = col.b, a = 60 }
    local dir = manual.dir
    local function tri(c, x0, y0, x1, y1, x2, y2)
        renderer.triangle(x0, y0, x1, y1, x2, y2, c.r, c.g, c.b, c.a)
    end
    tri(dir == "Left" and col or off, cx - 55, cy, cx - 42, cy - 9, cx - 42, cy + 9)
    tri(dir == "Right" and col or off, cx + 55, cy, cx + 42, cy - 9, cx + 42, cy + 9)
    if dir == "Forward" then
        tri(col, cx, cy - 55, cx - 9, cy - 42, cx + 9, cy - 42)
    end
    -- Desync tarafi
    rect(cx - 40, cy - 9, 2, 18, current.side and col or off)
    rect(cx + 38, cy - 9, 2, 18, current.side and off or col)
end

-- Resolver paneli: sadece yazi (golgeli); hedefin canli cozum yuzdesi ve isabet sansi. Menu acikken fareyle
-- tutup tasinir, sag alt kosedeki ucgenden surukleyerek buyutulur (GameSense fontlari sabit boyutlu: boyut
-- uc kademede font secer). GameSense'te tiklamayi menuden saklayan olay yok; menunun ustune tasima.
anim.panel = { drag = nil, was_down = false, x = 0, y = 0, w = 0, h = 0, size = 100, shown = 0, shown_index = nil,
    SHADOW = { r = 0, g = 0, b = 0, a = 170 }, INFO = { r = 225, g = 225, b = 230, a = 200 },
    LOW = { r = 235, g = 80, b = 80, a = 255 }, MID = { r = 245, g = 200, b = 85, a = 255 },
    HIGH = { r = 110, g = 225, b = 130, a = 255 } }
do
    local res_panel = anim.panel

    res_panel.tint = function(pct)
        local t = max(0, min(1, pct / 100))
        local a, b = res_panel.MID, res_panel.HIGH
        if t < 0.5 then
            a, b, t = res_panel.LOW, res_panel.MID, t * 2
        else
            t = (t - 0.5) * 2
        end
        return { r = floor(a.r + (b.r - a.r) * t), g = floor(a.g + (b.g - a.g) * t), b = floor(a.b + (b.b - a.b) * t), a = 255 }
    end

    -- Siradaki atisin tahmini isabet sansi (%): cozum x spread'le iskalamama x resolver disi iskalarin
    -- olmama orani (on bilgi spread %2, diger %8).
    res_panel.hit_chance = function(entry, resolve)
        local g = aim_stats
        local spread_all = (g.rated_spread + 0.5) / (g.rated + 25)
        local other_all = (g.rated_other + 1) / (g.rated + 12)
        local shots = entry ~= nil and entry.shots or 0
        local spread = ((entry ~= nil and entry.spread or 0) + spread_all * 10) / (shots + 10)
        local other = ((entry ~= nil and entry.other or 0) + other_all * 6) / (shots + 6)
        return floor(resolve * (1 - spread) * (1 - other) * 100 + 0.5)
    end

    -- Canli cozum tahmini (%): gecmis resolver sonuclari (on bilgi 0.8) x su anki durum (Neverlose V1.0 ile ayni).
    res_panel.live = function(target)
        local key = player_id(target)
        local entry = key ~= nil and resolver.players[key] or nil
        local hits, misses = entry ~= nil and entry.hits or 0, entry ~= nil and entry.misses or 0
        local value = (hits + 3.2) / (hits + misses + 4)
        local profile = enemy_watch.profile(target)
        if profile ~= nil then
            if profile.defensive_now then
                value = value * 0.5
            end
            if profile.lc then
                value = value * 0.6
            end
            if profile.jitter ~= nil then
                value = value * (1 - min(profile.jitter, 120) / 600)
            end
        end
        local state = enemy_state(target)
        if state == "Air" or state == "Fakeduck" then
            value = value * 0.9
        end
        local far = resolver.distance(target)
        if far ~= nil and far >= 2500 then
            value = value * 0.85
        elseif far ~= nil and far >= 1500 then
            value = value * 0.92
        end
        local level = entry ~= nil and entry_level(entry, state) or 0
        value = value * (1 + 0.05 * level)
        return max(0, min(100, value * 100)), entry
    end

    -- Boyuta gore font kademesi: buyuk yazi ve kucuk yazi bayraklari.
    res_panel.fonts = function(size)
        if size < 85 then
            return "b", "-"
        elseif size < 140 then
            return "+", ""
        end
        return "+", "b"
    end

    res_panel.input = function(sw, sh)
        local open = try(ui.is_menu_open) == true
        local down = try(client.key_state, 0x01) == true
        local mx, my = try(ui.mouse_position)
        if not open or not finite(mx) or not finite(my) then
            if res_panel.drag ~= nil then
                res_panel.save(sw, sh)
            end
            res_panel.drag, res_panel.was_down = nil, down
            return open
        end
        local x, y, w, h = res_panel.x, res_panel.y, res_panel.w, res_panel.h
        local grip = 12 * res_panel.size / 100
        if down and not res_panel.was_down then
            if mx >= x + w - grip and mx <= x + w and my >= y + h - grip and my <= y + h then
                res_panel.drag = { mode = "size", mx = mx, size = res_panel.size, w = max(1, w) }
            elseif mx >= x and mx <= x + w and my >= y and my <= y + h then
                res_panel.drag = { mode = "move", dx = mx - x, dy = my - y }
            end
        elseif not down and res_panel.drag ~= nil then
            res_panel.save(sw, sh)
            res_panel.drag = nil
        end
        local d = res_panel.drag
        if down and d ~= nil and d.mode == "move" then
            res_panel.x = max(0, min(sw - w, mx - d.dx))
            res_panel.y = max(0, min(sh - h, my - d.dy))
        elseif down and d ~= nil then
            res_panel.size = max(70, min(200, round(d.size * (d.w + mx - d.mx) / d.w)))
        end
        res_panel.was_down = down
        return open
    end

    res_panel.save = function(sw, sh)
        pcall(function()
            menu.panel_x:set(round(res_panel.x / max(1, sw) * 1000))
            menu.panel_y:set(round(res_panel.y / max(1, sh) * 1000))
            menu.panel_size:set(res_panel.size)
        end)
    end

    res_panel.shadow_text = function(flags, x, y, col, str)
        local s = res_panel.SHADOW
        renderer.text(x + 1, y + 1, s.r, s.g, s.b, s.a, flags, 0, str)
        renderer.text(x, y, col.r, col.g, col.b, col.a, flags, 0, str)
    end

    -- V1.0.40: config yuklenince eski varsayilan geri gelmis olabilir: tasima kontrolu yeniden yapilir.
    listen("post_config_load", protect("panel migrate", function()
        res_panel.migrated = false
    end))

    -- V1.0.59 (FPS): metin olculeri ezberlenir (ayni yazi her karede yeniden olculmez; en fazla 256 kayit).
    res_panel.measure = function(font, str)
        local c = res_panel.c
        local key = font .. "\0" .. str
        local hit = c.m[key]
        if hit == nil then
            if c.mn >= 256 then
                c.m, c.mn = {}, 0
            end
            local mw, mh = try(renderer.measure_text, font, str)
            hit = { finite(mw) and mw or #str * 5, finite(mh) and mh or 20 }
            c.m[key], c.mn = hit, c.mn + 1
        end
        return hit[1], hit[2]
    end

    res_panel.draw = function(sw, sh)
        -- V1.0.39: config'te eski varsayilan (12 / 330 / %100) kayitliysa bir kez yeni varsayilana tasinir; elle
        -- surukledigin bir yer korunur.
        -- V1.0.92: onceki varsayilan (560 / 380, ortanin sag ustu) da yeni varsayilana (500 / 620) tasinir.
        if not res_panel.migrated then
            res_panel.migrated = true
            local px, py = menu.panel_x:get(), menu.panel_y:get()
            if px == 12 and py == 330 and menu.panel_size:get() == 100 then
                menu.panel_x:set(500)
                menu.panel_y:set(620)
                menu.panel_size:set(160)
            elseif px == 560 and py == 380 then
                menu.panel_x:set(500)
                menu.panel_y:set(620)
            end
        end
        if res_panel.drag == nil then
            res_panel.size = menu.panel_size:get() or 160
            res_panel.x = floor((menu.panel_x:get() or 500) / 1000 * sw)
            res_panel.y = floor((menu.panel_y:get() or 620) / 1000 * sh)
        end
        local big, small = res_panel.fonts(res_panel.size)
        -- V1.0.59 (FPS): hedef, cozum orani, kayit ve isim tick basina bir kez okunur (her karede degil); gosterilen
        -- deger yine her karede yumusatilir.
        local c = res_panel.c
        if c == nil then
            c = { tick = nil, target = nil, live = 0, entry = nil, name = "", m = {}, mn = 0 }
            res_panel.c = c
        end
        local tick = tickcount()
        if c.tick ~= tick then
            c.tick = tick
            local t = resolver_target()
            if t ~= nil and not alive(t) then
                t = nil
            end
            c.target = t
            if t ~= nil then
                c.live, c.entry = res_panel.live(t)
                local n = player_name(t)
                c.name = #n > 16 and n:sub(1, 15) .. "." or n
            end
        end
        local target = c.target

        local main, name, info, col
        if target ~= nil then
            local live, entry = c.live, c.entry
            if res_panel.shown_index ~= target then
                res_panel.shown_index, res_panel.shown = target, live
            end
            local dt = max(0, min(1, frametime() * 8))
            res_panel.shown = res_panel.shown + (live - res_panel.shown) * dt
            local hit = res_panel.hit_chance(entry, res_panel.shown / 100)
            local hits, misses = entry ~= nil and entry.hits or 0, entry ~= nil and entry.misses or 0
            main = ("%d%%"):format(floor(res_panel.shown + 0.5))
            col = res_panel.tint(res_panel.shown)
            name = c.name
            info = ("COZUM   HIT %d%%   %d/%d"):format(hit, hits, hits + misses)
            if current.hyp ~= nil then
                info = info .. ("   BY %d%s"):format(current.hyp, DEG)
            end
        else
            res_panel.shown_index = nil
            main, name, info, col = "--", "", "COZUM   hedef yok", COLOR.DIM
        end

        local measure = res_panel.measure
        local big_w, big_h = measure(big, main)
        local gap = floor(8 * res_panel.size / 100)
        local w = max(big_w + gap + (name ~= "" and measure(big, name) or 0), (measure(small, info)))
        local h = big_h + 14
        res_panel.w, res_panel.h = w + 4, h + 3
        -- V1.0.92: X tam ortadaysa (binde 500, varsayilan) panel yatayda ortalanir; Y varsayilandaysa (binde 620)
        -- nisangah gostergelerinin (ortadan 110 piksel asagiya kadar) altinda kalir (dusuk cozunurlukte de).
        if res_panel.drag == nil then
            if menu.panel_x:get() == 500 then
                res_panel.x = floor((sw - w) / 2)
            end
            if menu.panel_y:get() == 620 then
                res_panel.y = max(res_panel.y, floor(sh / 2) + 125)
            end
        end
        local open = res_panel.input(sw, sh)
        local x, y = res_panel.x, res_panel.y

        res_panel.shadow_text(big, x, y, col, main)
        if name ~= "" then
            res_panel.shadow_text(big, x + big_w + gap, y, COLOR.WHITE, name)
        end
        res_panel.shadow_text(small, x, y + big_h, res_panel.INFO, info)

        if open then
            local accent = color_of(menu.accent, COLOR.WHITE)
            local frame = { r = accent.r, g = accent.g, b = accent.b, a = 90 }
            rect(x - 4, y - 3, w + 8, 1, frame)
            rect(x - 4, y + h + 2, w + 8, 1, frame)
            rect(x - 4, y - 3, 1, h + 6, frame)
            rect(x + w + 3, y - 3, 1, h + 6, frame)
            local g = floor(10 * res_panel.size / 100)
            renderer.triangle(x + w + 4, y + h + 3 - g, x + w + 4, y + h + 3, x + w + 4 - g, y + h + 3,
                accent.r, accent.g, accent.b, 160)
        end
    end
end

local function safe_draw(name, fn, ...)
    if anim.failed[name] then
        return
    end
    local ok, err = pcall(fn, ...)
    if not ok then
        anim.failed[name] = true
        print(("[%s] %s cizilemedi: %s"):format(SCRIPT, name, tostring(err)))
    end
end

listen("paint", protect("paint", function()
    if not on(menu.enabled) then
        return
    end
    local sw, sh = try(client.screen_size)
    if not finite(sw) or not finite(sh) then
        return
    end
    -- Istatistikler olunce de gorunsun.
    if on(menu.stats_panel) then
        safe_draw("stats", draw_stats, sw, sh)
    end
    if on(menu.res_panel) then
        safe_draw("resolver panel", anim.panel.draw, sw, sh)
    end
    local lp = local_player()
    if lp == nil or not alive(lp) then
        return
    end
    local cx, cy = floor(sw / 2), floor(sh / 2)
    if on(menu.indicators) then
        safe_draw("indicators", draw_indicators, lp, cx, cy)
    end
    if on(menu.advisor) then
        safe_draw("advisor", anim.advisor, lp, cx, cy)
    end
    if on(menu.arrows) then
        safe_draw("arrows", draw_arrows, cx, cy)
    end
end))

-- Menu acikken gorunurlukler (config yuklenince ya da sekme degisince) guncel kalsin.
listen("paint_ui", protect("paint_ui", function()
    if try(ui.is_menu_open) == true then
        local tab = menu.tab ~= nil and menu.tab:get() or nil
        local enabled = on(menu.enabled)
        if tab ~= anim.menu_tab or enabled ~= anim.menu_enabled then
            anim.menu_tab, anim.menu_enabled = tab, enabled
            update_visibility()
        end
    end
end))

-------------------------------------------------------------------------------
-- Deney motoru (V1.0.81)
-------------------------------------------------------------------------------
-- Neden: 48 GameSense logunda surumden surume degisen sonuclarin cogu rakip degisimiydi (erken ve gec surumlerde ortak
-- rakip yok); "bu ayar daha iyi" kararlarini loglari elle karsilastirarak vermek guvenilir degil. Burada her aday
-- ayni oturumda, ayni rakiplere karsi, can basina sirayla olculur.
-- V1.0.90 (istek: "tek bir surumde bir cok sonuca bakalim, bir suru ozelligi test edelim, yine de kararli ve dogru
-- olmali"): kulvar sayisi 5 -> 10. Her kulvar ayri bir alt sistemdir (ayni salteri iki kulvar ezemez); kulvarlarin
-- adaylari ayni anda, bir kulvarin icindeki adaylar sirayla olculur.
-- Olculer: "harm" = yerde yenen mermi basina zarar (kafa 1, govde hasar / 100, iska 0; dusuk iyi); "airharm" = can
-- basina havada ve inisten sonraki 0.75 sn'de yenen zarar (dusuk iyi); "kps" = scout atisi basina kill; "kpl" = can
-- basina kill; "peek" = AI peek basina puan (peek'ten sonraki 3 sn'de kill +1, olum -1; yuksek iyi); "after" (V1.0.107)
-- = olay (sipere donus plani bulunan atis / vurulma) basina puan (olaydan sonraki 3 sn'de kill +1, olum -1; yuksek iyi).
-- Karar: iki kolda da en az "min" ornek varken z >= 2 -> aday kalici; z <= -1 -> ret; "cap" kat ornekte z >= 1
-- (fair adayda >= 0) -> kalici, degilse ret. Can basina kill z <= -2 ise ret (iki kolda 20+ can, 10 canda bir bakilir);
-- gate adayda kabul aninda z <= -1 de ret sebebi. AFK canlari sayilmaz.
-- Ana govdede 200 yerel degisken siniri dolu oldugu icin motor kendi fonksiyonunda kurulur.
K.xp.init = function()
    local xp = K.xp
    -- V1.0.92: "atis3" kulvari kalkti (tek adayi qs_late karara baglandi). V1.0.93: "roll" kulvari (sadece Home'dan
    -- roll actiysan calisir).
    -- V1.0.107: "siper" kulvari (vurulunca sipere donus; "hareket"teki atis sonrasi donusle ayni anda olculur).
    xp.LANES = { "yer", "exploit", "def", "hareket", "koruma", "hava", "atis", "atis2", "peek", "roll", "peekaa", "peekgec",
        "siper" }
    -- Karara baglananlar (kullanicinin kendi verisi; listeden cikarildi, yeniden denenmez):
    --   slow_jit (yavas jitter, 4-6 pakette bir): RED. 35 / 34 can, zarar 0.51 -> 0.68, z -2.4.
    --   def_full (defensive hep acik + temiz atis kapali): RED. 30 / 30 can, zarar 0.54 -> 0.62, z -1.1 (oturum
    --     icinde -2.4'e kadar indi).
    --   fast_charge (surgu cekilirken aimbot kapali): cikarildi. Aimbot kapaliyken de sarj ortalama 44 tick'te doldu
    --     (21 olcum; hizlanma yok), zarar 0.48 -> 0.69 (15 / 15 can, z -1.7).
    --   brute_off (anti-brute kapali = hep faz 0): denenmeden cikarildi. Faz 0 en cok kafa yiyen faz (%40, 121
    --     isabet; faz 7 %30, faz 4 %31).
    --   hc70 (scout hit chance tabani 70): KABUL. 88 / 86 can, 97 atis 42 kill -> 93 atis 48 kill (%43 -> %52).
    --     Listede kalir (kalici ayar buradan uygulanir).
    --   air_def2 (havada DT acik + surekli defensive, isinlanma yok): KABUL. Ilk oturumda havada 17 mermi / 12 olum,
    --     kabulden sonraki oturumda havada hic mermi yok. Listede kalir.
    --   wait_off (gercek kayit beklenmez): RED. 40 / 40 can, 39 kill -> 30 kill, z -1.1. Listeden cikarildi.
    --   seen_duck (gorulunce ve yavasken egil): RED. 25 / 25 can, zarar 0.44 -> 0.53, can basina kill z -1.7 (son
    --     oturumda egilen kolda 9 canda 2 atis, 1 kill). Loglardaki "egik + yavasken kafa %22" senin kendi sectigin
    --     anlardan geliyordu; lua zorla egince ayni sonuc cikmadi.
    --   baim_off (Smart body aim kapali): RED. 34 atis 25 kill -> 31 atis 18 kill, z -1.3.
    --   air_fl2 (havada DT kapali, tam fake lag): RED. 50 / 48 can, hava zarari 0.21 -> 0.30, z -1.0.
    --   peek_narrow (Peek'te dar yaw jitter): RED, fark yok. 80 / 82 mermi, zarar 0.58 / 0.52.
    --   hc80 (scout hit chance tabani 80): RED, fark yok. 90 atis 51 kill / 108 atis 64 kill (%57 / %59). hc70 kalici.
    --   qs_late (quick stop Early yok): RED. 30 atis 18 kill -> 42 atis 20 kill (%60 -> %48): Early ise yariyor.
    --   fakebody_off (sahte kayitta govde zorlamasi yok): RED. 70 atis 44 kill -> 63 atis 34 kill (%63 -> %54):
    --     ozellik ise yariyor.
    --   sniper_hs (scout / AWP'de Hide shots): KABUL. 80 / 80 can, 54 kill -> 69 kill. Listede kalir.
    --   cap_off (Desync keeper kapali, zarar olcusuyle): cikarildi, yerine cap_off2. Zarar farksiz (40 / 38 mermi,
    --     0.64 / 0.66) ama can basina kill 35 / 35 canda z +1.9 (son logda 0.56 -> 0.80 kill / can, isabet %65 ->
    --     %76): aday savunmayi degil, sikabilmeni degistiriyor. On adaydan birinin tesadufen +1.9 gostermesi
    --     olagan oldugu icin eski sayim kullanilmaz: cap_off2 can basina kill ile sifirdan olculur.
    --   own_off (kendi resolver kapali): V1.0.90 denetiminde cikarildi. Kendi resolver "Body yaw hypotheses"e bagli
    --     ve o V1.0.77'den beri kapali: son alti logdaki 330 atisin hepsi "res gs". Aday iki kolda ayni seyi
    --     olcuyordu (bos deney). Ayni sebeple "side_gs" ve (butun durumlar Smart oldugu icin) "anti_peek" de aday
    --     olamaz: varsayilan ayarda hicbir sey degistirmiyorlar.
    -- when = "dt": adayin olcusu sadece sniper exploit'i DT olan canlarin mermileriyle dolar (Hide shots canlarinda
    -- zorlanan defensive / sarj bekletme yok; iki kol aynidir, sayilirsa fark sulanir). after: adi gecen aday kabul
    -- edildiyse bu aday atlanir.
    xp.LIST = {
        -- Yer, AA acilari.
        { id = "peek_static", lane = "yer", kind = "harm", min = 40,
            states = { Peek = { body_yaw = "Static", body_fs = "On" } },
            name = "Peek'te sabit govde + freestanding body (Freestanding durumu: kafa %24, Peek %33)" },
        -- Exploit secimi. sniper_hs KABUL (V1.0.90 oturumu): kalici ayar buradan uygulanir.
        { id = "sniper_hs", lane = "exploit", kind = "kpl", min = 40, cap = 2, fair = true,
            set = { sniper_exploit = "Hide shots" },
            name = "scout / AWP'de Hide shots (atis gizlenir; simdi DT)" },
        -- Safe recharge: dururken goruluyorsan atistan sonra sarji 0.5 sn'ye kadar erteler (DT kisa sure kapali).
        -- Yedigin mermilerin %23'u atisindan sonraki 0.6 sn'de ve o sirada DT bos; erteleme bunu uzatiyor olabilir.
        { id = "recharge_free", lane = "exploit", kind = "harm", min = 40, when = "dt", after = "sniper_hs",
            set = { safe_recharge = false },
            name = "Safe recharge kapali (atistan sonra sarj ertelenmez)" },
        -- Defensive zorlamasi. DT'ye bagli olanlar (force_off, def_always, clean_off) Hide shots kalici oldugu icin
        -- atlanir (after = "sniper_hs"); deney sifirlanirsa yeniden siraya girerler.
        { id = "force_off", lane = "def", kind = "harm", min = 40, when = "dt", after = "sniper_hs",
            set = { smart_force = false },
            name = "zorlanan defensive kapali (gorulunce / yakinda dusman varken zorlanmaz)" },
        { id = "def_always", lane = "def", kind = "harm", min = 40, when = "dt", after = "sniper_hs",
            states = { Standing = { def_mode = "Always on" }, Moving = { def_mode = "Always on" },
                ["Slow walk"] = { def_mode = "Always on" }, Crouching = { def_mode = "Always on" },
                ["Crouch move"] = { def_mode = "Always on" }, Peek = { def_mode = "Always on" },
                Freestanding = { def_mode = "Always on" } },
            name = "yerde defensive her zaman zorlanir (simdi: gorulunce / 1800 birimde dusman varken, bitince 1 sn ara)" },
        { id = "clean_off", lane = "def", kind = "harm", min = 40, gate = true, when = "dt", after = "sniper_hs",
            set = { clean_shot = false },
            name = "temiz atis kapali (ates edebilirken de defensive surer)" },
        -- V1.0.92 (istek: "exp'lerin calistigindan emin olmak"): Hide shots'ta savunma exploit'i LC kirmadir (gorulunce /
        -- yururken / peek'te 32 tick; DT'deki zorlanan defensive'in karsiligi). Hic A / B olculmedi. Gozlem (V1.0.90
        -- oturumu, 169 mermi, neredeyse hepsi Hide shots'ta): vuruldugun anda DEF acikken rakibin isabeti %70, kafa
        -- %32; DEF yokken %80 / %43. Bu aday yerdeki durumlarda Defensive'i kapatir: zarar artarsa ozellik dogrulanir.
        { id = "hs_def_off", lane = "def", kind = "harm", min = 40,
            states = { Standing = { def_mode = "Off" }, Moving = { def_mode = "Off" },
                ["Slow walk"] = { def_mode = "Off" }, Crouching = { def_mode = "Off" },
                ["Crouch move"] = { def_mode = "Off" }, Peek = { def_mode = "Off" },
                Freestanding = { def_mode = "Off" } },
            name = "Hide shots'ta yerde LC kirma (Defensive) kapali" },
        -- Hareket. cap_off2: bkz. yukarida cap_off notu (can basina kill ile, sifirdan).
        { id = "cap_off2", lane = "hareket", kind = "kpl", min = 40, cap = 2, set = { crouch_cap = false },
            name = "Desync keeper kapali (egikken goruluyorsan hiz 38'e indirilmez)" },
        -- Koruma. Ikisi de hic A / B olculmedi.
        { id = "fs_auto_off", lane = "koruma", kind = "harm", min = 40, set = { fs_auto = false },
            name = "dururken otomatik freestanding kapali (Standing / Crouching jitter'i kalir)" },
        { id = "brute_fixed", lane = "koruma", kind = "harm", min = 40, set = { brute_random = false },
            name = "anti-brute fazlari sirayla (simdi rastgele sira)" },
        -- Hava. Kalici ayar air_def2 (havada DT acik + surekli defensive, isinlanma yok). Olcu: can basina havada ve
        -- inisten sonraki 0.75 sn'de yenen zarar. Salterlerin ikisi de yazilir (kabul edilen bir oncekini ezebilsin).
        { id = "air_def2", lane = "hava", kind = "airharm", min = 25, cap = 2, fair = true,
            set = { air_lc = false, air_teleport = false },
            name = "havada DT acik + surekli defensive, isinlanma yok" },
        { id = "air_first2", lane = "hava", kind = "airharm", min = 25, cap = 2, fair = true,
            set = { air_lc = false, air_teleport = true },
            name = "havada ilk goruste isinlanma (V1.0.77)" },
        -- Atis. Iskadan sonraki 2 sn'de olme oranin %54, oldurucu atistan sonra %15: iskayi azaltan her sey can
        -- kurtarir. hc70 kalici; hc80 farksiz cikti.
        { id = "hc70", lane = "atis", kind = "kps", min = 30, gate = true, set = { scout_hc = 70 },
            name = "scout hit chance tabani 70 (senin ayarin 55; hc 70 alti atislar %55-59, 70-79 %71 isabet)" },
        { id = "hc90", lane = "atis", kind = "kps", min = 30, gate = true, set = { scout_hc = 90 },
            name = "scout hit chance tabani 90" },
        -- Atis 2: hedef / nokta secimi.
        { id = "lowhp_off", lane = "atis2", kind = "kps", min = 30, set = { low_hp_safe = false },
            name = "30 can alti dusmana Force safe point yok" },
        -- AI peek. V1.0.90 denetimi (315 peek, 259'unun duellosu): AI peek duellolarinin %73'u kazaniliyor (genel %46);
        -- isabetli peek'te olum %6, iskali peek'te %34, atissiz peek'te %17. Rakibin defensive payi %0 iken kazanma
        -- %84 / peek basina olum %11, %51+ iken %49 / %40. Son alti logda atissiz peek %22 -> %38 (12 / 32), cogu
        -- "aci kapandi" (yola cikar cikmaz): sahte kayitta gorulen aci gercek kayitta yok. Aday: peek sadece gercek
        -- kayitta baslar (aimbot'un zaten yaptigi bekleme; wait_off A / B'de reddedilmisti).
        -- V1.0.92 notu: DM'de AI peek neredeyse hic kullanilmiyor (V1.0.90 oturumu: 36 dakikada 1 peek); bu aday
        -- round sunucusunda dolar.
        -- V1.0.95 (V1.0.94 logu: yer, hava, atis, atis2 kulvarlari bosaldi). Yeni adaylar, hepsi hic A / B olculmemis
        -- salterler. O oturumda yenen 143 isabetin 92'si Peek'te (%57 kafa), 33'u havada (%70 kafa); 35 iskanin
        -- 32'si "correction".
        -- V1.0.106: iki oturumda ret (fark yok); birinci karar kaydedilmeden oyun kapanmisti: hazir karar A.
        { id = "fs_contact", lane = "yer", kind = "harm", min = 40, set = { fs_contact = true }, preset = "A",
            name = "ilk temasta freestanding yonu ters cevrilir" },
        { id = "air_duck", lane = "hava", kind = "airharm", min = 25, cap = 2, fair = true, set = { air_duck = true },
            name = "havada gorulunce egil (havada yenen isabetin %70'i kafa)" },
        { id = "ext_off", lane = "atis", kind = "kps", min = 30, set = { ext_body = false },
            name = "extended / roll rakibe govde kurali kapali (ozellik denetimi)" },
        -- V1.0.96 (internet arastirmasi: 154 paylasilmis GameSense lua ayari ve acik kaynak AA lua'lari, ornegin
        -- luasense). V1.0.94 logunda rakiplerin sana attigi mermilerin %77'si isabet; Peek'te %84, Peek'te defensive
        -- acikken de %84 / kapaliyken %80: Peek'teki defensive hicbir sey gizlemiyor, cunku Peek'te gizli aci kapali
        -- (V1.0'dan beri). Topluluktaki "defensive AA": defensive tick'lerinde pitch yukari + rastgele yaw (luasense
        -- "Pitch up" + "Random yaw" 69-169 derece). Paylasilan ayarlarda jitter gecikmesi en cok 2 tick (%39; 1 tick %32).
        -- Ikisi de once A / B olculur, kazanan kalir.
        -- V1.0.106 (V1.0.105 logu): KABUL (zarar 0.56 -> 0.48, 106 / 104 can, z +1.6; can basina kill z +1.3). Hazir
        -- karar B: oyun kaydetmeden kapanirsa karar kaybolmasin (V1.0.103'un son oturumunda oyle oldu).
        { id = "peek_defaa", lane = "peekaa", kind = "harm", min = 40, preset = "B",
            states = { Peek = { hidden_pitch = "Up", hidden_yaw = "Random" } },
            name = "Peek'te defensive AA (defensive tick'lerinde pitch yukari + rastgele yaw)" },
        -- V1.0.98: gecikme adayi kendi kulvarinda, peek_defaa ile ayni anda (iki ayri ayar; kulvarlar birbirine dik,
        -- biri otekinin olcusune yanlilik katmaz). peekaa'da sirada beklerse sonucu iki kat gec gelirdi.
        { id = "peek_delay2", lane = "peekgec", kind = "harm", min = 40,
            states = { Peek = { delay = 2 } },
            name = "Peek'te jitter gecikmesi 2 tick (simdi 1)" },
        -- V1.0.99 (derin analiz, 4 log / 188 olum / 169 kill). Ikisi de bos kulvarlarda, can basina kill ile; ornek dolunca
        -- iyi taraf kalir (fair), bekci can basina kill belirgin duserse erken keser.
        -- Atistan sonraki surgu: olumlerin %30'u kendi atisindan sonraki 1.25 sn'de; peek tusuyla (geri donus) K/D 1.53,
        -- tussuz 0.84.
        -- V1.0.104: retreat_on / retreat2 (V1.0.99-103) listeden cikti. retreat2: 36 / 35 can, 13 / 22 kill (z +1.6), ama
        -- B kolunda geri cekilme 16 uygun atisin 2'sinde basladi ve 8 birim gitti: iki kol fiilen ayniydi, fark tesaduf.
        -- Yeni mekanizma (bkz. own.aa.retreat: konum gecmisi + mermi hasarina gore guvenli nokta, ayakta, surgu bitene
        -- kadar) yeni adla sifirdan olculur. Kontrolu senden aldigi icin beraberlikte eski ayar kalir (fair yok): ancak
        -- can basina kill belirgin artarsa kabul edilir.
        -- V1.0.106 (V1.0.105 logu): retreat3 KABUL edildi (40 / 40 can, 30 -> 52 kill, z +2.4).
        -- V1.0.107: o kabul geri alindi, retreat3 listeden cikti. B kolunda geri cekilme, hedefi oldurmeyen 45 uygun
        -- atisin 4'unde noktaya vardi (bkz. own.aa.retreat basligi); dogrudan olcu (oldurmeyen atistan sonraki 2 sn'de
        -- olum) B kolunda daha KOTUYDU (%58 / %37, 39 / 27 atis). Iki kol fiilen ayni davraniyordu: +22 kill mekanizmadan
        -- gelmis olamaz (retreat2'deki hatanin aynisi, bu kez "kabul" yonunde). Kayitli retreat3 karari okunmaz.
        -- Yeni adaylar dogrudan olcuyle ("after": plan bulunan olaydan sonraki 3 sn'nin puani, kill +1 / olum -1; A
        -- kolunda plan kurulur ama uygulanmaz) sifirdan olculur. Ikisi de kontrolu senden aldigi icin beraberlikte eski
        -- ayar kalir (fair yok); can basina kill bekcisi (z <= -2) ikisinde de gecerli.
        { id = "retreat4", lane = "hareket", kind = "after", event = "shot", min = 25, cap = 3,
            set = { auto_retreat = true },
            name = "scout / AWP atisindan sonra en yakin guvenli noktaya kos (yon tuslari iptal etmez)" },
        { id = "hit_cover", lane = "siper", kind = "after", event = "hit", min = 25, cap = 3,
            set = { hit_cover = true },
            name = "vurulup karsilik veremeyince en yakin guvenli noktaya kos (scout / AWP)" },
        -- V1.0.108 (istek: "deneyebilirsin"): siperli govde atisi (bkz. K.cover.rule). Min. damage 100'un yeni istisnasi:
        -- hedefin govdesi 70+ aliyor ama oldurmuyor, aimbot kafaya sikmadi ve yakininda guvenli nokta var (ya da burada
        -- zaten vurulamiyorsun) -> Min. damage gecici 70, atistan sonra sipere donus zorunlu. Eski body70 (siper sarti
        -- yok, donus yok) reddedilmisti (can basina kill 0.66 -> 0.39; 6 govde atisinin hepsi rakibi ~10 canla birakti,
        -- 14 devreye giristen sonraki 3 sn'de 9 olum).
        -- Olcu: kosullarin saglandigi olaydan sonraki 5 sn'nin puani (kill +1, olum -1); A kolunda kosul hesaplanir, Min.
        -- damage degismez. 5 sn: ikinci atis (surgu 1.25 sn + siperden cikis) pencereye girsin.
        -- "hareket" kulvarinda retreat4'ten SONRA ve sadece retreat4 kabul edildiyse calisir (needs): (1) govde atisi
        -- sipere donuse dayaniyor; donus ise yaramiyorsa bu aday da olculmeden bekler (yeniden tasarlanir), (2) ayni anda
        -- en fazla 4 deney kurali (unsafe_head, retreat4, hit_cover, peek_self). gate: kendi olcusu iyi olsa da can
        -- basina kill z <= -1 ise kabul edilmez (Min. damage istisnasi: ihtiyatli).
        -- V1.0.109: cover_body listeden cikti (kod duruyor, salter varsayilan kapali). Kosullari canlarin ~%4'unde
        -- saglaniyor: yeni kuralla karar icin kol basina 120 olayli can = ~3000 can (~20 saat) gerekir, yani hic karar
        -- veremezdi; o sure boyunca canlarin yarisinda Min. damage 70 istisnasi calisirdi. Ayrica lua'nin oldurucu
        -- hasar tahmini (3 merkez nokta, 4 tick'te bir) aimbot'unkinden dusuk: 8 logda gorunurlukteki ilk atislarin
        -- 210 / 381'i (%55) lua "ates-hakki yok" derken gitti. Kosul "aimbot kafaya sikmadi"yi yanlis okuyabilir.
        -- Geri cekilme (retreat4) kabul edilirse yeniden tasarlanir.
        -- V1.0.105: dort aday veriyle (z esigi beklenmeden) listeden cikarildi. Bunlar B kolunda oyunu kotulestiriyordu;
        -- ayni anda calistiklari icin canlarin cogunda en az biri acikti (son 3 log, 62 can: dordunden 0-1'i acikken
        -- K/D 1.62, 2'si acikken 0.93, 3-4'u acikken 0.45; adaylar kotu gorundukleri icin secildi, fark abartili okunur).
        --   body70 (biri seni gorurken govde 70+ icin Min. damage 70): can basina kill 0.66 -> 0.39 (29 / 33 can, z -1.5).
        --     6 govde atisinin hepsi rakibi ~10 canla birakti, ardindan olum. Min. damage 100 kuralin dogru.
        --   duel_hc70 (gorulurken scout tabani 70): atis gecikmesi ayni (medyan 0.09 / 0.08 sn), isabet %78 -> %55
        --     (23 / 34 atis). Dusuk hit chance daha erken sikmiyor, sadece iskalatiyor (hc90'in kabuluyle ayni yon).
        --   jump_block (gorulurken ziplama yok): havada olum 4 / 4 (45 / 40 can), kill 21 / 19: fayda yok, girdini kesiyor.
        --   hider_off / hider_off2: deney yerine dogrudan uygulandi (bkz. menu.hider_body, varsayilan kapali).
        -- V1.0.104: sp_floor_off (scout'ta iska olmadan Prefer safe point yok) listeden cikti: senin SSG 08 ayarinda Prefer
        -- safe point zaten acik (iki kol ayni), ustelik Avoid unsafe hitboxes'ta Head / Chest / Stomach varken Prefer
        -- safe point o bolgelerde bir sey degistirmiyor. Kosulu o an menude secili silah grubuna gore okundugu icin
        -- kulvari canlar arasinda bir calistirip bir bekletiyordu (V1.0.103 logu: 52 canin 7'sinde unsafe_head
        -- olculemedi: 2'sinde bu aday calisti, 5'inde kulvar bos kaldi).
        -- V1.0.103 (V1.0.102 logu): senin config'inde scout icin Avoid unsafe hitboxes = Head + Chest + Stomach; kafasi
        -- desync yuzunden "guvenli" olmayan rakibe hic sikilmiyor. Istek: "erken sikayim, ince yerlerden vurabileyim".
        -- B kolunda scout / AWP'de bu listeden sadece Head cikar. Can basina kill ile (hiz mi isabet mi, ikisini birden
        -- olcer). Senin listende Head yoksa iki kol ayni: bekler.
        -- V1.0.104: kosul artik scout / AWP elindeyken (o silah grubunun) okunan listene bakar (bkz. resolver.unsafe_head:
        -- K.xp.user_unsafe_head); bilinene kadar bekler.
        { id = "unsafe_head", lane = "def", kind = "kpl", min = 40, cap = 2, set = { unsafe_head = true },
            needs = function() return K.xp.user_unsafe_head == true end,
            name = "scout / AWP'de guvensiz kafa noktasina da sik (Avoid unsafe hitboxes'tan Head cikar)" },
        -- V1.0.105: peek_real hazir kararla (preset) reddedildi: 441 canda B kolunda AI peek sayisi 49 -> 29 (%41 az),
        -- peek basina puan da daha iyi degil (+0.10 / +0.07). AI peek en iyi durumun (duellolarinin %73'u kazaniliyor);
        -- aday onu azaltiyordu ama olcusu "peek basina puan" oldugu icin motor bunu goremiyordu.
        { id = "peek_real", lane = "peek", kind = "peek", min = 20, set = { peek_real = true }, preset = "A",
            name = "AI peek sadece gercek kayitta baslar (rakip defensive'deyken yola cikmaz)" },
        -- V1.0.108 (istek: "quick peek tusunu arada sirada kendin de devreye sokabilirsin"): kendiliginden AI peek (bkz.
        -- ai_peek, "kendiliginden"). Peek tusu basiliyken K/D 1.33, degilken 0.78 (8 log); AI peek duellolarinin %73'u
        -- kazaniliyor; ama DM'de tus neredeyse hic basilmiyor (V1.0.90 oturumu: 36 dakikada 1 peek).
        -- V1.0.109 duzeltmesi (bagimsiz denetim): bu iki sayi aday icin kanit degil. Tuslu K/D (32 / 24) secim etkisi
        -- ve tek bir loga dayali (guven araligi 0.79-2.26); atis basina kill iki tarafta ayni. AI peek yola cikis basina
        -- %63 (62 peek; 24 isabet, 17 atissiz, 17'si 6 sn icinde olum), %73 degil. Aday yine de olculur (deneyin
        -- amaci bu), dogru olcuyle: olayli can. Lua tusa basamaz;
        -- tusun yaptigi isi (yana cik, oldurucu atisi at, geri don) AI peek'le kendisi baslatir: scout / AWP elinde,
        -- tusa basmadan duruyorsun, kimse kafani gormuyor ve yanda (60 birime kadar) oldurucu atis var.
        -- Olcu: baslama kosullarinin saglandigi olaydan sonraki 3 sn'nin puani (kill +1, olum -1); A kolunda tarama
        -- yapilir ama yurunmez ("olcum" satiri). Eski "peek" olcusu (peek basina puan) burada ise yaramaz: A kolunda
        -- peek olmadigi icin karsilastiracak peek yok (peek_real'de de adet etkisini gorememisti). Kontrolu senden
        -- aldigi icin beraberlikte eski ayar kalir (fair yok).
        -- Olcunun kor noktasi: B kolu durumu degistirir (rakip olur, firsat biter), A kolunda ayni firsat surdukce her
        -- pencerede yeni olay acilir (cogu 0 puan): olay basina ortalama A'da 0'a dogru seyrelir. Yon korunur ama
        -- berabere yakin sonuclarda yaniltabilir; bu yuzden gate: can basina kill z <= -1 ise kabul edilmez.
        { id = "peek_self", lane = "peek", kind = "after", event = "peek", min = 25, cap = 3, gate = true,
            set = { peek_self = true },
            name = "saklanmis dururken AI peek kendiliginden baslar (peek tusu olmadan; scout / AWP)" },
        -- V1.0.93: roll. needs: sadece Home'dan roll'u actiysan olculur (kapaliyken iki kol ayni olurdu; motor roll'u
        -- hicbir zaman ACMAZ, B kolunda sadece KAPATIR). advise: karar kalici ayar yapmaz, yalnizca oneri satiri
        -- yazar (salter senin; sonuc "roll ise yariyor" ya da "kapat daha iyi" diye loga duser). Roll'un bu sunucuda
        -- kafa yemeni azaltip azaltmadigi boylece ayni oturumda, ayni rakiplere karsi olculur.
        { id = "roll_off", lane = "roll", kind = "harm", min = 40, advise = true,
            needs = function() return menu.roll ~= nil and menu.roll:raw() == true end,
            set = { roll = false },
            name = "roll kapali (roll'u actiysan: ise yarayip yaramadiginin olcumu)" },
    }

    -- Kol secimi (V1.0.90). Sayilan canlar (AFK / cift dogus haric) ikiser canlik bloklara bolunur; her kulvar her
    -- blokta bir A bir B cani gorur (kollar hep dengeli, fark en fazla 1 can). Blok icindeki sira (A-B ya da B-A):
    --   kulvarin Walsh dizisi (16 blokluk dongu) x bloga ozel ortak rastgele bit.
    -- Walsh dizileri birbirine dik oldugu icin her 32 canlik dongude HER kulvar cifti dort kol birlesimini (AA, AB,
    -- BA, BB) tam sekizer can gorur: bir kulvarin etkisi otekinin iki koluna esit dagilir, olcusune yanlilik
    -- katmaz. Dongunun 16 blogu her dongude karisik sirayla gelir (iki kulvar art arda 16 can ayni gitmesin) ve
    -- ortak rastgele bit tek bir kulvarin sirasini duzensiz yapar (oyundaki 2 / 4 / 8 canlik bir duzenle ust uste
    -- binmez); ikisi de dikligi bozmaz. Olcum (10 kulvar, 45 cift): 32'nin katlarinda ikili uyum tam %50; 40 canlik
    -- kayan pencerede ortalama sapma 0.045 (bagimsiz rastgele kollarda ~0.09), 80 canda 0.023. Sayilmayan can ayni
    -- kolu tekrarlar.
    -- (Ilk denenen "ad + blok" karmasi kulvarlari birbirine bagliyordu: bazi ciftler %99 ayni, bazilari %2 ayni
    -- donuyordu; yayinlanmadan degistirildi.)
    local function mul32(a, b)
        -- 32 bit carpma (mod 2^32), 16'lik parcalarla: double'da tasma olmaz.
        local ah, al = bit.rshift(a, 16), bit.band(a, 0xFFFF)
        local bh, bl = bit.rshift(b, 16), bit.band(b, 0xFFFF)
        return bit.tobit(bit.band(ah * bl + al * bh, 0xFFFF) * 65536 + al * bl)
    end
    -- murmur3 son karistiricisi: tam sayi -> 32 bit karma.
    xp.mix = function(v)
        local h = mul32(v + 1, 0x9E3779B1)
        h = mul32(bit.bxor(h, bit.rshift(h, 16)), 0x85EBCA6B)
        h = mul32(bit.bxor(h, bit.rshift(h, 13)), 0xC2B2AE35)
        return bit.bxor(h, bit.rshift(h, 16))
    end
    -- Blogun dongu icindeki sutunu (0-15): her 16 blokluk dongu icin ayri bir karisik sira (Fisher-Yates).
    xp.perm = { c = -1, p = {} }
    xp.column = function(block)
        local cycle = floor(block / 16)
        local perm = xp.perm
        if perm.c ~= cycle then
            perm.c = cycle
            for i = 0, 15 do
                perm.p[i] = i
            end
            for i = 15, 1, -1 do
                local j = bit.band(xp.mix(cycle * 16 + i), 0x7FFFFFFF) % (i + 1)
                perm.p[i], perm.p[j] = perm.p[j], perm.p[i]
            end
        end
        return perm.p[block % 16]
    end
    -- index: kulvarin xp.LANES'teki sirasi (1-15); g: o ana kadar sayilan can sayisi.
    xp.arm_of = function(index, g)
        local block = floor(g / 2)
        local x, parity = bit.band(index, xp.column(block)), bit.band(xp.mix(block + 7919), 1)
        while x > 0 do
            parity, x = parity + x % 2, floor(x / 2)
        end
        return ((g % 2 == 0) == (parity % 2 == 1)) and "b" or "a"
    end

    -- V1.0.109: kk = can basina kill'lerin kareleri toplami (varyans icin); look = adayin siradaki bakisi (1-3).
    local function new_arm()
        return { l = 0, k = 0, kk = 0, n = 0, x = 0, q = 0 }
    end

    xp.stat = function(id)
        local st = xp.s[id]
        if st == nil then
            st = { st = nil, look = 1, a = new_arm(), b = new_arm() }
            xp.s[id] = st
        end
        return st
    end

    -- Adayin dokundugu ogeler: { element, deger } listesi; bilinmeyen anahtar varsa nil (aday atlanir).
    xp.targets = function(c)
        local out = {}
        for key, value in pairs(c.set or {}) do
            if menu[key] == nil then
                return nil
            end
            out[#out + 1] = { menu[key], value }
        end
        for state, fields in pairs(c.states or {}) do
            local s = builder[state]
            for field, value in pairs(fields) do
                if s == nil or s[field] == nil then
                    return nil
                end
                out[#out + 1] = { s[field], value }
            end
        end
        return out
    end

    xp.pick = function(lane)
        for _, c in ipairs(xp.LIST) do
            -- after: adi gecen aday kabul edildiyse bu aday (onun alt kumesi) atlanir.
            if c.lane == lane and not xp.bad[c.id] and xp.stat(c.id).st == nil
                and not (c.after ~= nil and xp.stat(c.after).st == "B") and (c.needs == nil or c.needs()) then
                return c
            end
        end
        return nil
    end

    -- "over" yeniden kurulur: once kabul edilenler (liste sirasiyla), sonra bu canda B kolunda olan adaylar.
    xp.apply = function()
        local over = {}
        local function put(c)
            for _, t in ipairs(xp.targets(c) or {}) do
                over[t[1]] = t[2]
            end
        end
        if on(menu.enabled) then
            for _, c in ipairs(xp.LIST) do
                -- advise adaylari kalici uygulanmaz (karar sadece oneridir).
                if xp.stat(c.id).st == "B" and not xp.bad[c.id] and not c.advise then
                    put(c)
                end
            end
            if on(menu.experiments) then
                for _, lane in ipairs(xp.LANES) do
                    local cur = xp.cur[lane]
                    if cur ~= nil and cur.arm == "b" then
                        put(cur.c)
                    end
                end
            end
        end
        xp.over = over
    end

    -- V1.0.109 (istatistik denetimi: 8 log / 350 can ile kurulan benzetim, 20.000 tekrar): karar kurali degisti.
    -- Eski kural (her canda z >= 2 kabul, z <= -1 ret; ornek dolunca z >= 1 kabul, fair'de z >= 0) hic etkisi olmayan
    -- adayi %13-25 (fair'de %41-45) olasilikla kabul ediyordu; can basina kill z'si Poisson varyansi varsayiyordu
    -- (gercekte varyans ortalamanin 1.73 kati: z 1.3 kat sisik). Bugune kadarki 26 kararin 8'i kabuldu; hic etkisi
    -- olmayan adaylarla da ~5.4 kabul beklenirdi. Yeni kural (grup-sirali test):
    --   * aday basina N birim (kol basina; kind'e gore xp.SEQ.N), uc bakis: N/3, 2N/3, N;
    --   * bakis j'de esik C[j] = 2.90 / 2.05 / 1.68 (O'Brien-Fleming tipi, tek yonlu %5);
    --   * z >= C[j] (kill disindaki olculerde ayrica can basina kill z >= 0) -> B kabul;
    --   * ilk iki bakista z < 0 -> A kalir; son bakista esik gecilmediyse A kalir; arada -> sonraki bakis;
    --   * varyans verinin kendisinden (Welch); guvenlik: iki kolda 30+ can ve can basina kill z <= -3 -> A.
    -- Etkisiz aday en fazla ~%5, %10 kotu aday %1'in altinda kabul edilir; can basina kill'de +%30-40'lik etki ~430-470
    -- canda (~3 saat oyun) bulunur, %10-20'lik etki 10 saatte bile guvenilir bulunamaz (o zaman A kalir: guvenli
    -- taraf). Bedel: karar eskisinden 3-4 kat gec gelir. Listedeki min / cap / fair / gate alanlari eski kuralin;
    -- artik okunmuyor (verilmis kararlarin kaydi icin duruyor).
    xp.SEQ = { C = { 2.90, 2.05, 1.68 }, SAFETY_Z = -3, SAFETY_L = 30, FLOOR = 1e-4,
        N = { kpl = 300, after = 120, harm = 360, airharm = 300, kps = 420, peek = 120 },
        UNIT = { kpl = "can", after = "olayli can", harm = "mermi", airharm = "can", kps = "atis", peek = "peek" } }

    local function size(c, r)
        return c.kind == "kpl" and r.l or r.n
    end

    -- Ortalama farki (B - A) / standart hata, ornek varyansiyla (en az FLOOR). Bir kolda 2'den az birim varsa 0.
    local function welch(an, ax, aq, bn, bx, bq)
        if an < 2 or bn < 2 then
            return 0
        end
        local fl = xp.SEQ.FLOOR
        local va = max((aq - ax * ax / an) / (an - 1), fl)
        local vb = max((bq - bx * bx / bn) / (bn - 1), fl)
        return (bx / bn - ax / an) / sqrt(va / an + vb / bn)
    end
    xp.welch = welch

    -- Adayin bakis j'deki birim sayisi (kol basina).
    xp.checkpoint = function(c, j)
        return math.ceil(j * (c.N or xp.SEQ.N[c.kind] or 300) / 3)
    end

    -- Can basina kill farki (pozitif = B daha iyi).
    xp.zk = function(a, b)
        return welch(a.l, a.k, a.kk or 0, b.l, b.k, b.kk or 0)
    end

    -- Adayin kendi olcusu (pozitif = B daha iyi).
    xp.z = function(c)
        local st = xp.stat(c.id)
        local a, b = st.a, st.b
        if c.kind == "kpl" then
            return xp.zk(a, b)
        elseif c.kind == "kps" then
            -- Atis basina kill (0 / 1): kareler toplami toplamin kendisi.
            return welch(a.n, a.x, a.x, b.n, b.x, b.x)
        end
        local z = welch(a.n, a.x, a.q, b.n, b.x, b.q)
        -- Zarar olculerinde dusuk iyi; puan olculerinde (peek, after) yuksek iyi.
        return (c.kind == "harm" or c.kind == "airharm") and -z or z
    end

    xp.text = function(c)
        local st = xp.stat(c.id)
        local function arm(r)
            if c.kind == "harm" then
                return ("%d can %d mermi zarar %.2f"):format(r.l, r.n, r.n > 0 and r.x / r.n or 0)
            elseif c.kind == "airharm" then
                return ("%d can hava zarari %.2f/can"):format(r.l, r.n > 0 and r.x / r.n or 0)
            elseif c.kind == "kps" then
                return ("%d can %d atis %d kill"):format(r.l, r.n, r.x)
            elseif c.kind == "peek" then
                return ("%d can %d peek puan %+.2f"):format(r.l, r.n, r.n > 0 and r.x / r.n or 0)
            elseif c.kind == "after" then
                -- V1.0.109: birim olayli can; puan = canin ilk olayindan sonraki kill sayisi, o canda olduysen -1.
                return ("%d can %d kill, %d olayli can, olaydan sonra puan %+.2f"):format(r.l, r.k, r.n,
                    r.n > 0 and r.x / r.n or 0)
            end
            return ("%d can %d kill"):format(r.l, r.k)
        end
        local look = st.look or 1
        return ("A %s | B %s | z %+.1f | kill/can z %+.1f | bakis %d/3: kol basina %d %s"):format(arm(st.a), arm(st.b),
            xp.z(c), xp.zk(st.a, st.b), look, xp.checkpoint(c, look), xp.SEQ.UNIT[c.kind] or "birim")
    end

    xp.judge = function(c)
        local st = xp.stat(c.id)
        if st.st ~= nil then
            return
        end
        local a, b, S = st.a, st.b, xp.SEQ
        local zk, z = xp.zk(a, b), xp.z(c)
        local verdict, why
        if a.l >= S.SAFETY_L and b.l >= S.SAFETY_L and zk <= S.SAFETY_Z then
            verdict, why = "A", ("can basina kill belirgin dustu (z %+.2f, guvenlik siniri)"):format(zk)
        else
            local j = st.look or 1
            local m = min(size(c, a), size(c, b))
            if m < xp.checkpoint(c, j) then
                return
            end
            -- Birden fazla bakis noktasi birden gecildiyse sonuncusu karar verir.
            while j < 3 and m >= xp.checkpoint(c, j + 1) do
                j = j + 1
            end
            st.look = j
            if z >= S.C[j] and (c.kind == "kpl" or zk >= 0) then
                verdict, why = "B", ("%d. bakista belirgin daha iyi (z %+.2f >= %.2f)"):format(j, z, S.C[j])
            elseif j == 3 then
                verdict, why = "A", z >= S.C[j] and ("olcusu iyi ama can basina kill dusuk (z %+.2f)"):format(zk)
                    or ("ornek doldu, fark yeterli degil (z %+.2f < %.2f)"):format(z, S.C[j])
            elseif z < 0 then
                verdict, why = "A", ("%d. bakista kotu tarafta (z %+.2f)"):format(j, z)
            else
                -- Karar yok: sonraki bakisa kadar devam (bakis durumu diske yazilsin).
                st.look = j + 1
                xp.verdict_dirty = true
                print(("[%s] deney ara bakis: %s %d/3, karar yok, devam (z %+.2f, esik %.2f) | %s"):format(SCRIPT, c.id,
                    j, z, S.C[j], xp.text(c)))
                return
            end
        end
        if verdict ~= nil then
            local text = xp.text(c)
            st.st = verdict
            xp.verdict_dirty = true
            local outcome = verdict == "B" and "KABUL, kalici" or "RED, eski ayar kalir"
            if c.advise then
                -- Ayar degismez; salter kullanicinin.
                outcome = verdict == "B" and "ONERI: aday daha iyi, ayari sen degistir" or "ONERI: simdiki ayar kalsin"
            end
            print(("[%s] deney SONUCU: %s (%s) -> %s (%s) | %s"):format(SCRIPT, c.id, c.name, outcome, why, text))
        end
    end

    xp.save = function()
        local c = {}
        for _, cand in ipairs(xp.LIST) do
            local st = xp.s[cand.id]
            if st ~= nil then
                c[cand.id] = { st = st.st, look = st.look,
                    a = { l = st.a.l, k = st.a.k, kk = st.a.kk, n = st.a.n, x = st.a.x, q = st.a.q },
                    b = { l = st.b.l, k = st.b.k, kk = st.b.kk, n = st.b.n, x = st.b.x, q = st.b.q } }
            end
        end
        -- V1.0.109: kayit surumu 2 (kk ve look eklendi).
        pcall(database.write, xp.key, { v = 2, life = xp.life, n = xp.count, c = c })
    end

    xp.load = function()
        local ok, d = pcall(database.read, xp.key)
        if not ok or type(d) ~= "table" or (d.v ~= 1 and d.v ~= 2) then
            return
        end
        if finite(d.life) and d.life >= 0 then
            xp.life = floor(d.life)
        end
        if finite(d.n) and d.n >= 0 then
            xp.count = floor(d.n)
        end
        if type(d.c) ~= "table" then
            return
        end
        for _, cand in ipairs(xp.LIST) do
            local r = d.c[cand.id]
            if type(r) == "table" then
                local st = xp.stat(cand.id)
                if r.st == "A" or r.st == "B" then
                    st.st = r.st
                end
                if finite(r.look) and r.look >= 1 and r.look <= 3 then
                    st.look = floor(r.look)
                end
                for _, arm in ipairs({ "a", "b" }) do
                    local src = r[arm]
                    if type(src) == "table" then
                        -- x (toplam) puan olculerinde (peek, after) eksi olabilir. V1.0.107'ye kadar eksi toplam
                        -- okunmuyordu (0 kaliyordu): oyun yeniden acilinca eksideki kol notr gorunuyordu.
                        for _, f in ipairs({ "l", "k", "kk", "n", "x", "q" }) do
                            if finite(src[f]) and (src[f] >= 0 or f == "x") then
                                st[arm][f] = src[f]
                            end
                        end
                    end
                end
                -- V1.0.109: eski kayit (surum 1). kk (can basina kill'in kareleri toplami) tutulmuyordu: 8 logdaki
                -- varyans / ortalama orani (1.73, 350 can) ile tahmin edilir (kk = 1.73 k + k^2 / l); bundan sonraki
                -- canlar gercek degeri ekler. "after" olcusunun birimi degisti (olay penceresi -> olayli can): eski
                -- n / x / q atilir (V1.0.107-108 oyunda hic calismadi, kayipsiz).
                if d.v == 1 and st.st == nil then
                    for _, arm in ipairs({ "a", "b" }) do
                        local s = st[arm]
                        s.kk = s.l > 0 and (1.73 * s.k + s.k * s.k / s.l) or 0
                        if cand.kind == "after" then
                            s.n, s.x, s.q = 0, 0, 0
                        end
                    end
                    xp.migrated = (xp.migrated or 0) + 1
                end
            end
        end
    end

    xp.reset = function()
        xp.s, xp.cur, xp.lifec, xp.life, xp.pk, xp.count, xp.ev = {}, {}, nil, 0, nil, 0, {}
        xp.apply()
        xp.save()
        xp.flush()
        print(("[%s] deney sonuclari silindi: butun adaylar bastan olculecek"):format(SCRIPT))
    end

    -- Kulvar ozeti (yukleme satiri ve ara durum).
    xp.summary = function()
        local parts, kept = {}, {}
        for _, lane in ipairs(xp.LANES) do
            local c = xp.pick(lane)
            local state = c ~= nil and c.id or "bitti"
            if c == nil then
                -- Kosulu (needs) saglanmadigi icin bekleyen aday varsa "bekliyor".
                for _, w in ipairs(xp.LIST) do
                    if w.lane == lane and w.needs ~= nil and xp.stat(w.id).st == nil and not xp.bad[w.id] then
                        state = "bekliyor"
                    end
                end
            end
            parts[#parts + 1] = ("%s: %s"):format(lane, state)
        end
        for _, c in ipairs(xp.LIST) do
            if xp.stat(c.id).st == "B" and not c.advise then
                kept[#kept + 1] = c.id
            end
        end
        return ("%s | kalici: %s"):format(table.concat(parts, ", "), #kept > 0 and table.concat(kept, ", ") or "yok")
    end

    -- Canin sonu: olum ya da (round sunucusunda) hayatta kalinan round. AFK cani ve 5 sn'den kisa olumsuz can sayilmaz.
    xp.close = function(died)
        local L = xp.lifec
        if L == nil then
            return
        end
        xp.lifec = nil
        -- V1.0.109: olayli canin puani (bkz. xp.event) can sonunda yazilir; sayilmayan canin olaylari atilir.
        local events = xp.ev
        xp.ev = {}
        if L.afk or (not died and realtime() - L.at < 5) then
            return
        end
        -- V1.0.91: can ozeti (sure, kill, kare suresi). Kare suresi kollara gore karsilastirilir: bir deney kolu FPS'i
        -- dusuruyorsa (ornegin yuksek hit chance tabaninda aimbot'un daha cok tarama yapmasi) buradan gorulur.
        local P = K.perf
        if on(menu.hit_log) and P.tf ~= nil and L.frames ~= nil then
            local frames, sum, over = P.tf - L.frames, P.ts - L.sum, P.t50 - L.over50
            print(("[%s] deney can sonu: can %d | %d sn | kill %d | %s | kare ort %.1f ms, 50 ms ustu %d"):format(SCRIPT,
                xp.life, floor(realtime() - L.at + 0.5), L.kills, died and "oldun" or "hayatta",
                frames > 0 and sum / frames or 0, over))
        end
        xp.count = xp.count + 1
        for _, lane in ipairs(xp.LANES) do
            local cur = xp.cur[lane]
            if cur ~= nil then
                local r = xp.stat(cur.c.id)[cur.arm]
                r.l, r.k, r.kk = r.l + 1, r.k + L.kills, (r.kk or 0) + L.kills * L.kills
                if cur.c.kind == "airharm" then
                    r.n, r.x, r.q = r.n + 1, r.x + L.air, r.q + L.air * L.air
                elseif cur.c.kind == "after" then
                    -- Olayli can: ilk olaydan sonraki kill'ler, olduysen -1 (round sonunda hayattaysan olum yok).
                    local p = events[cur.c.id]
                    if p ~= nil then
                        local y = p.kills - (died and 1 or 0)
                        r.n, r.x, r.q = r.n + 1, r.x + y, r.q + y * y
                    end
                end
                xp.judge(cur.c)
                if xp.stat(cur.c.id).st == nil and xp.life % 10 == 0 and on(menu.hit_log) then
                    print(("[%s] deney durumu: %s %s | %s"):format(SCRIPT, lane, cur.c.id, xp.text(cur.c)))
                end
            end
        end
        xp.save()
        -- V1.0.106: GameSense veritabanini diske ancak oyun duzgun kapaninca yaziyor; V1.0.103'un son oturumunda (31 can,
        -- 2 karar) oyun kaydetmeden kapandi ve hepsi kayboldu. Karar ciktiginda ve 5 canda bir diske yazilir (can sonu:
        -- DM'de olunce, round sunucusunda round bitince).
        if xp.verdict_dirty or xp.count % 5 == 0 then
            xp.flush()
        end
    end

    xp.flush = function()
        xp.verdict_dirty = false
        local ok, flush = pcall(function() return database.flush end)
        if ok and type(flush) == "function" then
            pcall(flush)
        end
    end

    xp.begin = function()
        xp.close(false)
        xp.cur, xp.ev = {}, {}
        if not (on(menu.enabled) and on(menu.experiments)) then
            xp.apply()
            return
        end
        xp.life = xp.life + 1
        local parts = {}
        for index, lane in ipairs(xp.LANES) do
            local c = xp.pick(lane)
            if c ~= nil then
                -- Kol, SAYILAN can sayisindan (xp.count): sayilmayan can (AFK, cift dogus) ayni kolu tekrarlar; boylece
                -- her olumde iki kez dogus olayi gelen sunucuda gercek canlarin hepsi ayni kola dusmez.
                local b_arm = xp.arm_of(index, xp.count) == "b"
                xp.cur[lane] = { c = c, arm = b_arm and "b" or "a" }
                parts[#parts + 1] = ("%s %s %s"):format(lane, c.id, b_arm and "B" or "A")
            end
        end
        xp.lifec = { afk = false, kills = 0, air = 0, at = realtime(), frames = K.perf.tf, sum = K.perf.ts,
            over50 = K.perf.t50 }
        xp.air_at, xp.pk = nil, nil
        xp.apply()
        if #parts > 0 and on(menu.hit_log) then
            print(("[%s] deney: can %d | %s"):format(SCRIPT, xp.life, table.concat(parts, " | ")))
        end
    end

    -- AFK modu ya da dogdugundan beri 3+ sn hic tusa basmadin (otomatik AFK 8 sn'de acilir; aradaki olumler de
    -- oyun degil).
    xp.idle = function()
        return afk.on or (afk.idle_since ~= nil and realtime() - afk.idle_since >= 3)
    end

    -- Yenen mermi (zarar: kafa 1, govde hasar / 100, iska 0). Havadaki mermi hava kulvarina (can basina toplam) gider.
    xp.bullet = function(harm, state)
        local L = xp.lifec
        if L == nil then
            return
        end
        -- Bostayken yenen mermi sayilmaz; AFK modu actiysa can da sayilmaz (dogusta 3-8 sn bos durup sonra oynanan can
        -- sayilir, sadece o bos saniyelerin mermileri atilir).
        if xp.idle() then
            if afk.on then
                L.afk = true
            end
            return
        end
        -- V1.0.84: inisten sonraki 0.75 sn de hava kulvarina (inis teleportu / yerde tutma / yeniden ziplama sonucu).
        local since_air = realtime() - (xp.air_at or -huge)
        if state == "Air" or state == "Air crouch" or (since_air >= 0 and since_air <= 0.75) then
            L.air = L.air + harm
            return
        end
        -- Yerdeki mermi butun "harm" kulvarlarinin adayina yazilir (kollari birbirinden bagimsiz doner). when = "dt"
        -- adaylari sadece sniper exploit'i DT olan canlarin mermisini sayar (Hide shots canlarinda iki kollari ayni).
        -- Canin ayarina bakilir, o anki DT durumuna degil: atistan sonra DT'nin kapali kaldigi anlar adayin (ornegin
        -- recharge_free) tam da degistirdigi yerdir, onlari atmak olcuyu yanli yapardi.
        local dt = menu.sniper_exploit == nil or menu.sniper_exploit:get() ~= "Hide shots"
        for _, lane in ipairs(xp.LANES) do
            local cur = xp.cur[lane]
            if cur ~= nil and cur.c.kind == "harm" and (cur.c.when ~= "dt" or dt) then
                local r = xp.stat(cur.c.id)[cur.arm]
                r.n, r.x, r.q = r.n + 1, r.x + harm, r.q + harm * harm
            end
        end
    end

    -- "after" olcusu (V1.0.107). Olay: sipere donus plani bulundu (what: "shot" = scout / AWP atisi, "hit" = oldurmeyen
    -- mermi yedin; bkz. K.retreat.trigger). Iki kolda da ayni kosulla yazilir; A kolunda plan uygulanmaz. Sonuc: olaydan
    -- sonraki EV_WINDOW sn'nin puani: kill +1, olum -1, ikisi birden ya da hicbiri 0 ("peek" olcusuyle ayni). Sadece
    -- olum sayilsaydi kacmak hep kazanirdi: kacarken kaybedilen kill (A kolunda ikinci atis ~1.25 sn'de gelir) hic
    -- gorunmezdi. 3 sn: B kolunda siperden yeniden cikisin sonucu da pencereye girsin (2 sn'de sadece ertelenen olum
    -- "sag kaldin" sayilirdi). Atis olayinda hedefin ilk 0.5 sn'deki olumu puan degildir (atisin kendi sonucu, kollardan
    -- bagimsiz); sonraki kill puandir. Bekleyen olay varken gelen yeni olay ona katilir (bir olum / kill bir kez
    -- sayilir). AFK'nin olaylari sayilmaz.
    -- V1.0.108: iki olay turu daha. "body" = siperli govde kuralinin kosullari saglandi (bkz. K.cover.rule), "peek" =
    -- kendiliginden AI peek'in baslama kosullari saglandi (bkz. ai_peek, "kendiliginden"). Ikisi de kosul suren her
    -- tick cagrilir: bekleyen olay varken katilir, penceresi bitince yenisi acilir (iki kolda ayni tanim; A kolunda
    -- kosul hic bozulmadan surse de olay sayisi B koluyla ayni hizda artar). Pencere aday basina (c.window; yoksa
    -- EV_WINDOW).
    -- V1.0.109: yukaridaki pencere puani karar icin kullanilmiyor (bkz. xp.event: olcu birimi olayli can).
    xp.EV_WINDOW = 3
    xp.ev = {}
    xp.measuring = function(what)
        if xp.lifec == nil then
            return false
        end
        for _, lane in ipairs(xp.LANES) do
            local cur = xp.cur[lane]
            if cur ~= nil and cur.c.kind == "after" and cur.c.event == what then
                return true
            end
        end
        return false
    end
    -- V1.0.109 (istatistik denetimi): olcu birimi olay penceresi degil, OLAYLI CAN. Pencere puani (3-5 sn icinde
    -- kill +1 / olum -1) pencereden sonra gelen bedeli gormuyordu (B kolu yerini belli edip 6. saniyede oluyorsa),
    -- A kolunda suren firsat her pencerede yeni olay acip ortalamayi seyreltiyordu ve B'nin kendi degistirdigi
    -- olaylari sayiyordu; benzetimde biraz zararli adaylari %29-44 kabul ediyordu. Yeni puan: canin ilk olayindan
    -- sonra aldigin kill sayisi, o canda olduysen -1 (ilk atis olayinin kendi hedefinin ilk 0.5 sn'deki olumu
    -- atisin sonucudur, sayilmaz). Ilk olaya kadar iki kol ayni davranir ve kollar rastgele dagitilir: fark yansiz.
    -- Donus: yeni bir olay acildi mi (log satiri olay basina bir kez) ve bu olayin penceresinden kalan sure (sn;
    -- olcen aday yoksa nil). Pencere artik sadece log satiri ve A kolundaki kuru olcumun temposu icin: kuru olcum
    -- kalan sure boyunca kosullari yeniden hesaplamaz.
    xp.event = function(what, target)
        if xp.lifec == nil or xp.idle() then
            return false, nil
        end
        local now = realtime()
        local created, left = false, nil
        for _, lane in ipairs(xp.LANES) do
            local cur = xp.cur[lane]
            if cur ~= nil and cur.c.kind == "after" and cur.c.event == what then
                local id = cur.c.id
                local p = xp.ev[id]
                if p == nil then
                    p = { first = now, at = now, kills = 0, target = what == "shot" and target or nil,
                        win = cur.c.window or xp.EV_WINDOW }
                    xp.ev[id] = p
                    created = true
                elseif now < p.at or now - p.at > p.win then
                    p.at = now
                    created = true
                end
                left = max(left or 0, p.win - (now - p.at))
            end
        end
        return created, left
    end
    -- Kill aldin: o canda olayi olan her adaya yazilir (ilk atis olayinin kendi hedefi ilk 0.5 sn'de olduyse yazilmaz).
    xp.ev_kill = function(victim)
        local now = realtime()
        for _, p in pairs(xp.ev) do
            local age = now - p.first
            if age >= 0 and not (p.target ~= nil and p.target == victim and age <= 0.5) then
                p.kills = p.kills + 1
            end
        end
    end

    -- AI peek basladi ("peek" olcusu): o an 0 puanla sayilir; sonraki 3 sn'de kill +1, olum -1 (ikisi de olursa 0).
    -- AFK'nin peek'leri sayilmaz.
    xp.peek_start = function()
        xp.pk = nil
        if xp.lifec == nil or xp.idle() then
            return
        end
        local cur = xp.cur.peek
        if cur == nil or cur.c.kind ~= "peek" then
            return
        end
        local r = xp.stat(cur.c.id)[cur.arm]
        r.n = r.n + 1
        xp.pk = { at = realtime(), r = r, score = 0 }
    end

    -- delta: +1 kill, -1 olum. Puan -1..+1 arasinda kalir; toplam ve kareler toplami farkla guncellenir.
    xp.peek_score = function(delta)
        local pk = xp.pk
        if pk == nil or realtime() - pk.at > 3 or realtime() < pk.at then
            return
        end
        if (delta > 0 and pk.kill) or (delta < 0 and pk.death) then
            return
        end
        if delta > 0 then
            pk.kill = true
        else
            pk.death = true
        end
        local old = pk.score
        pk.score = old + delta
        pk.r.x = pk.r.x + delta
        pk.r.q = pk.r.q + pk.score * pk.score - old * old
    end

    listen("setup_command", protect("deney tick", function()
        if xp.lifec ~= nil then
            if afk.on then
                xp.lifec.afk = true
            end
            if exposure.airborne == true then
                xp.air_at = realtime()
            end
            return
        end
        -- Acik can yok: dogus olayi kacmis ya da script can ortasinda yuklenmis olabilir (olumden sonraki 1 sn haric).
        local lp = local_player()
        if lp ~= nil and alive(lp) and realtime() >= (xp.dead_until or -huge) then
            xp.begin()
        end
    end))

    listen("player_spawn", protect("deney spawn", function(e)
        local lp = local_player()
        if lp == nil or userid_index(e.userid) ~= lp then
            return
        end
        -- Onceki can aciksa (round sonu, olmedin) kapanir; yenisi ilk canli tick'te baslar.
        xp.close(false)
        xp.dead_until = nil
    end))

    listen("player_death", protect("deney death", function(e)
        local lp = local_player()
        if lp == nil then
            return
        end
        local victim, attacker = userid_index(e.userid), userid_index(e.attacker)
        if victim == lp then
            xp.dead_until = realtime() + 1
            -- Hic tusa basmadan olduysen (otomatik AFK henuz acilmadan) o can da sayilmaz.
            if xp.lifec ~= nil and xp.idle() then
                xp.lifec.afk = true
            end
            xp.peek_score(-1)
            xp.pk = nil
            xp.close(true)
        elseif attacker == lp and victim ~= nil and is_enemy(victim) and xp.lifec ~= nil and not xp.idle() then
            xp.lifec.kills = xp.lifec.kills + 1
            xp.peek_score(1)
            xp.ev_kill(victim)
            local shot = xp.shot
            if shot ~= nil and e.weapon == "ssg08" and realtime() - shot.at <= 0.5 and not shot.done then
                shot.done = true
                for _, r in ipairs(shot.arms) do
                    r.x = r.x + 1
                end
            end
        end
    end))

    -- Scout atisi (atis kulvari, kps): AFK'nin otomatik atislari sayilmaz.
    listen("aim_fire", protect("deney aim_fire", function()
        if xp.lifec == nil or xp.idle() or current.weapon ~= "CWeaponSSG08" then
            return
        end
        -- Atis iki atis kulvarinin "kps" adayina da yazilir.
        local arms = {}
        for _, lane in ipairs(xp.LANES) do
            local cur = xp.cur[lane]
            if cur ~= nil and cur.c.kind == "kps" then
                local r = xp.stat(cur.c.id)[cur.arm]
                r.n = r.n + 1
                arms[#arms + 1] = r
            end
        end
        if #arms > 0 then
            xp.shot = { at = realtime(), arms = arms, done = false }
        end
    end))

    listen("level_init", protect("deney level_init", function()
        -- Harita degisimi: acik can sayilmadan atilir.
        xp.lifec, xp.shot, xp.dead_until, xp.pk, xp.ev = nil, nil, nil, nil, {}
    end))

    listen("shutdown", protect("deney shutdown", function()
        xp.save()
    end))

    -- Yukleme: taninmayan salteri olan aday atlanir (bir kez yazilir), kayit okunur, kabul edilenler uygulanir.
    for _, c in ipairs(xp.LIST) do
        if xp.targets(c) == nil then
            xp.bad[c.id] = true
            print(("[%s] deney: %s atlandi (menude salteri yok)"):format(SCRIPT, c.id))
        end
    end
    xp.load()
    -- V1.0.105: hazir karar (preset). Deneyin kendi z esigi beklenmeden, loglardaki dogrudan olcumle verilen karar:
    -- kayitta sonucu olmayan adaya yuklemede yazilir ("A" = calismaz, eski ayar kalir; "B" = kalici). "Reset experiment
    -- results" bunu da siler; lua yeniden yuklenince geri gelir.
    for _, c in ipairs(xp.LIST) do
        local st = c.preset ~= nil and not xp.bad[c.id] and xp.stat(c.id) or nil
        if st ~= nil and st.st == nil then
            st.st = c.preset
            print(("[%s] deney: %s hazir kararla %s (loglardaki dogrudan olcum)"):format(SCRIPT, c.id,
                c.preset == "B" and "kabul edildi" or "reddedildi"))
        end
    end
    xp.apply()
    if xp.migrated ~= nil then
        print(("[%s] deney: kayit V1.0.109 kuralina tasindi (%d aday; kill varyansi tahminle baslar, olayli can olculeri sifirdan)"):format(
            SCRIPT, xp.migrated))
    end
    print(("[%s] deney motoru: %s (%d can olculdu) | karar kurali: 3 bakis, esik z 2.90 / 2.05 / 1.68"):format(SCRIPT,
        xp.summary(), xp.life))
end
K.xp.init()

listen("shutdown", protect("shutdown", function()
    set_native_visible(true)
    reset_overrides()
    plist_reset(false)
    persist.save(true)
end))

end

-- Kalici hafiza yuklenir; kac oyuncu hatirlandigi surum satirina eklenir.
do
    -- V1.0.45: Auto AFK varsayilani kapandi; V1.0.37-44'ten kayitli config'te acik kalmasin (bir kez kapatilir).
    -- V1.0.55: bayrak ilk config yuklemesinde yazilir ve sonra birakilir (eskiden yuklemede yaziliyor, oturum boyunca
    -- her config yuklemesinde Auto AFK'yi kapatiyordu).
    local ok_m, done = pcall(database.read, "nykle_win_gs_afkauto45")
    afk.migrate = not (ok_m and done == true)
    afk.hyp77 = not (function()
        local ok, d = pcall(database.read, "nykle_win_gs_hyp77")
        return ok and d == true
    end)()
    afk.nade74 = not (function()
        local ok, d = pcall(database.read, "nykle_win_gs_nade74")
        return ok and d == true
    end)()
    afk.migrate71 = not (function()
        local ok, d = pcall(database.read, "nykle_win_gs_afkauto71")
        return ok and d == true
    end)()
    -- V1.0.47: In-air hit chance varsayilani 40 -> 0 (senin hc'n). Kayitli config'teki eski varsayilan 40 bir kez 0 olur;
    -- elle baska bir deger sectiysen dokunulmaz.
    -- Element olusurken varsayilan (0) yazilir; kayitli 40 ancak config yuklenince gelir. Bayrak ilk config yuklemesinde
    -- deger gorulunce yazilir (yuklenmeden yazilirsa sonraki oturumda 40 geri gelirdi); sonra elle secilen 40'a dokunulmaz.
    local ok_a, done_a = pcall(database.read, "nykle_win_gs_airhc47")
    resolver.air_migrate = not (ok_a and done_a == true)
    local ok_t, done_t = pcall(database.read, "nykle_win_gs_tt48")
    afk.tt_migrate = not (ok_t and done_t == true)
    -- V1.0.58: desync keeper (egik) kayitli config'te kapali kaldiysa ilk config yuklemesinde bir kez acilir.
    local ok_c, done_c = pcall(database.read, "nykle_win_gs_cc58")
    own.aa.cc_migrate = not (ok_c and done_c == true)
    -- V1.0.59: DT cifti kayitli config'te acik kaldiysa ilk config yuklemesinde bir kez kapatilir.
    local ok_p, done_p = pcall(database.read, "nykle_win_gs_dtpair59")
    own.aa.pair_migrate = not (ok_p and done_p == true)
    -- V1.0.66: ping spike kapatma ve quick stop Early kayitli config'te kapaliysa ilk yuklemede bir kez acilir.
    local ok_x, done_x = pcall(database.read, "nykle_win_gs_x66")
    own.aa.x66_migrate = not (ok_x and done_x == true)
    -- V1.0.105: kafa saklayana govde kurali kayitli config'te acik kaldiysa ilk config yuklemesinde bir kez kapatilir.
    -- (do blogu: ana fonksiyonun 200 yerel degisken siniri.)
    do
        local ok_h, done_h = pcall(database.read, "nykle_win_gs_hider105")
        own.aa.hider_migrate = not (ok_h and done_h == true)
    end
    listen("post_config_load", protect("afk auto migrate", function()
        if afk.migrate then
            afk.migrate = false
            pcall(database.write, "nykle_win_gs_afkauto45", true)
        end
        if afk.hyp77 then
            afk.hyp77 = false
            pcall(menu.hypotheses.set, menu.hypotheses, false)
            pcall(database.write, "nykle_win_gs_hyp77", true)
        end
        if afk.nade74 then
            afk.nade74 = false
            pcall(menu.nade_aim.set, menu.nade_aim, false)
            pcall(menu.nade_smoke.set, menu.nade_smoke, false)
            pcall(database.write, "nykle_win_gs_nade74", true)
        end
        if afk.migrate71 then
            afk.migrate71 = false
            pcall(menu.afk_auto.set, menu.afk_auto, true)
            pcall(database.write, "nykle_win_gs_afkauto71", true)
        end
        if resolver.air_migrate then
            resolver.air_migrate = false
            if menu.air_hc:get() == 40 then
                pcall(menu.air_hc.set, menu.air_hc, 0)
            end
            pcall(database.write, "nykle_win_gs_airhc47", true)
        end
        if own.aa.cc_migrate then
            own.aa.cc_migrate = false
            pcall(menu.crouch_cap.set, menu.crouch_cap, true)
            pcall(database.write, "nykle_win_gs_cc58", true)
        end
        if own.aa.pair_migrate then
            own.aa.pair_migrate = false
            pcall(menu.dt_pair.set, menu.dt_pair, false)
            pcall(database.write, "nykle_win_gs_dtpair59", true)
        end
        if own.aa.hider_migrate then
            own.aa.hider_migrate = false
            pcall(menu.hider_body.set, menu.hider_body, false)
            pcall(database.write, "nykle_win_gs_hider105", true)
        end
        if own.aa.x66_migrate then
            own.aa.x66_migrate = false
            pcall(menu.ping_off.set, menu.ping_off, true)
            pcall(menu.qs_early.set, menu.qs_early, true)
            pcall(database.write, "nykle_win_gs_x66", true)
        end
        if afk.tt_migrate then
            afk.tt_migrate = false
            pcall(menu.trash_talk.set, menu.trash_talk, false)
            pcall(database.write, "nykle_win_gs_tt48", true)
        end
    end))
    local loaded = persist.load()
    print(("[%s] V%s (%s edition) yuklendi%s"):format(SCRIPT, VERSION, "GameSense",
        loaded > 0 and (" (hafiza: %d oyuncu)"):format(loaded) or ""))
    -- V1.0.60: kendi resolver kol secimindeki rastgele cekim (183 kararin hepsi "deneme" cikti) bir kez olculur.
    if on(menu.resolver_log) then
        hypothesis.own.probe()
    end
end

end

do
    local ok, err = xpcall(nykle_main, function(e)
        local traceback = type(debug) == "table" and debug.traceback
        return traceback and traceback(tostring(e), 2) or tostring(e)
    end)
    if not ok then
        print("[Nykle.win] YUKLENEMEDI (bu hatayi gonder): " .. tostring(err))
        error(err, 0)
    end
end