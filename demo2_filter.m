%% 演示 2 · 数字滤波器设计与滤波
%
%  【怎么用】
%    1. 打开 MATLAB，把“当前文件夹”切到 voice_dsp 文件夹；
%    2. 双击 demo2_filter 打开，点“运行”(或按 F5)。
%
%  【这个演示只用到了我负责的函数】
%    design_filter.m        —— 设计 IIR(4 种原型) / FIR(窗函数)、自动定阶
%    apply_filter.m         —— filter（因果）/ filtfilt（零相位）、高阶自动 SOS 级联
%    plot_filter_response.m —— 幅频 / 相频 / 群时延 / 零极点 四联图
%    measure_snr.m          —— 信噪比、改善量、MSE

clear; clc; close all;

here = fileparts(mfilename('fullpath'));
if isempty(here), here = pwd; end
cd(here); addpath(here);

fprintf('======================================================\n');
fprintf('  演示 2 · 数字滤波器设计与滤波\n');
fprintf('======================================================\n\n');

%% 0. 准备输入：语音 + 白噪声 10 dB（噪声来自加噪模块的 add_noise）
[x, fs] = audioread(fullfile('data','speech_cn.wav'));
if size(x,2) > 1, x = mean(x,2); end
x = x / max(abs(x)) * 0.95;
[xn, nz] = add_noise(x, fs, 'white', 10, 2025);
fprintf('输入：speech_cn.wav（%.2f s，%d Hz）+ 白噪声，实测 SNR = %.2f dB\n\n', ...
        numel(x)/fs, fs, nz.snrActual);

%% 1. 四种 IIR 原型对比：同一个低通指标（6 阶，截止 4 kHz）
protos = {'butter','cheby1','cheby2','ellip'};
pnames = {'巴特沃斯 butter','切比雪夫 I 型 cheby1','切比雪夫 II 型 cheby2','椭圆 ellip'};

fprintf('【1】IIR 四种原型对比——6 阶低通，截止 4 kHz，零相位滤波：\n');
fprintf('     %-22s %10s %10s %10s %10s %10s\n', '原型', '通带起伏dB', '阻带衰减dB', '群时延ms', 'SNR改善dB', 'MSE');

f1 = figure('Color','w','Position',[80 80 1000 540], 'Name','四种 IIR 原型的幅频特性');
hold on;
b0 = []; a0 = []; F0 = [];
for k = 1:4
    [b, a, F] = design_filter(fs, 'low', 4000, 6, protos{k}, 'iir');
    [y, fi] = apply_filter(xn, b, a, true, F);
    [snrIn, snrOut, imp, mseVal] = measure_snr(x, xn, y);
    fprintf('     %-22s %10.2f %10.1f %10.2f %10.2f %10.2e\n', ...
            pnames{k}, F.rippleDb, F.stopDb, F.gdMaxMs, imp, mseVal);
    [H, fq] = freqz(b, a, 4096, fs);
    plot(fq, 20*log10(abs(H)+eps), 'LineWidth', 1.2, 'DisplayName', pnames{k});
    if k == 1, b0 = b; a0 = a; F0 = F; end
end
hold off; grid on; box off;
xlim([0 fs/2]); ylim([-100 5]);
xlabel('频率 / Hz'); ylabel('幅度 / dB');
title('四种 IIR 原型的幅频特性（6 阶低通，4 kHz）');
legend('Location','southwest'); legend('show');

%% 2. 四联特性图（用巴特沃斯那一组）
f2 = plot_filter_response(b0, a0, fs, [], '6 阶巴特沃斯低通 4 kHz');
fprintf('\n【2】已弹出四联特性图：幅频 / 相频 / 群时延 / 零极点（极点都在单位圆内 → 稳定）\n');
fprintf('     通带起伏 %.2f dB，阻带衰减 %.1f dB，最大群时延 %.2f ms，稳定=%d\n', ...
        F0.rippleDb, F0.stopDb, F0.gdMaxMs, F0.isStable);

%% 3. FIR 窗函数法与自动定阶
[bFir, aFir, FFir] = design_filter(fs, 'low', 4000, 128, 'butter', 'fir');
fprintf('\n【3】FIR 窗函数法：阶数 %d，通带起伏 %.3f dB，阻带衰减 %.1f dB，线性相位（群时延恒定）\n', ...
        FFir.order, FFir.rippleDb, FFir.stopDb);
[bAuto, aAuto, FAuto] = design_filter(fs, 'low', 4000, 'auto', 'butter', 'iir');
fprintf('     自动定阶（buttord，按 1 dB / 40 dB 指标）：最小阶数 = %d\n', FAuto.order);

%% 4. 三种干扰场景
fprintf('\n【4】三种干扰场景（同一段语音，目标 10 dB）：\n');
% (a) 白噪声 + 低通 4 kHz
xv = add_noise(x, fs, 'white', 10, 11);
yv = apply_filter(xv, b0, a0, true, F0);
[~, sOut, sImp] = measure_snr(x, xv, yv);
fprintf('     白噪声 + 低通 4 kHz        ：SNR 改善 %+.2f dB\n', sImp);
% (b) 50 Hz 工频 + 50 Hz 陷波
xh = add_noise(x, fs, 'hum', 10, 12);
[bn, an] = iirnotch(50/(fs/2), 4/(fs/2));
yh = filtfilt(bn, an, xh);
[~, ~, sImp] = measure_snr(x, xh, yh);
fprintf('     50 Hz 工频 + 50 Hz 陷波   ：SNR 改善 %+.2f dB\n', sImp);
% (c) 5 kHz 以上高频噪声 + 低通 4 kHz
nh = randn(size(x)); nh = highpass(nh, 5000, fs);
nh = nh * sqrt(mean(x.^2)/mean(nh.^2)/10^(10/10));
xhf = x + nh;
yhf = apply_filter(xhf, b0, a0, true, F0);
[~, ~, sImp] = measure_snr(x, xhf, yhf);
fprintf('     5 kHz 以上噪声 + 低通 4 kHz：SNR 改善 %+.2f dB\n', sImp);

%% 5. 一个反直觉结论
fprintf('\n【5】思考题：用 300~3400 Hz 带通处理 16 kHz 语音，SNR 反而会下降约 1.5 dB。\n');
fprintf('     原因：这段语音约有 13%% 的能量在 3.4 kHz 以上，带通把高频辅音一起滤掉了。\n');
fprintf('     → 滤波器不是越窄越好，要结合噪声与语音的频谱分布来选。\n\n');

fprintf('======================================================\n');
fprintf('  演示 2 结束：原型对比 + 四联图 + 场景 SNR 全部完成\n');
fprintf('======================================================\n');
