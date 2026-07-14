#!/bin/bash
# Shell script for running long_doc_qa.py with multiple concurrency levels
# 1. Full output -> benchmark_detail.txt
# 2. Filtered key metrics -> benchmark_result.txt
# Usage: ./run_benchmark.sh --model <model> --num-documents 8 --document-length 20000 \
#          --output-len 100 --repeat-count 2 --repeat-mode tile \
#          --max-inflight-requests 2 4 8 --host localhost --port 8000

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PYTHON_SCRIPT="$SCRIPT_DIR/long_doc_qa.py"
DETAIL_FILE="$SCRIPT_DIR/benchmark_detail.txt"
RESULT_FILE="$SCRIPT_DIR/benchmark_result.txt"

# Default values
MODEL=""
NUM_DOCUMENTS=""
DOCUMENT_LENGTH=""
OUTPUT_LEN=""
REPEAT_COUNT=""
REPEAT_MODE="tile"
MAX_INFLIGHT_REQUESTS=()
HOST=""
PORT=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --model)
            MODEL="$2"; shift 2 ;;
        --num-documents)
            NUM_DOCUMENTS="$2"; shift 2 ;;
        --document-length)
            DOCUMENT_LENGTH="$2"; shift 2 ;;
        --output-len)
            OUTPUT_LEN="$2"; shift 2 ;;
        --repeat-count)
            REPEAT_COUNT="$2"; shift 2 ;;
        --repeat-mode)
            REPEAT_MODE="$2"; shift 2 ;;
        --max-inflight-requests)
            shift
            while [[ $# -gt 0 && ! "$1" =~ ^-- ]]; do
                MAX_INFLIGHT_REQUESTS+=("$1")
                shift
            done
            ;;
        --host)
            HOST="$2"; shift 2 ;;
        --port)
            PORT="$2"; shift 2 ;;
        *)
            echo "Unknown option: $1"; exit 1 ;;
    esac
done

# Validate required parameters
if [[ -z "$MODEL" ]]; then
    echo "Error: --model is required"
    exit 1
fi
if [[ ${#MAX_INFLIGHT_REQUESTS[@]} -eq 0 ]]; then
    echo "Error: --max-inflight-requests requires at least one value"
    exit 1
fi

# Build common arguments
COMMON_ARGS=()
[[ -n "$NUM_DOCUMENTS" ]] && COMMON_ARGS+=(--num-documents "$NUM_DOCUMENTS")
[[ -n "$DOCUMENT_LENGTH" ]] && COMMON_ARGS+=(--document-length "$DOCUMENT_LENGTH")
[[ -n "$OUTPUT_LEN" ]] && COMMON_ARGS+=(--output-len "$OUTPUT_LEN")
[[ -n "$REPEAT_COUNT" ]] && COMMON_ARGS+=(--repeat-count "$REPEAT_COUNT")
[[ -n "$REPEAT_MODE" ]] && COMMON_ARGS+=(--repeat-mode "$REPEAT_MODE")
[[ -n "$HOST" ]] && COMMON_ARGS+=(--host "$HOST")
[[ -n "$PORT" ]] && COMMON_ARGS+=(--port "$PORT")
COMMON_ARGS+=(--model "$MODEL")

HEADER="==========================================
  Long Document QA Benchmark
==========================================
  Model:              $MODEL
  Num documents:      ${NUM_DOCUMENTS:-default}
  Document length:    ${DOCUMENT_LENGTH:-default}
  Output length:      ${OUTPUT_LEN:-default}
  Repeat count:       ${REPEAT_COUNT:-default}
  Repeat mode:        $REPEAT_MODE
  Host:               ${HOST:-default}
  Port:               ${PORT:-default}
  Concurrency levels: ${MAX_INFLIGHT_REQUESTS[*]}
=========================================="

echo "$HEADER"
# Init both files with header
echo "$HEADER" > "$DETAIL_FILE"
echo "$HEADER" > "$RESULT_FILE"

# Grep pattern: keep lines with key metrics
KEY_PATTERN="Warmup round|Query round|BENCHMARK RESULTS|mean TTFT|time:|prompt count|TPS|Using base URL"

for concurrency in "${MAX_INFLIGHT_REQUESTS[@]}"; do
    SEPARATOR="
>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
  Running with max-inflight-requests = $concurrency
>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>"
    echo "$SEPARATOR"
    echo "$SEPARATOR" >> "$DETAIL_FILE"

    # Record line count before Python runs
    start_line=$(wc -l < "$DETAIL_FILE")

    # Step 1: Run Python, full output to detail file only (-u for unbuffered)
    python3 -u "$PYTHON_SCRIPT" "${COMMON_ARGS[@]}" --max-inflight-requests "$concurrency" >> "$DETAIL_FILE" 2>&1
    EXIT_CODE=$?

    # Step 2: Extract key lines from this run's output only
    key_output=$(tail -n +"$((start_line + 1))" "$DETAIL_FILE" | grep -E "$KEY_PATTERN")

    echo "$key_output"
    echo "$key_output" >> "$RESULT_FILE"

    if [[ $EXIT_CODE -ne 0 ]]; then
        ERR_MSG="Error: Benchmark failed for max-inflight-requests=$concurrency (exit code: $EXIT_CODE)"
        echo "$ERR_MSG"
        echo "$ERR_MSG" >> "$RESULT_FILE"
        echo "$ERR_MSG" >> "$DETAIL_FILE"
    fi

    FOOTER="<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<
  Finished max-inflight-requests = $concurrency
<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<"
    echo "$FOOTER"
    echo "$FOOTER" >> "$DETAIL_FILE"
    echo "$FOOTER" >> "$RESULT_FILE"
done

FOOTER_ALL="
==========================================
  All benchmarks completed!
  Detail log saved to: $DETAIL_FILE
  Results saved to: $RESULT_FILE
=========================================="
echo "$FOOTER_ALL"
echo "$FOOTER_ALL" >> "$DETAIL_FILE"
echo "$FOOTER_ALL" >> "$RESULT_FILE"
