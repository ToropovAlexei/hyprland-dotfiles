#!/usr/bin/env bash

if command -v nvidia-smi >/dev/null; then
    nvidia-smi --id=0 --query-gpu=utilization.gpu --format=csv,noheader,nounits 2>/dev/null
fi
