const std = @import("std");
const Vector = @import("vector.zig").Vector;
const adverbs = @import("adverbs.zig");
const Allocator = std.mem.Allocator;
const ArrayList = std.ArrayList;
const testing = std.testing;

/// Comprehensive collection of VecLang verbs (primitive functions)
/// Organized by domain: math, logical, comparison, type conversion, etc.
pub const Verbs = struct {
    /// Mathematical verbs
    pub const Math = struct {
        /// Power function with integer exponent (faster than floating point)
        pub fn powerInt(allocator: Allocator, base: Vector, exponent: i32) !Vector {
            var result = Vector.init(allocator, .float64);
            try result.data.float64.ensureCapacity(base.len());

            for (0..base.len()) |i| {
                const val = base.getFloatAt(i);
                const powered = if (exponent >= 0)
                    std.math.powi(f64, val, exponent) catch val
                else
                    1.0 / (std.math.powi(f64, val, -exponent) catch val);
                try result.data.float64.append(powered);
            }

            return result;
        }

        /// Modular exponentiation
        pub fn modPow(allocator: Allocator, base: Vector, exponent: Vector, modulus: f64) !Vector {
            if (base.len() != exponent.len()) return error.DimensionMismatch;

            var result = Vector.init(allocator, .float64);
            try result.data.float64.ensureCapacity(base.len());

            for (0..base.len()) |i| {
                const b = base.getFloatAt(i);
                const e = exponent.getFloatAt(i);
                // Simple implementation - could be optimized
                const powered = std.math.pow(f64, b, e);
                const mod_result = @mod(powered, modulus);
                try result.data.float64.append(mod_result);
            }

            return result;
        }

        /// Factorial function
        pub fn factorial(allocator: Allocator, vector: Vector) !Vector {
            var result = Vector.init(allocator, .float64);
            try result.data.float64.ensureCapacity(vector.len());

            for (0..vector.len()) |i| {
                const val = vector.getFloatAt(i);
                const n = @as(i32, @intFromFloat(@round(val)));

                if (n < 0) {
                    try result.data.float64.append(std.math.nan(f64));
                } else if (n == 0 or n == 1) {
                    try result.data.float64.append(1.0);
                } else if (n > 170) {
                    try result.data.float64.append(std.math.inf(f64));
                } else {
                    var fact: f64 = 1.0;
                    for (2..@as(u32, @intCast(n + 1))) |j| {
                        fact *= @as(f64, @floatFromInt(j));
                    }
                    try result.data.float64.append(fact);
                }
            }

            return result;
        }

        /// Fibonacci sequence up to n terms
        pub fn fibonacci(allocator: Allocator, n: usize) !Vector {
            var result = Vector.init(allocator, .float64);
            try result.data.float64.ensureCapacity(n);

            if (n == 0) return result;

            try result.data.float64.append(0.0);
            if (n == 1) return result;

            try result.data.float64.append(1.0);
            if (n == 2) return result;

            for (2..n) |i| {
                const prev1 = result.getFloatAt(i - 1);
                const prev2 = result.getFloatAt(i - 2);
                try result.data.float64.append(prev1 + prev2);
            }

            return result;
        }

        /// Prime numbers up to n using Sieve of Eratosthenes
        pub fn primes(allocator: Allocator, n: usize) !Vector {
            if (n < 2) return Vector.init(allocator, .float64);

            var sieve = try allocator.alloc(bool, n + 1);
            defer allocator.free(sieve);

            // Initialize sieve
            for (sieve) |*val| {
                val.* = true;
            }
            sieve[0] = false;
            sieve[1] = false;

            // Sieve of Eratosthenes
            var i: usize = 2;
            while (i * i <= n) : (i += 1) {
                if (sieve[i]) {
                    var j = i * i;
                    while (j <= n) : (j += i) {
                        sieve[j] = false;
                    }
                }
            }

            // Collect primes
            var result = Vector.init(allocator, .float64);
            for (sieve, 0..) |is_prime, idx| {
                if (is_prime) {
                    try result.data.float64.append(@floatFromInt(idx));
                }
            }

            return result;
        }

        /// Greatest common divisor
        pub fn gcd(allocator: Allocator, a: Vector, b: Vector) !Vector {
            if (a.len() != b.len()) return error.DimensionMismatch;

            var result = Vector.init(allocator, .float64);
            try result.data.float64.ensureCapacity(a.len());

            for (0..a.len()) |i| {
                var x = @as(i64, @intFromFloat(@abs(a.getFloatAt(i))));
                var y = @as(i64, @intFromFloat(@abs(b.getFloatAt(i))));

                while (y != 0) {
                    const temp = y;
                    y = @rem(x, y);
                    x = temp;
                }

                try result.data.float64.append(@floatFromInt(x));
            }

            return result;
        }

        /// Least common multiple
        pub fn lcm(allocator: Allocator, a: Vector, b: Vector) !Vector {
            var gcd_result = try gcd(allocator, a, b);
            defer gcd_result.deinit();

            var result = Vector.init(allocator, .float64);
            try result.data.float64.ensureCapacity(a.len());

            for (0..a.len()) |i| {
                const x = @abs(a.getFloatAt(i));
                const y = @abs(b.getFloatAt(i));
                const gcd_val = gcd_result.getFloatAt(i);

                if (gcd_val == 0.0) {
                    try result.data.float64.append(0.0);
                } else {
                    try result.data.float64.append((x * y) / gcd_val);
                }
            }

            return result;
        }
    };

    /// Logical and comparison verbs
    pub const Logic = struct {
        /// Element-wise equality with tolerance
        pub fn equalTolerance(allocator: Allocator, a: Vector, b: Vector, tolerance: f64) !Vector {
            if (a.len() != b.len()) return error.DimensionMismatch;

            var result = Vector.init(allocator, .bool);
            try result.data.bool.ensureCapacity(a.len());

            for (0..a.len()) |i| {
                const diff = @abs(a.getFloatAt(i) - b.getFloatAt(i));
                try result.data.bool.append(diff <= tolerance);
            }

            return result;
        }

        /// Check if values are within range [min, max]
        pub fn inRange(allocator: Allocator, vector: Vector, min_val: f64, max_val: f64) !Vector {
            var result = Vector.init(allocator, .bool);
            try result.data.bool.ensureCapacity(vector.len());

            for (0..vector.len()) |i| {
                const val = vector.getFloatAt(i);
                try result.data.bool.append(val >= min_val and val <= max_val);
            }

            return result;
        }

        /// Find indices where condition is true
        pub fn findIndices(allocator: Allocator, condition: Vector) !Vector {
            var result = Vector.init(allocator, .float64);

            for (0..condition.len()) |i| {
                if (condition.getFloatAt(i) != 0.0) {
                    try result.data.float64.append(@floatFromInt(i));
                }
            }

            return result;
        }

        /// Count number of true values
        pub fn countTrue(condition: Vector) usize {
            var count: usize = 0;
            for (0..condition.len()) |i| {
                if (condition.getFloatAt(i) != 0.0) {
                    count += 1;
                }
            }
            return count;
        }

        /// All elements true?
        pub fn all(vector: Vector) bool {
            for (0..vector.len()) |i| {
                if (vector.getFloatAt(i) == 0.0) {
                    return false;
                }
            }
            return true;
        }

        /// Any element true?
        pub fn any(vector: Vector) bool {
            for (0..vector.len()) |i| {
                if (vector.getFloatAt(i) != 0.0) {
                    return true;
                }
            }
            return false;
        }
    };

    /// Type conversion and casting verbs
    pub const Convert = struct {
        /// Convert to integer (floor)
        pub fn toInteger(allocator: Allocator, vector: Vector) !Vector {
            var result = Vector.init(allocator, .int64);
            try result.data.int64.ensureCapacity(vector.len());

            for (0..vector.len()) |i| {
                const val = vector.getFloatAt(i);
                try result.data.int64.append(@intFromFloat(@floor(val)));
            }

            return result;
        }

        /// Convert to boolean (0.0 = false, others = true)
        pub fn toBoolean(allocator: Allocator, vector: Vector) !Vector {
            var result = Vector.init(allocator, .bool);
            try result.data.bool.ensureCapacity(vector.len());

            for (0..vector.len()) |i| {
                try result.data.bool.append(vector.getFloatAt(i) != 0.0);
            }

            return result;
        }

        /// Clamp values to range [min, max]
        pub fn clamp(allocator: Allocator, vector: Vector, min_val: f64, max_val: f64) !Vector {
            var result = Vector.init(allocator, .float64);
            try result.data.float64.ensureCapacity(vector.len());

            for (0..vector.len()) |i| {
                const val = vector.getFloatAt(i);
                const clamped = @max(min_val, @min(max_val, val));
                try result.data.float64.append(clamped);
            }

            return result;
        }

        /// Normalize to [0, 1] range
        pub fn normalize01(allocator: Allocator, vector: Vector) !Vector {
            var min_result = try vector.min();
            defer min_result.deinit();
            var max_result = try vector.max();
            defer max_result.deinit();

            const min_val = min_result.toScalarFloat() orelse 0.0;
            const max_val = max_result.toScalarFloat() orelse 1.0;
            const range = max_val - min_val;

            var result = Vector.init(allocator, .float64);
            try result.data.float64.ensureCapacity(vector.len());

            if (range == 0.0) {
                // All values are the same
                for (0..vector.len()) |_| {
                    try result.data.float64.append(0.0);
                }
            } else {
                for (0..vector.len()) |i| {
                    const normalized = (vector.getFloatAt(i) - min_val) / range;
                    try result.data.float64.append(normalized);
                }
            }

            return result;
        }

        /// Standardize to zero mean, unit variance
        pub fn standardize(allocator: Allocator, vector: Vector) !Vector {
            var sum_result = try vector.sum();
            defer sum_result.deinit();
            const mean = sum_result.toScalarFloat() orelse 0.0 / @as(f64, @floatFromInt(vector.len()));

            // Calculate standard deviation
            var var_sum: f64 = 0.0;
            for (0..vector.len()) |i| {
                const diff = vector.getFloatAt(i) - mean;
                var_sum += diff * diff;
            }
            const std_dev = std.math.sqrt(var_sum / @as(f64, @floatFromInt(vector.len())));

            var result = Vector.init(allocator, .float64);
            try result.data.float64.ensureCapacity(vector.len());

            if (std_dev == 0.0) {
                // All values are the same
                for (0..vector.len()) |_| {
                    try result.data.float64.append(0.0);
                }
            } else {
                for (0..vector.len()) |i| {
                    const standardized = (vector.getFloatAt(i) - mean) / std_dev;
                    try result.data.float64.append(standardized);
                }
            }

            return result;
        }
    };

    /// Set operations and membership verbs
    pub const Sets = struct {
        /// Get unique elements (removes duplicates)
        pub fn unique(allocator: Allocator, vector: Vector) !Vector {
            var seen = std.HashMap(i64, void, std.hash_map.AutoContext(i64), std.hash_map.default_max_load_percentage).init(allocator);
            defer seen.deinit();

            var result = Vector.init(allocator, .float64);

            for (0..vector.len()) |i| {
                const val = vector.getFloatAt(i);
                const key = @as(i64, @bitCast(val)); // Use bit representation as key

                if (!seen.contains(key)) {
                    try seen.put(key, {});
                    try result.data.float64.append(val);
                }
            }

            return result;
        }

        /// Check membership: which elements of a are in b
        pub fn isMember(allocator: Allocator, a: Vector, b: Vector) !Vector {
            var set_b = std.HashMap(i64, void, std.hash_map.AutoContext(i64), std.hash_map.default_max_load_percentage).init(allocator);
            defer set_b.deinit();

            // Build set from b
            for (0..b.len()) |i| {
                const val = b.getFloatAt(i);
                const key = @as(i64, @bitCast(val));
                try set_b.put(key, {});
            }

            var result = Vector.init(allocator, .bool);
            try result.data.bool.ensureCapacity(a.len());

            for (0..a.len()) |i| {
                const val = a.getFloatAt(i);
                const key = @as(i64, @bitCast(val));
                try result.data.bool.append(set_b.contains(key));
            }

            return result;
        }

        /// Set union (combines unique elements from both vectors)
        pub fn union_(allocator: Allocator, a: Vector, b: Vector) !Vector {
            var seen = std.HashMap(i64, void, std.hash_map.AutoContext(i64), std.hash_map.default_max_load_percentage).init(allocator);
            defer seen.deinit();

            var result = Vector.init(allocator, .float64);

            // Add elements from a
            for (0..a.len()) |i| {
                const val = a.getFloatAt(i);
                const key = @as(i64, @bitCast(val));
                if (!seen.contains(key)) {
                    try seen.put(key, {});
                    try result.data.float64.append(val);
                }
            }

            // Add elements from b
            for (0..b.len()) |i| {
                const val = b.getFloatAt(i);
                const key = @as(i64, @bitCast(val));
                if (!seen.contains(key)) {
                    try seen.put(key, {});
                    try result.data.float64.append(val);
                }
            }

            return result;
        }

        /// Set intersection (elements common to both vectors)
        pub fn intersection(allocator: Allocator, a: Vector, b: Vector) !Vector {
            var set_b = std.HashMap(i64, void, std.hash_map.AutoContext(i64), std.hash_map.default_max_load_percentage).init(allocator);
            defer set_b.deinit();

            var seen = std.HashMap(i64, void, std.hash_map.AutoContext(i64), std.hash_map.default_max_load_percentage).init(allocator);
            defer seen.deinit();

            // Build set from b
            for (0..b.len()) |i| {
                const val = b.getFloatAt(i);
                const key = @as(i64, @bitCast(val));
                try set_b.put(key, {});
            }

            var result = Vector.init(allocator, .float64);

            // Find common elements in a
            for (0..a.len()) |i| {
                const val = a.getFloatAt(i);
                const key = @as(i64, @bitCast(val));
                if (set_b.contains(key) and !seen.contains(key)) {
                    try seen.put(key, {});
                    try result.data.float64.append(val);
                }
            }

            return result;
        }

        /// Set difference (elements in a but not in b)
        pub fn difference(allocator: Allocator, a: Vector, b: Vector) !Vector {
            var set_b = std.HashMap(i64, void, std.hash_map.AutoContext(i64), std.hash_map.default_max_load_percentage).init(allocator);
            defer set_b.deinit();

            var seen = std.HashMap(i64, void, std.hash_map.AutoContext(i64), std.hash_map.default_max_load_percentage).init(allocator);
            defer seen.deinit();

            // Build set from b
            for (0..b.len()) |i| {
                const val = b.getFloatAt(i);
                const key = @as(i64, @bitCast(val));
                try set_b.put(key, {});
            }

            var result = Vector.init(allocator, .float64);

            // Find elements in a but not in b
            for (0..a.len()) |i| {
                const val = a.getFloatAt(i);
                const key = @as(i64, @bitCast(val));
                if (!set_b.contains(key) and !seen.contains(key)) {
                    try seen.put(key, {});
                    try result.data.float64.append(val);
                }
            }

            return result;
        }
    };

    /// Utility and helper verbs
    pub const Utility = struct {
        /// Create index vector (0, 1, 2, ..., n-1)
        pub fn indices(allocator: Allocator, n: usize) !Vector {
            var result = Vector.init(allocator, .float64);
            try result.data.float64.ensureCapacity(n);

            for (0..n) |i| {
                try result.data.float64.append(@floatFromInt(i));
            }

            return result;
        }

        /// Replicate each element n times
        pub fn replicate(allocator: Allocator, vector: Vector, n: usize) !Vector {
            var result = Vector.init(allocator, .float64);
            try result.data.float64.ensureCapacity(vector.len() * n);

            for (0..vector.len()) |i| {
                const val = vector.getFloatAt(i);
                for (0..n) |_| {
                    try result.data.float64.append(val);
                }
            }

            return result;
        }

        /// Take first n elements
        pub fn take(allocator: Allocator, vector: Vector, n: usize) !Vector {
            const actual_n = @min(n, vector.len());
            var result = Vector.init(allocator, .float64);
            try result.data.float64.ensureCapacity(actual_n);

            for (0..actual_n) |i| {
                try result.data.float64.append(vector.getFloatAt(i));
            }

            return result;
        }

        /// Drop first n elements
        pub fn drop(allocator: Allocator, vector: Vector, n: usize) !Vector {
            if (n >= vector.len()) {
                return Vector.init(allocator, .float64);
            }

            const remaining = vector.len() - n;
            var result = Vector.init(allocator, .float64);
            try result.data.float64.ensureCapacity(remaining);

            for (n..vector.len()) |i| {
                try result.data.float64.append(vector.getFloatAt(i));
            }

            return result;
        }

        /// Rotate vector by n positions (positive = right, negative = left)
        pub fn rotate(allocator: Allocator, vector: Vector, n: i32) !Vector {
            if (vector.len() == 0) {
                return Vector.init(allocator, .float64);
            }

            const len = @as(i32, @intCast(vector.len()));
            const actual_n = @rem(n, len);
            const shift = if (actual_n < 0) len + actual_n else actual_n;

            var result = Vector.init(allocator, .float64);
            try result.data.float64.ensureCapacity(vector.len());

            for (0..vector.len()) |i| {
                const src_idx = (@as(i32, @intCast(i)) - shift + len) % len;
                try result.data.float64.append(vector.getFloatAt(@intCast(src_idx)));
            }

            return result;
        }
    };
};

// Tests
test "Math verbs - factorial" {
    const allocator = testing.allocator;

    var input = try Vector.fromFloats(allocator, &[_]f64{ 0, 1, 2, 3, 4, 5 });
    defer input.deinit();

    var result = try Verbs.Math.factorial(allocator, input);
    defer result.deinit();

    try testing.expect(result.getFloatAt(0) == 1.0); // 0!
    try testing.expect(result.getFloatAt(1) == 1.0); // 1!
    try testing.expect(result.getFloatAt(2) == 2.0); // 2!
    try testing.expect(result.getFloatAt(3) == 6.0); // 3!
    try testing.expect(result.getFloatAt(4) == 24.0); // 4!
    try testing.expect(result.getFloatAt(5) == 120.0); // 5!
}

test "Logic verbs - in range" {
    const allocator = testing.allocator;

    var input = try Vector.fromFloats(allocator, &[_]f64{ -1, 0, 1, 2, 3, 4, 5 });
    defer input.deinit();

    var result = try Verbs.Logic.inRange(allocator, input, 0.0, 3.0);
    defer result.deinit();

    try testing.expect(result.getType() == .bool);
    try testing.expect(result.data.bool.items[0] == false); // -1
    try testing.expect(result.data.bool.items[1] == true); // 0
    try testing.expect(result.data.bool.items[2] == true); // 1
    try testing.expect(result.data.bool.items[3] == true); // 2
    try testing.expect(result.data.bool.items[4] == true); // 3
    try testing.expect(result.data.bool.items[5] == false); // 4
    try testing.expect(result.data.bool.items[6] == false); // 5
}

test "Sets verbs - unique" {
    const allocator = testing.allocator;

    var input = try Vector.fromFloats(allocator, &[_]f64{ 1, 2, 2, 3, 1, 4, 3 });
    defer input.deinit();

    var result = try Verbs.Sets.unique(allocator, input);
    defer result.deinit();

    // Should contain unique elements: 1, 2, 3, 4
    try testing.expect(result.len() == 4);
}

test "Utility verbs - rotate" {
    const allocator = testing.allocator;

    var input = try Vector.fromFloats(allocator, &[_]f64{ 1, 2, 3, 4, 5 });
    defer input.deinit();

    var result = try Verbs.Utility.rotate(allocator, input, 2);
    defer result.deinit();

    // Rotated right by 2: [4, 5, 1, 2, 3]
    try testing.expect(result.getFloatAt(0) == 4.0);
    try testing.expect(result.getFloatAt(1) == 5.0);
    try testing.expect(result.getFloatAt(2) == 1.0);
    try testing.expect(result.getFloatAt(3) == 2.0);
    try testing.expect(result.getFloatAt(4) == 3.0);
}
