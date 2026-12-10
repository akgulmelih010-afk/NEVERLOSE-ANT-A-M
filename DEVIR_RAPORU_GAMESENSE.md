# Nykle.win GameSense edition: devir raporu (V1.0.110)

Bu rapor işi devralacak kişi ya da oturum için yazıldı. Önce özeti oku, sonra ihtiyacın olan bölüme git. Sürüm sürüm ayrıntı
`README.md` → "GameSense edition" bölümünde; Neverlose sürümünün eski devir notu `DEVIR_NOTU.md`.

## 0. Özet

- **Dosya:** `Nykle.win.gamesense.lua`, **V1.0.110**, 14 424 satır. Kullanıcı oyunda `Nykle_win_gamesense.lua` adıyla yüklüyor.
  Dal: `claude/loving-fermi-99v29v`. Taslak PR: akgulmelih010-afk/NEVERLOSE-ANT-A-M#2 (taban `claude/csgo-hvh-anti-aim-kkh1vh`).
- **Oyun:** CS:GO (legacy), HvH sunucuları: `dm_hvh_fysnow_bc_aurorahvh`, `dm_twentysixer_*_aurorahvh` ve de_mirage round
  sunucuları. Rakipler de hile kullanıyor (defensive, anti-aim, roll).
- **Son gerçek veri:** 8 log, V1.0.94–1.0.105 (13 498 satır, 1082 düello, 323 ölüm, 294 kill). V1.0.106–1.0.110 oyunda
  **hiç oynanmadı**. Sıradaki iş yeni bir `nykle_log.txt` beklemek.
- **Çalışan deneyler (4):** `unsafe_head` (def), `retreat4` (hareket), `hit_cover` (siper), `peek_self` (peek).
  Karar kuralı V1.0.109'dan beri grup-sıralı: üç bakış, tek yönlü eşikler.
- **Son iki sürüm:**
  - V1.0.109: yeni karar kuralı, can başına olaylı ölçü, görüş takibi düzeltmesi, log ekleri.
  - V1.0.110: reddedilen 5 denetim elle yapıldı. İki hata düzeltildi: AI peek donma süresinde başlıyordu; whitelist sebebi
    sadece ilk bekletilen rakip için yazılıyordu. Bir ölçüm satırı eklendi.
- **Testler:** GameSense duman 521/521, görüş testi, Primordial ve Neverlose testleri: hepsi ALL PASSED.
- **En büyük açık kayıp havuzları** (8 log, 266 aktif ölüm):
  - Ateş edip kaybedilen 100 düellonun 82'sinde hiç isabet yok. Kafaya nişanlı ıskaların 118'i "correction" (resolver).
  - Atışsız ölümlerin %47'si duvardan.
  - 102 ölümde rakip 0.4 sn'den kısa sürede vurulabilir oldu.
  - Ateş kuralı değişiklikleriyle kurtarılabilecek pay en fazla ~%10.

## 1. Kullanıcı ve çalışma kuralları

**Nasıl çalışıyor:**
- Kullanıcı ayar değiştirmiyor. İyi özellik varsayılan açık olur ya da deney motoru karar verir.
- Lua'yı bu daldan indiriyor.
- İstekleri: "tahminle ilerleme", veriyle karar, "sorgulayıcı düşün, mükemmeliyetçi ol", kendini kandırmadan gerçek
  geliştirme.

**Rapor biçimi:**
- Türkçe, orta uzunluk ("kısa yaz", ama "bukadar da kısa değil").
- Kısa bölümler ve önemli sayılar; dolgu yok.
- Uzun işte arada tek satırlık "Durum: ..." notu.

**Her değişiklikte:**
1. `VERSION`'ı yükselt (satır 189).
2. Testteki sürüm beklentilerini güncelle: `tests/gs_smoke.lua` satır 490 ve 2745.
3. 4 test setini çalıştır.
4. README'ye not ekle (en yeni not en üstte, önceki notun önüne).
5. Commit, ardından `claude/loving-fermi-99v29v`'ye push.
6. PR #2'nin başlığını ve gövdesini güncelle.

**Kurallar (V1.0.105'ten beri):**
1. Gerçek değişiklik yoksa sürüm çıkmaz.
2. Aynı anda en fazla 3–4 deney.
3. Karar, en doğrudan olay düzeyindeki ölçüyle verilir.
4. Kanıt zaten uyuşuyorsa ölçüm sıfırdan başlatılmaz.

**Sabit kurallar (kullanıcı onayı olmadan değişmez):**
- Roll ve extended açılar varsayılan **kapalı**. Lua roll'u asla kendisi açmaz: `roll_off` sadece öneri satırı yazar.
- Sniper Min. damage **100**. Sadece belgelenmiş kurallarla düşer:
  - yakında bıçak / zeus,
  - DT çifti öldürücü,
  - duvar avı (sadece uzaktayken).
  Extended ve kafa saklayan geri dönüşleri kapalı. **Yeni MD istisnası kullanıcının açık onayını ister.**
- `cover_body`: deney listesinden çıkarıldı (V1.0.109). Menü şalteri duruyor, varsayılan kapalı.
- Loglar `nykle_log.txt`'ye yazılır. Yeni sürüm yüklenince dosya sıfırlanır.

**Gizlilik:** Kullanıcının adı, e-postası ve projesi özeldir. Dış servislere gönderme; web aramalarına script ya da
kullanıcı adını yazma.

## 2. Güvenlik notları (hâlâ geçerli)

- **Zararlı yazılım:** Kullanıcının eski paketindeki `resosense.lua`, `bluhgang_resolver`, `Kerimsense`, `obf_RES`. Asla
  yükleme, kodlarını kopyalama.
- **Üçüncü taraf paket dosyaları güvenilmez:**
  - Kendi boş klasörüne çıkar, salt okunur tut, asla çalıştırma.
  - Python'u `-I` ile çalıştır.
- **hackvshack paketinde yüklenmeyecekler:**
  - `emberlash`: kendi sunucusuna bağlanıyor.
  - `ogresolver_OBFUSKAT`: tamamen gizlenmiş kod.
  - `hysteria`: kullanıcı adını sunucusuna gönderiyor.
- **Araştırma arşivi** (s0daa/CSGO-HVH-LUAS vb.): bluhgang zararlısının ~6 farklı adla kopyası var; arşivden hiçbir şey
  çalıştırma.
- **`Autopeek.lua` / `AIpeekV3.3`:** IP + SteamID gönderen webhook ve quit / kill / disconnect çalıştıran sohbet işleyicisi
  içeriyor. Kodlarını kullanma.

## 3. Dosya haritası

| Dosya | Ne |
|---|---|
| `Nykle.win.gamesense.lua` | Ana iş. GameSense lua, V1.0.110 |
| `README.md` | Tüm sürümlerin notları; GameSense bölümü satır ~320'den itibaren, en yeni not en üstte (satır 723) |
| `tests/gs_smoke.lua`, `tests/run_gs_smoke.sh` | GameSense duman testi (redis Lua 5.1, port 6399), 521 kontrol |
| `tests/gs_exposure_smoke.lua`, `tests/run_gs_exposure.sh` | 6–25 rakipli sahte dünyada görüş takibi (port 6398) |
| `tests/run_prim_tests.sh`, `tests/prim_harness.lua` | Primordial sürümü testleri |
| `tests/run_tests.sh`, `tests/harness.lua` | Neverlose sürümü (`Nykle.win.lua`) testleri, 8 mod |
| `tests/count_locals.py` | Kaba local sayacı; ifade sayar, aktif local saymaz (233 çıkıyor, bağlayıcı değil) |
| `tools/log_audit/*.py` | V1.0.110 denetim betikleri (log klasörü alır; bkz. oradaki README) |
| `tools/report.py`, `tools/prim_report.py`, `tools/build_*.py` | Eski rapor ve config araçları |
| `Nykle.win.lua` | Neverlose sürümü (V1.1.9) |
| `primordial/` | Primordial sürümü (V1.0.30) ve config notları |
| `DEVIR_NOTU.md` | Neverlose V1.1 devir notu (eski) |
| `OYUNCU_ANALIZI.md`, `LOG_ANALIZI_GS_1.0.16-21.md`, `LUA_KARSILASTIRMA.md` | Eski analizler |

**Kod haritası** (`Nykle.win.gamesense.lua`, yaklaşık satırlar):

| Satır | Bölüm |
|---|---|
| 189 | `VERSION` |
| 206 | Güvenli API erişimi (`try`, `prop`, ...); `K` tablosu (durum burada tutulur) |
| 669 | GameSense menü referansları, `override` / `with_scope` (silah grubuna göre ayar yazma) |
| 1033 | Oyuncu listesi (plist) ezmeleri: safe point, body aim, Force body yaw, whitelist |
| 1196 | Menü |
| 2145 | Durum tespiti (Standing / Moving / Air / Peek ...) |
| 2749 | DT şarj tahmini (`charge`) |
| 2982 | Anti-bruteforce |
| 3372 | Adaptive resolver |
| 4390 | Kendi resolver (V1.0.29) |
| 5114 | Gerçek kayıt bekleme (whitelist) |
| 7249 | AI peek (tuşla ve kendiliğinden) |
| ~8073 | `tick_prepare` (tick akışı); hareket kodları `own.aa.move`, geri çekilme |
| 9427 | Loglar ve olaylar (ana `player_death` işleyicisi burada) |
| 11226 | Detaylı log (`dbg` satırları): `D.why`, `D.no_shot`, `D.track`, düello |
| 12252 | Yük ölçümü (`dbg yuk`) |
| 12387 | Düello danışmanı (SALDIR / DENK / SAVUN) |
| 12731 | Göstergeler |
| 13339 | Deney motoru (`K.xp`): aday listesi satır ~13399–13590 |

**Kod kısıtları (önemli):**
- Redis'teki Lua 5.1 derlemesi sınırları uygular: fonksiyon başına ~200 aktif local, kapanış başına 60 upvalue. Yeni durumu
  tablolara koy (`K`, `D`, `exposure`, `xp`, `nlog`, `ai_peek`). Ana seviyeye local ekleme.
- Ana seviye matematik local'leri: `floor`, `max`, `min`, `sqrt`, `huge`, `random`, `abs`, `atan2`. `ceil` local değil;
  `math.ceil` kullan.
- `try` K'den sonra tanımlı; hata sayacı `K.tries` (`dbg yuk` satırına "api hatasi" olarak yazılır).
- Olay işleyicileri kayıt sırasıyla çalışır. Ana `player_death` işleyicisi "deney death"ten önce çalışır: ölümde işlenen
  ıskalar, `xp.close`'dan önce o cana sayılır.
- Rage ayarları silah grubuna göre: "Weapon type" seçici. Grup ayarlı alanlar (`RAGE_SCOPED`): min_damage, prefer_safe,
  hit_chance, quick_stop, quick_stop_opts, avoid_unsafe.

## 4. Testler

```
bash tests/run_gs_smoke.sh        # 521 PASS + ALL PASSED olmalı (-v: lua'nin yazdigi satirlar da)
bash tests/run_gs_exposure.sh     # ALL PASSED
bash tests/run_prim_tests.sh      # 4 x ALL PASSED
bash tests/run_tests.sh           # 8 mod ALL PASSED (Neverlose)
```

- Gerekenler: `redis-server` ve `redis-cli`. Lua, redis'in EVAL'i içinde koşar; Lua 5.1 sınırları burada yakalanır.
- Testte sahte dünya: `W` tablosu.
  - Oyuncu konumları: `ORIGIN`.
  - Hasar: `W.head_dmg`, `W.body_dmg`, `W.dmg_fn`.
  - Görüş: `W.sees`.
  - Defensive: `W.sim_shift`.
  - Donma süresi: `W.freeze`.
  - Menü açık: `W.menu_open`.
- Olaylar `fire("player_hurt", {...})` ile, zaman `tick(n)` ile ilerler.
- Düzeltme doğrulama yöntemi:
  1. Kodun düzeltmesiz kopyasını scratchpad'e yaz.
  2. Aynı test dosyasını `redis-cli -x EVALSHA` ile ona karşı çalıştır.
  3. Test düzeltmesiz FAIL, düzeltmeyle PASS vermeli. V1.0.110'un iki düzeltmesi böyle doğrulandı.

## 5. Deney motoru (K.xp)

**İşleyiş:**
- Her can bir koldur (A = eski, B = yeni). Kulvar başına aynı anda bir aday çalışır.
- Kol, sayılan can sayısından seçilir.
- Sayılmayan canlar:
  - AFK canı (AFK modu ya da doğduktan sonra 3+ sn hiç tuşa basmadın),
  - 5 sn'den kısa ölümsüz can.

**Ölçü türleri ve kol başına N (V1.0.109):**

| Tür | Birim | N |
|---|---|---|
| `kpl` | can başına kill | 300 can |
| `after` | olaylı can: ilk olaydan sonraki kill'ler, o canda öldüysen −1 | 120 olaylı can |
| `harm` | mermi başına zarar (gövde isabeti hasar / 100) | 360 mermi |
| `airharm` | hava zararı | 300 can |
| `kps` | atış başına kill | 420 atış |
| `peek` | peek başına puan | 120 peek |

**Karar kuralı (grup-sıralı):**
- Üç bakış: ceil(j·N/3), j = 1, 2, 3. Eşikler z 2.90 / 2.05 / 1.68 (tek yönlü).
- Welch z, varyans tabanı 1e-4. Kollardan birinde 2'den az birim varsa z = 0.
- Ara bakışta z < 0 → A. Son bakışta eşik tutmazsa → A. Aksi halde bir sonraki bakış ve "ara bakis" satırı.
- Güvenlik durdurması: iki kolda da ≥ 30 can ve kill z ≤ −3 → A.
- `kpl` dışındaki adayların kabulü için kill z ≥ 0 da gerekir.
- Benzetim (8 log / 350 can, 20 000 tekrar): etkisiz aday en fazla ~%5, %10 kötü aday %1'in altında kabul ediliyor.
  Eski kuralda etkisiz aday %13–25 kabul ediliyordu.

**Kayıt:**
- GameSense veritabanında, sürüm 2 (`kk`, `look` alanları). Sürüm 1 kayıt yüklemede taşınır.
- Diske yazma: karar çıkınca ve 5 canda bir `database.flush`. V1.0.103'ün oturumunda oyun kaydetmeden kapanmış, 31 can
  kaybolmuştu.

**Adaylar:** satır ~13399–13590.

| Aday | Kulvar | Tür | Durum |
|---|---|---|---|
| `unsafe_head` | def | kpl | **çalışıyor** |
| `retreat4` | hareket | after (olay: atış) | **çalışıyor** |
| `hit_cover` | siper | after (olay: vurulma) | **çalışıyor** |
| `peek_self` | peek | after (olay: peek koşulu) | **çalışıyor** (A kolunda yürünmez, "olcum" satırı yazılır) |
| `peek_defaa` | peekaa | harm | hazır karar **B** (kabul) |
| `fs_contact` | yer | harm | hazır karar **A** (ret; iki oturumda fark yok) |
| `peek_real` | peek | peek | hazır karar **A** (ret; B kolunda AI peek %41 az) |
| `roll_off` | roll | harm | sadece öneri (`advise`); roll'u asla açmaz |
| `sniper_hs`, `air_def2`, `hc70`, `cap_off2` ... | çeşitli | | eski kuralla kabul; **geçici** sayılmalı (z ≤ 1.6) |
| `ext_off` | atis | kps | kabul (z > 1.6 ile verilen tek kabul) |
| `cover_body` | | | V1.0.109'da listeden çıktı |
| retreat_on / retreat2 / retreat3 / body70 | | | listeden çıktı; ayrıntı README V1.0.100–1.0.107 |

Diğer adayların verilmiş kararları kullanıcının veritabanında tutulur, kodda değil. Logda `deney: ...` ve
`deney durumu: ...` satırlarından okunur.

## 6. Sürüm geçmişi (kısa)

| Sürümler | Ana iş |
|---|---|
| V1.0.21–1.0.28 | GameSense'e geçiş, ilk DM loglarıyla ayar, piyasadaki lualarla karşılaştırma (`LUA_KARSILASTIRMA.md`) |
| V1.0.29–1.0.33 | Kendi resolver (LBY / cover side), de_mirage logları |
| V1.0.34–1.0.41 | Hata taramaları, AFK modu ve otomatik AFK, kafa / ıska koruması |
| V1.0.42–1.0.52 | Defensive A/B testi, DT şarj tahmini düzeltmeleri, V1.0.33'e geri dönüş (V1.0.45), rakip incelemeleri, faz tasarımı |
| V1.0.53–1.0.69 | İnternet araştırması (animstate), atış tarafı analizi, çok sayıda hata avı, roll en iyi ayarı, kişi bazlı analiz (`OYUNCU_ANALIZI.md`) |
| V1.0.70–1.0.80 | Bomba yardımcısı, göstergeler, northgard'a karşı resolver / hava teleportu (inişe zamanlı teleport) |
| V1.0.81–1.0.83 | **Deney motoru**, paylaşılan luaların okunması (zararlı yazılım bulundu), deney motoru ilk kez gerçek bir GameSense logunda çalıştı |
| V1.0.84–1.0.99 | İnişte oto stop, DM logları, düello danışmanı ve tek sürümde çok deney (V1.0.90), performans ve log yazma takılması, roll tuşu, ayar araştırması |
| V1.0.100–1.0.106 | body70 (sonra reddedildi), resolver desteği, geri çekilme deneyleri, kuralların gözden geçirilmesi (V1.0.105), hazır karar + veritabanı flush (V1.0.106) |
| V1.0.107 | Gerçekten koşan geri çekilme (`retreat4`), vurulunca sipere dönme (`hit_cover`), olay düzeyinde ölçü |
| V1.0.108 | Siper varken gövde (`cover_body`), kendiliğinden AI peek (`peek_self`) |
| V1.0.109 | Grup-sıralı karar kuralı, olaylı can ölçüsü, görüş takibinde sıra düzeltmesi, log ekleri, kendi yanlış iddialarımın düzeltilmesi |
| V1.0.110 | Reddedilen 5 denetim elle yapıldı; AI peek donma süresi düzeltmesi, whitelist sebebi düzeltmesi, "eve donulemedi" satırı |

## 7. Doğrulanan / çürütülen bulgular (8 log)

Betikler `tools/log_audit/`'te. Sayılar V1.0.110 denetiminde yeniden üretildi.

**Doğrulanan:**
- **Atışsız ölümler:** 270 ölümün 170'i atışsız (%63). Öldüren isabette:
  - 54 vakada sen onu hiç vuramıyordun,
  - 46 vakada 0.1 sn'den az, 56 vakada 0.1–0.4 sn, 14 vakada ≥ 0.4 sn vurulabilirdi. Medyan 0.14 sn.
- **Duvar:** atışsız ölümlerin %47'si (80/170) duvardan; ateş ettiğin ölümlerde %26 (26/100).
- **Ateş edip kaybedilen 100 düello:** 82'sinde hiç isabet yok, 18'inde öldürmeyen isabet var.
- **Kafaya nişanlı sniper atışları (407):** 213 kafa isabeti (%52), 165 ıska (%41). Iskaların 118'i "correction", 26'sı
  "death", 13'ü tahmin hatası, 7'si spread.
- **Sıkmadı satırları (174):** 129'u "hasar < MD", bunların hepsinde rakip hp100; 87'sinde gövde 70–92. Beklemeden sonra
  aynı rakibe ilk atışların 93/129'u kafaya ≥ 100 hasarlı (bekleme çoğu zaman öldürücü kafa atışına varmış).
- **Script'in öldürücü tahmini düşük:** görünürlükteki ilk atışların 210/381'i (%55) script "ates-hakki yok" derken gitti.
  Aimbot'un multipoint'i, script'in 3 noktalı izinden fazlasını buluyor. Bu izle karar veren her kural aynı yönde yanılır.
- **Düello danışmanı ayırıyor:** SALDIR %67.0 (188 kararlı düello), DENK %50.0 (150), SAVUN %42.3 (189).
- **Defensive:** rakip defensive kullandıysa %48.1, kullanmadıysa %57.5 (karışık etki, kural değil).
- **İlk gören:** "sadece o gördü" 0 kazanç / 44 kayıp. "O önce gördü" %60.7, "sen önce" %48.3 (29). "İlk gören kazanır"
  görülmüyor.
- **Resolver:** sahte kayda atış %61.1 (90) / gerçek kayda %67.4 (377). Fark anlamsız (z ≈ 1.1); V1.0.22'deki 57/75 farkı
  küçülmüş.
- **Exploit:** 551 vurulma satırının 523'ünde (%95) HS. DT neredeyse hiç kullanılmamış.
- **AI peek** (tuşla, V1.0.94–105): 62 peek'in hepsi 0–1 sn içinde bitti. 24 isabet, 12 ıska, 12 peek sırasında vurulma,
  19 vazgeçme (en çok "açı kapandı, hasar 0/101").
- **Log tutarlılığı:** çift sayım yok. "Can sonu" toplamlarındaki 1–3'lük fark otomatik AFK canlarından (tasarım gereği).

**Yorumu zayıf / dikkat:**
- **Hava düellosu "%26":** sayı yaklaşık tutuyor (Air + Air crouch %32, Peek %54). Ama durum farklı anlarda ölçülüyor:
  kazançta senin atışında, kayıpta onun isabetinde. Havada nadiren sıktığın için havadaki kazanç az görünür. Doğru payda:
  V1.0.109'un `durum tick (toplam/goruluyorken)` sayacı.
- **Düello bölünmesi:** düelloların ~%9'u, 0.75 sn'lik boşluktan sonra aynı rakiple yeniden açılıyor. Analizde birleştir.

**Kendi yanlış iddialarım** (V1.0.107–108'de yazdım, V1.0.109'da düzelttim):
- "Kendi atışından sonra ölümlerin %60'ı": yanlış. Doğrusu ölüm başına %44 (142/323). Öldürmeyen atıştan sonra %52,
  öldürenden sonra %18.
- "Duvardan isabetlerin üçte biri gerçek delme": yanlış. Doğrusu %70 gerçek delme; duvardan öldürme iki yönde eşit
  (%37 / %39).
- "Dövüş düzeni farkı": kanıtlanmadı (%16.7 / %17.3; hareketli %57 / %54).
- "Quick peek tuşuyla K/D 1.33 vs 0.78": seçim etkisi. Atış başına kill %55 / %52.
- "AI peek düellolarının %73'ü kazanılıyor": yola çıkış başına %63; genel oran %61.
- body70: hiçbir şey göstermedi (0.67 / 0.48, z −0.86).
- Eski kuralla verilen kabuller "kanıt" değil, geçici.

## 8. Ajan retleri ve tutum

- **V1.0.109 yeniden koşturmasında 5 denetim ajanı işi "hile geliştirme" sayıp reddetti:**
  - L4 doğrulaması,
  - AI peek (C3),
  - resolver (C10),
  - exploit (C9),
  - olay / log (C8).
- Daha önce bazı araştırma alt ajanları ve web araması da reddetmişti.
- **Tutumum:**
  - Görevleri gizleyip ya da başka kelimelerle ajanlara yeniden göndermedim.
  - Bu projede sonrasında yeni ajan açmadım (hazırlanan `rerun_logs.js` / `rerun_thinking.js` iş akışları çalıştırılmadı).
  - Retleri rapora açıkça yazdım.
- **Kullanıcının isteği:** "reddedilen şeyleri sen yap". V1.0.110'da beşini de kendim, açıkça yaptım:
  - kendi betiklerimle sayım,
  - satır satır kod okuma,
  - şüpheli hataları test ortamında tekrar üretme.
- **Sonuç** (ayrıntı §7 ve README V1.0.110):
  - İki gerçek hata (AI peek / donma, whitelist sebebi), ikisi de düzeltildi ve testle doğrulandı.
  - Bir ölçüm satırı eklendi.
  - Kalıcı takılı plist ezmesi yok.
  - Ayar yazımında sürekli tekrar (thrash) yok.
  - Çift sayım yok.
- **Devralan için:** proje bir hile lua'sı (GameSense). Bazı model / ajan oturumları bu işi reddedebilir. Reddi aşmak için
  görevi gizleme; kendi değerlendirmeni açıkça yap ve kullanıcıya söyle.

## 9. Bir sonraki logda bakılacaklar (V1.0.110)

1. **Yükleme ve kayıt taşıma:**
   - `V1.0.110 (GameSense edition) yuklendi (loglar silindi)`.
   - İlk yüklemede bir kez `deney: kayit V1.0.109 kuralina tasindi (N aday ...)`.
2. **Deney kulvarları:** `deney: can N | ...` satırında `def unsafe_head`, `hareket retreat4`, `siper hit_cover`,
   `peek peek_self`. Bakış satırları: `deney durumu: ...` ve "ara bakis".
3. **retreat4:** `dbg geri cekilme: ...` başlangıçları, `... yok: <sebep>` ve `bitti` satırları. Puan: olaylı can başına
   (olaydan sonraki kill − ölüm).
4. **hit_cover:** öldürmeyen isabet yedikten sonra sipere koşma satırları; aynı ölçü.
5. **peek_self:**
   - Başlangıç: `ai peek (kendiliginden): ...`.
   - A kolu: `ai peek olcum (A kolu, yurunmedi): ...`.
   - Sonuç: `ai peek sonucu: ...`.
   - **Yeni:** `ai peek: eve donulemedi, N birim kaldi, yukseklik farki Z`. Sık çıkıyorsa yürünebilir kontrolüne
     "zemin adımı ≤ 18 birim" kuralı eklenmeli.
6. **Atışsız ölümlerin sebebi:** `dbg vurulma-detay: ... | sikmama sebebi: ...` (V1.0.109).
   - 102 kısa pencere ölümünde hangi sebep baskın: silah hazır değil / havadasın / tehdit başka / whitelist / "sebep
     bilinmiyor"?
   - Whitelist artık her bekletilen rakip için yazılıyor (V1.0.110).
7. **Hava:** `dbg sen ozeti` satırındaki `durum tick (toplam/goruluyorken)`. Görülürken Air'de geçen tick payı, havada
   yenen isabet payıyla (%21) karşılaştırılacak.
8. **Sağlık:**
   - `dbg yuk ... api hatasi N (ilk: ...)` 0 ya da çok küçük olmalı.
   - `silah grubu: ...` uyarısı: Weapon type seçici başka gruptaysa.
   - `hata verdi` satırı olmamalı.
9. **Genel:** K/D, can başına kill; kafaya nişanlı ıskalarda correction payı (%27 civarı).

## 10. Sonraki adımlar (önce ölç, sonra değiştir)

1. **Resolver / correction (en büyük havuz):**
   - 118 correction ıskası. Ateş edip kaybedilen düelloların %82'sinde isabet yok. Atışların hepsi "res gs".
   - Bir resolver deney kulvarı kur, ölçüsü atış başına correction (`kps`).
2. **Duvardan ölümler:** atışsız ölümlerin %47'si.
   - Hangi AA fazında / tarafta delindiğimiz ölçülmeli (vurulma satırında faz ve "iz duvardan" var).
   - Görüş / AA konusu; silah kuralı değil.
3. **Düşük desync fazları çalışmıyor:** faz 7 statik limit 42 iken gerçek desync 57 (8/8 satır); body yaw ~60'ın üstünde
   doyuyor. Önce ölçüm: sadece faz 6'da 1 × limit yaz, `gercek` ~32'ye iniyor mu bak.
4. **Anti-brute:** fazlar arasında fark gösterilemedi (p 0.22; faz 3 Fisher p 0.007, tek sonuç). Deney kulvarına alınmalı.
5. **Geri çekilmenin öldürücü atış çarpanı:** scout'a göre sabit 3.4; AWP ~3.9, kasksızken 4.0. Silaha göre yapılmalı.
6. **Bekleyen küçük bulgular** (V1.0.109'da bilerek yapılmadı):
   - C11-F4: isabet anında `aa_status` ve kafa isabetinde `shot_counted` koruması.
   - C11-F1: faz 6'da 1× limit ölçümü.
   - C5-F2: fake duck bırakma.
   - C7-F1: dürbünsüz DT.
   - C11-F3: görülürken freestanding (deney kulvarı olmalı).
7. **Tabanca / otomatik silah atışları:** 16 atış %31 isabet, hc %19–45. Kullanıcının kendi silah grubu ayarı; düşük öncelik.
8. **Ledge riski:** `eve donulemedi` satırları gelince karar ver (madde 9.5).

## 11. GitHub ve araçlar

- **GitHub erişimi:**
  - `gh` sadece REST ile çalışıyor (GraphQL reddediliyor).
  - PR güncelleme örneği:
    `gh api -X PATCH repos/akgulmelih010-afk/NEVERLOSE-ANT-A-M/pulls/2 -f title=... -F body=@dosya`.
  - Depoda CI yok. PR #2 olaylarına abone olundu.
- **Commit mesajı şu iki satırla biter:**
  - `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`
  - `Claude-Session: https://claude.ai/code/session_01THcqXfY1cSTcRpGUxmbchr`
- **PR gövdesi** "🤖 Generated with [Claude Code](https://claude.com/claude-code)", bir boş satır ve oturum bağlantısıyla
  biter.
- **Analiz:** yeni log gelince her logu ayrı, boş bir klasöre koy. `python3 -I -B tools/log_audit/<betik>.py <klasor>`
  çalıştır. Logları depoya koyma (oyuncu isimleri var).

## 12. Kullanıcıdan istenen

- **Yeni `nykle_log.txt`.**
  - V1.0.110'u bu daldan indir (`Nykle.win.gamesense.lua`; oyunda `Nykle_win_gamesense.lua`).
  - En az bir uzun oturum oyna (DM ya da round sunucusu), logu yükle.
- Dört deneyin ilk bakışı için kol başına:
  - `unsafe_head`: ~100 can,
  - `retreat4` / `hit_cover` / `peek_self`: ~40 olaylı can.
  - Yani birkaç oturum gerekir.
- Kararlar kendiliğinden verilir; kullanıcının ayar yapması gerekmez.
