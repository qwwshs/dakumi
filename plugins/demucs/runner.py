"""独立 Demucs 工作进程；只处理插件任务目录，不覆盖用户音频。"""
import json
import os
from pathlib import Path
import sys

STEMS = ('vocals', 'drums', 'bass', 'other')

def status(directory, message):
    (directory / 'status.txt').write_text(message, encoding='utf-8')

def mix(directory, selected):
    import numpy as np
    import soundfile as sf
    if not selected or any(name not in STEMS for name in selected):
        raise ValueError('无效声部选择')
    combined = None
    sample_rate = None
    for name in dict.fromkeys(selected):
        data, rate = sf.read(directory / (name + '.wav'), dtype='float32', always_2d=True)
        if combined is None:
            combined, sample_rate = data, rate
        else:
            if rate != sample_rate or data.shape != combined.shape:
                raise ValueError('声部长度或采样率不一致')
            combined += data
    peak = float(np.max(np.abs(combined)))
    if peak > 1:
        combined *= .99 / peak
    sf.write(directory / 'mix.wav', combined, sample_rate, subtype='PCM_16')

def separate(directory):
    import torch
    import soundfile as sf
    from demucs.pretrained import get_model
    from demucs.apply import apply_model
    from demucs.audio import convert_audio
    torch.set_num_threads(max(1, min(4, (os.cpu_count() or 2) // 2)))
    status(directory, '正在加载 htdemucs 模型（首次使用会下载权重）')
    model = get_model('htdemucs').cpu().eval()
    samples, rate = sf.read(directory / 'input.wav', dtype='float32', always_2d=True)
    waveform = torch.from_numpy(samples.T.copy())
    waveform = convert_audio(waveform, rate, model.samplerate, model.audio_channels)
    reference = waveform.mean(0)
    mean, std = reference.mean(), reference.std().clamp_min(1e-8)
    status(directory, '正在分离声部，CPU 处理可能需要较长时间')
    with torch.no_grad():
        result = apply_model(model, ((waveform - mean) / std)[None], device='cpu',
                             shifts=1, split=True, overlap=.25, progress=True)[0]
    result = result * std + mean
    for name, stem in zip(model.sources, result):
        # 保持输入采样率、通道数和采样帧数，防止切换声部时产生时间漂移。
        stem = convert_audio(stem, model.samplerate, rate, samples.shape[1])
        target = torch.zeros((samples.shape[1], samples.shape[0]))
        count = min(stem.shape[-1], target.shape[-1])
        target[:, :count] = stem[:, :count]
        sf.write(directory / (name + '.wav'), target.T.numpy(), rate, subtype='FLOAT')

def main():
    request = json.loads(Path(sys.argv[1]).read_text(encoding='utf-8'))
    directory = Path(request['directory'])
    if request['operation'] == 'separate':
        separate(directory)
    elif request['operation'] == 'mix':
        mix(directory, request['selected'])
    else:
        raise ValueError('未知任务')
    status(directory, '完成')

if __name__ == '__main__':
    main()
