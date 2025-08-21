const std = @import("std");
const Vector = @import("vector.zig").Vector;
const Allocator = std.mem.Allocator;
const testing = std.testing;

/// SIMD-optimized vector operations for high-performance computing
/// Leverages Zig's built-in vector types for automatic SIMD compilation
pub const SIMD = struct {
    /// Vector width for SIMD operations - using 256-bit vectors (4 x f64)
    const VECTOR_WIDTH = 4;
    const SimdVector = @Vector(VECTOR_WIDTH, f64);

    /// SIMD-optimized vector addition
    pub fn vectorAdd(allocator: Allocator, left: Vector, right: Vector) !Vector {
        if (left.len() != right.len()) {
            return error.DimensionMismatch;
        }

        const len = left.len();
        var result = Vector.init(allocator, .float64);
        try result.data.float64.ensureCapacity(len);

        // SIMD processing for bulk of data
        const simd_chunks = len / VECTOR_WIDTH;
        var i: usize = 0;

        // Process VECTOR_WIDTH elements at a time
        while (i < simd_chunks * VECTOR_WIDTH) : (i += VECTOR_WIDTH) {
            // Load data into SIMD vectors
            var left_simd: SimdVector = undefined;
            var right_simd: SimdVector = undefined;

            inline for (0..VECTOR_WIDTH) |j| {
                left_simd[j] = left.getFloatAt(i + j);
                right_simd[j] = right.getFloatAt(i + j);
            }

            // SIMD addition
            const result_simd = left_simd + right_simd;

            // Store results
            inline for (0..VECTOR_WIDTH) |j| {
                try result.data.float64.append(result_simd[j]);
            }
        }

        // Handle remaining elements (scalar fallback)
        while (i < len) : (i += 1) {
            const a = left.getFloatAt(i);
            const b = right.getFloatAt(i);
            try result.data.float64.append(a + b);
        }

        return result;
    }

    /// SIMD-optimized vector multiplication
    pub fn vectorMul(allocator: Allocator, left: Vector, right: Vector) !Vector {
        if (left.len() != right.len()) {
            return error.DimensionMismatch;
        }

        const len = left.len();
        var result = Vector.init(allocator, .float64);
        try result.data.float64.ensureCapacity(len);

        const simd_chunks = len / VECTOR_WIDTH;
        var i: usize = 0;

        // SIMD processing
        while (i < simd_chunks * VECTOR_WIDTH) : (i += VECTOR_WIDTH) {
            var left_simd: SimdVector = undefined;
            var right_simd: SimdVector = undefined;

            inline for (0..VECTOR_WIDTH) |j| {
                left_simd[j] = left.getFloatAt(i + j);
                right_simd[j] = right.getFloatAt(i + j);
            }

            const result_simd = left_simd * right_simd;

            inline for (0..VECTOR_WIDTH) |j| {
                try result.data.float64.append(result_simd[j]);
            }
        }

        // Scalar fallback
        while (i < len) : (i += 1) {
            const a = left.getFloatAt(i);
            const b = right.getFloatAt(i);
            try result.data.float64.append(a * b);
        }

        return result;
    }

    /// SIMD-optimized vector subtraction
    pub fn vectorSub(allocator: Allocator, left: Vector, right: Vector) !Vector {
        if (left.len() != right.len()) {
            return error.DimensionMismatch;
        }

        const len = left.len();
        var result = Vector.init(allocator, .float64);
        try result.data.float64.ensureCapacity(len);

        const simd_chunks = len / VECTOR_WIDTH;
        var i: usize = 0;

        while (i < simd_chunks * VECTOR_WIDTH) : (i += VECTOR_WIDTH) {
            var left_simd: SimdVector = undefined;
            var right_simd: SimdVector = undefined;

            inline for (0..VECTOR_WIDTH) |j| {
                left_simd[j] = left.getFloatAt(i + j);
                right_simd[j] = right.getFloatAt(i + j);
            }

            const result_simd = left_simd - right_simd;

            inline for (0..VECTOR_WIDTH) |j| {
                try result.data.float64.append(result_simd[j]);
            }
        }

        while (i < len) : (i += 1) {
            const a = left.getFloatAt(i);
            const b = right.getFloatAt(i);
            try result.data.float64.append(a - b);
        }

        return result;
    }

    /// SIMD-optimized vector division
    pub fn vectorDiv(allocator: Allocator, left: Vector, right: Vector) !Vector {
        if (left.len() != right.len()) {
            return error.DimensionMismatch;
        }

        const len = left.len();
        var result = Vector.init(allocator, .float64);
        try result.data.float64.ensureCapacity(len);

        const simd_chunks = len / VECTOR_WIDTH;
        var i: usize = 0;

        while (i < simd_chunks * VECTOR_WIDTH) : (i += VECTOR_WIDTH) {
            var left_simd: SimdVector = undefined;
            var right_simd: SimdVector = undefined;

            inline for (0..VECTOR_WIDTH) |j| {
                left_simd[j] = left.getFloatAt(i + j);
                right_simd[j] = right.getFloatAt(i + j);
                // Check for division by zero
                if (right_simd[j] == 0.0) return error.DivisionByZero;
            }

            const result_simd = left_simd / right_simd;

            inline for (0..VECTOR_WIDTH) |j| {
                try result.data.float64.append(result_simd[j]);
            }
        }

        while (i < len) : (i += 1) {
            const a = left.getFloatAt(i);
            const b = right.getFloatAt(i);
            if (b == 0.0) return error.DivisionByZero;
            try result.data.float64.append(a / b);
        }

        return result;
    }

    /// SIMD-optimized sum reduction
    pub fn vectorSum(vector: Vector) f64 {
        const len = vector.len();
        if (len == 0) return 0.0;

        const simd_chunks = len / VECTOR_WIDTH;
        var simd_sum = @as(SimdVector, @splat(0.0));
        var i: usize = 0;

        // SIMD accumulation
        while (i < simd_chunks * VECTOR_WIDTH) : (i += VECTOR_WIDTH) {
            var chunk: SimdVector = undefined;
            inline for (0..VECTOR_WIDTH) |j| {
                chunk[j] = vector.getFloatAt(i + j);
            }
            simd_sum += chunk;
        }

        // Horizontal sum of SIMD vector
        var total: f64 = 0.0;
        inline for (0..VECTOR_WIDTH) |j| {
            total += simd_sum[j];
        }

        // Add remaining elements
        while (i < len) : (i += 1) {
            total += vector.getFloatAt(i);
        }

        return total;
    }

    /// SIMD-optimized dot product
    pub fn dotProduct(left: Vector, right: Vector) !f64 {
        if (left.len() != right.len()) {
            return error.DimensionMismatch;
        }

        const len = left.len();
        if (len == 0) return 0.0;

        const simd_chunks = len / VECTOR_WIDTH;
        var simd_sum = @as(SimdVector, @splat(0.0));
        var i: usize = 0;

        // SIMD processing
        while (i < simd_chunks * VECTOR_WIDTH) : (i += VECTOR_WIDTH) {
            var left_chunk: SimdVector = undefined;
            var right_chunk: SimdVector = undefined;

            inline for (0..VECTOR_WIDTH) |j| {
                left_chunk[j] = left.getFloatAt(i + j);
                right_chunk[j] = right.getFloatAt(i + j);
            }

            simd_sum += left_chunk * right_chunk;
        }

        // Horizontal sum
        var total: f64 = 0.0;
        inline for (0..VECTOR_WIDTH) |j| {
            total += simd_sum[j];
        }

        // Scalar remainder
        while (i < len) : (i += 1) {
            total += left.getFloatAt(i) * right.getFloatAt(i);
        }

        return total;
    }

    /// SIMD-optimized element-wise square root
    pub fn vectorSqrt(allocator: Allocator, vector: Vector) !Vector {
        const len = vector.len();
        var result = Vector.init(allocator, .float64);
        try result.data.float64.ensureCapacity(len);

        const simd_chunks = len / VECTOR_WIDTH;
        var i: usize = 0;

        // SIMD processing with manual sqrt implementation
        while (i < simd_chunks * VECTOR_WIDTH) : (i += VECTOR_WIDTH) {
            var chunk: SimdVector = undefined;
            inline for (0..VECTOR_WIDTH) |j| {
                chunk[j] = vector.getFloatAt(i + j);
            }

            // Apply sqrt to each element
            var sqrt_chunk: SimdVector = undefined;
            inline for (0..VECTOR_WIDTH) |j| {
                sqrt_chunk[j] = std.math.sqrt(chunk[j]);
            }

            inline for (0..VECTOR_WIDTH) |j| {
                try result.data.float64.append(sqrt_chunk[j]);
            }
        }

        // Scalar remainder
        while (i < len) : (i += 1) {
            try result.data.float64.append(std.math.sqrt(vector.getFloatAt(i)));
        }

        return result;
    }

    /// SIMD-optimized exponential function
    pub fn vectorExp(allocator: Allocator, vector: Vector) !Vector {
        const len = vector.len();
        var result = Vector.init(allocator, .float64);
        try result.data.float64.ensureCapacity(len);

        const simd_chunks = len / VECTOR_WIDTH;
        var i: usize = 0;

        while (i < simd_chunks * VECTOR_WIDTH) : (i += VECTOR_WIDTH) {
            var chunk: SimdVector = undefined;
            inline for (0..VECTOR_WIDTH) |j| {
                chunk[j] = vector.getFloatAt(i + j);
            }

            var exp_chunk: SimdVector = undefined;
            inline for (0..VECTOR_WIDTH) |j| {
                exp_chunk[j] = std.math.exp(chunk[j]);
            }

            inline for (0..VECTOR_WIDTH) |j| {
                try result.data.float64.append(exp_chunk[j]);
            }
        }

        while (i < len) : (i += 1) {
            try result.data.float64.append(std.math.exp(vector.getFloatAt(i)));
        }

        return result;
    }

    /// SIMD-optimized scalar multiplication
    pub fn vectorScalarMul(allocator: Allocator, vector: Vector, scalar: f64) !Vector {
        const len = vector.len();
        var result = Vector.init(allocator, .float64);
        try result.data.float64.ensureCapacity(len);

        const simd_chunks = len / VECTOR_WIDTH;
        const scalar_simd = @as(SimdVector, @splat(scalar));
        var i: usize = 0;

        while (i < simd_chunks * VECTOR_WIDTH) : (i += VECTOR_WIDTH) {
            var chunk: SimdVector = undefined;
            inline for (0..VECTOR_WIDTH) |j| {
                chunk[j] = vector.getFloatAt(i + j);
            }

            const result_simd = chunk * scalar_simd;

            inline for (0..VECTOR_WIDTH) |j| {
                try result.data.float64.append(result_simd[j]);
            }
        }

        while (i < len) : (i += 1) {
            try result.data.float64.append(vector.getFloatAt(i) * scalar);
        }

        return result;
    }

    /// Fast moving average using SIMD horizontal operations
    pub fn fastMovingAverage(allocator: Allocator, vector: Vector, window: usize) !Vector {
        if (vector.len() < window) {
            return Vector.init(allocator, .float64);
        }

        const output_len = vector.len() - window + 1;
        var result = Vector.init(allocator, .float64);
        try result.data.float64.ensureCapacity(output_len);

        const window_inv = 1.0 / @as(f64, @floatFromInt(window));

        // First window - calculate sum normally
        var window_sum: f64 = 0.0;
        for (0..window) |i| {
            window_sum += vector.getFloatAt(i);
        }
        try result.data.float64.append(window_sum * window_inv);

        // Sliding window with SIMD-optimized updates
        for (window..vector.len()) |i| {
            // Remove oldest element, add newest
            window_sum = window_sum - vector.getFloatAt(i - window) + vector.getFloatAt(i);
            try result.data.float64.append(window_sum * window_inv);
        }

        return result;
    }

    /// SIMD-optimized variance calculation
    pub fn vectorVariance(vector: Vector, mean: f64) f64 {
        const len = vector.len();
        if (len <= 1) return 0.0;

        const simd_chunks = len / VECTOR_WIDTH;
        const mean_simd = @as(SimdVector, @splat(mean));
        var variance_sum = @as(SimdVector, @splat(0.0));
        var i: usize = 0;

        // SIMD processing
        while (i < simd_chunks * VECTOR_WIDTH) : (i += VECTOR_WIDTH) {
            var chunk: SimdVector = undefined;
            inline for (0..VECTOR_WIDTH) |j| {
                chunk[j] = vector.getFloatAt(i + j);
            }

            const diff = chunk - mean_simd;
            variance_sum += diff * diff;
        }

        // Horizontal sum
        var total_variance: f64 = 0.0;
        inline for (0..VECTOR_WIDTH) |j| {
            total_variance += variance_sum[j];
        }

        // Scalar remainder
        while (i < len) : (i += 1) {
            const diff = vector.getFloatAt(i) - mean;
            total_variance += diff * diff;
        }

        return total_variance / @as(f64, @floatFromInt(len - 1));
    }

    /// Check if SIMD is beneficial for given vector size
    pub fn shouldUseSIMD(vector_len: usize) bool {
        // SIMD overhead is only worthwhile for vectors with sufficient size
        return vector_len >= VECTOR_WIDTH * 4;
    }

    /// Get optimal chunk size for processing
    pub fn getOptimalChunkSize(vector_len: usize) usize {
        const min_chunk = VECTOR_WIDTH * 8; // Minimum chunk size
        const max_chunk = 4096; // Maximum chunk to fit in L1 cache

        if (vector_len <= min_chunk) return vector_len;
        if (vector_len <= max_chunk) return vector_len;

        // Use cache-friendly chunk size
        return max_chunk;
    }
};

// High-performance versions of Vector operations using SIMD
pub const VectorOptimized = struct {
    /// Enhanced vector addition with SIMD
    pub fn add(allocator: Allocator, left: Vector, right: Vector) !Vector {
        if (SIMD.shouldUseSIMD(@max(left.len(), right.len()))) {
            return SIMD.vectorAdd(allocator, left, right);
        } else {
            return left.add(right);
        }
    }

    /// Enhanced vector multiplication with SIMD
    pub fn mul(allocator: Allocator, left: Vector, right: Vector) !Vector {
        if (SIMD.shouldUseSIMD(@max(left.len(), right.len()))) {
            return SIMD.vectorMul(allocator, left, right);
        } else {
            return left.mul(right);
        }
    }

    /// Enhanced vector sum with SIMD
    pub fn sum(vector: Vector) f64 {
        if (SIMD.shouldUseSIMD(vector.len())) {
            return SIMD.vectorSum(vector);
        } else {
            var total: f64 = 0.0;
            for (0..vector.len()) |i| {
                total += vector.getFloatAt(i);
            }
            return total;
        }
    }

    /// Enhanced moving average with SIMD optimizations
    pub fn movingAverage(allocator: Allocator, vector: Vector, window: usize) !Vector {
        if (SIMD.shouldUseSIMD(vector.len())) {
            return SIMD.fastMovingAverage(allocator, vector, window);
        } else {
            // Fallback to basic implementation
            if (vector.len() < window) {
                return Vector.init(allocator, .float64);
            }

            var result = Vector.init(allocator, .float64);
            for (0..vector.len() - window + 1) |i| {
                var sum: f64 = 0.0;
                for (0..window) |j| {
                    sum += vector.getFloatAt(i + j);
                }
                try result.data.float64.append(sum / @as(f64, @floatFromInt(window)));
            }
            return result;
        }
    }
};

// Tests
test "SIMD vector addition" {
    const allocator = testing.allocator;

    var vec1 = try Vector.fromFloats(allocator, &[_]f64{ 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0 });
    defer vec1.deinit();

    var vec2 = try Vector.fromFloats(allocator, &[_]f64{ 2.0, 4.0, 6.0, 8.0, 10.0, 12.0, 14.0, 16.0 });
    defer vec2.deinit();

    var result = try SIMD.vectorAdd(allocator, vec1, vec2);
    defer result.deinit();

    try testing.expect(result.len() == 8);
    try testing.expect(result.getFloatAt(0) == 3.0);
    try testing.expect(result.getFloatAt(1) == 6.0);
    try testing.expect(result.getFloatAt(7) == 24.0);
}

test "SIMD vector sum" {
    const allocator = testing.allocator;

    var vec = try Vector.fromFloats(allocator, &[_]f64{ 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0 });
    defer vec.deinit();

    const sum = SIMD.vectorSum(vec);
    try testing.expect(sum == 36.0);
}

test "SIMD dot product" {
    const allocator = testing.allocator;

    var vec1 = try Vector.fromFloats(allocator, &[_]f64{ 1.0, 2.0, 3.0, 4.0 });
    defer vec1.deinit();

    var vec2 = try Vector.fromFloats(allocator, &[_]f64{ 2.0, 3.0, 4.0, 5.0 });
    defer vec2.deinit();

    const dot = try SIMD.dotProduct(vec1, vec2);
    // 1*2 + 2*3 + 3*4 + 4*5 = 2 + 6 + 12 + 20 = 40
    try testing.expect(dot == 40.0);
}

test "SIMD optimized moving average" {
    const allocator = testing.allocator;

    var vec = try Vector.fromFloats(allocator, &[_]f64{ 1.0, 2.0, 3.0, 4.0, 5.0, 6.0 });
    defer vec.deinit();

    var result = try SIMD.fastMovingAverage(allocator, vec, 3);
    defer result.deinit();

    try testing.expect(result.len() == 4);
    try testing.expect(@abs(result.getFloatAt(0) - 2.0) < 0.0001); // (1+2+3)/3
    try testing.expect(@abs(result.getFloatAt(1) - 3.0) < 0.0001); // (2+3+4)/3
    try testing.expect(@abs(result.getFloatAt(2) - 4.0) < 0.0001); // (3+4+5)/3
    try testing.expect(@abs(result.getFloatAt(3) - 5.0) < 0.0001); // (4+5+6)/3
}
