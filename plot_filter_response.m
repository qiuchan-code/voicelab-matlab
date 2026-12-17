function hFig = plot_filter_response(b, a, fs, axArr, titleStr)
%PLOT_FILTER_RESPONSE  画滤波器特性
%
%   hFig = PLOT_FILTER_RESPONSE(b, a, fs)               新建 2×2 四联图
%   hFig = PLOT_FILTER_RESPONSE(b, a, fs, axArr, t)     画到指定 axes
%
%   四个子图回答四个问题：
%     ① 幅频特性 —— 哪些频率能通过、哪些被压掉（选滤波器主要看它）
%     ② 相频特性 —— 各频率的相位偏移（相位失真会影响语音音质）
%     ③ 群时延   —— 不同频率被延迟多久，越平说明相位越接近线性
%     ④ 零极点图 —— 极点都在单位圆内才稳定，这是 IIR 的命门
%
%   如果只传入 1 个 axes（GUI 的图位有限），就只画最关键的幅频特性。

if nargin < 5 || isempty(titleStr)
    titleStr = '数字滤波器';
end

% ---------- 计算幅频 ----------
[H, f] = freqz(b, a, 4096, fs);
Hdb = 20*log10(abs(H) + eps);

% ---------- 情况 A：只给一个 axes，画幅频 ----------
if nargin >= 4 && ~isempty(axArr) && numel(axArr) == 1
    ax = axArr(1);
    cla(ax);
    plot(ax, f, Hdb, 'Color', [0.20 0.45 0.75], 'LineWidth', 1.4);
    grid(ax,'on'); box(ax,'off');
    ylim(ax, [max(min(Hdb), -100) 5]);
    xlim(ax, [0 fs/2]);
    yline(ax, -3, '--', '-3 dB', 'Color', [0.6 0.6 0.6], 'FontSize', 8);
    title(ax, [titleStr ' 幅频特性'], 'FontSize', 10);
    xlabel(ax, '频率 / Hz'); ylabel(ax, '幅度 / dB');
    hFig = ancestor(ax, 'figure');
    return;
end

% ---------- 情况 B：四联图 ----------
if nargin < 4 || isempty(axArr)
    hFig = figure('Color','w','Name','滤波器特性','Position',[120 80 980 680]);
    axArr = gobjects(1,4);
    for k = 1:4
        axArr(k) = subplot(2,2,k);
    end
else
    hFig = ancestor(axArr(1), 'figure');
end

% ① 幅频
ax = axArr(1); cla(ax);
plot(ax, f, Hdb, 'Color', [0.20 0.45 0.75], 'LineWidth', 1.4);
grid(ax,'on'); box(ax,'off');
ylim(ax, [max(min(Hdb), -100) 5]);
xlim(ax, [0 fs/2]);
yline(ax, -3, '--', '-3 dB', 'Color', [0.6 0.6 0.6], 'FontSize', 8);
title(ax, [titleStr '：幅频特性'], 'FontSize', 10);
xlabel(ax, '频率 / Hz'); ylabel(ax, '幅度 / dB');

% ② 相频
ax = axArr(2); cla(ax);
plot(ax, f, unwrap(angle(H))*180/pi, 'Color', [0.55 0.25 0.65], 'LineWidth', 1.2);
grid(ax,'on'); box(ax,'off');
xlim(ax, [0 fs/2]);
title(ax, '② 相频特性', 'FontSize', 10);
xlabel(ax, '频率 / Hz'); ylabel(ax, '相位 / °');

% ③ 群时延
ax = axArr(3); cla(ax);
[gd, fg] = grpdelay(b, a, 2048, fs);
plot(ax, fg, gd/fs*1000, 'Color', [0.15 0.55 0.35], 'LineWidth', 1.2);
grid(ax,'on'); box(ax,'off');
xlim(ax, [0 fs/2]);
title(ax, '③ 群时延', 'FontSize', 10);
xlabel(ax, '频率 / Hz'); ylabel(ax, '延迟 / ms');

% ④ 零极点
ax = axArr(4); cla(ax);
z = roots(b(:).');
p = roots(a(:).');
th = linspace(0, 2*pi, 200);
plot(ax, cos(th), sin(th), 'k--', 'LineWidth', 0.8); hold(ax, 'on');
if ~isempty(z)
    plot(ax, real(z), imag(z), 'o', 'MarkerSize', 7, ...
        'MarkerEdgeColor', [0.20 0.45 0.75], 'LineWidth', 1.2);
end
if ~isempty(p)
    plot(ax, real(p), imag(p), 'x', 'MarkerSize', 8, ...
        'MarkerEdgeColor', [0.85 0.25 0.25], 'LineWidth', 1.6);
end
hold(ax,'off');
axis(ax, 'equal'); axis(ax, [-1.15 1.15 -1.15 1.15]);
grid(ax,'on'); box(ax,'off');
legend(ax, {'单位圆','零点','极点'}, 'Location','southoutside', ...
    'Orientation','horizontal', 'FontSize', 7);
title(ax, '④ 零极点分布', 'FontSize', 10);
xlabel(ax, '实部'); ylabel(ax, '虚部');
end
