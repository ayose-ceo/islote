#!/bin/bash
# Genera los datos y lleva el proyecto al servidor. No borra nada allí ni pisa archivos más nuevos.
#   SERVIDOR=usuario@equipo herramientas/subir.sh
set -euo pipefail
cd "$(dirname "$0")/.."
: "${SERVIDOR:?Pon SERVIDOR=usuario@equipo}"
python3 herramientas/generar.py
rsync -azu --exclude .DS_Store --exclude .git --exclude xcuserdata --exclude __pycache__ ./ "$SERVIDOR:islote/"
echo "Subido a $SERVIDOR:islote"
