#!/usr/bin/env python3
"""Transcribe audio files using local Faster-Whisper server.

The server runs on the host at http://host.docker.internal:8787.
It uses the faster-whisper model loaded in RAM (CPU).

Usage:
    python3 transcribe_audio.py <audio_file>
    python3 transcribe_audio.py /workspace/media/inbound/xxxx.ogg
"""

import sys
import os
import requests

WHISPER_URL = os.environ.get("WHISPER_URL", "http://host.docker.internal:8787")


def transcribe(audio_path: str, language: str = "es") -> str:
    """Transcribe an audio file via local Whisper server."""
    if not os.path.exists(audio_path):
        print(f"Error: No se encontró el archivo '{audio_path}'", file=sys.stderr)
        sys.exit(1)

    try:
        with open(audio_path, "rb") as f:
            audio_data = f.read()

        resp = requests.post(
            f"{WHISPER_URL}/transcribe",
            data=audio_data,
            headers={
                "Content-Type": "application/octet-stream",
                "X-Language": language,
            },
            timeout=120,
        )
        resp.raise_for_status()
        result = resp.json()
        text = result.get("text", "").strip()

        if not text:
            print("Error: No se pudo entender el audio", file=sys.stderr)
            sys.exit(1)

        print(f"Transcripción: {text}")
        return text

    except requests.ConnectionError:
        print("Error: No se pudo conectar al servidor Whisper local (¿está corriendo?)", file=sys.stderr)
        sys.exit(1)
    except requests.Timeout:
        print("Error: Timeout al transcribir el audio", file=sys.stderr)
        sys.exit(1)
    except Exception as e:
        print(f"Error: {e}", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Uso: python3 transcribe_audio.py <archivo_audio>", file=sys.stderr)
        sys.exit(1)

    audio_file = sys.argv[1]
    transcribe(audio_file)
