function app = VoiceLab(varargin)
%VOICELAB  语音信号处理系统 图形界面（GUI）
%
%   用法
%       VoiceLab            % 打开界面
%       VoiceLab('off')     % 隐藏方式创建（自动测试用）
%
%   界面分区
%       左栏：文件 / 加噪 / 滤波 / 特效 四组参数 + 应用按钮 + 指标显示
%       右侧：波形对比、语谱图、频谱对比、滤波器频响 四个图
%       底栏：播放源、播放/暂停/停止、进度条、A/B 对比、导出
%
%   设计思路（讲给别人听的三个点）
%       1) 界面只负责"收参数、调函数、画图"，算法全在独立 .m 文件里，
%          界面与算法解耦，谁改谁的部分都不影响别人。
%       2) 播放用 audioplayer + 定时器读 CurrentSample 刷新进度条，
%          不用 while 循环，界面不会卡。
%       3) 始终保留"原声"和"处理后"两路信号，随时可以 A/B 对比。

% ---------- 参数与状态 ----------
vis = 'on';
if nargin >= 1 && (ischar(varargin{1}) || isstring(varargin{1}))
    vis = char(varargin{1});
end

S = struct();
S.x = []; S.y = []; S.fs = 16000;
S.fileName = '（未载入）';
S.b = []; S.a = []; S.F = [];
S.ap = [];                    % audioplayer 对象
S.playingSource = '处理后';

% ---------- 主窗口与布局 ----------
fig = uifigure('Name','语音信号处理系统  ·  VoiceLab', ...
    'Position',[60 50 1240 780], 'Color',[0.95 0.96 0.98], 'Visible',vis);
g = uigridlayout(fig, [2 2]);
g.RowHeight    = {'1x', 108};
g.ColumnWidth  = {340, '1x'};
g.Padding      = [10 10 10 10];
g.RowSpacing   = 8;
g.ColumnSpacing = 10;

% ================= 左栏 =================
pLeft = uipanel(g, 'Title','参数设置', 'FontWeight','bold', 'FontSize',12, ...
    'BackgroundColor',[1 1 1]);
pLeft.Layout.Row = 1; pLeft.Layout.Column = 1;
gl = uigridlayout(pLeft, [20 2]);
gl.RowHeight = repmat({26}, 1, 20);
gl.RowHeight{1}  = 30;
gl.RowHeight{5}  = 26;
gl.RowHeight{11} = 30;
gl.RowHeight{18} = 34;
gl.RowHeight{19} = 44;
gl.RowHeight{20} = 40;
gl.ColumnWidth = {104, '1x'};
gl.Padding = [8 8 8 8]; gl.RowSpacing = 4;

% --- 文件 ---
lb = uilabel(gl,'Text','文件','FontWeight','bold'); lb.Layout.Row = 1; lb.Layout.Column = 1;
lblFileName = uilabel(gl,'Text',S.fileName,'FontColor',[0.2 0.35 0.6],'FontWeight','bold','FontSize',11);
lblFileName.Layout.Row = 1; lblFileName.Layout.Column = 2;
btnLoad = uibutton(gl,'push','Text','① 载入语音文件…','ButtonPushedFcn',@onLoad, ...
    'BackgroundColor',[0.88 0.93 1]);
btnLoad.Layout.Row = 2; btnLoad.Layout.Column = [1 2];
btnDemo = uibutton(gl,'push','Text','一键载入示例语音','ButtonPushedFcn',@onLoadDemo);
btnDemo.Layout.Row = 3; btnDemo.Layout.Column = [1 2];

% --- 加噪 ---
lb = uilabel(gl,'Text','【加噪】','FontWeight','bold','FontColor',[0.72 0.35 0.1]);
lb.Layout.Row = 4; lb.Layout.Column = [1 2];
lb = uilabel(gl,'Text','噪声类型'); lb.Layout.Row = 5; lb.Layout.Column = 1;
ddNoise = uidropdown(gl,'Items',{'不加噪声','白噪声','粉红噪声','单频干扰','工频干扰','脉冲噪声'}, ...
    'Value','白噪声');
ddNoise.Layout.Row = 5; ddNoise.Layout.Column = 2;
lb = uilabel(gl,'Text','信噪比 / dB'); lb.Layout.Row = 6; lb.Layout.Column = 1;
lblSnr = uilabel(gl,'Text','10','FontWeight','bold','HorizontalAlignment','right');
lblSnr.Layout.Row = 6; lblSnr.Layout.Column = 2;
sldSnr = uislider(gl,'Limits',[-5 30],'Value',10,'MajorTicks',[-5 0 10 20 30]);
sldSnr.Layout.Row = 7; sldSnr.Layout.Column = [1 2];
sldSnr.ValueChangingFcn = @(s,e) set(lblSnr,'Text',sprintf('%.0f',e.Value));
sldSnr.ValueChangedFcn  = @(s,e) set(lblSnr,'Text',sprintf('%.0f',s.Value));

% --- 滤波 ---
lb = uilabel(gl,'Text','【滤波】','FontWeight','bold','FontColor',[0.1 0.5 0.35]);
lb.Layout.Row = 8; lb.Layout.Column = [1 2];
lb = uilabel(gl,'Text','滤波器类型'); lb.Layout.Row = 9; lb.Layout.Column = 1;
ddFtype = uidropdown(gl,'Items',{'原始（不滤波）','低通','高通','带通','带阻'},'Value','低通');
ddFtype.Layout.Row = 9; ddFtype.Layout.Column = 2;
lb = uilabel(gl,'Text','截止频率 / Hz'); lb.Layout.Row = 10; lb.Layout.Column = 1;
spFc = uispinner(gl,'Limits',[50 7800],'Value',4000,'Step',100);
spFc.Layout.Row = 10; spFc.Layout.Column = 2;
lb = uilabel(gl,'Text','阶数'); lb.Layout.Row = 11; lb.Layout.Column = 1;
spOrder = uispinner(gl,'Limits',[2 200],'Value',6,'Step',2);
spOrder.Layout.Row = 11; spOrder.Layout.Column = 2;
lb = uilabel(gl,'Text','IIR 原型'); lb.Layout.Row = 12; lb.Layout.Column = 1;
ddProto = uidropdown(gl,'Items',{'巴特沃斯(butter)','切比雪夫I(cheby1)','切比雪夫II(cheby2)','椭圆(ellip)'}, ...
    'Value','巴特沃斯(butter)');
ddProto.Layout.Row = 12; ddProto.Layout.Column = 2;
chkZero = uicheckbox(gl,'Text','零相位滤波（filtfilt）','Value',true);
chkZero.Layout.Row = 13; chkZero.Layout.Column = [1 2];

% --- 特效 ---
lb = uilabel(gl,'Text','【音频特效】','FontWeight','bold','FontColor',[0.5 0.25 0.65]);
lb.Layout.Row = 14; lb.Layout.Column = [1 2];
lb = uilabel(gl,'Text','特效类型'); lb.Layout.Row = 15; lb.Layout.Column = 1;
ddFx = uidropdown(gl,'Items',{'无','混响','回声','变声（+7 半音）','变声（-7 半音）','变速','均衡','压缩','失真','声像'}, ...
    'Value','无', 'ValueChangedFcn', @onFxChanged);
ddFx.Layout.Row = 15; ddFx.Layout.Column = 2;
lb = uilabel(gl,'Text','参数'); lb.Layout.Row = 16; lb.Layout.Column = 1;
spParm = uispinner(gl,'Limits',[0 5],'Value',1.2,'Step',0.1);
spParm.Layout.Row = 16; spParm.Layout.Column = 2;
lblParmHint = uilabel(gl,'Text','混响：T60(s)','FontSize',10,'FontColor',[0.4 0.4 0.4]);
lblParmHint.Layout.Row = 17; lblParmHint.Layout.Column = [1 2];

% --- 按钮与指标 ---
btnApply = uibutton(gl,'push','Text','② 应用处理','FontWeight','bold','FontSize',14, ...
    'BackgroundColor',[0.20 0.50 0.80],'FontColor',[1 1 1],'ButtonPushedFcn',@onApply);
btnApply.Layout.Row = 18; btnApply.Layout.Column = [1 2];
btnExport = uibutton(gl,'push','Text','③ 导出处理后音频…','ButtonPushedFcn',@onExport);
btnExport.Layout.Row = 19; btnExport.Layout.Column = [1 2];
lblMetric = uilabel(gl,'Text','指标：—','FontSize',11,'FontWeight','bold', ...
    'FontColor',[0.15 0.35 0.6],'WordWrap','on');
lblMetric.Layout.Row = 20; lblMetric.Layout.Column = [1 2];

% ================= 右侧图形 =================
pPlot = uipanel(g,'Title','图形显示','FontWeight','bold','FontSize',12,'BackgroundColor',[1 1 1]);
pPlot.Layout.Row = 1; pPlot.Layout.Column = 2;
gp = uigridlayout(pPlot,[2 2]);
gp.Padding = [6 6 6 6]; gp.RowSpacing = 6; gp.ColumnSpacing = 6;
ax1 = uiaxes(gp); ax2 = uiaxes(gp); ax3 = uiaxes(gp); ax4 = uiaxes(gp);
axs = {ax1, ax2, ax3, ax4};
for k = 1:4
    axs{k}.XGrid = 'on'; axs{k}.YGrid = 'on'; axs{k}.Box = 'off'; axs{k}.FontSize = 9;
end
title(ax1,'波形对比（蓝=原声，橙=处理后）');
title(ax2,'语谱图');
title(ax3,'频谱对比（蓝=原声，橙=处理后）');
title(ax4,'滤波器频响');
xlabel(ax1,'时间 / s'); ylabel(ax1,'幅度');
xlabel(ax2,'时间 / s'); ylabel(ax2,'频率 / Hz');
xlabel(ax3,'频率 / Hz'); ylabel(ax3,'dB');

% ================= 底栏 =================
pPlay = uipanel(g,'Title','播放控制','FontWeight','bold','FontSize',12,'BackgroundColor',[1 1 1]);
pPlay.Layout.Row = 2; pPlay.Layout.Column = [1 2];
gb = uigridlayout(pPlay,[1 8]);
gb.ColumnWidth = {120, 96, 96, 96, '1x', 110, 100, 150};
gb.Padding = [8 6 8 6]; gb.ColumnSpacing = 8;

ddSrc = uidropdown(gb,'Items',{'原声','处理后'},'Value','处理后');
btnPlay = uibutton(gb,'push','Text','▶ 播放','FontWeight','bold', ...
    'BackgroundColor',[0.25 0.65 0.45],'FontColor',[1 1 1],'ButtonPushedFcn',@onPlay);
btnStop = uibutton(gb,'push','Text','■ 停止','ButtonPushedFcn',@onStop);
btnAB = uibutton(gb,'push','Text','A/B 对比','ButtonPushedFcn',@onAB);
sldPos = uislider(gb,'Limits',[0 1],'Value',0,'MajorTicks',[]);
sldPos.ValueChangingFcn = @onSeek;
lblTime = uilabel(gb,'Text','00:00 / 00:00','HorizontalAlignment','center','FontSize',11);
btnReset = uibutton(gb,'push','Text','恢复原声','ButtonPushedFcn',@onReset);
lblPlay = uilabel(gb,'Text','就绪','HorizontalAlignment','center','FontSize',10, ...
    'FontColor',[0.4 0.4 0.4]);

if nargout > 0
    app.fig = fig;
    app.state = S;
end
updateEnable();

% ================= 回调 =================
    function onLoad(~,~)
        [f,p] = uigetfile({'*.wav;*.mp3;*.flac;*.ogg','音频文件'},'选择语音文件');
        if isequal(f,0), return; end
        loadFile(fullfile(p,f));
    end

    function onLoadDemo(~,~)
        here = fileparts(mfilename('fullpath'));
        f = fullfile(here,'data','speech_cn.wav');
        if ~exist(f,'file')
            uialert(fig,'示例文件不存在：data\speech_cn.wav','提示'); return;
        end
        loadFile(f);
    end

    function loadFile(fpath)
        try
            [x,fs] = audioread(fpath);
            if size(x,2) > 1, x = mean(x,2); end
            x = x / max(abs(x)) * 0.95;
            S.x = x; S.fs = fs; S.y = [];
            [~,nm,ext] = fileparts(fpath);
            S.fileName = sprintf('%s%s  (%.1f s)', nm, ext, numel(x)/fs);
            lblFileName.Text = S.fileName;
            drawBase();
            updateEnable();
            lblMetric.Text = '指标：—（请点击"应用处理"）';
            lblPlay.Text = '已载入';
        catch ME
            uialert(fig, ME.message, '载入失败');
        end
    end

    function drawBase()
        for k = 1:4, cla(axs{k}); end
        if isempty(S.x), return; end
        t = (0:numel(S.x)-1)'/S.fs;
        plot(ax1, t, S.x, 'Color',[0.30 0.50 0.80], 'LineWidth',0.6);
        xlim(ax1,[0 max(t)]); ylim(ax1,[-1 1]);
        title(ax1,'波形对比（蓝=原声，橙=处理后）');

        win  = hamming(max(16, round(0.025*S.fs)));
        nov  = max(1, round(0.025*S.fs) - round(0.010*S.fs));
        [St,F,T] = spectrogram(S.x, win, nov, 1024, S.fs);
        imagesc(ax2, T, F, 20*log10(abs(St)+eps));
        axis(ax2,'xy'); colormap(ax2,'jet'); caxis(ax2,[-80 0]);
        ylim(ax2,[0 min(5000,S.fs/2)]);
        title(ax2,'语谱图'); xlabel(ax2,'时间 / s'); ylabel(ax2,'频率 / Hz');

        [Px,Fx] = periodogram(S.x, hamming(numel(S.x)), 4096, S.fs);
        plot(ax3, Fx, 10*log10(Px+eps), 'Color',[0.30 0.50 0.80]);
        xlim(ax3,[0 S.fs/2]);
        title(ax3,'频谱对比（蓝=原声，橙=处理后）');
        xlabel(ax3,'频率 / Hz'); ylabel(ax3,'dB');

        S.b = []; S.a = []; S.F = [];
        sldPos.Limits = [0 max(t)]; sldPos.Value = 0;
        lblTime.Text = sprintf('00:00 / %s', fmtTime(numel(S.x)/S.fs));
    end

    function onApply(~,~)
        if isempty(S.x)
            uialert(fig,'请先载入语音文件','提示'); return;
        end
        lblPlay.Text = '处理中…'; drawnow;
        t0 = tic;
        try
            y = S.x; chain = {}; nz = [];

            % --- 加噪 ---
            nt = ddNoise.Value;
            if ~strcmp(nt,'不加噪声')
                km = containers.Map({'白噪声','粉红噪声','单频干扰','工频干扰','脉冲噪声'}, ...
                                    {'white','pink','sine','hum','impulse'});
                [y,nz] = add_noise(y, S.fs, km(nt), sldSnr.Value, 2025);
                chain{end+1} = sprintf('加噪 %s %.0f dB', nt, sldSnr.Value); %#ok<AGROW>
            end

            % --- 滤波 ---
            ft = ddFtype.Value;
            if ~strcmp(ft,'原始（不滤波）')
                km2 = containers.Map({'低通','高通','带通','带阻'}, ...
                                     {'low','high','bandpass','bandstop'});
                pm = containers.Map({'巴特沃斯(butter)','切比雪夫I(cheby1)', ...
                                     '切比雪夫II(cheby2)','椭圆(ellip)'}, ...
                                    {'butter','cheby1','cheby2','ellip'});
                fc = spFc.Value;
                if any(strcmp(ft,{'带通','带阻'}))
                    fc = [max(50,fc*0.7), min(fc*1.3, S.fs/2*0.98)];
                end
                [b,a,F] = design_filter(S.fs, km2(ft), fc, spOrder.Value, pm(ddProto.Value), 'iir');
                [y,~]   = apply_filter(y, b, a, chkZero.Value, F);
                S.b = b; S.a = a; S.F = F;
                chain{end+1} = sprintf('%s %dHz/%d阶', ft, spFc.Value, F.order); %#ok<AGROW>
                plot_filter_response(b, a, S.fs, axs{4}, ...
                    sprintf('%s %d Hz / %d 阶', ft, spFc.Value, F.order));
                lblMetric.Text = sprintf('滤波器：通带起伏 %.2f dB ｜ 阻带 %.1f dB ｜ 群时延 %.2f ms', ...
                    F.rippleDb, F.stopDb, F.gdMaxMs);
            end

            % --- 特效 ---
            fxt = ddFx.Value;
            if ~strcmp(fxt,'无')
                [y,ie] = apply_effect(y, S.fs, fxName(fxt), fxParam(fxt, spParm.Value));
                chain{end+1} = fxt; %#ok<AGROW>
                lblParmHint.Text = ie.principle;
            end

            S.y = y;
            tk = toc(t0);
            lblProcText = ['处理链：' strjoin(chain,' → ')];

            % 画处理后曲线（用行数：声像 pan 输出是 N×2 双声道）
            t = (0:size(y,1)-1)'/S.fs;
            hold(ax1,'on'); plot(ax1,t,y,'Color',[0.85 0.45 0.15],'LineWidth',0.6); hold(ax1,'off');
            [Py,Fy] = periodogram(y, hamming(size(y,1)), 4096, S.fs);
            hold(ax3,'on'); plot(ax3,Fy,10*log10(Py+eps),'Color',[0.85 0.45 0.15]); hold(ax3,'off');

            if ~isempty(nz)
                d = 10*log10(mean(S.x.^2)/mean((y-S.x).^2 + eps, 'all'));
                lblMetric.Text = sprintf('输出信噪比 %.2f dB ｜ 处理耗时 %.2f s', d, tk);
            elseif ~isempty(chain)
                lblMetric.Text = sprintf('峰值 %.2f ｜ 处理耗时 %.2f s', max(abs(y(:))), tk);
            end
            lblPlay.Text = sprintf('完成（%s）', strjoin(chain,' → '));
            updateEnable();
        catch ME
            lblPlay.Text = ['出错：' ME.message];
            fprintf(2, '[VoiceLab] 处理失败：%s\n', ME.message);
            for kk = 1:numel(ME.stack)
                fprintf(2, '    at %s line %d\n', ME.stack(kk).name, ME.stack(kk).line);
            end
            showError(ME.message);
        end
    end

    function showError(msg)
        % 界面可见时弹窗；隐藏运行（自动测试）时只打印，避免弹窗卡住
        if strcmp(fig.Visible, 'on')
            uialert(fig, msg, '提示');
        else
            warning('VoiceLab:error', '%s', msg);
        end
    end

    function nm = fxName(txt)
        switch txt
            case '混响',            nm = 'reverb';
            case '回声',            nm = 'echo';
            case '变声（+7 半音）', nm = 'pitch';
            case '变声（-7 半音）', nm = 'pitch';
            case '变速',            nm = 'speed';
            case '均衡',            nm = 'eq';
            case '压缩',            nm = 'compress';
            case '失真',            nm = 'distort';
            case '声像',            nm = 'pan';
            otherwise,              nm = 'reverb';
        end
    end

    function p = fxParam(txt, v)
        switch txt
            case '混响',            p = struct('t60', max(0.2,min(3,v)), 'wet',0.35);
            case '回声',            p = struct('delay',250,'fb',0.4);
            case '变声（+7 半音）', p = struct('semi',7);
            case '变声（-7 半音）', p = struct('semi',-7);
            case '变速',            p = struct('rate', max(0.5,min(2,v)));
            case '均衡',            p = struct('low',6,'mid',0,'high',-6);
            case '压缩',            p = struct('thr',0.08,'ratio',max(1,v*2));
            case '失真',            p = struct('drive',max(1,v*2));
            case '声像',            p = struct('pan',0.6);
            otherwise,              p = struct();
        end
    end

    function onFxChanged(~,~)
        switch ddFx.Value
            case '混响', lblParmHint.Text = '参数 = 混响时间 T60（0.2~3 s）';
            case '变速', lblParmHint.Text = '参数 = 速度倍率（0.5~2）';
            case '压缩', lblParmHint.Text = '参数 = 压缩比的一半（1~5）';
            case '失真', lblParmHint.Text = '参数 = 驱动量的一半（1~5）';
            case '声像', lblParmHint.Text = '声像 pan 固定 +0.6（右偏）';
            otherwise,   lblParmHint.Text = '该特效使用固定参数';
        end
    end

    % ---------- 播放 ----------
    function sig = getPlaySig()
        if strcmp(ddSrc.Value,'原声') || isempty(S.y)
            sig = S.x;
        else
            sig = S.y;
        end
    end

    function onPlay(~,~)
        sig = getPlaySig();
        if isempty(sig)
            uialert(fig,'没有可播放的信号','提示'); return;
        end
        onStop();
        S.ap = audioplayer(sig, S.fs);
        S.ap.TimerFcn = @(~,~) updateProgress();
        try, S.ap.StopFcn = @(~,~) set(lblPlay,'Text','播放结束'); end
        play(S.ap);
        lblPlay.Text = '播放中…';
    end

    function onStop(~,~)
        if ~isempty(S.ap)
            try, stop(S.ap); end
        end
        S.ap = [];
        lblPlay.Text = '已停止';
    end

    function updateProgress()
        try
            if ~isempty(S.ap) && isplaying(S.ap)
                cur = S.ap.CurrentSample / S.fs;
                sldPos.Value = min(max(cur, sldPos.Limits(1)), sldPos.Limits(2));
                lblTime.Text = sprintf('%s / %s', fmtTime(cur), fmtTime(numel(S.x)/S.fs));
            end
        catch
        end
    end

    function onSeek(~,ev)
        if isempty(S.ap), return; end
        sig = getPlaySig();
        try, stop(S.ap); end
        S.ap = audioplayer(sig, S.fs);
        S.ap.TimerFcn = @(~,~) updateProgress();
        play(S.ap, max(1, round(ev.Value*S.fs)));
    end

    function onAB(~,~)
        if isempty(S.y)
            uialert(fig,'还没有处理结果','提示'); return;
        end
        onStop();
        seg = min(round(1.2*S.fs), numel(S.x));
        lblPlay.Text = 'A：原声';
        a1 = audioplayer(S.x(1:seg), S.fs); play(a1); pause(seg/S.fs + 0.2);
        lblPlay.Text = 'B：处理后';
        a2 = audioplayer(S.y(1:seg), S.fs); play(a2);
    end

    function onReset(~,~)
        S.y = [];
        drawBase(); updateEnable();
        lblMetric.Text = '指标：—';
        lblPlay.Text = '已恢复原声';
    end

    function onExport(~,~)
        if isempty(S.y)
            uialert(fig,'还没有处理结果','提示'); return;
        end
        [f,p] = uiputfile('*.wav','导出处理后音频','processed.wav');
        if isequal(f,0), return; end
        audiowrite(fullfile(p,f), S.y, S.fs);
        lblPlay.Text = ['已导出 ' f];
    end

    function updateEnable()
        hasSig = ~isempty(S.x);
        onoff = @(c) matlab.lang.OnOffSwitchState(c);
        btnApply.Enable  = onoff(hasSig);
        btnExport.Enable = onoff(~isempty(S.y));
        btnPlay.Enable   = onoff(hasSig);
        btnStop.Enable   = onoff(hasSig);
        btnAB.Enable     = onoff(~isempty(S.y));
        sldPos.Enable    = onoff(hasSig);
    end
end

% ================= 局部函数 =================
function s = fmtTime(t)
m = floor(t/60); sec = floor(mod(t,60));
s = sprintf('%02d:%02d', m, sec);
end
