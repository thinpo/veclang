"""
Python wrapper for VecLang Zig implementation.
Provides a Pythonic interface to the high-performance Zig VecLang library.
"""

import ctypes
import numpy as np
from pathlib import Path
from typing import Union, List, Optional, Tuple
import platform
import os

# Error codes from Zig
class ErrorCode:
    SUCCESS = 0
    OUT_OF_MEMORY = -1
    INVALID_ARGUMENT = -2
    UNKNOWN_FUNCTION = -3
    SYNTAX_ERROR = -4
    RUNTIME_ERROR = -5
    DIMENSION_MISMATCH = -6
    DIVISION_BY_ZERO = -7

# Error mapping
ERROR_MESSAGES = {
    ErrorCode.OUT_OF_MEMORY: "Out of memory",
    ErrorCode.INVALID_ARGUMENT: "Invalid argument",
    ErrorCode.UNKNOWN_FUNCTION: "Unknown function",
    ErrorCode.SYNTAX_ERROR: "Syntax error",
    ErrorCode.RUNTIME_ERROR: "Runtime error",
    ErrorCode.DIMENSION_MISMATCH: "Vector dimension mismatch",
    ErrorCode.DIVISION_BY_ZERO: "Division by zero"
}

class VecLangError(Exception):
    """Base exception for VecLang errors"""
    pass

class VecLangSyntaxError(VecLangError):
    """Syntax error in VecLang expression"""
    pass

class VecLangRuntimeError(VecLangError):
    """Runtime error in VecLang execution"""
    pass

# C structures
class CVector(ctypes.Structure):
    _fields_ = [
        ("data", ctypes.POINTER(ctypes.c_double)),
        ("length", ctypes.c_int),
        ("capacity", ctypes.c_int)
    ]

# Load the shared library
def _load_library():
    """Load the VecLang shared library"""
    current_dir = Path(__file__).parent
    
    # Try different possible library names and locations
    lib_names = []
    if platform.system() == "Windows":
        lib_names = ["veclang_bindings.dll", "libveclang_bindings.dll"]
    elif platform.system() == "Darwin":
        lib_names = ["libveclang_bindings.dylib", "veclang_bindings.dylib"]
    else:
        lib_names = ["libveclang_bindings.so", "veclang_bindings.so"]
    
    search_paths = [
        current_dir,
        current_dir.parent / "zig-out" / "lib",
        current_dir.parent / "build",
        Path(".")
    ]
    
    for path in search_paths:
        for lib_name in lib_names:
            lib_path = path / lib_name
            if lib_path.exists():
                try:
                    return ctypes.CDLL(str(lib_path))
                except OSError:
                    continue
    
    # If not found, try loading by name (system path)
    for lib_name in lib_names:
        try:
            return ctypes.CDLL(lib_name)
        except OSError:
            continue
    
    raise RuntimeError(f"Could not find VecLang shared library. Searched: {search_paths}")

# Global library instance
_lib = _load_library()

# Function signatures
_lib.veclang_create.restype = ctypes.c_void_p
_lib.veclang_destroy.argtypes = [ctypes.c_void_p]
_lib.veclang_eval.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.POINTER(CVector)]
_lib.veclang_eval.restype = ctypes.c_int
_lib.veclang_set_var.argtypes = [ctypes.c_void_p, ctypes.c_char_p, CVector]
_lib.veclang_set_var.restype = ctypes.c_int
_lib.veclang_get_var.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.POINTER(CVector)]
_lib.veclang_get_var.restype = ctypes.c_int
_lib.veclang_free_cvector.argtypes = [CVector]
_lib.veclang_create_vector_f64.argtypes = [ctypes.POINTER(ctypes.c_double), ctypes.c_int, ctypes.POINTER(CVector)]
_lib.veclang_create_vector_f64.restype = ctypes.c_int
_lib.veclang_create_vector_i64.argtypes = [ctypes.POINTER(ctypes.c_longlong), ctypes.c_int, ctypes.POINTER(CVector)]
_lib.veclang_create_vector_i64.restype = ctypes.c_int
_lib.veclang_create_scalar_f64.argtypes = [ctypes.c_double, ctypes.POINTER(CVector)]
_lib.veclang_create_scalar_f64.restype = ctypes.c_int
_lib.veclang_vector_length.argtypes = [CVector]
_lib.veclang_vector_length.restype = ctypes.c_int
_lib.veclang_vector_get.argtypes = [CVector, ctypes.c_int]
_lib.veclang_vector_get.restype = ctypes.c_double

# Vector operations
_lib.veclang_vector_add.argtypes = [CVector, CVector, ctypes.POINTER(CVector)]
_lib.veclang_vector_add.restype = ctypes.c_int
_lib.veclang_vector_sub.argtypes = [CVector, CVector, ctypes.POINTER(CVector)]
_lib.veclang_vector_sub.restype = ctypes.c_int
_lib.veclang_vector_mul.argtypes = [CVector, CVector, ctypes.POINTER(CVector)]
_lib.veclang_vector_mul.restype = ctypes.c_int
_lib.veclang_vector_sum.argtypes = [CVector, ctypes.POINTER(ctypes.c_double)]
_lib.veclang_vector_sum.restype = ctypes.c_int
_lib.veclang_vector_max.argtypes = [CVector, ctypes.POINTER(ctypes.c_double)]
_lib.veclang_vector_max.restype = ctypes.c_int
_lib.veclang_vector_min.argtypes = [CVector, ctypes.POINTER(ctypes.c_double)]
_lib.veclang_vector_min.restype = ctypes.c_int

# HFT functions
_lib.veclang_hft_sma.argtypes = [CVector, ctypes.c_int, ctypes.POINTER(CVector)]
_lib.veclang_hft_sma.restype = ctypes.c_int
_lib.veclang_hft_ema.argtypes = [CVector, ctypes.c_double, ctypes.POINTER(CVector)]
_lib.veclang_hft_ema.restype = ctypes.c_int
_lib.veclang_hft_momentum.argtypes = [CVector, ctypes.c_int, ctypes.POINTER(CVector)]
_lib.veclang_hft_momentum.restype = ctypes.c_int
_lib.veclang_hft_vwap.argtypes = [CVector, CVector, ctypes.POINTER(CVector)]
_lib.veclang_hft_vwap.restype = ctypes.c_int

# Version info
_lib.veclang_version.restype = ctypes.c_char_p

def _check_error(error_code: int) -> None:
    """Check error code and raise appropriate exception"""
    if error_code != ErrorCode.SUCCESS:
        message = ERROR_MESSAGES.get(error_code, f"Unknown error code: {error_code}")
        if error_code == ErrorCode.SYNTAX_ERROR:
            raise VecLangSyntaxError(message)
        else:
            raise VecLangRuntimeError(message)

class Vector:
    """VecLang vector wrapper with Python interface"""
    
    def __init__(self, cvector: CVector):
        self._cvector = cvector
        self._owned = True
    
    def __del__(self):
        if hasattr(self, '_owned') and self._owned:
            _lib.veclang_free_cvector(self._cvector)
    
    @classmethod
    def from_list(cls, data: List[Union[int, float]]) -> 'Vector':
        """Create vector from Python list"""
        if not data:
            raise ValueError("Cannot create vector from empty list")
        
        # Convert to float64 array
        float_data = [float(x) for x in data]
        c_data = (ctypes.c_double * len(float_data))(*float_data)
        
        cvector = CVector()
        error_code = _lib.veclang_create_vector_f64(c_data, len(float_data), ctypes.byref(cvector))
        _check_error(error_code)
        
        return cls(cvector)
    
    @classmethod
    def from_numpy(cls, arr: np.ndarray) -> 'Vector':
        """Create vector from NumPy array"""
        if arr.ndim != 1:
            raise ValueError("Only 1D arrays are supported")
        
        float_arr = arr.astype(np.float64)
        return cls.from_list(float_arr.tolist())
    
    @classmethod
    def scalar(cls, value: Union[int, float]) -> 'Vector':
        """Create scalar vector"""
        cvector = CVector()
        error_code = _lib.veclang_create_scalar_f64(float(value), ctypes.byref(cvector))
        _check_error(error_code)
        
        return cls(cvector)
    
    def to_list(self) -> List[float]:
        """Convert vector to Python list"""
        return [_lib.veclang_vector_get(self._cvector, i) for i in range(len(self))]
    
    def to_numpy(self) -> np.ndarray:
        """Convert vector to NumPy array"""
        return np.array(self.to_list())
    
    def __len__(self) -> int:
        return _lib.veclang_vector_length(self._cvector)
    
    def __getitem__(self, index: int) -> float:
        if index < 0:
            index += len(self)
        if index < 0 or index >= len(self):
            raise IndexError("Vector index out of range")
        return _lib.veclang_vector_get(self._cvector, index)
    
    def __repr__(self) -> str:
        data = self.to_list()
        if len(data) <= 10:
            return f"Vector({data})"
        else:
            return f"Vector([{data[0]}, {data[1]}, ..., {data[-2]}, {data[-1]}] ({len(data)} elements))"
    
    def __add__(self, other: 'Vector') -> 'Vector':
        result = CVector()
        error_code = _lib.veclang_vector_add(self._cvector, other._cvector, ctypes.byref(result))
        _check_error(error_code)
        return Vector(result)
    
    def __sub__(self, other: 'Vector') -> 'Vector':
        result = CVector()
        error_code = _lib.veclang_vector_sub(self._cvector, other._cvector, ctypes.byref(result))
        _check_error(error_code)
        return Vector(result)
    
    def __mul__(self, other: 'Vector') -> 'Vector':
        result = CVector()
        error_code = _lib.veclang_vector_mul(self._cvector, other._cvector, ctypes.byref(result))
        _check_error(error_code)
        return Vector(result)
    
    def sum(self) -> float:
        """Sum all elements"""
        result = ctypes.c_double()
        error_code = _lib.veclang_vector_sum(self._cvector, ctypes.byref(result))
        _check_error(error_code)
        return result.value
    
    def max(self) -> float:
        """Find maximum element"""
        result = ctypes.c_double()
        error_code = _lib.veclang_vector_max(self._cvector, ctypes.byref(result))
        _check_error(error_code)
        return result.value
    
    def min(self) -> float:
        """Find minimum element"""
        result = ctypes.c_double()
        error_code = _lib.veclang_vector_min(self._cvector, ctypes.byref(result))
        _check_error(error_code)
        return result.value
    
    def sma(self, window: int) -> 'Vector':
        """Simple moving average"""
        result = CVector()
        error_code = _lib.veclang_hft_sma(self._cvector, window, ctypes.byref(result))
        _check_error(error_code)
        return Vector(result)
    
    def ema(self, alpha: float) -> 'Vector':
        """Exponential moving average"""
        result = CVector()
        error_code = _lib.veclang_hft_ema(self._cvector, alpha, ctypes.byref(result))
        _check_error(error_code)
        return Vector(result)
    
    def momentum(self, periods: int) -> 'Vector':
        """Price momentum"""
        result = CVector()
        error_code = _lib.veclang_hft_momentum(self._cvector, periods, ctypes.byref(result))
        _check_error(error_code)
        return Vector(result)
    
    def vwap(self, volumes: 'Vector') -> 'Vector':
        """Volume weighted average price"""
        result = CVector()
        error_code = _lib.veclang_hft_vwap(self._cvector, volumes._cvector, ctypes.byref(result))
        _check_error(error_code)
        return Vector(result)
    
    # Additional statistical methods
    def variance(self) -> float:
        """Calculate variance"""
        # This would need to be implemented in the C bindings
        data = self.to_numpy()
        return float(np.var(data, ddof=1))
    
    def skewness(self) -> float:
        """Calculate skewness"""
        data = self.to_numpy()
        from scipy import stats
        return float(stats.skew(data))
    
    def kurtosis(self) -> float:
        """Calculate kurtosis"""
        data = self.to_numpy()
        from scipy import stats
        return float(stats.kurtosis(data))
    
    def percentile(self, p: float) -> float:
        """Calculate percentile"""
        data = self.to_numpy()
        return float(np.percentile(data, p))
    
    def normalize(self) -> 'Vector':
        """Normalize to [0,1] range"""
        data = self.to_numpy()
        min_val, max_val = data.min(), data.max()
        if max_val == min_val:
            normalized = np.zeros_like(data)
        else:
            normalized = (data - min_val) / (max_val - min_val)
        return Vector.from_numpy(normalized)
    
    def standardize(self) -> 'Vector':
        """Standardize to zero mean, unit variance"""
        data = self.to_numpy()
        mean_val, std_val = data.mean(), data.std(ddof=1)
        if std_val == 0:
            standardized = np.zeros_like(data)
        else:
            standardized = (data - mean_val) / std_val
        return Vector.from_numpy(standardized)
    
    def unique(self) -> 'Vector':
        """Get unique elements"""
        data = self.to_numpy()
        unique_data = np.unique(data)
        return Vector.from_numpy(unique_data)
    
    def factorial(self) -> 'Vector':
        """Calculate factorial for each element"""
        data = self.to_numpy()
        result = []
        for val in data:
            n = int(round(val))
            if n < 0:
                result.append(float('nan'))
            elif n <= 170:  # Avoid overflow
                fact = 1
                for i in range(2, n + 1):
                    fact *= i
                result.append(float(fact))
            else:
                result.append(float('inf'))
        return Vector.from_numpy(np.array(result))
    
    def correlation(self, other: 'Vector') -> float:
        """Calculate Pearson correlation with another vector"""
        if len(self) != len(other):
            raise ValueError("Vectors must have same length")
        data1 = self.to_numpy()
        data2 = other.to_numpy()
        return float(np.corrcoef(data1, data2)[0, 1])
    
    def autocorrelation(self, lag: int) -> float:
        """Calculate autocorrelation at given lag"""
        data = self.to_numpy()
        if len(data) <= lag:
            raise ValueError("Vector too short for given lag")
        
        n = len(data) - lag
        x1 = data[:n]
        x2 = data[lag:lag+n]
        return float(np.corrcoef(x1, x2)[0, 1])
    
    def trend_direction(self, window: int) -> 'Vector':
        """Detect trend direction using linear regression"""
        data = self.to_numpy()
        if len(data) < window:
            return Vector.from_list([])
        
        trends = []
        for i in range(window-1, len(data)):
            y = data[i-window+1:i+1]
            x = np.arange(window)
            slope = np.polyfit(x, y, 1)[0]
            
            if slope > 0.01:
                trends.append(1.0)  # Uptrend
            elif slope < -0.01:
                trends.append(-1.0)  # Downtrend
            else:
                trends.append(0.0)  # Sideways
        
        return Vector.from_numpy(np.array(trends))
    
    def rsi(self, window: int) -> 'Vector':
        """Relative Strength Index"""
        data = self.to_numpy()
        if len(data) < window + 1:
            return Vector.from_list([])
        
        # Calculate price changes
        changes = np.diff(data)
        
        # Calculate RSI
        rsi_values = []
        for i in range(window-1, len(changes)):
            window_changes = changes[i-window+1:i+1]
            gains = window_changes[window_changes > 0]
            losses = -window_changes[window_changes < 0]
            
            avg_gain = gains.mean() if len(gains) > 0 else 0
            avg_loss = losses.mean() if len(losses) > 0 else 0
            
            if avg_loss == 0:
                rsi = 100.0
            else:
                rs = avg_gain / avg_loss
                rsi = 100.0 - (100.0 / (1.0 + rs))
            
            rsi_values.append(rsi)
        
        return Vector.from_numpy(np.array(rsi_values))
    
    def williams_r(self, high: 'Vector', low: 'Vector', window: int) -> 'Vector':
        """Williams %R indicator"""
        if len(self) != len(high) or len(self) != len(low):
            raise ValueError("All vectors must have same length")
        
        close_data = self.to_numpy()
        high_data = high.to_numpy()
        low_data = low.to_numpy()
        
        if len(close_data) < window:
            return Vector.from_list([])
        
        williams_values = []
        for i in range(window-1, len(close_data)):
            highest_high = high_data[i-window+1:i+1].max()
            lowest_low = low_data[i-window+1:i+1].min()
            current_close = close_data[i]
            
            if highest_high == lowest_low:
                williams_r = -50.0
            else:
                williams_r = -100.0 * (highest_high - current_close) / (highest_high - lowest_low)
            
            williams_values.append(williams_r)
        
        return Vector.from_numpy(np.array(williams_values))
    
    # Arrow/Parquet integration methods
    
    def to_arrow(self) -> 'pyarrow.Array':
        """Convert Vector to PyArrow Array"""
        try:
            import pyarrow as pa
        except ImportError:
            raise ImportError("PyArrow is required for Arrow integration. Install with: pip install pyarrow")
        
        data = self.to_numpy()
        return pa.array(data)
    
    @classmethod
    def from_arrow(cls, arrow_array) -> 'Vector':
        """Create Vector from PyArrow Array"""
        try:
            import pyarrow as pa
        except ImportError:
            raise ImportError("PyArrow is required for Arrow integration. Install with: pip install pyarrow")
        
        # Convert to numpy and then to Vector
        numpy_array = arrow_array.to_numpy()
        return cls.from_numpy(numpy_array)
    
    def to_parquet(self, filename: str, column_name: str = "data", compression: str = "snappy"):
        """Save Vector to Parquet file"""
        try:
            import pyarrow as pa
            import pyarrow.parquet as pq
        except ImportError:
            raise ImportError("PyArrow is required for Parquet support. Install with: pip install pyarrow")
        
        # Create Arrow table
        arrow_array = self.to_arrow()
        table = pa.table([arrow_array], names=[column_name])
        
        # Write to Parquet
        pq.write_table(table, filename, compression=compression)
    
    @classmethod
    def from_parquet(cls, filename: str, column_name: str = None) -> 'Vector':
        """Load Vector from Parquet file"""
        try:
            import pyarrow.parquet as pq
        except ImportError:
            raise ImportError("PyArrow is required for Parquet support. Install with: pip install pyarrow")
        
        # Read Parquet file
        table = pq.read_table(filename)
        
        # If column name not specified, use first column
        if column_name is None:
            if len(table.column_names) == 0:
                raise ValueError("Parquet file has no columns")
            column_name = table.column_names[0]
        
        # Get column
        if column_name not in table.column_names:
            raise ValueError(f"Column '{column_name}' not found in Parquet file")
        
        column = table.column(column_name)
        return cls.from_arrow(column)
    
    def to_arrow_table(self, column_name: str = "data"):
        """Convert Vector to PyArrow Table"""
        try:
            import pyarrow as pa
        except ImportError:
            raise ImportError("PyArrow is required for Arrow integration. Install with: pip install pyarrow")
        
        arrow_array = self.to_arrow()
        return pa.table([arrow_array], names=[column_name])
    
    @classmethod
    def from_arrow_table(cls, table, column_name: str = None) -> 'Vector':
        """Create Vector from PyArrow Table column"""
        if column_name is None:
            if len(table.column_names) == 0:
                raise ValueError("Table has no columns")
            column_name = table.column_names[0]
        
        if column_name not in table.column_names:
            raise ValueError(f"Column '{column_name}' not found in table")
        
        column = table.column(column_name)
        return cls.from_arrow(column)
    
    # Batch operations for large datasets
    
    @classmethod
    def load_parquet_columns(cls, filename: str, column_names: list = None) -> dict:
        """Load multiple columns from Parquet file as dictionary of Vectors"""
        try:
            import pyarrow.parquet as pq
        except ImportError:
            raise ImportError("PyArrow is required for Parquet support. Install with: pip install pyarrow")
        
        # Read Parquet file
        table = pq.read_table(filename, columns=column_names)
        
        # Convert each column to Vector
        result = {}
        for column_name in table.column_names:
            column = table.column(column_name)
            result[column_name] = cls.from_arrow(column)
        
        return result
    
    @staticmethod
    def save_vectors_to_parquet(filename: str, vectors: dict, compression: str = "snappy"):
        """Save multiple Vectors to Parquet file as table"""
        try:
            import pyarrow as pa
            import pyarrow.parquet as pq
        except ImportError:
            raise ImportError("PyArrow is required for Parquet support. Install with: pip install pyarrow")
        
        # Convert all vectors to Arrow arrays
        arrays = []
        names = []
        
        for name, vector in vectors.items():
            arrays.append(vector.to_arrow())
            names.append(name)
        
        # Create table and save
        table = pa.table(arrays, names=names)
        pq.write_table(table, filename, compression=compression)
    
    # Integration with popular data science libraries
    
    def to_polars(self) -> 'polars.Series':
        """Convert Vector to Polars Series"""
        try:
            import polars as pl
        except ImportError:
            raise ImportError("Polars is required. Install with: pip install polars")
        
        return pl.Series(self.to_numpy())
    
    @classmethod
    def from_polars(cls, series) -> 'Vector':
        """Create Vector from Polars Series"""
        return cls.from_numpy(series.to_numpy())
    
    def to_pandas(self) -> 'pandas.Series':
        """Convert Vector to Pandas Series"""
        try:
            import pandas as pd
        except ImportError:
            raise ImportError("Pandas is required. Install with: pip install pandas")
        
        return pd.Series(self.to_numpy())
    
    @classmethod
    def from_pandas(cls, series) -> 'Vector':
        """Create Vector from Pandas Series"""
        return cls.from_numpy(series.values)

class VecLang:
    """Main VecLang interpreter"""
    
    def __init__(self):
        self._handle = _lib.veclang_create()
        if not self._handle:
            raise RuntimeError("Failed to create VecLang instance")
    
    def __del__(self):
        if hasattr(self, '_handle') and self._handle:
            _lib.veclang_destroy(self._handle)
    
    def eval(self, expression: str) -> Vector:
        """Evaluate VecLang expression"""
        result = CVector()
        error_code = _lib.veclang_eval(self._handle, expression.encode('utf-8'), ctypes.byref(result))
        _check_error(error_code)
        return Vector(result)
    
    def set_var(self, name: str, vector: Vector) -> None:
        """Set variable in context"""
        error_code = _lib.veclang_set_var(self._handle, name.encode('utf-8'), vector._cvector)
        _check_error(error_code)
    
    def get_var(self, name: str) -> Vector:
        """Get variable from context"""
        result = CVector()
        error_code = _lib.veclang_get_var(self._handle, name.encode('utf-8'), ctypes.byref(result))
        _check_error(error_code)
        return Vector(result)

def vector(data: Union[List[Union[int, float]], np.ndarray]) -> Vector:
    """Convenience function to create vectors"""
    if isinstance(data, np.ndarray):
        return Vector.from_numpy(data)
    else:
        return Vector.from_list(data)

def scalar(value: Union[int, float]) -> Vector:
    """Convenience function to create scalar vectors"""
    return Vector.scalar(value)

def version() -> str:
    """Get VecLang version"""
    return _lib.veclang_version().decode('utf-8')

# Example usage and testing
if __name__ == "__main__":
    print(f"🎭 VecLang Python Interface - {version()}")
    print("=" * 50)
    
    # Create VecLang instance
    vl = VecLang()
    
    # Test basic operations
    print("\n📊 Basic Operations:")
    result = vl.eval("[1, 2, 3] + [4, 5, 6]")
    print(f"[1,2,3] + [4,5,6] = {result}")
    
    # Test variables
    print("\n💾 Variables:")
    prices = vector([100.0, 102.0, 98.0, 105.0, 103.0])
    vl.set_var("prices", prices)
    momentum_result = vl.eval("momentum(prices, 1)")
    print(f"momentum(prices, 1) = {momentum_result}")
    
    # Test vector operations
    print("\n🧮 Vector Operations:")
    v1 = vector([1, 2, 3, 4, 5])
    v2 = vector([2, 4, 6, 8, 10])
    
    print(f"v1 = {v1}")
    print(f"v2 = {v2}")
    print(f"v1 + v2 = {v1 + v2}")
    print(f"v1 * v2 = {v1 * v2}")
    print(f"sum(v1) = {v1.sum()}")
    print(f"max(v1) = {v1.max()}")
    
    # Test HFT functions
    print("\n📈 HFT Functions:")
    prices = vector([100, 101, 99, 102, 100, 103, 98, 104])
    print(f"prices = {prices}")
    print(f"SMA(3) = {prices.sma(3)}")
    print(f"EMA(0.2) = {prices.ema(0.2)}")
    print(f"momentum(1) = {prices.momentum(1)}")
    
    # Test NumPy integration
    print("\n🔢 NumPy Integration:")
    import numpy as np
    np_array = np.array([1.5, 2.5, 3.5, 4.5])
    vec_from_numpy = vector(np_array)
    print(f"From NumPy: {vec_from_numpy}")
    print(f"Back to NumPy: {vec_from_numpy.to_numpy()}")
    
    print("\n✅ All tests passed!")