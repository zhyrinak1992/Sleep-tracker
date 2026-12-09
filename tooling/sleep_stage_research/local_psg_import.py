"""Local-only import of explicitly synchronized PSG-Audio segments.
Manifest CSV: subject,night,edf,rml,offset_seconds,scored_end_seconds.
Offsets and end of expert scoring must be verified against the source before use.
Only anonymous aggregate performance is printed; no raw signal is exported.
"""
import argparse
import csv
import json
from pathlib import Path
import math
import xml.etree.ElementTree as ET
import numpy as np
from scipy.signal import resample_poly
from benchmark import extract, SAMPLES, RATE
from selective_benchmark import run

STAGE_MAP = {"WAKE":"wake","W":"wake","N1":"core","N2":"core","NREM1":"core",
    "NREM2":"core","N3":"deep","NREM3":"deep","REM":"rem","R":"rem"}

def stage_transitions(path):
    root = ET.parse(path).getroot()
    candidates = []
    for container in root.iter():
        if container.tag.split("}")[-1] != "StagingData":
            continue
        for child in container.iter():
            if child.tag.split("}")[-1] == "Stage" and "Start" in child.attrib and "Type" in child.attrib:
                start = float(child.attrib["Start"])
                if not math.isfinite(start) or start < 0:
                    raise ValueError("Invalid stage start")
                candidates.append((start, STAGE_MAP.get(child.attrib["Type"].strip().upper())))
    if not candidates:
        raise ValueError("No supported stage-transition annotation; inspect source format")
    candidates.sort()
    if any(b[0] <= a[0] for a,b in zip(candidates,candidates[1:])):
        raise ValueError("Ambiguous staging timeline; multiple scorers or duplicate transitions")
    return candidates

def epoch_labels(transitions, start, end, scored_end):
    # Never extend labels beyond the independently verified scoring boundary.
    stop = min(end, scored_end)
    for i,(a,label) in enumerate(transitions):
        if label is None:
            continue
        b = transitions[i+1][0] if i+1<len(transitions) else scored_end
        lo,hi = max(start,a),min(stop,b)
        first = math.ceil(lo/30)*30
        for t in range(first,math.floor(hi-30)+1,30):
            yield t,label

def convert(samples, rate):
    if len(samples) != rate*30:
        raise ValueError("Incomplete audio epoch")
    divisor=math.gcd(rate,RATE)
    normalized=np.asarray(samples,dtype=np.float64)/32768
    out=resample_poly(normalized,RATE//divisor,rate//divisor)
    if len(out)!=SAMPLES or not np.isfinite(out).all():
        raise ValueError("Invalid resampled epoch")
    return np.clip(np.rint(out*32768),-32768,32767).astype(np.int16)

def read_local_manifest(path):
    import pyedflib
    rows=[]
    seen=set()
    files=set()
    annotation_cache={}
    with path.open(newline="",encoding="utf-8-sig") as source:
        for record in csv.DictReader(source):
            subject,night=record["subject"].strip(),record["night"].strip()
            offset=float(record["offset_seconds"])
            scored_end=float(record["scored_end_seconds"])
            if not subject or not night or not math.isfinite(offset) or not math.isfinite(scored_end) or offset<0 or scored_end<=offset:
                raise ValueError("Invalid manifest entry or unverified alignment")
            edf=(path.parent/record["edf"]).resolve()
            rml=(path.parent/record["rml"]).resolve()
            if edf in files:
                raise ValueError("Duplicate recording file")
            files.add(edf)
            if rml not in annotation_cache:
                annotation_cache[rml]=stage_transitions(rml)
            with pyedflib.EdfReader(str(edf)) as reader:
                channels=[i for i,name in enumerate(reader.getSignalLabels())
                          if name.strip().casefold() in {"mic","microphone"}]
                if len(channels)!=1:
                    raise ValueError("Need exactly one ambient microphone channel")
                ch=channels[0]
                hz=reader.getSampleFrequency(ch)
                if hz!=round(hz) or int(hz) not in (16000,48000):
                    raise ValueError("Unsupported microphone sample rate")
                rate=int(hz)
                if reader.getDigitalMinimum(ch)!=-32768 or reader.getDigitalMaximum(ch)!=32767:
                    raise ValueError("Unexpected digital scale; verify source conversion")
                count=int(reader.getNSamples()[ch])
                for t,label in epoch_labels(annotation_cache[rml],offset,offset+count/rate,scored_end):
                    start=(t-offset)*rate
                    if abs(start-round(start))>1e-5:
                        raise ValueError("Non-aligned audio sample")
                    start=round(start)
                    if start<0 or start+30*rate>count:
                        continue
                    key=(subject,night,t*RATE)
                    if key in seen:
                        raise ValueError("Overlapping parts or duplicated epoch")
                    seen.add(key)
                    raw=reader.readSignal(ch,start=start,n=30*rate,digital=True)
                    rows.append((*key,label,extract(convert(raw,rate))))
    return rows

def self_test():
    import tempfile
    with tempfile.TemporaryDirectory() as d:
        path=Path(d)/"synthetic.rml"
        path.write_text('<R><StagingData><Stage Type="Wake" Start="0"/><Stage Type="NREM2" Start="30"/><Stage Type="Unknown" Start="60"/><Stage Type="REM" Start="90"/></StagingData></R>')
        labels=list(epoch_labels(stage_transitions(path),0,180,120))
        assert labels==[(0,"wake"),(30,"core"),(90,"rem")]
    assert len(convert(np.zeros(48000*30,dtype=np.int16),48000))==SAMPLES
    print("Synthetic RML boundaries and resampling passed; no actual PSG data used.")

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--manifest",type=Path)
    p.add_argument("--self-test",action="store_true")
    args=p.parse_args()
    if args.self_test:
        self_test()
    elif args.manifest:
        print(json.dumps(run(read_local_manifest(args.manifest)),indent=2,allow_nan=False))
    else:
        p.error("provide --manifest or --self-test")
