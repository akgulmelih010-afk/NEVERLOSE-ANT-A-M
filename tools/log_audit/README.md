# Log denetim betikleri (V1.0.110)

`nykle_log.txt` dosyalarından sayım yapan küçük betikler. Hepsi bir klasör alır: o klasördeki `*.txt` logları okunur.
Loglar oyun içi isim içerir. Depoya koyma; her logu ayrı, boş bir klasöre çıkar.

    python3 -I -B tools/log_audit/l4_duels.py <log_klasoru>

| Betik | Ne sayar |
|---|---|
| `l4_duels.py` | Düellolar: atışsız ölümler, öldüren isabette vurulabilirlik süresi, duvar, durum (Peek / Air), kayıplarda atış / isabet, danışman kelimesi, defensive, ilk gören |
| `l4_no_fire.py` | `dbg sikmadi` satırları: "hasar < MD" vakaları, gövde hasarı dağılımı, aynı rakibe sonraki atış |
| `l4_first_shot_rights.py` | `dbg atis-detay`: ilk atışlarda "ates-hakki yok" oranı (script'in öldürücü tahmini aimbot'tan düşük mü) |
| `c3_ai_peek.py` | AI peek: başlangıç → bitiş süresi, sonuç, vazgeçme sebepleri |
| `c8_totals.py` | Log başına toplamlar: can sonu / kill-detay / düello; ölümler; düello bölünmesi ("ayrildi"dan sonra 1 sn içinde yeniden açılan) |
| `c9_exploit.py` | Detay satırlarındaki exploit (DT % / HS / FD) ve son atıştan geçen süre |
| `c10_resolver.py` | Atış isabeti: SP / BA durumu, sahte kayıt, "bekleme yok" sebebi; gerçek kayıt bekleme satırları |

Sonuçların V1.0.110 hali: `DEVIR_RAPORU_GAMESENSE.md` → "Doğrulanan / çürütülen bulgular".
