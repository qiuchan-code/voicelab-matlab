function [y, info] = apply_effect(x, fs, name, p)
%APPLY_EFFECT  音频特效处理（混响 / 回声 / 变声 / 变速 / 均衡 / 压缩 / 失真 / 声像）
%
%   [y, info] = APPLY_EFFECT(x, fs, name)
%   [y, info] = APPLY_EFFECT(x, fs, name, params)
%
%   输入
%       x      : 输入信号，N×1 或 N×C
%       fs     : 采样率
%       name   : 特效名称（见下）
%       params : 参数结构体（不同特效用不同字段，缺省时用默认值）
%   输出
%       y      : 处理后信号（**长度与输入保持一致**，方便 GUI 播放与对比）
%       info   : 说明结构体（是什么原理、改了哪个物理量、参数是多少）
%
%   支持的特效
%       'reverb'   混响   params.t60 混响时间(s, 默认1.2)  params.wet 湿声比例(0.35)
%       'echo'     回声   params.delay 延迟(ms, 250)       params.fb  反馈(0.4)
%       'pitch'    变声   params.semi  半音数(+7 变尖 / -7 变沉)
%       'speed'    变速   params.rate  速度倍率(1.25 变快)
%       'eq'       均衡   params.low/mid/high  三段增益(dB)
%       'compress' 压缩   params.thr 门限(0.1) params.ratio 压缩比(4)
%       'distort'  失真   params.drive 驱动量(3)
%       'pan'      声像   params.pan  -1(全左) ~ +1(全右)
%
%   设计说明
%       * 所有特效都保证"输出与输入等长"，这样 GUI 里的播放进度、
%         波形对齐都不需要额外处理，A/B 对比也更直观。
%       * 混响用的是 Schroeder 结构（4 个并联梳状滤波器 + 2 个串联全通），
%         这是数字混响的经典模型，计算量小、听感自然，T60 可以直接算出来。
%       * 变声/变速用的是"磁带变速"法：改变采样率 → 音高与时长同时变化。
%         这是最简单可靠的实现，缺点是时长会变，所以最后做了长度归一化。

if nargin < 4 || isempty(p)
    p = struct();
end
x = double(x);
if size(x,1) < size(x,2)
    x = x.';
end
n = size(x,1);
name = lower(string(name));
info = struct('name', char(name), 'param', '', 'principle', '');

switch name

    % ================= 1. 混响 =================
    case "reverb"
        t60 = getp(p, 't60', 1.2);
        wet = getp(p, 'wet', 0.35);
        % 四个并联梳状滤波器：延迟时间互质，避免驻波
        delaysMs = [29.7 37.1 41.1 43.7];
        y = zeros(n, 1);
        for k = 1:numel(delaysMs)
            D  = max(1, round(delaysMs(k)/1000*fs));
            % 反馈系数由 T60 反推：g = 10^(-3*D/(T60*fs))
            g  = 10^(-3*D/(t60*fs));
            g  = min(g, 0.98);                       % 防止自激
            yk = filter(1, [1, zeros(1,D-1), -g], x); % 梳状：y[n]=x[n]+g*y[n-D]
            y  = y + yk;
        end
        y = y / numel(delaysMs);
        % 两个串联全通滤波器：把梳状产生的"金属感"打散
        for dms = [5.0 1.7]
            D  = max(1, round(dms/1000*fs));
            g  = 0.7;
            b  = [-g, zeros(1,D-1), 1];
            a  = [ 1, zeros(1,D-1), -g];
            y  = filter(b, a, y);
        end
        y = y / (max(abs(y)) + eps) * max(abs(x)) * 0.9;
        y = wet*y + (1-wet)*x;                        % 干湿混合
        info.param     = sprintf('T60 = %.2f s，湿声 %.0f%%', t60, wet*100);
        info.principle = 'Schroeder 混响：并联梳状滤波器产生多次反射，串联全通滤波器扩散';

    % ================= 2. 回声 =================
    case "echo"
        dly = getp(p, 'delay', 250);                  % ms
        fb  = min(getp(p, 'fb', 0.4), 0.9);
        D   = max(1, round(dly/1000*fs));
        y   = filter(1, [1, zeros(1,D-1), -fb], x);   % 反馈延迟线
        info.param     = sprintf('延迟 %.0f ms，反馈 %.2f', dly, fb);
        info.principle = '延迟线 + 反馈：y[n] = x[n] + fb·y[n-D]';

    % ================= 3. 变声（变调） =================
    case "pitch"
        semi = getp(p, 'semi', 7);
        fr   = 2^(semi/12);                           % 频率倍率（+7 → 1.498）
        % 注意：resample 的 p/q 是"长度倍率"——p/q>1 会把序列拉长 → 音高变低。
        % 所以要升调（semi>0）要按 1/fr 重采样（变短 → 音高升高）。
        y    = resample_to(x, 1/fr);
        y    = fix_length(y, n);
        info.param     = sprintf('%+d 半音（频率倍率 %.3f）', semi, fr);
        info.principle = '磁带变速法：重采样改变音高，同时改变时长，最后做长度归一化';

    % ================= 4. 变速 =================
    case "speed"
        rate = getp(p, 'rate', 1.25);
        % rate>1 = 变快 → 序列变短 → 按 1/rate 重采样
        y    = resample_to(x, 1/rate);
        y    = fix_length(y, n);
        info.param     = sprintf('速率 ×%.2f', rate);
        info.principle = '重采样变速：采样点变密/变疏，速度与音高同时改变';

    % ================= 5. 三段均衡 =================
    case "eq"
        gLow  = getp(p, 'low',  6);
        gMid  = getp(p, 'mid',  0);
        gHigh = getp(p, 'high', -6);
        [b1,a1] = butter(2, 300/(fs/2), 'low');
        [b2,a2] = butter(2, [300 3000]/(fs/2), 'bandpass');
        [b3,a3] = butter(2, 3000/(fs/2), 'high');
        y = 10^(gLow/20)  * filtfilt(b1,a1,x) + ...
            10^(gMid/20)  * filtfilt(b2,a2,x) + ...
            10^(gHigh/20) * filtfilt(b3,a3,x);
        info.param     = sprintf('低 %.0f / 中 %.0f / 高 %.0f dB', gLow, gMid, gHigh);
        info.principle = '把信号分成低/中/高三段，分别乘增益后再相加';

    % ================= 6. 动态压缩 =================
    case "compress"
        thr   = getp(p, 'thr', 0.1);
        ratio = max(getp(p, 'ratio', 4), 1);
        env   = movmean(abs(x), max(3, round(0.010*fs)));   % 10 ms 包络
        gain  = ones(size(env));
        idx   = env > thr;
        % 超过门限的部分按压缩比缩小
        gain(idx) = (thr + (env(idx)-thr)/ratio) ./ max(env(idx), eps);
        gain  = movmean(gain, max(3, round(0.005*fs)));      % 平滑，避免"抽气感"
        y     = x .* gain;
        info.param     = sprintf('门限 %.2f，压缩比 %.1f:1', thr, ratio);
        info.principle = '包络检测 + 增益曲线：大信号少放大，小信号多放大，动态范围变窄';

    % ================= 7. 失真 =================
    case "distort"
        drive = getp(p, 'drive', 3);
        y = tanh(drive * x) / tanh(drive);
        info.param     = sprintf('驱动量 %.1f', drive);
        info.principle = '双曲正切非线性：把波形"削圆"，产生谐波失真';

    % ================= 8. 声像 =================
    case "pan"
        panV = max(-1, min(1, getp(p, 'pan', 0.6)));
        if size(x,2) == 1
            th = (panV + 1) * pi/4;                   % 等功率声像
            y  = [x*cos(th), x*sin(th)];
        else
            gl = (1-panV)/2*2; gr = (1+panV)/2*2;
            y  = x .* [gl, gr];
        end
        info.param     = sprintf('声像 %+.2f', panV);
        info.principle = '左右声道加权：等功率平移法则，保持总响度不变';

    otherwise
        error('apply_effect:badName', '未知特效：%s', name);
end

% 防削波：峰值超过 0.99 时整体缩放（保持相对关系不变）
pk = max(abs(y(:)));
if pk > 0.99
    y = y * (0.99/pk);
    info.clipped = true;
else
    info.clipped = false;
end
info.peak = max(abs(y(:)));
end

% ================= 局部函数 =================
function v = getp(s, f, dft)
%GETP  取结构体字段，没有就用默认值
if isstruct(s) && isfield(s, f) && ~isempty(s.(f))
    v = s.(f);
else
    v = dft;
end
end

function y = resample_to(x, r)
%RESAMPLE_TO  按倍率 r 重采样（用有理数逼近，避免 resample 参数过大）
if abs(r - 1) < 1e-3
    y = x; return;
end
[p, q] = rat(r, 1e-4);                 % 有理逼近 r ≈ p/q（rat 返回分子和分母）
y = resample(x, p, q);
end

function y = fix_length(y, n)
%FIX_LENGTH  把长度统一成 n（长了截断，短了补零）
if size(y,1) > n
    y = y(1:n, :);
elseif size(y,1) < n
    y = [y; zeros(n-size(y,1), size(y,2))];
end
end
