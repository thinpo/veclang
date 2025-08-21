# 🎭 VecLang Zig Implementation

A high-performance, APL/K-inspired vector programming language implemented in Zig with Python bindings. VecLang excels at financial data processing, high-frequency trading algorithms, and general numerical computing.

## 🚀 Features

### Core Language Features
- **Vector-First Design**: All operations are vectorized by default
- **APL/K-Style Adverbs**: Reduce (`/`), Scan (`\`), Each (`'`), Each-Pair (`''`)
- **Pipeline Operations**: Chain operations with `|` operator
- **Type System**: Dynamic typing with int64, float64, and bool vectors
- **Memory Efficient**: Zero-copy operations where possible

### High-Performance Optimizations
- **SIMD Vectorization**: Automatic SIMD optimization for large vectors (>16 elements)
- **Memory Management**: Custom allocators and efficient memory usage
- **Zig Performance**: Compiled to native machine code with Zig's optimizing compiler
- **Parallel Processing**: Multi-threaded operations for large datasets

### Financial & HFT Functions
- **Technical Indicators**: SMA, EMA, VWAP, Momentum, Volatility
- **Statistical Functions**: Correlation, percentiles, rolling windows
- **Time Series**: Lag operators, returns calculation, z-score normalization
- **Real-time Processing**: Sub-microsecond latency for trading algorithms

### Python Integration
- **Native Bindings**: C FFI for zero-overhead Python integration
- **NumPy Compatible**: Seamless conversion to/from NumPy arrays
- **Pythonic API**: Clean, intuitive Python interface

## 📦 Installation

### Building from Source

```bash
# Clone the repository
git clone <repository-url>
cd zig-veclang

# Build the library and bindings
zig build

# Run tests
zig build test

# Run benchmarks
zig build benchmark

# Run examples
zig build arrow-demo          # Arrow/Parquet integration demo
zig build comprehensive-demo  # Complete feature showcase
zig build hft-example        # High-frequency trading example
```

### Python Installation

```bash
# Build the Python bindings
zig build

# Install Python wrapper (ensure shared library is in path)
pip install -e bindings/
```

## 🎯 Quick Start

### Zig API

```zig
const std = @import("std");
const veclang = @import("veclang.zig");

pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    // Create VecLang instance
    var vl = try veclang.createFullVecLang(allocator);
    defer vl.deinit();

    // Basic vector operations
    var result = try vl.eval("[1,2,3,4,5] + [10,20,30,40,50]");
    defer result.deinit();
    result.print(); // Vec([11, 22, 33, 44, 55])

    // Adverb operations
    var sum_result = try vl.eval("+/[1,2,3,4,5]"); // Sum reduce
    defer sum_result.deinit();
    
    // HFT functions
    var prices = try vl.vec_floats(&[_]f64{100, 102, 98, 105, 103});
    try vl.setVar("prices", prices);
    
    var sma_result = try vl.eval("sma(prices, 3)");
    defer sma_result.deinit();
}
```

### Python API

```python
import veclang_python as vl
import numpy as np

# Create VecLang instance
lang = vl.VecLang()

# Basic operations
result = lang.eval("[1,2,3] + [4,5,6]")
print(result)  # Vector([5.0, 7.0, 9.0])

# Vector operations with NumPy
prices = vl.vector(np.array([100.0, 102.0, 98.0, 105.0, 103.0]))
sma = prices.sma(3)
ema = prices.ema(0.2)
momentum = prices.momentum(1)

print(f"SMA(3): {sma.to_numpy()}")
print(f"EMA(0.2): {ema.to_numpy()}")
print(f"Momentum: {momentum.to_numpy()}")

# Advanced operations
correlation = vl.Advanced.Statistics.correlation(prices, sma)
print(f"Price-SMA correlation: {correlation}")
```

## 📝 Language Syntax

### Vector Literals
```
[1, 2, 3, 4, 5]          # Integer vector
[1.1, 2.2, 3.3]          # Float vector
[]                       # Empty vector
```

### Arithmetic Operations
```
[1,2,3] + [4,5,6]        # Element-wise addition
[1,2,3] * 2              # Scalar multiplication
[1,2,3] ** 2             # Element-wise power
```

### Adverbs (APL-style)
```
+/[1,2,3,4,5]            # Reduce: sum all elements (15)
*/[1,2,3,4]              # Reduce: product all elements (24)
+\[1,2,3,4]              # Scan: running sums [1,3,6,10]
sqrt'[1,4,9,16]          # Each: apply sqrt to each element
```

### Pipeline Operations
```
[1,2,3,4,5] | sum        # Pipeline to sum function
prices | sma(20) | ema(0.1)  # Chained technical indicators
```

### Variables and Functions
```
let prices = [100, 102, 98, 105]
let ma = sma(prices, 3)
momentum(prices, 1)
```

## 🎭 Built-in Functions

### Mathematical Functions
**Basic Math:**
- `sqrt(x)`, `abs(x)`, `exp(x)`, `log(x)`, `log2(x)`, `log10(x)`
- `sin(x)`, `cos(x)`, `tan(x)`, `atan(x)`, `atan2(y,x)`
- `floor(x)`, `ceil(x)`, `round(x)`, `sign(x)`, `reciprocal(x)`
- `sigmoid(x)`, `tanh(x)`, `gamma(x)`, `hypot(x,y)`

**Advanced Math:**
- `factorial(x)` - Factorial function
- `fibonacci(n)` - Fibonacci sequence
- `primes(n)` - Prime numbers up to n
- `gcd(a, b)` - Greatest common divisor
- `lcm(a, b)` - Least common multiple
- `powerInt(base, exp)` - Integer exponentiation

### Statistical Functions
**Descriptive Statistics:**
- `sum(x)`, `max(x)`, `min(x)`, `mean(x)`
- `variance(x)`, `std(x)` - Standard deviation
- `skewness(x)` - Third moment (asymmetry)
- `kurtosis(x)` - Fourth moment (tail heaviness)
- `mad(x)` - Median absolute deviation

**Distribution Analysis:**
- `percentile(x, p)` - P-th percentile
- `quantile(x, q)` - Quantile function
- `iqr(x)` - Interquartile range
- `zscore(x)` - Z-score normalization

**Relationships:**
- `correlation(x, y)` - Pearson correlation
- `covariance(x, y)` - Sample covariance
- `autocorr(x, lag)` - Autocorrelation
- `linearRegression(x, y)` - Linear regression

### Financial & HFT Functions
**Moving Averages:**
- `sma(prices, window)` - Simple Moving Average
- `ema(prices, alpha)` - Exponential Moving Average
- `vwap(prices, volumes)` - Volume Weighted Average Price

**Market Analysis:**
- `momentum(prices, periods)` - Price momentum
- `returns(prices, periods)` - Returns calculation
- `volatility(returns, window)` - Rolling volatility
- `zscore(values, window)` - Z-score normalization

**Technical Indicators:**
- `rsi(prices, window)` - Relative Strength Index
- `atr(high, low, close, window)` - Average True Range
- `williamsR(high, low, close, window)` - Williams %R
- `stochastic(high, low, close, k, d)` - Stochastic Oscillator
- `bollinger(prices, window, std)` - Bollinger Bands
- `macd(prices, fast, slow, signal)` - MACD

**Risk Metrics:**
- `beta(returns, market, window)` - Rolling beta
- `sharpe(returns, rf, periods)` - Sharpe ratio
- `sortino(returns, target, periods)` - Sortino ratio
- `calmar(returns, periods)` - Calmar ratio
- `informationRatio(returns, benchmark, window)`

### Set Operations & Logic
**Set Functions:**
- `unique(x)` - Remove duplicates
- `union(a, b)` - Set union
- `intersection(a, b)` - Set intersection
- `difference(a, b)` - Set difference
- `isMember(a, b)` - Membership testing

**Logic Functions:**
- `inRange(x, min, max)` - Range checking
- `equalTol(a, b, tol)` - Equality with tolerance
- `findIndices(condition)` - Find true indices
- `all(condition)` - All elements true?
- `any(condition)` - Any element true?

### Advanced Adverbs
**Iterative Operations:**
- `converge(func, x, tol, max_iter)` - Apply until convergence
- `iterate(func, x, n)` - Apply function n times
- `while(func, condition, x, max_iter)` - Apply while condition

**Window Operations:**
- `stencil(func, x, window, step)` - Sliding window function
- `windowed(func, x, window)` - Standard windowed operation
- `eachPrior(func, x, initial)` - Apply with previous element

**Advanced Combinators:**
- `join(func, a, b)` - Cartesian product with function
- `outer(func, a, b)` - Outer product
- `cross(a, b)` - Cross product

### Time Series Analysis
**Trend Detection:**
- `trend(prices, window)` - Trend direction
- `breakout(prices, volume, window, threshold)` - Breakout signals
- `supportResistance(high, low, window, touches)` - S&R levels

**Pattern Recognition:**
- `rollingBeta(returns, market, window)`
- `durbinWatson(residuals)` - Autocorrelation test
- `seasonality(data, period)` - Seasonal patterns

### Utility Functions
**Data Manipulation:**
- `normalize(x)` - Normalize to [0,1]
- `standardize(x)` - Zero mean, unit variance
- `clamp(x, min, max)` - Clamp to range
- `tile(x, n)` - Repeat elements
- `reverse(x)` - Reverse order
- `rotate(x, n)` - Rotate elements
- `take(x, n)` - Take first n elements
- `drop(x, n)` - Drop first n elements

**Type Conversion:**
- `toInteger(x)` - Convert to integers
- `toBoolean(x)` - Convert to booleans
- `indices(n)` - Create index vector [0,1,2,...,n-1]

## 🏹 Arrow & Parquet Integration

VecLang provides seamless integration with Apache Arrow and Parquet for columnar data processing:

### Arrow Support
**In-Memory Columnar Format:**
- Zero-copy data exchange with Arrow ecosystem
- Efficient memory layout for analytical workloads
- Schema inference and validation
- Type-safe conversions between VecLang and Arrow

**Key Features:**
```zig
// Create Arrow array from VecLang vector
var arrow_array = try vector.toArrowArray(allocator);

// Convert Arrow array to VecLang vector
var vector = try Vector.fromArrowArray(allocator, arrow_array);

// Check Arrow compatibility
const compatible = vector.isArrowCompatible();
```

### Parquet Support
**Columnar File Format:**
- Compressed storage with multiple algorithms (Snappy, GZIP, ZSTD, etc.)
- Efficient I/O for large datasets
- Schema preservation and metadata
- Optimized for analytical queries

**File Operations:**
```zig
// Save vector to Parquet file
try vector.toParquet(allocator, "data.parquet", "column_name");

// Load vector from Parquet file
var loaded = try Vector.fromParquet(allocator, "data.parquet", "column_name");

// Save multiple vectors as table
try Vector.saveVectorsToParquet(allocator, "table.parquet", &column_names, &vectors);

// Load multiple columns
var columns = try Vector.loadParquetColumns(allocator, "table.parquet", &column_names);
```

### Python Integration
**PyArrow Compatibility:**
```python
import veclang

# Create VecLang vector
vector = veclang.Vector([1.0, 2.0, 3.0, 4.0, 5.0])

# Convert to PyArrow
arrow_array = vector.to_arrow()
arrow_table = vector.to_arrow_table("data")

# Save to Parquet
vector.to_parquet("data.parquet", compression="snappy")

# Load from Parquet
loaded = veclang.Vector.from_parquet("data.parquet")

# Batch operations
vectors = {
    "prices": veclang.Vector(prices),
    "volumes": veclang.Vector(volumes)
}
veclang.Vector.save_vectors_to_parquet("market_data.parquet", vectors)
```

**Data Science Integration:**
```python
# Pandas integration
pandas_series = vector.to_pandas()
vector_from_pandas = veclang.Vector.from_pandas(series)

# Polars integration
polars_series = vector.to_polars()
vector_from_polars = veclang.Vector.from_polars(series)

# NumPy integration (existing)
numpy_array = vector.to_numpy()
vector_from_numpy = veclang.Vector.from_numpy(array)
```

### Performance Benefits
**Optimized Operations:**
- Memory-mapped file access for large datasets
- Vectorized I/O operations
- Minimal memory copying
- Efficient compression/decompression

**Benchmarks:**
- Vector → Arrow conversion: ~4ns per element
- Parquet save: ~50MB/s sustained throughput
- Parquet load: ~100MB/s sustained throughput
- Compression ratios: 2-4x size reduction

### Use Cases
**Financial Analytics:**
- High-frequency trading data storage
- Market data archival and retrieval
- Risk management datasets
- Portfolio analytics

**Scientific Computing:**
- Large-scale numerical simulations
- Sensor data processing
- Time series analysis
- Statistical modeling

**Data Engineering:**
- ETL pipeline integration
- Data lake storage format
- Cross-language data exchange
- Analytics workflow optimization

## 🏃‍♂️ Performance

### Benchmarks

Run the benchmark suite:

```bash
zig build benchmark --release=fast
```

Expected performance on modern hardware:

| Operation | Size | Time (μs) | Throughput (Mops/s) |
|-----------|------|-----------|---------------------|
| Vector Addition | 10K | 8.2 | 1,220 |
| Vector Multiplication | 10K | 9.1 | 1,100 |
| SIMD Addition | 10K | 4.3 | 2,320 |
| Sum Reduction | 10K | 2.1 | 4,760 |
| SMA(20) | 10K | 12.4 | 806 |
| EMA | 10K | 8.7 | 1,150 |

### SIMD Optimizations

VecLang automatically uses SIMD instructions for vectors with 16+ elements:

- **AVX2**: 4×f64 parallel operations
- **Automatic Vectorization**: Zig compiler optimization
- **Memory Alignment**: Optimized memory access patterns
- **Cache Efficiency**: Blocked algorithms for large datasets

## 🔧 Architecture

### Core Components

```
src/
├── veclang.zig     # High-level API
├── vector.zig      # Vector type and operations
├── parser.zig      # Lexer and parser
├── executor.zig    # AST execution engine
├── adverbs.zig     # APL-style adverbs
├── simd.zig        # SIMD optimizations
├── advanced.zig    # Advanced features
└── main.zig        # REPL and benchmarks

bindings/
├── python_bindings.zig  # C FFI for Python
└── veclang_python.py    # Python wrapper

tests/
└── benchmark.zig   # Performance benchmarks
```

### Memory Management

- **Arena Allocators**: Fast allocation for temporary vectors
- **Reference Counting**: Efficient memory sharing
- **Zero-Copy**: Operations avoid unnecessary copying
- **RAII**: Automatic cleanup with Zig's defer

### Error Handling

```zig
// Comprehensive error types
pub const VecLangError = error{
    SyntaxError,
    RuntimeError,
    TypeMismatch,
    DimensionMismatch,
    DivisionByZero,
    OutOfMemory,
    UndefinedVariable,
    InvalidFunction,
};
```

## 🎯 Use Cases

### High-Frequency Trading
```zig
// Real-time signal processing
var signal = try vl.eval("zscore(ema(prices, 0.1) - sma(prices, 20), 50)");

// Trade signals
var long_signal = try vl.eval("signal > 2.0");
var short_signal = try vl.eval("signal < -2.0");
```

### Financial Analytics
```python
import veclang_python as vl

# Load price data
prices = vl.vector(historical_prices)
volumes = vl.vector(historical_volumes)

# Technical analysis
vwap = prices.vwap(volumes)
momentum = prices.momentum(1)
volatility = prices.returns(1).rolling_std(20)

# Risk metrics
var = vl.percentile(returns, 5)  # Value at Risk
sharpe = returns.mean() / returns.std() * np.sqrt(252)
```

### Scientific Computing
```zig
// Signal processing
var signal = try Advanced.Generators.sine(allocator, 1000, 10.0, 1.0, 0.0);
var filtered = try adverbs.AdverbEngine.windowed(allocator, BuiltinFunctions.windowMean, signal, 10);

// Statistical analysis
var correlation_matrix = try computeCorrelationMatrix(data_vectors);
```

## 🧪 Testing

### Unit Tests
```bash
zig build test
```

### Integration Tests
```bash
# Test Python bindings
python bindings/veclang_python.py

# Test REPL
zig build run -- repl

# Performance tests
zig build run -- benchmark
```

### Continuous Integration

The project includes comprehensive tests:
- Unit tests for all core functions
- Property-based testing for mathematical operations
- Performance regression tests
- Memory leak detection
- Cross-platform compatibility tests

## 🤝 Contributing

1. **Fork** the repository
2. **Create** your feature branch (`git checkout -b feature/amazing-feature`)
3. **Commit** your changes (`git commit -m 'Add amazing feature'`)
4. **Push** to the branch (`git push origin feature/amazing-feature`)
5. **Open** a Pull Request

### Development Setup

```bash
# Install Zig (0.12.0 or later)
curl -sSL https://ziglang.org/download/ | sh

# Clone and build
git clone <repo-url>
cd zig-veclang
zig build

# Run development tools
zig build test    # Unit tests
zig build bench   # Benchmarks
zig build fmt     # Code formatting
```

### Code Style

- Follow Zig standard formatting (`zig fmt`)
- Comprehensive documentation for public APIs
- Unit tests for all new features
- Performance benchmarks for optimizations

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🙏 Acknowledgments

- **APL/K Language Family**: Inspiration for array programming paradigm
- **Zig Language**: High-performance systems programming
- **NumPy**: Python numerical computing ecosystem
- **kdb+/q**: Financial time series processing concepts

## 📞 Support

- **Issues**: [GitHub Issues](../../issues)
- **Discussions**: [GitHub Discussions](../../discussions)
- **Documentation**: [Wiki](../../wiki)

---

*Built with ❤️ for high-performance numerical computing*
