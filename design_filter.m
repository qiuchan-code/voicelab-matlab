function [b, a, F] = design_filter(fs, type, fc, order, proto, design)
%DESIGN_FILTER  数字滤波器设计（IIR 四种原型 / FIR 两种方法）
%
%   [b, a, F] = DESIGN_FILTER(fs, type, fc, order, proto, design)
%
%   输入
%       fs     : 采样率（Hz）
%       type   : 滤波器类型 'low' | 'high' | 'bandpass' | 'bandstop'
%       fc     : 截止频率（Hz）。带通/带阻传 2 元向量，如 [300 3400]
%       order  : 阶数（正整数）。IIR 时是滤波器阶数，FIR 时是阶数 = 点数-1
%                传 0 或 'auto' 时，按 fc±15% 的过渡带自动定阶（buttord/cheb1ord）
%       proto  : IIR 原型 'butter' | 'cheby1' | 'cheby2' | 'ellip'
%       design : 'iir'（双线性变换设计）| 'fir'（窗函数法）
%
%   输出
%       b, a   : 传递函数分子/分母系数（可直接传给 filter/filtfilt）
%       F      : 结构体，含设计指标（通带波动、阻带衰减、群延迟、稳定性…）
%
%   说明
%       * 所有频率都做了归一化：Wn = fc/(fs/2)，这是初学者最容易出错的地方
%         （忘了除以 fs/2 会导致截止频率差一倍）。
%       * IIR 用双线性变换，优点是阶数低、计算量小；缺点是相位非线性。
%       * FIR 用窗函数法，可以做到严格线性相位，代价是阶数高。
%       * 阶数 ≥ 8 的 IIR 直接型（b,a）在数值上容易不稳定，本函数会同时
%         给出二阶节（SOS）系数，实际滤波时优先使用。

if nargin < 6, design = 'iir'; end
if nargin < 5, proto  = 'butter'; end
if nargin < 4, order  = 4; end

type = lower(string(type));
design = lower(string(design));
proto  = lower(string(proto));
Nyq = fs/2;

% ---------- 1. 频率归一化 ----------
fc = fc(:).';
switch type
    case "low",      Wn = fc(1)/Nyq;
    case "high",     Wn = fc(1)/Nyq;
    case "bandpass", Wn = [fc(1) fc(end)]/Nyq;
    case "bandstop", Wn = [fc(1) fc(end)]/Nyq;
    otherwise, error('design_filter:badType','未知滤波器类型：%s',type);
end
if any(Wn <= 0) || any(Wn >= 1)
    error('design_filter:badFc','截止频率必须在 0 与 fs/2 之间（当前 fc=%g Hz, fs=%g Hz）', fc(1), fs);
end

% ---------- 2. 自动定阶（可选） ----------
autoOrder = (ischar(order) && strcmpi(order,'auto')) || (isnumeric(order) && order <= 0);
if autoOrder
    if strcmp(type,"bandpass") || strcmp(type,"bandstop")
        fp = Wn .* [1.15 0.87];  fp = sort(min(max(fp,1e-4),0.999));
        fst = Wn .* [0.85 1.13]; fst = sort(min(max(fst,1e-4),0.999));
    else
        bw  = 0.15 * Wn;
        if strcmp(type,"low"),  fp = max(Wn-bw,1e-4); fst = min(Wn+bw,0.999); fp = min(fp,Wn); fst = max(fst,Wn);
        else,                   fp = min(Wn+bw,0.999); fst = max(Wn-bw,1e-4); fp = max(fp,Wn); fst = min(fst,Wn);
        end
    end
    rp = 1; rs = 40;                      % 通带起伏 1 dB，阻带衰减 40 dB
    switch proto
        case "butter", [order, Wn] = buttord(fp, fst, rp, rs);
        case "cheby1", [order, Wn] = cheb1ord(fp, fst, rp, rs);
        case "cheby2", [order, Wn] = cheb2ord(fp, fst, rp, rs);
        case "ellip",  [order, Wn] = ellipord(fp, fst, rp, rs);
        otherwise,     [order, Wn] = buttord(fp, fst, rp, rs);
    end
end

% ---------- 3. 按方法设计 ----------
switch design
    case "iir"
        switch proto
            case "butter", [b, a] = butter(order, Wn, type);
            case "cheby1", [b, a] = cheby1(order, 1, Wn, type);      % 通带起伏 1 dB
            case "cheby2", [b, a] = cheby2(order, 40, Wn, type);     % 阻带衰减 40 dB
            case "ellip",  [b, a] = ellip(order, 1, 40, Wn, type);
            otherwise,     [b, a] = butter(order, Wn, type);
        end
        methodName = sprintf('IIR-%s', proto);

    case "fir"
        M = max(2, round(order));
        switch type
            case {"low","high","bandpass","bandstop"}
                b = fir1(M, Wn, char(type), hamming(M+1));
            otherwise
                b = fir1(M, Wn, char(type));
        end
        a = 1;
        methodName = 'FIR-窗函数法(汉明窗)';
    otherwise
        error('design_filter:badDesign','未知设计方法：%s', design);
end

% ---------- 4. 设计指标体检 ----------
[H, f] = freqz(b, a, 8192, fs);
Hdb   = 20*log10(abs(H) + eps);

switch type
    case "low"
        passIdx = f <= fc(1)*0.9;   stopIdx = f >= fc(1)*1.1;
    case "high"
        passIdx = f >= fc(1)*1.1;   stopIdx = f <= fc(1)*0.9;
    case "bandpass"
        passIdx = f >= fc(1)*1.05 & f <= fc(end)*0.95;
        stopIdx = f <= fc(1)*0.85 | f >= fc(end)*1.15;
    case "bandstop"
        passIdx = f <= fc(1)*0.95 | f >= fc(end)*1.05;
        stopIdx = f >= fc(1)*1.05 & f <= fc(end)*0.95;
end
if any(passIdx), rippleDb = max(Hdb(passIdx)) - min(Hdb(passIdx)); else, rippleDb = NaN; end
if any(stopIdx), stopDb   = -max(Hdb(stopIdx));                    else, stopDb   = NaN; end

[gd, ~] = grpdelay(b, a, 1024, fs);
F.type       = char(type);
F.design     = char(design);
F.method     = methodName;
F.order      = order;
F.fc         = fc;
F.fs         = fs;
F.rippleDb   = rippleDb;
F.stopDb     = stopDb;
F.gdMaxMs    = 1000*max(gd)/fs;
F.isStable   = is_stableIIR(a, design);
F.b          = b;   F.a = a;
F.sos        = [];
F.sosGain    = 1;
if strcmp(design,'iir') && order >= 6
    % 转二阶节（SOS）级联：每节一个 2 阶子系统，整体增益单独记录，
    % 这样高阶滤波在数值上更稳定（直接型容易因为系数过大/过小失真）
    [sos, g]    = tf2sos(b, a);
    F.sos       = sos;
    F.sosGain   = g;
end
end

% ================= 局部函数 =================
function ok = is_stableIIR(a, design)
%IS_STABLEIIR  判断 IIR 极点是否都在单位圆内（FIR 恒稳定）
if strcmp(design,'fir')
    ok = true; return;
end
r = roots(a(:).');
ok = all(abs(r) < 1 - 1e-10);
end
