function app = demo4_gui(vis)
%DEMO4_GUI  演示 4 · 图形界面与系统集成
%
%  【怎么用】
%    在 MATLAB 命令窗口输入  demo4_gui   回车即可打开界面；
%    （也可以直接输入 VoiceLab 打开同一个界面）
%
%  【这个演示用到我负责的两个文件】
%    VoiceLab.m —— 图形界面：参数面板 + 四个图 + 播放控制 + A/B 对比 + 导出
%    demo_run.m —— 一键跑完整流程（读入→分析→加噪→滤波→场景对比→特效）
%
%  【打开界面后的演示步骤】
%    ① 点左上 “一键载入示例语音”  → 右侧显示原声波形 / 语谱图 / 频谱
%    ② 参数面板选：加噪=白噪声、信噪比=10 dB、滤波=低通 4000 Hz、阶数=6
%    ③ 点 “② 应用处理” → 出现橙色处理后曲线，下方显示输出信噪比
%    ④ 底部 “播放源” 选 原声 / 处理后 分别播放，或点 “A/B 对比”
%    ⑤ 点 “③ 导出处理后音频…” 保存
%    ⑥ 想一键看全流程：在命令窗口输入  demo_run
%
%  说明：用隐藏方式创建界面的调用（VoiceLab('off')）只用于自动测试，演示时不用。

if nargin < 1 || isempty(vis)
    vis = 'on';
end

here = fileparts(mfilename('fullpath'));
if isempty(here), here = pwd; end
cd(here); addpath(here);

fprintf('======================================================\n');
fprintf('  演示 4 · 图形界面与系统集成\n');
fprintf('======================================================\n');
fprintf('即将打开 VoiceLab 界面……\n');
fprintf('打开后按以下顺序演示：\n');
fprintf('  ① “一键载入示例语音”\n');
fprintf('  ② 设 加噪=白噪声 10 dB，滤波=低通 4000 Hz 6 阶\n');
fprintf('  ③ 点 “② 应用处理”\n');
fprintf('  ④ 底部选 原声 / 处理后 播放，或点 “A/B 对比”\n');
fprintf('  ⑤ 点 “③ 导出处理后音频…”\n');
fprintf('  ⑥ 想一键看全流程：命令窗口输入 demo_run\n\n');

if strcmpi(vis, 'off')
    app = VoiceLab('off');
else
    if nargout > 0
        app = VoiceLab;
    else
        VoiceLab;
    end
end
end
