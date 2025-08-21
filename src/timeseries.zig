const std = @import("std");
const Vector = @import("vector.zig").Vector;
const adverbs = @import("adverbs.zig");
const advanced = @import("advanced.zig");
const Allocator = std.mem.Allocator;
const ArrayList = std.ArrayList;
const testing = std.testing;

/// Time series analysis and financial indicator functions
pub const TimeSeries = struct {
    /// Technical analysis indicators
    pub const Indicators = struct {
        /// Relative Strength Index (RSI)
        pub fn rsi(allocator: Allocator, prices: Vector, window: usize) !Vector {
            if (prices.len() < window + 1) {
                return Vector.init(allocator, .float64);
            }

            // Calculate price changes
            var changes = Vector.init(allocator, .float64);
            defer changes.deinit();

            try changes.data.float64.ensureCapacity(prices.len() - 1);
            for (1..prices.len()) |i| {
                const change = prices.getFloatAt(i) - prices.getFloatAt(i - 1);
                try changes.data.float64.append(change);
            }

            var result = Vector.init(allocator, .float64);
            try result.data.float64.ensureCapacity(changes.len() - window + 1);

            for (window..changes.len() + 1) |i| {
                var gains: f64 = 0.0;
                var losses: f64 = 0.0;

                for (i - window..i) |j| {
                    const change = changes.getFloatAt(j);
                    if (change > 0) {
                        gains += change;
                    } else {
                        losses += -change;
                    }
                }

                const avg_gain = gains / @as(f64, @floatFromInt(window));
                const avg_loss = losses / @as(f64, @floatFromInt(window));

                const rsi_val = if (avg_loss == 0.0) 100.0 else 100.0 - (100.0 / (1.0 + avg_gain / avg_loss));
                try result.data.float64.append(rsi_val);
            }

            return result;
        }

        /// Bollinger Bands (returns middle, upper, lower)
        pub fn bollingerBands(allocator: Allocator, prices: Vector, window: usize, num_std: f64) !struct { middle: Vector, upper: Vector, lower: Vector } {
            var sma_result = try adverbs.HFTAdverbs.sma(allocator, prices, window);
            var std_result = try rollingStd(allocator, prices, window);

            var upper = Vector.init(allocator, .float64);
            var lower = Vector.init(allocator, .float64);
            try upper.data.float64.ensureCapacity(sma_result.len());
            try lower.data.float64.ensureCapacity(sma_result.len());

            for (0..sma_result.len()) |i| {
                const middle_val = sma_result.getFloatAt(i);
                const std_val = std_result.getFloatAt(i);

                try upper.data.float64.append(middle_val + num_std * std_val);
                try lower.data.float64.append(middle_val - num_std * std_val);
            }

            std_result.deinit();

            return .{ .middle = sma_result, .upper = upper, .lower = lower };
        }

        /// MACD (Moving Average Convergence Divergence)
        pub fn macd(allocator: Allocator, prices: Vector, fast_period: f64, slow_period: f64, signal_period: f64) !struct { macd_line: Vector, signal_line: Vector, histogram: Vector } {
            const fast_alpha = 2.0 / (fast_period + 1.0);
            const slow_alpha = 2.0 / (slow_period + 1.0);
            const signal_alpha = 2.0 / (signal_period + 1.0);

            var fast_ema = try adverbs.HFTAdverbs.ema(allocator, prices, fast_alpha);
            defer fast_ema.deinit();

            var slow_ema = try adverbs.HFTAdverbs.ema(allocator, prices, slow_alpha);
            defer slow_ema.deinit();

            // Calculate MACD line
            var macd_line = Vector.init(allocator, .float64);
            try macd_line.data.float64.ensureCapacity(@min(fast_ema.len(), slow_ema.len()));

            const min_len = @min(fast_ema.len(), slow_ema.len());
            for (0..min_len) |i| {
                const macd_val = fast_ema.getFloatAt(i) - slow_ema.getFloatAt(i);
                try macd_line.data.float64.append(macd_val);
            }

            // Calculate signal line (EMA of MACD)
            var signal_line = try adverbs.HFTAdverbs.ema(allocator, macd_line, signal_alpha);

            // Calculate histogram
            var histogram = Vector.init(allocator, .float64);
            try histogram.data.float64.ensureCapacity(@min(macd_line.len(), signal_line.len()));

            const hist_len = @min(macd_line.len(), signal_line.len());
            for (0..hist_len) |i| {
                const hist_val = macd_line.getFloatAt(i) - signal_line.getFloatAt(i);
                try histogram.data.float64.append(hist_val);
            }

            return .{ .macd_line = macd_line, .signal_line = signal_line, .histogram = histogram };
        }

        /// Stochastic Oscillator
        pub fn stochastic(allocator: Allocator, high: Vector, low: Vector, close: Vector, k_period: usize, d_period: usize) !struct { k: Vector, d: Vector } {
            if (high.len() != low.len() or low.len() != close.len()) {
                return error.DimensionMismatch;
            }

            if (high.len() < k_period) {
                return .{ .k = Vector.init(allocator, .float64), .d = Vector.init(allocator, .float64) };
            }

            var k_values = Vector.init(allocator, .float64);
            try k_values.data.float64.ensureCapacity(high.len() - k_period + 1);

            for (k_period - 1..high.len()) |i| {
                // Find highest high and lowest low in k_period
                var highest_high = high.getFloatAt(i - k_period + 1);
                var lowest_low = low.getFloatAt(i - k_period + 1);

                for (i - k_period + 2..i + 1) |j| {
                    highest_high = @max(highest_high, high.getFloatAt(j));
                    lowest_low = @min(lowest_low, low.getFloatAt(j));
                }

                const current_close = close.getFloatAt(i);
                const k_val = if (highest_high == lowest_low) 50.0 else 100.0 * (current_close - lowest_low) / (highest_high - lowest_low);
                try k_values.data.float64.append(k_val);
            }

            // Calculate %D (SMA of %K)
            const d_values = try adverbs.HFTAdverbs.sma(allocator, k_values, d_period);

            return .{ .k = k_values, .d = d_values };
        }

        /// Average True Range (ATR)
        pub fn atr(allocator: Allocator, high: Vector, low: Vector, close: Vector, window: usize) !Vector {
            if (high.len() != low.len() or low.len() != close.len() or high.len() < 2) {
                return error.InsufficientData;
            }

            var true_ranges = Vector.init(allocator, .float64);
            defer true_ranges.deinit();

            try true_ranges.data.float64.ensureCapacity(high.len() - 1);

            for (1..high.len()) |i| {
                const h = high.getFloatAt(i);
                const l = low.getFloatAt(i);
                const prev_c = close.getFloatAt(i - 1);

                const tr1 = h - l;
                const tr2 = @abs(h - prev_c);
                const tr3 = @abs(l - prev_c);

                const true_range = @max(@max(tr1, tr2), tr3);
                try true_ranges.data.float64.append(true_range);
            }

            return adverbs.HFTAdverbs.sma(allocator, true_ranges, window);
        }

        /// Williams %R
        pub fn williamsR(allocator: Allocator, high: Vector, low: Vector, close: Vector, window: usize) !Vector {
            if (high.len() != low.len() or low.len() != close.len()) {
                return error.DimensionMismatch;
            }

            if (high.len() < window) {
                return Vector.init(allocator, .float64);
            }

            var result = Vector.init(allocator, .float64);
            try result.data.float64.ensureCapacity(high.len() - window + 1);

            for (window - 1..high.len()) |i| {
                var highest_high = high.getFloatAt(i - window + 1);
                var lowest_low = low.getFloatAt(i - window + 1);

                for (i - window + 2..i + 1) |j| {
                    highest_high = @max(highest_high, high.getFloatAt(j));
                    lowest_low = @min(lowest_low, low.getFloatAt(j));
                }

                const current_close = close.getFloatAt(i);
                const williams_r = if (highest_high == lowest_low) -50.0 else -100.0 * (highest_high - current_close) / (highest_high - lowest_low);
                try result.data.float64.append(williams_r);
            }

            return result;
        }
    };

    /// Statistical time series functions
    pub const Statistics = struct {
        /// Rolling beta (correlation with market)
        pub fn rollingBeta(allocator: Allocator, returns: Vector, market_returns: Vector, window: usize) !Vector {
            if (returns.len() != market_returns.len() or returns.len() < window) {
                return error.InsufficientData;
            }

            var result = Vector.init(allocator, .float64);
            try result.data.float64.ensureCapacity(returns.len() - window + 1);

            for (window - 1..returns.len()) |i| {
                // Extract window data
                var x_window = try allocator.alloc(f64, window);
                defer allocator.free(x_window);
                var y_window = try allocator.alloc(f64, window);
                defer allocator.free(y_window);

                for (0..window) |j| {
                    x_window[j] = market_returns.getFloatAt(i - window + 1 + j);
                    y_window[j] = returns.getFloatAt(i - window + 1 + j);
                }

                // Calculate beta = covariance(x,y) / variance(x)
                var x_mean: f64 = 0.0;
                var y_mean: f64 = 0.0;
                for (0..window) |j| {
                    x_mean += x_window[j];
                    y_mean += y_window[j];
                }
                x_mean /= @as(f64, @floatFromInt(window));
                y_mean /= @as(f64, @floatFromInt(window));

                var covariance: f64 = 0.0;
                var variance_x: f64 = 0.0;
                for (0..window) |j| {
                    const x_diff = x_window[j] - x_mean;
                    const y_diff = y_window[j] - y_mean;
                    covariance += x_diff * y_diff;
                    variance_x += x_diff * x_diff;
                }

                const beta = if (variance_x == 0.0) 0.0 else covariance / variance_x;
                try result.data.float64.append(beta);
            }

            return result;
        }

        /// Information ratio
        pub fn informationRatio(allocator: Allocator, returns: Vector, benchmark_returns: Vector, window: usize) !Vector {
            if (returns.len() != benchmark_returns.len()) {
                return error.DimensionMismatch;
            }

            // Calculate excess returns
            var excess_returns = Vector.init(allocator, .float64);
            defer excess_returns.deinit();

            try excess_returns.data.float64.ensureCapacity(returns.len());
            for (0..returns.len()) |i| {
                const excess = returns.getFloatAt(i) - benchmark_returns.getFloatAt(i);
                try excess_returns.data.float64.append(excess);
            }

            // Rolling mean and std of excess returns
            var rolling_mean = try adverbs.HFTAdverbs.sma(allocator, excess_returns, window);
            defer rolling_mean.deinit();

            var rolling_std = try rollingStd(allocator, excess_returns, window);
            defer rolling_std.deinit();

            var result = Vector.init(allocator, .float64);
            try result.data.float64.ensureCapacity(@min(rolling_mean.len(), rolling_std.len()));

            const min_len = @min(rolling_mean.len(), rolling_std.len());
            for (0..min_len) |i| {
                const mean_val = rolling_mean.getFloatAt(i);
                const std_val = rolling_std.getFloatAt(i);
                const ir = if (std_val == 0.0) 0.0 else mean_val / std_val;
                try result.data.float64.append(ir);
            }

            return result;
        }

        /// Calmar ratio (annual return / max drawdown)
        pub fn calmarRatio(allocator: Allocator, returns: Vector, periods_per_year: f64) !f64 {
            // Calculate cumulative returns
            var cumulative = Vector.init(allocator, .float64);
            defer cumulative.deinit();

            var cum_val: f64 = 1.0;
            try cumulative.data.float64.append(cum_val);

            for (0..returns.len()) |i| {
                cum_val *= (1.0 + returns.getFloatAt(i));
                try cumulative.data.float64.append(cum_val);
            }

            // Calculate annual return
            const total_return = cum_val - 1.0;
            const years = @as(f64, @floatFromInt(returns.len())) / periods_per_year;
            const annual_return = std.math.pow(f64, 1.0 + total_return, 1.0 / years) - 1.0;

            // Calculate maximum drawdown
            var max_dd: f64 = 0.0;
            var peak: f64 = cumulative.getFloatAt(0);

            for (1..cumulative.len()) |i| {
                const val = cumulative.getFloatAt(i);
                if (val > peak) {
                    peak = val;
                } else {
                    const drawdown = (peak - val) / peak;
                    max_dd = @max(max_dd, drawdown);
                }
            }

            return if (max_dd == 0.0) std.math.inf(f64) else annual_return / max_dd;
        }

        /// Sortino ratio (return / downside deviation)
        pub fn sortinoRatio(allocator: Allocator, returns: Vector, target_return: f64, periods_per_year: f64) !f64 {
            _ = allocator;
            // Calculate mean return
            var sum_result = try returns.sum();
            defer sum_result.deinit();
            const mean_return = sum_result.toScalarFloat() orelse 0.0 / @as(f64, @floatFromInt(returns.len()));
            const annualized_return = mean_return * periods_per_year;

            // Calculate downside deviation
            var downside_sum: f64 = 0.0;
            var downside_count: usize = 0;

            for (0..returns.len()) |i| {
                const ret = returns.getFloatAt(i);
                if (ret < target_return) {
                    const diff = ret - target_return;
                    downside_sum += diff * diff;
                    downside_count += 1;
                }
            }

            if (downside_count == 0) {
                return std.math.inf(f64);
            }

            const downside_variance = downside_sum / @as(f64, @floatFromInt(downside_count));
            const downside_deviation = std.math.sqrt(downside_variance) * std.math.sqrt(periods_per_year);

            return if (downside_deviation == 0.0) std.math.inf(f64) else (annualized_return - target_return * periods_per_year) / downside_deviation;
        }
    };

    /// Pattern recognition and regime detection
    pub const Patterns = struct {
        /// Detect trend using linear regression slope
        pub fn trendDirection(allocator: Allocator, prices: Vector, window: usize) !Vector {
            if (prices.len() < window) {
                return Vector.init(allocator, .float64);
            }

            var result = Vector.init(allocator, .float64);
            try result.data.float64.ensureCapacity(prices.len() - window + 1);

            for (window - 1..prices.len()) |i| {
                // Create x values (time indices)
                var x_vals = try allocator.alloc(f64, window);
                defer allocator.free(x_vals);
                var y_vals = try allocator.alloc(f64, window);
                defer allocator.free(y_vals);

                for (0..window) |j| {
                    x_vals[j] = @floatFromInt(j);
                    y_vals[j] = prices.getFloatAt(i - window + 1 + j);
                }

                var x_vec = try Vector.fromFloats(allocator, x_vals);
                defer x_vec.deinit();
                var y_vec = try Vector.fromFloats(allocator, y_vals);
                defer y_vec.deinit();

                // Calculate linear regression
                const reg_result = try advanced.Advanced.Statistics.linearRegression(x_vec, y_vec);

                // Slope indicates trend direction
                // Positive = uptrend, Negative = downtrend, Near zero = sideways
                var trend_signal: f64 = 0.0; // Sideways
                if (reg_result.slope > 0.01) {
                    trend_signal = 1.0; // Uptrend
                } else if (reg_result.slope < -0.01) {
                    trend_signal = -1.0; // Downtrend
                }

                try result.data.float64.append(trend_signal);
            }

            return result;
        }

        /// Detect support and resistance levels
        pub fn supportResistance(allocator: Allocator, highs: Vector, lows: Vector, window: usize, min_touches: usize) !struct { support: ?f64, resistance: ?f64 } {
            if (highs.len() != lows.len() or highs.len() < window) {
                return .{ .support = null, .resistance = null };
            }

            var level_counts = std.HashMap(i64, usize, std.hash_map.AutoContext(i64), std.hash_map.default_max_load_percentage).init(allocator);
            defer level_counts.deinit();

            const price_precision = 100; // Round to 2 decimal places

            // Count touches at each price level
            for (0..highs.len()) |i| {
                const high = highs.getFloatAt(i);
                const low = lows.getFloatAt(i);

                const high_key = @as(i64, @intFromFloat(high * price_precision));
                const low_key = @as(i64, @intFromFloat(low * price_precision));

                const high_count = level_counts.get(high_key) orelse 0;
                const low_count = level_counts.get(low_key) orelse 0;

                try level_counts.put(high_key, high_count + 1);
                try level_counts.put(low_key, low_count + 1);
            }

            // Find levels with enough touches
            var support: ?f64 = null;
            var resistance: ?f64 = null;
            var max_low_touches: usize = 0;
            var max_high_touches: usize = 0;

            var iterator = level_counts.iterator();
            while (iterator.next()) |entry| {
                const level = @as(f64, @floatFromInt(entry.key_ptr.*)) / price_precision;
                const touches = entry.value_ptr.*;

                if (touches >= min_touches) {
                    // Determine if this is more likely support or resistance
                    var low_touches: usize = 0;
                    var high_touches: usize = 0;

                    for (0..lows.len()) |i| {
                        if (@abs(lows.getFloatAt(i) - level) < 0.01) low_touches += 1;
                        if (@abs(highs.getFloatAt(i) - level) < 0.01) high_touches += 1;
                    }

                    if (low_touches > max_low_touches) {
                        max_low_touches = low_touches;
                        support = level;
                    }
                    if (high_touches > max_high_touches) {
                        max_high_touches = high_touches;
                        resistance = level;
                    }
                }
            }

            return .{ .support = support, .resistance = resistance };
        }

        /// Detect price breakouts
        pub fn breakoutSignal(allocator: Allocator, prices: Vector, volume: Vector, window: usize, volume_threshold: f64) !Vector {
            if (prices.len() != volume.len() or prices.len() < window) {
                return Vector.init(allocator, .float64);
            }

            var result = Vector.init(allocator, .float64);
            try result.data.float64.ensureCapacity(prices.len() - window + 1);

            for (window - 1..prices.len()) |i| {
                // Calculate recent high and low
                var recent_high = prices.getFloatAt(i - window + 1);
                var recent_low = prices.getFloatAt(i - window + 1);
                var avg_volume: f64 = 0.0;

                for (i - window + 1..i + 1) |j| {
                    recent_high = @max(recent_high, prices.getFloatAt(j));
                    recent_low = @min(recent_low, prices.getFloatAt(j));
                    avg_volume += volume.getFloatAt(j);
                }
                avg_volume /= @as(f64, @floatFromInt(window));

                const current_price = prices.getFloatAt(i);
                const current_volume = volume.getFloatAt(i);

                var signal: f64 = 0.0;

                // Upward breakout
                if (current_price > recent_high and current_volume > avg_volume * volume_threshold) {
                    signal = 1.0;
                }
                // Downward breakout
                else if (current_price < recent_low and current_volume > avg_volume * volume_threshold) {
                    signal = -1.0;
                }

                try result.data.float64.append(signal);
            }

            return result;
        }
    };

    /// Helper functions
    /// Rolling standard deviation
    fn rollingStd(allocator: Allocator, vector: Vector, window: usize) !Vector {
        return adverbs.AdverbEngine.windowed(allocator, adverbs.BuiltinFunctions.windowStd, vector, window);
    }
};

// Tests
test "RSI calculation" {
    const allocator = testing.allocator;

    var prices = try Vector.fromFloats(allocator, &[_]f64{ 44, 44.34, 44.09, 44.15, 43.61, 44.33, 44.83, 45.85, 46.08, 45.89, 46.03, 46.83, 47.69, 46.49, 46.26 });
    defer prices.deinit();

    var rsi_result = try TimeSeries.Indicators.rsi(allocator, prices, 14);
    defer rsi_result.deinit();

    // RSI should be calculated correctly
    try testing.expect(rsi_result.len() > 0);

    // RSI values should be between 0 and 100
    for (0..rsi_result.len()) |i| {
        const rsi_val = rsi_result.getFloatAt(i);
        try testing.expect(rsi_val >= 0.0 and rsi_val <= 100.0);
    }
}

test "Trend direction detection" {
    const allocator = testing.allocator;

    // Create uptrending prices
    var prices = try Vector.fromFloats(allocator, &[_]f64{ 100, 101, 102, 103, 104, 105, 106, 107, 108, 109 });
    defer prices.deinit();

    var trend = try TimeSeries.Patterns.trendDirection(allocator, prices, 5);
    defer trend.deinit();

    // Should detect uptrend (positive values)
    try testing.expect(trend.len() > 0);
    for (0..trend.len()) |i| {
        try testing.expect(trend.getFloatAt(i) >= 0.0);
    }
}
