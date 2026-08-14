import tempfile, unittest, wave
from pathlib import Path
from rooom_voice.core import ConsentRegistry, VoiceConsent, WavTools
class VoiceTests(unittest.TestCase):
 def test_consent_and_wav(self):
  r=ConsentRegistry(); r.register(VoiceConsent('v','owner','assistant','abc',False))
  with self.assertRaises(PermissionError): r.require('v',True)
  with tempfile.TemporaryDirectory() as d:
   p=Path(d)/'a.wav'
   with wave.open(str(p),'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(8000); w.writeframes(b'\0\0'*800)
   self.assertAlmostEqual(WavTools.inspect(p).duration_seconds,.1,places=2)
if __name__=='__main__': unittest.main()
