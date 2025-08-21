const std = @import("std");
const veclang = @import("../src/veclang.zig");
const vector = @import("../src/vector.zig");
const adverbs = @import("../src/adverbs.zig");
const print = std.debug.print;

/// Benchmark configuration
const BenchConfig = struct {
    name: []const u8,
    iterations: usize = 1000,
    warmup_iterations: usize = 100,
    data_sizes: []const usize = &[_]usize{ 100, 1000, 10000 },
};

/// Benchmark result
const BenchResult = struct {
    name: []const u8,
    data_size: usize,
    avg_time_ns: f64,
    throughput_ops_per_sec: f64,

    pub fn print_result(self: BenchResult) void {
        const time_us = self.avg_time_ns / 1000.0;
        const throughput_mops = self.throughput_ops_per_sec / 1_000_000.0;

        print("  {s:<25} | Size: {d:>6} | Time: {d:>8.2f} μs | Throughput: {d:>8.2f} Mops/s\n", .{ self.name, self.data_size, time_us, throughput_mops });
    }
};

/// Benchmark runner
const BenchRunner = struct {
    const Self = @This();

    allocator: std.mem.Allocator,
    vl: veclang.VecLang,
    results: std.ArrayList(BenchResult),

    pub fn init(allocator: std.mem.Allocator) !Self {
        return Self{
            .allocator = allocator,
            .vl = try veclang.createFullVecLang(allocator),
            .results = std.ArrayList(BenchResult).init(allocator),
        };
    }

    pub fn deinit(self: *Self) void {
        self.vl.deinit();
        self.results.deinit();
    }

    /// Run a benchmark with given configuration
    pub fn benchmark(self: *Self, config: BenchConfig, bench_func: anytype) !void {
        for (config.data_sizes) |size| {
            // Warmup
            for (0..config.warmup_iterations) |_| {
                _ = try bench_func(self.allocator, size);
            }

            // Actual benchmark
            var total_time_ns: u64 = 0;

            for (0..config.iterations) |_| {
                const start_time = std.time.nanoTimestamp();
                _ = try bench_func(self.allocator, size);
                const end_time = std.time.nanoTimestamp();

                total_time_ns += @as(u64, @intCast(end_time - start_time));
            }

            const avg_time_ns = @as(f64, @floatFromInt(total_time_ns)) / @as(f64, @floatFromInt(config.iterations));
            const throughput = @as(f64, @floatFromInt(size)) / (avg_time_ns / 1_000_000_000.0);

            const result = BenchResult{
                .name = config.name,
                .data_size = size,
                .avg_time_ns = avg_time_ns,
                .throughput_ops_per_sec = throughput,
            };

            try self.results.append(result);
            result.print_result();
        }
    }

    /// Print summary of all results
    pub fn print_summary(self: Self) void {
        print("\n🏆 Benchmark Summary\n");
        print("===================\n");

        var best_throughput: f64 = 0;
        var best_benchmark: ?BenchResult = null;

        for (self.results.items) |result| {
            if (result.throughput_ops_per_sec > best_throughput) {
                best_throughput = result.throughput_ops_per_sec;
                best_benchmark = result;
            }
        }

        if (best_benchmark) |best| {
            print("🚀 Best Performance: {s} with {d:.2f} Mops/s (size: {d})\n", .{ best.name, best.throughput_ops_per_sec / 1_000_000.0, best.data_size });
        }

        print("📊 Total benchmarks run: {d}\n", .{self.results.items.len});
    }
};

/// Benchmark functions
fn benchVectorCreation(allocator: std.mem.Allocator, size: usize) !vector.Vector {
    var data = try allocator.alloc(f64, size);
    defer allocator.free(data);

    for (data, 0..) |*val, i| {
        val.* = @floatFromInt(i);
    }

    return vector.Vector.fromFloats(allocator, data);
}

fn benchVectorAddition(allocator: std.mem.Allocator, size: usize) !vector.Vector {
    var data = try allocator.alloc(f64, size);
    defer allocator.free(data);

    for (data, 0..) |*val, i| {
        val.* = @floatFromInt(i);
    }

    var vec1 = try vector.Vector.fromFloats(allocator, data);
    defer vec1.deinit();

    var vec2 = try vector.Vector.fromFloats(allocator, data);
    defer vec2.deinit();

    return vec1.add(vec2);
}

fn benchVectorMultiplication(allocator: std.mem.Allocator, size: usize) !vector.Vector {
    var data = try allocator.alloc(f64, size);
    defer allocator.free(data);

    for (data, 0..) |*val, i| {
        val.* = @floatFromInt(i + 1);
    }

    var vec1 = try vector.Vector.fromFloats(allocator, data);
    defer vec1.deinit();

    var vec2 = try vector.Vector.fromFloats(allocator, data);
    defer vec2.deinit();

    return vec1.mul(vec2);
}

fn benchVectorSum(allocator: std.mem.Allocator, size: usize) !vector.Vector {
    var data = try allocator.alloc(f64, size);
    defer allocator.free(data);

    for (data, 0..) |*val, i| {
        val.* = @floatFromInt(i + 1);
    }

    var vec = try vector.Vector.fromFloats(allocator, data);
    defer vec.deinit();

    return vec.sum();
}

fn benchAdverbReduce(allocator: std.mem.Allocator, size: usize) !vector.Vector {
    var data = try allocator.alloc(f64, size);
    defer allocator.free(data);

    for (data, 0..) |*val, i| {
        val.* = @floatFromInt(i + 1);
    }

    var vec = try vector.Vector.fromFloats(allocator, data);
    defer vec.deinit();

    return adverbs.AdverbEngine.reduce(allocator, adverbs.BuiltinFunctions.add, vec);
}

fn benchAdverbScan(allocator: std.mem.Allocator, size: usize) !vector.Vector {
    var data = try allocator.alloc(f64, size);
    defer allocator.free(data);

    for (data, 0..) |*val, i| {
        val.* = @floatFromInt(i + 1);
    }

    var vec = try vector.Vector.fromFloats(allocator, data);
    defer vec.deinit();

    return adverbs.AdverbEngine.scan(allocator, adverbs.BuiltinFunctions.add, vec);
}

fn benchAdverbEach(allocator: std.mem.Allocator, size: usize) !vector.Vector {
    var data = try allocator.alloc(f64, size);
    defer allocator.free(data);

    for (data, 0..) |*val, i| {
        val.* = @floatFromInt((i + 1) * (i + 1)); // squares for sqrt
    }

    var vec = try vector.Vector.fromFloats(allocator, data);
    defer vec.deinit();

    return adverbs.AdverbEngine.each(allocator, adverbs.BuiltinFunctions.sqrt, vec);
}

fn benchHFTSMA(allocator: std.mem.Allocator, size: usize) !vector.Vector {
    var data = try allocator.alloc(f64, size);
    defer allocator.free(data);

    var rng = std.rand.DefaultPrng.init(@bitCast(std.time.timestamp()));
    var price: f64 = 100.0;

    for (data) |*val| {
        const change = (rng.random().float(f64) - 0.5) * 0.02;
        price *= (1.0 + change);
        val.* = price;
    }

    var vec = try vector.Vector.fromFloats(allocator, data);
    defer vec.deinit();

    return adverbs.HFTAdverbs.sma(allocator, vec, 20);
}

fn benchHFTEMA(allocator: std.mem.Allocator, size: usize) !vector.Vector {
    var data = try allocator.alloc(f64, size);
    defer allocator.free(data);

    var rng = std.rand.DefaultPrng.init(@bitCast(std.time.timestamp()));
    var price: f64 = 100.0;

    for (data) |*val| {
        const change = (rng.random().float(f64) - 0.5) * 0.02;
        price *= (1.0 + change);
        val.* = price;
    }

    var vec = try vector.Vector.fromFloats(allocator, data);
    defer vec.deinit();

    return adverbs.HFTAdverbs.ema(allocator, vec, 0.1);
}

fn benchHFTMomentum(allocator: std.mem.Allocator, size: usize) !vector.Vector {
    var data = try allocator.alloc(f64, size);
    defer allocator.free(data);

    var rng = std.rand.DefaultPrng.init(@bitCast(std.time.timestamp()));
    var price: f64 = 100.0;

    for (data) |*val| {
        const change = (rng.random().float(f64) - 0.5) * 0.02;
        price *= (1.0 + change);
        val.* = price;
    }

    var vec = try vector.Vector.fromFloats(allocator, data);
    defer vec.deinit();

    return adverbs.HFTAdverbs.priceMomentum(allocator, vec, 1);
}

fn benchExpressionEvaluation(allocator: std.mem.Allocator, size: usize) !vector.Vector {
    _ = size; // Expression evaluation doesn't depend on data size directly

    var vl = try veclang.createFullVecLang(allocator);
    defer vl.deinit();

    return vl.eval("[1,2,3,4,5] + [6,7,8,9,10]");
}

/// Extreme performance test - nanosecond precision
fn benchNanosecondOperations() !void {
    print("\n⚡ Extreme Performance Test (Nanosecond Precision)\n");
    print("==============================================\n");

    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    const iterations = 10000;
    const data_size = 10;

    // Create test data
    var data = try allocator.alloc(f64, data_size);
    defer allocator.free(data);

    for (data, 0..) |*val, i| {
        val.* = @floatFromInt(i + 1);
    }

    // Test vector creation speed
    var total_time: u64 = 0;
    for (0..iterations) |_| {
        const start = std.time.nanoTimestamp();
        var vec = try vector.Vector.fromFloats(allocator, data);
        defer vec.deinit();
        const end = std.time.nanoTimestamp();
        total_time += @as(u64, @intCast(end - start));
    }

    const avg_time_ns = @as(f64, @floatFromInt(total_time)) / @as(f64, @floatFromInt(iterations));
    print("  Vector Creation:     {d:>8.0f} ns avg\n", .{avg_time_ns});

    // Test scalar operations
    var vec1 = try vector.Vector.fromFloats(allocator, data);
    defer vec1.deinit();

    var vec2 = try vector.Vector.fromFloats(allocator, data);
    defer vec2.deinit();

    total_time = 0;
    for (0..iterations) |_| {
        const start = std.time.nanoTimestamp();
        var result = try vec1.add(vec2);
        defer result.deinit();
        const end = std.time.nanoTimestamp();
        total_time += @as(u64, @intCast(end - start));
    }

    const add_time_ns = @as(f64, @floatFromInt(total_time)) / @as(f64, @floatFromInt(iterations));
    print("  Vector Addition:     {d:>8.0f} ns avg\n", .{add_time_ns});

    // Test adverb operations
    total_time = 0;
    for (0..iterations) |_| {
        const start = std.time.nanoTimestamp();
        var result = try adverbs.AdverbEngine.reduce(allocator, adverbs.BuiltinFunctions.add, vec1);
        defer result.deinit();
        const end = std.time.nanoTimestamp();
        total_time += @as(u64, @intCast(end - start));
    }

    const reduce_time_ns = @as(f64, @floatFromInt(total_time)) / @as(f64, @floatFromInt(iterations));
    print("  Reduce Operation:    {d:>8.0f} ns avg\n", .{reduce_time_ns});

    // Find minimum time achieved
    const min_time = @min(@min(avg_time_ns, add_time_ns), reduce_time_ns);
    print("\n🏆 Fastest Operation:   {d:>8.0f} ns\n", .{min_time});

    if (min_time < 1000) {
        print("🚀 Sub-microsecond performance achieved! ⚡\n");
    }
}

/// Main benchmark entry point
pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    print("🚀 VecLang Zig Performance Benchmark Suite\n");
    print("==========================================\n\n");

    var runner = try BenchRunner.init(allocator);
    defer runner.deinit();

    // Vector operations benchmarks
    print("📊 Vector Operations\n");
    print("-------------------\n");

    try runner.benchmark(BenchConfig{ .name = "Vector Creation" }, benchVectorCreation);
    try runner.benchmark(BenchConfig{ .name = "Vector Addition" }, benchVectorAddition);
    try runner.benchmark(BenchConfig{ .name = "Vector Multiplication" }, benchVectorMultiplication);
    try runner.benchmark(BenchConfig{ .name = "Vector Sum" }, benchVectorSum);

    print("\n🎭 Adverbs Operations\n");
    print("--------------------\n");

    try runner.benchmark(BenchConfig{ .name = "Reduce (+/)" }, benchAdverbReduce);
    try runner.benchmark(BenchConfig{ .name = "Scan (+\\)" }, benchAdverbScan);
    try runner.benchmark(BenchConfig{ .name = "Each (sqrt')" }, benchAdverbEach);

    print("\n📈 HFT Functions\n");
    print("---------------\n");

    try runner.benchmark(BenchConfig{ .name = "SMA(20)" }, benchHFTSMA);
    try runner.benchmark(BenchConfig{ .name = "EMA(0.1)" }, benchHFTEMA);
    try runner.benchmark(BenchConfig{ .name = "Momentum(1)" }, benchHFTMomentum);

    print("\n⚙️  Expression Evaluation\n");
    print("------------------------\n");

    try runner.benchmark(BenchConfig{ .name = "Expression Parse+Eval", .data_sizes = &[_]usize{1}, .iterations = 1000 }, benchExpressionEvaluation);

    // Extreme performance test
    try benchNanosecondOperations();

    // Summary
    runner.print_summary();

    print("\n✅ Benchmark suite completed!\n");
    print("💡 Tip: Run with 'zig build benchmark --release=fast' for maximum performance\n");
}

