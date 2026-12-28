"""Offline English sentence alignment. Read mono float PCM and text only via stdin."""
import argparse
import hashlib
import json
import math
from pathlib import Path
import re
import sys
import unicodedata

# facebook/wav2vec2-base-960h at 22aad52d435eb6dbaf354bdad9b0da84ce7d6156
SHA256 = "8aa76ab2243c81747a1f832954586bc566090c83a0ac167df6f31f0fa917d74a"
LABEL = {c: i for i, c in enumerate("|ETAONIHSRDLUMWCFGYPBVK'XJQZ", 4)}
RATE = 16000
HOP = 320  # 20 ms convolutional stride
DIGITS = "zero one two three four five six seven eight nine".split()


def targets(texts):
    ids, spans = [], []
    for text in texts:
        # Normalize the alignment input only. Keep punctuation and spelling in the reader.
        text = unicodedata.normalize("NFKD", text.replace("’", "'")).encode("ascii", "ignore").decode()
        text = re.sub("[0-9]", lambda m: " " + DIGITS[int(m.group())] + " ", text)
        words = re.findall("[A-Z]+(?:'[A-Z]+)*", text.upper())
        if not words:
            spans.append(None)
            continue
        if ids:
            ids.append(LABEL["|"])
        first = len(ids)
        ids.extend(LABEL[c] for c in "|".join(words))
        spans.append((first, len(ids) - 1))
    return ids, spans


def intervals(spans, starts, stops, seconds):
    """Map matched letters to complete sentences. Leave long quiet gaps unhighlighted."""
    bounds = []
    for span in spans:
        if span is None:
            bounds.append(None)
        else:
            a, b = span
            bounds.append([max(0, starts[a] * HOP / RATE - .10),
                           min(seconds, stops[b] * HOP / RATE + .19)])
    # Interpolate the occasional non-English utterance only within neighbouring anchors.
    if not any(bounds):
        return []
    prev = -1
    for i in range(len(bounds) + 1):
        if i < len(bounds) and bounds[i] is None:
            continue
        if i > prev + 1:
            left = bounds[prev][1] if prev >= 0 else 0
            right = bounds[i][0] if i < len(bounds) else seconds
            if right - left < .1 * (i - prev - 1):
                left = max(bounds[prev][0] + .02, left - .25) if prev >= 0 else 0
                right = min(bounds[i][1] - .02, right + .25) if i < len(bounds) else seconds
            if right <= left:
                return []
            step = (right - left) / (i - prev - 1)
            for j in range(prev + 1, i):
                bounds[j] = [left + (j - prev - 1) * step, left + (j - prev) * step]
        prev = i
    for i in range(1, len(bounds)):
        # Bridge short intra-turn pauses, but never overlap the next sentence.
        if bounds[i][0] - bounds[i - 1][1] < .50:
            bounds[i - 1][1] = bounds[i][0]
    return [[round(a, 4), round(b, 4)] for a, b in bounds] if all(b > a for a, b in bounds) else []


def load_model(path, device):
    import torch
    import torchaudio
    from safetensors.torch import load_file
    with path.open("rb") as stream:
        if hashlib.file_digest(stream, "sha256").hexdigest() != SHA256:
            raise ValueError("Invalid alignment model")
    # Use the installed TorchAudio architecture; no network or dynamic model code.
    model = torchaudio.models.wav2vec2_base(aux_num_out=32)
    weights = {}
    for key, tensor in load_file(str(path)).items():
        key = key.removeprefix("wav2vec2.")
        if key.startswith("encoder."):
            key = key.replace("encoder.", "encoder.transformer.", 1)
        elif key.startswith("feature_projection."):
            key = "encoder." + key
        key = key.replace("lm_head.", "aux.")
        key = key.replace("conv.weight_g", "conv.parametrizations.weight.original0")
        key = key.replace("conv.weight_v", "conv.parametrizations.weight.original1")
        weights[key] = tensor
    model.load_state_dict(weights, strict=True)
    return model.eval().to(device)


def emissions(model, samples, device):
    """Sliding windows with context on both sides. Retain exactly one logit per hop."""
    import torch
    window, context = 16 * RATE, 2 * RATE
    chunks = []
    for base in range(0, len(samples), window):
        start = max(0, base - context)
        audio = samples[start:base + window + context]
        # The receptive field is 400 samples, slightly larger than the stride.
        if len(audio) < 400:
            break
        audio = (audio - audio.mean()) / (audio.var(unbiased=False) + 1e-7).sqrt()
        logits = model(audio.unsqueeze(0).to(device))[0][0]
        left = (base - start) // HOP
        chunks.append(logits[left:left + window // HOP].float().cpu())
    return torch.cat(chunks).log_softmax(-1).contiguous()


def align(model, samples, rate, texts, device):
    import torch
    import torchaudio
    ids, spans = targets(texts)
    seconds = len(samples) / rate
    if not ids or len(ids) > min(8500, int(seconds * RATE / HOP)) or seconds > 340:
        return []
    if rate != RATE:
        samples = torchaudio.functional.resample(samples, rate, RATE)
    scores = emissions(model, samples, device)
    if len(ids) + sum(a == b for a, b in zip(ids, ids[1:])) > len(scores):
        return []
    path, logp = torchaudio.functional.forced_align(scores[None], torch.tensor([ids]))
    labels = path[0]
    change = torch.where(labels[1:] != labels[:-1])[0] + 1
    boundaries = torch.cat([torch.tensor([0]), change, torch.tensor([len(labels)])])
    keep = labels[boundaries[:-1]] != 0
    first = boundaries[:-1][keep]
    last = boundaries[1:][keep]
    # Reject an unrelated transcript instead of saving a plausible but false timeline.
    if len(first) != len(ids) or not math.isfinite(float(logp.mean())) or float(logp[0, first].exp().mean()) < .22:
        return []
    return intervals(spans, first.tolist(), last.tolist(), seconds)


def serve(path):
    import torch
    torch.set_num_threads(min(4, torch.get_num_threads()))
    device = "mps" if torch.backends.mps.is_available() else "cpu"
    model = None
    stream = sys.stdin.buffer
    for line in stream:
        job = json.loads(line)
        frames, rate = int(job["frames"]), int(job["rate"])
        if rate < 8000 or rate > 192000 or not 0 < frames <= 340 * rate:
            return
        data = bytearray(frames * 4)
        if stream.readinto(data) != len(data):
            return
        try:
            if model is None:
                model = load_model(path, device)
            with torch.inference_mode():
                samples = torch.frombuffer(data, dtype=torch.float32)
                try:
                    result = align(model, samples, rate, job["texts"], device)
                except RuntimeError:
                    if device == "cpu":
                        raise
                    device = "cpu"
                    model = model.cpu()
                    result = align(model, samples, rate, job["texts"], device)
        except Exception:
            result = []
        print(json.dumps(result, allow_nan=False), flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--model", type=Path, required=True)
    serve(parser.parse_args().model)
