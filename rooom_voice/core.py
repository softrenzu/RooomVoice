from __future__ import annotations

import audioop
import hashlib
import wave
from dataclasses import dataclass
from pathlib import Path

@dataclass(frozen=True, slots=True)
class AudioInfo:
    channels:int; sample_rate:int; sample_width:int; frames:int; duration_seconds:float; sha256:str

@dataclass(frozen=True, slots=True)
class VoiceConsent:
    voice_id:str; owner:str; purpose:str; reference_sha256:str; commercial_use_allowed:bool

class ConsentRegistry:
    def __init__(self): self._items={}
    def register(self,consent:VoiceConsent)->None:
        if not consent.owner.strip() or not consent.purpose.strip(): raise ValueError('owner and purpose required')
        self._items[consent.voice_id]=consent
    def require(self,voice_id:str,commercial:bool=False)->VoiceConsent:
        item=self._items.get(voice_id)
        if item is None: raise PermissionError('voice consent not registered')
        if commercial and not item.commercial_use_allowed: raise PermissionError('commercial voice use not allowed')
        return item

class WavTools:
    @staticmethod
    def inspect(path:str|Path)->AudioInfo:
        p=Path(path); raw=p.read_bytes(); digest=hashlib.sha256(raw).hexdigest()
        with wave.open(str(p),'rb') as w:
            frames=w.getnframes(); rate=w.getframerate()
            return AudioInfo(w.getnchannels(),rate,w.getsampwidth(),frames,frames/rate if rate else 0,digest)
    @staticmethod
    def rms_windows(path:str|Path,window_ms:int=250)->list[int]:
        out=[]
        with wave.open(str(path),'rb') as w:
            n=max(1,int(w.getframerate()*window_ms/1000))
            while True:
                data=w.readframes(n)
                if not data: break
                out.append(audioop.rms(data,w.getsampwidth()))
        return out
