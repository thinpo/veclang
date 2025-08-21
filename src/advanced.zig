const std = @import("std");
const Vector = @import("vector.zig").Vector;
const parser = @import("parser.zig");
const adverbs = @import("adverbs.zig");
const Allocator = std.mem.Allocator;
const ArrayList = std.ArrayList;
const HashMap = std.HashMap;
const testing = std.testing;

/// Advanced VecLang features for complex data processing
pub const Advanced = struct {
    /// Enhanced error handling with detailed context
    pub const ErrorContext = struct {
        error_type: ErrorType,
        message: []const u8,
        position: ?usize = null,
        token: ?[]const u8 = null,
        stack_trace: ?[]const []const u8 = null,

        pub const ErrorType = enum {
            SyntaxError,
            RuntimeError,
            TypeMismatch,
            DimensionMismatch,
            DivisionByZero,
            OutOfMemory,
            UndefinedVariable,
            InvalidFunction,
            InvalidArgument,
        };

        pub fn format(self: ErrorContext, comptime fmt: []const u8, options: std.fmt.FormatOptions, writer: anytype) !void {
            _ = fmt;
            _ = options;

            try writer.print("🚨 {s}: {s}", .{ @tagName(self.error_type), self.message });

            if (self.position) |pos| {
                try writer.print(" at position {d}", .{pos});
            }

            if (self.token) |tok| {
                try writer.print(" near '{s}'", .{tok});
            }

            if (self.stack_trace) |trace| {
                try writer.print("\nStack trace:\n");
                for (trace) |frame| {
                    try writer.print("  - {s}\n", .{frame});
                }
            }
        }
    };

    /// Conditional vector operations
    pub const Conditionals = struct {
        /// Where operation - apply operation only where condition is true
        pub fn where(allocator: Allocator, condition: Vector, true_vec: Vector, false_vec: Vector) !Vector {
            if (condition.len() != true_vec.len() or condition.len() != false_vec.len()) {
                return error.DimensionMismatch;
            }

            var result = Vector.init(allocator, .float64);
            try result.data.float64.ensureCapacity(condition.len());

            for (0..condition.len()) |i| {
                const cond = condition.getFloatAt(i) != 0.0;
                const value = if (cond) true_vec.getFloatAt(i) else false_vec.getFloatAt(i);
                try result.data.float64.append(value);
            }

            return result;
        }

        /// Filter vector elements based on condition
        pub fn filter(allocator: Allocator, vector: Vector, condition: Vector) !Vector {
            if (vector.len() != condition.len()) {
                return error.DimensionMismatch;
            }

            var result = Vector.init(allocator, .float64);

            for (0..vector.len()) |i| {
                if (condition.getFloatAt(i) != 0.0) {
                    try result.data.float64.append(vector.getFloatAt(i));
                }
            }

            return result;
        }

        /// Create mask from comparison
        pub fn mask(allocator: Allocator, left: Vector, right: Vector, op: CompareOp) !Vector {
            if (left.len() != right.len()) {
                return error.DimensionMismatch;
            }

            var result = Vector.init(allocator, .bool);
            try result.data.bool.ensureCapacity(left.len());

            for (0..left.len()) |i| {
                const a = left.getFloatAt(i);
                const b = right.getFloatAt(i);

                const cmp_result = switch (op) {
                    .EQ => a == b,
                    .NE => a != b,
                    .LT => a < b,
                    .LE => a <= b,
                    .GT => a > b,
                    .GE => a >= b,
                };

                try result.data.bool.append(cmp_result);
            }

            return result;
        }

        const CompareOp = enum { EQ, NE, LT, LE, GT, GE };
    };

    /// Advanced statistical functions
    pub const Statistics = struct {
        /// Calculate percentile
        pub fn percentile(allocator: Allocator, vector: Vector, p: f64) !f64 {
            if (vector.len() == 0) return error.EmptyVector;
            if (p < 0.0 or p > 100.0) return error.InvalidArgument;

            // Create sorted copy
            var sorted_data = try allocator.alloc(f64, vector.len());
            defer allocator.free(sorted_data);

            for (0..vector.len()) |i| {
                sorted_data[i] = vector.getFloatAt(i);
            }

            std.sort.heap(f64, sorted_data, {}, comptime std.sort.asc(f64));

            const index = (p / 100.0) * @as(f64, @floatFromInt(vector.len() - 1));
            const lower_index = @as(usize, @intFromFloat(@floor(index)));
            const upper_index = @min(lower_index + 1, vector.len() - 1);
            const weight = index - @floor(index);

            return sorted_data[lower_index] * (1.0 - weight) + sorted_data[upper_index] * weight;
        }

        /// Calculate correlation coefficient
        pub fn correlation(left: Vector, right: Vector) !f64 {
            if (left.len() != right.len() or left.len() < 2) {
                return error.InsufficientData;
            }

            // Calculate means
            var sum_x: f64 = 0.0;
            var sum_y: f64 = 0.0;
            for (0..left.len()) |i| {
                sum_x += left.getFloatAt(i);
                sum_y += right.getFloatAt(i);
            }
            const mean_x = sum_x / @as(f64, @floatFromInt(left.len()));
            const mean_y = sum_y / @as(f64, @floatFromInt(right.len()));

            // Calculate correlation
            var numerator: f64 = 0.0;
            var sum_sq_x: f64 = 0.0;
            var sum_sq_y: f64 = 0.0;

            for (0..left.len()) |i| {
                const x_diff = left.getFloatAt(i) - mean_x;
                const y_diff = right.getFloatAt(i) - mean_y;
                numerator += x_diff * y_diff;
                sum_sq_x += x_diff * x_diff;
                sum_sq_y += y_diff * y_diff;
            }

            const denominator = std.math.sqrt(sum_sq_x * sum_sq_y);
            if (denominator == 0.0) return 0.0;

            return numerator / denominator;
        }

        /// Rolling statistics window
        pub fn rollingWindow(allocator: Allocator, vector: Vector, window: usize, func: StatFunc) !Vector {
            if (vector.len() < window) return Vector.init(allocator, .float64);

            var result = Vector.init(allocator, .float64);
            const output_len = vector.len() - window + 1;
            try result.data.float64.ensureCapacity(output_len);

            var window_data = try allocator.alloc(f64, window);
            defer allocator.free(window_data);

            for (0..output_len) |i| {
                // Fill window
                for (0..window) |j| {
                    window_data[j] = vector.getFloatAt(i + j);
                }

                const stat_value = func(window_data);
                try result.data.float64.append(stat_value);
            }

            return result;
        }

        const StatFunc = *const fn ([]const f64) f64;

        /// Statistical functions for rolling windows
        pub fn windowMean(data: []const f64) f64 {
            var sum: f64 = 0.0;
            for (data) |val| sum += val;
            return sum / @as(f64, @floatFromInt(data.len));
        }

        pub fn windowStd(data: []const f64) f64 {
            if (data.len <= 1) return 0.0;
            const mean = windowMean(data);
            var sum_sq_diff: f64 = 0.0;
            for (data) |val| {
                const diff = val - mean;
                sum_sq_diff += diff * diff;
            }
            return std.math.sqrt(sum_sq_diff / @as(f64, @floatFromInt(data.len - 1)));
        }

        pub fn windowMedian(data: []const f64) f64 {
            // Note: We need to copy data to sort it
            var temp_arena = std.heap.ArenaAllocator.init(std.heap.page_allocator);
            defer temp_arena.deinit();
            const allocator = temp_arena.allocator();

            const sorted_data = allocator.dupe(f64, data) catch return 0.0;
            std.sort.heap(f64, sorted_data, {}, comptime std.sort.asc(f64));

            const n = data.len;
            if (n % 2 == 1) {
                return sorted_data[n / 2];
            } else {
                return (sorted_data[n / 2 - 1] + sorted_data[n / 2]) / 2.0;
            }
        }

        /// Calculate covariance between two vectors
        pub fn covariance(left: Vector, right: Vector) !f64 {
            if (left.len() != right.len() or left.len() < 2) {
                return error.InsufficientData;
            }

            var sum_x: f64 = 0.0;
            var sum_y: f64 = 0.0;
            for (0..left.len()) |i| {
                sum_x += left.getFloatAt(i);
                sum_y += right.getFloatAt(i);
            }
            const mean_x = sum_x / @as(f64, @floatFromInt(left.len()));
            const mean_y = sum_y / @as(f64, @floatFromInt(right.len()));

            var covar: f64 = 0.0;
            for (0..left.len()) |i| {
                const x_diff = left.getFloatAt(i) - mean_x;
                const y_diff = right.getFloatAt(i) - mean_y;
                covar += x_diff * y_diff;
            }

            return covar / @as(f64, @floatFromInt(left.len() - 1));
        }

        /// Calculate variance
        pub fn variance(vector: Vector) !f64 {
            if (vector.len() < 2) return error.InsufficientData;

            var sum: f64 = 0.0;
            for (0..vector.len()) |i| {
                sum += vector.getFloatAt(i);
            }
            const mean = sum / @as(f64, @floatFromInt(vector.len()));

            var var_sum: f64 = 0.0;
            for (0..vector.len()) |i| {
                const diff = vector.getFloatAt(i) - mean;
                var_sum += diff * diff;
            }

            return var_sum / @as(f64, @floatFromInt(vector.len() - 1));
        }

        /// Calculate standard deviation
        pub fn standardDeviation(vector: Vector) !f64 {
            const var_val = try variance(vector);
            return std.math.sqrt(var_val);
        }

        /// Calculate skewness (third moment)
        pub fn skewness(vector: Vector) !f64 {
            if (vector.len() < 3) return error.InsufficientData;

            const n = @as(f64, @floatFromInt(vector.len()));
            var sum: f64 = 0.0;
            for (0..vector.len()) |i| {
                sum += vector.getFloatAt(i);
            }
            const mean = sum / n;

            var m2: f64 = 0.0;
            var m3: f64 = 0.0;
            for (0..vector.len()) |i| {
                const diff = vector.getFloatAt(i) - mean;
                const diff2 = diff * diff;
                const diff3 = diff2 * diff;
                m2 += diff2;
                m3 += diff3;
            }

            m2 /= n;
            m3 /= n;

            const std_dev = std.math.sqrt(m2);
            if (std_dev == 0.0) return 0.0;

            return m3 / (std_dev * std_dev * std_dev);
        }

        /// Calculate kurtosis (fourth moment)
        pub fn kurtosis(vector: Vector) !f64 {
            if (vector.len() < 4) return error.InsufficientData;

            const n = @as(f64, @floatFromInt(vector.len()));
            var sum: f64 = 0.0;
            for (0..vector.len()) |i| {
                sum += vector.getFloatAt(i);
            }
            const mean = sum / n;

            var m2: f64 = 0.0;
            var m4: f64 = 0.0;
            for (0..vector.len()) |i| {
                const diff = vector.getFloatAt(i) - mean;
                const diff2 = diff * diff;
                const diff4 = diff2 * diff2;
                m2 += diff2;
                m4 += diff4;
            }

            m2 /= n;
            m4 /= n;

            if (m2 == 0.0) return 0.0;

            return m4 / (m2 * m2) - 3.0; // Excess kurtosis
        }

        /// Calculate quantiles
        pub fn quantile(allocator: Allocator, vector: Vector, q: f64) !f64 {
            return percentile(allocator, vector, q * 100.0);
        }

        /// Calculate interquartile range (IQR)
        pub fn iqr(allocator: Allocator, vector: Vector) !f64 {
            const q75 = try percentile(allocator, vector, 75.0);
            const q25 = try percentile(allocator, vector, 25.0);
            return q75 - q25;
        }

        /// Calculate median absolute deviation (MAD)
        pub fn mad(allocator: Allocator, vector: Vector) !f64 {
            const median = try percentile(allocator, vector, 50.0);

            var deviations = Vector.init(allocator, .float64);
            defer deviations.deinit();

            try deviations.data.float64.ensureCapacity(vector.len());
            for (0..vector.len()) |i| {
                const deviation = @abs(vector.getFloatAt(i) - median);
                try deviations.data.float64.append(deviation);
            }

            return percentile(allocator, deviations, 50.0);
        }

        /// Calculate z-scores
        pub fn zScores(allocator: Allocator, vector: Vector) !Vector {
            var sum_result = try vector.sum();
            defer sum_result.deinit();
            const mean = sum_result.toScalarFloat() orelse 0.0 / @as(f64, @floatFromInt(vector.len()));
            const std_dev = try standardDeviation(vector);

            if (std_dev == 0.0) {
                return Vector.init(allocator, .float64); // All zeros
            }

            var result = Vector.init(allocator, .float64);
            try result.data.float64.ensureCapacity(vector.len());

            for (0..vector.len()) |i| {
                const z = (vector.getFloatAt(i) - mean) / std_dev;
                try result.data.float64.append(z);
            }

            return result;
        }

        /// Calculate simple linear regression (returns slope, intercept)
        pub fn linearRegression(x: Vector, y: Vector) !struct { slope: f64, intercept: f64, r_squared: f64 } {
            if (x.len() != y.len() or x.len() < 2) {
                return error.InsufficientData;
            }

            const n = @as(f64, @floatFromInt(x.len()));
            var sum_x: f64 = 0.0;
            var sum_y: f64 = 0.0;
            var sum_xy: f64 = 0.0;
            var sum_xx: f64 = 0.0;
            var sum_yy: f64 = 0.0;

            for (0..x.len()) |i| {
                const xi = x.getFloatAt(i);
                const yi = y.getFloatAt(i);
                sum_x += xi;
                sum_y += yi;
                sum_xy += xi * yi;
                sum_xx += xi * xi;
                sum_yy += yi * yi;
            }

            const mean_x = sum_x / n;
            const mean_y = sum_y / n;

            const numerator = sum_xy - n * mean_x * mean_y;
            const denominator = sum_xx - n * mean_x * mean_x;

            if (denominator == 0.0) {
                return error.InsufficientData; // Vertical line
            }

            const slope = numerator / denominator;
            const intercept = mean_y - slope * mean_x;

            // Calculate R-squared
            const ss_tot = sum_yy - n * mean_y * mean_y;
            const ss_res = ss_tot - slope * slope * (sum_xx - n * mean_x * mean_x);
            const r_squared = if (ss_tot == 0.0) 1.0 else 1.0 - ss_res / ss_tot;

            return .{ .slope = slope, .intercept = intercept, .r_squared = r_squared };
        }

        /// Calculate autocorrelation at given lag
        pub fn autocorrelation(vector: Vector, lag: usize) !f64 {
            if (vector.len() <= lag) return error.InsufficientData;

            const n = vector.len() - lag;
            if (n < 2) return error.InsufficientData;

            // Calculate means
            var sum1: f64 = 0.0;
            var sum2: f64 = 0.0;
            for (0..n) |i| {
                sum1 += vector.getFloatAt(i);
                sum2 += vector.getFloatAt(i + lag);
            }
            const mean1 = sum1 / @as(f64, @floatFromInt(n));
            const mean2 = sum2 / @as(f64, @floatFromInt(n));

            // Calculate correlation
            var numerator: f64 = 0.0;
            var sum_sq1: f64 = 0.0;
            var sum_sq2: f64 = 0.0;

            for (0..n) |i| {
                const diff1 = vector.getFloatAt(i) - mean1;
                const diff2 = vector.getFloatAt(i + lag) - mean2;
                numerator += diff1 * diff2;
                sum_sq1 += diff1 * diff1;
                sum_sq2 += diff2 * diff2;
            }

            const denominator = std.math.sqrt(sum_sq1 * sum_sq2);
            if (denominator == 0.0) return 0.0;

            return numerator / denominator;
        }

        /// Calculate Durbin-Watson statistic
        pub fn durbinWatson(residuals: Vector) !f64 {
            if (residuals.len() < 2) return error.InsufficientData;

            var numerator: f64 = 0.0;
            var denominator: f64 = 0.0;

            for (1..residuals.len()) |i| {
                const diff = residuals.getFloatAt(i) - residuals.getFloatAt(i - 1);
                numerator += diff * diff;
            }

            for (0..residuals.len()) |i| {
                const val = residuals.getFloatAt(i);
                denominator += val * val;
            }

            if (denominator == 0.0) return error.InsufficientData;

            return numerator / denominator;
        }
    };

    /// Advanced vector reshaping and manipulation
    pub const Reshape = struct {
        /// Reshape vector into matrix (conceptual - still 1D storage)
        pub const Matrix = struct {
            vector: Vector,
            rows: usize,
            cols: usize,

            pub fn init(vector: Vector, rows: usize, cols: usize) !Matrix {
                if (rows * cols != vector.len()) {
                    return error.DimensionMismatch;
                }
                return Matrix{ .vector = vector, .rows = rows, .cols = cols };
            }

            pub fn get(self: Matrix, row: usize, col: usize) f64 {
                return self.vector.getFloatAt(row * self.cols + col);
            }

            pub fn transpose(self: Matrix, allocator: Allocator) !Matrix {
                var result_vec = Vector.init(allocator, .float64);
                try result_vec.data.float64.ensureCapacity(self.vector.len());

                for (0..self.cols) |col| {
                    for (0..self.rows) |row| {
                        try result_vec.data.float64.append(self.get(row, col));
                    }
                }

                return Matrix{ .vector = result_vec, .rows = self.cols, .cols = self.rows };
            }
        };

        /// Tile vector n times
        pub fn tile(allocator: Allocator, vector: Vector, n: usize) !Vector {
            var result = Vector.init(allocator, .float64);
            try result.data.float64.ensureCapacity(vector.len() * n);

            for (0..n) |_| {
                for (0..vector.len()) |i| {
                    try result.data.float64.append(vector.getFloatAt(i));
                }
            }

            return result;
        }

        /// Reverse vector elements
        pub fn reverse(allocator: Allocator, vector: Vector) !Vector {
            var result = Vector.init(allocator, .float64);
            try result.data.float64.ensureCapacity(vector.len());

            var i = vector.len();
            while (i > 0) {
                i -= 1;
                try result.data.float64.append(vector.getFloatAt(i));
            }

            return result;
        }

        /// Shift vector elements
        pub fn shift(allocator: Allocator, vector: Vector, positions: i32, fill_value: f64) !Vector {
            var result = Vector.init(allocator, .float64);
            try result.data.float64.ensureCapacity(vector.len());

            for (0..vector.len()) |i| {
                const new_index = @as(i32, @intCast(i)) - positions;

                if (new_index >= 0 and new_index < @as(i32, @intCast(vector.len()))) {
                    try result.data.float64.append(vector.getFloatAt(@intCast(new_index)));
                } else {
                    try result.data.float64.append(fill_value);
                }
            }

            return result;
        }
    };

    /// Advanced data patterns and generators
    pub const Generators = struct {
        /// Generate arithmetic sequence
        pub fn arange(allocator: Allocator, start: f64, stop: f64, step: f64) !Vector {
            if (step == 0.0) return error.InvalidArgument;

            const n = @as(usize, @intFromFloat(@ceil((stop - start) / step)));
            var result = Vector.init(allocator, .float64);
            try result.data.float64.ensureCapacity(n);

            var value = start;
            while ((step > 0 and value < stop) or (step < 0 and value > stop)) {
                try result.data.float64.append(value);
                value += step;
            }

            return result;
        }

        /// Generate linearly spaced sequence
        pub fn linspace(allocator: Allocator, start: f64, stop: f64, n: usize) !Vector {
            if (n == 0) return Vector.init(allocator, .float64);
            if (n == 1) return Vector.fromFloat(allocator, start);

            var result = Vector.init(allocator, .float64);
            try result.data.float64.ensureCapacity(n);

            const step = (stop - start) / @as(f64, @floatFromInt(n - 1));

            for (0..n) |i| {
                const value = start + step * @as(f64, @floatFromInt(i));
                try result.data.float64.append(value);
            }

            return result;
        }

        /// Generate random vector with normal distribution
        pub fn randn(allocator: Allocator, n: usize, mean: f64, std_dev: f64) !Vector {
            var result = Vector.init(allocator, .float64);
            try result.data.float64.ensureCapacity(n);

            var rng = std.rand.DefaultPrng.init(@bitCast(std.time.timestamp()));
            const random = rng.random();

            for (0..n) |_| {
                // Box-Muller transform for normal distribution
                const uniform1 = random.float(f64);
                const uniform2 = random.float(f64);
                const z0 = std.math.sqrt(-2.0 * std.math.log(f64, std.math.e, uniform1)) * std.math.cos(2.0 * std.math.pi * uniform2);
                try result.data.float64.append(mean + std_dev * z0);
            }

            return result;
        }

        /// Generate sine wave
        pub fn sine(allocator: Allocator, n: usize, frequency: f64, amplitude: f64, phase: f64) !Vector {
            var result = Vector.init(allocator, .float64);
            try result.data.float64.ensureCapacity(n);

            for (0..n) |i| {
                const t = @as(f64, @floatFromInt(i)) / @as(f64, @floatFromInt(n));
                const value = amplitude * std.math.sin(2.0 * std.math.pi * frequency * t + phase);
                try result.data.float64.append(value);
            }

            return result;
        }
    };
};

// Tests
test "Advanced conditionals - where" {
    const allocator = testing.allocator;

    var condition = try Vector.fromFloats(allocator, &[_]f64{ 1.0, 0.0, 1.0, 0.0 });
    defer condition.deinit();

    var true_vec = try Vector.fromFloats(allocator, &[_]f64{ 10.0, 20.0, 30.0, 40.0 });
    defer true_vec.deinit();

    var false_vec = try Vector.fromFloats(allocator, &[_]f64{ 1.0, 2.0, 3.0, 4.0 });
    defer false_vec.deinit();

    var result = try Advanced.Conditionals.where(allocator, condition, true_vec, false_vec);
    defer result.deinit();

    try testing.expect(result.getFloatAt(0) == 10.0); // condition true
    try testing.expect(result.getFloatAt(1) == 2.0); // condition false
    try testing.expect(result.getFloatAt(2) == 30.0); // condition true
    try testing.expect(result.getFloatAt(3) == 4.0); // condition false
}

test "Advanced statistics - correlation" {
    const allocator = testing.allocator;

    var x = try Vector.fromFloats(allocator, &[_]f64{ 1.0, 2.0, 3.0, 4.0, 5.0 });
    defer x.deinit();

    var y = try Vector.fromFloats(allocator, &[_]f64{ 2.0, 4.0, 6.0, 8.0, 10.0 });
    defer y.deinit();

    const corr = try Advanced.Statistics.correlation(x, y);
    try testing.expect(@abs(corr - 1.0) < 0.0001); // Perfect positive correlation
}

test "Advanced generators - arange" {
    const allocator = testing.allocator;

    var result = try Advanced.Generators.arange(allocator, 0.0, 5.0, 1.0);
    defer result.deinit();

    try testing.expect(result.len() == 5);
    try testing.expect(result.getFloatAt(0) == 0.0);
    try testing.expect(result.getFloatAt(4) == 4.0);
}

test "Advanced reshape - matrix transpose" {
    const allocator = testing.allocator;

    var vec = try Vector.fromFloats(allocator, &[_]f64{ 1.0, 2.0, 3.0, 4.0, 5.0, 6.0 });
    defer vec.deinit();

    var matrix = try Advanced.Reshape.Matrix.init(vec, 2, 3);
    var transposed = try matrix.transpose(allocator);
    defer transposed.vector.deinit();

    try testing.expect(transposed.rows == 3);
    try testing.expect(transposed.cols == 2);
    try testing.expect(transposed.get(0, 0) == 1.0); // Original (0,0)
    try testing.expect(transposed.get(1, 0) == 2.0); // Original (0,1)
}
