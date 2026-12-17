function [snrIn, snrOut, improve, mseVal] = measure_snr(clean, noisy, filtered)
%MEASURE_SNR  用"已知干净信号"计算信噪比与滤波改善量
%
%   [snrIn, snrOut, improve, mse] = MEASURE_SNR(clean, noisy, filtered)
%
%   输入
%       clean    : 干净语音（参考）
%       noisy    : 加噪后的语音
%       filtered : 滤波后的语音
%   输出
%       snrIn    : 滤波前信噪比（dB）
%       snrOut   : 滤波后信噪比（dB）
%       improve  : 改善量（dB）= snrOut - snrIn
%       mseVal   : 滤波后与干净信号的均方误差
%
%   说明
%       这是"客观评价"的核心：有了干净参考，就能定量说清
%       滤波到底提升了多少，而不是只凭耳朵说"好像好一点"。
%       SNR = 10*log10( 干净信号功率 / 误差功率 )

clean    = double(clean(:));
noisy    = double(noisy(:));
filtered = double(filtered(:));

L = min([numel(clean), numel(noisy), numel(filtered)]);
% 两端各去掉 2%：滤波器的边界效应（filtfilt 的延拓）会污染首尾
skip = max(1, round(0.02*L));
idx  = (skip+1) : (L - skip);

c = clean(idx);
n = noisy(idx);
y = filtered(idx);

snrIn   = 10*log10(sum(c.^2) / (sum((n - c).^2) + eps));
snrOut  = 10*log10(sum(c.^2) / (sum((y - c).^2) + eps));
improve = snrOut - snrIn;
mseVal  = mean((y - c).^2);
end
