# Panduan Desain Lingkungan 3D — Kocar-Kacir

Dokumen ini menjelaskan cara mendesain dunia 3D di **Godot 4.7** agar sistem koordinasi 2D <-> 3D (garis panduan rute 3D, titik spawn motor, checkpoint tujuan, dan minimap kiri atas) berjalan otomatis mengikuti desain 3D yang kamu buat.

---

## 1. File Utama yang Kamu Edit

Buka scene berikut di Godot Editor:

- **Dunia 3D:** `kocar-kacir-game/scenes/world_3d.tscn`
- *(Opsional)* **Model Motor:** `kocar-kacir-game/scenes/motorbike.tscn`

Di dalam `world_3d.tscn`, struktur node utamanya adalah:

```text
World3D (Node3D)
├── WorldEnvironment        # Langit & pencahayaan ambient
├── DirectionalLight3D      # Cahaya matahari & bayangan
├── EnvironmentDesign       # 👈 TEMPAT KAMU MENDESAIN BANGUNAN, JALAN, & TANAH
│   ├── Ground
│   └── StarterLandmarks    # Kotak placeholder awal (boleh diedit/dihapus)
├── LocationAnchors         # 👈 8 Marker3D PENGHUBUNG 2D <-> 3D (JANGAN HAPUS / UBAH NAMA)
│   ├── gerbang_depan_its
│   ├── manarul
│   ├── kantin_pusat
│   ├── asrama_its
│   ├── k1_mart
│   ├── tower_1
│   ├── tower_2
│   └── kkp
├── RoadAnchors             # 👈 Opsional: belokan jalan khusus 3D
├── RouteVisuals3D          # Diisi otomatis saat runtime (garis rute & beacon)
├── Checkpoints             # Diisi otomatis saat runtime (Area3D tujuan)
├── Motorbike               # Player motor (WASD)
└── HUD                     # Minimap kiri atas, objektif, panel selesai
```

---

## 2. Aturan Wajib Agar Koordinasi 2D <-> 3D Tetap Sinkron

Sistem (`CoordMapper` dan `world_3d.gd`) menghubungkan peta 2D dengan dunia 3D melalui node-node berikut:

1. **Jangan menghapus atau mengubah nama 8 `Marker3D` di `LocationAnchors`:**
   Nama node **harus persis** sama dengan ID di `GraphData`:
   - `gerbang_depan_its` — Gerbang depan ITS
   - `manarul` — Manarul
   - `kantin_pusat` — Kantin Pusat
   - `asrama_its` — Asrama ITS
   - `k1_mart` — K1 Mart
   - `tower_1` — Tower 1
   - `tower_2` — Tower 2
   - `kkp` — KKP
2. **Jangan mengubah nama node sistem:**
   Biarkan `EnvironmentDesign`, `LocationAnchors`, `RoadAnchors`, `RouteVisuals3D`, `Checkpoints`, `Motorbike`, dan `HUD` tetap bernama sama dan tetap menjadi child langsung dari `World3D`.
3. **Di mana meletakkan tiap `Marker3D`:**
   - Letakkan tiap `Marker3D` di **tengah badan jalan atau area parkir tepat di depan bangunan** lokasi tersebut, bukan di dalam tembok bangunan!
   - Samakan tinggi `Y` `Marker3D` dengan permukaan jalan di titik itu (defaultnya `Y = 0.0`).
   - Alasannya: motor akan spawn di `LocationAnchors/<start_id>` (`+0.25m` di atas `Y`), dan checkpoint tujuan berupa silinder `Area3D` beradius `5.5m` akan muncul tepat di posisi `Marker3D` tersebut.

---

## 3. Cara Kerja Koordinasi Otomatis (`CoordMapper`)

Kamu **bebas** menggeser, memperbesar skala area, atau memutar tata letak lokasi di 3D dibanding gambar 2D:

- **2D -> 3D (Rute & Beacon):**
  Saat game masuk ke 3D, sistem membaca posisi global ke-8 `Marker3D` di `LocationAnchors`. Garis rute 3D, posisi beacon hijau tujuan, checkpoint, dan arah hadap awal motor otomatis menyesuaikan posisi `Marker3D` tersebut.
- **3D -> 2D (Minimap Pojok Kiri Atas):**
  `CoordMapper` mencocokkan posisi `(X, Z)` dari ke-8 `LocationAnchors` terhadap koordinat 2D di peta menggunakan transformasi affine (*least-squares fit*). Selama ke-8 `Marker3D` tidak diletakkan segaris lurus semua, panah motor di minimap kiri atas akan selalu akurat saat kamu berkendara dari satu lokasi ke lokasi lain.
- **Catatan Elevasi (`Y`):**
  Saat ini garis panduan rute 3D (`RouteVisuals3D`) digambar datar pada bidang XZ di antara dua titik. Untuk hasil terbaik dan termudah, buat permukaan jalan relatif datar pada ketinggian yang seragam (misal `Y = 0`).

---

## 4. Langkah-Langkah Mendesain Lingkungan 3D di Godot

### Langkah A: Siapkan Tanah & Permukaan Jalan (Wajib Ada Collision!)
Motor menggunakan `CharacterBody3D` dengan gravitasi (`gravity_accel = 20.0`) dan `floor_max_angle = 0.85` rad (~48°). Jika jalan tidak memiliki collider, motor akan jatuh menembus lantai.

1. Pilih node `EnvironmentDesign/Ground` di `world_3d.tscn`.
   - Defaultnya sudah ada `StaticBody3D` + `BoxShape3D` ukuran `360m × 1m × 280m` dengan permukaan atas tepat di `Y = 0`.
   - Jika kampus 3D kamu lebih luas, perbesar `size` pada `CollisionShape3D` (`BoxShape3D`) **dan** `MeshInstance3D` (`BoxMesh`) secara bersamaan.
2. Untuk membuat **badan jalan** agar terlihat jelas secara visual:
   - **Cara termudah (CSG):** Tambahkan `CSGBox3D` atau `CSGPolygon3D` di dalam `EnvironmentDesign`. Atur tebal tipis saja (misal tinggi `0.05m` pada `Y = 0.025`, atau sejajar `Y = 0` dengan tekstur aspal) dan aktifkan **Use Collision = On** jika jalan dibuat terpisah dari `Ground`.
   - **Cara jalan melengkung (`Path3D` + `CSGPolygon3D`):**
     1. Tambahkan node `Path3D` di `EnvironmentDesign` lalu gambar kurva jalan di viewport 3D.
     2. Tambahkan child `CSGPolygon3D`, ubah `Mode` menjadi `Path`, arahkan `Path Node` ke `Path3D` tadi, atur lebar poligon `8m–10m` (misal persegi panjang dari `(-4.5, 0)` ke `(4.5, 0.05)`), dan aktifkan `Use Collision = On`.
   - **Ukuran jalan yang disarankan:** Lebar **6–10 meter**, karena ukuran collider motor `0.75m × 2.0m` dan kecepatan maksimalnya `22 m/s`.

### Langkah B: Bangun Gedung & Landmark Lokasi
Di `EnvironmentDesign/StarterLandmarks`, sudah tersedia 8 kotak abu-abu dengan `Label3D` sebagai penanda posisi awal.

1. Kamu bisa mengganti atau menghapus isi `StarterLandmarks` lalu menaruh model bangunan (`.glb` / `.gltf`, `CSGCombiner3D`, atau `MeshInstance3D`) di dalam `EnvironmentDesign`.
2. Tambahkan **collision** pada setiap bangunan/tembok (`StaticBody3D` + `CollisionShape3D`, atau centang `Use Collision` pada node CSG, atau saat import `.glb` gunakan opsi collision/Create Static Body) supaya motor tidak menembus tembok gedung.
3. Setelah menaruh tiap bangunan di dunia 3D, **geser `Marker3D` yang sesuai di `LocationAnchors`** ke bagian depan/jalan bangunan tersebut.

### Langkah C: Posisi Default 8 Lokasi (Referensi Awal)
Saat scene pertama kali dibuka, ke-8 `Marker3D` sudah ditempatkan pada skala `260m × 192m` (proporsional dengan gambar `graph game kocar-kacir.png`):

| Node ID (`LocationAnchors`) | Nama Lokasi | Posisi Default `(X, Y, Z)` |
|---|---|---|
| `gerbang_depan_its` | Gerbang depan ITS | `(-95.68, 0, -70.464)` |
| `manarul` | Manarul | `(-13.52, 0, -57.6)` |
| `kantin_pusat` | Kantin Pusat | `(91.52, 0, -57.6)` |
| `asrama_its` | Asrama ITS | `(-95.68, 0, 70.272)` |
| `k1_mart` | K1 Mart | `(-28.34, 0, 30.336)` |
| `tower_1` | Tower 1 | `(29.64, 0, -1.728)` |
| `tower_2` | Tower 2 | `(91.52, 0, -1.728)` |
| `kkp` | KKP | `(91.52, 0, 60.096)` |

---

## 5. Mengatur Tikungan Jalan 3D Khusus (`RoadAnchors` — Opsional)

Secara default, jika suatu ruas jalan punya tikungan L pada gambar 2D (misalnya `gerbang_depan_its` ke `manarul`), `CoordMapper` otomatis memproyeksikan titik belokan 2D tersebut ke dunia 3D.

Jika di dunia 3D kamu membuat bentuk belokan jalan yang **berbeda** (misalnya jalan berkelok, bundaran, atau tikungan S):

1. Di bawah node `RoadAnchors`, buat sebuah `Node3D` baru.
2. Beri nama persis `<id_node_a>__<id_node_b>` (dua underscore `__`), contoh:
   - `gerbang_depan_its__manarul`
   - `asrama_its__k1_mart`
   - `tower_1__kantin_pusat`
   *(Arah tidak masalah: `a__b` otomatis dibalik jika rute berjalan dari `b` ke `a`.)*
3. Di dalam node tersebut, tambahkan beberapa `Marker3D` secara berurutan dari titik `a` menuju titik `b` mengikuti garis tengah tikungan jalan 3D kamu.
4. Saat game dijalankan, garis panduan rute 3D pada ruas tersebut akan mengikuti `Marker3D` buatanmu!

---

## 6. Mengganti Model 3D Motor (Opsional)

Jika kamu ingin mengganti bentuk motor kotak bawaan dengan model `.glb`/`.fbx` buatanmu:

1. Buka `kocar-kacir-game/scenes/motorbike.tscn`.
2. Di dalam node `VisualPivot`, sembunyikan atau hapus `Chassis`, `FrontWheel`, `RearWheel`, `Rider`, `Headlight`.
3. Taruh model 3D motor barumu sebagai child dari `VisualPivot`.
4. **Pastikan bagian depan motor menghadap ke arah `-Z`** (panah biru terbalik di viewport Godot), karena `MotorbikeController` bergerak maju ke arah `-transform.basis.z`.
5. Jangan ubah nama `VisualPivot` maupun `CollisionShape3D` agar animasi miring saat belok dan fisika tabrakan tetap bekerja.

---

## 7. Checklist Sebelum Uji Coba (`F5`)

- [ ] Semua jalan dan tanah punya collider (`StaticBody3D` atau CSG `Use Collision = On`).
- [ ] Semua ke-8 `Marker3D` di `LocationAnchors` masih lengkap dengan nama ID yang tepat.
- [ ] Tiap `Marker3D` berada di luar collider bangunan (di atas permukaan jalan/parkir yang bisa dilewati motor).
- [ ] Tekan `F5` dari scene utama (`map_selection_2d.tscn`), pilih titik awal + tujuan + metode rute, lalu tekan **"Mulai Berkendara (3D)"** untuk menguji rute, checkpoint, dan minimap kiri atas.
