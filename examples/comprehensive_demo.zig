const std = @import("std");
const veclang = @import("../src/veclang.zig");
const Vector = @import("../src/vector.zig").Vector;
const verbs = @import("../src/verbs.zig");
const timeseries = @import("../src/timeseries.zig");
const advanced = @import("../src/advanced.zig");
const print = std.debug.print;

/// Comprehensive demonstration of VecLang's extended functionality
/// Shows verbs, adverbs, statistical functions, and time series analysis
pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    print("🎭 VecLang Comprehensive Function Demo\n");
    print("=====================================\n\n");

    // Create VecLang instance with all functions
    var vl = try veclang.createFullVecLang(allocator);
    defer vl.deinit();

    try demonstrateMathVerbs(allocator, &vl);
    try demonstrateLogicVerbs(allocator, &vl);
    try demonstrateSetOperations(allocator, &vl);
    try demonstrateAdvancedAdverbs(allocator, &vl);
    try demonstrateStatisticalFunctions(allocator, &vl);
    try demonstrateTimeSeriesAnalysis(allocator, &vl);
    try demonstrateTechnicalIndicators(allocator, &vl);
    try demonstrateVecLangExpressions(&vl);

    print("\n🎉 Demo Complete!\n");
    print("================\n");
    print("VecLang now supports:\n");
    print("  ✅ 50+ mathematical functions\n");
    print("  ✅ 15+ statistical measures\n");
    print("  ✅ 10+ technical indicators\n");
    print("  ✅ Advanced adverbs (converge, iterate, stencil)\n");
    print("  ✅ Set operations (union, intersection, unique)\n");
    print("  ✅ Pattern recognition and trend analysis\n");
    print("  ✅ Financial risk metrics\n");
    print("  ✅ Time series analysis tools\n");
}

fn demonstrateMathVerbs(allocator: std.mem.Allocator, vl: *veclang.VecLang) !void {
    _ = vl;
    print("🧮 Mathematical Verbs Demo\n");
    print("===========================\n");

    // Factorial function
    var numbers = try Vector.fromFloats(allocator, &[_]f64{ 0, 1, 2, 3, 4, 5 });
    defer numbers.deinit();

    var factorials = try verbs.Verbs.Math.factorial(allocator, numbers);
    defer factorials.deinit();

    print("Factorials: ");
    for (0..numbers.len()) |i| {
        print("{d}! = {d:.0f}  ", .{ @as(i32, @intFromFloat(numbers.getFloatAt(i))), factorials.getFloatAt(i) });
    }
    print("\n");

    // Fibonacci sequence
    var fib = try verbs.Verbs.Math.fibonacci(allocator, 10);
    defer fib.deinit();
    print("Fibonacci(10): ");
    fib.print();

    // Prime numbers
    var primes = try verbs.Verbs.Math.primes(allocator, 30);
    defer primes.deinit();
    print("Primes up to 30: ");
    primes.print();

    // GCD and LCM
    var a = try Vector.fromFloats(allocator, &[_]f64{ 12, 18, 24 });
    defer a.deinit();
    var b = try Vector.fromFloats(allocator, &[_]f64{ 8, 12, 16 });
    defer b.deinit();

    var gcd_result = try verbs.Verbs.Math.gcd(allocator, a, b);
    defer gcd_result.deinit();
    var lcm_result = try verbs.Verbs.Math.lcm(allocator, a, b);
    defer lcm_result.deinit();

    print("GCD([12,18,24], [8,12,16]): ");
    gcd_result.print();
    print("LCM([12,18,24], [8,12,16]): ");
    lcm_result.print();

    print("\n");
}

fn demonstrateLogicVerbs(allocator: std.mem.Allocator, vl: *veclang.VecLang) !void {
    _ = vl;
    print("🔍 Logic and Comparison Verbs Demo\n");
    print("==================================\n");

    var data = try Vector.fromFloats(allocator, &[_]f64{ -2, -1, 0, 1, 2, 3, 4, 5 });
    defer data.deinit();

    // Range checking
    var in_range = try verbs.Verbs.Logic.inRange(allocator, data, 0.0, 3.0);
    defer in_range.deinit();
    print("Values in range [0,3]: ");
    for (0..in_range.len()) |i| {
        print("{} ", .{in_range.data.bool.items[i]});
    }
    print("\n");

    // Find indices where condition is true
    var condition = try Vector.fromFloats(allocator, &[_]f64{ 0, 1, 0, 1, 1, 0, 1, 0 });
    defer condition.deinit();
    var indices = try verbs.Verbs.Logic.findIndices(allocator, condition);
    defer indices.deinit();
    print("Indices where condition is true: ");
    indices.print();

    // All/Any checks
    const all_true = verbs.Verbs.Logic.all(condition);
    const any_true = verbs.Verbs.Logic.any(condition);
    print("All true: {}  Any true: {}\n", .{ all_true, any_true });

    print("\n");
}

fn demonstrateSetOperations(allocator: std.mem.Allocator, vl: *veclang.VecLang) !void {
    _ = vl;
    print("🔗 Set Operations Demo\n");
    print("======================\n");

    var set_a = try Vector.fromFloats(allocator, &[_]f64{ 1, 2, 3, 4, 5 });
    defer set_a.deinit();
    var set_b = try Vector.fromFloats(allocator, &[_]f64{ 3, 4, 5, 6, 7 });
    defer set_b.deinit();

    print("Set A: ");
    set_a.print();
    print("Set B: ");
    set_b.print();

    // Union
    var union_result = try verbs.Verbs.Sets.union_(allocator, set_a, set_b);
    defer union_result.deinit();
    print("A ∪ B: ");
    union_result.print();

    // Intersection
    var intersection_result = try verbs.Verbs.Sets.intersection(allocator, set_a, set_b);
    defer intersection_result.deinit();
    print("A ∩ B: ");
    intersection_result.print();

    // Difference
    var difference_result = try verbs.Verbs.Sets.difference(allocator, set_a, set_b);
    defer difference_result.deinit();
    print("A \\ B: ");
    difference_result.print();

    // Unique elements
    var duplicates = try Vector.fromFloats(allocator, &[_]f64{ 1, 2, 2, 3, 1, 4, 3, 5 });
    defer duplicates.deinit();
    var unique_result = try verbs.Verbs.Sets.unique(allocator, duplicates);
    defer unique_result.deinit();
    print("Unique elements of [1,2,2,3,1,4,3,5]: ");
    unique_result.print();

    print("\n");
}

fn demonstrateAdvancedAdverbs(allocator: std.mem.Allocator, vl: *veclang.VecLang) !void {
    _ = vl;
    print("🎯 Advanced Adverbs Demo\n");
    print("========================\n");

    const adverbs_mod = @import("../src/adverbs.zig");

    var data = try Vector.fromFloats(allocator, &[_]f64{ 1, 2, 3, 4, 5 });
    defer data.deinit();

    print("Original data: ");
    data.print();

    // Converge (apply sqrt until values stabilize)
    var converged = try adverbs_mod.AdverbEngine.converge(allocator, adverbs_mod.BuiltinFunctions.sqrt, data, 0.001, 10);
    defer converged.deinit();
    print("Converged (sqrt until stable): ");
    converged.print();

    // Iterate (apply square root 3 times)
    var iterated = try adverbs_mod.AdverbEngine.iterate(allocator, adverbs_mod.BuiltinFunctions.sqrt, data, 3);
    defer iterated.deinit();
    print("Iterated sqrt 3 times: ");
    iterated.print();

    // Stencil operation (3-point moving average)
    var stencil_result = try adverbs_mod.AdverbEngine.stencil(allocator, adverbs_mod.BuiltinFunctions.windowMean, data, 3, 1);
    defer stencil_result.deinit();
    print("3-point moving average: ");
    stencil_result.print();

    // Cross product
    var a = try Vector.fromFloats(allocator, &[_]f64{ 1, 2 });
    defer a.deinit();
    var b = try Vector.fromFloats(allocator, &[_]f64{ 3, 4 });
    defer b.deinit();
    var cross_result = try adverbs_mod.AdverbEngine.cross(allocator, a, b);
    defer cross_result.deinit();
    print("Cross product [1,2] × [3,4]: ");
    cross_result.print();

    print("\n");
}

fn demonstrateStatisticalFunctions(allocator: std.mem.Allocator, vl: *veclang.VecLang) !void {
    _ = vl;
    print("📊 Statistical Functions Demo\n");
    print("=============================\n");

    // Generate some sample data
    var data = try Vector.fromFloats(allocator, &[_]f64{ 1.2, 2.3, 1.8, 3.4, 2.1, 4.2, 3.1, 2.8, 3.7, 2.9 });
    defer data.deinit();

    print("Sample data: ");
    data.print();

    // Basic statistics
    const variance = try advanced.Advanced.Statistics.variance(data);
    const std_dev = try advanced.Advanced.Statistics.standardDeviation(data);
    const skewness = try advanced.Advanced.Statistics.skewness(data);
    const kurtosis = try advanced.Advanced.Statistics.kurtosis(data);

    print("Variance: {d:.4f}\n", .{variance});
    print("Std Dev:  {d:.4f}\n", .{std_dev});
    print("Skewness: {d:.4f}\n", .{skewness});
    print("Kurtosis: {d:.4f}\n", .{kurtosis});

    // Percentiles
    const p25 = try advanced.Advanced.Statistics.percentile(allocator, data, 25.0);
    const p50 = try advanced.Advanced.Statistics.percentile(allocator, data, 50.0);
    const p75 = try advanced.Advanced.Statistics.percentile(allocator, data, 75.0);
    const iqr = try advanced.Advanced.Statistics.iqr(allocator, data);

    print("25th percentile: {d:.4f}\n", .{p25});
    print("50th percentile: {d:.4f}\n", .{p50});
    print("75th percentile: {d:.4f}\n", .{p75});
    print("IQR: {d:.4f}\n", .{iqr});

    // Z-scores
    var z_scores = try advanced.Advanced.Statistics.zScores(allocator, data);
    defer z_scores.deinit();
    print("Z-scores: ");
    z_scores.print();

    // Correlation with another series
    var data2 = try Vector.fromFloats(allocator, &[_]f64{ 2.1, 4.2, 3.1, 6.4, 3.8, 7.9, 5.7, 5.2, 6.8, 5.4 });
    defer data2.deinit();
    const correlation = try advanced.Advanced.Statistics.correlation(data, data2);
    print("Correlation with second series: {d:.4f}\n", .{correlation});

    // Linear regression
    const regression = try advanced.Advanced.Statistics.linearRegression(data, data2);
    print("Linear regression - Slope: {d:.4f}, Intercept: {d:.4f}, R²: {d:.4f}\n", .{ regression.slope, regression.intercept, regression.r_squared });

    print("\n");
}

fn demonstrateTimeSeriesAnalysis(allocator: std.mem.Allocator, vl: *veclang.VecLang) !void {
    _ = vl;
    print("📈 Time Series Analysis Demo\n");
    print("============================\n");

    // Generate sample price data
    var prices = try Vector.fromFloats(allocator, &[_]f64{ 100.0, 102.0, 98.0, 105.0, 103.0, 107.0, 104.0, 109.0, 106.0, 111.0, 108.0, 115.0, 112.0, 118.0, 115.0, 120.0 });
    defer prices.deinit();

    print("Price series: ");
    prices.print();

    // Autocorrelation at lag 1
    const autocorr = try advanced.Advanced.Statistics.autocorrelation(prices, 1);
    print("Autocorrelation (lag 1): {d:.4f}\n", .{autocorr});

    // Trend direction detection
    var trend = try timeseries.TimeSeries.Patterns.trendDirection(allocator, prices, 5);
    defer trend.deinit();
    print("Trend direction (5-period): ");
    trend.print();

    // Rolling statistics
    var rolling_mean = try advanced.Advanced.Statistics.rollingWindow(allocator, prices, 5, advanced.Advanced.Statistics.windowMean);
    defer rolling_mean.deinit();
    print("5-period rolling mean: ");
    rolling_mean.print();

    var rolling_std = try advanced.Advanced.Statistics.rollingWindow(allocator, prices, 5, advanced.Advanced.Statistics.windowStd);
    defer rolling_std.deinit();
    print("5-period rolling std: ");
    rolling_std.print();

    print("\n");
}

fn demonstrateTechnicalIndicators(allocator: std.mem.Allocator, vl: *veclang.VecLang) !void {
    _ = vl;
    print("📊 Technical Indicators Demo\n");
    print("============================\n");

    // Sample OHLC data
    var high = try Vector.fromFloats(allocator, &[_]f64{ 105, 108, 110, 112, 115, 118, 120, 122, 125, 128 });
    defer high.deinit();
    var low = try Vector.fromFloats(allocator, &[_]f64{ 98, 102, 105, 108, 110, 112, 115, 118, 120, 122 });
    defer low.deinit();
    var close = try Vector.fromFloats(allocator, &[_]f64{ 102, 105, 108, 110, 112, 115, 118, 120, 122, 125 });
    defer close.deinit();

    print("Close prices: ");
    close.print();

    // RSI
    var rsi = try timeseries.TimeSeries.Indicators.rsi(allocator, close, 5);
    defer rsi.deinit();
    print("RSI(5): ");
    rsi.print();

    // Average True Range
    var atr = try timeseries.TimeSeries.Indicators.atr(allocator, high, low, close, 5);
    defer atr.deinit();
    print("ATR(5): ");
    atr.print();

    // Williams %R
    var williams_r = try timeseries.TimeSeries.Indicators.williamsR(allocator, high, low, close, 5);
    defer williams_r.deinit();
    print("Williams %R(5): ");
    williams_r.print();

    // Stochastic Oscillator
    var stochastic = try timeseries.TimeSeries.Indicators.stochastic(allocator, high, low, close, 5, 3);
    defer stochastic.k.deinit();
    defer stochastic.d.deinit();
    print("Stochastic %K: ");
    stochastic.k.print();
    print("Stochastic %D: ");
    stochastic.d.print();

    print("\n");
}

fn demonstrateVecLangExpressions(vl: *veclang.VecLang) !void {
    print("🎭 VecLang Expression Demo\n");
    print("==========================\n");

    // Test data
    var prices = try vl.vec_floats(&[_]f64{ 100, 102, 98, 105, 103, 107, 104, 109, 106, 111 });
    defer prices.deinit();
    try vl.setVar("prices", prices);

    // Basic expressions with new functions
    print("Expression examples:\n");

    // Statistical functions
    var result1 = try vl.eval("variance(prices)");
    defer result1.deinit();
    print("  variance(prices) = {d:.4f}\n", .{result1.toScalarFloat().?});

    var result2 = try vl.eval("skewness(prices)");
    defer result2.deinit();
    print("  skewness(prices) = {d:.4f}\n", .{result2.toScalarFloat().?});

    // Technical indicators
    var result3 = try vl.eval("rsi(prices, 5)");
    defer result3.deinit();
    print("  rsi(prices, 5) length = {d}\n", .{result3.len()});

    var result4 = try vl.eval("trend(prices, 3)");
    defer result4.deinit();
    print("  trend(prices, 3) last value = {d:.0f}\n", .{result4.getFloatAt(result4.len() - 1)});

    // Mathematical functions
    var numbers = try vl.vec_floats(&[_]f64{ 1, 2, 3, 4, 5 });
    defer numbers.deinit();
    try vl.setVar("nums", numbers);

    var result5 = try vl.eval("factorial(nums)");
    defer result5.deinit();
    print("  factorial([1,2,3,4,5]): ");
    result5.print();

    var result6 = try vl.eval("unique([1,2,2,3,1,4,3,5])");
    defer result6.deinit();
    print("  unique([1,2,2,3,1,4,3,5]): ");
    result6.print();

    // Normalization
    var result7 = try vl.eval("normalize(prices)");
    defer result7.deinit();
    print("  normalize(prices) range: [{d:.3f}, {d:.3f}]\n", .{ result7.min() catch return, result7.max() catch return });

    print("\n");
}
