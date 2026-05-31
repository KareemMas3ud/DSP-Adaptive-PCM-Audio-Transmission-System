% Digital Communication System Simulation
% Complete implementation according to project requirements.
clear; clc; close all;

%% ====================================================================
%%  MASTER HEADER
%% ====================================================================
fprintf('\n');
fprintf(' ╔══════════════════════════════════════════════════════════════╗\n');
fprintf(' ║        DIGITAL SIGNAL PROCESSING — MATLAB PROJECT          ║\n');
fprintf(' ╠══════════════════════════════════════════════════════════════╣\n');
fprintf(' ║  Project : Digital Communication System Simulation         ║\n');
fprintf(' ║  Course  : Digital Signal Processing                       ║\n');
fprintf(' ╠══════════════════════════════════════════════════════════════╣\n');
fprintf(' ║  Supervised By:                                            ║\n');
fprintf(' ║    -> Assoc. Prof. Dr. Sameh Ghanem Salem                  ║\n');
fprintf(' ║    -> Eng. Mohamed Tameem                                  ║\n');
fprintf(' ╠══════════════════════════════════════════════════════════════╣\n');
fprintf(' ║  Prepared By:                                              ║\n');
fprintf(' ║    -> Kareem Mohamed  (238253)                             ║\n');
fprintf(' ║    -> Rawan Essam     (235067)                             ║\n');
fprintf(' ╚══════════════════════════════════════════════════════════════╝\n');
fprintf('\n');

%% Step 1: Message Signal Initialization & Analysis
fprintf(' ══════════════════════════════════════════════════════════════\n');
fprintf(' [STEP 1] Message Signal Initialization & Analysis\n');
fprintf(' ══════════════════════════════════════════════════════════════\n\n');

% Ask the user whether they want to load a custom audio file
choice = input(' [?] Do you want to select a custom audio file? (y/n) [default: n]: ', 's');

if strcmpi(choice, 'y')
    % User chose YES -> open file selector
    fprintf(' [+] Opening File Selector...\n');
    [fileName, filePath] = uigetfile( ...
        {'*.wav;*.mp3;*.flac', 'Audio Files (*.wav, *.mp3, *.flac)'}, ...
        'Select an audio file');

    if isequal(fileName, 0)
        % User cancelled the dialog -> fall back to handel
        fprintf(' [!] File dialog cancelled.\n');
        fprintf(' [+] Loading default handel.mat signal...\n');
        load handel.mat;
        x_raw = y(:);
        Fs_orig = Fs;
        fprintf(' [+] Loaded: handel.mat  ->  Fs = %d Hz\n\n', Fs_orig);
    else
        % User selected a valid file
        fullFile = fullfile(filePath, fileName);
        [x_raw, Fs_orig] = audioread(fullFile);

        % Convert to mono if multi-channel (e.g., stereo)
        if size(x_raw, 2) > 1
            x_raw = mean(x_raw, 2);
            fprintf(' [+] Stereo detected -> converted to mono.\n');
        end

        x_raw = x_raw(:);
        fprintf(' [+] Loaded: %s\n', fileName);
        fprintf('     -> Fs = %d Hz | Duration = %.2f s | Samples = %d\n\n', ...
                Fs_orig, length(x_raw)/Fs_orig, length(x_raw));
    end
else
    % User chose NO / pressed Enter / typed anything else
    fprintf(' [+] Loading default handel.mat signal...\n');
    load handel.mat;
    x_raw = y(:);
    Fs_orig = Fs;
    fprintf(' [+] Loaded: handel.mat  ->  Fs = %d Hz\n\n', Fs_orig);
end

Fs = Fs_orig; % Set working Fs (will be overwritten by Fs_new below)

% Resample to higher frequency to accommodate modulation carrier
Fs_new = 48000;
t_old = (0:length(x_raw)-1)' / Fs;
t_new = (0:1/Fs_new:t_old(end))';
x = interp1(t_old, x_raw, t_new, 'spline');
Fs = Fs_new; % Update Fs for the entire system
N = length(x);
t = t_new;

% Calculate Frequency Spectrum
f_axis = linspace(-Fs/2, Fs/2, N)';
X_fft = fftshift(fft(x)) / N;

% ---- Discrete-time window parameters (reused across all figures) ----
stem_start = 501;                          % Starting sample index for stem
stem_len   = 100;                          % Number of samples to display
stem_end   = stem_start + stem_len - 1;    % Ending sample index
n_stem     = stem_start:stem_end;          % Sample index vector

% Step 1 Plots
figure('Name', 'Step 1: Message Signal');
subplot(3,1,1);
plot(t, x);
title('Continuous-Time Message Signal x(t)');
xlabel('Time (s)'); ylabel('Amplitude');
legend('x(t)');

subplot(3,1,2);
stem(n_stem, x(stem_start:stem_end), 'filled', 'MarkerSize', 3);
title(sprintf('Discrete-Time Message Signal x[n]  (samples %d–%d)', stem_start, stem_end));
xlabel('Samples (n)'); ylabel('Amplitude');
legend('x[n]');

subplot(3,1,3);
plot(f_axis, abs(X_fft));
title('Frequency Spectrum of Message Signal');
xlabel('Frequency (Hz)'); ylabel('Magnitude');
xlim([-5000 5000]); % Zoom to baseband

% Bandwidth Estimation (Freqs above 1% of peak)
half_idx = floor(N/2) + 1;
mag_X_pos = abs(X_fft(half_idx:end));
f_pos = f_axis(half_idx:end);
threshold = 0.01 * max(mag_X_pos);
sig_idx = find(mag_X_pos > threshold);
BW = f_pos(sig_idx(end));
fprintf(' [+] Estimated Bandwidth: %.2f Hz\n\n', BW);

%% Step 2: Transmitter (Filtering & Modulation)
fprintf(' ══════════════════════════════════════════════════════════════\n');
fprintf(' [STEP 2] Transmitter (Filtering & Modulation)\n');
fprintf(' ══════════════════════════════════════════════════════════════\n\n');

% Fs_norm is used to bypass numeric instability (RCOND) in bilinear
% transformation at high cutoff frequencies by keeping coefficients small.
Fs_norm = 0.5;

% 1. Anti-Alias Filter: Analog Prototype -> Bilinear Transform
f_cutoff_AA = 3500; % Based on handel bandwidth
% Pre-warping formula: Omega = tan(omega / 2) because Fs_norm = 0.5
W_analog_pre_AA = tan((2*pi*f_cutoff_AA / Fs) / 2);

[b_analog_AA, a_analog_AA] = butter(4, W_analog_pre_AA, 's'); % 4th order LPF
[b_digital_AA, a_digital_AA] = bilinear(b_analog_AA, a_analog_AA, Fs_norm);
x_filtered = filter(b_digital_AA, a_digital_AA, x);

% 2. Modulation
fc = 10000; % Carrier freq
assert(Fs >= 2*(fc + f_cutoff_AA), 'Nyquist criterion failed');
carrier = cos(2*pi*fc*t);
s_mod = x_filtered .* carrier;

S_fft = fftshift(fft(s_mod)) / N;

% Step 2 Plots
figure('Name', 'Step 2: Transmitter');
subplot(3,1,1);
plot(t, s_mod);
title('Continuous-Time Modulated Signal s(t)');
xlabel('Time (s)'); ylabel('Amplitude');
legend('s(t)');

subplot(3,1,2);
stem(n_stem, s_mod(stem_start:stem_end), 'filled', 'MarkerSize', 3);
title(sprintf('Discrete-Time Modulated Signal s[n]  (samples %d–%d)', stem_start, stem_end));
xlabel('Samples (n)'); ylabel('Amplitude');
legend('s[n]');

subplot(3,1,3);
plot(f_axis, abs(S_fft));
title('Frequency Spectrum of Modulated Signal');
xlabel('Frequency (Hz)'); ylabel('Magnitude');
xlim([-15000 15000]);

%% Step 3: Channel Simulation
fprintf(' ══════════════════════════════════════════════════════════════\n');
fprintf(' [STEP 3] Channel Simulation\n');
fprintf(' ══════════════════════════════════════════════════════════════\n\n');

% 1. Multipath Error
h_channel = [1; zeros(5,1); 0.5; zeros(5,1); 0.2]; % Channel with echoes
s_multipath = filter(h_channel, 1, s_mod);

% 2. Single-Tone Interference
f_int = 1800;
interference = 0.5 * cos(2*pi*f_int*t);
s_interfere = s_multipath + interference;

% 3. AWGN Noise (10 dB SNR)
s_received = awgn(s_interfere, 10, 'measured');

R_fft = fftshift(fft(s_received)) / N;

% Step 3 Plots
figure('Name', 'Step 3: Received Signal');
subplot(3,1,1);
plot(t, s_received);
title('Continuous-Time Received Signal r(t)  (Multipath + Noise + Int.)');
xlabel('Time (s)'); ylabel('Amplitude');
legend('r(t)');

subplot(3,1,2);
stem(n_stem, s_received(stem_start:stem_end), 'filled', 'MarkerSize', 3);
title(sprintf('Discrete-Time Received Signal r[n]  (samples %d–%d)', stem_start, stem_end));
xlabel('Samples (n)'); ylabel('Amplitude');
legend('r[n]');

subplot(3,1,3);
plot(f_axis, abs(R_fft));
title('Frequency Spectrum of Received Signal');
xlabel('Frequency (Hz)'); ylabel('Magnitude');
xlim([-15000 15000]);

%% Step 4: Receiver (Filtering & Demodulation)
fprintf(' ══════════════════════════════════════════════════════════════\n');
fprintf(' [STEP 4] Receiver (Filtering & Demodulation)\n');
fprintf(' ══════════════════════════════════════════════════════════════\n\n');

% 1. Band-Pass Filter (Isolating around 10kHz carrier)
f_low_BPF = 6000;
f_high_BPF = 14000;
W_ana_low_BPF = tan((2*pi*f_low_BPF / Fs) / 2);
W_ana_high_BPF = tan((2*pi*f_high_BPF / Fs) / 2);
W0_BPF = sqrt(W_ana_low_BPF * W_ana_high_BPF);
Bw_BPF = W_ana_high_BPF - W_ana_low_BPF;

[b_lp_BPF, a_lp_BPF] = butter(3, 1, 's');
[b_analog_BPF, a_analog_BPF] = lp2bp(b_lp_BPF, a_lp_BPF, W0_BPF, Bw_BPF);
[b_digital_BPF, a_digital_BPF] = bilinear(b_analog_BPF, a_analog_BPF, Fs_norm);
r_bpf = filter(b_digital_BPF, a_digital_BPF, s_received);

% 2. Notch Filter (For 1800 Hz)
f_notch_low = f_int - 10;  % 20 Hz bandwidth total
f_notch_high = f_int + 10;
W_ana_low_notch = tan((2*pi*f_notch_low / Fs) / 2);
W_ana_high_notch = tan((2*pi*f_notch_high / Fs) / 2);
W0_notch = sqrt(W_ana_low_notch * W_ana_high_notch);
Bw_notch = W_ana_high_notch - W_ana_low_notch;

[b_lp_notch, a_lp_notch] = butter(2, 1, 's');
[b_analog_Notch, a_analog_Notch] = lp2bs(b_lp_notch, a_lp_notch, W0_notch, Bw_notch);
[b_digital_Notch, a_digital_Notch] = bilinear(b_analog_Notch, a_analog_Notch, Fs_norm);
r_notch = filter(b_digital_Notch, a_digital_Notch, r_bpf);

% 3. Demodulation
r_demod = r_notch .* (2 * carrier);

% 4. Recovery Low-Pass Filter
W_analog_pre_Rec = tan((2*pi*f_cutoff_AA / Fs) / 2);
[b_analog_Rec, a_analog_Rec] = butter(5, W_analog_pre_Rec, 's'); % Sharper filter
[b_digital_Rec, a_digital_Rec] = bilinear(b_analog_Rec, a_analog_Rec, Fs_norm);
r_recovered = filter(b_digital_Rec, a_digital_Rec, r_demod);

R_rec_fft = fftshift(fft(r_recovered)) / N;

% --- Choose a zoomed window for the Step 4 stem plots ---
% Use the same time range as the continuous overlay [1.0, 1.02] s
t_zoom_start = 1.0;
t_zoom_end   = 1.02;
[~, idx_zoom_start] = min(abs(t - t_zoom_start));
% Pick ~100 discrete samples starting from the zoom region
stem4_start = idx_zoom_start;
stem4_end   = stem4_start + stem_len - 1;
n_stem4     = stem4_start:stem4_end;

% Step 4 Plots
figure('Name', 'Step 4: Recovered Signal');
subplot(3,1,1);
plot(t, r_recovered, t, x_filtered, '--');
xlim([1.0 1.02]); % Zoom for detail
legend('Recovered Signal', 'Original Filtered Signal');
title('Continuous-Time: Recovered vs Original Filtered Signal');
xlabel('Time (s)'); ylabel('Amplitude');

subplot(3,1,2);
stem(n_stem4, r_recovered(stem4_start:stem4_end), 'filled', 'MarkerSize', 3); hold on;
stem(n_stem4, x_filtered(stem4_start:stem4_end), 'filled', 'MarkerSize', 3); hold off;
title(sprintf('Discrete-Time: Recovered vs Original  (samples %d–%d)', stem4_start, stem4_end));
xlabel('Samples (n)'); ylabel('Amplitude');
legend('Recovered r[n]', 'Original x_{filt}[n]');

subplot(3,1,3);
plot(f_axis, abs(R_rec_fft));
title('Frequency Spectrum of Recovered Signal');
xlabel('Frequency (Hz)'); ylabel('Magnitude');
xlim([-5000 5000]);

%% Step 5: Filter Analysis & Verification
fprintf(' ══════════════════════════════════════════════════════════════\n');
fprintf(' [STEP 5] Filter Analysis & Verification\n');
fprintf(' ══════════════════════════════════════════════════════════════\n\n');

filters = { ...
    'Anti-Alias LPF', b_digital_AA, a_digital_AA; ...
    'Receiver BPF', b_digital_BPF, a_digital_BPF; ...
    'Notch Filter', b_digital_Notch, a_digital_Notch; ...
    'Recovery LPF', b_digital_Rec, a_digital_Rec ...
};

for i = 1:size(filters, 1)
    name = filters{i, 1}; b = filters{i, 2}; a = filters{i, 3};
    figure('Name', ['Filter Analysis: ' name]);

    [H, W] = freqz(b, a, 1024, Fs);
    subplot(2,2,1); plot(W, 20*log10(abs(H)+eps));
    title([name ' Magnitude']); xlabel('Frequency (Hz)'); ylabel('Magnitude (dB)'); grid on;

    subplot(2,2,2); plot(W, angle(H));
    title([name ' Phase']); xlabel('Frequency (Hz)'); ylabel('Phase (rad)'); grid on;

    subplot(2,2,[3 4]); zplane(b, a);
    title([name ' Pole-Zero Plot']);

    % Stability test
    poles = roots(a);
    if all(abs(poles) < 1)
        fprintf(' [+] Check: %s is STABLE.\n', name);
    else
        fprintf(' [!] Check: %s is UNSTABLE!\n', name);
    end
end

% Convolution Verification
fprintf('\n ══════════════════════════════════════════════════════════════\n');
fprintf(' [STEP 5b] Convolution Verification (Anti-Alias Filter)\n');
fprintf(' ══════════════════════════════════════════════════════════════\n\n');

% 1. Extract the impulse response of the Anti-Alias filter
h_imp = impz(b_digital_AA, a_digital_AA, 500);
fprintf(' [+] Impulse response length: %d samples\n', length(h_imp));

% 2. Zero-pad FFT length to avoid circular wrap-around
N_fft = length(x) + length(h_imp) - 1;
fprintf(' [+] FFT length (zero-padded): %d\n', N_fft);

% 3. Time-domain output via linear convolution
y_time = conv(x, h_imp);

% 4. Frequency-domain output via multiplication in freq domain
y_freq = real(ifft(fft(x, N_fft) .* fft(h_imp, N_fft)));

% 5. Calculate maximum error
max_err = max(abs(y_time - y_freq));
fprintf(' [+] Max absolute diff: %e\n', max_err);
if max_err < 1e-10
    fprintf(' [+] Convolution Property Verification PASSED.\n');
else
    fprintf(' [!] Convolution Property Verification FAILED.\n');
end

% 6. Plot comparison — continuous + discrete
t_conv = (0:length(y_time)-1)' / Fs;

% Stem window for convolution signal (pick from the zoomed region)
[~, idx_conv_start] = min(abs(t_conv - 1.0));
stemC_start = idx_conv_start;
stemC_end   = stemC_start + stem_len - 1;
n_stemC     = stemC_start:stemC_end;

figure('Name', 'Convolution Verification');
subplot(3,1,1);
plot(t_conv, y_time, 'b', 'LineWidth', 1.5); hold on;
plot(t_conv, y_freq, 'r--', 'LineWidth', 1.5); hold off;
xlim([1.0 1.02]);
legend('conv() Time-domain output', 'IFFT(X \times H) Freq-domain output');
title('Continuous-Time: Convolution Verification Comparison');
xlabel('Time (s)'); ylabel('Amplitude');

subplot(3,1,2);
stem(n_stemC, y_time(stemC_start:stemC_end), 'b', 'filled', 'MarkerSize', 3); hold on;
stem(n_stemC, y_freq(stemC_start:stemC_end), 'r', 'filled', 'MarkerSize', 3); hold off;
title(sprintf('Discrete-Time: Convolution Verification  (samples %d–%d)', stemC_start, stemC_end));
xlabel('Samples (n)'); ylabel('Amplitude');
legend('conv() y_{time}[n]', 'IFFT y_{freq}[n]');

subplot(3,1,3);
plot(n_stemC, abs(y_time(stemC_start:stemC_end) - y_freq(stemC_start:stemC_end)), 'r', 'LineWidth', 1.5);
title('Absolute Error Between Time-Domain and Freq-Domain Convolution');
xlabel('Samples (n)'); ylabel('|Error|');

fprintf('\n ╔══════════════════════════════════════════════════════════════╗\n');
fprintf(' ║              SIMULATION COMPLETED SUCCESSFULLY              ║\n');
fprintf(' ╚══════════════════════════════════════════════════════════════╝\n');
