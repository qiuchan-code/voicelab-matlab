function [y, info] = apply_filter(x, b, a, zeroPhase, F)
%APPLY_FILTER  用设计好的滤波器对信号滤波
%
%   [y, info] = APPLY_FILTER(x, b, a, zeroPhase)
%   [y, info] = APPLY_FILTER(x, b, a, zeroPhase, F)
%
%   输入
%       x         : 待滤波信号（N×1 或 N×C）
%       b, a      : 滤波器系数（来自 design_filter）
%       zeroPhase : true = 零相位滤波（filtfilt），false = 因果滤波（filter）
%       F         : （可选）design_filter 返回的结构体，含 SOS，用于高阶稳定实现
%
%   输出
%       y    : 滤波结果（与输入等长）
%       info : 结构体，含实现方式、是否稳定、群延迟等
%
%   说明
%       filter  —— 一阶因果实现，速度快，但有相位延迟，波形会"推后"
%       filtfilt —— 正反两遍滤波，相位完全抵消（零相位），语音处理里
%                   更常用，代价是计算量翻倍、边界需要延拓
%       高阶 IIR（≥6 阶）用直接型 b,a 容易数值不稳定，这里自动改用
%       二阶节（SOS）级联实现，这是工程上的标准做法。

if nargin < 4 || isempty(zeroPhase)
    zeroPhase = true;
end
hasSOS = nargin >= 5 && ~isempty(F) && isfield(F,'sos') && ~isempty(F.sos);

x = double(x);
if size(x,1) < size(x,2)
    x = x.';
end

% 选择实现结构：高阶 IIR 用 SOS 更稳
useSOS = hasSOS && size(F.sos,1) >= 1;
if useSOS && isfield(F, 'sosGain') && ~isempty(F.sosGain)
    sosG = F.sosGain;
else
    sosG = 1;
end
try
    if zeroPhase
        if useSOS
            y = filtfilt(F.sos, sosG, x);
        else
            y = filtfilt(b, a, x);
        end
        modeName = 'filtfilt（零相位）';
    else
        if useSOS
            y = sosfilt(F.sos, x) * sosG;
        else
            y = filter(b, a, x);
        end
        modeName = 'filter（因果）';
    end
catch ME
    % 某些极端阶数下 filtfilt 会报错，退回普通 filter，保证程序不中断
    y = filter(b, a, x);
    modeName = ['filter（回退：' ME.message '）'];
end

info.mode      = modeName;
info.zeroPhase = zeroPhase;
info.useSOS    = useSOS;
if nargin >= 5 && ~isempty(F)
    info.order   = F.order;
    info.isStable = F.isStable;
    info.gdMaxMs  = F.gdMaxMs;
    info.method   = F.method;
else
    info.order = max(numel(b), numel(a)) - 1;
    info.isStable = true;
    info.gdMaxMs  = NaN;
    info.method   = '自定义系数';
end
end
