<p align="center">
  <img src="https://img.shields.io/badge/MATLAB-R2024a-blue?style=for-the-badge&logo=mathworks&logoColor=white" alt="MATLAB"/>
  <img src="https://img.shields.io/badge/DSP-Signal%20Processing-orange?style=for-the-badge" alt="DSP"/>
  <img src="https://img.shields.io/badge/License-Academic-green?style=for-the-badge" alt="License"/>
  <img src="https://img.shields.io/badge/Status-Completed-brightgreen?style=for-the-badge" alt="Status"/>
</p>

# 📡 DSP Project: Adaptive PCM Audio Transmission System

> **A high-fidelity end-to-end digital communication system simulation built in MATLAB, demonstrating robust DSP methodologies for reliable audio signal transmission through impaired channels.**

---

## 📋 Table of Contents

- [Project Overview \& Objectives](#-project-overview--objectives)
- [System Architecture](#-system-architecture)
- [Key DSP Methodologies \& MATLAB Implementation](#-key-dsp-methodologies--matlab-implementation)
  - [Step 1 — Message Signal Initialization \& Analysis](#step-1--message-signal-initialization--analysis)
  - [Step 2 — Transmitter Design](#step-2--transmitter-design-filtering--modulation)
  - [Step 3 — Channel Simulation](#step-3--channel-simulation)
  - [Step 4 — Receiver Design](#step-4--receiver-design-filtering--demodulation)
  - [Step 5 — Verification \& Analysis](#step-5--filter-analysis--verification)
- [Results \& Visualizations](#-results--visualizations)
- [Repository Structure](#-repository-structure)
- [Getting Started](#-getting-started)
- [Credits \& Acknowledgments](#-credits--acknowledgments)

---

## 🎯 Project Overview & Objectives

This project presents a complete **end-to-end digital communication system** simulation implemented in MATLAB. Using the built-in `handel` audio signal (or a user-supplied audio file) as the information source, the system models the full signal processing pipeline — from transmission through a realistic noisy channel to faithful recovery at the receiver.

### Primary Objectives

| # | Objective | Methodology |
|---|-----------|-------------|
| 1 | **Signal Conditioning** | Resampling, spectral analysis, bandwidth estimation |
| 2 | **Anti-Alias Filtering** | IIR Butterworth filter design via Bilinear Transformation |
| 3 | **Amplitude Modulation** | Carrier-based AM modulation at 10 kHz |
| 4 | **Channel Impairment Modeling** | Multipath fading, single-tone interference, AWGN |
| 5 | **Signal Recovery** | Cascaded BPF → Notch → Demodulation → LPF receiver chain |
| 6 | **System Verification** | Z-plane stability analysis, convolution theorem validation |

The project demonstrates mastery of core DSP concepts including **LTI system modeling**, **IIR filter design**, **spectral analysis via FFT**, and **Z-transform stability analysis** — all implemented from first principles using MATLAB's signal processing functions.

---

## 🏗 System Architecture

The system follows a classical three-stage communication architecture:

```
┌─────────────────────────────────────────────────────────────────────────────────┐
│                          SYSTEM BLOCK DIAGRAM                                   │
├─────────────────────────────────────────────────────────────────────────────────┤
│                                                                                 │
│  ┌─────────────┐    ┌──────────────────────────┐    ┌────────────────────────┐  │
│  │   MESSAGE    │    │       TRANSMITTER         │    │        CHANNEL         │  │
│  │   SOURCE     │───▶│                          │───▶│                        │  │
│  │             │    │  Anti-Alias LPF (4th ord) │    │  Multipath Fading      │  │
│  │  handel.mat  │    │         │                 │    │  1800 Hz Interference  │  │
│  │  Fs: 48 kHz  │    │         ▼                 │    │  AWGN (10 dB SNR)     │  │
│  │             │    │  AM Modulation (fc=10kHz) │    │                        │  │
│  └─────────────┘    └──────────────────────────┘    └───────────┬────────────┘  │
│                                                                  │               │
│  ┌─────────────┐    ┌──────────────────────────┐                │               │
│  │  RECOVERED   │    │        RECEIVER           │                │               │
│  │   SIGNAL     │◀──│                          │◀───────────────┘               │
│  │             │    │  BPF (3rd ord, 6-14 kHz) │                                │
│  │  x̂(t) ≈ x(t)│    │         │                 │                                │
│  │             │    │  Notch Filter (1800 Hz)   │                                │
│  └─────────────┘    │         │                 │                                │
│                      │  Demodulation (×2cos)    │                                │
│                      │         │                 │                                │
│                      │  Recovery LPF (5th ord)  │                                │
│                      └──────────────────────────┘                                │
└─────────────────────────────────────────────────────────────────────────────────┘
```

### Signal Flow Summary

```
x(t) → [Resample 48kHz] → [Anti-Alias LPF] → [×cos(2πfct)] → Channel →
→ [BPF] → [Notch] → [×2cos(2πfct)] → [Recovery LPF] → x̂(t)
```

---

## ⚙ Key DSP Methodologies & MATLAB Implementation

### Step 1 — Message Signal Initialization & Analysis

The system supports two input modes: the default MATLAB `handel.mat` signal or a user-selected audio file (`.wav`, `.mp3`, `.flac`). Stereo inputs are automatically downmixed to mono.

**Resampling:** The original signal is resampled from its native sample rate to **48,000 Hz** using spline interpolation to satisfy the Nyquist criterion for the 10 kHz AM carrier:

```matlab
Fs_new = 48000;
t_new  = (0 : 1/Fs_new : t_old(end))';
x      = interp1(t_old, x_raw, t_new, 'spline');
```

**Bandwidth Estimation:** The signal's effective bandwidth is estimated by identifying all frequency components exceeding 1% of the peak spectral magnitude:

```matlab
threshold = 0.01 * max(mag_X_pos);
sig_idx   = find(mag_X_pos > threshold);
BW        = f_pos(sig_idx(end));
```

---

### Step 2 — Transmitter Design (Filtering & Modulation)

#### Anti-Alias Low-Pass Filter

A **4th-order analog Butterworth low-pass filter** with a cutoff frequency of **3,500 Hz** is designed using the **Bilinear Transformation** method with frequency pre-warping to compensate for the nonlinear frequency mapping inherent to the bilinear transform:

```matlab
% Pre-warping: Ω = tan(ω/2)
W_analog_pre_AA = tan((2*pi*f_cutoff_AA / Fs) / 2);

% Analog prototype → Digital filter via Bilinear Transform
[b_analog_AA, a_analog_AA] = butter(4, W_analog_pre_AA, 's');
[b_digital_AA, a_digital_AA] = bilinear(b_analog_AA, a_analog_AA, Fs_norm);
```

> **Design Note:** A normalized sampling frequency (`Fs_norm = 0.5`) is employed to circumvent numerical instability (`RCOND` warnings) that arises from the bilinear transformation at high cutoff-to-sample-rate ratios.

#### Amplitude Modulation (AM)

The filtered baseband signal is modulated onto a **10 kHz cosine carrier**, shifting the signal spectrum to the passband:

```matlab
fc      = 10000;                    % Carrier frequency
carrier = cos(2*pi*fc*t);          % Carrier signal
s_mod   = x_filtered .* carrier;   % AM modulation (DSB-SC)
```

A Nyquist assertion ensures sampling rate adequacy: `Fs ≥ 2(fc + f_cutoff) = 27,000 Hz`.

---

### Step 3 — Channel Simulation

The channel model introduces three distinct real-world impairments to stress-test the receiver's robustness:

| Impairment | Model | Parameters |
|------------|-------|------------|
| **Multipath Fading** | FIR channel with delayed echoes | `h = [1, 0,0,0,0,0, 0.5, 0,0,0,0,0, 0.2]` |
| **Single-Tone Interference** | Additive narrowband sinusoid | `0.5·cos(2π·1800·t)` at 1,800 Hz |
| **AWGN** | Additive White Gaussian Noise | SNR = **10 dB** (measured power) |

```matlab
% Multipath channel (3-tap with delays)
h_channel  = [1; zeros(5,1); 0.5; zeros(5,1); 0.2];
s_multipath = filter(h_channel, 1, s_mod);

% Single-tone interference at 1800 Hz
interference = 0.5 * cos(2*pi*1800*t);
s_interfere  = s_multipath + interference;

% Additive White Gaussian Noise
s_received = awgn(s_interfere, 10, 'measured');
```

---

### Step 4 — Receiver Design (Filtering & Demodulation)

The receiver implements a four-stage cascaded recovery chain:

#### 4.1 — Band-Pass Filter (BPF)

A **3rd-order Butterworth band-pass filter** (6 kHz – 14 kHz) isolates the modulated signal around the 10 kHz carrier, rejecting out-of-band noise and the 1,800 Hz interference:

```matlab
% Analog prototype LPF → BPF transformation via lp2bp
[b_lp_BPF, a_lp_BPF]         = butter(3, 1, 's');
[b_analog_BPF, a_analog_BPF] = lp2bp(b_lp_BPF, a_lp_BPF, W0_BPF, Bw_BPF);
[b_digital_BPF, a_digital_BPF] = bilinear(b_analog_BPF, a_analog_BPF, Fs_norm);
```

#### 4.2 — Notch Filter

A highly selective **2nd-order Butterworth notch (band-stop) filter** with an extremely narrow 20 Hz bandwidth centered at **1,800 Hz** surgically eliminates the single-tone interference:

```matlab
% Analog LPF → Band-Stop transformation via lp2bs
[b_analog_Notch, a_analog_Notch] = lp2bs(b_lp_notch, a_lp_notch, W0_notch, Bw_notch);
[b_digital_Notch, a_digital_Notch] = bilinear(b_analog_Notch, a_analog_Notch, Fs_norm);
```

#### 4.3 — Coherent Demodulation

The signal is coherently demodulated by multiplying with `2·cos(2πf_c·t)`, translating the passband signal back to baseband:

```matlab
r_demod = r_notch .* (2 * carrier);
```

#### 4.4 — Recovery Low-Pass Filter

A **5th-order Butterworth low-pass filter** (`f_cutoff = 3,500 Hz`) — sharper than the transmitter's anti-alias filter — extracts the recovered baseband signal and suppresses the double-frequency modulation artifact at 2f_c:

```matlab
[b_analog_Rec, a_analog_Rec] = butter(5, W_analog_pre_Rec, 's');
[b_digital_Rec, a_digital_Rec] = bilinear(b_analog_Rec, a_analog_Rec, Fs_norm);
r_recovered = filter(b_digital_Rec, a_digital_Rec, r_demod);
```

---

### Step 5 — Filter Analysis & Verification

#### 5.1 — Stability Analysis

All four digital filters are rigorously verified for **BIBO stability** by examining their Z-plane pole-zero plots. A filter is confirmed stable if and only if **all poles lie strictly inside the unit circle** (|p_i| < 1):

```matlab
poles = roots(a);
if all(abs(poles) < 1)
    fprintf(' [+] %s is STABLE.\n', name);
end
```

Each filter's **magnitude response**, **phase response**, and **pole-zero map** are plotted for visual inspection.

#### 5.2 — Convolution Theorem Verification

The fundamental **convolution theorem** is mathematically verified by comparing:

1. **Time-domain output:** `y_time = conv(x, h)` — direct linear convolution
2. **Frequency-domain output:** `y_freq = IFFT{ FFT{x} · FFT{h} }` — multiplication in the frequency domain

```matlab
N_fft  = length(x) + length(h_imp) - 1;         % Zero-padded length
y_time = conv(x, h_imp);                         % Time-domain convolution
y_freq = real(ifft(fft(x, N_fft) .* fft(h_imp, N_fft)));  % Freq-domain
max_err = max(abs(y_time - y_freq));              % Should be ≈ 0
```

A tolerance of `1×10⁻¹⁰` confirms numerical equivalence, validating:

$$\mathcal{F}\{x * h\} = \mathcal{F}\{x\} \cdot \mathcal{F}\{h\}$$

---

## 📊 Results & Visualizations

The simulation produces a comprehensive set of diagnostic plots organized by processing stage:

### Generated Figures

| Figure | Contents | Key Observations |
|--------|----------|------------------|
| **Step 1** | Message signal in time, discrete-time, and frequency domains | Baseband spectrum concentrated below ~3.5 kHz |
| **Step 2** | AM-modulated signal — time, discrete, and spectrum | Spectrum shifted to ±10 kHz (DSB-SC) |
| **Step 3** | Received signal after channel impairments | Visible spectral broadening + 1800 Hz interference spike |
| **Step 4** | Recovered vs. original signal overlay | Close waveform agreement after cascaded filtering |
| **Filter Analysis** ×4 | Magnitude response, phase response, and pole-zero plot | All poles inside unit circle → **STABLE** |
| **Convolution** | Time vs. frequency domain comparison + absolute error | Maximum error on the order of `10⁻¹⁵` |

### Key Verification Outcomes

```
 [+] Anti-Alias LPF    → STABLE  ✓
 [+] Receiver BPF      → STABLE  ✓
 [+] Notch Filter      → STABLE  ✓
 [+] Recovery LPF      → STABLE  ✓
 [+] Convolution Theorem Verification → PASSED  ✓
```

---

## 📁 Repository Structure

```
DSP Group 6/
│
├── 📄 README.md                            # This file
│
├── 📂 Code and Audio/
│   ├── 📜 digital_comm_system.m            # Main MATLAB simulation script
│   ├── 🎵 handel.wav                       # Default input audio signal
│   └── 🎵 recording.wav                    # Additional test audio recording
│
└── 📂 report/
    ├── 📄 DSP Report.pdf                   # Final project report (PDF)
    ├── 📄 DSP Report.docx                  # Final project report (DOCX)
    └── 🖼️ 5542318-Recovered.jpg            # Supplementary figure
```

---

## 🚀 Getting Started

### Prerequisites

- **MATLAB** R2020a or later (with the Signal Processing Toolbox)
- Audio file support requires the `audioread` function (built-in since R2012b)

### Running the Simulation

1. **Clone the repository:**
   ```bash
   git clone https://github.com/<your-username>/DSP-Group-6.git
   cd DSP-Group-6/Code\ and\ Audio
   ```

2. **Open MATLAB** and navigate to the `Code and Audio/` directory.

3. **Run the simulation:**
   ```matlab
   digital_comm_system
   ```

4. **Follow the interactive prompt:**
   - Press `n` (or Enter) to use the default `handel.mat` signal
   - Press `y` to select a custom `.wav`, `.mp3`, or `.flac` audio file

5. **Inspect the generated figures** for time/frequency domain analysis, filter responses, pole-zero plots, and convolution verification.

---

## 👥 Credits & Acknowledgments

<table>
  <tr>
    <th colspan="2" align="center">Prepared By</th>
  </tr>
  <tr>
    <td><strong>Kareem Mohammed</strong></td>
    <td>ID: 238253</td>
  </tr>
  <tr>
    <td><strong>Rawan Essam</strong></td>
    <td>ID: 235067</td>
  </tr>
  <tr>
    <th colspan="2" align="center">Supervised By</th>
  </tr>
  <tr>
    <td><strong>Assoc. Prof. Dr. Sameh Ghanem Salem</strong></td>
    <td>Course Instructor</td>
  </tr>
  <tr>
    <td><strong>Eng. Mohamed Tameem</strong></td>
    <td>Teaching Assistant</td>
  </tr>
</table>

<p align="center">
  <strong>The British University in Egypt (BUE)</strong><br/>
  Faculty of Engineering — Department of Electrical Engineering<br/>
  Course: Digital Signal Processing<br/>
  Academic Year 2025–2026
</p>

---

<p align="center">
  <em>⚡ Built with MATLAB — Engineered for precision, verified for stability.</em>
</p>
