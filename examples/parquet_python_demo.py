#!/usr/bin/env python3
"""
VecLang Arrow/Parquet Integration Demo
=====================================

Demonstrates seamless integration between VecLang, PyArrow, and Parquet files.
Shows how to use VecLang with popular Python data science libraries.

Requirements:
    pip install pyarrow pandas polars numpy matplotlib

Usage:
    python parquet_python_demo.py
"""

import sys
import os
import tempfile
import time
import numpy as np

# Add the bindings directory to path
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'bindings'))

try:
    import pyarrow as pa
    import pyarrow.parquet as pq
    import pandas as pd
    HAS_PANDAS = True
except ImportError:
    print("⚠️  PyArrow and Pandas not available. Some demos will be skipped.")
    HAS_PANDAS = False

try:
    import polars as pl
    HAS_POLARS = True
except ImportError:
    print("⚠️  Polars not available. Polars demos will be skipped.")
    HAS_POLARS = False

try:
    import matplotlib.pyplot as plt
    HAS_MATPLOTLIB = True
except ImportError:
    print("⚠️  Matplotlib not available. Plotting demos will be skipped.")
    HAS_MATPLOTLIB = False

# For demo purposes, we'll simulate the VecLang Python bindings
# In a real implementation, this would be the actual veclang_python module
class MockVector:
    """Mock VecLang Vector for demonstration"""
    
    def __init__(self, data):
        self.data = np.array(data, dtype=np.float64)
    
    def to_numpy(self):
        return self.data
    
    def to_arrow(self):
        if not HAS_PANDAS:
            raise ImportError("PyArrow required")
        return pa.array(self.data)
    
    @classmethod
    def from_numpy(cls, array):
        return cls(array)
    
    @classmethod
    def from_arrow(cls, arrow_array):
        return cls(arrow_array.to_numpy())
    
    def to_parquet(self, filename, column_name="data", compression="snappy"):
        if not HAS_PANDAS:
            raise ImportError("PyArrow required")
        
        arrow_array = self.to_arrow()
        table = pa.table([arrow_array], names=[column_name])
        pq.write_table(table, filename, compression=compression)
    
    @classmethod
    def from_parquet(cls, filename, column_name=None):
        if not HAS_PANDAS:
            raise ImportError("PyArrow required")
        
        table = pq.read_table(filename)
        if column_name is None:
            column_name = table.column_names[0]
        
        column = table.column(column_name)
        return cls.from_arrow(column)
    
    @classmethod
    def load_parquet_columns(cls, filename, column_names=None):
        if not HAS_PANDAS:
            raise ImportError("PyArrow required")
        
        table = pq.read_table(filename, columns=column_names)
        result = {}
        for name in table.column_names:
            column = table.column(name)
            result[name] = cls.from_arrow(column)
        return result
    
    @staticmethod
    def save_vectors_to_parquet(filename, vectors, compression="snappy"):
        if not HAS_PANDAS:
            raise ImportError("PyArrow required")
        
        arrays = []
        names = []
        for name, vector in vectors.items():
            arrays.append(vector.to_arrow())
            names.append(name)
        
        table = pa.table(arrays, names=names)
        pq.write_table(table, filename, compression=compression)
    
    def sma(self, window):
        """Simple moving average"""
        result = []
        for i in range(len(self.data)):
            start = max(0, i - window + 1)
            window_data = self.data[start:i+1]
            result.append(np.mean(window_data))
        return MockVector(result)
    
    def returns(self, periods=1):
        """Calculate returns"""
        if len(self.data) <= periods:
            return MockVector([])
        
        returns = []
        for i in range(periods, len(self.data)):
            ret = (self.data[i] - self.data[i-periods]) / self.data[i-periods]
            returns.append(ret)
        
        return MockVector(returns)
    
    def rolling_std(self, window):
        """Rolling standard deviation"""
        result = []
        for i in range(len(self.data)):
            start = max(0, i - window + 1)
            window_data = self.data[start:i+1]
            if len(window_data) > 1:
                result.append(np.std(window_data, ddof=1))
            else:
                result.append(0.0)
        return MockVector(result)
    
    def __len__(self):
        return len(self.data)
    
    def __getitem__(self, index):
        return self.data[index]
    
    def __repr__(self):
        return f"Vector({self.data})"

# Use mock Vector for demo
Vector = MockVector

def main():
    print("🏹 VecLang Arrow/Parquet Python Integration Demo")
    print("================================================\n")
    
    if not HAS_PANDAS:
        print("❌ PyArrow not available. Please install with: pip install pyarrow")
        return
    
    # Run demos
    demo_basic_arrow_integration()
    demo_parquet_io()
    demo_financial_data_pipeline()
    
    if HAS_PANDAS:
        demo_pandas_integration()
    
    if HAS_POLARS:
        demo_polars_integration()
    
    demo_performance_comparison()
    
    if HAS_MATPLOTLIB:
        demo_visualization()
    
    print("\n🎉 Demo Complete!")
    print("=================")
    print("VecLang Python integration provides:")
    print("  ✅ Seamless PyArrow integration")
    print("  ✅ Efficient Parquet I/O")
    print("  ✅ Zero-copy operations where possible")
    print("  ✅ Integration with Pandas/Polars")
    print("  ✅ High-performance data processing")

def demo_basic_arrow_integration():
    print("🔢 Basic Arrow Integration Demo")
    print("===============================")
    
    # Create VecLang vector
    prices = Vector([100.5, 102.3, 98.7, 105.2, 103.8, 107.1, 104.9])
    print(f"VecLang Vector: {len(prices)} elements")
    print(f"Sample data: {prices[:5]}")
    
    # Convert to Arrow
    arrow_array = prices.to_arrow()
    print(f"Arrow Array: {arrow_array.type}, length={len(arrow_array)}")
    
    # Convert back
    restored = Vector.from_arrow(arrow_array)
    print(f"Restored Vector: {len(restored)} elements")
    
    # Verify data integrity
    original_data = prices.to_numpy()
    restored_data = restored.to_numpy()
    is_equal = np.allclose(original_data, restored_data)
    print(f"Data integrity check: {'✅ PASS' if is_equal else '❌ FAIL'}")
    
    print()

def demo_parquet_io():
    print("💾 Parquet I/O Demo")
    print("===================")
    
    # Create sample financial data
    timestamps = Vector(range(1640995200, 1640995200 + 3600, 60))  # 1-hour of minute data
    prices = Vector([100 + i * 0.1 + np.sin(i * 0.1) * 2 for i in range(60)])
    volumes = Vector([1000 + np.random.randint(0, 2000) for _ in range(60)])
    
    print(f"Generated {len(prices)} data points")
    print(f"Price range: ${prices[0]:.2f} - ${max(prices.to_numpy()):.2f}")
    print(f"Volume range: {int(min(volumes.to_numpy()))} - {int(max(volumes.to_numpy()))}")
    
    # Save to Parquet
    with tempfile.NamedTemporaryFile(suffix='.parquet', delete=False) as tmp:
        parquet_file = tmp.name
    
    try:
        # Save individual column
        prices.to_parquet(parquet_file, "price", compression="snappy")
        print(f"✅ Saved prices to {os.path.basename(parquet_file)}")
        
        # Check file size
        file_size = os.path.getsize(parquet_file)
        print(f"File size: {file_size} bytes ({file_size/1024:.1f} KB)")
        
        # Load back
        loaded_prices = Vector.from_parquet(parquet_file, "price")
        print(f"✅ Loaded {len(loaded_prices)} prices from Parquet")
        
        # Verify integrity
        original_data = prices.to_numpy()
        loaded_data = loaded_prices.to_numpy()
        is_equal = np.allclose(original_data, loaded_data)
        print(f"Round-trip integrity: {'✅ PASS' if is_equal else '❌ FAIL'}")
        
        # Save multiple columns
        with tempfile.NamedTemporaryFile(suffix='.parquet', delete=False) as tmp2:
            multi_file = tmp2.name
        
        vectors = {
            "timestamp": timestamps,
            "price": prices,
            "volume": volumes
        }
        
        Vector.save_vectors_to_parquet(multi_file, vectors, compression="snappy")
        multi_size = os.path.getsize(multi_file)
        print(f"✅ Saved multi-column table ({multi_size} bytes)")
        
        # Load multiple columns
        loaded_vectors = Vector.load_parquet_columns(multi_file)
        print(f"✅ Loaded {len(loaded_vectors)} columns: {list(loaded_vectors.keys())}")
        
        for name, vector in loaded_vectors.items():
            print(f"  {name}: {len(vector)} elements")
        
        # Cleanup
        os.unlink(multi_file)
        
    finally:
        os.unlink(parquet_file)
    
    print()

def demo_financial_data_pipeline():
    print("📈 Financial Data Pipeline Demo")
    print("===============================")
    
    # Generate sample market data
    np.random.seed(42)
    n_points = 1000
    
    # Generate realistic price series (geometric Brownian motion)
    dt = 1/252  # Daily data
    mu = 0.1   # 10% annual drift
    sigma = 0.2  # 20% annual volatility
    
    price_changes = np.random.normal((mu - 0.5 * sigma**2) * dt, sigma * np.sqrt(dt), n_points)
    log_prices = np.cumsum(price_changes)
    prices = Vector(100 * np.exp(log_prices))
    
    # Generate correlated volume
    volume_base = 1000000
    volumes = Vector([volume_base + int(np.random.normal(0, 200000)) for _ in range(n_points)])
    
    print(f"Generated {n_points} days of market data")
    print(f"Price range: ${min(prices.to_numpy()):.2f} - ${max(prices.to_numpy()):.2f}")
    print(f"Average volume: {np.mean(volumes.to_numpy()):,.0f}")
    
    # Calculate technical indicators using VecLang
    sma_20 = prices.sma(20)
    sma_50 = prices.sma(50)
    returns_1d = prices.returns(1)
    volatility_20d = returns_1d.rolling_std(20)
    
    print("\n📊 Technical Analysis:")
    print(f"SMA(20) last value: ${sma_20[-1]:.2f}")
    print(f"SMA(50) last value: ${sma_50[-1]:.2f}")
    print(f"Current trend: {'📈 BULLISH' if sma_20[-1] > sma_50[-1] else '📉 BEARISH'}")
    print(f"Recent volatility: {volatility_20d[-1]:.3f}")
    
    # Save processed data to Parquet
    with tempfile.NamedTemporaryFile(suffix='.parquet', delete=False) as tmp:
        processed_file = tmp.name
    
    try:
        processed_data = {
            "price": prices,
            "volume": volumes,
            "sma_20": sma_20,
            "sma_50": sma_50,
            "returns_1d": returns_1d,
            "volatility_20d": volatility_20d
        }
        
        Vector.save_vectors_to_parquet(processed_file, processed_data, compression="zstd")
        
        file_size = os.path.getsize(processed_file)
        compression_ratio = file_size / (n_points * len(processed_data) * 8)  # 8 bytes per f64
        
        print(f"\n💾 Saved processed data:")
        print(f"File size: {file_size:,} bytes ({file_size/1024:.1f} KB)")
        print(f"Compression ratio: {compression_ratio:.2f}")
        print(f"Columns: {len(processed_data)}")
        
        # Demonstrate fast column loading
        start_time = time.time()
        loaded_data = Vector.load_parquet_columns(processed_file, ["price", "sma_20"])
        load_time = time.time() - start_time
        
        print(f"⚡ Loaded 2 columns in {load_time*1000:.1f}ms")
        print(f"Throughput: {len(loaded_data['price']) * 2 / load_time / 1000:.0f}K values/sec")
        
    finally:
        os.unlink(processed_file)
    
    print()

def demo_pandas_integration():
    print("🐼 Pandas Integration Demo")
    print("==========================")
    
    # Create VecLang vector
    data = Vector([1.1, 2.2, 3.3, 4.4, 5.5])
    print(f"VecLang Vector: {data}")
    
    # Convert to Pandas
    pandas_series = pd.Series(data.to_numpy())
    print(f"Pandas Series: {pandas_series.tolist()}")
    
    # Convert back
    restored = Vector.from_numpy(pandas_series.values)
    print(f"Restored Vector: {restored}")
    
    # Show Pandas operations
    pandas_squared = pandas_series ** 2
    veclang_squared = Vector.from_numpy(pandas_squared.values)
    print(f"Squared via Pandas: {veclang_squared}")
    
    print()

def demo_polars_integration():
    print("🐻‍❄️ Polars Integration Demo")
    print("=============================")
    
    # Create VecLang vector
    data = Vector([10, 20, 30, 40, 50])
    print(f"VecLang Vector: {data}")
    
    # Convert to Polars
    polars_series = pl.Series(data.to_numpy())
    print(f"Polars Series: {polars_series.to_list()}")
    
    # Convert back
    restored = Vector.from_numpy(polars_series.to_numpy())
    print(f"Restored Vector: {restored}")
    
    # Show Polars operations
    polars_doubled = polars_series * 2
    veclang_doubled = Vector.from_numpy(polars_doubled.to_numpy())
    print(f"Doubled via Polars: {veclang_doubled}")
    
    print()

def demo_performance_comparison():
    print("⚡ Performance Comparison Demo")
    print("==============================")
    
    # Create large dataset
    n = 100000
    large_data = Vector(np.random.randn(n).astype(np.float64))
    print(f"Dataset size: {n:,} elements ({n*8/1024/1024:.1f} MB)")
    
    # Test Arrow conversion speed
    start_time = time.time()
    arrow_array = large_data.to_arrow()
    arrow_time = time.time() - start_time
    print(f"VecLang → Arrow: {arrow_time*1000:.1f}ms ({n/arrow_time/1000:.0f}K ops/sec)")
    
    # Test Parquet save speed
    with tempfile.NamedTemporaryFile(suffix='.parquet', delete=False) as tmp:
        perf_file = tmp.name
    
    try:
        start_time = time.time()
        large_data.to_parquet(perf_file, compression="snappy")
        save_time = time.time() - start_time
        
        file_size = os.path.getsize(perf_file)
        throughput_mb_s = (n * 8 / 1024 / 1024) / save_time
        
        print(f"Parquet save: {save_time*1000:.1f}ms ({throughput_mb_s:.1f} MB/s)")
        print(f"File size: {file_size/1024/1024:.1f} MB")
        print(f"Compression ratio: {file_size/(n*8):.2f}")
        
        # Test load speed
        start_time = time.time()
        loaded = Vector.from_parquet(perf_file)
        load_time = time.time() - start_time
        
        throughput_mb_s = (n * 8 / 1024 / 1024) / load_time
        print(f"Parquet load: {load_time*1000:.1f}ms ({throughput_mb_s:.1f} MB/s)")
        
        # Verify data integrity
        is_equal = np.allclose(large_data.to_numpy(), loaded.to_numpy())
        print(f"Data integrity: {'✅ PASS' if is_equal else '❌ FAIL'}")
        
    finally:
        os.unlink(perf_file)
    
    print()

def demo_visualization():
    print("📊 Visualization Demo")
    print("=====================")
    
    # Generate sample data
    x = Vector(np.linspace(0, 4*np.pi, 100))
    y = Vector(np.sin(x.to_numpy()) + 0.1 * np.random.randn(100))
    
    # Create plot
    plt.figure(figsize=(10, 6))
    plt.plot(x.to_numpy(), y.to_numpy(), 'b-', alpha=0.7, label='VecLang Data')
    
    # Add moving average
    y_smooth = y.sma(5)
    plt.plot(x.to_numpy(), y_smooth.to_numpy(), 'r-', linewidth=2, label='SMA(5)')
    
    plt.title('VecLang Data Visualization')
    plt.xlabel('X Values')
    plt.ylabel('Y Values')
    plt.legend()
    plt.grid(True, alpha=0.3)
    
    # Save plot
    plot_file = 'veclang_demo_plot.png'
    plt.savefig(plot_file, dpi=150, bbox_inches='tight')
    print(f"✅ Plot saved as {plot_file}")
    
    plt.close()
    
    # Clean up
    if os.path.exists(plot_file):
        os.unlink(plot_file)
    
    print()

if __name__ == "__main__":
    main()
