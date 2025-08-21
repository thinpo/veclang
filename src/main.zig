const std = @import("std");
const veclang = @import("veclang.zig");
const print = std.debug.print;

/// REPL (Read-Eval-Print Loop) for VecLang
const REPL = struct {
    const Self = @This();

    vl: veclang.VecLang,
    allocator: std.mem.Allocator,

    pub fn init(allocator: std.mem.Allocator) !Self {
        return Self{
            .vl = try veclang.createFullVecLang(allocator),
            .allocator = allocator,
        };
    }

    pub fn deinit(self: *Self) void {
        self.vl.deinit();
    }

    pub fn run(self: *Self) !void {
        const stdin = std.io.getStdIn().reader();

        print("🎭 VecLang Zig Implementation\n");
        print("APL/kdb-style vector processing language\n");
        print("Type 'exit' to quit, 'help' for help\n");
        print("================================\n\n");

        while (true) {
            print("veclang> ");

            // Read input
            var buffer: [1024]u8 = undefined;
            if (try stdin.readUntilDelimiterOrEof(buffer[0..], '\n')) |input| {
                const line = std.mem.trim(u8, input, " \t\r\n");

                if (line.len == 0) continue;

                // Handle special commands
                if (std.mem.eql(u8, line, "exit") or std.mem.eql(u8, line, "quit")) {
                    print("Goodbye! 👋\n");
                    break;
                } else if (std.mem.eql(u8, line, "help")) {
                    self.showHelp();
                    continue;
                } else if (std.mem.eql(u8, line, "vars")) {
                    try self.showVariables();
                    continue;
                } else if (std.mem.eql(u8, line, "funcs")) {
                    try self.showFunctions();
                    continue;
                } else if (std.mem.startsWith(u8, line, "let ")) {
                    try self.handleAssignment(line[4..]);
                    continue;
                }

                // Evaluate expression
                self.evaluateExpression(line);
            } else {
                break;
            }
        }
    }

    fn evaluateExpression(self: *Self, expression: []const u8) void {
        const start_time = std.time.nanoTimestamp();

        var result = self.vl.eval(expression) catch |err| {
            switch (err) {
                error.UnexpectedToken => print("❌ Syntax error: Unexpected token\n"),
                error.UnexpectedEOF => print("❌ Syntax error: Unexpected end of input\n"),
                error.UnknownFunction => print("❌ Unknown function\n"),
                error.UnknownOperator => print("❌ Unknown operator\n"),
                error.UndefinedVariable => print("❌ Undefined variable\n"),
                error.DimensionMismatch => print("❌ Vector dimension mismatch\n"),
                error.DivisionByZero => print("❌ Division by zero\n"),
                error.WrongArgumentCount => print("❌ Wrong number of arguments\n"),
                error.InvalidArgument => print("❌ Invalid argument\n"),
                else => print("❌ Error: {}\n", .{err}),
            }
            return;
        };
        defer result.deinit();

        const end_time = std.time.nanoTimestamp();
        const duration_ns = @as(u64, @intCast(end_time - start_time));
        const duration_us = @as(f64, @floatFromInt(duration_ns)) / 1000.0;

        // Print result
        print("=> ");
        result.print();
        print("   ⏱️  {d:.2f} μs\n\n", .{duration_us});
    }

    fn handleAssignment(self: *Self, assignment: []const u8) !void {
        // Parse "var = expression"
        const eq_pos = std.mem.indexOf(u8, assignment, "=") orelse {
            print("❌ Invalid assignment syntax. Use: let var = expression\n");
            return;
        };

        const var_name = std.mem.trim(u8, assignment[0..eq_pos], " \t");
        const expression = std.mem.trim(u8, assignment[eq_pos + 1 ..], " \t");

        if (var_name.len == 0 or expression.len == 0) {
            print("❌ Invalid assignment syntax\n");
            return;
        }

        var result = self.vl.eval(expression) catch |err| {
            print("❌ Error evaluating expression: {}\n", .{err});
            return;
        };

        try self.vl.setVar(var_name, result);
        print("✅ Variable '{}' assigned\n", .{var_name});
    }

    fn showHelp(self: *Self) void {
        _ = self;
        print("📖 VecLang Help\n");
        print("===============\n\n");

        print("🔢 Basic Operations:\n");
        print("  [1,2,3] + [4,5,6]    # Vector addition\n");
        print("  2 * [1,2,3]          # Scalar multiplication\n");
        print("  [1,2,3,4,5] | sum    # Pipeline to sum\n\n");

        print("🎭 Adverbs (APL-style):\n");
        print("  +/[1,2,3,4]          # Reduce: sum all elements\n");
        print("  sqrt'[1,4,9,16]      # Each: apply to each element\n");
        print("  1 2 3 4 +\\           # Scan: running totals\n\n");

        print("🧮 Built-in Functions:\n");
        print("  sqrt(16), abs(-5), sqr(3)\n");
        print("  sum([1,2,3]), max([1,5,3]), min([1,5,3])\n\n");

        print("📈 HFT Functions:\n");
        print("  sma(prices, 20)      # Simple moving average\n");
        print("  ema(prices, 0.1)     # Exponential moving average\n");
        print("  momentum(prices, 1)  # Price momentum\n");
        print("  vwap(prices, volumes) # Volume weighted average price\n\n");

        print("💾 Commands:\n");
        print("  let var = expr       # Assign variable\n");
        print("  vars                 # List variables\n");
        print("  funcs                # List functions\n");
        print("  help                 # Show this help\n");
        print("  exit                 # Quit REPL\n\n");
    }

    fn showVariables(self: *Self) !void {
        var var_list = try self.vl.listVariables(self.allocator);
        defer var_list.deinit();

        if (var_list.items.len == 0) {
            print("📭 No variables defined\n");
            return;
        }

        print("📊 Variables:\n");
        for (var_list.items) |var_name| {
            if (self.vl.getVar(var_name)) |value| {
                print("  {} = ", .{var_name});
                value.print();
            }
        }
        print("\n");
    }

    fn showFunctions(self: *Self) !void {
        var func_list = try self.vl.listFunctions(self.allocator);
        defer func_list.deinit();

        if (func_list.items.len == 0) {
            print("📭 No custom functions defined\n");
            return;
        }

        print("⚙️  Functions ({} total):\n", .{func_list.items.len});
        for (func_list.items) |func_name| {
            print("  {}\n", .{func_name});
        }
        print("\n");
    }
};

/// Benchmark suite for performance testing
const Benchmark = struct {
    const Self = @This();

    vl: veclang.VecLang,
    allocator: std.mem.Allocator,

    pub fn init(allocator: std.mem.Allocator) !Self {
        return Self{
            .vl = try veclang.createFullVecLang(allocator),
            .allocator = allocator,
        };
    }

    pub fn deinit(self: *Self) void {
        self.vl.deinit();
    }

    pub fn run(self: *Self) !void {
        print("🚀 VecLang Performance Benchmark\n");
        print("=================================\n\n");

        try self.benchmarkVectorOperations();
        try self.benchmarkAdverbs();
        try self.benchmarkHFTFunctions();

        print("✅ Benchmark completed!\n");
    }

    fn benchmarkVectorOperations(self: *Self) !void {
        print("📊 Vector Operations Benchmark\n");
        print("------------------------------\n");

        const sizes = [_]usize{ 1000, 10000, 100000 };

        for (sizes) |size| {
            // Create test data
            var data = try self.allocator.alloc(f64, size);
            defer self.allocator.free(data);

            for (data, 0..) |*val, i| {
                val.* = @floatFromInt(i + 1);
            }

            var vec = try veclang.vector.Vector.fromFloats(self.allocator, data);
            defer vec.deinit();

            // Benchmark vector addition
            const start_time = std.time.nanoTimestamp();
            var result = try vec.add(vec);
            defer result.deinit();
            const end_time = std.time.nanoTimestamp();

            const duration_ns = @as(u64, @intCast(end_time - start_time));
            const duration_us = @as(f64, @floatFromInt(duration_ns)) / 1000.0;
            const throughput = @as(f64, @floatFromInt(size)) / duration_us * 1_000_000.0;

            print("  Size: {d:>6} | Time: {d:>8.2f} μs | Throughput: {d:>10.0f} ops/sec\n", .{ size, duration_us, throughput });
        }
        print("\n");
    }

    fn benchmarkAdverbs(self: *Self) !void {
        print("🎭 Adverbs Benchmark\n");
        print("--------------------\n");

        const test_data = [_]f64{ 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 };
        var vec = try veclang.vector.Vector.fromFloats(self.allocator, &test_data);
        defer vec.deinit();

        // Benchmark reduce
        const start_reduce = std.time.nanoTimestamp();
        var reduce_result = try veclang.adverbs_mod.AdverbEngine.reduce(self.allocator, veclang.adverbs_mod.BuiltinFunctions.add, vec);
        defer reduce_result.deinit();
        const end_reduce = std.time.nanoTimestamp();

        // Benchmark scan
        const start_scan = std.time.nanoTimestamp();
        var scan_result = try veclang.adverbs_mod.AdverbEngine.scan(self.allocator, veclang.adverbs_mod.BuiltinFunctions.add, vec);
        defer scan_result.deinit();
        const end_scan = std.time.nanoTimestamp();

        // Benchmark each
        const start_each = std.time.nanoTimestamp();
        var each_result = try veclang.adverbs_mod.AdverbEngine.each(self.allocator, veclang.adverbs_mod.BuiltinFunctions.sqrt, vec);
        defer each_result.deinit();
        const end_each = std.time.nanoTimestamp();

        const reduce_time = @as(f64, @floatFromInt(end_reduce - start_reduce)) / 1000.0;
        const scan_time = @as(f64, @floatFromInt(end_scan - start_scan)) / 1000.0;
        const each_time = @as(f64, @floatFromInt(end_each - start_each)) / 1000.0;

        print("  Reduce (+/): {d:>8.2f} μs | Result: {d}\n", .{ reduce_time, reduce_result.toScalarFloat().? });
        print("  Scan (+\\):   {d:>8.2f} μs | Length: {d}\n", .{ scan_time, scan_result.len() });
        print("  Each (√'):   {d:>8.2f} μs | Length: {d}\n", .{ each_time, each_result.len() });
        print("\n");
    }

    fn benchmarkHFTFunctions(self: *Self) !void {
        print("📈 HFT Functions Benchmark\n");
        print("--------------------------\n");

        // Generate sample price data
        const n_prices = 1000;
        var prices_data = try self.allocator.alloc(f64, n_prices);
        defer self.allocator.free(prices_data);

        var volumes_data = try self.allocator.alloc(f64, n_prices);
        defer self.allocator.free(volumes_data);

        var rng = std.rand.DefaultPrng.init(@bitCast(std.time.timestamp()));
        var base_price: f64 = 100.0;

        for (prices_data, volumes_data, 0..) |*price, *volume, i| {
            _ = i;
            const change = (rng.random().float(f64) - 0.5) * 0.02; // ±1% change
            base_price *= (1.0 + change);
            price.* = base_price;
            volume.* = 1000.0 + rng.random().float(f64) * 2000.0; // 1000-3000 volume
        }

        var prices = try veclang.vector.Vector.fromFloats(self.allocator, prices_data);
        defer prices.deinit();

        var volumes = try veclang.vector.Vector.fromFloats(self.allocator, volumes_data);
        defer volumes.deinit();

        // Benchmark SMA
        const start_sma = std.time.nanoTimestamp();
        var sma_result = try veclang.adverbs_mod.HFTAdverbs.sma(self.allocator, prices, 20);
        defer sma_result.deinit();
        const end_sma = std.time.nanoTimestamp();

        // Benchmark EMA
        const start_ema = std.time.nanoTimestamp();
        var ema_result = try veclang.adverbs_mod.HFTAdverbs.ema(self.allocator, prices, 0.1);
        defer ema_result.deinit();
        const end_ema = std.time.nanoTimestamp();

        // Benchmark momentum
        const start_momentum = std.time.nanoTimestamp();
        var momentum_result = try veclang.adverbs_mod.HFTAdverbs.priceMomentum(self.allocator, prices, 1);
        defer momentum_result.deinit();
        const end_momentum = std.time.nanoTimestamp();

        // Benchmark VWAP
        const start_vwap = std.time.nanoTimestamp();
        var vwap_result = try veclang.adverbs_mod.HFTAdverbs.vwap(self.allocator, prices, volumes);
        defer vwap_result.deinit();
        const end_vwap = std.time.nanoTimestamp();

        const sma_time = @as(f64, @floatFromInt(end_sma - start_sma)) / 1000.0;
        const ema_time = @as(f64, @floatFromInt(end_ema - start_ema)) / 1000.0;
        const momentum_time = @as(f64, @floatFromInt(end_momentum - start_momentum)) / 1000.0;
        const vwap_time = @as(f64, @floatFromInt(end_vwap - start_vwap)) / 1000.0;

        print("  SMA(20):     {d:>8.2f} μs | Data points: {d}\n", .{ sma_time, sma_result.len() });
        print("  EMA(0.1):    {d:>8.2f} μs | Data points: {d}\n", .{ ema_time, ema_result.len() });
        print("  Momentum(1): {d:>8.2f} μs | Data points: {d}\n", .{ momentum_time, momentum_result.len() });
        print("  VWAP:        {d:>8.2f} μs | Data points: {d}\n", .{ vwap_time, vwap_result.len() });
        print("\n");
    }
};

/// Main entry point
pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    // Parse command line arguments
    const args = try std.process.argsAlloc(allocator);
    defer std.process.argsFree(allocator, args);

    if (args.len > 1) {
        if (std.mem.eql(u8, args[1], "repl")) {
            var repl = try REPL.init(allocator);
            defer repl.deinit();
            try repl.run();
        } else if (std.mem.eql(u8, args[1], "benchmark")) {
            var benchmark = try Benchmark.init(allocator);
            defer benchmark.deinit();
            try benchmark.run();
        } else if (std.mem.eql(u8, args[1], "eval") and args.len > 2) {
            // Evaluate single expression
            var vl = try veclang.createFullVecLang(allocator);
            defer vl.deinit();

            const expression = args[2];
            var result = vl.eval(expression) catch |err| {
                print("❌ Error: {}\n", .{err});
                return;
            };
            defer result.deinit();

            result.print();
        } else {
            print("Usage: {s} [repl|benchmark|eval <expression>]\n", .{args[0]});
        }
    } else {
        // Default to REPL
        var repl = try REPL.init(allocator);
        defer repl.deinit();
        try repl.run();
    }
}

