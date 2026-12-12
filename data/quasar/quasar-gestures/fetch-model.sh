#!/bin/bash
# Модель кисти для mediapipe Tasks. В git её нет: 7,8 МБ двоичного файла,
# который в любой момент можно взять заново.
set -eu
cd "$(dirname "$0")"
mkdir -p models
curl -fsSL -o models/hand_landmarker.task \
  https://storage.googleapis.com/mediapipe-models/hand_landmarker/hand_landmarker/float16/1/hand_landmarker.task
echo "модель на месте: $(du -h models/hand_landmarker.task | cut -f1)"
