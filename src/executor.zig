const std = @import("std");
const Vector = @import("vector.zig").Vector;
const parser = @import("parser.zig");
const adverbs = @import("adverbs.zig");
const Allocator = std.mem.Allocator;
const HashMap = std.HashMap;
const ArrayList = std.ArrayList;
const testing = std.testing;

/// Function signature for built-in functions
pub const BuiltinFunction = *const fn (allocator: Allocator, args: []Vector) anyerror!Vector;

/// Context for storing variables and functions
pub const ExecutionContext = struct {
    const Self = @This();

    variables: HashMap([]const u8, Vector, std.hash_map.StringContext, std.hash_map.default_max_load_percentage),
    functions: HashMap([]const u8, BuiltinFunction, std.hash_map.StringContext, std.hash_map.default_max_load_percentage),
    allocator: Allocator,

    pub fn init(allocator: Allocator) Self {
        return Self{
            .variables = HashMap([]const u8, Vector, std.hash_map.StringContext, std.hash_map.default_max_load_percentage).init(allocator),
            .functions = HashMap([]const u8, BuiltinFunction, std.hash_map.StringContext, std.hash_map.default_max_load_percentage).init(allocator),
            .allocator = allocator,
        };
    }

    pub fn deinit(self: *Self) void {
        // Clean up variables
        var var_iterator = self.variables.iterator();
        while (var_iterator.next()) |entry| {
            var vector = entry.value_ptr;
            vector.deinit();
        }
        self.variables.deinit();
        self.functions.deinit();
    }

    pub fn setVariable(self: *Self, name: []const u8, value: Vector) !void {
        // Clone the name to ensure it's owned by our allocator
        const owned_name = try self.allocator.dupe(u8, name);
        try self.variables.put(owned_name, value);
    }

    pub fn getVariable(self: Self, name: []const u8) ?Vector {
        return self.variables.get(name);
    }

    pub fn setFunction(self: *Self, name: []const u8, func: BuiltinFunction) !void {
        const owned_name = try self.allocator.dupe(u8, name);
        try self.functions.put(owned_name, func);
    }

    pub fn getFunction(self: Self, name: []const u8) ?BuiltinFunction {
        return self.functions.get(name);
    }
};

/// VecLang executor - evaluates AST nodes
pub const Executor = struct {
    const Self = @This();

    context: *ExecutionContext,
    allocator: Allocator,

    pub fn init(allocator: Allocator, context: *ExecutionContext) Self {
        return Self{
            .context = context,
            .allocator = allocator,
        };
    }

    /// Execute AST node and return result vector
    pub fn execute(self: Self, node: *parser.ASTNode) !Vector {
        switch (node.*) {
            .NUMBER => |number_node| {
                return Vector.fromFloat(self.allocator, number_node.value);
            },

            .VECTOR => |vector_node| {
                return self.executeVector(vector_node);
            },

            .IDENTIFIER => |id_node| {
                return self.executeIdentifier(id_node);
            },

            .BINARY_OP => |binary_node| {
                return self.executeBinaryOp(binary_node);
            },

            .UNARY_OP => |unary_node| {
                return self.executeUnaryOp(unary_node);
            },

            .FUNCTION_CALL => |func_node| {
                return self.executeFunctionCall(func_node);
            },

            .ADVERB => |adverb_node| {
                return self.executeAdverb(adverb_node);
            },

            .PIPELINE => |pipeline_node| {
                return self.executePipeline(pipeline_node);
            },
        }
    }

    /// Execute vector literal
    fn executeVector(self: Self, vector_node: parser.VectorNode) !Vector {
        if (vector_node.elements.items.len == 0) {
            return Vector.init(self.allocator, .float64);
        }

        // Evaluate all elements
        var values = ArrayList(f64).init(self.allocator);
        defer values.deinit();

        for (vector_node.elements.items) |element| {
            var element_result = try self.execute(element);
            defer element_result.deinit();

            if (element_result.isScalar()) {
                try values.append(element_result.toScalarFloat() orelse 0.0);
            } else {
                // Flatten nested vectors
                for (0..element_result.len()) |i| {
                    try values.append(element_result.getFloatAt(i));
                }
            }
        }

        return Vector.fromFloats(self.allocator, values.items);
    }

    /// Execute identifier (variable lookup)
    fn executeIdentifier(self: Self, id_node: parser.IdentifierNode) !Vector {
        if (self.context.getVariable(id_node.name)) |variable| {
            return variable.clone();
        } else {
            return error.UndefinedVariable;
        }
    }

    /// Execute binary operation
    fn executeBinaryOp(self: Self, binary_node: parser.BinaryOpNode) !Vector {
        var left = try self.execute(binary_node.left);
        defer left.deinit();

        var right = try self.execute(binary_node.right);
        defer right.deinit();

        // Arithmetic operations
        if (std.mem.eql(u8, binary_node.operator, "+")) {
            return left.add(right);
        } else if (std.mem.eql(u8, binary_node.operator, "-")) {
            return left.sub(right);
        } else if (std.mem.eql(u8, binary_node.operator, "*")) {
            return left.mul(right);
        } else if (std.mem.eql(u8, binary_node.operator, "/")) {
            return self.divideVectors(left, right);
        } else if (std.mem.eql(u8, binary_node.operator, "%")) {
            return self.moduloVectors(left, right);
        } else if (std.mem.eql(u8, binary_node.operator, "**")) {
            return self.powerVectors(left, right);
        }
        // Comparison operations
        else if (std.mem.eql(u8, binary_node.operator, "==")) {
            return self.compareVectors(left, right, .EQ);
        } else if (std.mem.eql(u8, binary_node.operator, "!=")) {
            return self.compareVectors(left, right, .NE);
        } else if (std.mem.eql(u8, binary_node.operator, "<")) {
            return self.compareVectors(left, right, .LT);
        } else if (std.mem.eql(u8, binary_node.operator, "<=")) {
            return self.compareVectors(left, right, .LE);
        } else if (std.mem.eql(u8, binary_node.operator, ">")) {
            return self.compareVectors(left, right, .GT);
        } else if (std.mem.eql(u8, binary_node.operator, ">=")) {
            return self.compareVectors(left, right, .GE);
        }
        // Logical operations
        else if (std.mem.eql(u8, binary_node.operator, "&&")) {
            return self.logicalAnd(left, right);
        } else if (std.mem.eql(u8, binary_node.operator, "||")) {
            return self.logicalOr(left, right);
        } else {
            return error.UnknownOperator;
        }
    }

    /// Execute unary operation
    fn executeUnaryOp(self: Self, unary_node: parser.UnaryOpNode) !Vector {
        var operand = try self.execute(unary_node.operand);
        defer operand.deinit();

        if (std.mem.eql(u8, unary_node.operator, "-")) {
            return operand.map(adverbs.BuiltinFunctions.neg);
        } else if (std.mem.eql(u8, unary_node.operator, "+")) {
            return operand.clone();
        } else if (std.mem.eql(u8, unary_node.operator, "!")) {
            return operand.map(logicalNot);
        } else {
            return error.UnknownOperator;
        }
    }

    /// Execute function call
    fn executeFunctionCall(self: Self, func_node: parser.FunctionCallNode) !Vector {
        // Evaluate arguments
        var args = ArrayList(Vector).init(self.allocator);
        defer {
            for (args.items) |*arg| {
                arg.deinit();
            }
            args.deinit();
        }

        for (func_node.args.items) |arg_node| {
            const arg_result = try self.execute(arg_node);
            try args.append(arg_result);
        }

        // Look up and call function
        if (self.context.getFunction(func_node.name)) |func| {
            return func(self.allocator, args.items);
        } else {
            // Try built-in functions
            return self.callBuiltinFunction(func_node.name, args.items);
        }
    }

    /// Execute adverb operation
    fn executeAdverb(self: Self, adverb_node: parser.AdverbNode) !Vector {
        var operand = try self.execute(adverb_node.operand);
        defer operand.deinit();

        // Get function
        const func = self.getAdverbFunction(adverb_node.function) orelse return error.UnknownFunction;

        // Apply adverb
        if (std.mem.eql(u8, adverb_node.adverb, "/")) {
            return adverbs.AdverbEngine.reduce(self.allocator, func.binary, operand);
        } else if (std.mem.eql(u8, adverb_node.adverb, "\\")) {
            return adverbs.AdverbEngine.scan(self.allocator, func.binary, operand);
        } else if (std.mem.eql(u8, adverb_node.adverb, "'")) {
            return adverbs.AdverbEngine.each(self.allocator, func.unary, operand);
        } else if (std.mem.eql(u8, adverb_node.adverb, "''")) {
            return adverbs.AdverbEngine.eachPair(self.allocator, func.binary, operand);
        } else {
            return error.UnknownAdverb;
        }
    }

    /// Execute pipeline operation
    fn executePipeline(self: Self, pipeline_node: parser.PipelineNode) !Vector {
        var left_result = try self.execute(pipeline_node.left);
        defer left_result.deinit();

        // Right side should be a function call or identifier
        switch (pipeline_node.right.*) {
            .FUNCTION_CALL => |func_node| {
                // Add left result as first argument
                var args = ArrayList(Vector).init(self.allocator);
                defer {
                    for (args.items) |*arg| {
                        arg.deinit();
                    }
                    args.deinit();
                }

                try args.append(try left_result.clone());

                for (func_node.args.items) |arg_node| {
                    const arg_result = try self.execute(arg_node);
                    try args.append(arg_result);
                }

                if (self.context.getFunction(func_node.name)) |func| {
                    return func(self.allocator, args.items);
                } else {
                    return self.callBuiltinFunction(func_node.name, args.items);
                }
            },

            .IDENTIFIER => |id_node| {
                // Treat as function call with left result as argument
                var args = [_]Vector{try left_result.clone()};
                defer args[0].deinit();

                if (self.context.getFunction(id_node.name)) |func| {
                    return func(self.allocator, args[0..]);
                } else {
                    return self.callBuiltinFunction(id_node.name, args[0..]);
                }
            },

            else => return error.InvalidPipeline,
        }
    }

    /// Helper functions for binary operations
    fn divideVectors(self: Self, left: Vector, right: Vector) !Vector {
        // Handle scalar broadcast
        if (left.isScalar() and !right.isScalar()) {
            return self.scalarDivideVector(left, right);
        }
        if (!left.isScalar() and right.isScalar()) {
            return self.vectorDivideScalar(left, right);
        }

        if (left.len() != right.len()) {
            return error.DimensionMismatch;
        }

        var result = Vector.init(self.allocator, .float64);
        try result.data.float64.ensureCapacity(left.len());

        for (0..left.len()) |i| {
            const a = left.getFloatAt(i);
            const b = right.getFloatAt(i);
            if (b == 0.0) return error.DivisionByZero;
            try result.data.float64.append(a / b);
        }

        return result;
    }

    fn moduloVectors(self: Self, left: Vector, right: Vector) !Vector {
        if (left.len() != right.len() and !left.isScalar() and !right.isScalar()) {
            return error.DimensionMismatch;
        }

        var result = Vector.init(self.allocator, .float64);
        const result_len = @max(left.len(), right.len());
        try result.data.float64.ensureCapacity(result_len);

        for (0..result_len) |i| {
            const a = if (left.isScalar()) left.getFloatAt(0) else left.getFloatAt(i);
            const b = if (right.isScalar()) right.getFloatAt(0) else right.getFloatAt(i);
            try result.data.float64.append(@mod(a, b));
        }

        return result;
    }

    fn powerVectors(self: Self, left: Vector, right: Vector) !Vector {
        if (left.len() != right.len() and !left.isScalar() and !right.isScalar()) {
            return error.DimensionMismatch;
        }

        var result = Vector.init(self.allocator, .float64);
        const result_len = @max(left.len(), right.len());
        try result.data.float64.ensureCapacity(result_len);

        for (0..result_len) |i| {
            const a = if (left.isScalar()) left.getFloatAt(0) else left.getFloatAt(i);
            const b = if (right.isScalar()) right.getFloatAt(0) else right.getFloatAt(i);
            try result.data.float64.append(std.math.pow(f64, a, b));
        }

        return result;
    }

    fn scalarDivideVector(self: Self, scalar: Vector, vector: Vector) !Vector {
        const scalar_val = scalar.toScalarFloat() orelse return error.InvalidScalar;

        var result = Vector.init(self.allocator, .float64);
        try result.data.float64.ensureCapacity(vector.len());

        for (0..vector.len()) |i| {
            const val = vector.getFloatAt(i);
            if (val == 0.0) return error.DivisionByZero;
            try result.data.float64.append(scalar_val / val);
        }

        return result;
    }

    fn vectorDivideScalar(self: Self, vector: Vector, scalar: Vector) !Vector {
        const scalar_val = scalar.toScalarFloat() orelse return error.InvalidScalar;
        if (scalar_val == 0.0) return error.DivisionByZero;

        var result = Vector.init(self.allocator, .float64);
        try result.data.float64.ensureCapacity(vector.len());

        for (0..vector.len()) |i| {
            const val = vector.getFloatAt(i);
            try result.data.float64.append(val / scalar_val);
        }

        return result;
    }

    /// Comparison operations
    const CompareOp = enum { EQ, NE, LT, LE, GT, GE };

    fn compareVectors(self: Self, left: Vector, right: Vector, op: CompareOp) !Vector {
        if (left.len() != right.len() and !left.isScalar() and !right.isScalar()) {
            return error.DimensionMismatch;
        }

        var result = Vector.init(self.allocator, .bool);
        const result_len = @max(left.len(), right.len());
        try result.data.bool.ensureCapacity(result_len);

        for (0..result_len) |i| {
            const a = if (left.isScalar()) left.getFloatAt(0) else left.getFloatAt(i);
            const b = if (right.isScalar()) right.getFloatAt(0) else right.getFloatAt(i);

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

    /// Logical operations
    fn logicalAnd(self: Self, left: Vector, right: Vector) !Vector {
        if (left.len() != right.len() and !left.isScalar() and !right.isScalar()) {
            return error.DimensionMismatch;
        }

        var result = Vector.init(self.allocator, .bool);
        const result_len = @max(left.len(), right.len());
        try result.data.bool.ensureCapacity(result_len);

        for (0..result_len) |i| {
            const a = if (left.isScalar()) left.getFloatAt(0) else left.getFloatAt(i);
            const b = if (right.isScalar()) right.getFloatAt(0) else right.getFloatAt(i);

            try result.data.bool.append(a != 0.0 and b != 0.0);
        }

        return result;
    }

    fn logicalOr(self: Self, left: Vector, right: Vector) !Vector {
        if (left.len() != right.len() and !left.isScalar() and !right.isScalar()) {
            return error.DimensionMismatch;
        }

        var result = Vector.init(self.allocator, .bool);
        const result_len = @max(left.len(), right.len());
        try result.data.bool.ensureCapacity(result_len);

        for (0..result_len) |i| {
            const a = if (left.isScalar()) left.getFloatAt(0) else left.getFloatAt(i);
            const b = if (right.isScalar()) right.getFloatAt(0) else right.getFloatAt(i);

            try result.data.bool.append(a != 0.0 or b != 0.0);
        }

        return result;
    }

    /// Logical NOT helper
    fn logicalNot(x: f64) f64 {
        return if (x == 0.0) 1.0 else 0.0;
    }

    /// Built-in function dispatcher
    fn callBuiltinFunction(self: Self, name: []const u8, args: []Vector) !Vector {
        // Math functions
        if (std.mem.eql(u8, name, "sqrt")) {
            if (args.len != 1) return error.WrongArgumentCount;
            return args[0].map(adverbs.BuiltinFunctions.sqrt);
        } else if (std.mem.eql(u8, name, "abs")) {
            if (args.len != 1) return error.WrongArgumentCount;
            return args[0].map(adverbs.BuiltinFunctions.abs);
        } else if (std.mem.eql(u8, name, "sqr")) {
            if (args.len != 1) return error.WrongArgumentCount;
            return args[0].map(adverbs.BuiltinFunctions.sqr);
        } else if (std.mem.eql(u8, name, "log")) {
            if (args.len != 1) return error.WrongArgumentCount;
            return args[0].map(adverbs.BuiltinFunctions.log);
        } else if (std.mem.eql(u8, name, "exp")) {
            if (args.len != 1) return error.WrongArgumentCount;
            return args[0].map(adverbs.BuiltinFunctions.exp);
        } else if (std.mem.eql(u8, name, "sin")) {
            if (args.len != 1) return error.WrongArgumentCount;
            return args[0].map(adverbs.BuiltinFunctions.sin);
        } else if (std.mem.eql(u8, name, "cos")) {
            if (args.len != 1) return error.WrongArgumentCount;
            return args[0].map(adverbs.BuiltinFunctions.cos);
        }

        // Aggregation functions
        else if (std.mem.eql(u8, name, "sum")) {
            if (args.len != 1) return error.WrongArgumentCount;
            return args[0].sum();
        } else if (std.mem.eql(u8, name, "max")) {
            if (args.len != 1) return error.WrongArgumentCount;
            return args[0].max();
        } else if (std.mem.eql(u8, name, "min")) {
            if (args.len != 1) return error.WrongArgumentCount;
            return args[0].min();
        }

        // HFT functions
        else if (std.mem.eql(u8, name, "sma")) {
            if (args.len != 2) return error.WrongArgumentCount;
            const window = args[1].toScalarInt() orelse return error.InvalidArgument;
            return adverbs.HFTAdverbs.sma(self.allocator, args[0], @intCast(window));
        } else if (std.mem.eql(u8, name, "ema")) {
            if (args.len != 2) return error.WrongArgumentCount;
            const alpha = args[1].toScalarFloat() orelse return error.InvalidArgument;
            return adverbs.HFTAdverbs.ema(self.allocator, args[0], alpha);
        } else if (std.mem.eql(u8, name, "vwap")) {
            if (args.len != 2) return error.WrongArgumentCount;
            return adverbs.HFTAdverbs.vwap(self.allocator, args[0], args[1]);
        } else if (std.mem.eql(u8, name, "returns")) {
            if (args.len != 2) return error.WrongArgumentCount;
            const periods = args[1].toScalarInt() orelse return error.InvalidArgument;
            return adverbs.HFTAdverbs.returns(self.allocator, args[0], @intCast(periods));
        } else if (std.mem.eql(u8, name, "momentum")) {
            if (args.len != 2) return error.WrongArgumentCount;
            const periods = args[1].toScalarInt() orelse return error.InvalidArgument;
            return adverbs.HFTAdverbs.priceMomentum(self.allocator, args[0], @intCast(periods));
        } else if (std.mem.eql(u8, name, "volatility")) {
            if (args.len != 2) return error.WrongArgumentCount;
            const window = args[1].toScalarInt() orelse return error.InvalidArgument;
            return adverbs.HFTAdverbs.volatility(self.allocator, args[0], @intCast(window));
        } else if (std.mem.eql(u8, name, "zscore")) {
            if (args.len != 2) return error.WrongArgumentCount;
            const window = args[1].toScalarInt() orelse return error.InvalidArgument;
            return adverbs.HFTAdverbs.zscore(self.allocator, args[0], @intCast(window));
        } else {
            return error.UnknownFunction;
        }
    }

    /// Get adverb function for binary/unary operations
    const AdverbFunc = union(enum) {
        binary: adverbs.BinaryFn,
        unary: adverbs.UnaryFn,
    };

    fn getAdverbFunction(self: Self, name: []const u8) ?AdverbFunc {
        _ = self;

        // Binary functions
        if (std.mem.eql(u8, name, "+")) {
            return AdverbFunc{ .binary = adverbs.BuiltinFunctions.add };
        } else if (std.mem.eql(u8, name, "-")) {
            return AdverbFunc{ .binary = adverbs.BuiltinFunctions.sub };
        } else if (std.mem.eql(u8, name, "*")) {
            return AdverbFunc{ .binary = adverbs.BuiltinFunctions.mul };
        } else if (std.mem.eql(u8, name, "/")) {
            return AdverbFunc{ .binary = adverbs.BuiltinFunctions.div };
        } else if (std.mem.eql(u8, name, "max")) {
            return AdverbFunc{ .binary = adverbs.BuiltinFunctions.max2 };
        } else if (std.mem.eql(u8, name, "min")) {
            return AdverbFunc{ .binary = adverbs.BuiltinFunctions.min2 };
        }

        // Unary functions
        else if (std.mem.eql(u8, name, "sqrt")) {
            return AdverbFunc{ .unary = adverbs.BuiltinFunctions.sqrt };
        } else if (std.mem.eql(u8, name, "abs")) {
            return AdverbFunc{ .unary = adverbs.BuiltinFunctions.abs };
        } else if (std.mem.eql(u8, name, "sqr")) {
            return AdverbFunc{ .unary = adverbs.BuiltinFunctions.sqr };
        } else {
            return null;
        }
    }
};

// Tests
test "Executor basic arithmetic" {
    const allocator = testing.allocator;

    var context = ExecutionContext.init(allocator);
    defer context.deinit();

    const executor = Executor.init(allocator, &context);

    // Create AST for "1 + 2"
    var left = try allocator.create(parser.ASTNode);
    left.* = parser.ASTNode{ .NUMBER = parser.NumberNode{ .value = 1.0 } };

    var right = try allocator.create(parser.ASTNode);
    right.* = parser.ASTNode{ .NUMBER = parser.NumberNode{ .value = 2.0 } };

    var binary_op = try allocator.create(parser.ASTNode);
    binary_op.* = parser.ASTNode{ .BINARY_OP = parser.BinaryOpNode{
        .operator = "+",
        .left = left,
        .right = right,
    } };

    defer {
        binary_op.deinit(allocator);
        allocator.destroy(binary_op);
    }

    var result = try executor.execute(binary_op);
    defer result.deinit();

    try testing.expect(result.toScalarFloat().? == 3.0);
}

test "Executor function calls" {
    const allocator = testing.allocator;

    var context = ExecutionContext.init(allocator);
    defer context.deinit();

    const executor = Executor.init(allocator, &context);

    // Create AST for "sqrt(16)"
    var arg = try allocator.create(parser.ASTNode);
    arg.* = parser.ASTNode{ .NUMBER = parser.NumberNode{ .value = 16.0 } };

    var args = ArrayList(*parser.ASTNode).init(allocator);
    try args.append(arg);

    var func_call = try allocator.create(parser.ASTNode);
    func_call.* = parser.ASTNode{ .FUNCTION_CALL = parser.FunctionCallNode{
        .name = "sqrt",
        .args = args,
    } };

    defer {
        func_call.deinit(allocator);
        allocator.destroy(func_call);
    }

    var result = try executor.execute(func_call);
    defer result.deinit();

    try testing.expect(result.toScalarFloat().? == 4.0);
}

