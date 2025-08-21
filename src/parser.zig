const std = @import("std");
const Vector = @import("vector.zig").Vector;
const Allocator = std.mem.Allocator;
const ArrayList = std.ArrayList;
const testing = std.testing;

/// Token types for lexical analysis
pub const TokenType = enum {
    // Literals
    NUMBER,
    STRING,
    IDENTIFIER,

    // Vector delimiters
    LBRACKET, // [
    RBRACKET, // ]

    // Function call
    LPAREN, // (
    RPAREN, // )

    // Operators
    PLUS, // +
    MINUS, // -
    MULTIPLY, // *
    DIVIDE, // /
    MODULO, // %
    POWER, // **

    // Comparison
    EQ, // ==
    NE, // !=
    LT, // <
    LE, // <=
    GT, // >
    GE, // >=

    // Logical
    AND, // &&
    OR, // ||
    NOT, // !

    // Adverbs
    REDUCE, // /
    SCAN, // \
    EACH, // '
    EACH_PAIR, // ''

    // Other
    COMMA, // ,
    SEMICOLON, // ;
    PIPE, // |

    // Special
    EOF,
    WHITESPACE,
    UNKNOWN,
};

/// Token structure
pub const Token = struct {
    type: TokenType,
    value: []const u8,
    position: usize,

    pub fn init(token_type: TokenType, value: []const u8, position: usize) Token {
        return Token{
            .type = token_type,
            .value = value,
            .position = position,
        };
    }
};

/// Lexical analyzer for VecLang
pub const Lexer = struct {
    const Self = @This();

    input: []const u8,
    position: usize,
    current_char: ?u8,

    pub fn init(input: []const u8) Self {
        return Self{
            .input = input,
            .position = 0,
            .current_char = if (input.len > 0) input[0] else null,
        };
    }

    /// Advance to next character
    fn advance(self: *Self) void {
        self.position += 1;
        if (self.position >= self.input.len) {
            self.current_char = null;
        } else {
            self.current_char = self.input[self.position];
        }
    }

    /// Peek at next character without advancing
    fn peek(self: Self) ?u8 {
        const next_pos = self.position + 1;
        if (next_pos >= self.input.len) {
            return null;
        }
        return self.input[next_pos];
    }

    /// Skip whitespace characters
    fn skipWhitespace(self: *Self) void {
        while (self.current_char) |ch| {
            if (!std.ascii.isWhitespace(ch)) break;
            self.advance();
        }
    }

    /// Read number token
    fn readNumber(self: *Self) []const u8 {
        const start = self.position;

        // Read digits
        while (self.current_char) |ch| {
            if (!std.ascii.isDigit(ch) and ch != '.') break;
            self.advance();
        }

        return self.input[start..self.position];
    }

    /// Read identifier token
    fn readIdentifier(self: *Self) []const u8 {
        const start = self.position;

        while (self.current_char) |ch| {
            if (!std.ascii.isAlphanumeric(ch) and ch != '_') break;
            self.advance();
        }

        return self.input[start..self.position];
    }

    /// Read string literal
    fn readString(self: *Self, quote_char: u8) ![]const u8 {
        const start = self.position;
        self.advance(); // skip opening quote

        while (self.current_char) |ch| {
            if (ch == quote_char) {
                const content = self.input[start + 1 .. self.position];
                self.advance(); // skip closing quote
                return content;
            }
            self.advance();
        }

        return error.UnterminatedString;
    }

    /// Get next token
    pub fn nextToken(self: *Self) !Token {
        while (self.current_char) |ch| {
            const start_pos = self.position;

            // Skip whitespace
            if (std.ascii.isWhitespace(ch)) {
                self.skipWhitespace();
                continue;
            }

            // Numbers
            if (std.ascii.isDigit(ch)) {
                const value = self.readNumber();
                return Token.init(.NUMBER, value, start_pos);
            }

            // Identifiers and keywords
            if (std.ascii.isAlphabetic(ch) or ch == '_') {
                const value = self.readIdentifier();
                return Token.init(.IDENTIFIER, value, start_pos);
            }

            // String literals
            if (ch == '"' or ch == '\'') {
                // Check for adverb first
                if (ch == '\'' and self.peek() == '\'') {
                    self.advance();
                    self.advance();
                    return Token.init(.EACH_PAIR, "''", start_pos);
                } else if (ch == '\'') {
                    self.advance();
                    return Token.init(.EACH, "'", start_pos);
                } else {
                    const value = try self.readString(ch);
                    return Token.init(.STRING, value, start_pos);
                }
            }

            // Two-character operators
            if (ch == '*' and self.peek() == '*') {
                self.advance();
                self.advance();
                return Token.init(.POWER, "**", start_pos);
            }

            if (ch == '=' and self.peek() == '=') {
                self.advance();
                self.advance();
                return Token.init(.EQ, "==", start_pos);
            }

            if (ch == '!' and self.peek() == '=') {
                self.advance();
                self.advance();
                return Token.init(.NE, "!=", start_pos);
            }

            if (ch == '<' and self.peek() == '=') {
                self.advance();
                self.advance();
                return Token.init(.LE, "<=", start_pos);
            }

            if (ch == '>' and self.peek() == '=') {
                self.advance();
                self.advance();
                return Token.init(.GE, ">=", start_pos);
            }

            if (ch == '&' and self.peek() == '&') {
                self.advance();
                self.advance();
                return Token.init(.AND, "&&", start_pos);
            }

            if (ch == '|' and self.peek() == '|') {
                self.advance();
                self.advance();
                return Token.init(.OR, "||", start_pos);
            }

            // Single character tokens
            switch (ch) {
                '+' => {
                    self.advance();
                    return Token.init(.PLUS, "+", start_pos);
                },
                '-' => {
                    self.advance();
                    return Token.init(.MINUS, "-", start_pos);
                },
                '*' => {
                    self.advance();
                    return Token.init(.MULTIPLY, "*", start_pos);
                },
                '/' => {
                    self.advance();
                    return Token.init(.DIVIDE, "/", start_pos);
                },
                '%' => {
                    self.advance();
                    return Token.init(.MODULO, "%", start_pos);
                },
                '<' => {
                    self.advance();
                    return Token.init(.LT, "<", start_pos);
                },
                '>' => {
                    self.advance();
                    return Token.init(.GT, ">", start_pos);
                },
                '!' => {
                    self.advance();
                    return Token.init(.NOT, "!", start_pos);
                },
                '[' => {
                    self.advance();
                    return Token.init(.LBRACKET, "[", start_pos);
                },
                ']' => {
                    self.advance();
                    return Token.init(.RBRACKET, "]", start_pos);
                },
                '(' => {
                    self.advance();
                    return Token.init(.LPAREN, "(", start_pos);
                },
                ')' => {
                    self.advance();
                    return Token.init(.RPAREN, ")", start_pos);
                },
                ',' => {
                    self.advance();
                    return Token.init(.COMMA, ",", start_pos);
                },
                ';' => {
                    self.advance();
                    return Token.init(.SEMICOLON, ";", start_pos);
                },
                '|' => {
                    self.advance();
                    return Token.init(.PIPE, "|", start_pos);
                },
                '\\' => {
                    self.advance();
                    return Token.init(.SCAN, "\\", start_pos);
                },
                else => {
                    self.advance();
                    return Token.init(.UNKNOWN, &[_]u8{ch}, start_pos);
                },
            }
        }

        return Token.init(.EOF, "", self.position);
    }

    /// Tokenize entire input
    pub fn tokenize(self: *Self, allocator: Allocator) !ArrayList(Token) {
        var tokens = ArrayList(Token).init(allocator);

        while (true) {
            const token = try self.nextToken();
            if (token.type == .WHITESPACE) continue;

            try tokens.append(token);

            if (token.type == .EOF) break;
        }

        return tokens;
    }
};

/// AST Node types
pub const ASTNodeType = enum {
    NUMBER,
    VECTOR,
    IDENTIFIER,
    BINARY_OP,
    UNARY_OP,
    FUNCTION_CALL,
    ADVERB,
    PIPELINE,
};

/// AST Node
pub const ASTNode = union(ASTNodeType) {
    NUMBER: NumberNode,
    VECTOR: VectorNode,
    IDENTIFIER: IdentifierNode,
    BINARY_OP: BinaryOpNode,
    UNARY_OP: UnaryOpNode,
    FUNCTION_CALL: FunctionCallNode,
    ADVERB: AdverbNode,
    PIPELINE: PipelineNode,

    pub fn deinit(self: *ASTNode, allocator: Allocator) void {
        switch (self.*) {
            .VECTOR => |*node| node.deinit(allocator),
            .BINARY_OP => |*node| node.deinit(allocator),
            .UNARY_OP => |*node| node.deinit(allocator),
            .FUNCTION_CALL => |*node| node.deinit(allocator),
            .ADVERB => |*node| node.deinit(allocator),
            .PIPELINE => |*node| node.deinit(allocator),
            else => {},
        }
    }
};

pub const NumberNode = struct {
    value: f64,
};

pub const VectorNode = struct {
    elements: ArrayList(*ASTNode),

    pub fn deinit(self: *VectorNode, allocator: Allocator) void {
        for (self.elements.items) |node| {
            node.deinit(allocator);
            allocator.destroy(node);
        }
        self.elements.deinit();
    }
};

pub const IdentifierNode = struct {
    name: []const u8,
};

pub const BinaryOpNode = struct {
    operator: []const u8,
    left: *ASTNode,
    right: *ASTNode,

    pub fn deinit(self: *BinaryOpNode, allocator: Allocator) void {
        self.left.deinit(allocator);
        allocator.destroy(self.left);
        self.right.deinit(allocator);
        allocator.destroy(self.right);
    }
};

pub const UnaryOpNode = struct {
    operator: []const u8,
    operand: *ASTNode,

    pub fn deinit(self: *UnaryOpNode, allocator: Allocator) void {
        self.operand.deinit(allocator);
        allocator.destroy(self.operand);
    }
};

pub const FunctionCallNode = struct {
    name: []const u8,
    args: ArrayList(*ASTNode),

    pub fn deinit(self: *FunctionCallNode, allocator: Allocator) void {
        for (self.args.items) |node| {
            node.deinit(allocator);
            allocator.destroy(node);
        }
        self.args.deinit();
    }
};

pub const AdverbNode = struct {
    function: []const u8,
    adverb: []const u8,
    operand: *ASTNode,

    pub fn deinit(self: *AdverbNode, allocator: Allocator) void {
        self.operand.deinit(allocator);
        allocator.destroy(self.operand);
    }
};

pub const PipelineNode = struct {
    left: *ASTNode,
    right: *ASTNode,

    pub fn deinit(self: *PipelineNode, allocator: Allocator) void {
        self.left.deinit(allocator);
        allocator.destroy(self.left);
        self.right.deinit(allocator);
        allocator.destroy(self.right);
    }
};

/// Recursive descent parser for VecLang
pub const Parser = struct {
    const Self = @This();

    tokens: ArrayList(Token),
    current: usize,
    allocator: Allocator,

    pub fn init(allocator: Allocator, tokens: ArrayList(Token)) Self {
        return Self{
            .tokens = tokens,
            .current = 0,
            .allocator = allocator,
        };
    }

    fn currentToken(self: Self) ?Token {
        if (self.current >= self.tokens.items.len) return null;
        return self.tokens.items[self.current];
    }

    fn advance(self: *Self) void {
        if (self.current < self.tokens.items.len) {
            self.current += 1;
        }
    }

    fn expect(self: *Self, expected: TokenType) !Token {
        const token = self.currentToken() orelse return error.UnexpectedEOF;
        if (token.type != expected) {
            return error.UnexpectedToken;
        }
        self.advance();
        return token;
    }

    /// Parse expression
    pub fn parseExpression(self: *Self) !*ASTNode {
        return self.parsePipeline();
    }

    /// Parse pipeline (|)
    fn parsePipeline(self: *Self) !*ASTNode {
        var left = try self.parseLogicalOr();

        while (self.currentToken()) |token| {
            if (token.type != .PIPE) break;

            self.advance(); // consume |
            const right = try self.parseLogicalOr();

            const pipeline_node = try self.allocator.create(ASTNode);
            pipeline_node.* = ASTNode{ .PIPELINE = PipelineNode{
                .left = left,
                .right = right,
            } };

            left = pipeline_node;
        }

        return left;
    }

    /// Parse logical OR (||)
    fn parseLogicalOr(self: *Self) !*ASTNode {
        var left = try self.parseLogicalAnd();

        while (self.currentToken()) |token| {
            if (token.type != .OR) break;

            const op = token.value;
            self.advance();
            const right = try self.parseLogicalAnd();

            const binary_node = try self.allocator.create(ASTNode);
            binary_node.* = ASTNode{ .BINARY_OP = BinaryOpNode{
                .operator = op,
                .left = left,
                .right = right,
            } };

            left = binary_node;
        }

        return left;
    }

    /// Parse logical AND (&&)
    fn parseLogicalAnd(self: *Self) !*ASTNode {
        var left = try self.parseEquality();

        while (self.currentToken()) |token| {
            if (token.type != .AND) break;

            const op = token.value;
            self.advance();
            const right = try self.parseEquality();

            const binary_node = try self.allocator.create(ASTNode);
            binary_node.* = ASTNode{ .BINARY_OP = BinaryOpNode{
                .operator = op,
                .left = left,
                .right = right,
            } };

            left = binary_node;
        }

        return left;
    }

    /// Parse equality (==, !=)
    fn parseEquality(self: *Self) !*ASTNode {
        var left = try self.parseRelational();

        while (self.currentToken()) |token| {
            if (token.type != .EQ and token.type != .NE) break;

            const op = token.value;
            self.advance();
            const right = try self.parseRelational();

            const binary_node = try self.allocator.create(ASTNode);
            binary_node.* = ASTNode{ .BINARY_OP = BinaryOpNode{
                .operator = op,
                .left = left,
                .right = right,
            } };

            left = binary_node;
        }

        return left;
    }

    /// Parse relational (<, >, <=, >=)
    fn parseRelational(self: *Self) !*ASTNode {
        var left = try self.parseAdditive();

        while (self.currentToken()) |token| {
            if (token.type != .LT and token.type != .GT and
                token.type != .LE and token.type != .GE) break;

            const op = token.value;
            self.advance();
            const right = try self.parseAdditive();

            const binary_node = try self.allocator.create(ASTNode);
            binary_node.* = ASTNode{ .BINARY_OP = BinaryOpNode{
                .operator = op,
                .left = left,
                .right = right,
            } };

            left = binary_node;
        }

        return left;
    }

    /// Parse additive (+, -)
    fn parseAdditive(self: *Self) !*ASTNode {
        var left = try self.parseMultiplicative();

        while (self.currentToken()) |token| {
            if (token.type != .PLUS and token.type != .MINUS) break;

            const op = token.value;
            self.advance();
            const right = try self.parseMultiplicative();

            const binary_node = try self.allocator.create(ASTNode);
            binary_node.* = ASTNode{ .BINARY_OP = BinaryOpNode{
                .operator = op,
                .left = left,
                .right = right,
            } };

            left = binary_node;
        }

        return left;
    }

    /// Parse multiplicative (*, /, %)
    fn parseMultiplicative(self: *Self) !*ASTNode {
        var left = try self.parsePower();

        while (self.currentToken()) |token| {
            if (token.type != .MULTIPLY and token.type != .DIVIDE and token.type != .MODULO) break;

            const op = token.value;
            self.advance();
            const right = try self.parsePower();

            const binary_node = try self.allocator.create(ASTNode);
            binary_node.* = ASTNode{ .BINARY_OP = BinaryOpNode{
                .operator = op,
                .left = left,
                .right = right,
            } };

            left = binary_node;
        }

        return left;
    }

    /// Parse power (**)
    fn parsePower(self: *Self) !*ASTNode {
        var left = try self.parseUnary();

        if (self.currentToken()) |token| {
            if (token.type == .POWER) {
                const op = token.value;
                self.advance();
                const right = try self.parsePower(); // Right associative

                const binary_node = try self.allocator.create(ASTNode);
                binary_node.* = ASTNode{ .BINARY_OP = BinaryOpNode{
                    .operator = op,
                    .left = left,
                    .right = right,
                } };

                return binary_node;
            }
        }

        return left;
    }

    /// Parse unary (+, -, !)
    fn parseUnary(self: *Self) !*ASTNode {
        if (self.currentToken()) |token| {
            if (token.type == .MINUS or token.type == .PLUS or token.type == .NOT) {
                const op = token.value;
                self.advance();
                const operand = try self.parseUnary();

                const unary_node = try self.allocator.create(ASTNode);
                unary_node.* = ASTNode{ .UNARY_OP = UnaryOpNode{
                    .operator = op,
                    .operand = operand,
                } };

                return unary_node;
            }
        }

        return self.parsePrimary();
    }

    /// Parse primary expressions
    fn parsePrimary(self: *Self) !*ASTNode {
        const token = self.currentToken() orelse return error.UnexpectedEOF;

        switch (token.type) {
            .NUMBER => {
                self.advance();
                const value = std.fmt.parseFloat(f64, token.value) catch return error.InvalidNumber;

                const number_node = try self.allocator.create(ASTNode);
                number_node.* = ASTNode{ .NUMBER = NumberNode{ .value = value } };
                return number_node;
            },

            .LBRACKET => {
                return self.parseVector();
            },

            .LPAREN => {
                self.advance(); // consume (
                const expr = try self.parseExpression();
                _ = try self.expect(.RPAREN);
                return expr;
            },

            .IDENTIFIER => {
                const name = token.value;
                self.advance();

                // Check for function call
                if (self.currentToken()) |next_token| {
                    if (next_token.type == .LPAREN) {
                        return self.parseFunctionCall(name);
                    }

                    // Check for adverb
                    if (next_token.type == .DIVIDE or next_token.type == .SCAN or
                        next_token.type == .EACH or next_token.type == .EACH_PAIR)
                    {
                        const adverb = next_token.value;
                        self.advance(); // consume adverb
                        const operand = try self.parsePrimary();

                        const adverb_node = try self.allocator.create(ASTNode);
                        adverb_node.* = ASTNode{ .ADVERB = AdverbNode{
                            .function = name,
                            .adverb = adverb,
                            .operand = operand,
                        } };
                        return adverb_node;
                    }
                }

                // Regular identifier
                const id_node = try self.allocator.create(ASTNode);
                id_node.* = ASTNode{ .IDENTIFIER = IdentifierNode{ .name = name } };
                return id_node;
            },

            else => return error.UnexpectedToken,
        }
    }

    /// Parse vector literal [1, 2, 3]
    fn parseVector(self: *Self) !*ASTNode {
        _ = try self.expect(.LBRACKET);

        var elements = ArrayList(*ASTNode).init(self.allocator);

        // Handle empty vector
        if (self.currentToken()) |token| {
            if (token.type == .RBRACKET) {
                self.advance();
                const vector_node = try self.allocator.create(ASTNode);
                vector_node.* = ASTNode{ .VECTOR = VectorNode{ .elements = elements } };
                return vector_node;
            }
        }

        // Parse elements
        try elements.append(try self.parseExpression());

        while (self.currentToken()) |token| {
            if (token.type == .RBRACKET) break;

            _ = try self.expect(.COMMA);
            try elements.append(try self.parseExpression());
        }

        _ = try self.expect(.RBRACKET);

        const vector_node = try self.allocator.create(ASTNode);
        vector_node.* = ASTNode{ .VECTOR = VectorNode{ .elements = elements } };
        return vector_node;
    }

    /// Parse function call
    fn parseFunctionCall(self: *Self, name: []const u8) !*ASTNode {
        _ = try self.expect(.LPAREN);

        var args = ArrayList(*ASTNode).init(self.allocator);

        // Handle empty argument list
        if (self.currentToken()) |token| {
            if (token.type == .RPAREN) {
                self.advance();
                const func_node = try self.allocator.create(ASTNode);
                func_node.* = ASTNode{ .FUNCTION_CALL = FunctionCallNode{
                    .name = name,
                    .args = args,
                } };
                return func_node;
            }
        }

        // Parse arguments
        try args.append(try self.parseExpression());

        while (self.currentToken()) |token| {
            if (token.type == .RPAREN) break;

            _ = try self.expect(.COMMA);
            try args.append(try self.parseExpression());
        }

        _ = try self.expect(.RPAREN);

        const func_node = try self.allocator.create(ASTNode);
        func_node.* = ASTNode{ .FUNCTION_CALL = FunctionCallNode{
            .name = name,
            .args = args,
        } };
        return func_node;
    }
};

// Tests
test "Lexer basic tokenization" {
    const allocator = testing.allocator;

    var lexer = Lexer.init("1 + 2 * 3");
    var tokens = try lexer.tokenize(allocator);
    defer tokens.deinit();

    try testing.expect(tokens.items.len == 6); // 1, +, 2, *, 3, EOF
    try testing.expect(tokens.items[0].type == .NUMBER);
    try testing.expect(tokens.items[1].type == .PLUS);
    try testing.expect(tokens.items[2].type == .NUMBER);
    try testing.expect(tokens.items[3].type == .MULTIPLY);
    try testing.expect(tokens.items[4].type == .NUMBER);
    try testing.expect(tokens.items[5].type == .EOF);
}

test "Parser basic expression" {
    const allocator = testing.allocator;

    var lexer = Lexer.init("1 + 2");
    var tokens = try lexer.tokenize(allocator);
    defer tokens.deinit();

    var parser = Parser.init(allocator, tokens);
    var ast = try parser.parseExpression();
    defer {
        ast.deinit(allocator);
        allocator.destroy(ast);
    }

    try testing.expect(ast.* == .BINARY_OP);
    try testing.expect(std.mem.eql(u8, ast.BINARY_OP.operator, "+"));
}
