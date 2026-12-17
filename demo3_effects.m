%% 演示 3 · 音频特效
%
%  【怎么用】
%    1. 打开 MATLAB，把“当前文件夹”切到 voice_dsp 文件夹；
%    2. 双击 demo3_effects 打开，点“运行”(或按 F5)。
%
%  【这个演示只用到了我负责的函数】
%    apply_effect.m  —— 混响 / 回声 / 变声 / 变速 / 均衡 / 压缩 / 失真 / 声像
%    所有特效都保证“输出与输入等长”，峰值超过 0.99 时自动缩放，防止削波。

clear; clc; close all;

here = fileparts(mfilename('fullpath'));
if isempty(here), here = pwd; end
cd(here); addpath(here);
if ~exist('out','dir'), mkdir('out'); end

fprintf('======================================================\n');
fprintf('  演示 3 · 音频特效\n');
fprintf('======================================================\n\n');

%% 0. 读入语音
[x, fs] = audioread(fullfile('data','speech_cn.wav'));
if size(x,2) > 1, x = mean(x,2); end
x = x / max(abs(x)) * 0.95;
fprintf('输入：speech_cn.wav，%.2f s，%d Hz\n\n', numel(x)/fs, fs);

%% 1. 八种特效逐一运行
% 每一行：{函数名, 参数, 中文名, 输出文件名}
fx = {
    'reverb',   struct('t60',1.2,'wet',0.35),      '混响（T60=1.2 s，湿声 35%）', 'reverb';
    'echo',     struct('delay',250,'fb',0.4),      '回声（延迟 250 ms，反馈 0.4）', 'echo';
    'pitch',    struct('semi',7),                  '变声 +7 半音（音高升高）',     'pitch_up';
    'pitch',    struct('semi',-7),                 '变声 -7 半音（音高降低）',     'pitch_down';
    'speed',    struct('rate',1.25),               '变速（×1.25，速度与音高同时变）', 'speed';
    'eq',       struct('low',6,'mid',0,'high',-8), '均衡（低 +6 dB，高 -8 dB）',   'eq';
    'compress', struct('thr',0.08,'ratio',4),      '压缩（门限 0.08，压缩比 4:1）', 'compress';
    'distort',  struct('drive',3),                 '失真（驱动量 3）',            'distort';
    'pan',      struct('pan',0.7),                 '声像（向右 0.7）',            'pan';
};

fprintf('【1】逐个运行 9 个特效（其中“变声”做了 +7 和 -7 两个方向）：\n');
fprintf('     %-30s %-34s %8s %10s\n', '特效', '参数', '峰值', '输出');
for k = 1:size(fx,1)
    t0 = tic;
    [y, info] = apply_effect(x, fs, fx{k,1}, fx{k,2});
    fileOut = fullfile('out', sprintf('demo3_%s.wav', fx{k,4}));
    audiowrite(fileOut, y, fs);
    fprintf('     %-30s %-34s %8.2f %10s\n', fx{k,3}, info.param, info.peak, ...
            sprintf('demo3_%s.wav', fx{k,4}));
end
fprintf('\n     → 全部输出保存在 out\\demo3_*.wav，可以直接双击播放或输入 sound(y,fs)\n\n');

%% 2. 四种特效的波形对比图（前 4 s）
fprintf('【2】生成波形对比图（原声 / 混响 / 变声 +7 / 失真，各取前 4 s）\n');
f = figure('Color','w','Position',[60 60 1050 620], 'Name','音频特效波形对比');
tm = (0:numel(x)-1)'/fs;

subplot(2,2,1);
plot(tm, x, 'Color',[0.30 0.50 0.80]); grid on; xlim([0 4]);
title('原始语音（前 4 s）'); xlabel('时间 / s');

yR = apply_effect(x, fs, 'reverb', struct('t60',1.2,'wet',0.45));
subplot(2,2,2);
plot(tm, yR, 'Color',[0.55 0.30 0.70]); grid on; xlim([0 4]);
title('混响后（尾音拖长）'); xlabel('时间 / s');

yP = apply_effect(x, fs, 'pitch', struct('semi',7));
subplot(2,2,3);
plot(tm, yP, 'Color',[0.85 0.50 0.20]); grid on; xlim([0 4]);
title('变声 +7 半音（频率抬高）'); xlabel('时间 / s');

yD = apply_effect(x, fs, 'distort', struct('drive',3));
subplot(2,2,4);
plot(tm, yD, 'Color',[0.80 0.30 0.30]); grid on; xlim([0 4]);
title('失真（波形被削顶）'); xlabel('时间 / s');

exportgraphics(f, fullfile('fig','demo3_特效对比.png'), 'Resolution', 150);
fprintf('     → 已弹出对比图，并保存 fig\\demo3_特效对比.png\n\n');

%% 3. 每个特效的原理（口头讲解用）
fprintf('【3】原理速记（每个特效改变了什么物理量）：\n');
fprintf('     混响  —— Schroeder 结构：4 个并联梳状 + 2 个串联全通，T60 越大尾音越长\n');
fprintf('     回声  —— 反馈延迟线 y[n] = x[n] + fb·y[n-D]，延迟/反馈可调\n');
fprintf('     变声  —— 重采样（磁带变速法）：音高与语速同时变，再补齐长度\n');
fprintf('     变速  —— 重采样，速度与音高同时改变\n');
fprintf('     均衡  —— 低/中/高三段分别乘增益后相加\n');
fprintf('     压缩  —— 10 ms 包络 + 门限/压缩比，大信号少放大、小信号多放大\n');
fprintf('     失真  —— tanh 双曲正切非线性，波形被削圆，产生谐波\n');
fprintf('     声像  —— 等功率法则分配左右声道\n\n');

fprintf('======================================================\n');
fprintf('  演示 3 结束：9 个特效全部完成\n');
fprintf('======================================================\n');
