# Long Document QA Benchmark

基于 vLLM 的长文档问答吞吐量基准测试工具，支持多并发级别循环压测，自动计算 TTFT、Input/Output/Total TPS 等关键性能指标。

## 文件说明

| 文件 | 说明 |
|------|------|
| `long_doc_qa.py` | 核心基准测试脚本，向 vLLM 服务器发送长文档问答请求并采集性能数据 |
| `run_benchmark.sh` | 批量压测脚本，支持设置多个并发级别循环测试，输出两份日志 |

## 快速开始

### 环境依赖

- Python 3.8+
- openai (`pip install openai`)
- pandas (`pip install pandas`)

### 运行压测

```bash
./run_benchmark.sh \
  --model Qwen3-14B \
  --num-documents 8 \
  --document-length 20000 \
  --output-len 100 \
  --repeat-count 2 \
  --repeat-mode tile \
  --max-inflight-requests 2 4 8 16 \
  --host localhost \
  --port 8000
```

## 参数说明

### run_benchmark.sh 参数

| 参数 | 必填 | 默认值 | 说明 |
|------|------|--------|------|
| `--model` | 是 | - | 模型名称，如 `Qwen3-14B` |
| `--num-documents` | 否 | 8 | 测试文档数量 |
| `--document-length` | 否 | 20000 | 每个文档的 token 长度 |
| `--output-len` | 否 | 100 | 每个 prompt 生成的最大 token 数 |
| `--repeat-count` | 否 | 2 | 每个 prompt 重复次数 |
| `--repeat-mode` | 否 | tile | 重复模式: `random` / `tile` / `interleave` |
| `--max-inflight-requests` | 是 | - | 并发请求数，支持多个值，如 `2 4 8 16` |
| `--host` | 否 | localhost | vLLM 服务器地址 |
| `--port` | 否 | 8000 | vLLM 服务器端口 |

### 重复模式说明

| 模式 | 行为 | 示例 (输入 [1,2,3], repeat=2) |
|------|------|------|
| `random` | 重复后随机打乱 | [2, 1, 3, 1, 3, 2] |
| `tile` | 整体顺序重复 | [1, 2, 3, 1, 2, 3] |
| `interleave` | 逐个连续重复 | [1, 1, 2, 2, 3, 3] |

## 输出文件

运行后生成两份日志文件：

| 文件 | 内容 |
|------|------|
| `benchmark_detail.txt` | 完整原始日志，包含所有请求详情、响应内容 |
| `benchmark_result.txt` | 关键指标摘要，仅包含 TTFT、TPS、耗时等核心数据 |

### result 文件输出示例

```
Warmup round mean TTFT: 2.345s
Warmup round time: 15.678s
Warmup round prompt count: 8
Warmup round successful prompt count: 8
Warmup round input TPS: 8529.123 tokens/s (Input Tokens / TTFT)
Warmup round output TPS: 42.567 tokens/s (Output Tokens / Decode Time)
Warmup round total TPS: 10234.891 tokens/s (160800 tokens)

=== BENCHMARK RESULTS ===
Query round mean TTFT: 0.521s
Query round time: 8.234s
Query round prompt count: 16
Query round successful prompt count: 16
Query round input TPS: 38412.456 tokens/s (Input Tokens / TTFT)
Query round output TPS: 48.123 tokens/s (Output Tokens / Decode Time)
Query round total TPS: 39050.789 tokens/s (321600 tokens)
```

## TPS 计算公式

| 指标 | 公式 | 说明 |
|------|------|------|
| **Input TPS** | `Input Tokens / TTFT` | 预填充阶段吞吐量，TTFT 为首字延迟 |
| **Output TPS** | `Output Tokens / Decode Time` | 解码阶段吞吐量，Decode Time = 总延迟 - TTFT |
| **Total TPS** | `(Input + Output Tokens) / Wall-clock Time` | 基于实际耗时的聚合吞吐量 |

其中：
- **TTFT (Time to First Token)**：从发送请求到收到第一个 token 的时间
- **Decode Time**：从第一个 token 到请求结束的时间
- **Wall-clock Time**：整个测试轮次的真实耗时

## 使用示例

### 单并发测试

```bash
./run_benchmark.sh \
  --model Qwen3-14B \
  --num-documents 2 \
  --document-length 20000 \
  --output-len 100 \
  --repeat-count 2 \
  --repeat-mode tile \
  --max-inflight-requests 2 \
  --host localhost \
  --port 8000
```

### 多并发循环压测

依次测试 2、4、8、16 并发，对比不同并发下的性能表现：

```bash
./run_benchmark.sh \
  --model Qwen3-14B \
  --num-documents 8 \
  --document-length 20000 \
  --output-len 100 \
  --repeat-count 2 \
  --repeat-mode tile \
  --max-inflight-requests 2 4 8 16 \
  --host localhost \
  --port 8000
```

### 仅使用 long_doc_qa.py

```bash
python3 long_doc_qa.py \
  --model Qwen3-14B \
  --num-documents 8 \
  --document-length 20000 \
  --output-len 100 \
  --repeat-count 2 \
  --repeat-mode tile \
  --max-inflight-requests 4 \
  --host localhost \
  --port 8000 \
  --json-output
```

`--json-output` 会以单行 JSON 输出汇总结果，适合脚本解析。
