# THE SALVAGE
## Final Development Bible — v1.0
**Tanggal baseline:** 3 Desember 2026 | **Platform:** Roblox | **Status:** baseline desain terkonsolidasi, siap prototype; bukan game yang telah dibangun atau balancing teruji.

**Game Director / Owner:** pengguna. **Design Architect & Auditor:** ChatGPT. **Lead Programmer / Technical Executor:** Claude Code. Blender adalah alat produksi aset; Roblox Studio adalah engine dan editor. Codex opsional sebagai auditor independen, bukan prasyarat.

> Dokumen ini menggantikan seluruh rancangan sebelumnya apabila bertentangan. Bagian LOCKED tidak boleh diubah tanpa persetujuan Owner. Angka [BASELINE] adalah default implementasi pertama yang dapat dikalibrasi berdasarkan pengujian; aturan [DERIVED] adalah keputusan pelengkap yang ditetapkan oleh Design Architect agar spesifikasi dapat dieksekusi. Perubahan dicatat di CHANGELOG/DECISIONS, bukan diam-diam. Fitur [DEFERRED] tidak menjadi scope rilis.

## 1. Kontrak desain (LOCKED)

- Judul kerja: **The Salvage**; genre underwater exploration / treasure hunting / crafting RNG RPG; PvE multiplayer, tanpa PvP. RNG tertanam dalam aktivitas, bukan tombol roll.
- Maksimum **10 pemain per server**, **R6 ONLY**, bentuk tubuh blocky standar, tanpa perubahan ukuran tubuh; semua NPC humanoid, animasi karakter, outfit dan attachment disesuaikan R6. Jangan mengubah menjadi R15. Predator nonhumanoid memakai rig khusus, bukan R6.
- Satu pulau utama dan tiga zona laut pada rilis; Zona 1 dan 2 merupakan area farming material dengan mob reguler, **tanpa boss/mini-boss**. Zona 3 berisi material, predator dan satu boss, Dreadjaw. Respawn **30 menit setelah dikalahkan** per server.
- Metal detector klasik: batang panjang dan coil bulat; sinyal audio + visual. Shovel berbentuk sekop; penggalian bertahap mengurangi HP sedimen, benda terlihat makin terbuka, dapat ditinggalkan sebelum selesai, kemudian berpindah lokasi acak jika terbengkalai.
- Hidden Hybrid Loot: node bersama server, identitas/visual penggalian privat bagi pemilik sementara. Player lain melihat animasi, bukan identitas loot. Tidak boleh ada duplikasi hasil.
- Forging reguler memakai kombinasi material galian dan mob. Jumlah material menentukan peluang **Low/Medium/High Class**, jenis dan kuantitas material menentukan grade **D/C/B/A/S**, bukan RNG grade. Tipe senjata reguler masuk akal untuk bawah laut.
- Tepat tiga Mythical pada rilis: **Dreadpiercer** (blueprint + resep tetap), **Neptune Fang** (quest, hadiah langsung, tanpa blueprint), **Tidebreaker** (jalur ekonomi). Ketiganya memiliki class Mythical dan grade/statistik tetap, bukan varian D–S. Role saling melengkapi; tidak ada senjata terbaik dalam semua situasi.
- Satu mata uang gameplay: Credits (CR). Tidak ada paid luck/damage, Robux untuk CR, paid roll, PvP, rebirth, pets, auto-farming, atau trading pada rilis. Kosmetik langsung adalah rencana monetisasi; penjualan nyata tidak boleh diaktifkan sebelum Owner menyetujui.
- Prioritas: movement dan digging yang menyenangkan → vertical slice → ekspansi zona. Jangan menukar identitas game demi kemudahan implementasi. Inspirasi The Forge/Storage Hunters hanya pada prinsip desain, tidak menyalin aset, kode, map, atau identitas.

## 2. Core loop dan pengalaman pemain

Main Island → persiapkan equipment → menyelam → mendeteksi sinyal → gali → lawan mob bila perlu → simpan, jual atau forge material → upgrade → zona lebih dalam → boss/quest/koleksi. Pemain dapat berhenti menggali kapan saja. Tidak ada level yang mengunci zona: akses ditentukan diving set. Tidak ada daily streak wajib.

Target progres kumulatif [BASELINE, bukan batas waktu]: senjata pertama ≤15 menit; perlengkapan siap Zona 2 sekitar 3–5 jam; siap Zona 3 sekitar 10–16 jam; kemenangan boss pertama 12–20 jam; Mythical pertama 16–30 jam; trio 35–55 jam. Akses minimal dapat lebih cepat dari kesiapan penuh karena diving set saja yang mengunci zona; jangan menambahkan timegate untuk memaksakan target. Ukur P10/P50/P90 saat playtest, termasuk jalur pemain berpengalaman dan pemain kasual.

### Tutorial (target ~5 menit)

Captain Morgan mengarahkan spawn → dapat detector, shovel, Diving Set I dan 250 CR → gali deposit tutorial → jual collectible tutorial → lawan satu urchin dengan knife pinjaman → forge senjata pertama dengan material terjamin dan fee dibebaskan sekali → free exploration. Tutorial dapat dilanjutkan setelah reconnect; grant satu kali, tidak dapat diulang untuk farming. Knife pinjaman tidak dapat dijual dan dicabut setelah reward senjata pertama. Deposit tutorial instanced/privat agar tidak direbut; bukan sumber blueprint/pity.

## 3. Dunia, zona, NPC

Map terhubung tanpa loading portal antar zona; kedalaman merupakan skala fiktif game, bukan petunjuk menyelam nyata. Jalur masuk jelas; server menolak akses yang tidak memenuhi diving set dengan peringatan dan mengarahkan kembali ke batas aman. Main Island dan Diving Stations aman dari mob; menyerang dari safe zone tidak boleh menghasilkan keuntungan combat. Jumlah lokasi, jarak, ukuran map ditentukan melalui blockout sebelum aset final.

| Zona | Depth label | Akses | Karakter | Sedimen | Boss |
|---|---|---|---|---|---|
| Main Island | Surface | Semua | Hub tropis, aman | — | — |
| 1 Sunlight Coast | 0–15 m | Set I | pasir terang, ancaman ringan | Soft/Dense | Tidak ada |
| 2 Coral Garden | 15–40 m | Set II | reef, gua, predator teritorial | Dense/Compact/Gravel | Tidak ada |
| 3 Shipwreck Graveyard | 40–100 m | Set III | bangkai kapal, visibilitas rendah, artefak | Gravel/Hardened/Ancient | Dreadjaw |

NPC: Captain Morgan (tutorial, Legacy of Neptune), Bram (blacksmith), Marina (equipment), Finn (salvage merchant), Professor Reed (museum/appraisal), Silas (Tidebreaker). Quest Board untuk side quests; storage personal; tempat respawn dan refill. Nama NPC adalah baseline; semua dialog original. Appraiser mengidentifikasi koleksi, museum menyimpan index dan donation unik; penemuan dicatat saat reward diterima. Satu donation per collectible ID per akun; item yang disumbangkan dikonsumsi. Hadiah museum milestone [DERIVED] 500/2.000/5.000/10.000 CR untuk 10/20/30/40 jenis unik, dibayar sekali. Bonus bukan sumber farming utama.

Environmental events (Clear Waters normal, Strong Current, Bioluminescence, After the Storm) [DEFERRED] sampai vertical slice stabil, tidak diperlukan untuk rilis awal. Zona 4 Giant Squid dan Zona 5 Megalodon adalah ekspansi saja.

## 4. Movement, diving, survival

Third-person swim dengan gerakan bebas 3D, naik/turun, kamera stabil dan tidak menembus geometri. R6 tanpa siku/lutut terpisah: animasi stylized, jangan mengandalkan R15 joints. Peralihan darat/air harus bersih. Input PC: WASD, Space naik, Ctrl turun, M1 action, Q ability, Shift dodge, E interact, 1–5 hotbar, B inventory. Mobile: joystick + naik/turun, action hold, ability, dodge, interact dan hotbar; controller mapping setelah core PC/mobile stabil. Tahan action untuk ayunan berturut-turut, bukan auto-dig tanpa input. Input aksesibel untuk pemain tanpa suara.

| Set | HP | Oksigen (s) | Damage reduction | Swim speed | Harga | Akses |
|---|---:|---:|---:|---:|---:|---|
| I | 100 | 180 | 0% | 1.0× | Gratis | 1 |
| II | 175 | 360 | 15% | 1.15× | 6.000 CR | 1–2 |
| III | 300 | 600 | 30% | 1.30× | 30.000 CR | 1–3 |

[DERIVED] Base swim 16 studs/s; land walk 16 studs/s; dodge 10 studs dalam 0,30 s, cooldown 3 s, i-frame 0,20 s, tidak bisa melewati collision/zone gate. Angka movement wajib diuji terutama mobile. Oksigen berkurang 1 unit/s saat underwater, tidak dipengaruhi serangan. Refill oksigen dan HP di station aman setelah 3 s tanpa combat; tidak boleh menghindari serangan boss dengan bolak-balik station. Pada O2=0 atau HP=0, death/respawn ke station terakhir yang valid atau Main Island. Equip set hanya di safe station/hub. Death penalty 5% currency yang benar-benar diperoleh sejak ekspedisi terakhir (currency reward di luar hub), floor ke integer, maksimal 500 CR dan saldo saat ini. Penjualan di hub tidak dihitung; counter reset saat death atau kembali ke hub; tidak ada item loss. Tidak ada hunger, thirst, decompression, ammo purchase, equipment durability, atau hardcore penalty.

## 5. Metal detector

Detector tidak meningkatkan luck global atau mengubah loot yang telah ditentukan saat spawn. Jangkauan dan penetration membuka deposit tersembunyi yang lebih dalam. Sensitivity/response mengubah kualitas feedback, bukan probabilitas item. Audio beep mendekat semakin cepat; indikator visual paralel. Tone hint rendah/sedang/tinggi/unstable tidak menjamin rarity; mysterious hanya hint ketidakpastian, bukan penanda blueprint. Jangan mengirim posisi loot lengkap ke client.

| Detector | Range studs | Penetration | Harga CR |
|---|---:|---:|---:|
| Starter | 8 | 1 | 0 |
| Coastal | 12 | 1 | 750 |
| Explorer | 16 | 2 | 2.500 |
| Reef Hunter | 20 | 2 | 7.500 |
| Deep Signal | 26 | 3 | 20.000 |
| Abyss Scanner | 32 | 3 | 50.000 |

[DERIVED] Query signal server maksimum 5 Hz/player; intensitas 0–1 berdasarkan jarak terhadap node valid terdekat, ketelitian UI meningkat sesuai tier. At 3 studs atau kurang, tampilkan marker lokal perkiraan titik, token valid singkat, player harus menukar ke shovel. Server menyimpan target grant 15 s, validasi ulang jika berpindah jauh/zone; max dig distance 5 studs dari node, LOS/solid obstruction check. Tidak menampilkan daftar node, item ID, atau peluang individual ke client. Penetration deposit: Soft/Dense=1, Compact/Gravel=2, Hardened/Ancient=3; distribusi sedimen awal Z1 70/30; Z2 35/50/15; Z3 35/50/15 (urut sesuai tabel zona). Detector starter masih dapat mengakses deposit tier 1 di Z2; tier 2 dapat menggali Gravel Z3 sehingga akses tidak hardlock di luar diving set.

## 6. Shovel, progressive digging, hidden loot

| Shovel | Power/hit | Interval s | Harga CR |
|---|---:|---:|---:|
| Basic | 20 | 1.00 | 0 |
| Reinforced | 30 | 0.95 | 500 |
| Steel | 50 | 0.90 | 1.750 |
| Alloy | 75 | 0.85 | 5.500 |
| Titanium | 110 | 0.80 | 15.000 |
| Deep Excavator | 160 | 0.75 | 40.000 |

| Sedimen | HP |
|---|---:|
| Soft Sand | 60–100 |
| Dense Sand | 120–200 |
| Compact Sediment | 250–400 |
| Gravel Sediment | 450–650 |
| Hardened Sediment | 700–1.000 |
| Ancient Sediment | 1.200–1.600 |

Target mayoritas 3–12 s dengan alat sesuai. Durasi ~ceil(HP/power)×interval; tanpa critical digging saat rilis. HP sedimen tidak menjamin rarity; rarity dan identitas loot dipilih server saat spawn.

### State machine wajib

HIDDEN → CLAIMED (first valid shovel hit, bukan sekadar detector) → DIGGING → COMPLETE/RESERVED → CLAIMED_REWARD → RESPAWN; atau CLAIMED → ABANDONED → HIDDEN/RECLAIMED atau DESPAWN → RESPAWN. Gunakan NodeID unik, revision dan timestamps monotonic server; satu authoritative owner per node dan maksimal satu active claim per player. Node tersimpan di server, jangan meletakkan reward asli/metadata tersembunyi di replicated Workspace. Client membuat render lokal pada 25/50/75/100% (visual naik/terbuka, tidak menggeser fisika server); pemain lain melihat animasi saja. Isi penuh hanya diberikan setelah final hit valid; node lama tidak bisa memberi reward dua kali.

- Saat berhenti, progres tidak hilang. Setelah 30 s tanpa hit valid, kepemilikan sementara berakhir; player lain bisa mendeteksi dan melanjutkan. Setelah 60 s tanpa hit valid, node despawn dan respawn di titik acak berbeda dalam zona sama. Disconnect/death melepas klaim tetapi timer yang sama tetap berlaku; tidak memberi reward parsial.
- Inventory penuh pada final hit: [DERIVED] pindahkan reward sekali ke pending pickup personal yang persisten (maks satu batch per player, termasuk bonus blueprint), reserve node selesai dan sembunyikan dari player lain; blok final hit berikutnya hingga pending diambil; jangan hapus item ketika reconnect. Player dapat claim saat ada slot atau di hub; node boleh respawn setelah transaksi pending berhasil. Jika pending tidak dapat dibuat, tolak hit final sebelum menyelesaikan node. Blueprint/quest item punya ruang khusus.
- Semua action diverifikasi posisi, zone, alat, owner, cooldown, token, revision, alive dan inventory. Gunakan claim/complete atomic per node dalam server; tidak ada yielding di critical section.

| Zona | Node min/max | Delay replacement |
|---|---:|---:|
| 1 | 15/75 | 5–10 s |
| 2 | 12/65 | 10–15 s |
| 3 | 10/50 | 15–25 s |

[DERIVED] Target density min + round((max−min)×players_in_zone/10), hitung ulang tiap 30 s; kurangi node idle secara bertahap, jangan hapus node berprogres/pending. Spawn valid dari curated SpawnPoints/volume, raycast seabed, min separation 6 studs, bukan di safe station, boundary, arena boss aktif, atau ruang tertutup. Replacement beda titik dan tidak langsung di bawah player. Jumlah maksimum adalah data aktif, bukan jumlah model yang direplikasi.

## 7. Loot tables dan koleksi

[BASELINE] Pilih kategori 70% crafting material / 25% collectible / 5% cache. Pilih rarity berdasarkan zona:

| Rarity | Z1 | Z2 | Z3 |
|---|---:|---:|---:|
| Common | 55% | 45% | 35% |
| Uncommon | 30% | 32% | 33% |
| Rare | 13% | 17% | 22% |
| Epic | 2% | 5% | 8% |
| Legendary | 0% | 1% | 2% |

[DERIVED] Di dalam kategori+rarity, pilih uniform dari daftar yang ditetapkan. Bila pool kosong, renormalisasi bobot rarity yang memiliki pool (jangan reroll kategori). Deposit material memberi 1–4 unit dengan peluang per zona (urutan 1/2/3/4 unit): Z1 30/30/25/15% (mean 2,25), Z2 75/20/5/0% (mean 1,30), Z3 95/5/0/0% (mean 1,05). Jumlah lebih kecil pada zona dalam mengimbangi nilai jual dan kualitas material yang lebih tinggi. Cache memberi dua roll non-cache independen (material 70%, collectible 30%); satu cache count sebagai satu dig, tidak ada recursive cache. Tier loot tidak terkait langsung hardness; kualitas material tetap. Semua collectible nonlogam berada di peti/deposit mengandung logam.

### Material galian (15 jenis)

| ID/name | Z | Rarity | Quality | Sell/unit CR |
|---|---:|---|---:|---:|
| Scrap Iron | 1 | Common | 10 | 8 |
| Copper | 1 | Common | 15 | 15 |
| Tin | 1 | Uncommon | 18 | 20 |
| Bronze | 1 | Rare | 25 | 35 |
| Zinc | 1 | Epic | 28 | 45 |
| Steel | 2 | Common | 35 | 55 |
| Silver | 2 | Uncommon | 45 | 85 |
| Gold | 2 | Rare | 48 | 150 |
| Reinforced Steel | 2 | Epic | 52 | 100 |
| Coral Crystal | 2 | Legendary | 58 | 180 |
| Cobalt | 3 | Common | 65 | 220 |
| Titanium | 3 | Uncommon | 75 | 350 |
| Tungsten | 3 | Rare | 80 | 450 |
| Ancient Alloy | 3 | Epic | 90 | 750 |
| Abyssal Fragment | 3 | Legendary | 95 | 1.200 |

### Collectible catalog (40 item, baseline ID pool)

| Zona | Common | Uncommon | Rare | Epic | Legendary |
|---|---|---|---|---|---|
| 1 (13) | Rusted Coin; Bottle Cap; Lost Key; Metal Button | Copper Ring; Old Compass; Tin Toy; Brass Buckle | Silver Locket; Pocket Watch; Ship Token | Pearl Brooch; Coastal Relic | — |
| 2 (13) | Broken Sextant; Brass Plate; Sailor Badge | Silver Ring; Diving Medal; Coral Pendant; Sealed Fossil | Gold Coin; Captain's Compass; Ammonite Case | Jade Amulet; Ornate Chalice | Reef Crown |
| 3 (14) | Wreck Tag; Old Gauge; Anchor Fragment | Naval Medal; Bronze Idol; Sealed Logbook; Deep Pearl | Captain's Watch; Royal Seal; Fossil Tooth | Ancient Astrolabe; Sunken Scepter | Lost Dynasty Crown; Oceanic Relic |

Base price per collectible by zone/tier (C/U/R/E/L): Z1 20/40/80/160/— CR; Z2 50/100/220/450/900 CR; Z3 90/180/400/900/1.800 CR. Condition Damaged/Worn/Normal/Excellent/Pristine = multiplier .5/.8/1/1.5/2 with probabilities 15/25/40/15/5%; round down sell value. No condition for forge materials; no size modifier at launch. Condition and name chosen server-side. Collectible is unique item instance, museum completion by catalog ID.

### Dreadpiercer blueprint

Bonus personal **0,2% per completed normal Zone 3 excavation**, independent of category/rarity; all normal successful Zone 3 digs are eligible, including cache, not tutorial/quest-specific nodes, abandoned digs or duplicate completion. Pity guarantee on attempt 1.200 without previous blueprint. Counter persisted, increments once per completed eligible dig, blueprint ownership permanent once obtained (directly unlock recipe; item/card shown as record), no duplicate sale or farming after unlock. Count and blueprint must be part of reward transaction, including pending path. p(n)=1−.998^n for n<1200, else 1. Expected ~454,7 eligible digs with pity, ~9,1 h at 50/h; not a guaranteed time. Physical base loot remains shared and pre-rolled; only personal bonus uses completion-time RNG. Do not advertise rarity of blueprint from detector tone.

## 8. Mobs, combat, drop tables

Basic attack, dodge, reload as needed, targeted skill on Mythicals; no PvP/friendly fire. Server enforces cooldown, range, direction, LOS and authoritative hit, not client damage. Default crit chance 5%, crit damage ×1,5; crit chance cap 10%. Dodge/weapon swap may not bypass reload. Attack interval includes reload; cooldown starts on accepted attack. Equip swap 0,35 s [DERIVED]. Default melee aim cone ±45°, projectile server raycast/validated swept hit, no real-world ballistics simulation. Optional mobile lock-on nearest eligible hostile in range and LOS; cannot attack outside range.

| Mob | Z | HP | Hit DMG | Behavior | Guaranteed drop (1–2) |
|---|---:|---:|---:|---|---|
| Sea Urchin | 1 | 40 | 8 | stationary contact | Urchin Spine |
| Coastal Crab | 1 | 65 | 12 | defensive | Crab Shell |
| Jellyfish | 1 | 80 | 10 | passive roam | Jellyfish Tendril |
| Spiny Fish | 1 | 100 | 15 | territorial | Spiny Fish Fin |
| Lionfish | 2 | 180 | 22 | poison | Lionfish Spine |
| Moray Eel | 2 | 250 | 30 | ambush | Moray Fang |
| Barracuda | 2 | 300 | 25 | chase | Barracuda Scale |
| Octopus | 2 | 350 | 28 | slow | Octopus Tendril |
| Stonefish | 2 | 200 | 35 | camouflage | Venom Sac |
| Reef Shark | 3 | 500 | 40 | patrol | Shark Tooth |
| Hammerhead | 3 | 700 | 50 | chase | Hammerhead Fin |
| Giant Octopus | 3 | 850 | 45 | territorial | Giant Octopus Core |
| Giant Moray | 3 | 950 | 60 | ambush | Giant Moray Fang |
| Tiger Shark | 3 | 1.200 | 70 | aggressive | Shark Tooth |

[DERIVED] Base drop count 1/2 at 70/30%; secondary chance 50% one relevant material (Crab→Crab Claw; Lionfish→Venom Sac; Reef/Hammerhead/Tiger→Shark Skin; others same as primary). 15% rare bonus one unit primary; 2% special bonus one primary (distinct roll, no invented materials). Eligible personal loot: solo killer or >=10% max HP damage with recent active attack (within 15 s); no last-hit bonus. No reward for aggro-only. Mob cooldown: Z1 15–25s, Z2 25–40s, Z3 40–60s, caps 20/15/12 active. Scale to occupancy; initial cap min 4 per occupied zone. Use territorial leash and spawn-safe exclusion. AI states idle/patrol→warn→chase→attack telegraph→recover→return/reset; tune aggro 12/18/25 studs, leash 30/45/60, attack intervals ~2–3 s, warn/telegraph 0,5–1 s; max 2 simultaneous ordinary attackers per player Z1/2, 3 in Z3. No automatic aggression for urchin/jellyfish outside contact range. Poison 3 ticks over 3 s at 3 raw damage, slow −15% 2 s; no stacking repeated contact damage per frame. Creature damage reduced by diving set; values not real animal behavior claims.

### 17 forgeable monster materials

| Material | Z | Quality | Trait | Sell CR [DERIVED] |
|---|---:|---:|---|---:|
| Urchin Spine | 1 | 20 | Bleeding | 12 |
| Crab Shell | 1 | 25 | Stagger | 18 |
| Crab Claw | 1 | 28 | Impact/Stagger | 22 |
| Jellyfish Tendril | 1 | 30 | Slow | 25 |
| Spiny Fish Fin | 1 | 32 | Critical | 30 |
| Lionfish Spine | 2 | 45 | Poison | 55 |
| Venom Sac | 2 | 50 | Poison | 65 |
| Moray Fang | 2 | 55 | Critical | 85 |
| Barracuda Scale | 2 | 58 | Attack Speed | 100 |
| Octopus Tendril | 2 | 60 | Slow | 120 |
| Shark Skin | 3 | 65 | Stagger | 180 |
| Shark Tooth | 3 | 75 | Predator Damage | 240 |
| Hammerhead Fin | 3 | 78 | Attack Speed | 280 |
| Giant Moray Fang | 3 | 85 | Critical | 360 |
| Giant Octopus Core | 3 | 90 | Slow | 400 |
| Dreadjaw Fang | 3 | 95 | Predator Damage | 600 |
| Dreadjaw Core | 3 | 100 | Penetration | 1.200 |

Additional boss valuables (not part of 32 forgeable materials): Dreadjaw Skin 350 CR, Dreadjaw Fin 500 CR, Ancient Pearl 2.500 CR; storage/collection category boss valuables, no grade. Ancient Pearl is bonus collector item not part of 40 standard museum milestone pool. Core auto-locked until Dreadpiercer crafted, player may explicitly unlock with warning; core use in regular forging allowed only after explicit confirmation. Never force sacrifice of quest/blueprint items.

## 9. Forging system

Regular recipe: integer quantities, min 3/max 50 units, max 4 distinct IDs, at least ceil(total/2) excavation materials, at least one monster material. Locked, equipped, quest, collectible or nonforgeable item invalid. Server checks balance + exact ownership and recipe revision. Preview class chances, deterministic grade, traits and fee; output class and weapon type RNG server-side. No failed crafting; no second grade roll. Each of 3 weapons within rolled class is equiprobable. Interpolate low and high probabilities linearly between rows, medium=100−low−high; no rounding in sampling (UI may round). Max 50 guarantees High, not S.

| Material count | Low% | Med% | High% |
|---:|---:|---:|---:|
| 3 | 100 | 0 | 0 |
| 5 | 95 | 5 | 0 |
| 10 | 70 | 30 | 0 |
| 15 | 40 | 55 | 5 |
| 20 | 15 | 65 | 20 |
| 25 | 5 | 55 | 40 |
| 30 | 0 | 35 | 65 |
| 40 | 0 | 10 | 90 |
| 50 | 0 | 0 | 100 |

Q = sum(quantity_i × quality_i) / sum(quantity_i), compare exactly via integer numerator/denominator before rounding display. Grade D [0,20), C [20,40), B [40,60), A [60,80), S [80,100]. Multipliers D=1, C=1.15, B=1.35, A=1.65, S=2.00. Damage=base×grade only, no duplicate quality multiplier. Store decimal or fixed-point damage; display rounded consistently.

| Type | Class | Base hit | Interval s | Range studs [DERIVED] |
|---|---|---:|---:|---:|
| Diving Knife | Low | 18 | .45 | 4 |
| Hand Spear | Low | 27 | .70 | 6 |
| Three-Prong Spear | Low | 35 | .90 | 7 |
| Pole Spear | Medium | 42 | .90 | 9 |
| Hawaiian Sling | Medium | 60 | 1.30 | 18 |
| Compact Speargun | Medium | 65 | 1.40 | 24 |
| Long Speargun | High | 100 | 1.90 | 32 |
| Pneumatic Speargun | High | 80 | 1.50 | 30 |
| Heavy Harpoon | High | 135 | 2.50 | 36 |

Traits aggregate quantity of material IDs carrying same trait (Impact alias Stagger). Trait activates at >=20% of all units; select top 2 by composition share, ties stable alphabetical trait ID. Fixed effects at active threshold: Bleeding/Poison 8% of triggering hit damage spread over 3 s; same trait refresh not stack (apply max remaining vs new; no negative tick); Critical +5 percentage points; Attack Speed −8% interval; Predator Damage +12% versus predator-tagged mob; Penetration ignore up to 10 percentage points enemy defense (base defense Z1=0%, Z2=5%, Z3=10%, boss=0% initially so trait may be situational; test); Slow −15% move speed 2s with 5s per-target cooldown; Stagger 0.25s interrupt ordinary mob on 6s per-target cooldown. Boss immune to ordinary Slow/Stagger hard control; other effects capped by encounter budget; no permanent CC. Avoid trait stacking across multiple players on same target for slow/stagger. Forge fee: 3–5=50; 6–10=100; 11–20=250; 21–30=500; 31–40=1000; 41–50=1500 CR. Minigame melting/hammer/quench 15–25 s optional for slice; up to 15% fee reduction only, never grade or damage. Server validates timing/session; no free rerolls. Forged weapon stores item UUID, source recipe, grade/class/type, locked status, effective traits, paid fee and server calculated resale value. NPC resale floor(0.8×(material sell value + actual paid fee)); cannot use client prices. Crafting atomic consume+grant; no consumption if inventory cannot receive output (account freed slots first).

## 10. Mythical Trinity

All fixed class `Mythical`, grade internal `FIXED`, no D–S variant. Account-bound, one owned per ID, no resale/drop/trade, no trait modification or random stat reroll. Ability cooldown persists across swap/death within encounter to avoid reset abuse. Stats and acquisition are baseline; locked acquisition identities from section 1.

| Weapon | Hit | Interval | Base DPS | Range | Passive | Active [DERIVED] |
|---|---:|---:|---:|---:|---|---|---|
| Dreadpiercer | 260 | 2.6s | 100 | 48 | +25% boss damage | Piercing Shot: next attack ×1.6, CD 20s |
| Neptune Fang | 92 | .8s | 115 | 8 | every third hit cleaves up to 2 extra mobs at 50% hit | Tidal Thrust: ×1.2 hit, up to 3 targets, CD 16s |
| Tidebreaker | 80 | .85s | 94.1 | 30 | −25% ordinary mob speed 2s, target CD 5s | Repulsion Burst: hit ×1.0 up to 3, push 6 studs, CD 14s |

Active replaces a basic attack and respects weapon interval (no instant extra hit). Cleave cannot re-hit main target; third-hit counter resets on unequip or death, no proc on skill. Boss immune to ordinary displacement/slow/interrupt; Tidebreaker skill against boss instead gives normal hit (not additional damage) and short movement assist to player. No ability can freeze boss. All skills are fictional game mechanics. Dreadpiercer anti-boss ranged burst (base 125 DPS vs boss); Neptune sustained melee and mob clear; Tidebreaker safety/utility, lower raw DPS. Heavy Harpoon S base 108 DPS before traits, stays viable. Compare real encounter uptime, trait/skill DPS, range, risk, group value; if Tidebreaker underused, improve utility not universal DPS. Target mythical specialization, not rigid ratings or automatic superiority.

### Dreadpiercer (blueprint + forge)

Blueprint: section 7; persistent unlock; recipe exact, no substitutions, no class RNG, no minigame discount. Cost 25.000 CR. Copper 30, Reinforced Steel 25, Coral Crystal 15, Titanium 40, Shark Tooth 15, Dreadjaw Fang 8, Dreadjaw Core 3. Three eligible boss wins guarantee core and minimum 9 fang; blueprint and other farming may take longer. User's 2–3 wins target applies to boss ingredients, not total acquisition time. Exact recipe bypasses regular 50-unit cap.

### Neptune Fang (quest exclusive)

Legacy of Neptune, one-time account quest, reward directly without blueprint, forging, or purchase. [DERIVED] Sequential milestones: 1 talk to Captain Morgan after tutorial; 2 find five quest fragments at Z1 sites (guaranteed one per valid site, no repeat); 3 investigate three Z2 ruin markers; 4 submit 6 Lionfish Spine and 4 Moray Fang; 5 inspect the Z3 sunken kingdom markers (three sites); 6 two eligible Dreadjaw lifetime victories; 7 Neptune's Trial (activate three marked altars in Z3, defeat one designated ordinary mob at each and return to Captain). No extra boss or mini-boss; ordinary trial targets count as mobs only. Quest-specific nodes have no economy reward or blueprint eligibility. All required progress persisted and idempotent; boss wins retroactive, even before quest stage; reward once, pending delivery if necessary.

### Tidebreaker (economy exclusive)

Silas sells for **150.000 CR** (replaces old 250.000/1.000.000 placeholders), requires unlocked Z3 and 3 eligible lifetime Dreadjaw victories. No blueprint/crafting. Same eligible wins count for all Mythicals, no forced eight wins. Purchase atomic; only one ownership per account. Mythical spend uses earned CR only. Price may be calibrated after playtest but route remains.

## 11. World boss — The Dreadjaw

One giant scarred shark in Z3 arena. Initial spawn available on server start. 30 minute countdown starts on death, not encounter start; no forced despawn when unchallenged. Server-local boss instance, unique encounter GUID. Announce spawn, countdown and defeat (local server). Solo and coop, up to 10 players. Boss scaling baseline HP=30.000+20.000×(participants−1). At 1/2/5/10 players HP 30k/50k/110k/210k. Initial participants enroll within 10s telegraphed preparation in arena; lock scaling at start, no drop in HP when someone leaves. [DERIVED] Late arrivals may spectate and join next encounter, cannot contribute to locked fight or claim reward. Explicit participant status in HUD; prevent lure outside arena. If no active eligible participant for 60s reset HP/phase and reopen prep without reward. On death/return player can rejoin own active encounter if still enrolled; no new reward. Boss clock uses server time not client.

| Phase | HP | Behavior |
|---|---|---|
| Hunting | 100–70% | orbit, warned bite and charge |
| Frenzy | 70–30% | faster turns, tail swipe/charge sequence |
| Last Stand | 30–0% | faster attacks, clear recovery windows |

[DERIVED] Bite 70 raw, charge 95, tail 55; attack telegraph 0.8–1.2s; recovery 2–3s. No unavoidable repeated hits; use swept overlap validated server-side. Target fight ~4–8 min for appropriately equipped group/solo; HP/DPS/uptime model: at 105 DPS and 65% uptime solo ~7.3 min, ten ~5.1 min. At lower DPS it will take longer; test solo oxygen/survival and arena visibility. Provide a refill interaction during safe recovery windows only if playtest shows necessary; no invulnerability loop. Do not reduce fixed 30min respawn to fix pacing.

Reward per eligible player: 4.000 CR, 1 Core, 3–5 Fang (uniform), 2–4 Skin (uniform), 75% chance 1–2 Fin (uniform), 5% Ancient Pearl. Minimum total validated actual damage ≥25% / participant count of max boss HP; solo who kills qualifies; recent activity within 60s and at least 30s participation (waive if legitimate encounter shorter). No aggro-only rewards. [DERIVED anti-hop] all valuable boss rewards AND eligible lifetime win counter subject to shared persistent personal 30-min reward cooldown across servers, not just Core; can still assist but no valuable reward or quest credit during cooldown. Explain via UI before joining. A single encounter yields one reward max per player, transaction keyed by encounter GUID; session lock + persistent last reward timestamp. Server restarts do not reset personal cooldown; separate server timing still 30 min after each defeat. Boss victory credited atomically with reward, preserve pending delivery for full bags (dedicated reward mailbox; never drop core due to capacity). Do not use public test namespace for live data.

## 12. Economy, equipment, inventory

Integer Credits (CR). Start 250 CR (once). Sources: NPC sales, fixed quest/museum rewards, eligible boss. Sinks: gear, backpack, forging, Tidebreaker, cosmetics. No NPC buying crafting materials, no player trading at launch. Buy upgrade tiers directly if affordable (no forced previous tier purchase); owned equip selectable, no equipment resale. No sell of tutorial tools/quest/blueprint/mythical/equipped/locked items. `Sell All Junk` only designated low-value non-forge collectibles, preview before confirm; `Sell Selected` exact IDs/counts and server price; lock/unlock and favorite supported. Reject stale quotes and overflows. Favorite is display preference; lock is protection, auto-lock rare key items.

Target gross digging revenue per hour [BASELINE target, not validated]: Z1 75 digs×41=3.075; Z2 60×120=7.200; Z3 50×324=16.200. Monster hunting 70–90% of corresponding digging revenue, excluding boss. Net savings lower if reserving materials/crafting. Late optimized target ~25–40k CR/h only if effort and risk justify; not promise. Package estimates: Z2 Explorer 2500 + Steel Shovel 1750 + Set II 6000 = 10.250; Z3 Deep Signal 20k + Titanium Shovel 15k + Set III 30k = 65k. Price of previous equipment not refunded. Use these as full readiness budgets, not gate requirements. Timegate prohibited. Economy must simulate actual pool weights, quantity, cache, condition, NPC sales, quests, boss, crafting materials reserved; if measured gross deviates >20% from target, tune quantity/weights or documented prices first, then re-run. Analytic sanity check (not simulation or playtest): with current tier/price tables, cache and condition, expected gross per dig = 0.77 × E[quantity] × E[material price] + 0.28 × E[condition-adjusted collectible price]. At target dig rates: Z1 ~3.078 CR/h, Z2 ~7.133 CR/h, Z3 ~19.196 CR/h; all within ±20% of the earlier targets, with Z3 near upper bound. These omit search/AI interruptions, pending bag, retention and blueprint (not sellable). Before adjustment, equal mean yield 1.75 produced ~29.316 CR/h in Z3; quantity tiers were adjusted to avoid that projected overshoot. Recompute with measured rates; do not represent analytic estimates as observed outcomes. Boss reward and limited content create one-time or cooldown income distinct from repeatable rate.

[DERIVED] Side quest rewards initially: 3 daily optional contracts (dig 10, defeat 5 ordinary mobs, donate one new museum type or alternate gather goal), capped once per contract per UTC day; reward by highest unlocked zone 100/250/500 CR each; no streak, no paid reroll. Implement after vertical slice; do not make calendar dependency mandatory.

| Backpack | Slots | Cost |
|---|---:|---:|
| Starter | 20 | 0 |
| Explorer | 30 | 1.000 |
| Salvage | 45 | 4.000 |
| Expedition | 60 | 12.000 |
| Deep Sea | 80 | 35.000 |
| Master | 100 | 75.000 |

Material stack max 50 per slot; regular weapons and individual collectibles one slot each. Owned/equipped equipment, quest items and learned blueprint are separate from backpack. Protected mythicals may be stored in dedicated armory, cannot discard. Personal storage 100 slots free, [DEFERRED] additional expansion. Transfer within account atomic and server-validated. Boss rewards use durable reward mailbox (bounded by reward cooldown, merge compatible material stacks), no physical dropped reward that someone else can steal. Inventory UI shows locks, equipped, grade, source, price, quantity. No manual copy of items; item UUID unique per instance, stack key canonical ID and lock state.

## 13. Social, UI, accessibility, monetization

Party optional max 4, boss can include all 10. Shared public world, personal loot claim, no trading/guild/PvP. Leaderboards: total valid digs, lifetime earned CR (not spent Robux), ordinary mob kills credited, eligible boss wins, museum unique completion, successful high-grade crafting. Store ranked data only after core persistence works. No repeated tutorial rewards, no ranking by premium spending. Private servers share balance and account rules.

HUD: health, O2, credits, bag capacity, zone/depth, contextual detector bar, hotbar 1–5; boss UI only when relevant. Menus: Inventory, Forge, Collection/Weapons, Quests, Map, Shop, Settings. Forge preview full class probabilities, exact grade, fee, active traits; no misleading rarity colors or paid reroll. Use touch safe areas, large readable text, scalable layout, device-specific input hints, color + shape/label rather than color alone; audio volume controls, reduced motion/flash, no strobing. No popup spam. Tone and sound are clues, not exclusive access to gameplay.

Art: stylized low-poly, warm coastal hub, bright Z1, turquoise coral Z2, dark navy Z3 with navigable landmarks. R6 classic shapes, clean silhouettes, avoid neon everywhere. Monetization later: direct optional suit/detector/shovel/weapon skins, emotes, swim animations; baseline example 79–149 Robux single skin, supporter 299, bundle 399, not active prices. No effect on hitbox, move speed, loot, O2, damage, visibility advantage or CR. No actual product setup, publishing, paid action or public release until explicit owner authorization. Verify Roblox policy when implementing public content.

## 14. Technical architecture — source of truth

Luau `--!strict` where practical, small testable modules; server-authoritative state; dependency inversion for fake clock/RNG/storage adapters in tests. Local Git repo canonical scripts/config, Roblox Studio scene canonical for non-synced terrain/models; decide one sync owner per path (Rojo or native script sync, do not run two writers). Studio MCP assists scene/test operations when available. Blender `.blend` source plus export artifacts, manifest and import notes. No external packages without documenting license, version and reason. Roblox services/API details must be confirmed from current official docs. Never put private loot tables/secrets in client-accessible storage.

Suggested repository (adapt paths only with explanation):

```text
TheSalvage/
  CLAUDE.md
  docs/{THE_SALVAGE_FINAL_BIBLE.md,DECISIONS.md,CHANGELOG.md,SETUP.md,TEST_REPORT.md}
  default.project.json (if Rojo chosen)
  src/shared/{Types,PublicConfig,NetContract,Util}/
  src/server/{Bootstrap,Config,Services,Domain,Adapters}/
  src/client/{Bootstrap,Controllers,UI,VFX}/
  assets/{blend,exports,manifest}/
  places/{prototype.rbxlx or documented local scene snapshot}/
  tests/{unit,integration,simulation}/
  tools/
```

Server-only config data: Zones, Sediment, Detector, Shovel, DiveSets, Items, LootPools, MobStats, MobDrops, WeaponStats, ForgeRules, Traits, Mythicals, Boss, Quest, Economy, Limits. Use stable IDs (`scrap_iron`, `dreadpiercer`) independent of display names; version schema and balance data. Public config is sanitized stats necessary for UI only. All RNG on server (inject seeded RNG in tests, not predictable production per-client seed); no hardcoded duplicate stats in UI. Config validation: all IDs exist, weights sum or normalized, prices integer, thresholds continuous, recipe valid, loot pools populated, no duplicate IDs, no R15, max players setting 10.

| Service | Responsibility |
|---|---|
| PlayerDataService | load/save, session lock, migrations, profile readiness |
| InventoryService | stack/UUID, protected items, transactions, pending/mailbox |
| EquipmentService | owned gear, purchase/equip, R6, zone access |
| LootSpawnService | hidden data, spawn budgets, clocks, state lifecycle |
| DetectionService | filtered nearest signal and authorization token |
| DiggingService | claims, HP, progress, final reward and pity |
| EconomyService | server prices, grants/spend and sale quotes |
| ForgingService | validated recipe, probability/grade/traits, grant |
| CombatService | validated inputs, hit/damage, status, cooldown |
| CreatureService | AI, movement, despawn, reward contribution |
| BossService | encounter, phases, scaling, cooldown, contribution |
| QuestService / CollectionService | persistent milestone/event processing |
| SecurityService | common validation, rate limits, audit events |
| AnalyticsService | aggregate balancing metrics; no chat/personal data logging |

Client controllers: R6 character/swim input, detector feedback, dig render/animation, combat feedback, UI, SFX, accessibility. They request actions, never choose reward, damage, grade or price. `RemoteEvent` actions examples `RequestDetect`, `RequestDig`, `RequestAttack`, `RequestEquip`, `RequestSell`, `RequestForge`, `RequestBuy`, `RequestInteract`; schema validation of every payload (type, length, finite numeric values, IDs, revision, rate), ignore player ID supplied by client (server player argument authoritative). Return result codes and sanitized snapshot/delta; idempotency request ID scoped to player/action, never blindly trust client token. Network rate limits per endpoint: detect 5/s, dig max 4/s but shovel interval enforced, combat max 8/s but weapon interval enforced, economy max 2/s, interaction 3/s, global 25/s with bounded burst [DERIVED]; reject anomalous inputs and log rate limited events; do not instantly ban on transient latency. Validate distance, speed, zone, line-of-sight, alive, equipped state; handle disconnect and server shutdown.

### Persistence and data model

One authoritative versioned profile per user (example fields): `schemaVersion`, `credits`, `ownedEquipment`, `equipped`, `bag`, `storage`, `armory`, `pendingDig`, `rewardMailbox`, `learnedBlueprints`, `blueprintPity`, `questStates`, `collectionIds`, `museumDonations`, `claimedMilestones`, `eligibleBossWins`, `lastBossRewardUtc`, `recentTransactionIds`, `stats`, `settings`, `lastStation`. Use actual UserId as server key, not display name. New profile only after successful read proves absence; load failure deny gameplay mutations and do not write blank. Session locking via atomic store update and expiring lease/fencing token; verify ownership on every durable save. Use `UpdateAsync` as appropriate, bounded retry/jitter and write budget awareness; serialize mutations per profile. Autosave initial 60s staggered, on leave/close and high-value checkpoint, avoid saving every hit. Test namespace or in-memory adapter for Studio prototype (never production live data). Explicitly document durability window: in-memory atomicity isn't exactly-once durable across crash; critical rewards and spends need idempotent durable journal/profile transaction committed before irreversible acknowledgment; reconcile after reconnect. Bound journal only after safe checkpoint; no promise of zero data loss until failure-injection tests pass. For persistent economy design, don't update inventory/CR separately. For boss reward/pity/unique unlock use same profile transaction. Clear pending nodes only after accepted commit or documented test adapter transaction. Full-bag pending is recoverable. No fake account records. No secret keys or session tokens in logs, code, repo, prompts.

### Performance targets

10-player local stress test; 30 FPS stable on identified midrange mobile target, 60 FPS PC target, record device, scene, duration and frame percentiles. Client only renders relevant nearby digs/VFX, cap particle counts, use spatial grid or zone buckets for queries; server AI scheduled/batched, not heartbeat loop per mob. Stream world if compatible; check underwater boundaries, camera and attachments. Avoid expensive physics for hidden nodes. Record server step/network stats and memory trends (especially 30+ min test). Real-device test remains separate from Studio emulation.

## 15. Asset Production Bible

Original assets, no copied assets from inspiration games. Use primitive placeholders first; do not block code on final meshes. Blender units and export scale calibrated to R6 mannequin in Studio, consistent forward/up transform and origin; verify attachments visually. Mesh names snake_case, distinct asset ID; apply transforms, triangulate/export per supported format, validate normals/UV and scale, collision proxy simpler than render mesh, no unneeded materials/bones. Reusable texture atlases, restrained PBR if supported, avoid detailed tiny text. Export format chosen based on tested current Studio import workflow (FBX/glTF where supported); maintain original `.blend`, not export only. Do not assume any third-party Blender MCP is official or safe; fallback local Blender Python/headless and manual import if verified. Keep manifest: ID, source path, export, version, triangles, textures/license, collision, pivot, attachment, Roblox asset ID if authorized, import/test status.

| Asset | Triangle target (internal, not Roblox limits) |
|---|---:|
| Collectible | 100–500 |
| Material icon/mesh | 50–300 |
| Shovel/detector | 500–2.000 |
| Regular weapon | 800–3.000 |
| Mythical | 2.000–5.000 |
| Ordinary mob | 1.000–5.000 |
| Dreadjaw | 6.000–12.000 |
| Modular building section | 500–5.000 |

Production catalog: R6 test mannequin, three diving gear sets, six detectors (round coil), six shovels, nine regular weapons, three Mythicals, fourteen mobs, one boss, 15 excavation materials, 17 forgeable monster materials, 3 additional boss valuables, 40 collectible catalog entries (shared modular meshes allowed), cache, blueprint tube, tutorial/quest fragments, station kit, hub building modules, sand/reef/shipwreck kits, six NPC outfits. Regular grade/trait variation uses restrained material/color accent, no 45 unique models needed. Mythical silhouettes: Dreadpiercer heavy harpoon; Neptune Fang ancient trident; Tidebreaker compact industrial speargun. All original. R6 animations: idle/walk/run/jump, swim idle/forward/up/down, detector equip/sweep, shovel equip/dig/collect, melee thrust/swing, ranged aim/fire/reload, dodge, hit/death, interaction, forging (three motions). Use attachment/welds without replacing R6 limbs; verify rigs, hand grip, clipping, camera, hitbox. Mob animations separate. Audio list: detector beep pitch/intensity variations, sediment impact, success, swim bubbles, mob warning, attacks, boss warning, UI, ambient layers; original/licensed, balance volume.

## 16. Milestones and acceptance gates

M0 Environment: prove local/remote context, locate project, Studio MCP read-only handshake and current place identity, Blender capability, Git backup, choose sync strategy; no fake connection. If blocked, report exact missing permission/tool and safe manual step; do not work on unrelated active place. M1 Prototype 0.1: small sand seabed, R6 and 10-player cap, underwater controls/O2, one detector/shovel, five Zone 1 loot types, hidden lifecycle, progressive reveal, reserve/respawn, simple bag, Finn sale/CR, one urchin, one knife placeholder. No full hub/map/museum/boss/Mythical/complete crafting production. Validate two clients and server; if tool cannot run, mark NOT RUN, give reproduction.

M2 Vertical slice 0.2: starter tutorial, equipment purchase, inventory protection, regular forging with all class/grade rules, basic combat, data save test adapter, first full loop. M3 Alpha Z1: complete hub and Z1, four mobs, assets/quest basics, stable progression. M4 Z2: five additional mobs, reef, gear, quests. M5 Z3: five additional mobs, Dreadjaw, exact blueprint/quest/economy Mythicals, endgame. M6 QA: statistical simulation, progression test, exploit/failure testing, 10-player load, mobile/PC. M7 release candidate; no public publish until Owner approves. Each milestone: implement → inspect diff → test → fix → report actual evidence → save checkpoint; never label complete without acceptance. Owner acceptance required before content expansion beyond prototype and before public release, not before routine work inside current approved milestone.

### M1 acceptance scenarios

1. R6 character spawn, land/swim transition, free swim/ascend/descend, controls not stuck after death; cap config validated 10 or deployment pending explicitly noted.
2. Five hidden loot IDs known server only. Detector displays increasing intensity and target grant; second client cannot see loot type/marker unless own valid claim, can see first client's animation.
3. Dig with correct shovel; reject too far, wrong zone/tool, cooldown spam, forged token. Reveal increases with validated hits, completion exactly once even simultaneous final inputs. Partial progress preserved.
4. Two clients contend for same deposit; no double ownership/reward. At 30s inactivity reclaim, at 60s despawn then different valid point; accelerated fake clock test AND at least one real-time test. Abandoned and disconnect/death paths covered.
5. Inventory and currency update server-authoritatively; sale works; full bag pending recovery; no duplicate item after repeated request. One urchin has valid contact behavior, basic knife attack validated. O2 refill station and death work.
6. Test PC inputs and mobile UI emulation (real device later); 2-player Studio session, report console errors, screenshot or test log as evidence. Save local prototype snapshot + scripts + instructions to reproduce. If Studio MCP missing, source/harness tests do not replace integration playtest.

### Release QA thresholds

- At least 1 million seeded loot/forge draws, split across all zones/tiers and class counts; check frequencies with sample size and binomial confidence/tolerance, deterministic class extremes, grade threshold and trait edge cases. Verify pity distribution vs analytic expectation and guaranteed attempt 1200, no duplicate blueprint. Report seed, sample counts, observed vs expected; do not assert million-run if not executed.
- Economy: simulate at least 3 styles (casual, active, optimal) with measured/search-cycle assumptions, material retention, upgrades, crafting, quest and cooldown income. Track gross/net, time to milestones and dominant strategy; target repeatable digging revenue ±20%, monster 70–90% of digging; tune parameters and re-run. Note optimistic assumptions. Progression actual playtest before production lock.
- Combat: regular weapons all three classes/grades, compare realized damage/TTK, validate 3 Mythical niches using identical encounters, boss 1–10 participants, actual fight target ~4–8 min at appropriate loadout, no stun lock, solo survivability, mob density and camera. Mythical paths not necessarily same hours, but target first acquisition 16–30 h and no mandatory RNG for quest/economy.
- Persistence/security: client spoofing, concurrent claims/sales/craft, stale requests, reconnect, shutdown, simulated failed loads/writes, session lock conflict, clock/pity/reward idempotency, no overwrite on failed load, pending full bag. Use test profiles only. Never access/alter live players to test.
- Performance: 10-player scenario; device profiling, capture mobile/PC and server stats, UI input accessibility, memory/streaming. No unsupported 'optimized' claim. Manual tests marked with evidence, unrun tests remain pending.

## 17. Consolidation decisions and known limitations

Latest Balance Bible values override older iterations: 10 not 16 players; R6 not R15; boss HP increment 20k not 15k; Tidebreaker 150k not 250k/1m; blueprint 0,2% plus pity 1200 not 0,1%/3000; death penalty 5%/500 not 10%/1000; Dreadpiercer passive +25% not +30%; no bosses Z1/2. Supplementary decisions include explicit item-level pools, sell values, stack yields, condition probabilities, quest steps, trait timing, ranges, movement, personal cooldown for all valuable boss rewards, and implementation architecture. These are configurable defaults chosen under delegated design authority, not separately user-confirmed numbers. 32 core forgeable materials + 3 bonus boss valuables; 40 standard collectibles; no player trading. An analytic loot-value check informed the zone-specific material yield defaults; Z3 remains near the upper target boundary. Actual hunting, net earnings, time progression and combat must be measured and calibrated before alpha. No live game, simulation, local MCP connection, asset production, or playtest has been performed in this document. External integration, actual UI feel, hit detection, economy and platform release settings must be verified by Claude locally. This is FINAL DESIGN BASELINE, not frozen numerical balance or final released build.
