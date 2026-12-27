#!/bin/bash

set -e

export SHELL="${SHELL:-/bin/bash}"

export VENV="${VENV:-/v}"

if [ ! -f "$VENV/bin/activate" ]; then
  mkdir -p "$VENV"
  python3 -m venv "$VENV"
fi

. $VENV/bin/activate
python -m pip install -U pip setuptools wheel build

python -m pip install \
  pwntools capstone keystone-engine unicorn angr frida-tools lief \
  z3-solver pycryptodome cryptography construct

python -m pip install pyopencl

python -m pip install scapy pycrate ptpython

python -m pip install aiofiles bm25s

python -m pip install Pillow opencv-python-headless rapidocr-onnxruntime

python -m pip install -U pymupdf pymupdf4llm pdfplumber pypdf PyPDF2 markdownify md2pdf[cli]

python -m pip install -U "Nuitka[all]"

python -m pip install -U conan

python -m pip install plyvel

python -m pip install lancedb
