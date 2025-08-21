const std = @import("std");
const Vector = @import("vector.zig").Vector;
const parser = @import("parser.zig");
const executor = @import("executor.zig");
const adverbs = @import("adverbs.zig");
const advanced = @import("advanced.zig");
const Allocator = std.mem.Allocator;
const ArrayList = std.ArrayList;
const testing = std.testing;

/// Main VecLang instance - high level interface
pub const VecLang = struct {
    const Self = @This();

    allocator: Allocator,
    context: executor.ExecutionContext,

    pub fn init(allocator: Allocator) Self {
        return Self{
            .allocator = allocator,
            .context = executor.ExecutionContext.init(allocator),
        };
    }

    pub fn deinit(self: *Self) void {
        self.context.deinit();
    }

    /// Create vector from integer slice
    pub fn vec_ints(self: Self, values: []const i64) !Vector {
        return Vector.fromInts(self.allocator, values);
    }

    /// Create vector from float slice
    pub fn vec_floats(self: Self, values: []const f64) !Vector {
        return Vector.fromFloats(self.allocator, values);
    }

    /// Create vector from single value
    pub fn vec_scalar(self: Self, value: f64) !Vector {
        return Vector.fromFloat(self.allocator, value);
    }

    /// Evaluate expression string
    pub fn eval(self: *Self, expression: []const u8) !Vector {
        // Tokenize
        var lex = parser.Lexer.init(expression);
        var tokens = try lex.tokenize(self.allocator);
        defer tokens.deinit();

        // Parse
        var vec_parser = parser.Parser.init(self.allocator, tokens);
        var ast = try vec_parser.parseExpression();
        defer {
            ast.deinit(self.allocator);
            self.allocator.destroy(ast);
        }

        // Execute
        const exec = executor.Executor.init(self.allocator, &self.context);
        return exec.execute(ast);
    }

    /// Set variable in context
    pub fn setVar(self: *Self, name: []const u8, value: Vector) !void {
        try self.context.setVariable(name, value);
    }

    /// Get variable from context
    pub fn getVar(self: Self, name: []const u8) ?Vector {
        return self.context.getVariable(name);
    }

    /// Set function in context
    pub fn setFunction(self: *Self, name: []const u8, func: executor.BuiltinFunction) !void {
        try self.context.setFunction(name, func);
    }

    /// List all variables
    pub fn listVariables(self: Self, allocator: Allocator) !ArrayList([]const u8) {
        var var_list = ArrayList([]const u8).init(allocator);

        var iterator = self.context.variables.iterator();
        while (iterator.next()) |entry| {
            try var_list.append(entry.key_ptr.*);
        }

        return var_list;
    }

    /// List all functions
    pub fn listFunctions(self: Self, allocator: Allocator) !ArrayList([]const u8) {
        var func_list = ArrayList([]const u8).init(allocator);

        var iterator = self.context.functions.iterator();
        while (iterator.next()) |entry| {
            try func_list.append(entry.key_ptr.*);
        }

        return func_list;
    }
};

/// High-level convenience functions for common operations
/// Create reduce function for given binary operation
pub fn createReduce(allocator: Allocator, func: adverbs.BinaryFn) executor.BuiltinFunction {
    _ = allocator;
    const ReduceWrapper = struct {
        fn call(alloc: Allocator, args: []Vector) !Vector {
            if (args.len != 1) return error.WrongArgumentCount;
            return adverbs.AdverbEngine.reduce(alloc, func, args[0]);
        }
    };
    return ReduceWrapper.call;
}

/// Create scan function for given binary operation
pub fn createScan(allocator: Allocator, func: adverbs.BinaryFn) executor.BuiltinFunction {
    _ = allocator;
    const ScanWrapper = struct {
        fn call(alloc: Allocator, args: []Vector) !Vector {
            if (args.len != 1) return error.WrongArgumentCount;
            return adverbs.AdverbEngine.scan(alloc, func, args[0]);
        }
    };
    return ScanWrapper.call;
}

/// Create each function for given unary operation
pub fn createEach(allocator: Allocator, func: adverbs.UnaryFn) executor.BuiltinFunction {
    _ = allocator;
    const EachWrapper = struct {
        fn call(alloc: Allocator, args: []Vector) !Vector {
            if (args.len != 1) return error.WrongArgumentCount;
            return adverbs.AdverbEngine.each(alloc, func, args[0]);
        }
    };
    return EachWrapper.call;
}

/// Register all built-in adverb functions
pub fn registerAdverbFunctions(veclang: *VecLang) !void {
    // Register reduce functions
    try veclang.setFunction("add_reduce", createReduce(veclang.allocator, adverbs.BuiltinFunctions.add));
    try veclang.setFunction("mul_reduce", createReduce(veclang.allocator, adverbs.BuiltinFunctions.mul));
    try veclang.setFunction("max_reduce", createReduce(veclang.allocator, adverbs.BuiltinFunctions.max2));
    try veclang.setFunction("min_reduce", createReduce(veclang.allocator, adverbs.BuiltinFunctions.min2));

    // Register scan functions
    try veclang.setFunction("add_scan", createScan(veclang.allocator, adverbs.BuiltinFunctions.add));
    try veclang.setFunction("mul_scan", createScan(veclang.allocator, adverbs.BuiltinFunctions.mul));
    try veclang.setFunction("max_scan", createScan(veclang.allocator, adverbs.BuiltinFunctions.max2));
    try veclang.setFunction("min_scan", createScan(veclang.allocator, adverbs.BuiltinFunctions.min2));

    // Register each functions
    try veclang.setFunction("sqrt_each", createEach(veclang.allocator, adverbs.BuiltinFunctions.sqrt));
    try veclang.setFunction("abs_each", createEach(veclang.allocator, adverbs.BuiltinFunctions.abs));
    try veclang.setFunction("sqr_each", createEach(veclang.allocator, adverbs.BuiltinFunctions.sqr));
    try veclang.setFunction("log_each", createEach(veclang.allocator, adverbs.BuiltinFunctions.log));
}

/// Register HFT-specific functions
pub fn registerHFTFunctions(veclang: *VecLang) !void {
    const SMAWrapper = struct {
        fn call(alloc: Allocator, args: []Vector) !Vector {
            if (args.len != 2) return error.WrongArgumentCount;
            const window = args[1].toScalarInt() orelse return error.InvalidArgument;
            return adverbs.HFTAdverbs.sma(alloc, args[0], @intCast(window));
        }
    };

    const EMAWrapper = struct {
        fn call(alloc: Allocator, args: []Vector) !Vector {
            if (args.len != 2) return error.WrongArgumentCount;
            const alpha = args[1].toScalarFloat() orelse return error.InvalidArgument;
            return adverbs.HFTAdverbs.ema(alloc, args[0], alpha);
        }
    };

    const MomentumWrapper = struct {
        fn call(alloc: Allocator, args: []Vector) !Vector {
            if (args.len != 2) return error.WrongArgumentCount;
            const periods = args[1].toScalarInt() orelse return error.InvalidArgument;
            return adverbs.HFTAdverbs.priceMomentum(alloc, args[0], @intCast(periods));
        }
    };

    const VWAPWrapper = struct {
        fn call(alloc: Allocator, args: []Vector) !Vector {
            if (args.len != 2) return error.WrongArgumentCount;
            return adverbs.HFTAdverbs.vwap(alloc, args[0], args[1]);
        }
    };

    const VolatilityWrapper = struct {
        fn call(alloc: Allocator, args: []Vector) !Vector {
            if (args.len != 2) return error.WrongArgumentCount;
            const window = args[1].toScalarInt() orelse return error.InvalidArgument;
            return adverbs.HFTAdverbs.volatility(alloc, args[0], @intCast(window));
        }
    };

    try veclang.setFunction("sma", SMAWrapper.call);
    try veclang.setFunction("ema", EMAWrapper.call);
    try veclang.setFunction("momentum", MomentumWrapper.call);
    try veclang.setFunction("vwap", VWAPWrapper.call);
    try veclang.setFunction("volatility", VolatilityWrapper.call);
}

/// Register advanced statistical functions
pub fn registerStatisticalFunctions(veclang: *VecLang) !void {
    const CorrelationWrapper = struct {
        fn call(alloc: Allocator, args: []Vector) !Vector {
            _ = alloc;
            if (args.len != 2) return error.WrongArgumentCount;
            const corr = try advanced.Advanced.Statistics.correlation(args[0], args[1]);
            return Vector.fromFloat(veclang.allocator, corr);
        }
    };

    const VarianceWrapper = struct {
        fn call(alloc: Allocator, args: []Vector) !Vector {
            _ = alloc;
            if (args.len != 1) return error.WrongArgumentCount;
            const var_val = try advanced.Advanced.Statistics.variance(args[0]);
            return Vector.fromFloat(veclang.allocator, var_val);
        }
    };

    const SkewnessWrapper = struct {
        fn call(alloc: Allocator, args: []Vector) !Vector {
            _ = alloc;
            if (args.len != 1) return error.WrongArgumentCount;
            const skew = try advanced.Advanced.Statistics.skewness(args[0]);
            return Vector.fromFloat(veclang.allocator, skew);
        }
    };

    const KurtosisWrapper = struct {
        fn call(alloc: Allocator, args: []Vector) !Vector {
            _ = alloc;
            if (args.len != 1) return error.WrongArgumentCount;
            const kurt = try advanced.Advanced.Statistics.kurtosis(args[0]);
            return Vector.fromFloat(veclang.allocator, kurt);
        }
    };

    try veclang.setFunction("correlation", CorrelationWrapper.call);
    try veclang.setFunction("variance", VarianceWrapper.call);
    try veclang.setFunction("skewness", SkewnessWrapper.call);
    try veclang.setFunction("kurtosis", KurtosisWrapper.call);
}

/// Register mathematical verb functions
pub fn registerMathFunctions(veclang: *VecLang) !void {
    const FactorialWrapper = struct {
        fn call(alloc: Allocator, args: []Vector) !Vector {
            if (args.len != 1) return error.WrongArgumentCount;
            const verbs = @import("verbs.zig");
            return verbs.Verbs.Math.factorial(alloc, args[0]);
        }
    };

    const GCDWrapper = struct {
        fn call(alloc: Allocator, args: []Vector) !Vector {
            if (args.len != 2) return error.WrongArgumentCount;
            const verbs = @import("verbs.zig");
            return verbs.Verbs.Math.gcd(alloc, args[0], args[1]);
        }
    };

    const UniqueWrapper = struct {
        fn call(alloc: Allocator, args: []Vector) !Vector {
            if (args.len != 1) return error.WrongArgumentCount;
            const verbs = @import("verbs.zig");
            return verbs.Verbs.Sets.unique(alloc, args[0]);
        }
    };

    const NormalizeWrapper = struct {
        fn call(alloc: Allocator, args: []Vector) !Vector {
            if (args.len != 1) return error.WrongArgumentCount;
            const verbs = @import("verbs.zig");
            return verbs.Verbs.Convert.normalize01(alloc, args[0]);
        }
    };

    try veclang.setFunction("factorial", FactorialWrapper.call);
    try veclang.setFunction("gcd", GCDWrapper.call);
    try veclang.setFunction("unique", UniqueWrapper.call);
    try veclang.setFunction("normalize", NormalizeWrapper.call);
}

/// Register time series and technical analysis functions
pub fn registerTimeSeriesFunctions(veclang: *VecLang) !void {
    const timeseries = @import("timeseries.zig");

    const RSIWrapper = struct {
        fn call(alloc: Allocator, args: []Vector) !Vector {
            if (args.len != 2) return error.WrongArgumentCount;
            const window = args[1].toScalarInt() orelse return error.InvalidArgument;
            return timeseries.TimeSeries.Indicators.rsi(alloc, args[0], @intCast(window));
        }
    };

    const ATRWrapper = struct {
        fn call(alloc: Allocator, args: []Vector) !Vector {
            if (args.len != 4) return error.WrongArgumentCount;
            const window = args[3].toScalarInt() orelse return error.InvalidArgument;
            return timeseries.TimeSeries.Indicators.atr(alloc, args[0], args[1], args[2], @intCast(window));
        }
    };

    const TrendWrapper = struct {
        fn call(alloc: Allocator, args: []Vector) !Vector {
            if (args.len != 2) return error.WrongArgumentCount;
            const window = args[1].toScalarInt() orelse return error.InvalidArgument;
            return timeseries.TimeSeries.Patterns.trendDirection(alloc, args[0], @intCast(window));
        }
    };

    try veclang.setFunction("rsi", RSIWrapper.call);
    try veclang.setFunction("atr", ATRWrapper.call);
    try veclang.setFunction("trend", TrendWrapper.call);
}

/// Register Arrow/Parquet I/O functions
pub fn registerArrowParquetFunctions(veclang: *VecLang) !void {
    const arrow_mod = @import("arrow.zig");
    const parquet_mod = @import("parquet.zig");

    const LoadParquetWrapper = struct {
        fn call(alloc: Allocator, args: []Vector) !Vector {
            if (args.len != 2) return error.WrongArgumentCount;

            // Extract file path and column name from vectors
            // This is a simplified implementation - in practice you'd need
            // string vectors or a different parameter passing mechanism
            _ = alloc;
            _ = args;

            // For now, return an error indicating this needs to be called differently
            return error.NotImplemented;
        }
    };

    const ToArrowWrapper = struct {
        fn call(alloc: Allocator, args: []Vector) !Vector {
            if (args.len != 1) return error.WrongArgumentCount;

            // Convert vector to Arrow array and back (demonstration)
            var arrow_array = try arrow_mod.Arrow.Convert.vectorToArray(alloc, args[0]);
            defer arrow_array.deinit();

            // Convert back to demonstrate round-trip
            return arrow_mod.Arrow.Convert.arrayToVector(alloc, arrow_array);
        }
    };

    const ArrowCompatibleWrapper = struct {
        fn call(alloc: Allocator, args: []Vector) !Vector {
            _ = alloc;
            if (args.len != 1) return error.WrongArgumentCount;

            const is_compatible = args[0].isArrowCompatible();
            return Vector.fromFloat(veclang.allocator, if (is_compatible) 1.0 else 0.0);
        }
    };

    try veclang.setFunction("to_arrow", ToArrowWrapper.call);
    try veclang.setFunction("arrow_compatible", ArrowCompatibleWrapper.call);

    // Note: File I/O functions would typically be implemented at a higher level
    // since they require string parameters which aren't easily passed through
    // the current Vector-based function call interface
}

/// Create VecLang instance with all functions registered
pub fn createFullVecLang(allocator: Allocator) !VecLang {
    var vl = VecLang.init(allocator);
    try registerAdverbFunctions(&vl);
    try registerHFTFunctions(&vl);
    try registerStatisticalFunctions(&vl);
    try registerMathFunctions(&vl);
    try registerTimeSeriesFunctions(&vl);
    try registerArrowParquetFunctions(&vl);
    return vl;
}

// Export all modules for C bindings
pub const vector = @import("vector.zig");
pub const lexer = parser.Lexer;
pub const ast_parser = parser.Parser;
pub const executor_mod = executor;
pub const adverbs_mod = adverbs;
pub const advanced_mod = @import("advanced.zig");
pub const verbs_mod = @import("verbs.zig");
pub const timeseries_mod = @import("timeseries.zig");
pub const arrow_mod = @import("arrow.zig");
pub const parquet_mod = @import("parquet.zig");

// Tests
test "VecLang basic functionality" {
    const allocator = testing.allocator;

    var vl = VecLang.init(allocator);
    defer vl.deinit();

    // Test vector creation
    var vec = try vl.vec_ints(&[_]i64{ 1, 2, 3, 4, 5 });
    defer vec.deinit();

    try testing.expect(vec.len() == 5);

    // Test variable storage
    try vl.setVar("test_vec", try vec.clone());
}

test "VecLang expression evaluation" {
    const allocator = testing.allocator;

    var vl = VecLang.init(allocator);
    defer vl.deinit();

    // Test basic arithmetic
    var result = try vl.eval("1 + 2 * 3");
    defer result.deinit();

    try testing.expect(result.toScalarFloat().? == 7.0);
}

test "VecLang vector operations" {
    const allocator = testing.allocator;

    var vl = VecLang.init(allocator);
    defer vl.deinit();

    // Test vector arithmetic
    var result = try vl.eval("[1, 2, 3] + [4, 5, 6]");
    defer result.deinit();

    try testing.expect(result.len() == 3);
    try testing.expect(result.getFloatAt(0) == 5.0);
    try testing.expect(result.getFloatAt(1) == 7.0);
    try testing.expect(result.getFloatAt(2) == 9.0);
}

test "VecLang function calls" {
    const allocator = testing.allocator;

    var vl = VecLang.init(allocator);
    defer vl.deinit();

    // Test built-in functions
    var result = try vl.eval("sqrt(16)");
    defer result.deinit();

    try testing.expect(result.toScalarFloat().? == 4.0);

    // Test vector functions
    var vec_result = try vl.eval("sum([1, 2, 3, 4, 5])");
    defer vec_result.deinit();

    try testing.expect(vec_result.toScalarFloat().? == 15.0);
}

test "VecLang with full functionality" {
    const allocator = testing.allocator;

    var vl = try createFullVecLang(allocator);
    defer vl.deinit();

    // Test HFT functions
    const prices = try vl.vec_floats(&[_]f64{ 100.0, 102.0, 98.0, 105.0, 103.0 });
    try vl.setVar("prices", prices);

    var momentum_result = try vl.eval("momentum(prices, 1)");
    defer momentum_result.deinit();

    try testing.expect(momentum_result.len() == 4);
    try testing.expect(momentum_result.getFloatAt(0) == 2.0);
    try testing.expect(momentum_result.getFloatAt(1) == -4.0);
    try testing.expect(momentum_result.getFloatAt(2) == 7.0);
    try testing.expect(momentum_result.getFloatAt(3) == -2.0);
}
