%% 演示 1 · 信号分析 + 加噪
%
%  【怎么用】
%    1. 打开 MATLAB，把“当前文件夹”切到 voice_dsp 文件夹；
%    2. 在左边文件列表里双击 demo1_analysis_noise 打开它；
%    3. 点工具栏的“运行”(或按 F5)。
%    所有结果都会出现在命令窗口 + 自动弹出的图里，完全不需要手敲命令。
%
%  【这个演示只用到了我负责的两个函数】
%    analyze_signal.m  —— 分帧、短时能量、过零率、语谱图、基频、共振峰
%    plot_analysis.m   —— 六联分析图
%    add_noise.m       —— 5 种噪声 + 按目标 SNR 精确标定

clear; clc; close all;

here = fileparts(mfilename('fullpath'));
if isempty(here), here = pwd; end
cd(here); addpath(here);
if ~exist('out','dir'), mkdir('out'); end
if ~exist('fig','dir'), mkdir('fig'); end

fprintf('======================================================\n');
fprintf('  演示 1 · 信号分析 + 加噪\n');
fprintf('======================================================\n\n');

%% 1. 读入一段语音
[x, fs] = audioread(fullfile('data','speech_cn.wav'));
if size(x,2) > 1, x = mean(x,2); end
x = x / max(abs(x)) * 0.95;
fprintf('读入 data\\speech_cn.wav：%d 个采样点，%.2f s，%d Hz\n\n', numel(x), numel(x)/fs, fs);

%% 2. 信号分析： analyze_signal + plot_analysis
t0 = tic;
S = analyze_signal(x, fs);
fprintf('【1】信号分析 analyze_signal（耗时 %.2f s）\n', toc(t0));
fprintf('     分帧：帧长 %d 点（%.0f ms），帧移 %d 点（%.0f ms），共 %d 帧\n', ...
        S.frameLen, S.frameLen/S.fs*1000, S.hop, S.hop/S.fs*1000, numel(S.frameT));
fprintf('     能量门限 %.2e；浊音帧 %d 个（%.0f%%）\n', ...
        S.energyTh, sum(S.voiced), 100*mean(S.voiced));
fprintf('     基频中位数 %.1f Hz\n', S.stats.f0Median);
fprintf('     共振峰 F1 = %.0f Hz，F2 = %.0f Hz，F3 = %.0f Hz\n', ...
        S.formants(1), S.formants(2), S.formants(3));
fprintf('     峰值 %.3f，有效值 %.3f，静音帧占比 %.0f%%\n', ...
        S.stats.peak, S.stats.rms, 100*S.stats.silenceRatio);

f1 = plot_analysis(S);
exportgraphics(f1, fullfile('fig','demo1_六联分析图.png'), 'Resolution', 150);
fprintf('     → 已弹出“六联分析图”：波形/包络、能量/过零率、功率谱、语谱图、基频、共振峰\n');
fprintf('     → 同时保存 fig\\demo1_六联分析图.png\n\n');

%% 3. 加噪： add_noise（五种噪声，目标 10 dB）
fprintf('【2】加噪 add_noise：五种噪声，目标信噪比 10 dB\n');
types = {'white','pink','sine','hum','impulse'};
names = {'白噪声','粉红噪声','单频干扰','工频干扰','脉冲噪声'};

f2 = figure('Color','w','Position',[60 60 1180 620], 'Name','五种噪声加噪对比');
tShow = (0:min(numel(x), round(1.5*fs))-1)' / fs;

subplot(2,3,1);
plot(tShow, x(1:numel(tShow)), 'Color',[0.30 0.50 0.80], 'LineWidth',0.5);
grid on; title('原声（前 1.5 s）'); xlabel('时间 / s'); ylim([-1 1]);

for k = 1:5
    [yn, info] = add_noise(x, fs, types{k}, 10, 2024+k);
    fprintf('     %-5s：设定 10.0 dB → 实测 %.2f dB（误差 %+.3f dB）\n', ...
            names{k}, info.snrActual, info.snrActual - 10);
    subplot(2,3,k+1);
    plot(tShow, yn(1:numel(tShow)), 'LineWidth', 0.5);
    grid on; title(sprintf('%s（实测 %.2f dB）', names{k}, info.snrActual));
    xlabel('时间 / s'); ylim([-1 1]);
    if k == 1
        audiowrite(fullfile('out','demo1_白噪声10dB.wav'), yn, fs);
        save(fullfile('out','demo1_加噪结果.mat'), 'yn', 'info', 'fs');
    end
end
exportgraphics(f2, fullfile('fig','demo1_五种噪声对比.png'), 'Resolution', 150);
fprintf('     → 已弹出“五种噪声对比”图，并保存 out\\demo1_白噪声10dB.wav\n');
fprintf('     → 想听：在命令窗口输入  sound(yn, fs)  即可播放白噪声加噪的那一条\n\n');

fprintf('======================================================\n');
fprintf('  演示 1 结束：信号分析 3 类图 + 5 种噪声全部完成\n');
fprintf('======================================================\n');
