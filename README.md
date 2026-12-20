# Smart Traffic Light Controller Multi-Mode Berbasis FSM

Tugas Besar Mata Kuliah **Aplikasi Sistem Digital** — Kelas **TK 48-07** (S1 Teknik Komputer, Telkom University).  
**Tema:** Control & Actuation

## 1. Gambaran Sistem
Pengendali lampu lalu lintas simpang dua arah (Jalur A & Jalur B) dengan 4 mode operasi 24 jam dan aturan **Priority Arbiter** (`Night > Pedestrian > Density > Normal`):
1. **Normal Mode:** Siklus bergantian Hijau (10 dtk) → Kuning (3 dtk) → All-Red (2 dtk).
2. **Adaptive Density Mode:** Jika jalur aktif padat (`sw_dense = 1`) saat sisa waktu hijau `<= 3` detik, durasi hijau diperpanjang otomatis `+5` detik (maks. 1x per siklus).
3. **Pedestrian Crossing Mode:** Tombol penyeberang (`btn_ped`) disimpan dalam antrean, menunggu fase Kuning & All-Red kendaraan selesai, lalu membuka lampu penyeberang selama `8` detik.
4. **Night Flashing Mode:** Global override (`sw_night = 1`) yang mematikan siklus siang dan layar 7-Segment, serta mengedipkan lampu Kuning pada frekuensi `1 Hz` (`tick_2hz`).

## 2. Pembagian Peran & Kolaborasi (Skema 60% PIC + 20% + 20%)
| Role | PIC Utama (60%) | Co-Contributor (20% + 20%) | Fokus Kerja |
| :--- | :--- | :--- | :--- |
| **Role 1: RTL Designer & System Architect** | **Ilham Surya Kusuma** | Zacky (20%: `input_sync_debounce.v`), Azzam (20%: Review lint & vendor-free) | Arsitektur blok, FSM 8-state, Datapath, & integrasi `traffic_core.v` |
| **Role 2: Verification & FPGA Engineer** | **Zacky Yusup Hakim** | Ilham (20%: Cek waveform), Azzam (20%: Cek skenario mode) | Simulasi DESim, self-checking testbench GTKWave, & `fpga_top.v` |
| **Role 3: Physical Designer & Log Analyst** | **Muhamad Azzam Tamadansyah** | Ilham (20%: Cek timing/slack), Zacky (20%: Komparasi FPGA vs ASIC) | Alur RTL-to-GDSII LibreLane (Open PDK Sky130), DRC/LVS KLayout, & analisis log |

## 3. Kontrak Port Utama (`rtl/traffic_core.v`)
> **Aturan Ketat:** Nama dan lebar bit port di bawah ini sudah dikunci. Perubahan hanya boleh dilakukan atas kesepakatan ketiga anggota.

| Nama Port | Arah | Lebar | Deskripsi |
| :--- | :--- | :--- | :--- |
| `clk` | `input` | 1 bit | Clock utama sistem |
| `rst_n` | `input` | 1 bit | Reset global active-low (`0` = kembali ke `S0_INIT_SAFE`) |
| `tick_1hz` | `input` | 1 bit | Pulsa enable 1 detik untuk down-counter |
| `tick_2hz` | `input` | 1 bit | Pulsa enable 0,5 detik untuk kedipan lampu kuning malam (1 Hz) |
| `btn_ped` | `input` | 1 bit | Tombol permintaan penyeberang jalan (asinkron, akan di-debounce) |
| `sw_dense_a` | `input` | 1 bit | Sensor/sakelar kepadatan Jalur A (`1` = padat) |
| `sw_dense_b` | `input` | 1 bit | Sensor/sakelar kepadatan Jalur B (`1` = padat) |
| `sw_night` | `input` | 1 bit | Sakelar mode malam (`1` = aktif / global override) |
| `light_a` | `output` | 3 bit | Lampu Jalur A (`[2]=Merah, [1]=Kuning, [0]=Hijau`) |
| `light_b` | `output` | 3 bit | Lampu Jalur B (`[2]=Merah, [1]=Kuning, [0]=Hijau`) |
| `light_ped` | `output` | 2 bit | Lampu Penyeberang (`[1]=Hijau, [0]=Merah`) |
| `bcd_tens` | `output` | 4 bit | Digit puluhan waktu tersisa (BCD 0–9) |
| `bcd_ones` | `output` | 4 bit | Digit satuan waktu tersisa (BCD 0–9) |
| `disp_blank` | `output` | 1 bit | Sinyal pemadam 7-Segment (`1` = mati saat Night Mode) |
| `ind_ext_active` | `output` | 1 bit | Indikator LED perpanjangan waktu hijau (+5 dtk) sedang aktif |
| `ind_ped_wait` | `output` | 1 bit | Indikator LED permintaan penyeberang sedang mengantre |

## 4. Perintah Cepat Simulasi
```bash
# Cek sintaks & warning RTL (harus zero warning)
iverilog -Wall -g2012 -o sim_check.out rtl/*.v

# Jalankan testbench & buka waveform
iverilog -Wall -g2012 -o sim.out rtl/*.v tb/tb_traffic_core.v
vvp sim.out
gtkwave wave.vcd


```

## 5. Hasil Simulasi & Dokumentasi Visual

### Waveform Simulasi (GTKWave)
Pengujian fungsional seluruh mode operasi menggunakan *self-checking testbench* (`tb/tb_traffic_core.v`):

- **Ringkasan Semua Mode:**
  ![Waveform Semua Mode](docs/screenshots/gtkwave_all_modes.png)
- **Detail Testbench (`tb_traffic_core`):**
  ![Waveform tb_traffic_core](docs/screenshots/wave_tb_traffic_core.png)

### Simulasi Board FPGA (DESim)
Mapping kontrol pada panel DESim:
- **LED (`[9:0]`):** `[9]` = `ind_ped_wait`, `[8]` = `ind_ext_active`, `[7:6]` = `light_ped`, `[5:3]` = `light_b`, `[2:0]` = `light_a`.
- **Switches:** `SW[9]` = `sw_night`, `SW[1]` = `sw_dense_b`, `SW[0]` = `sw_dense_a`.
- **Push Buttons (Active-Low):** `KEY[1]` = `btn_ped`, `KEY[0]` = `rst_n`.

| Skenario Mode | Kondisi Input Utama | Indikator LED Aktif | 7-Segment | Tangkapan Layar |
| :--- | :--- | :--- | :--- | :--- |
| **Normal (Jalur A Hijau)** | Semua SW `0`, KEY `1` | Jalur A Hijau (`[0]`), Jalur B Merah (`[5]`), Penyeberang Merah (`[6]`) | Aktif | ![Jalur A Hijau](docs/screenshots/desim_hijau_jalur_a.png) |
| **Transisi (Jalur A Kuning)** | Semua SW `0`, KEY `1` | Jalur A Kuning (`[1]`), Jalur B Merah (`[5]`), Penyeberang Merah (`[6]`) | Aktif | ![Jalur A Kuning](docs/screenshots/desim_kuning_jalur_a.png) |
| **Penyeberang Berjalan** | `KEY[1]` ditekan | Lampu Penyeberang Hijau (`[7]`), Jalur A & B Merah (`[2],[5]`) | Aktif | ![Penyeberang Berjalan](docs/screenshots/desim_ped_walk.png) |
| **Perpanjangan Hijau (Padat)** | `SW[0] = 1` saat Jalur A hijau | `ind_ext_active` (`[8]`), Jalur A Hijau (`[0]`), Jalur B & Penyeberang Merah (`[5],[6]`) | Aktif | ![Padat](docs/screenshots/desim_dense_ext.png) |
| **Mode Malam** | `SW[9] = 1` (override) | Kuning berkedip (`[4],[1]`), Penyeberang Merah (`[6]`) | Padam | ![Mode Malam](docs/screenshots/desim_night_mode.png) |