%% 演示 3c · 八种音频特效的频域波形
%
%  【背景】"特效这块是不是也要频域波形"——之前的 06 / demo3 图只有时域波形。
%    项目里其实一直有频域图：analyze_signal 的"长时平均功率谱"和"语谱图"、demo_run 的
%    02/04 功率谱对比、GUI 的「频谱对比」面板。唯独特效的静态对比图缺一张频域图，这里补上。
%
%  【做法】用 periodogram 算功率谱（dB），每个子图画：
%       灰色虚线 = 原声频谱
%       彩色实线 = 对应特效处理后的频谱
%    子图布局 3×3：第 1 格是原声，后 8 格是 8 种特效。
%    声像（pan）输出双声道，画频谱时取两声道平均。
%    命令窗口打印每种特效的"谱质心"（频率重心），量化看频率分布往哪移。
%
%  【怎么用】双击打开 → 按 F5；或命令窗口输入 demo3c_effect_spectrum
%  【产物】fig\08_特效频谱全览.png

clear; clc; close all;

here = fileparts(mfilename('fullpath'));
if isempty(here), here = pwd; end
cd(here); addpath(here);
if ~exist('fig','dir'), mkdir('fig'); end

fprintf('======================================================\n');
fprintf('  演示 3c · 八种音频特效的频域波形\n');
fprintf('======================================================\n\n');

[x, fs] = audioread(fullfile('data','speech_cn.wav'));
if size(x,2) > 1, x = mean(x,2); end
x = x / max(abs(x)) * 0.95;
n = numel(x);
win = hamming(n);
nfft = 4096;

[P0, F] = periodogram(x, win, nfft, fs);
P0dB = 10*log10(P0 + eps);
c0 = sum(F .* P0) / sum(P0);          % 谱质心（频率重心）

names  = {'混响', '回声', '变声 +7 半音', '变速 ×1.25', '均衡', '压缩', '失真', '声像'};
fnames = {'reverb','echo','pitch','speed','eq','compress','distort','pan'};
prms   = {struct('t60',1.2,'wet',0.35), struct('delay',250,'fb',0.4), struct('semi',7), ...
          struct('rate',1.25), struct('low',6,'mid',0,'high',-6), ...
          struct('thr',0.1,'ratio',4), struct('drive',3), struct('pan',0.6)};
colors = [0.55 0.30 0.70; 0.70 0.45 0.15; 0.85 0.50 0.20; 0.15 0.55 0.55; ...
          0.25 0.60 0.35; 0.45 0.45 0.75; 0.80 0.30 0.30; 0.55 0.35 0.70];

fig = figure('Color','w','Position',[30 30 1320 880], 'Name','八种音频特效的频谱对比');

subplot(3,3,1);
plot(F, P0dB, 'Color', [0.30 0.50 0.80]); grid on; xlim([0 8000]);
title('原声 频谱（periodogram）', 'FontSize', 11); xlabel('频率 / Hz'); ylabel('功率 / dB');

fprintf('%-18s %14s %14s %14s\n', '特效', '原声谱质心Hz', '特效谱质心Hz', '变化');
for k = 1:8
    [y, info] = apply_effect(x, fs, fnames{k}, prms{k});
    if size(y,2) == 2
        yspec = mean(y, 2);            % 声像双声道取平均
    else
        yspec = y;
    end
    [Pk, ~] = periodogram(yspec, hamming(n), nfft, fs);
    PkdB = 10*log10(Pk + eps);
    ck = sum(F .* Pk) / sum(Pk);

    subplot(3,3,k+1);
    plot(F, P0dB, '--', 'Color', [0.72 0.72 0.72], 'LineWidth', 0.9); hold on;
    plot(F, PkdB, 'Color', colors(k,:), 'LineWidth', 1.0); hold off;
    grid on; xlim([0 8000]);
    title(sprintf('%d. %s', k, names{k}), 'FontSize', 11);
    xlabel(sprintf('%s  |  谱质心 %.0f → %.0f Hz', info.param, c0, ck), 'FontSize', 7.5);

    fprintf('  %-16s %14.0f %14.0f %+13.0f\n', names{k}, c0, ck, ck - c0);
end

sgtitle('八种音频特效的频谱对比（灰色虚线=原声，彩色=特效后；声像取双声道平均）', ...
        'FontSize', 13, 'FontWeight', 'bold');
exportgraphics(fig, fullfile('fig','08_特效频谱全览.png'), 'Resolution', 150);

fprintf('\n→ 已保存 fig\\08_特效频谱全览.png\n');
fprintf('提示：有些特效（混响、压缩）的频谱和原声几乎重合是正常的——\n');
fprintf('      它们主要改变的是"时间结构"（例如混响的尾巴），要结合时域图一起看。\n');
