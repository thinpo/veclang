const std = @import("std");
const Vector = @import("vector.zig").Vector;
const Allocator = std.mem.Allocator;
const testing = std.testing;

/// Function pointer type for binary operations
pub const BinaryFn = *const fn (f64, f64) f64;

/// Function pointer type for unary operations
pub const UnaryFn = *const fn (f64) f64;

/// Adverb operations engine - high performance implementation
pub const AdverbEngine = struct {
    /// Reduce operation (/) - fold vector into single value
    pub fn reduce(allocator: Allocator, func: BinaryFn, vector: Vector) !Vector {
        if (vector.len() == 0) {
            return Vector.fromInt(allocator, 0);
        }

        if (vector.len() == 1) {
            return vector.clone();
        }

        var result = vector.getFloatAt(0);
        for (1..vector.len()) |i| {
            result = func(result, vector.getFloatAt(i));
        }

        // Return integer if result is whole number and original was integers
        if (vector.getType() == .int64 and result == @floor(result)) {
            return Vector.fromInt(allocator, @intFromFloat(result));
        } else {
            return Vector.fromFloat(allocator, result);
        }
    }

    /// Scan operation (\) - running accumulation
    pub fn scan(allocator: Allocator, func: BinaryFn, vector: Vector) !Vector {
        if (vector.len() == 0) {
            return Vector.init(allocator, vector.getType());
        }

        if (vector.len() == 1) {
            return vector.clone();
        }

        var result = Vector.init(allocator, .float64);
        try result.data.float64.ensureCapacity(vector.len());

        var accumulator = vector.getFloatAt(0);
        try result.data.float64.append(accumulator);

        for (1..vector.len()) |i| {
            accumulator = func(accumulator, vector.getFloatAt(i));
            try result.data.float64.append(accumulator);
        }

        return result;
    }

    /// Each operation (') - apply function to each element
    pub fn each(allocator: Allocator, func: UnaryFn, vector: Vector) !Vector {
        var result = Vector.init(allocator, .float64);
        try result.data.float64.ensureCapacity(vector.len());

        for (0..vector.len()) |i| {
            const val = vector.getFloatAt(i);
            try result.data.float64.append(func(val));
        }

        return result;
    }

    /// Each-pair operation ('') - apply function to adjacent elements
    pub fn eachPair(allocator: Allocator, func: BinaryFn, vector: Vector) !Vector {
        if (vector.len() < 2) {
            return Vector.init(allocator, .float64);
        }

        var result = Vector.init(allocator, .float64);
        try result.data.float64.ensureCapacity(vector.len() - 1);

        for (0..vector.len() - 1) |i| {
            const a = vector.getFloatAt(i);
            const b = vector.getFloatAt(i + 1);
            try result.data.float64.append(func(a, b));
        }

        return result;
    }

    /// Each-prior operation - apply function with previous element
    pub fn eachPrior(allocator: Allocator, func: BinaryFn, vector: Vector, initial: ?f64) !Vector {
        if (vector.len() == 0) {
            return Vector.init(allocator, .float64);
        }

        var result = Vector.init(allocator, .float64);
        try result.data.float64.ensureCapacity(vector.len());

        if (initial) |init_val| {
            // With initial value, apply function to all elements
            var prev = init_val;
            for (0..vector.len()) |i| {
                const current = vector.getFloatAt(i);
                try result.data.float64.append(func(current, prev));
                prev = current;
            }
        } else {
            // Without initial, first element is itself, then apply function
            try result.data.float64.append(vector.getFloatAt(0));

            for (1..vector.len()) |i| {
                const current = vector.getFloatAt(i);
                const prev = vector.getFloatAt(i - 1);
                try result.data.float64.append(func(current, prev));
            }
        }

        return result;
    }

    /// Converge operation - apply function until result stabilizes
    pub fn converge(allocator: Allocator, func: UnaryFn, vector: Vector, tolerance: f64, max_iterations: usize) !Vector {
        var current = try vector.clone();
        var iteration: usize = 0;

        while (iteration < max_iterations) {
            var next = try each(allocator, func, current);
            defer next.deinit();

            // Check convergence
            var converged = true;
            if (current.len() == next.len()) {
                for (0..current.len()) |i| {
                    if (@abs(current.getFloatAt(i) - next.getFloatAt(i)) > tolerance) {
                        converged = false;
                        break;
                    }
                }
            } else {
                converged = false;
            }

            current.deinit();
            current = try next.clone();

            if (converged) break;
            iteration += 1;
        }

        return current;
    }

    /// Iterate operation - apply function n times
    pub fn iterate(allocator: Allocator, func: UnaryFn, vector: Vector, n: usize) !Vector {
        var current = try vector.clone();

        for (0..n) |_| {
            const next = try each(allocator, func, current);
            current.deinit();
            current = next;
        }

        return current;
    }

    /// While operation - apply function while condition is true
    pub fn whileCondition(allocator: Allocator, func: UnaryFn, condition: UnaryFn, vector: Vector, max_iterations: usize) !Vector {
        var current = try vector.clone();
        var iteration: usize = 0;

        while (iteration < max_iterations) {
            // Check condition on all elements
            var cond_result = try each(allocator, condition, current);
            defer cond_result.deinit();

            var should_continue = false;
            for (0..cond_result.len()) |i| {
                if (cond_result.getFloatAt(i) != 0.0) {
                    should_continue = true;
                    break;
                }
            }

            if (!should_continue) break;

            const next = try each(allocator, func, current);
            current.deinit();
            current = next;
            iteration += 1;
        }

        return current;
    }

    /// Stencil operation - sliding window with custom function
    pub fn stencil(allocator: Allocator, stencil_func: *const fn ([]const f64) f64, vector: Vector, window_size: usize, step: usize) !Vector {
        if (vector.len() < window_size) {
            return Vector.init(allocator, .float64);
        }

        var result = Vector.init(allocator, .float64);
        const output_len = (vector.len() - window_size) / step + 1;
        try result.data.float64.ensureCapacity(output_len);

        var window_buf = try allocator.alloc(f64, window_size);
        defer allocator.free(window_buf);

        var i: usize = 0;
        while (i + window_size <= vector.len()) : (i += step) {
            // Fill window buffer
            for (0..window_size) |j| {
                window_buf[j] = vector.getFloatAt(i + j);
            }

            const result_val = stencil_func(window_buf);
            try result.data.float64.append(result_val);
        }

        return result;
    }

    /// Join operation - combine two vectors with a function
    pub fn join(allocator: Allocator, func: BinaryFn, left: Vector, right: Vector) !Vector {
        var result = Vector.init(allocator, .float64);
        const result_len = left.len() * right.len();
        try result.data.float64.ensureCapacity(result_len);

        for (0..left.len()) |i| {
            for (0..right.len()) |j| {
                const val = func(left.getFloatAt(i), right.getFloatAt(j));
                try result.data.float64.append(val);
            }
        }

        return result;
    }

    /// Cross product of two vectors
    pub fn cross(allocator: Allocator, left: Vector, right: Vector) !Vector {
        return join(allocator, BuiltinFunctions.mul, left, right);
    }

    /// Windowed operation - apply function to sliding windows
    pub fn windowed(allocator: Allocator, func: *const fn ([]const f64) f64, vector: Vector, window_size: usize) !Vector {
        if (vector.len() < window_size) {
            return Vector.init(allocator, .float64);
        }

        var result = Vector.init(allocator, .float64);
        try result.data.float64.ensureCapacity(vector.len() - window_size + 1);

        // Create temporary buffer for window data
        var window_buf = try allocator.alloc(f64, window_size);
        defer allocator.free(window_buf);

        for (0..vector.len() - window_size + 1) |i| {
            // Fill window buffer
            for (0..window_size) |j| {
                window_buf[j] = vector.getFloatAt(i + j);
            }

            const window_result = func(window_buf);
            try result.data.float64.append(window_result);
        }

        return result;
    }

    /// Outer product - cartesian product of two vectors with function
    pub fn outer(allocator: Allocator, func: BinaryFn, left: Vector, right: Vector) !Vector {
        var result = Vector.init(allocator, .float64);
        const total_size = left.len() * right.len();
        try result.data.float64.ensureCapacity(total_size);

        for (0..left.len()) |i| {
            for (0..right.len()) |j| {
                const a = left.getFloatAt(i);
                const b = right.getFloatAt(j);
                try result.data.float64.append(func(a, b));
            }
        }

        return result;
    }
};

/// Built-in function library for adverbs
pub const BuiltinFunctions = struct {

    // Binary functions
    pub fn add(a: f64, b: f64) f64 {
        return a + b;
    }
    pub fn sub(a: f64, b: f64) f64 {
        return a - b;
    }
    pub fn mul(a: f64, b: f64) f64 {
        return a * b;
    }
    pub fn div(a: f64, b: f64) f64 {
        return a / b;
    }
    pub fn mod(a: f64, b: f64) f64 {
        return @mod(a, b);
    }
    pub fn pow(a: f64, b: f64) f64 {
        return std.math.pow(f64, a, b);
    }

    pub fn max2(a: f64, b: f64) f64 {
        return @max(a, b);
    }
    pub fn min2(a: f64, b: f64) f64 {
        return @min(a, b);
    }

    pub fn eq(a: f64, b: f64) f64 {
        return if (a == b) 1.0 else 0.0;
    }
    pub fn ne(a: f64, b: f64) f64 {
        return if (a != b) 1.0 else 0.0;
    }
    pub fn lt(a: f64, b: f64) f64 {
        return if (a < b) 1.0 else 0.0;
    }
    pub fn le(a: f64, b: f64) f64 {
        return if (a <= b) 1.0 else 0.0;
    }
    pub fn gt(a: f64, b: f64) f64 {
        return if (a > b) 1.0 else 0.0;
    }
    pub fn ge(a: f64, b: f64) f64 {
        return if (a >= b) 1.0 else 0.0;
    }

    // Unary functions
    pub fn sqrt(x: f64) f64 {
        return std.math.sqrt(x);
    }
    pub fn abs(x: f64) f64 {
        return @abs(x);
    }
    pub fn sqr(x: f64) f64 {
        return x * x;
    }
    pub fn log(x: f64) f64 {
        return std.math.log(f64, std.math.e, x);
    }
    pub fn exp(x: f64) f64 {
        return std.math.exp(x);
    }
    pub fn sin(x: f64) f64 {
        return std.math.sin(x);
    }
    pub fn cos(x: f64) f64 {
        return std.math.cos(x);
    }
    pub fn tan(x: f64) f64 {
        return std.math.tan(x);
    }
    pub fn floor(x: f64) f64 {
        return @floor(x);
    }
    pub fn ceil(x: f64) f64 {
        return @ceil(x);
    }
    pub fn round(x: f64) f64 {
        return @round(x);
    }
    pub fn neg(x: f64) f64 {
        return -x;
    }

    // More mathematical functions
    pub fn reciprocal(x: f64) f64 {
        return if (x == 0.0) std.math.inf(f64) else 1.0 / x;
    }

    pub fn sign(x: f64) f64 {
        if (x > 0.0) return 1.0;
        if (x < 0.0) return -1.0;
        return 0.0;
    }

    pub fn sigmoid(x: f64) f64 {
        return 1.0 / (1.0 + std.math.exp(-x));
    }

    pub fn tanh(x: f64) f64 {
        return std.math.tanh(x);
    }

    pub fn atan(x: f64) f64 {
        return std.math.atan(x);
    }

    pub fn atan2(y: f64, x: f64) f64 {
        return std.math.atan2(y, x);
    }

    pub fn hypot(x: f64, y: f64) f64 {
        return std.math.hypot(x, y);
    }

    pub fn gamma(x: f64) f64 {
        return std.math.gamma(x);
    }

    pub fn log10(x: f64) f64 {
        return std.math.log10(x);
    }

    pub fn log2(x: f64) f64 {
        return std.math.log2(x);
    }

    pub fn exp2(x: f64) f64 {
        return std.math.exp2(x);
    }

    pub fn exp10(x: f64) f64 {
        return std.math.pow(f64, 10.0, x);
    }

    pub fn clamp01(x: f64) f64 {
        return @max(0.0, @min(1.0, x));
    }

    pub fn degrees(x: f64) f64 {
        return x * 180.0 / std.math.pi;
    }

    pub fn radians(x: f64) f64 {
        return x * std.math.pi / 180.0;
    }

    pub fn frac(x: f64) f64 {
        return x - @floor(x);
    }

    // Statistical helper functions
    pub fn square(x: f64) f64 {
        return x * x;
    }

    pub fn cube(x: f64) f64 {
        return x * x * x;
    }

    pub fn isFinite(x: f64) f64 {
        return if (std.math.isFinite(x)) 1.0 else 0.0;
    }

    pub fn isNaN(x: f64) f64 {
        return if (std.math.isNan(x)) 1.0 else 0.0;
    }

    pub fn isInf(x: f64) f64 {
        return if (std.math.isInf(x)) 1.0 else 0.0;
    }

    // Logic functions
    pub fn logicalAnd(x: f64, y: f64) f64 {
        return if (x != 0.0 and y != 0.0) 1.0 else 0.0;
    }

    pub fn logicalOr(x: f64, y: f64) f64 {
        return if (x != 0.0 or y != 0.0) 1.0 else 0.0;
    }

    pub fn logicalXor(x: f64, y: f64) f64 {
        const a = x != 0.0;
        const b = y != 0.0;
        return if (a != b) 1.0 else 0.0;
    }

    pub fn logicalNand(x: f64, y: f64) f64 {
        return if (x != 0.0 and y != 0.0) 0.0 else 1.0;
    }

    pub fn logicalNor(x: f64, y: f64) f64 {
        return if (x != 0.0 or y != 0.0) 0.0 else 1.0;
    }

    // More binary math functions
    pub fn remainder(x: f64, y: f64) f64 {
        return @rem(x, y);
    }

    pub fn atan2Fn(x: f64, y: f64) f64 {
        return std.math.atan2(x, y);
    }

    pub fn copySign(x: f64, y: f64) f64 {
        return std.math.copysign(x, y);
    }

    pub fn ldexp(x: f64, exponent: f64) f64 {
        return std.math.ldexp(x, @intFromFloat(exponent));
    }

    pub fn nextAfter(x: f64, y: f64) f64 {
        _ = y; // Not implemented in std.math
        return x; // Placeholder
    }

    // Window functions
    pub fn windowSum(window: []const f64) f64 {
        var sum: f64 = 0;
        for (window) |val| {
            sum += val;
        }
        return sum;
    }

    pub fn windowMax(window: []const f64) f64 {
        if (window.len == 0) return 0;
        var max_val = window[0];
        for (window[1..]) |val| {
            if (val > max_val) max_val = val;
        }
        return max_val;
    }

    pub fn windowMin(window: []const f64) f64 {
        if (window.len == 0) return 0;
        var min_val = window[0];
        for (window[1..]) |val| {
            if (val < min_val) min_val = val;
        }
        return min_val;
    }

    pub fn windowMean(window: []const f64) f64 {
        if (window.len == 0) return 0;
        return windowSum(window) / @as(f64, @floatFromInt(window.len));
    }

    pub fn windowStd(window: []const f64) f64 {
        if (window.len <= 1) return 0;

        const mean = windowMean(window);
        var sum_sq_diff: f64 = 0;

        for (window) |val| {
            const diff = val - mean;
            sum_sq_diff += diff * diff;
        }

        return std.math.sqrt(sum_sq_diff / @as(f64, @floatFromInt(window.len - 1)));
    }
};

/// High-frequency trading specialized adverbs
pub const HFTAdverbs = struct {
    /// Simple moving average using windowed operation
    pub fn sma(allocator: Allocator, prices: Vector, window: usize) !Vector {
        return AdverbEngine.windowed(allocator, BuiltinFunctions.windowMean, prices, window);
    }

    /// Exponential moving average
    pub fn ema(allocator: Allocator, prices: Vector, alpha: f64) !Vector {
        if (prices.len() == 0) {
            return Vector.init(allocator, .float64);
        }

        var result = Vector.init(allocator, .float64);
        try result.data.float64.ensureCapacity(prices.len());

        // First value is the same
        var ema_val = prices.getFloatAt(0);
        try result.data.float64.append(ema_val);

        // Calculate EMA for rest
        for (1..prices.len()) |i| {
            const price = prices.getFloatAt(i);
            ema_val = alpha * price + (1.0 - alpha) * ema_val;
            try result.data.float64.append(ema_val);
        }

        return result;
    }

    /// Price momentum (difference)
    pub fn priceMomentum(allocator: Allocator, prices: Vector, periods: usize) !Vector {
        if (prices.len() <= periods) {
            return Vector.init(allocator, .float64);
        }

        var result = Vector.init(allocator, .float64);
        try result.data.float64.ensureCapacity(prices.len() - periods);

        for (periods..prices.len()) |i| {
            const current = prices.getFloatAt(i);
            const previous = prices.getFloatAt(i - periods);
            try result.data.float64.append(current - previous);
        }

        return result;
    }

    /// Returns calculation
    pub fn returns(allocator: Allocator, prices: Vector, periods: usize) !Vector {
        if (prices.len() <= periods) {
            return Vector.init(allocator, .float64);
        }

        var result = Vector.init(allocator, .float64);
        try result.data.float64.ensureCapacity(prices.len() - periods);

        for (periods..prices.len()) |i| {
            const current = prices.getFloatAt(i);
            const previous = prices.getFloatAt(i - periods);
            const ret = (current - previous) / previous;
            try result.data.float64.append(ret);
        }

        return result;
    }

    /// Rolling volatility
    pub fn volatility(allocator: Allocator, returns_vec: Vector, window: usize) !Vector {
        return AdverbEngine.windowed(allocator, BuiltinFunctions.windowStd, returns_vec, window);
    }

    /// VWAP calculation helper
    pub fn vwap(allocator: Allocator, prices: Vector, volumes: Vector) !Vector {
        if (prices.len() != volumes.len()) {
            return error.DimensionMismatch;
        }

        var result = Vector.init(allocator, .float64);
        try result.data.float64.ensureCapacity(prices.len());

        var cumsum_pv: f64 = 0;
        var cumsum_vol: f64 = 0;

        for (0..prices.len()) |i| {
            const price = prices.getFloatAt(i);
            const volume = volumes.getFloatAt(i);

            cumsum_pv += price * volume;
            cumsum_vol += volume;

            const vwap_val = if (cumsum_vol > 0) cumsum_pv / cumsum_vol else price;
            try result.data.float64.append(vwap_val);
        }

        return result;
    }

    /// Z-score normalization
    pub fn zscore(allocator: Allocator, values: Vector, window: usize) !Vector {
        if (values.len() < window) {
            return Vector.init(allocator, .float64);
        }

        var result = Vector.init(allocator, .float64);
        try result.data.float64.ensureCapacity(values.len() - window + 1);

        // Create window buffer
        var window_buf = try allocator.alloc(f64, window);
        defer allocator.free(window_buf);

        for (0..values.len() - window + 1) |i| {
            // Fill window
            for (0..window) |j| {
                window_buf[j] = values.getFloatAt(i + j);
            }

            const mean = BuiltinFunctions.windowMean(window_buf);
            const std_dev = BuiltinFunctions.windowStd(window_buf);

            const current_val = values.getFloatAt(i + window - 1);
            const z = if (std_dev > 0) (current_val - mean) / std_dev else 0;

            try result.data.float64.append(z);
        }

        return result;
    }
};

// Tests
test "Reduce operations" {
    const allocator = testing.allocator;

    var vec = try Vector.fromInts(allocator, &[_]i64{ 1, 2, 3, 4, 5 });
    defer vec.deinit();

    // Test sum reduce
    var sum_result = try AdverbEngine.reduce(allocator, BuiltinFunctions.add, vec);
    defer sum_result.deinit();
    try testing.expect(sum_result.toScalarInt().? == 15);

    // Test max reduce
    var max_result = try AdverbEngine.reduce(allocator, BuiltinFunctions.max2, vec);
    defer max_result.deinit();
    try testing.expect(max_result.toScalarInt().? == 5);
}

test "Scan operations" {
    const allocator = testing.allocator;

    var vec = try Vector.fromInts(allocator, &[_]i64{ 1, 2, 3, 4 });
    defer vec.deinit();

    // Test cumulative sum
    var scan_result = try AdverbEngine.scan(allocator, BuiltinFunctions.add, vec);
    defer scan_result.deinit();

    try testing.expect(scan_result.getFloatAt(0) == 1.0);
    try testing.expect(scan_result.getFloatAt(1) == 3.0);
    try testing.expect(scan_result.getFloatAt(2) == 6.0);
    try testing.expect(scan_result.getFloatAt(3) == 10.0);
}

test "Each operations" {
    const allocator = testing.allocator;

    var vec = try Vector.fromInts(allocator, &[_]i64{ 1, 4, 9, 16 });
    defer vec.deinit();

    // Test square root each
    var sqrt_result = try AdverbEngine.each(allocator, BuiltinFunctions.sqrt, vec);
    defer sqrt_result.deinit();

    try testing.expect(@abs(sqrt_result.getFloatAt(0) - 1.0) < 0.0001);
    try testing.expect(@abs(sqrt_result.getFloatAt(1) - 2.0) < 0.0001);
    try testing.expect(@abs(sqrt_result.getFloatAt(2) - 3.0) < 0.0001);
    try testing.expect(@abs(sqrt_result.getFloatAt(3) - 4.0) < 0.0001);
}

test "Each-pair operations" {
    const allocator = testing.allocator;

    var vec = try Vector.fromInts(allocator, &[_]i64{ 1, 2, 3, 4 });
    defer vec.deinit();

    // Test adjacent sum
    var pair_result = try AdverbEngine.eachPair(allocator, BuiltinFunctions.add, vec);
    defer pair_result.deinit();

    try testing.expect(pair_result.getFloatAt(0) == 3.0); // 1+2
    try testing.expect(pair_result.getFloatAt(1) == 5.0); // 2+3
    try testing.expect(pair_result.getFloatAt(2) == 7.0); // 3+4
}

test "HFT functions" {
    const allocator = testing.allocator;

    var prices = try Vector.fromFloats(allocator, &[_]f64{ 100.0, 102.0, 98.0, 105.0, 103.0 });
    defer prices.deinit();

    // Test price momentum
    var momentum = try HFTAdverbs.priceMomentum(allocator, prices, 1);
    defer momentum.deinit();

    try testing.expect(momentum.len() == 4);
    try testing.expect(momentum.getFloatAt(0) == 2.0); // 102-100
    try testing.expect(momentum.getFloatAt(1) == -4.0); // 98-102
    try testing.expect(momentum.getFloatAt(2) == 7.0); // 105-98
    try testing.expect(momentum.getFloatAt(3) == -2.0); // 103-105
}

test "Windowed operations" {
    const allocator = testing.allocator;

    var vec = try Vector.fromInts(allocator, &[_]i64{ 1, 2, 3, 4, 5 });
    defer vec.deinit();

    // Test windowed sum
    var windowed_result = try AdverbEngine.windowed(allocator, BuiltinFunctions.windowSum, vec, 3);
    defer windowed_result.deinit();

    try testing.expect(windowed_result.len() == 3);
    try testing.expect(windowed_result.getFloatAt(0) == 6.0); // 1+2+3
    try testing.expect(windowed_result.getFloatAt(1) == 9.0); // 2+3+4
    try testing.expect(windowed_result.getFloatAt(2) == 12.0); // 3+4+5
}
