# VoiceLab · 基于 MATLAB 的语音信号处理系统

从一段 wav 出发，做 **信号分析 → 加噪 → 数字滤波 → 音频特效 → 图形界面播放 / 对比 / 导出** 的 MATLAB 小系统。

> 2026—2027（I）学期《信号分析与处理》课程设计 · 实验项目第 4 项「基于 MATLAB 的语音信号处理」
> 全部为 MATLAB 实现，无第三方依赖（仅需 Signal Processing Toolbox）。

![VoiceLab 图形界面](fig/gui_preview.png)

---

## 功能一览

| 模块 | 做什么 |
|---|---|
| **信号分析** `analyze_signal` | 25 ms 帧长 / 10 ms 帧移分帧（1388 帧）、短时能量、过零率、语谱图、长时平均功率谱；自相关法基频（能量 + 过零率 + 自相关峰三判据、中值平滑、倍频程修正）；18 阶 LPC 求根法共振峰 |
| **加噪** `add_noise` | 白噪声、粉红噪声、1 kHz 单频、50 Hz 工频（含 2/3 次谐波）、脉冲噪声 5 种；按功率反推噪声功率 → **目标 SNR 精确标定（误差 0.000 dB）** |
| **滤波** `design_filter` / `apply_filter` | IIR 四原型（butter / cheby1 / cheby2 / ellip）× 四种类型（低通 / 高通 / 带通 / 带阻）；FIR 窗函数法；`auto` 自动定阶；`filter` 因果 / `filtfilt` 零相位；高阶 IIR 自动转 SOS 级联；幅频 / 相频 / 群时延 / 零极点四联图；SNR、改善量、MSE 评价 |
| **音频特效** `apply_effect` | 混响（Schroeder：4 梳状 + 2 全通，T60 可调）、回声、变声（半音）、变速、三段均衡、动态压缩、失真、声像（等功率），共 8 种；输出等长，峰值 > 0.99 自动防削波 |
| **图形界面** `VoiceLab` | `uifigure` 界面：三组参数面板 + 4 个图（波形对比 / 语谱图 / 频谱对比 / 滤波器频响）+ 播放 / 暂停 / 拖动进度 / A/B 对比 / 导出 |
| **一键演示** `demo_run` | 一条命令跑完全流程，自动生成 6 张图、8 段 wav 和 `out/report.txt` |

---

## 快速开始

**环境**：MATLAB R2020a 及以上（开发 / 测试于 **R2024b**），需要 Signal Processing Toolbox。

```bash
git clone https://github.com/qiuchan-code/voicelab-matlab.git
```

在 MATLAB 里把「当前文件夹」切到本目录（或在地址栏输入路径回车），然后：

```matlab
VoiceLab        % 打开图形界面（演示推荐）
demo_run        % 一键跑完整流程：出图 + 出音频 + 写 out/report.txt
```

> 示例语音：`data/speech_cn.wav`（16 kHz、13.9 s 中文女声，Windows 语音合成生成）与 `speech_cn2.wav`（12.6 s）。

### 分模块演示脚本（双击 / F5 即可）

| 脚本 | 内容 | 主要输出 |
|---|---|---|
| `demo1_analysis_noise.m` | 信号分析六联图 + 5 种噪声（目标 10 dB）与实测 SNR | `fig/demo1_*.png`、`out/demo1_白噪声10dB.wav` |
| `demo2_filter.m` | 4 种 IIR 原型对比（幅频曲线叠图）、四联特性图、FIR 128 阶、自动定阶、三种干扰场景 | 屏幕图 + 命令窗口指标 |
| `demo3_effects.m` | 9 次特效调用（含变声 ±7 半音）逐个运行 + 代表波形对比 | `out/demo3_*.wav`（9 段）、`fig/demo3_特效对比.png` |
| `demo3b_effect_overview.m` | **八种特效全览 3×3**（原声 + 8 种，声像画左右声道） | `fig/07_特效全览.png`、`out/demo3b_*.wav` |
| `demo3c_effect_spectrum.m` | **八种特效的频域波形**（periodogram，灰虚线 = 原声）+ 谱质心 | `fig/08_特效频谱全览.png` |
| `demo4_gui.m` 或 `VoiceLab` | 打开图形界面并打印五步操作提示 | 界面 |

> 所有演示脚本开头都有 `here = fileparts(mfilename('fullpath')); cd(here); addpath(here);`，所以不依赖 MATLAB 当前目录，双击运行即可。

---

## 结果预览

| 图 | 内容 |
|---|---|
| ![信号分析](fig/01_信号分析.png) | `01_信号分析.png` 六联图：波形+包络 / 短时能量+过零率 / 长时平均谱 / 语谱图 / 基频轨迹 / 共振峰 |
| ![](fig/03_滤波器特性.png) | `03_滤波器特性.png`：6 阶巴特沃斯低通 4 kHz —— 幅频 / 相频 / 群时延 / 零极点 |
| ![](fig/07_特效全览.png) | `07_特效全览.png`：原声 + 8 种音频特效（3×3 全览） |
| ![](fig/08_特效频谱全览.png) | `08_特效频谱全览.png`：8 种特效的频谱（灰虚线 = 原声），标注谱质心 |

`fig/` 里还有：`02_加噪对比.png`、`04_滤波对比.png`、`05_场景对比.png`（三场景 SNR 柱状图）、`06_特效对比.png`（原声 / 混响 / 变声 +7 / 失真 的代表波形）、`gui_preview.png`。

> 说明：`06_特效对比.png` 的 2×2 是**代表图**（只挑 3 个在波形上最直观的特效 + 原声）；
> 8 种特效全貌看 `07_特效全览.png` / `08_特效频谱全览.png`（`demo3b` / `demo3c` 生成）。

---

## 实测指标（示例语音 16 kHz）

| 项目 | 结果 |
|---|---:|
| 分帧 / 浊音帧 | 1388 帧（25 ms / 10 ms）/ 422 |
| 基频中位数 | 214.8 Hz |
| 共振峰 F1 / F2 / F3 | 631 / 1449 / 2131 Hz |
| 加噪 SNR 标定误差 | 0.000 dB（5 种噪声都是 10.00） |
| 6 阶巴特沃斯低通 4 kHz | 通带起伏 0.61 dB、阻带衰减 8.8 dB、群时延 0.39 ms |
| 白噪声 10 dB + 低通 4 kHz | SNR 10.04 → 11.27 dB（**+1.23 dB**） |
| 50 Hz 工频 + 50 Hz 陷波 | **+6.25 dB** |
| 5 kHz 以上噪声 + 低通 4 kHz | **+5.53 dB** |
| 反例：300~3400 Hz 带通 | **−1.5 dB**（该语音 13% 能量在 3.4 kHz 以上，被带通一并滤掉 → 滤波并非越窄越好） |
| FIR 128 阶（窗函数法） | 通带 0.022 dB、阻带 57.8 dB；butter 自动定阶（1 dB / 40 dB）= 12 阶 |
| 特效谱质心（原声 872 Hz） | 变声 +7 → 1146 Hz、变速 ×1.25 → 1068 Hz、均衡 → 580 Hz …（`demo3c` 输出） |

`out/report.txt` 是 `demo_run` 自动写出的指标汇总。

---

## 目录结构

```
.
├── analyze_signal.m          % 综合分析 → 结构体 S（不画图）
├── plot_analysis.m           % S → 六联图
├── add_noise.m               % 5 种噪声 + 精确 SNR 标定
├── design_filter.m           % IIR/FIR 滤波器设计 + 体检（F）
├── apply_filter.m            % filter / filtfilt / SOS 实现
├── plot_filter_response.m    % 幅频 / 相频 / 群时延 / 零极点
├── measure_snr.m             % SNR / 改善量 / MSE（裁两端 2%）
├── apply_effect.m            % 8 种音频特效
├── VoiceLab.m                % 图形界面（uifigure）
├── demo_run.m                % 一键全流程
├── demo1_analysis_noise.m    % 分模块演示：分析 + 加噪
├── demo2_filter.m            % 分模块演示：滤波
├── demo3_effects.m           % 分模块演示：特效（2×2 代表图）
├── demo3b_effect_overview.m  % 分模块演示：8 种特效时域全览
├── demo3c_effect_spectrum.m  % 分模块演示：8 种特效频谱
├── demo4_gui.m               % 分模块演示：GUI
├── data/   speech_cn.wav, speech_cn2.wav
├── fig/    运行得到的图（01…08、gui_preview、demo*）
└── out/    运行得到的 wav、report.txt、demo1 保存的 .mat
```

**数据流**

```
speech_cn.wav → analyze_signal(S) → plot_analysis
             → add_noise → xn
             → design_filter(b,a,F) → apply_filter → y → measure_snr
             → apply_effect(…, name, params) → ye
             → VoiceLab / demo_run → fig/ + out/
```

---

## 模块接口（统一约定）

```matlab
S          = analyze_signal(x, fs);                      % 只算不画，返回结构体 S
hFig       = plot_analysis(S);                           % 六联图
[y, info]  = add_noise(x, fs, type, snrDb, seed);        % type: white/pink/sine/hum/impulse
[b, a, F]  = design_filter(fs, type, fc, order, proto, design);  % iir/fir, low/high/bandpass/bandstop
[y, info]  = apply_filter(x, b, a, zeroPhase, F);        % F 带 SOS 时自动用 SOS
hFig       = plot_filter_response(b, a, fs, axArr, titleStr);
[snrIn, snrOut, improve, mse] = measure_snr(clean, noisy, filtered);
[y, info]  = apply_effect(x, fs, name, p);               % p 可省略 → 默认参数
app        = VoiceLab();                                  % 图形界面；VoiceLab('off') 隐藏创建
demo_run;
```

- 所有函数接受 **N×1 列向量**（或 N×C 矩阵），行向量会自动转列；`fs` 单位 Hz。
- 所有处理输出与输入**等长**（声像 `pan` 例外：单声道 → N×2 双声道）。
- 每个函数返回 `info` / `F` / `S` 结构体，带参数、指标、体检数据，方便核对和画图。

### `apply_effect` 的 8 种特效

| name | 参数（默认） | 说明 |
|---|---|---|
| `reverb` | `t60=1.2` s，`wet=0.35` | Schroeder：4 并联梳状（29.7/37.1/41.1/43.7 ms）+ 2 串联全通（5.0/1.7 ms），干湿混合 |
| `echo` | `delay=250` ms，`fb=0.4` | 反馈延迟线 `y[n]=x[n]+fb·y[n−D]` |
| `pitch` | `semi=7` 半音 | 频率倍率 `2^(semi/12)`，重采样用其倒数（升调 → 序列变短 → 音高升高） |
| `speed` | `rate=1.25` | 重采样用 `1/rate`，`rate>1` 变快（音高也随之变） |
| `eq` | `low=6, mid=0, high=−6` dB | 300 Hz / 300–3000 Hz / 3000 Hz 三段 butter 分别乘增益 |
| `compress` | `thr=0.1`，`ratio=4` | 10 ms 包络 + 单段压缩增益曲线 |
| `distort` | `drive=3` | `tanh(drive·x)/tanh(drive)` |
| `pan` | `pan=0.6`（−1~1） | 等功率声像：`θ=(pan+1)π/4`，左 `x·cosθ`、右 `x·sinθ` |

> ⚠ `resample(x,p,q)` 的 `p/q` 是**长度倍率**（>1 会拉长 → 音高变低），所以 `pitch` 用 `resample_to(x,1/2^(semi/12))`、`speed` 用 `resample_to(x,1/rate)`。
> 验证：500 Hz 正弦 → pitch +7 → 749 Hz（×1.498）；speed ×1.25 → 625 Hz。

---

## 一些设计点

- **SNR 精确标定**：`Ps=mean(x²)` → `Pn=Ps/10^(SNR/10)` → `gain=√(Pn/Pn0)` → 回算 `snrActual`。任意噪声类型都成立。
- **零相位滤波**：语音处理用 `filtfilt`；高阶 IIR 用 `tf2sos` 拆成二阶节级联，避免直接型数值不稳定。统计 SNR 时两端各去掉 2% 避边界效应。
- **LPC 共振峰**：16 kHz 时 18 阶 `lpc`，`roots` 复根角度 → 频率，取浊音帧中值 → F1/F2/F3。
- **界面与算法解耦**：`VoiceLab` 只负责收参数、调函数、画图；所有算法都在独立 `.m` 里。
- **播放**：`audioplayer` + `TimerFcn` 读 `CurrentSample` 更新进度条（默认 50 ms），不阻塞界面。

---

## 已知限制 / Roadmap

- `VoiceLab` 目前 4 个图是波形 / 语谱图 / 频谱 / 滤波器频响，**还没接** `analyze_signal` 的基频与共振峰显示（看 `demo1` 的六联图）。
- 变声 / 变速是"磁带变速"法（重采样），音高与语速不能独立控制；要独立需相位声码器等。
- 去噪只用固定滤波器，没有自适应滤波 / 谱减 / 维纳滤波。
- `out/`、`fig/` 是运行产物，可随时用 `demo_run` / `demo1…4` 重新生成。

---

## 说明

- 课程设计作品，用于学习交流；未附开源许可证。
- 示例语音由 Windows 语音合成生成，无版权问题。
- 主要依赖 MATLAB 自带函数：`spectrogram` / `hamming` / `xcorr` / `lpc` / `butter` / `cheby1` / `cheby2` / `ellip` / `buttord` / `fir1` / `freqz` / `grpdelay` / `tf2sos` / `resample` / `iirnotch` / `highpass` / `periodogram` / `uifigure` / `uigridlayout` / `audioplayer` 等。
