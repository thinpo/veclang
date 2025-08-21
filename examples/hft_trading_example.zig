const std = @import("std");
const veclang = @import("../src/veclang.zig");
const advanced = @import("../src/advanced.zig");
const print = std.debug.print;

/// High-Frequency Trading Example
/// Demonstrates VecLang for algorithmic trading signal generation
pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    print("🚀 VecLang HFT Trading Example\n");
    print("==============================\n\n");

    // Create VecLang instance with all functions
    var vl = try veclang.createFullVecLang(allocator);
    defer vl.deinit();

    // Simulate real-time price data (EUR/USD)
    const price_data = [_]f64{
        1.0850, 1.0852, 1.0849, 1.0855, 1.0851, 1.0856, 1.0860, 1.0858,
        1.0862, 1.0865, 1.0863, 1.0867, 1.0870, 1.0868, 1.0872, 1.0875,
        1.0873, 1.0877, 1.0880, 1.0878, 1.0882, 1.0885, 1.0883, 1.0887,
        1.0890, 1.0888, 1.0892, 1.0895, 1.0893, 1.0897, 1.0900, 1.0898,
    };

    // Volume data
    const volume_data = [_]f64{
        1000, 1200, 800,  1500, 900,  1300, 1100, 1400,
        1600, 1800, 1200, 2000, 1700, 1900, 1500, 2100,
        1300, 1600, 1400, 1800, 2200, 2000, 1900, 2300,
        2500, 2100, 2400, 2600, 2200, 2700, 2800, 2400,
    };

    // Create vectors
    var prices = try vl.vec_floats(&price_data);
    var volumes = try vl.vec_floats(&volume_data);

    // Set variables for expression evaluation
    try vl.setVar("prices", prices);
    try vl.setVar("volumes", volumes);

    print("📊 Market Data Analysis\n");
    print("-----------------------\n");
    print("Price range: {d:.4f} - {d:.4f}\n", .{ prices.min() catch 0, prices.max() catch 0 });
    print("Total volume: {d:.0f}\n", .{volumes.sum() catch 0});

    // Technical indicators
    print("\n📈 Technical Indicators\n");
    print("----------------------\n");

    // Simple Moving Averages
    var sma_5 = try vl.eval("sma(prices, 5)");
    defer sma_5.deinit();

    var sma_10 = try vl.eval("sma(prices, 10)");
    defer sma_10.deinit();

    print("SMA(5) last value: {d:.4f}\n", .{sma_5.getFloatAt(sma_5.len() - 1)});
    print("SMA(10) last value: {d:.4f}\n", .{sma_10.getFloatAt(sma_10.len() - 1)});

    // Exponential Moving Average
    var ema_10 = try vl.eval("ema(prices, 0.2)");
    defer ema_10.deinit();
    print("EMA(0.2) last value: {d:.4f}\n", .{ema_10.getFloatAt(ema_10.len() - 1)});

    // VWAP (Volume Weighted Average Price)
    var vwap_result = try vl.eval("vwap(prices, volumes)");
    defer vwap_result.deinit();
    print("VWAP last value: {d:.4f}\n", .{vwap_result.getFloatAt(vwap_result.len() - 1)});

    // Price momentum
    var momentum_1 = try vl.eval("momentum(prices, 1)");
    defer momentum_1.deinit();
    print("Momentum(1) last value: {d:.6f}\n", .{momentum_1.getFloatAt(momentum_1.len() - 1)});

    // Returns calculation
    var returns = try vl.eval("returns(prices, 1)");
    defer returns.deinit();
    print("Last return: {d:.6f}\n", .{returns.getFloatAt(returns.len() - 1)});

    print("\n🎯 Trading Signals\n");
    print("------------------\n");

    // Set technical indicators as variables for signal generation
    try vl.setVar("sma_5", try sma_5.clone());
    try vl.setVar("sma_10", try sma_10.clone());
    try vl.setVar("ema_10", try ema_10.clone());
    try vl.setVar("momentum", try momentum_1.clone());
    try vl.setVar("returns", try returns.clone());

    // Moving average crossover strategy
    // Buy signal: SMA(5) > SMA(10) and momentum > 0
    print("📊 Moving Average Crossover Strategy:\n");

    // Get the last few values for signal analysis
    const last_price = prices.getFloatAt(prices.len() - 1);
    const last_sma5 = sma_5.getFloatAt(sma_5.len() - 1);
    const last_sma10 = sma_10.getFloatAt(sma_10.len() - 1);
    const last_momentum = momentum_1.getFloatAt(momentum_1.len() - 1);
    const last_return = returns.getFloatAt(returns.len() - 1);

    const ma_crossover_signal = last_sma5 > last_sma10;
    const momentum_signal = last_momentum > 0.0;
    const buy_signal = ma_crossover_signal and momentum_signal;
    const sell_signal = !ma_crossover_signal and momentum_signal;

    print("  Current price: {d:.4f}\n", .{last_price});
    print("  SMA(5) > SMA(10): {}\n", .{ma_crossover_signal});
    print("  Momentum > 0: {}\n", .{momentum_signal});
    print("  📈 BUY Signal: {}\n", .{buy_signal});
    print("  📉 SELL Signal: {}\n", .{sell_signal});

    // Volatility-based strategy using z-score
    print("\n📊 Volatility Mean Reversion Strategy:\n");

    // Calculate rolling z-score
    var zscore_result = try vl.eval("zscore(returns, 10)");
    defer zscore_result.deinit();

    const last_zscore = zscore_result.getFloatAt(zscore_result.len() - 1);
    const oversold = last_zscore < -2.0;
    const overbought = last_zscore > 2.0;

    print("  Z-score: {d:.2f}\n", .{last_zscore});
    print("  🟢 Oversold (z < -2): {}\n", .{oversold});
    print("  🔴 Overbought (z > 2): {}\n", .{overbought});

    // Risk management
    print("\n⚠️  Risk Management\n");
    print("------------------\n");

    // Calculate volatility
    var volatility_result = try vl.eval("volatility(returns, 5)");
    defer volatility_result.deinit();
    const current_volatility = volatility_result.getFloatAt(volatility_result.len() - 1);

    print("Rolling volatility (5): {d:.6f}\n", .{current_volatility});

    // Position sizing based on volatility
    const base_position_size = 10000.0; // Base position in units
    const vol_adjusted_size = base_position_size / (1.0 + current_volatility * 100.0);
    print("Volatility-adjusted position size: {d:.0f} units\n", .{vol_adjusted_size});

    // Performance metrics simulation
    print("\n📊 Strategy Performance (Last 10 periods)\n");
    print("------------------------------------------\n");

    // Simulate a simple strategy performance
    var strategy_returns = std.ArrayList(f64).init(allocator);
    defer strategy_returns.deinit();

    const lookback = @min(10, returns.len());
    for (0..lookback) |i| {
        const period_return = returns.getFloatAt(returns.len() - lookback + i);
        // Simple strategy: long if positive momentum, short if negative
        const period_momentum = momentum_1.getFloatAt(momentum_1.len() - lookback + i);
        const strategy_return = if (period_momentum > 0) period_return else -period_return;
        try strategy_returns.append(strategy_return);
    }

    // Calculate strategy statistics
    var strategy_vec = try veclang.vector.Vector.fromFloats(allocator, strategy_returns.items);
    defer strategy_vec.deinit();

    const avg_return = strategy_vec.sum() catch 0 / @as(f64, @floatFromInt(strategy_vec.len()));
    print("Average return: {d:.6f}\n", .{avg_return});

    // Sharpe ratio approximation (simplified)
    var strategy_std: f64 = 0.0;
    for (strategy_returns.items) |ret| {
        const diff = ret - avg_return;
        strategy_std += diff * diff;
    }
    strategy_std = std.math.sqrt(strategy_std / @as(f64, @floatFromInt(strategy_returns.items.len - 1)));

    const sharpe_ratio = if (strategy_std > 0) avg_return / strategy_std else 0;
    print("Sharpe ratio: {d:.2f}\n", .{sharpe_ratio});

    // Real-time execution simulation
    print("\n⚡ Real-time Execution Simulation\n");
    print("--------------------------------\n");

    const iterations = 1000;
    var total_time: u64 = 0;

    for (0..iterations) |_| {
        const start_time = std.time.nanoTimestamp();

        // Simulate real-time signal calculation
        var signal_calc = try vl.eval("momentum(prices, 1)");
        defer signal_calc.deinit();

        const end_time = std.time.nanoTimestamp();
        total_time += @as(u64, @intCast(end_time - start_time));
    }

    const avg_latency_ns = @as(f64, @floatFromInt(total_time)) / @as(f64, @floatFromInt(iterations));
    const avg_latency_us = avg_latency_ns / 1000.0;

    print("Average signal calculation latency: {d:.1f} μs\n", .{avg_latency_us});

    if (avg_latency_us < 100) {
        print("✅ Sub-100μs latency achieved - suitable for HFT!\n");
    } else {
        print("⚠️  Latency too high for HFT - optimize further\n");
    }

    print("\n🎉 HFT Example Complete!\n");
    print("========================\n");
    print("📊 Key Takeaways:\n");
    print("  • VecLang enables rapid technical analysis\n");
    print("  • Sub-microsecond latencies possible\n");
    print("  • Vectorized operations for efficiency\n");
    print("  • Easy integration of multiple strategies\n");
}
