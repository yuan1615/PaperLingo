"""Install only the pinned English acoustic weights in the local runtime."""
from pathlib import Path
import sys

from align_podcast import SHA256
from download_file import download

REVISION = "22aad52d435eb6dbaf354bdad9b0da84ce7d6156"
URL = f"https://huggingface.co/facebook/wav2vec2-base-960h/resolve/{REVISION}/model.safetensors"
SIZE = 377607901

if __name__ == "__main__":
    root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[1] / ".runtime"
    target = root / "models/wav2vec2-base-960h/model.safetensors"
    download(URL, target, SIZE, SHA256, workers=8)
