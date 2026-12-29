"""用插件 Python 运行本文件；加 --separate 会下载/加载模型并做真实 CPU 推理。"""
import importlib.util
from pathlib import Path
import sys
import tempfile
import unittest
import numpy as np
import soundfile as sf

separate_enabled = '--separate' in sys.argv
if separate_enabled:
    sys.argv.remove('--separate')
spec = importlib.util.spec_from_file_location('demucs_runner', Path(__file__).resolve().parents[1] / 'plugins/demucs/runner.py')
runner = importlib.util.module_from_spec(spec)
spec.loader.exec_module(runner)

class RunnerTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.directory = Path(self.temp.name)
    def tearDown(self):
        self.temp.cleanup()
    def stem(self, name, value, rate=8000):
        sf.write(self.directory / (name + '.wav'), np.full((100, 2), value), rate, subtype='FLOAT')
    def test_mix_and_peak(self):
        self.stem('vocals', .2)
        self.stem('drums', .3)
        runner.mix(self.directory, ['vocals', 'drums'])
        data, rate = sf.read(self.directory / 'mix.wav')
        self.assertEqual(rate, 8000)
        self.assertTrue(np.allclose(data, .5, atol=1/32768))
        runner.mix(self.directory, ['vocals', 'vocals'])
        self.assertTrue(np.allclose(sf.read(self.directory / 'mix.wav')[0], .2, atol=1/32768))
        self.stem('bass', .9)
        runner.mix(self.directory, ['vocals', 'bass'])
        self.assertTrue(np.allclose(sf.read(self.directory / 'mix.wav')[0], .99, atol=1/32768))
    def test_invalid(self):
        self.stem('vocals', .1)
        self.stem('drums', .1, rate=16000)
        for selection in ([], ['../bad'], ['vocals','drums']):
            with self.assertRaises(ValueError):
                runner.mix(self.directory, selection)
    @unittest.skipUnless(separate_enabled, '传入 --separate 验证真实模型')
    def test_separate(self):
        rate=22050
        samples=np.sin(np.arange(rate//2)*2*np.pi*440/rate)*.2
        sf.write(self.directory/'input.wav',samples,rate)
        runner.separate(self.directory)
        for name in runner.STEMS:
            data, actual_rate=sf.read(self.directory/(name+'.wav'), always_2d=True)
            self.assertEqual(actual_rate,rate)
            self.assertEqual(data.shape,(len(samples),1))
            self.assertTrue(np.isfinite(data).all())
        runner.mix(self.directory,list(runner.STEMS))

if __name__=='__main__':
    unittest.main()
