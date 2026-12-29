"""Simulator-Runtime der UI-Jobs nach Runner-Image (#1081).

Aufruf: python3 scripts/ci_sim_runtime.py
Liest `ImageVersion` (auf gehosteten macOS-Images gesetzt), druckt die Runtime-Kennung auf stdout
und `image=<Version> runtime=<Kennung>` auf stderr. Auf Images aus BROKEN_IMAGES hängen iOS-27.0-Simulatoren
(actions/runner-images#15374/#15553), dort gilt iOS 27.2; sonst iOS 27.0.
"""
import os
import sys

# Präfixe von Image-Versionen, auf denen iOS-27.0-Simulatoren den Runner auslasten (#1081).
BROKEN_IMAGES = ("20261216.0451",)
RUNTIME_27_0 = "com.apple.CoreSimulator.SimRuntime.iOS-27-0"
RUNTIME_27_2 = "com.apple.CoreSimulator.SimRuntime.iOS-27-2"


def runtime_for(image: str | None) -> str:
    if image and any(image.startswith(prefix) for prefix in BROKEN_IMAGES):
        return RUNTIME_27_2
    return RUNTIME_27_0


def main() -> int:
    image = os.environ.get("ImageVersion") or ""
    runtime = runtime_for(image)
    print(runtime)
    print(f"image={image} runtime={runtime}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
