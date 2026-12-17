function [y, info] = add_noise(x, fs, type, snrDb, seed)
%ADD_NOISE  按指定信噪比给语音加噪（加噪模块）
%
%   [y, info] = ADD_NOISE(x, fs, type, snrDb)
%   [y, info] = ADD_NOISE(x, fs, type, snrDb, seed)
%
%   输入
%       x      : 干净语音，N×1 或 N×C
%       fs     : 采样率（Hz）
%       type   : 噪声类型
%                'white'   —— 高斯白噪声（最常用，频谱平坦）
%                'pink'    —— 粉红噪声（功率随频率下降，接近自然噪声）
%                'sine'    —— 1 kHz 单频干扰（模拟哨叫/干扰源）
%                'hum'     —— 50 Hz 工频干扰（含 2、3 次谐波，模拟电源哼声）
%                'impulse' —— 脉冲噪声（模拟爆音、点噪声）
%       snrDb  : 目标信噪比（dB），可以为负数
%       seed   : 随机种子（可选，指定后每次结果可复现）
%
%   输出
%       y      : 加噪后的信号（与 x 等长、同声道数）
%       info   : 结构体，含标称/实测信噪比、噪声分量，便于作图与核对
%
%   关键技术：信噪比的"精确标定"
%       先用 Ps = mean(x(:).^2) 算出语音功率，再由目标 SNR 反推所需噪声
%       功率 Pn = Ps / 10^(SNR/10)，最后把生成的噪声按 sqrt(Pn/Pn0) 缩放。
%       这样无论噪声类型如何，实测 SNR 都能与设定值对得上（误差 < 0.1 dB），
%       这是本模块区别于"直接 awgn"的地方：可以对任意噪声精确定标。

if nargin < 5 || isempty(seed)
    seed = [];
else
    rng(seed);                     % 固定随机数种子 → 结果可复现
end

x = double(x);
if size(x,1) < size(x,2)
    x = x.';
end
[n, nCh] = size(x);
type = lower(string(type));

% ---------- 1. 生成原始噪声（尚未定标） ----------
noise = zeros(n, nCh);
switch type
    case "white"
        noise = randn(n, nCh);

    case "pink"
        % 粉红噪声：频域按 1/sqrt(f) 加权（功率谱 ∝ 1/f）
        for c = 1:nCh
            w  = randn(n, 1);
            W  = fft(w);
            f  = (0:n-1)' / n;                       % 归一化频率 0~1
            f(1) = f(2);                             % 避免除零
            shape = 1 ./ sqrt(f);                    % 幅度按 1/sqrt(f) 衰减
            Ws = W .* shape;
            noise(:,c) = real(ifft(Ws));
            noise(:,c) = noise(:,c) / (std(noise(:,c)) + eps);
        end

    case "sine"
        % 1 kHz 单频干扰（可听出明显的"哨叫"）
        tt = (0:n-1)' / fs;
        tone = sin(2*pi*1000*tt);
        noise = repmat(tone, 1, nCh);

    case "hum"
        % 50 Hz 工频及其 2、3 次谐波：真实的电源干扰就是这种"谐波族"
        tt = (0:n-1)' / fs;
        hum = sin(2*pi*50*tt) + 0.5*sin(2*pi*100*tt) + 0.25*sin(2*pi*150*tt);
        noise = repmat(hum, 1, nCh);

    case "impulse"
        % 脉冲噪声：每隔固定时间出现一个快速衰减的冲击
        tt = (0:n-1)' / fs;
        gap = max(1, round(0.12*fs));                % 约每 120 ms 一次
        for c = 1:nCh
            for i0 = 1:gap:n
                m = min(200, n - i0 + 1);
                noise(i0:i0+m-1, c) = noise(i0:i0+m-1, c) + ...
                    (2*rand-1) * exp(-(0:m-1)'/25);
            end
        end

    otherwise
        error('add_noise:badType', '未知噪声类型：%s', type);
end

% ---------- 2. 精确标定到目标信噪比 ----------
Ps  = mean(x(:).^2);                 % 语音平均功率
Pn0 = mean(noise(:).^2);             % 噪声原始平均功率
if Ps <= 0
    Ps = 1e-8;
end
targetRatio = 10^(snrDb/10);         % 目标功率比 Ps/Pn
Pn  = Ps / targetRatio;              % 需要的噪声功率
gain = sqrt(Pn / (Pn0 + eps));       % 缩放系数
noise = noise * gain;
y = x + noise;

% ---------- 3. 回算实际信噪比（用于核对，体现"指标可验证"） ----------
PnActual = mean(noise(:).^2);
snrActual = 10*log10(Ps / (PnActual + eps));

info.type      = char(type);
info.snrTarget = snrDb;
info.snrActual = snrActual;
info.ps        = Ps;
info.pn        = PnActual;
info.noise     = noise;
info.fs        = fs;
end
