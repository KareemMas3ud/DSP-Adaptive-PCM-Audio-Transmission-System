<p align="center">
  <img src="https://img.shields.io/badge/MATLAB-Signal%20Processing-0076A8?style=for-the-badge&logo=mathworks&logoColor=white" alt="MATLAB" />
  <img src="https://img.shields.io/badge/DSP-Bilinear%20IIR%20Filter%20Bank-38BDF8?style=for-the-badge" alt="DSP" />
  <img src="https://img.shields.io/badge/Digital%20Communications-DSB--SC%20AM-6366F1?style=for-the-badge" alt="Digital Communications" />
  <img src="https://img.shields.io/badge/Audio%20Processing-48%20kHz%20Pipeline-10B981?style=for-the-badge" alt="Audio Processing" />
</p>

<h1 align="center">DSP Adaptive PCM Audio Transmission System</h1>

<p align="center">
  <strong>An end-to-end MATLAB digital signal processing and communication pipeline modeling baseband conditioning, pre-warped bilinear Butterworth IIR filtering, DSB-SC modulation, multipath/interference/AWGN channel degradation, coherent demodulation, and formal Z-plane &amp; convolution verification.</strong>
</p>

<p align="center">
  <img src="docs/assets/dsp-audio-system-showcase-16x9.png" alt="DSP Audio Transmission System — End-to-End 16:9 Engineering Showcase" width="100%" />
</p>

---

## Overview

Implemented in [`Code and Audio/digital_comm_system.m`](Code%20and%20Audio/digital_comm_system.m), this project simulates a complete audio communication chain from source conditioning to receiver recovery and mathematical verification. Starting from the default `handel` audio signal (`8,192 Hz`, `8.92 s`) or any user-supplied mono/stereo audio file (`.wav`, `.mp3`, `.flac`), the pipeline resamples the input to `48 kHz`, band-limits and modulates it onto a `10 kHz` carrier, injects three simultaneous channel impairments, and recovers the baseband waveform through a cascaded four-stage IIR receiver.

Key engineering highlights:
- **Numerical Stability in Filter Design:** Uses frequency pre-warping ($\Omega = \tan(\pi f / F_s)$) with a normalized bilinear transform rate (`Fs_norm = 0.5`) to avoid `RCOND` matrix ill-conditioning at high cutoff-to-sample-rate ratios.
- **Cascaded Interference Rejection:** Combines a `6–14 kHz` passband Butterworth BPF (`-41.9 dB` at `1.8 kHz`) with a `20 Hz`-wide Butterworth notch filter centered at `1.8 kHz` for **`-121.1 dB`** combined narrowband tone attenuation.
- **Formal Verification:** Programmatically checks BIBO stability (`max|p| < 1`) on all four digital IIR filters and verifies the discrete Convolution Theorem ($\text{conv}(x, h) = \text{IFFT}(X \cdot H)$) to machine precision (`< 1e-15`).

---

## System Architecture & Signal Flow

```mermaid
flowchart LR
    subgraph S1["1. Input & Conditioning"]
        A["Audio Source<br/>handel.mat / .wav / .mp3 / .flac"] --> B["Mono Downmix &<br/>48 kHz Cubic Spline Resample"]
    end

    subgraph S2["2. Transmitter"]
        B --> C["4th-Order Butterworth<br/>Anti-Alias LPF (fc = 3.5 kHz)"]
        C --> D["DSB-SC AM Modulator<br/>x_filt(t) · cos(2π · 10 kHz · t)"]
    end

    subgraph S3["3. Impaired Channel"]
        D --> E["3-Tap Multipath FIR<br/>h = [1, 0₅, 0.5, 0₅, 0.2]"]
        E --> F["+ Narrowband Tone<br/>0.5 · cos(2π · 1.8 kHz · t)"]
        F --> G["+ AWGN<br/>SNR = 10 dB (measured)"]
    end

    subgraph S4["4. Receiver & Recovery"]
        G --> H["Receiver BPF<br/>6th-Ord IIR (6–14 kHz)"]
        H --> I["Notch Filter<br/>4th-Ord IIR (1.8 kHz ± 10 Hz)"]
        I --> J["Coherent Demodulator<br/>r_notch(t) · 2cos(2π · 10 kHz · t)"]
        J --> K["5th-Order Butterworth<br/>Recovery LPF (fc = 3.5 kHz)"]
    end

    subgraph S5["5. Verification"]
        C -.-> V1["Convolution Theorem<br/>conv(x, h) vs IFFT(X · H)"]
        K -.-> V2["Z-Plane BIBO Stability<br/>All 4 Filters: |p| < 1"]
    end
```

---

## Key Parameters & Verified Metrics

### 1. System & Channel Configuration (`digital_comm_system.m`)

| Stage | Parameter | Exact Value / Model |
|---|---|---|
| **Resampling** | Working Sampling Rate (`Fs`) | `48,000 Hz` via cubic spline interpolation (`interp1(..., 'spline')`) |
| **Modulation** | Carrier Frequency (`fc`) | `10,000 Hz`, DSB-SC AM (`x_filtered .* cos(2π fc t)`) |
| **Nyquist Guard** | Sampling Margin | `Fs = 48 kHz >= 2(fc + f_cutoff_AA) = 27 kHz` (enforced via `assert`) |
| **Multipath Channel** | FIR Echo Impulse Response | `h = [1, 0,0,0,0,0, 0.5, 0,0,0,0,0, 0.2]` (echo delays `0.125 ms` & `0.250 ms`) |
| **Tone Interference** | Narrowband Sinusoid | `0.5 · cos(2π · 1800 · t)` at `f_int = 1,800 Hz` |
| **Channel Noise** | AWGN (`awgn(..., 10, 'measured')`) | `10 dB` SNR relative to measured impaired-signal power |
| **Demodulation** | Coherent Local Carrier | `r_notch .* (2 · cos(2π fc t))` (factor of `2` restores baseband gain) |

### 2. Bilinear Butterworth IIR Filter Bank Specifications

All four digital filters are synthesized from analog Butterworth prototypes via frequency pre-warping (`Ω = tan(π f / Fs)`) and Bilinear Transformation (`Fs_norm = 0.5`).

| Filter Stage | Analog Prototype | Digital IIR Order | Cutoff / Band (`-3.01 dB`) | Max Pole Radius (`max\|p\|`) | Key Attenuation | BIBO Stability |
|---|---|---:|---|---:|---|---|
| **Anti-Alias LPF** | `butter(4, Ω, 's')` | 4th (4 poles, 4 zeros) | `3,500 Hz` LPF | `0.8429` | `-41.4 dB` @ `10 kHz` | **STABLE** |
| **Receiver BPF** | `butter(3, 1, 's')` → `lp2bp` | 6th (6 poles, 6 zeros) | `6,000 – 14,000 Hz` | `0.8207` | `-41.9 dB` @ `1.8 kHz` | **STABLE** |
| **Notch Filter** | `butter(2, 1, 's')` → `lp2bs` | 4th (4 poles, 4 zeros) | `1,790 – 1,810 Hz` (`20 Hz` BW) | `0.9991` | `-86.8 dB` @ `1.8 kHz` | **STABLE** |
| **Recovery LPF** | `butter(5, Ω, 's')` | 5th (5 poles, 5 zeros) | `3,500 Hz` LPF | `0.8715` | `-120.4 dB` @ `20 kHz` (`2fc`) | **STABLE** |

### 3. Included Audio Files & Verified Pipeline Outcomes

| Metric | `Code and Audio/handel.wav` (Default) | `Code and Audio/recording.wav` |
|---|---:|---:|
| **Original Format** | Mono, 16-bit PCM, `8,192 Hz`, `73,113` samples (`8.92 s`) | Mono, 16-bit PCM, `44,100 Hz`, `900,000` samples (`20.41 s`) |
| **Resampled Length (`48 kHz`)** | `428,391` samples | `979,591` samples |
| **Estimated Bandwidth (>1% Peak)** | `4,952.61 Hz` *(includes spline edge lobes above 4 kHz)* | `12,490.42 Hz` |
| **Convolution Theorem Max Error** | `8.88 × 10⁻¹⁶` (`N_fft = 428,890`, `< 10⁻¹⁰` **PASS**) | `8.88 × 10⁻¹⁶` (`N_fft = 980,090`, `< 10⁻¹⁰` **PASS**) |
| **`1.8 kHz` Tone Suppression (BPF Only)** | `-41.9 dB` | `-41.9 dB` |
| **`1.8 kHz` Tone Suppression (BPF + Notch)** | **`-121.1 dB`** | **`-125.1 dB`** |
| **Causal Filter + Multipath Group Delay** | `9` samples (`0.1875 ms`) | `9` samples (`0.1875 ms`) |
| **Delay-Aligned Waveform Correlation (`r`)** | **`0.9139`** (`MSE = 0.00634`, `SNR = 7.78 dB`) | **`0.8194`** (`MSE = 0.00461`, `SNR = 4.68 dB`) |
| **Baseband Spectral Correlation (`0–3.5 kHz`)** | **`0.9525`** | **`0.9021`** |

> *Note: Bandwidth estimation, BIBO pole stability (`|p| < 1`), and Convolution Theorem error (`< 1e-10`) are verified directly in `digital_comm_system.m`. Tone attenuation, group delay, correlation, MSE, and output SNR are computed directly from the exact simulated waveforms of `digital_comm_system.m` using a fixed-seed `10 dB` AWGN realization.*

---

## Results & Visual Analysis Gallery

All figures below were generated at `300 DPI` directly from `Code and Audio/handel.wav` processed through the exact equations, filter coefficients, and channel parameters of `digital_comm_system.m`.

### 1. Time-Domain Signal Progression & Zoomed Waveform Recovery

![Time-Domain Signal Progression and Waveform Recovery](docs/figures/time-domain-comparison.png)

- **Channel Degradation vs. Restoration:** The `10 dB` AWGN floor, `0.5`-amplitude `1.8 kHz` sinusoid, and 3-tap multipath echoes completely obscure the audio envelope in Panel B (`±2.1` amplitude excursions), while the four-stage receiver restores the macroscopic dynamics in Panel C.
- **Microscopic Waveform Fidelity:** Over the `t = 1.000–1.020 s` zoom window (matching Step 4 of `digital_comm_system.m`), compensating for the `9`-sample (`0.1875 ms`) causal IIR + multipath group delay yields a waveform Pearson correlation of **`r = 0.914`** (`7.78 dB` output SNR).

---

### 2. Multi-Stage FFT Spectral Analysis

![Multi-Stage FFT Spectral Analysis](docs/figures/spectral-analysis-stages.png)

- **Frequency Translation (Stages 1 → 2):** The 4th-order Anti-Alias LPF confines baseband energy below `3.5 kHz`; DSB-SC modulation cleanly shifts symmetric sidebands to `fc = ±10 kHz` (`6.5–13.5 kHz`).
- **Impairment & Surgical Rejection (Stages 3 → 4):** Channel impairments raise the broadband noise floor and inject towering `±1.8 kHz` interference spikes (`-13.7 dB`, over `30 dB` above the audio sidebands). Cascading the `6–14 kHz` BPF with the `1.8 kHz ± 10 Hz` notch filter crushes the tone by **`-121.1 dB`** while preserving the passband.
- **Baseband Recovery (Stage 5):** Coherent demodulation (`×2cos`) and the 5th-order `3.5 kHz` Recovery LPF restore the baseband spectrum (`r_spec = 0.952`) while rejecting the `2fc = 20 kHz` demodulation image by **`-120.4 dB`**.

---

### 3. Digital IIR Filter Bank: Frequency Response & Z-Plane Stability

![Digital IIR Filter Bank Analysis](docs/figures/filter-frequency-responses.png)

- **Exact Cutoff Placement:** Pre-warped bilinear design places every `-3.01 dB` point precisely at its target frequency (`3.5 kHz` for both LPFs, `6.0 kHz` and `14.0 kHz` for the BPF), with the zoomed notch inset confirming a crisp `20 Hz` stopband dipping below `-86 dB` at `1,800 Hz`.
- **Unconditional BIBO Stability:** All pole locations lie strictly inside the unit circle (`|z| < 1`), with maximum pole radii ranging from `0.8207` (BPF) to `0.9991` (high-Q `20 Hz` Notch).

---

### 4. Time-Frequency Spectrogram Recovery

![Time-Frequency Spectrogram Analysis](docs/figures/spectrogram-recovery.png)

- **Full-Band Visualization (Panel B):** The `0–16 kHz` STFT (`1,024`-sample Hann window, `75%` overlap) visually separates the `6.5–13.5 kHz` DSB-SC sidebands, the persistent horizontal `1.8 kHz` interference carrier across all `8.92 s`, and the broadband AWGN speckle.
- **Harmonic Preservation (Panels A vs. C):** The recovered `0–5 kHz` spectrogram reconstructs the choral harmonic tracks of `handel.wav` cleanly below `3.5 kHz` with zero trace of the `1.8 kHz` tone.

---

### 5. Convolution Theorem Proof & Interference Attenuation

![Convolution Theorem Proof and Interference Attenuation](docs/figures/convolution-verification.png)

- **Time–Frequency Duality:** Comparing direct linear convolution `conv(x, h_imp)` against zero-padded spectral multiplication `real(ifft(fft(x, N_fft) .* fft(h_imp, N_fft)))` for the `500`-sample Anti-Alias LPF impulse response (`N_fft = 428,890`) produces a global maximum error of **`8.88 × 10⁻¹⁶`** — six orders of magnitude tighter than the `10⁻¹⁰` pass criterion.
- **Cascaded Attenuation Budget:** Panel D quantifies the `1.8 kHz` tone rejection across the receiver front end (`-41.9 dB` from the BPF alone, reaching `-121.1 dB` after the notch stage).

---

## Repository Structure

```text
DSP-Adaptive-PCM-Audio-Transmission-System/
├── README.md                                        # Project overview, specs, and visual analysis
├── .gitignore                                       # MATLAB, Python, OS, and IDE exclusions
├── Code and Audio/
│   ├── digital_comm_system.m                        # Complete end-to-end MATLAB simulation script
│   ├── handel.wav                                   # Default test audio (8,192 Hz, mono, 8.92 s)
│   └── recording.wav                                # Custom audio test sample (44,100 Hz, mono, 20.41 s)
├── docs/
│   ├── assets/
│   │   └── dsp-audio-system-showcase-16x9.png       # 1920x1080 16:9 showcase banner
│   └── figures/
│       ├── time-domain-comparison.png               # Baseband, impaired, recovered & zoomed waveforms
│       ├── spectral-analysis-stages.png             # 5-stage two-sided FFT magnitude analysis (dB)
│       ├── filter-frequency-responses.png           # Magnitude, phase & Z-plane pole-zero plots
│       ├── spectrogram-recovery.png                 # STFT spectrogram progression (0-16 kHz / 0-5 kHz)
│       └── convolution-verification.png             # Linear conv vs. FFT product & tone attenuation
└── report/
    ├── DSP Report.pdf                               # Full 15-page engineering project report (PDF)
    ├── DSP Report.docx                              # Editable project report (DOCX)
    └── 5542318-Recovered.jpg                        # Report cover graphic
```

---

## Getting Started

### Prerequisites

- **MATLAB** R2020a or newer
- **Signal Processing Toolbox** (`butter`, `lp2bp`, `lp2bs`, `bilinear`, `freqz`, `zplane`, `impz`)
- **Communications Toolbox** (`awgn`)

### Running the Simulation in MATLAB

1. **Clone the repository:**
   ```bash
   git clone https://github.com/KareemMas3ud/DSP-Adaptive-PCM-Audio-Transmission-System.git
   cd DSP-Adaptive-PCM-Audio-Transmission-System/"Code and Audio"
   ```

2. **Launch MATLAB** and set the current working folder to `Code and Audio/`.

3. **Execute the script:**
   ```matlab
   digital_comm_system
   ```

4. **Choose your audio source at the interactive prompt:**
   - Press `n` (or `Enter`) to run with MATLAB's built-in `handel.mat` signal.
   - Press `y` to open the file picker and load `handel.wav`, `recording.wav`, or any `.wav`/`.mp3`/`.flac` file (stereo audio is automatically downmixed to mono).

5. **Review console & figure outputs:**
   - The script prints estimated signal bandwidth, BIBO stability verdicts for all four filters, and the Convolution Theorem maximum error, and opens interactive MATLAB diagnostic figures for Steps 1–5.

---

## Documentation & Credits

For complete mathematical derivations and academic write-up, see [`report/DSP Report.pdf`](report/DSP%20Report.pdf).

| Role | Name | Details |
|---|---|---|
| **Author** | **Kareem Mohammed** | ID: `238253` |
| **Author** | **Rawan Essam** | ID: `235067` |
| **Course Instructor** | **Assoc. Prof. Dr. Sameh Ghanem Salem** | Faculty of Engineering — Electrical Engineering |
| **Teaching Assistant** | **Eng. Mohamed Tameem** | Digital Signal Processing |

<p align="center">
  <strong>The British University in Egypt (BUE)</strong> · Department of Electrical Engineering · Academic Year 2025–2026
</p>
