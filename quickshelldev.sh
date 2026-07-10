#!/bin/bash

if ! command -v entr &> /dev/null; then
    echo "Error: entr is not installed."
    exit 1
fi

if ! command -v quickshell &> /dev/null; then
    echo "Error: quickshell is not installed."
    exit 1
fi

WATCH_DIR="./quickshell"

MAIN_FILE="$WATCH_DIR/shell.qml"

if [ ! -d "$WATCH_DIR" ]; then
    echo "Error: Directory $WATCH_DIR does not exist."
    exit 1
fi

if [ ! -f "$MAIN_FILE" ]; then
    echo "Error: File $MAIN_FILE does not exist."
    exit 1
fi

run_quickshell() {
    echo "Starting quickshell..."
    pkill -f "quickshell -p $MAIN_FILE"
    quickshell -p "$MAIN_FILE" & 
    QS_PID=$!   
}

run_quickshell

echo "Watching for changes in $WATCH_DIR..."
find "$WATCH_DIR" -type f -name "*.qml" | entr -n -s \
    "echo 'File changed. Reloading...'; run_quickshell"

trap "kill $QS_PID 2>/dev/null; echo 'Stopped.'" EXIT