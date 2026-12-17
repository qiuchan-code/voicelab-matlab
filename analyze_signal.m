function S = analyze_signal(x, fs)
%ANALYZE_SIGNAL  语音信号综合分析（时域 / 频域 / 时频域 / 基频 / 共振峰）
%
%   S = ANALYZE_SIGNAL(x, fs)
%
%   输入
%       x   : 语音信号，N×1（单声道）或 N×C（多声道）的 double 数组
%       fs  : 采样率（Hz）
%   输出
%       S   : 结构体，包含分析得到的全部曲线与统计量（本函数只计算、不画图）
%
%   设计说明
%       1) 采用 25 ms 帧长、10 ms 帧移的短时分析框架：25 ms 内语音近似平稳，
%          10 ms 帧移保证时间分辨率，这是语音处理的标准参数。
%       2) 语谱图用 spectrogram 一次算完（内部是 FFT 加窗分帧），比逐帧
%          for 循环快一个数量级。
%       3) 基频用自相关法，浊音判决同时用"能量 + 过零率 + 自相关峰高"
%          三条准则，并对判决结果做中值平滑与短段剔除，避免孤立的跳变点。
%       4) 共振峰用 LPC（线性预测）求根法，反映声道形状，是语音特征的
%          经典提取方法，也是本设计的技术亮点之一。

% ---------- 0. 输入整理 ----------
x = double(x);
if size(x,1) < size(x,2)          % 保证按列存放（N×C）
    x = x.';
end
n    = size(x,1);
nCh  = size(x,2);
mono = mean(x, 2);                 % 多声道取平均作为分析对象
t    = (0:n-1)' / fs;

% ---------- 1. 分帧参数 ----------
frameLen = max(16, round(0.025*fs));      % 帧长 25 ms
hop      = max(1,  round(0.010*fs));      % 帧移 10 ms
numFrames = max(1, floor((n - frameLen)/hop) + 1);

% 分帧矩阵（只用于时域特征与基频，数据量小）
frames = zeros(frameLen, numFrames);
for k = 1:numFrames
    i0 = (k-1)*hop + 1;
    frames(:,k) = mono(i0 : i0+frameLen-1);
end
frameT = ((0:numFrames-1)*hop + frameLen/2) / fs;   % 每帧中心时刻

% ---------- 2. 短时能量与短时过零率 ----------
energy = sum(frames.^2, 1);
zcr    = sum(abs(diff(frames > 0, 1, 1)), 1) / (frameLen - 1);
energyS = movmean(energy, 5);              % 平滑，避免单帧凹陷误判为静音

% 浊音/静音判决门限：取最响帧的 2%（约 -17 dB），并设一个不低于
% "中位能量 2 倍"的地板，这样既不会漏掉轻声段，在加噪后也不会把
% 噪声底全都判成语音。
energyTh = max(0.02 * max(energyS), 2 * median(energyS));

% ---------- 3. 语谱图（短时傅里叶变换，一次算完） ----------
win   = hamming(frameLen);
nfft  = 2^nextpow2(2*frameLen);
[St, specF, specT] = spectrogram(mono, win, frameLen-hop, nfft, fs);
specM  = abs(St);                          % 幅度谱
specDb = 20*log10(specM / (max(specM(:)) + eps) + 1e-8);   % 归一化 dB

% 长时平均功率谱：各帧功率谱取平均，看"整体能量集中在哪些频率"
psdDb = 10*log10(mean(specM.^2, 2) + 1e-12);

% ---------- 4. 基频估计（自相关法） ----------
f0min = 60;  f0max = 400;                  % 人声基频大致范围（Hz）
lagMin = max(2, floor(fs/f0max));
lagMax = min(frameLen-2, ceil(fs/f0min));
f0     = zeros(1, numFrames);
voiced = false(1, numFrames);

for k = 1:numFrames
    % 门限 1：能量 —— 太小说明是静音
    if energyS(k) < energyTh
        continue;
    end
    % 门限 2：过零率 —— 太高说明是清音（如 s、x），没有基频
    if zcr(k) > 0.45
        continue;
    end
    fr = frames(:,k) - mean(frames(:,k));   % 去直流
    r  = xcorr(fr, lagMax, 'biased');
    r  = r(lagMax+1 : end);                 % 取 lag = 0..lagMax
    if r(1) <= 0
        continue;
    end
    seg = r(lagMin+1 : min(lagMax+1, numel(r)));
    if isempty(seg)
        continue;
    end
    [pk, ii] = max(seg);
    lag = lagMin + ii - 1;
    % 门限 3：归一化峰高 —— 越大说明周期性越强（浊音特征）
    if pk > 0.25 * r(1)
        f0(k)    = fs / lag;
        voiced(k) = true;
    end
end

% 中值平滑（5 帧）+ 剔除长度小于 3 帧的孤立浊音段
f0s = f0;
for k = 3:numFrames-2
    v = f0(k-2:k+2); v = v(v > 0);
    if ~isempty(v)
        f0s(k) = median(v);
    end
end
voiced = remove_short_runs(voiced, 3);
f0s(~voiced) = 0;

% 倍频程跳变修正：自相关法偶尔会把 2 倍频或 1/2 频当成基频，
% 这里用相邻帧的比值把明显跳变拉回来（经典的后处理技巧）。
for k = 2:numFrames
    if f0s(k) > 0 && f0s(k-1) > 0
        ratio = f0s(k) / f0s(k-1);
        if ratio > 1.6
            f0s(k) = f0s(k) / 2;
        elseif ratio < 0.62
            f0s(k) = f0s(k) * 2;
        end
    end
end

% ---------- 5. 共振峰估计（LPC 求根法） ----------
% 语音的"音色"主要由共振峰决定：F1/F2 大致决定元音种类，
% 是语音识别、语音合成、说话人识别都在用的特征。
pLpc = 2 + round(fs/1000);                 % LPC 阶数经验值（16 kHz 约 18 阶）
formantMat = [];
for k = 1:numFrames
    if ~voiced(k)
        continue;
    end
    fr = frames(:,k) - mean(frames(:,k));
    if all(abs(fr) < 1e-8)
        continue;
    end
    fr = filter([1 -0.97], 1, fr);         % 预加重：补偿语音高频衰落
    a  = lpc(fr, pLpc);
    rt = roots(a);
    rt = rt(imag(rt) > 0);                 % 只取上半平面的复根
    fq = angle(rt) * fs / (2*pi);          % 复根角度 → 频率
    fq = fq(fq > 90 & fq < fs/2 - 100);    % 只保留合理频段
    fq = sort(fq);
    if numel(fq) >= 2
        formantMat(:, end+1) = fq(1:min(3,numel(fq))); %#ok<AGROW>
    end
end
if isempty(formantMat)
    formants = [];
else
    formants = median(formantMat, 2);      % 取浊音段中值，代表整体音色
end

% ---------- 6. 统计量 ----------
stats.duration     = n / fs;
stats.peak         = max(abs(x(:)));
stats.rms          = sqrt(mean(mono.^2));
stats.silenceRatio = mean(energyS < energyTh);
stats.voicedRatio  = mean(voiced);
stats.f0Median     = median(f0(voiced));

% ---------- 7. 打包输出 ----------
S.x        = x;
S.mono     = mono;
S.fs       = fs;
S.t        = t;
S.nCh      = nCh;
S.frameLen = frameLen;
S.hop      = hop;
S.frameT   = frameT;
S.energy   = energy;
S.energyS  = energyS;
S.energyTh = energyTh;
S.zcr      = zcr;
S.f0       = f0s;
S.f0T      = frameT;
S.voiced   = voiced;
S.specF    = specF;
S.specT    = specT;
S.specDb   = specDb;
S.psdF     = specF;
S.psdDb    = psdDb;
S.formants = formants;
S.stats    = stats;
end

% ================= 局部函数 =================
function v = remove_short_runs(v, minLen)
%REMOVE_SHORT_RUNS  把长度小于 minLen 的 true 段置为 false
%   语音的浊音段通常是连续几十帧，孤立的 1~2 帧基本是误判。
if ~any(v)
    return;
end
d = diff([false, v, false]);
st = find(d == 1);                        % 每段起点
en = find(d == -1) - 1;                   % 每段终点
for i = 1:numel(st)
    if en(i) - st(i) + 1 < minLen
        v(st(i):en(i)) = false;
    end
end
end
