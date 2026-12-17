function demo_run()
%DEMO_RUN  一键演示：语音信号分析 → 加噪 → 滤波 → 特效
%
%   用法：在命令窗口输入
%       demo_run
%
%   程序会自动完成下面这一整条处理链，并把图存到 fig\ 目录、
%   音频存到 out\ 目录、指标存到 out\report.txt：
%
%       读入语音 → ① 信号分析 → ② 加不同噪声 → ③ 设计滤波器并去噪
%                → ④ 三种干扰场景的 SNR 对比 → ⑤ 音频特效
%
%   这份脚本是"讲给别人听"用的：每一步都会在命令窗口打印关键指标。

clc; close all;
here = fileparts(mfilename('fullpath'));
cd(here);
if ~exist('fig','dir'), mkdir('fig'); end
if ~exist('out','dir'), mkdir('out'); end

fprintf('==================================================\n');
fprintf('  语音信号处理系统  演示程序\n');
fprintf('==================================================\n\n');

%% ================= 0. 读入语音 =================
wavFile = fullfile('data','speech_cn.wav');
if ~exist(wavFile,'file')
    error('找不到语音文件：%s', wavFile);
end
[x, fs] = audioread(wavFile);
if size(x,2) > 1, x = mean(x,2); end       % 演示统一用单声道
x = x / max(abs(x)) * 0.95;                 % 归一化，避免削波
fprintf('【0】读入 %s\n', wavFile);
fprintf('     采样率 %d Hz，时长 %.2f s，峰值 %.2f\n\n', fs, numel(x)/fs, max(abs(x)));

%% ================= 1. 信号分析 =================
t0 = tic;
S = analyze_signal(x, fs);
fprintf('【1】信号分析（耗时 %.2f s）\n', toc(t0));
fprintf('     帧数 %d（帧长 25 ms / 帧移 10 ms）\n', numel(S.frameT));
fprintf('     浊音帧 %d，基频中位数 %.1f Hz\n', sum(S.voiced), S.stats.f0Median);
fprintf('     共振峰 F1/F2/F3 = %.0f / %.0f / %.0f Hz\n', S.formants(1), S.formants(2), S.formants(3));
fprintf('     峰值 %.3f，有效值 %.3f，静音帧占比 %.0f%%\n\n', ...
        S.stats.peak, S.stats.rms, 100*S.stats.silenceRatio);

f1 = plot_analysis(S);                       % 六联分析图
exportgraphics(f1, fullfile('fig','01_信号分析.png'), 'Resolution', 150);
fprintf('     → 已保存 fig\\01_信号分析.png\n\n');

%% ================= 2. 加噪 =================
snrIn = 10;                                  % 目标信噪比 10 dB
[xn, nz] = add_noise(x, fs, 'white', snrIn, 2025);
fprintf('【2】加噪：白噪声，目标 %d dB，实测 %.2f dB（误差 %+.3f dB）\n', ...
        snrIn, nz.snrActual, nz.snrActual - snrIn);
audiowrite(fullfile('out','02_加噪.wav'), xn, fs);

f2 = figure('Color','w','Position',[60 60 1000 620]);
subplot(2,2,1); plot((0:numel(x)-1)/fs, x, 'Color',[0.3 0.5 0.8]); grid on;
title('干净语音 波形'); xlabel('时间/s'); ylim([-1 1]);
subplot(2,2,2); plot((0:numel(xn)-1)/fs, xn, 'Color',[0.8 0.4 0.3]); grid on;
title(sprintf('加噪语音（SNR=%.1f dB）', nz.snrActual)); xlabel('时间/s'); ylim([-1 1]);
[Px, Fx] = periodogram(x,  hamming(numel(x)), 4096, fs);
[Pn, ~ ] = periodogram(xn, hamming(numel(xn)), 4096, fs);
subplot(2,2,3); plot(Fx, 10*log10(Px+eps), 'Color',[0.3 0.5 0.8]); grid on;
title('干净语音 功率谱'); xlabel('频率/Hz'); ylabel('dB'); xlim([0 fs/2]);
subplot(2,2,4); plot(Fx, 10*log10(Pn+eps), 'Color',[0.8 0.4 0.3]); grid on;
title('加噪语音 功率谱'); xlabel('频率/Hz'); ylabel('dB'); xlim([0 fs/2]);
exportgraphics(f2, fullfile('fig','02_加噪对比.png'), 'Resolution', 150);
fprintf('     → 已保存 fig\\02_加噪对比.png、out\\02_加噪.wav\n\n');

%% ================= 3. 设计滤波器并去噪 =================
t0 = tic;
[b, a, F] = design_filter(fs, 'low', 4000, 6, 'butter', 'iir');
fprintf('【3】滤波器设计（耗时 %.2f s）\n', toc(t0));
fprintf('     类型：%s，%s，阶数 %d\n', F.method, F.type, F.order);
fprintf('     通带起伏 %.2f dB，阻带衰减 %.1f dB，最大群时延 %.2f ms，稳定=%d\n', ...
        F.rippleDb, F.stopDb, F.gdMaxMs, F.isStable);

f3 = plot_filter_response(b, a, fs, [], sprintf('低通 %d Hz / %d 阶', 4000, F.order));
exportgraphics(f3, fullfile('fig','03_滤波器特性.png'), 'Resolution', 150);

t0 = tic;
[y, fi] = apply_filter(xn, b, a, true, F);
fprintf('     滤波方式：%s，耗时 %.2f s\n', fi.mode, toc(t0));
[snrBef, snrAft, imp, mseVal] = measure_snr(x, xn, y);
fprintf('     SNR：%.2f dB → %.2f dB（改善 %+.2f dB），MSE = %.2e\n', ...
        snrBef, snrAft, imp, mseVal);
audiowrite(fullfile('out','03_滤波后.wav'), y, fs);

f4 = figure('Color','w','Position',[60 60 1000 620]);
subplot(2,2,1); plot((0:numel(xn)-1)/fs, xn, 'Color',[0.8 0.4 0.3]); grid on;
title('滤波前 波形'); xlabel('时间/s'); ylim([-1 1]);
subplot(2,2,2); plot((0:numel(y)-1)/fs, y, 'Color',[0.2 0.6 0.4]); grid on;
title('滤波后 波形'); xlabel('时间/s'); ylim([-1 1]);
[Py, ~] = periodogram(y, hamming(numel(y)), 4096, fs);
subplot(2,2,3); plot(Fx, 10*log10(Pn+eps), 'Color',[0.8 0.4 0.3]); grid on;
title('滤波前 功率谱'); xlabel('频率/Hz'); ylabel('dB'); xlim([0 fs/2]);
subplot(2,2,4); plot(Fx, 10*log10(Py+eps), 'Color',[0.2 0.6 0.4]); grid on;
title('滤波后 功率谱'); xlabel('频率/Hz'); ylabel('dB'); xlim([0 fs/2]);
exportgraphics(f4, fullfile('fig','04_滤波对比.png'), 'Resolution', 150);
fprintf('     → 已保存 fig\\03_滤波器特性.png、fig\\04_滤波对比.png、out\\03_滤波后.wav\n\n');

%% ================= 4. 三种干扰场景对比 =================
fprintf('【4】不同干扰场景下的滤波效果（同一段语音，目标 10 dB）\n');
fprintf('     %-22s %10s %10s %10s\n', '场景', '滤波前', '滤波后', '改善');
scenName = {}; scenImp = [];
% (a) 白噪声 + 低通
xv = add_noise(x, fs, 'white', 10, 11);
yv = apply_filter(xv, b, a, true, F);
[~, sOut, sImp] = measure_snr(x, xv, yv);
fprintf('     %-22s %9.2f dB %9.2f dB %+9.2f dB\n', '白噪声 + 低通 4 kHz', snrIn, sOut, sImp);
scenName{end+1} = '白噪声+低通'; scenImp(end+1) = sImp;
% (b) 工频干扰 + 50 Hz 陷波
xh = add_noise(x, fs, 'hum', 10, 12);
[bn, an] = iirnotch(50/(fs/2), 4/(fs/2));   % 50 Hz 处、-3 dB 带宽 4 Hz（归一化频率）
yh = filtfilt(bn, an, xh);
[~, sOut, sImp] = measure_snr(x, xh, yh);
fprintf('     %-22s %9.2f dB %9.2f dB %+9.2f dB\n', '工频干扰 + 50 Hz 陷波', snrIn, sOut, sImp);
scenName{end+1} = '工频+陷波'; scenImp(end+1) = sImp;
% (c) 高频噪声 + 低通
nh = randn(size(x));
nh = highpass(nh, 5000, fs);
nh = nh * sqrt(mean(x.^2)/mean(nh.^2)/10^(10/10));
xhf = x + nh;
yhf = apply_filter(xhf, b, a, true, F);
[~, sOut, sImp] = measure_snr(x, xhf, yhf);
fprintf('     %-22s %9.2f dB %9.2f dB %+9.2f dB\n', '5 kHz 以上噪声 + 低通', snrIn, sOut, sImp);
scenName{end+1} = '高频噪声+低通'; scenImp(end+1) = sImp;

f5 = figure('Color','w','Position',[80 120 760 420]);
bar(categorical(scenName), scenImp, 0.55, 'FaceColor', [0.30 0.55 0.75]);
grid on; ylabel('SNR 改善 / dB');
title('三种干扰场景下的滤波效果');
exportgraphics(f5, fullfile('fig','05_场景对比.png'), 'Resolution', 150);
fprintf('     → 已保存 fig\\05_场景对比.png\n\n');

%% ================= 5. 音频特效 =================
fprintf('【5】音频特效\n');
fx = {
    'reverb',  struct('t60',1.2,'wet',0.35),     '混响 T60=1.2s',   'reverb';
    'echo',    struct('delay',250,'fb',0.4),     '回声 250ms',      'echo';
    'pitch',   struct('semi',7),                 '变声 +7 半音',    'pitch_up';
    'pitch',   struct('semi',-7),                '变声 -7 半音',    'pitch_down';
    'eq',      struct('low',6,'mid',0,'high',-8),'均衡 低+6 高-8',  'eq';
    'distort', struct('drive',3),                '失真 drive=3',    'distort';
    };
for k = 1:size(fx,1)
    t0 = tic;
    [ye, ie] = apply_effect(x, fs, fx{k,1}, fx{k,2});
    fprintf('     %-22s %-26s 峰值 %.2f  耗时 %.2f s\n', fx{k,3}, ie.param, ie.peak, toc(t0));
    audiowrite(fullfile('out', sprintf('05_特效_%s.wav', fx{k,4})), ye, fs);
end

f6 = figure('Color','w','Position',[60 60 1050 620]);
tm = (0:numel(x)-1)/fs;
subplot(2,2,1); plot(tm, x, 'Color',[0.3 0.5 0.8]); grid on; xlim([0 4]);
title('原始语音（前 4 s）'); xlabel('时间/s');
[yR, ~] = apply_effect(x, fs, 'reverb', struct('t60',1.2,'wet',0.45));
subplot(2,2,2); plot(tm, yR, 'Color',[0.6 0.3 0.7]); grid on; xlim([0 4]);
title('混响后（尾音拖长）'); xlabel('时间/s');
[yP, ~] = apply_effect(x, fs, 'pitch', struct('semi',7));
subplot(2,2,3); plot(tm, yP, 'Color',[0.85 0.5 0.2]); grid on; xlim([0 4]);
title('变声 +7 半音（频率抬高）'); xlabel('时间/s');
[yD, ~] = apply_effect(x, fs, 'distort', struct('drive',3));
subplot(2,2,4); plot(tm, yD, 'Color',[0.8 0.3 0.3]); grid on; xlim([0 4]);
title('失真（波形被削顶）'); xlabel('时间/s');
exportgraphics(f6, fullfile('fig','06_特效对比.png'), 'Resolution', 150);
fprintf('     → 已保存 fig\\06_特效对比.png、out\\05_特效_*.wav\n\n');

%% ================= 6. 汇总 =================
fid = fopen(fullfile('out','report.txt'), 'w', 'n', 'UTF-8');
fprintf(fid, '语音信号处理系统  实验记录\n');
fprintf(fid, '生成时间：%s\n\n', datestr(now));
fprintf(fid, '输入文件：%s\n', wavFile);
fprintf(fid, '采样率：%d Hz，时长：%.2f s\n\n', fs, numel(x)/fs);
fprintf(fid, '[信号分析]\n');
fprintf(fid, '  帧长 25 ms，帧移 10 ms，共 %d 帧\n', numel(S.frameT));
fprintf(fid, '  基频中位数 %.1f Hz（浊音帧 %d）\n', S.stats.f0Median, sum(S.voiced));
fprintf(fid, '  共振峰 F1=%.0f Hz, F2=%.0f Hz, F3=%.0f Hz\n\n', S.formants(1), S.formants(2), S.formants(3));
fprintf(fid, '[加噪]\n  白噪声，目标 %.1f dB，实测 %.2f dB\n\n', snrIn, nz.snrActual);
fprintf(fid, '[滤波]\n  %s，阶数 %d，通带起伏 %.2f dB，阻带衰减 %.1f dB\n', ...
        F.method, F.order, F.rippleDb, F.stopDb);
fprintf(fid, '  SNR %.2f → %.2f dB（%+.2f dB）\n\n', snrBef, snrAft, imp);
fprintf(fid, '[场景对比]\n');
for k = 1:numel(scenName)
    fprintf(fid, '  %-16s %+.2f dB\n', scenName{k}, scenImp(k));
end
fclose(fid);

fprintf('==================================================\n');
fprintf('  演示完成！图在 fig\\ 下，音频在 out\\ 下\n');
fprintf('  汇总报告：out\\report.txt\n');
fprintf('==================================================\n');
end
