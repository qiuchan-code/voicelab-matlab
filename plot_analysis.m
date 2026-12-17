function hFig = plot_analysis(S, axArr)
%PLOT_ANALYSIS  把 analyze_signal 的分析结果画成六联图
%
%   hFig = PLOT_ANALYSIS(S)          新建一张 3×2 的分析图
%   hFig = PLOT_ANALYSIS(S, axArr)   画到给定的 axes 数组里（GUI 用）
%
%   六个子图分别是：
%     ① 波形 + 包络        —— 直观看到"说了什么、哪里响"
%     ② 短时能量 + 过零率  —— 语音的两个基本时域特征
%     ③ 长时平均频谱       —— 这段语音的能量集中在哪些频率
%     ④ 语谱图             —— 时间-频率-能量三维信息（语音的"指纹"）
%     ⑤ 基频轨迹           —— 声带振动频率，男声/女声/语调的体现
%     ⑥ 共振峰             —— 声道谐振，决定元音音色

if nargin < 2 || isempty(axArr)
    hFig = figure('Color','w','Name','语音信号分析','Position',[80 60 1100 720]);
    axArr = gobjects(1,6);
    for k = 1:6
        axArr(k) = subplot(3,2,k);
    end
else
    hFig = ancestor(axArr(1), 'figure');
end

t = S.t;
x = S.mono;
fs = S.fs;

% ---------- ① 波形 + 包络 ----------
ax = axArr(1); cla(ax);
plot(ax, t, x, 'Color', [0.35 0.55 0.85], 'LineWidth', 0.6); hold(ax,'on');
% 包络：取绝对值后做 25 ms 滑动平均，得到"响度轮廓"
envWin = max(5, round(0.025*fs));
envl = movmean(abs(x), envWin);
plot(ax, t, envl, 'r', 'LineWidth', 1.0);
plot(ax, t, -envl, 'r', 'LineWidth', 1.0);
hold(ax,'off');
grid(ax,'on'); box(ax,'off');
xlim(ax, [0 max(t)]);
title(ax, '① 波形与包络', 'FontSize', 10);
ylabel(ax, '幅度'); xlabel(ax, '时间 / s');

% ---------- ② 短时能量 + 过零率 ----------
ax = axArr(2); cla(ax);
yyaxis(ax, 'left');
plot(ax, S.frameT, 10*log10(S.energy + 1e-10), 'Color', [0.85 0.45 0.15], 'LineWidth', 1);
ylabel(ax, '能量 / dB');
yyaxis(ax, 'right');
plot(ax, S.frameT, S.zcr, 'Color', [0.2 0.6 0.4], 'LineWidth', 1);
ylabel(ax, '过零率');
grid(ax,'on'); box(ax,'off');
xlim(ax, [0 max(t)]);
title(ax, '② 短时能量与过零率', 'FontSize', 10);
xlabel(ax, '时间 / s');

% ---------- ③ 长时平均频谱 ----------
ax = axArr(3); cla(ax);
plot(ax, S.psdF, S.psdDb, 'Color', [0.2 0.35 0.65], 'LineWidth', 1.2);
grid(ax,'on'); box(ax,'off');
xlim(ax, [0 min(8000, fs/2)]);
title(ax, '③ 长时平均功率谱', 'FontSize', 10);
xlabel(ax, '频率 / Hz'); ylabel(ax, '功率 / dB');

% ---------- ④ 语谱图 ----------
ax = axArr(4); cla(ax);
imagesc(ax, S.specT, S.specF, S.specDb);
axis(ax, 'xy');
colormap(ax, 'jet');
caxis(ax, [-70 0]);
ylim(ax, [0 min(5000, fs/2)]);
title(ax, '④ 语谱图（时间—频率—能量）', 'FontSize', 10);
xlabel(ax, '时间 / s'); ylabel(ax, '频率 / Hz');

% ---------- ⑤ 基频轨迹 ----------
ax = axArr(5); cla(ax);
fv = S.f0; fv(fv <= 0) = NaN;              % 非浊音帧断开，不连成直线
plot(ax, S.f0T, fv, '.-', 'Color', [0.75 0.2 0.3], 'MarkerSize', 6);
grid(ax,'on'); box(ax,'off');
xlim(ax, [0 max(t)]);
if any(~isnan(fv))
    ylim(ax, [max(50, min(fv(~isnan(fv)))-30), max(fv(~isnan(fv)))+30]);
end
title(ax, '⑤ 基频轨迹（自相关法）', 'FontSize', 10);
xlabel(ax, '时间 / s'); ylabel(ax, 'F0 / Hz');

% ---------- ⑥ 共振峰 ----------
ax = axArr(6); cla(ax);
if isempty(S.formants)
    text(ax, 0.5, 0.5, '未检测到浊音段', 'Units','normalized', ...
        'HorizontalAlignment','center', 'FontSize', 11);
    axis(ax, 'off');
else
    names = {'F1','F2','F3'};
    for k = 1:numel(S.formants)
        bar(ax, k, S.formants(k), 0.55, 'FaceColor', [0.30 0.55 0.75]);
        hold(ax, 'on');
        text(ax, k, S.formants(k)*1.03, sprintf('%s = %.0f Hz', names{k}, S.formants(k)), ...
            'HorizontalAlignment','center', 'FontSize', 9);
    end
    hold(ax,'off'); grid(ax,'on'); box(ax,'off');
    xlim(ax, [0.4 numel(S.formants)+0.6]);
    ylim(ax, [0 max(S.formants)*1.25]);
    set(ax, 'XTick', 1:numel(S.formants), 'XTickLabel', names(1:numel(S.formants)));
end
title(ax, '⑥ 共振峰（LPC 求根法）', 'FontSize', 10);
ylabel(ax, '频率 / Hz');
end
