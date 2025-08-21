const std = @import("std");
const veclang = @import("../src/veclang.zig");
const vector = @import("../src/vector.zig");

/// C-compatible error codes for Python integration
const ErrorCode = enum(c_int) {
    Success = 0,
    OutOfMemory = -1,
    InvalidArgument = -2,
    UnknownFunction = -3,
    SyntaxError = -4,
    RuntimeError = -5,
    DimensionMismatch = -6,
    DivisionByZero = -7,
};

/// C-compatible vector structure for Python FFI
const CVector = extern struct {
    data: [*c]f64,
    length: c_int,
    capacity: c_int,
};

/// C-compatible VecLang instance handle
const CVecLang = opaque {};

/// Global allocator for C bindings
var gpa = std.heap.GeneralPurposeAllocator(.{}){};
const c_allocator = gpa.allocator();

/// Convert Zig vector to C vector
fn vectorToC(vec: vector.Vector) !CVector {
    const length = @as(c_int, @intCast(vec.len()));
    const data = try c_allocator.alloc(f64, vec.len());

    for (0..vec.len()) |i| {
        data[i] = vec.getFloatAt(i);
    }

    return CVector{
        .data = data.ptr,
        .length = length,
        .capacity = length,
    };
}

/// Convert C vector to Zig vector
fn cToVector(cvec: CVector) !vector.Vector {
    const data = cvec.data[0..@intCast(cvec.length)];
    return vector.Vector.fromFloats(c_allocator, data);
}

/// Free C vector memory
export fn veclang_free_cvector(cvec: CVector) void {
    if (cvec.data != null and cvec.length > 0) {
        const data = cvec.data[0..@intCast(cvec.length)];
        c_allocator.free(data);
    }
}

/// Create new VecLang instance
export fn veclang_create() ?*CVecLang {
    const vl = c_allocator.create(veclang.VecLang) catch return null;
    vl.* = veclang.createFullVecLang(c_allocator) catch {
        c_allocator.destroy(vl);
        return null;
    };
    return @ptrCast(vl);
}

/// Destroy VecLang instance
export fn veclang_destroy(handle: ?*CVecLang) void {
    if (handle) |h| {
        const vl: *veclang.VecLang = @ptrCast(@alignCast(h));
        vl.deinit();
        c_allocator.destroy(vl);
    }
}

/// Evaluate expression and return result vector
export fn veclang_eval(handle: ?*CVecLang, expression: [*c]const u8, result: *CVector) ErrorCode {
    const vl: *veclang.VecLang = @ptrCast(@alignCast(handle orelse return .InvalidArgument));

    const expr_slice = std.mem.span(expression);

    var vec = vl.eval(expr_slice) catch |err| {
        return switch (err) {
            error.OutOfMemory => .OutOfMemory,
            error.UnknownFunction => .UnknownFunction,
            error.UnexpectedToken, error.UnexpectedEOF => .SyntaxError,
            error.DimensionMismatch => .DimensionMismatch,
            error.DivisionByZero => .DivisionByZero,
            else => .RuntimeError,
        };
    };
    defer vec.deinit();

    result.* = vectorToC(vec) catch return .OutOfMemory;
    return .Success;
}

/// Set variable in VecLang context
export fn veclang_set_var(handle: ?*CVecLang, name: [*c]const u8, cvec: CVector) ErrorCode {
    const vl: *veclang.VecLang = @ptrCast(@alignCast(handle orelse return .InvalidArgument));

    const name_slice = std.mem.span(name);
    var vec = cToVector(cvec) catch return .OutOfMemory;

    vl.setVar(name_slice, vec) catch return .OutOfMemory;
    return .Success;
}

/// Get variable from VecLang context
export fn veclang_get_var(handle: ?*CVecLang, name: [*c]const u8, result: *CVector) ErrorCode {
    const vl: *veclang.VecLang = @ptrCast(@alignCast(handle orelse return .InvalidArgument));

    const name_slice = std.mem.span(name);

    if (vl.getVar(name_slice)) |vec| {
        result.* = vectorToC(vec) catch return .OutOfMemory;
        return .Success;
    } else {
        return .RuntimeError;
    }
}

/// Create vector from float array
export fn veclang_create_vector_f64(data: [*c]const f64, length: c_int, result: *CVector) ErrorCode {
    if (data == null or length <= 0) return .InvalidArgument;

    const data_slice = data[0..@intCast(length)];
    var vec = vector.Vector.fromFloats(c_allocator, data_slice) catch return .OutOfMemory;
    defer vec.deinit();

    result.* = vectorToC(vec) catch return .OutOfMemory;
    return .Success;
}

/// Create vector from integer array
export fn veclang_create_vector_i64(data: [*c]const c_longlong, length: c_int, result: *CVector) ErrorCode {
    if (data == null or length <= 0) return .InvalidArgument;

    const data_slice = data[0..@intCast(length)];

    // Convert to i64 array
    var i64_data = c_allocator.alloc(i64, @intCast(length)) catch return .OutOfMemory;
    defer c_allocator.free(i64_data);

    for (i64_data, data_slice) |*dst, src| {
        dst.* = @intCast(src);
    }

    var vec = vector.Vector.fromInts(c_allocator, i64_data) catch return .OutOfMemory;
    defer vec.deinit();

    result.* = vectorToC(vec) catch return .OutOfMemory;
    return .Success;
}

/// Create scalar vector from float
export fn veclang_create_scalar_f64(value: f64, result: *CVector) ErrorCode {
    var vec = vector.Vector.fromFloat(c_allocator, value) catch return .OutOfMemory;
    defer vec.deinit();

    result.* = vectorToC(vec) catch return .OutOfMemory;
    return .Success;
}

/// Get vector length
export fn veclang_vector_length(cvec: CVector) c_int {
    return cvec.length;
}

/// Get vector element at index
export fn veclang_vector_get(cvec: CVector, index: c_int) f64 {
    if (index >= 0 and index < cvec.length) {
        return cvec.data[@intCast(index)];
    }
    return 0.0;
}

/// Vector addition
export fn veclang_vector_add(left: CVector, right: CVector, result: *CVector) ErrorCode {
    var left_vec = cToVector(left) catch return .OutOfMemory;
    defer left_vec.deinit();

    var right_vec = cToVector(right) catch return .OutOfMemory;
    defer right_vec.deinit();

    var result_vec = left_vec.add(right_vec) catch |err| {
        return switch (err) {
            error.DimensionMismatch => .DimensionMismatch,
            else => .RuntimeError,
        };
    };
    defer result_vec.deinit();

    result.* = vectorToC(result_vec) catch return .OutOfMemory;
    return .Success;
}

/// Vector subtraction
export fn veclang_vector_sub(left: CVector, right: CVector, result: *CVector) ErrorCode {
    var left_vec = cToVector(left) catch return .OutOfMemory;
    defer left_vec.deinit();

    var right_vec = cToVector(right) catch return .OutOfMemory;
    defer right_vec.deinit();

    var result_vec = left_vec.sub(right_vec) catch |err| {
        return switch (err) {
            error.DimensionMismatch => .DimensionMismatch,
            else => .RuntimeError,
        };
    };
    defer result_vec.deinit();

    result.* = vectorToC(result_vec) catch return .OutOfMemory;
    return .Success;
}

/// Vector multiplication
export fn veclang_vector_mul(left: CVector, right: CVector, result: *CVector) ErrorCode {
    var left_vec = cToVector(left) catch return .OutOfMemory;
    defer left_vec.deinit();

    var right_vec = cToVector(right) catch return .OutOfMemory;
    defer right_vec.deinit();

    var result_vec = left_vec.mul(right_vec) catch |err| {
        return switch (err) {
            error.DimensionMismatch => .DimensionMismatch,
            else => .RuntimeError,
        };
    };
    defer result_vec.deinit();

    result.* = vectorToC(result_vec) catch return .OutOfMemory;
    return .Success;
}

/// Vector sum reduction
export fn veclang_vector_sum(cvec: CVector, result: *f64) ErrorCode {
    var vec = cToVector(cvec) catch return .OutOfMemory;
    defer vec.deinit();

    var sum_vec = vec.sum() catch return .RuntimeError;
    defer sum_vec.deinit();

    result.* = sum_vec.toScalarFloat() orelse 0.0;
    return .Success;
}

/// Vector max reduction
export fn veclang_vector_max(cvec: CVector, result: *f64) ErrorCode {
    var vec = cToVector(cvec) catch return .OutOfMemory;
    defer vec.deinit();

    var max_vec = vec.max() catch return .RuntimeError;
    defer max_vec.deinit();

    result.* = max_vec.toScalarFloat() orelse 0.0;
    return .Success;
}

/// Vector min reduction
export fn veclang_vector_min(cvec: CVector, result: *f64) ErrorCode {
    var vec = cToVector(cvec) catch return .OutOfMemory;
    defer vec.deinit();

    var min_vec = vec.min() catch return .RuntimeError;
    defer min_vec.deinit();

    result.* = min_vec.toScalarFloat() orelse 0.0;
    return .Success;
}

/// HFT: Simple Moving Average
export fn veclang_hft_sma(prices: CVector, window: c_int, result: *CVector) ErrorCode {
    var prices_vec = cToVector(prices) catch return .OutOfMemory;
    defer prices_vec.deinit();

    var sma_vec = veclang.adverbs_mod.HFTAdverbs.sma(c_allocator, prices_vec, @intCast(window)) catch return .RuntimeError;
    defer sma_vec.deinit();

    result.* = vectorToC(sma_vec) catch return .OutOfMemory;
    return .Success;
}

/// HFT: Exponential Moving Average
export fn veclang_hft_ema(prices: CVector, alpha: f64, result: *CVector) ErrorCode {
    var prices_vec = cToVector(prices) catch return .OutOfMemory;
    defer prices_vec.deinit();

    var ema_vec = veclang.adverbs_mod.HFTAdverbs.ema(c_allocator, prices_vec, alpha) catch return .RuntimeError;
    defer ema_vec.deinit();

    result.* = vectorToC(ema_vec) catch return .OutOfMemory;
    return .Success;
}

/// HFT: Price Momentum
export fn veclang_hft_momentum(prices: CVector, periods: c_int, result: *CVector) ErrorCode {
    var prices_vec = cToVector(prices) catch return .OutOfMemory;
    defer prices_vec.deinit();

    var momentum_vec = veclang.adverbs_mod.HFTAdverbs.priceMomentum(c_allocator, prices_vec, @intCast(periods)) catch return .RuntimeError;
    defer momentum_vec.deinit();

    result.* = vectorToC(momentum_vec) catch return .OutOfMemory;
    return .Success;
}

/// HFT: VWAP
export fn veclang_hft_vwap(prices: CVector, volumes: CVector, result: *CVector) ErrorCode {
    var prices_vec = cToVector(prices) catch return .OutOfMemory;
    defer prices_vec.deinit();

    var volumes_vec = cToVector(volumes) catch return .OutOfMemory;
    defer volumes_vec.deinit();

    var vwap_vec = veclang.adverbs_mod.HFTAdverbs.vwap(c_allocator, prices_vec, volumes_vec) catch |err| {
        return switch (err) {
            error.DimensionMismatch => .DimensionMismatch,
            else => .RuntimeError,
        };
    };
    defer vwap_vec.deinit();

    result.* = vectorToC(vwap_vec) catch return .OutOfMemory;
    return .Success;
}

/// Version information
export fn veclang_version() [*c]const u8 {
    return "VecLang-Zig 1.0.0";
}

/// Get last error message (placeholder for future error handling)
export fn veclang_last_error() [*c]const u8 {
    return "No error";
}

