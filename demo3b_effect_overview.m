%% 演示 3b · 八种音频特效全览
%
%  【为什么有这个脚本】
%    demo3_effects.m 末尾的 2×2 图只挑了"混响 / 变声 / 失真"三个代表（加原声）——
%    因为 2×2 版面只能放 4 个子图，而且这三种在"波形"上最容易看出来。
%    apply_effect.m 实际支持 8 种特效，这个脚本把 8 种全部跑一遍、画成 3×3 全览图，
%    回答"为什么只有四张图"这个问题。
%
%  【怎么用】双击打开 → 按 F5，或者命令窗口输入 demo3b_effect_overview
%  【产物】fig\07_特效全览.png（原声 + 8 种特效），以及 out\demo3b_*.wav

clear; clc; close all;

here = fileparts(mfilename('fullpath'));
if isempty(here), here = pwd; end
cd(here); addpath(here);
if ~exist('out','dir'), mkdir('out'); end
if ~exist('fig','dir'), mkdir('fig'); end

fprintf('======================================================\n');
fprintf('  演示 3b · 八种音频特效全览\n');
fprintf('======================================================\n\n');

[x, fs] = audioread(fullfile('data','speech_cn.wav'));
if size(x,2) > 1, x = mean(x,2); end
x = x / max(abs(x)) * 0.95;
tm = (0:numel(x)-1)' / fs;

names  = {'混响', '回声', '变声 +7 半音', '变速 ×1.25', '均衡', '压缩', '失真', '声像'};
fnames = {'reverb','echo','pitch','speed','eq','compress','distort','pan'};
prms   = {struct('t60',1.2,'wet',0.35), struct('delay',250,'fb',0.4), struct('semi',7), ...
          struct('rate',1.25), struct('low',6,'mid',0,'high',-6), ...
          struct('thr',0.1,'ratio',4), struct('drive',3), struct('pan',0.6)};
short  = {'混响 T60=1.2 s', '回声 250 ms', '变声 +7 半音', '变速 ×1.25', ...
          '均衡 低+6/高-6 dB', '压缩 4:1', '失真 drive=3', '声像 pan=+0.6'};
colors = [0.55 0.30 0.70; 0.70 0.45 0.15; 0.85 0.50 0.20; 0.15 0.55 0.55; ...
          0.25 0.60 0.35; 0.45 0.45 0.75; 0.80 0.30 0.30; 0.55 0.35 0.70];

fig = figure('Color','w','Position',[30 30 1320 880], 'Name','八种音频特效全览');
subplot(3,3,1);
plot(tm, x, 'Color', [0.30 0.50 0.80]); grid on; xlim([0 4]);
title('原声（前 4 s）', 'FontSize', 11); xlabel('时间 / s');

fprintf('%-4s %-16s %-28s %8s\n', '编号', '特效', '参数', '峰值');
for k = 1:8
    [y, info] = apply_effect(x, fs, fnames{k}, prms{k});
    % 存 wav，可逐个听（声像是双声道）
    audiowrite(fullfile('out', sprintf('demo3b_%s.wav', fnames{k})), y, fs);

    subplot(3,3,k+1);
    if size(y,2) == 2
        plot(tm, y(:,1), 'Color', [0.30 0.50 0.80]); hold on;
        plot(tm, y(:,2), 'Color', [0.85 0.45 0.15]); hold off;
        legend({'左声道','右声道'}, 'Location','best', 'FontSize', 6);
    else
        plot(tm, y, 'Color', colors(k,:));
    end
    grid on; xlim([0 4]);
    title(sprintf('%d. %s', k, names{k}), 'FontSize', 11);
    xlabel(sprintf('%s（峰值 %.2f）', short{k}, info.peak), 'FontSize', 8);
    fprintf('  %d  %-16s %-28s %8.2f\n', k, names{k}, info.param, info.peak);
end

sgtitle('八种音频特效全览（同一段原声，各取前 4 s）', 'FontSize', 14, 'FontWeight', 'bold');
exportgraphics(fig, fullfile('fig','07_特效全览.png'), 'Resolution', 150);

fprintf('\n→ 已保存 fig\\07_特效全览.png（3×3：原声 + 8 种特效）\n');
fprintf('→ 已保存 out\\demo3b_*.wav（8 段，可逐个播放）\n');
fprintf('提示：声像是双声道，图里蓝=左声道、橙=右声道；其余特效是单声道波形。\n');
