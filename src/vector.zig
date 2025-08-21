const std = @import("std");
const print = std.debug.print;
const Allocator = std.mem.Allocator;
const ArrayList = std.ArrayList;
const testing = std.testing;

/// Vector type enumeration
pub const VectorType = enum {
    int64,
    float64,
    bool,
};

/// Core Vector structure - dynamic typed vector for high performance
pub const Vector = struct {
    const Self = @This();

    /// Data storage - using tagged union for type safety
    data: union(VectorType) {
        int64: ArrayList(i64),
        float64: ArrayList(f64),
        bool: ArrayList(bool),
    },

    allocator: Allocator,

    /// Initialize empty vector of specified type
    pub fn init(allocator: Allocator, vector_type: VectorType) Self {
        return Self{
            .data = switch (vector_type) {
                .int64 => .{ .int64 = ArrayList(i64).init(allocator) },
                .float64 => .{ .float64 = ArrayList(f64).init(allocator) },
                .bool => .{ .bool = ArrayList(bool).init(allocator) },
            },
            .allocator = allocator,
        };
    }

    /// Initialize vector from integer slice
    pub fn fromInts(allocator: Allocator, values: []const i64) !Self {
        var vector = Self.init(allocator, .int64);
        try vector.data.int64.appendSlice(values);
        return vector;
    }

    /// Initialize vector from float slice
    pub fn fromFloats(allocator: Allocator, values: []const f64) !Self {
        var vector = Self.init(allocator, .float64);
        try vector.data.float64.appendSlice(values);
        return vector;
    }

    /// Initialize vector from boolean slice
    pub fn fromBools(allocator: Allocator, values: []const bool) !Self {
        var vector = Self.init(allocator, .bool);
        try vector.data.bool.appendSlice(values);
        return vector;
    }

    /// Initialize vector from single integer (scalar)
    pub fn fromInt(allocator: Allocator, value: i64) !Self {
        var vector = Self.init(allocator, .int64);
        try vector.data.int64.append(value);
        return vector;
    }

    /// Initialize vector from single float (scalar)
    pub fn fromFloat(allocator: Allocator, value: f64) !Self {
        var vector = Self.init(allocator, .float64);
        try vector.data.float64.append(value);
        return vector;
    }

    /// Deinitialize vector and free memory
    pub fn deinit(self: *Self) void {
        switch (self.data) {
            .int64 => |*arr| arr.deinit(),
            .float64 => |*arr| arr.deinit(),
            .bool => |*arr| arr.deinit(),
        }
    }

    /// Get vector length
    pub fn len(self: Self) usize {
        return switch (self.data) {
            .int64 => |arr| arr.items.len,
            .float64 => |arr| arr.items.len,
            .bool => |arr| arr.items.len,
        };
    }

    /// Get vector type
    pub fn getType(self: Self) VectorType {
        return std.meta.activeTag(self.data);
    }

    /// Check if vector is scalar (length 1)
    pub fn isScalar(self: Self) bool {
        return self.len() == 1;
    }

    /// Get scalar value as float (for single element vectors)
    pub fn toScalarFloat(self: Self) ?f64 {
        if (!self.isScalar()) return null;

        return switch (self.data) {
            .int64 => |arr| @floatFromInt(arr.items[0]),
            .float64 => |arr| arr.items[0],
            .bool => |arr| if (arr.items[0]) 1.0 else 0.0,
        };
    }

    /// Get scalar value as integer (for single element vectors)
    pub fn toScalarInt(self: Self) ?i64 {
        if (!self.isScalar()) return null;

        return switch (self.data) {
            .int64 => |arr| arr.items[0],
            .float64 => |arr| @intFromFloat(arr.items[0]),
            .bool => |arr| if (arr.items[0]) 1 else 0,
        };
    }

    /// Clone vector (deep copy)
    pub fn clone(self: Self) !Self {
        var result = Self.init(self.allocator, self.getType());

        switch (self.data) {
            .int64 => |arr| try result.data.int64.appendSlice(arr.items),
            .float64 => |arr| try result.data.float64.appendSlice(arr.items),
            .bool => |arr| try result.data.bool.appendSlice(arr.items),
        }

        return result;
    }

    /// Vector addition with SIMD optimization
    pub fn add(self: Self, other: Self) !Self {
        // Handle scalar broadcast
        if (self.isScalar() and !other.isScalar()) {
            return other.addScalar(self);
        }
        if (!self.isScalar() and other.isScalar()) {
            return self.addScalar(other);
        }

        // Vector-vector addition
        if (self.len() != other.len()) {
            return error.DimensionMismatch;
        }

        // Use SIMD optimization for larger vectors
        const use_simd = self.len() >= 16; // SIMD threshold
        if (use_simd) {
            return self.addSIMD(other);
        }

        // Type promotion: int + float = float
        const result_type = if (self.getType() == .float64 or other.getType() == .float64)
            VectorType.float64
        else
            self.getType();

        var result = Self.init(self.allocator, result_type);

        const n = self.len();
        try result.data.float64.ensureCapacity(n);

        for (0..n) |i| {
            const a = self.getFloatAt(i);
            const b = other.getFloatAt(i);
            try result.data.float64.append(a + b);
        }

        return result;
    }

    /// SIMD-optimized addition
    fn addSIMD(self: Self, other: Self) !Self {
        const VECTOR_WIDTH = 4;
        const SimdVector = @Vector(VECTOR_WIDTH, f64);

        const vector_len = self.len();
        var result = Self.init(self.allocator, .float64);
        try result.data.float64.ensureCapacity(vector_len);

        const simd_chunks = vector_len / VECTOR_WIDTH;
        var i: usize = 0;

        // Process VECTOR_WIDTH elements at a time
        while (i < simd_chunks * VECTOR_WIDTH) : (i += VECTOR_WIDTH) {
            var left_simd: SimdVector = undefined;
            var right_simd: SimdVector = undefined;

            inline for (0..VECTOR_WIDTH) |j| {
                left_simd[j] = self.getFloatAt(i + j);
                right_simd[j] = other.getFloatAt(i + j);
            }

            const result_simd = left_simd + right_simd;

            inline for (0..VECTOR_WIDTH) |j| {
                try result.data.float64.append(result_simd[j]);
            }
        }

        // Handle remaining elements
        while (i < vector_len) : (i += 1) {
            const a = self.getFloatAt(i);
            const b = other.getFloatAt(i);
            try result.data.float64.append(a + b);
        }

        return result;
    }

    /// Vector subtraction
    pub fn sub(self: Self, other: Self) !Self {
        if (self.isScalar() and !other.isScalar()) {
            return other.subFromScalar(self);
        }
        if (!self.isScalar() and other.isScalar()) {
            return self.subScalar(other);
        }

        if (self.len() != other.len()) {
            return error.DimensionMismatch;
        }

        const result_type = if (self.getType() == .float64 or other.getType() == .float64)
            VectorType.float64
        else
            self.getType();

        var result = Self.init(self.allocator, result_type);

        const n = self.len();
        try result.data.float64.ensureCapacity(n);

        for (0..n) |i| {
            const a = self.getFloatAt(i);
            const b = other.getFloatAt(i);
            try result.data.float64.append(a - b);
        }

        return result;
    }

    /// Vector multiplication
    pub fn mul(self: Self, other: Self) !Self {
        if (self.isScalar() and !other.isScalar()) {
            return other.mulScalar(self);
        }
        if (!self.isScalar() and other.isScalar()) {
            return self.mulScalar(other);
        }

        if (self.len() != other.len()) {
            return error.DimensionMismatch;
        }

        const result_type = if (self.getType() == .float64 or other.getType() == .float64)
            VectorType.float64
        else
            self.getType();

        var result = Self.init(self.allocator, result_type);

        const n = self.len();
        try result.data.float64.ensureCapacity(n);

        for (0..n) |i| {
            const a = self.getFloatAt(i);
            const b = other.getFloatAt(i);
            try result.data.float64.append(a * b);
        }

        return result;
    }

    /// Add scalar to vector
    pub fn addScalar(self: Self, scalar: Self) !Self {
        if (!scalar.isScalar()) return error.NotScalar;

        const scalar_val = scalar.toScalarFloat() orelse return error.InvalidScalar;
        var result = try self.clone();

        switch (result.data) {
            .int64 => |*arr| {
                // Convert to float if adding float
                if (scalar.getType() == .float64) {
                    var float_result = Self.init(self.allocator, .float64);
                    try float_result.data.float64.ensureCapacity(arr.items.len);
                    for (arr.items) |val| {
                        try float_result.data.float64.append(@as(f64, @floatFromInt(val)) + scalar_val);
                    }
                    result.deinit();
                    return float_result;
                } else {
                    const scalar_int = scalar.toScalarInt() orelse return error.InvalidScalar;
                    for (arr.items) |*val| {
                        val.* += scalar_int;
                    }
                }
            },
            .float64 => |*arr| {
                for (arr.items) |*val| {
                    val.* += scalar_val;
                }
            },
            .bool => |*arr| {
                const scalar_bool = scalar_val > 0.5;
                for (arr.items) |*val| {
                    val.* = val.* or scalar_bool;
                }
            },
        }

        return result;
    }

    /// Subtract scalar from vector
    pub fn subScalar(self: Self, scalar: Self) !Self {
        if (!scalar.isScalar()) return error.NotScalar;

        const scalar_val = scalar.toScalarFloat() orelse return error.InvalidScalar;
        var result = try self.clone();

        switch (result.data) {
            .int64 => |*arr| {
                if (scalar.getType() == .float64) {
                    var float_result = Self.init(self.allocator, .float64);
                    try float_result.data.float64.ensureCapacity(arr.items.len);
                    for (arr.items) |val| {
                        try float_result.data.float64.append(@as(f64, @floatFromInt(val)) - scalar_val);
                    }
                    result.deinit();
                    return float_result;
                } else {
                    const scalar_int = scalar.toScalarInt() orelse return error.InvalidScalar;
                    for (arr.items) |*val| {
                        val.* -= scalar_int;
                    }
                }
            },
            .float64 => |*arr| {
                for (arr.items) |*val| {
                    val.* -= scalar_val;
                }
            },
            .bool => return error.InvalidOperation,
        }

        return result;
    }

    /// Subtract vector from scalar (scalar - vector)
    pub fn subFromScalar(self: Self, scalar: Self) !Self {
        if (!scalar.isScalar()) return error.NotScalar;

        const scalar_val = scalar.toScalarFloat() orelse return error.InvalidScalar;
        var result = Self.init(self.allocator, .float64);

        const n = self.len();
        try result.data.float64.ensureCapacity(n);

        for (0..n) |i| {
            const val = self.getFloatAt(i);
            try result.data.float64.append(scalar_val - val);
        }

        return result;
    }

    /// Multiply vector by scalar
    pub fn mulScalar(self: Self, scalar: Self) !Self {
        if (!scalar.isScalar()) return error.NotScalar;

        const scalar_val = scalar.toScalarFloat() orelse return error.InvalidScalar;
        var result = try self.clone();

        switch (result.data) {
            .int64 => |*arr| {
                if (scalar.getType() == .float64) {
                    var float_result = Self.init(self.allocator, .float64);
                    try float_result.data.float64.ensureCapacity(arr.items.len);
                    for (arr.items) |val| {
                        try float_result.data.float64.append(@as(f64, @floatFromInt(val)) * scalar_val);
                    }
                    result.deinit();
                    return float_result;
                } else {
                    const scalar_int = scalar.toScalarInt() orelse return error.InvalidScalar;
                    for (arr.items) |*val| {
                        val.* *= scalar_int;
                    }
                }
            },
            .float64 => |*arr| {
                for (arr.items) |*val| {
                    val.* *= scalar_val;
                }
            },
            .bool => return error.InvalidOperation,
        }

        return result;
    }

    /// Get element at index as float
    pub fn getFloatAt(self: Self, index: usize) f64 {
        return switch (self.data) {
            .int64 => |arr| @floatFromInt(arr.items[index]),
            .float64 => |arr| arr.items[index],
            .bool => |arr| if (arr.items[index]) 1.0 else 0.0,
        };
    }

    /// Get element at index as integer
    pub fn getIntAt(self: Self, index: usize) i64 {
        return switch (self.data) {
            .int64 => |arr| arr.items[index],
            .float64 => |arr| @intFromFloat(arr.items[index]),
            .bool => |arr| if (arr.items[index]) 1 else 0,
        };
    }

    /// Sum all elements
    pub fn sum(self: Self) !Self {
        if (self.len() == 0) {
            return Self.fromInt(self.allocator, 0);
        }

        var total: f64 = 0;
        for (0..self.len()) |i| {
            total += self.getFloatAt(i);
        }

        // Return integer if all were integers and result is whole number
        if (self.getType() == .int64 and total == @floor(total)) {
            return Self.fromInt(self.allocator, @intFromFloat(total));
        } else {
            return Self.fromFloat(self.allocator, total);
        }
    }

    /// Find maximum element
    pub fn max(self: Self) !Self {
        if (self.len() == 0) {
            return error.EmptyVector;
        }

        var max_val = self.getFloatAt(0);
        for (1..self.len()) |i| {
            const val = self.getFloatAt(i);
            if (val > max_val) {
                max_val = val;
            }
        }

        if (self.getType() == .int64 and max_val == @floor(max_val)) {
            return Self.fromInt(self.allocator, @intFromFloat(max_val));
        } else {
            return Self.fromFloat(self.allocator, max_val);
        }
    }

    /// Find minimum element
    pub fn min(self: Self) !Self {
        if (self.len() == 0) {
            return error.EmptyVector;
        }

        var min_val = self.getFloatAt(0);
        for (1..self.len()) |i| {
            const val = self.getFloatAt(i);
            if (val < min_val) {
                min_val = val;
            }
        }

        if (self.getType() == .int64 and min_val == @floor(min_val)) {
            return Self.fromInt(self.allocator, @intFromFloat(min_val));
        } else {
            return Self.fromFloat(self.allocator, min_val);
        }
    }

    /// Apply function to each element
    pub fn map(self: Self, comptime func: fn (f64) f64) !Self {
        var result = Self.init(self.allocator, .float64);
        try result.data.float64.ensureCapacity(self.len());

        for (0..self.len()) |i| {
            const val = self.getFloatAt(i);
            try result.data.float64.append(func(val));
        }

        return result;
    }

    /// Pretty print vector
    pub fn print(self: Self) void {
        switch (self.data) {
            .int64 => |arr| {
                std.debug.print("Vec([");
                for (arr.items, 0..) |val, i| {
                    if (i > 0) std.debug.print(", ");
                    std.debug.print("{}", .{val});
                }
                std.debug.print("])\n");
            },
            .float64 => |arr| {
                std.debug.print("Vec([");
                for (arr.items, 0..) |val, i| {
                    if (i > 0) std.debug.print(", ");
                    std.debug.print("{d:.6}", .{val});
                }
                std.debug.print("])\n");
            },
            .bool => |arr| {
                std.debug.print("Vec([");
                for (arr.items, 0..) |val, i| {
                    if (i > 0) std.debug.print(", ");
                    std.debug.print("{}", .{val});
                }
                std.debug.print("])\n");
            },
        }
    }

    // Arrow/Parquet integration methods

    /// Create Vector from Arrow Array (zero-copy when possible)
    pub fn fromArrowArray(allocator: Allocator, array: anytype) !Self {
        const Arrow = @import("arrow.zig").Arrow;
        return Arrow.Convert.arrayToVector(allocator, array);
    }

    /// Convert Vector to Arrow Array
    pub fn toArrowArray(self: Self, allocator: Allocator) !@import("arrow.zig").Arrow.Array {
        const Arrow = @import("arrow.zig").Arrow;
        return Arrow.Convert.vectorToArray(allocator, self);
    }

    /// Check if Vector is compatible with Arrow type
    pub fn isArrowCompatible(self: Self) bool {
        return switch (self.getType()) {
            .int64, .float64, .bool => true,
        };
    }

    /// Get Arrow data type for this Vector
    pub fn getArrowDataType(self: Self) @import("arrow.zig").Arrow.DataType {
        const Arrow = @import("arrow.zig").Arrow;
        return Arrow.DataType.fromVectorType(self.getType());
    }

    /// Load Vector from Parquet file
    pub fn fromParquet(allocator: Allocator, file_path: []const u8, column_name: []const u8) !Self {
        const Parquet = @import("parquet.zig").Parquet;

        var reader = try Parquet.Reader.open(allocator, file_path);
        defer reader.deinit();

        const column_names = [_][]const u8{column_name};
        const vectors = try reader.readColumns(&column_names);
        defer allocator.free(vectors);

        if (vectors.len == 0) return error.ColumnNotFound;

        // Return copy of the vector
        return try vectors[0].clone();
    }

    /// Save Vector to Parquet file
    pub fn toParquet(self: Self, allocator: Allocator, file_path: []const u8, column_name: []const u8) !void {
        const Parquet = @import("parquet.zig").Parquet;

        var writer = try Parquet.Writer.create(allocator, file_path);
        defer writer.deinit();

        const column_names = [_][]const u8{column_name};
        const vectors = [_]Self{self};

        try writer.writeVectors(&column_names, &vectors);
    }

    /// Create Vector from Parquet column with type inference
    pub fn loadParquetColumn(allocator: Allocator, file_path: []const u8, column_name: []const u8) !Self {
        return fromParquet(allocator, file_path, column_name);
    }

    /// Save multiple vectors to Parquet file as table
    pub fn saveVectorsToParquet(allocator: Allocator, file_path: []const u8, column_names: []const []const u8, vectors: []Self) !void {
        const Parquet = @import("parquet.zig").Parquet;

        var writer = try Parquet.Writer.create(allocator, file_path);
        defer writer.deinit();

        try writer.writeVectors(column_names, vectors);
    }

    /// Load multiple columns from Parquet as vectors
    pub fn loadParquetColumns(allocator: Allocator, file_path: []const u8, column_names: []const []const u8) ![]Self {
        const Parquet = @import("parquet.zig").Parquet;

        var reader = try Parquet.Reader.open(allocator, file_path);
        defer reader.deinit();

        return try reader.readColumns(column_names);
    }
};

// Tests
test "Vector creation and basic operations" {
    const allocator = testing.allocator;

    // Test integer vector
    var vec1 = try Vector.fromInts(allocator, &[_]i64{ 1, 2, 3, 4, 5 });
    defer vec1.deinit();

    try testing.expect(vec1.len() == 5);
    try testing.expect(vec1.getType() == .int64);

    // Test sum
    var sum_result = try vec1.sum();
    defer sum_result.deinit();
    try testing.expect(sum_result.toScalarInt().? == 15);

    // Test scalar operations
    var scalar = try Vector.fromInt(allocator, 10);
    defer scalar.deinit();

    var added = try vec1.addScalar(scalar);
    defer added.deinit();

    try testing.expect(added.getIntAt(0) == 11);
    try testing.expect(added.getIntAt(4) == 15);
}

test "Vector arithmetic operations" {
    const allocator = testing.allocator;

    var vec1 = try Vector.fromInts(allocator, &[_]i64{ 1, 2, 3 });
    defer vec1.deinit();

    var vec2 = try Vector.fromInts(allocator, &[_]i64{ 4, 5, 6 });
    defer vec2.deinit();

    // Test addition
    var result = try vec1.add(vec2);
    defer result.deinit();

    try testing.expect(result.getFloatAt(0) == 5.0);
    try testing.expect(result.getFloatAt(1) == 7.0);
    try testing.expect(result.getFloatAt(2) == 9.0);
}

test "Vector aggregation functions" {
    const allocator = testing.allocator;

    var vec = try Vector.fromInts(allocator, &[_]i64{ 3, 1, 4, 1, 5 });
    defer vec.deinit();

    // Test max
    var max_result = try vec.max();
    defer max_result.deinit();
    try testing.expect(max_result.toScalarInt().? == 5);

    // Test min
    var min_result = try vec.min();
    defer min_result.deinit();
    try testing.expect(min_result.toScalarInt().? == 1);
}

test "Vector map function" {
    const allocator = testing.allocator;

    var vec = try Vector.fromInts(allocator, &[_]i64{ 1, 4, 9, 16 });
    defer vec.deinit();

    // Test square root map
    var sqrt_result = try vec.map(std.math.sqrt);
    defer sqrt_result.deinit();

    try testing.expect(@abs(sqrt_result.getFloatAt(0) - 1.0) < 0.0001);
    try testing.expect(@abs(sqrt_result.getFloatAt(1) - 2.0) < 0.0001);
    try testing.expect(@abs(sqrt_result.getFloatAt(2) - 3.0) < 0.0001);
    try testing.expect(@abs(sqrt_result.getFloatAt(3) - 4.0) < 0.0001);
}
