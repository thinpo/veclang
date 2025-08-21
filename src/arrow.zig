const std = @import("std");
const Vector = @import("vector.zig").Vector;
const Allocator = std.mem.Allocator;
const ArrayList = std.ArrayList;
const testing = std.testing;

/// Apache Arrow support for VecLang
/// Provides columnar data format integration and zero-copy operations
pub const Arrow = struct {
    /// Arrow data types
    pub const DataType = enum {
        null,
        boolean,
        int8,
        int16,
        int32,
        int64,
        uint8,
        uint16,
        uint32,
        uint64,
        float32,
        float64,
        string,
        binary,
        date32,
        date64,
        time32,
        time64,
        timestamp,
        decimal128,
        list,
        struct_,

        pub fn fromVectorType(vector_type: Vector.VectorType) DataType {
            return switch (vector_type) {
                .int64 => .int64,
                .float64 => .float64,
                .bool => .boolean,
            };
        }

        pub fn toVectorType(self: DataType) ?Vector.VectorType {
            return switch (self) {
                .int64 => .int64,
                .float64 => .float64,
                .boolean => .bool,
                else => null,
            };
        }

        pub fn sizeInBytes(self: DataType) usize {
            return switch (self) {
                .null => 0,
                .boolean, .int8, .uint8 => 1,
                .int16, .uint16 => 2,
                .int32, .uint32, .float32, .date32, .time32 => 4,
                .int64, .uint64, .float64, .date64, .time64, .timestamp => 8,
                .decimal128 => 16,
                .string, .binary, .list, .struct_ => 8, // pointer size
            };
        }
    };

    /// Arrow field metadata
    pub const Field = struct {
        name: []const u8,
        data_type: DataType,
        nullable: bool,
        metadata: ?std.StringHashMap([]const u8),

        pub fn init(allocator: Allocator, name: []const u8, data_type: DataType, nullable: bool) !Field {
            const owned_name = try allocator.dupe(u8, name);
            return Field{
                .name = owned_name,
                .data_type = data_type,
                .nullable = nullable,
                .metadata = null,
            };
        }

        pub fn deinit(self: *Field, allocator: Allocator) void {
            allocator.free(self.name);
            if (self.metadata) |*meta| {
                meta.deinit();
            }
        }
    };

    /// Arrow schema
    pub const Schema = struct {
        fields: ArrayList(Field),
        metadata: ?std.StringHashMap([]const u8),
        allocator: Allocator,

        pub fn init(allocator: Allocator) Schema {
            return Schema{
                .fields = ArrayList(Field).init(allocator),
                .metadata = null,
                .allocator = allocator,
            };
        }

        pub fn deinit(self: *Schema) void {
            for (self.fields.items) |*field| {
                field.deinit(self.allocator);
            }
            self.fields.deinit();
            if (self.metadata) |*meta| {
                meta.deinit();
            }
        }

        pub fn addField(self: *Schema, field: Field) !void {
            try self.fields.append(field);
        }

        pub fn getField(self: *const Schema, name: []const u8) ?*const Field {
            for (self.fields.items) |*field| {
                if (std.mem.eql(u8, field.name, name)) {
                    return field;
                }
            }
            return null;
        }

        pub fn numColumns(self: *const Schema) usize {
            return self.fields.items.len;
        }
    };

    /// Arrow buffer for storing array data
    pub const Buffer = struct {
        data: []u8,
        capacity: usize,
        allocator: Allocator,

        pub fn init(allocator: Allocator, size: usize) !Buffer {
            const data = try allocator.alloc(u8, size);
            return Buffer{
                .data = data,
                .capacity = size,
                .allocator = allocator,
            };
        }

        pub fn deinit(self: *Buffer) void {
            self.allocator.free(self.data);
        }

        pub fn resize(self: *Buffer, new_size: usize) !void {
            if (new_size > self.capacity) {
                self.data = try self.allocator.realloc(self.data, new_size);
                self.capacity = new_size;
            }
        }

        pub fn asSlice(self: *const Buffer, comptime T: type) []T {
            const byte_len = self.data.len;
            const item_len = byte_len / @sizeOf(T);
            return std.mem.bytesAsSlice(T, self.data[0 .. item_len * @sizeOf(T)]);
        }
    };

    /// Arrow array interface
    pub const Array = struct {
        data_type: DataType,
        length: usize,
        null_count: usize,
        offset: usize,
        buffers: ArrayList(Buffer),
        validity_bitmap: ?Buffer,
        allocator: Allocator,

        pub fn init(allocator: Allocator, data_type: DataType, length: usize) !Array {
            return Array{
                .data_type = data_type,
                .length = length,
                .null_count = 0,
                .offset = 0,
                .buffers = ArrayList(Buffer).init(allocator),
                .validity_bitmap = null,
                .allocator = allocator,
            };
        }

        pub fn deinit(self: *Array) void {
            for (self.buffers.items) |*buffer| {
                buffer.deinit();
            }
            self.buffers.deinit();
            if (self.validity_bitmap) |*bitmap| {
                bitmap.deinit();
            }
        }

        pub fn addBuffer(self: *Array, buffer: Buffer) !void {
            try self.buffers.append(buffer);
        }

        pub fn setValidityBitmap(self: *Array, bitmap: Buffer) void {
            self.validity_bitmap = bitmap;
        }

        pub fn isValid(self: *const Array, index: usize) bool {
            if (self.validity_bitmap == null) return true;
            if (index >= self.length) return false;

            const bitmap = &self.validity_bitmap.?;
            const byte_index = index / 8;
            const bit_index = @as(u3, @intCast(index % 8));

            if (byte_index >= bitmap.data.len) return false;

            const byte_val = bitmap.data[byte_index];
            return (byte_val & (@as(u8, 1) << bit_index)) != 0;
        }

        pub fn isNull(self: *const Array, index: usize) bool {
            return !self.isValid(index);
        }

        /// Get typed value at index (assumes primitive type)
        pub fn getValue(self: *const Array, comptime T: type, index: usize) ?T {
            if (index >= self.length or self.isNull(index)) {
                return null;
            }

            if (self.buffers.items.len == 0) return null;

            const data_buffer = &self.buffers.items[0];
            const typed_slice = data_buffer.asSlice(T);

            if (index >= typed_slice.len) return null;

            return typed_slice[index];
        }

        /// Set value at index
        pub fn setValue(self: *Array, comptime T: type, index: usize, value: T) !void {
            if (index >= self.length) return error.IndexOutOfBounds;
            if (self.buffers.items.len == 0) return error.NoDataBuffer;

            const data_buffer = &self.buffers.items[0];
            const typed_slice = data_buffer.asSlice(T);

            if (index >= typed_slice.len) return error.IndexOutOfBounds;

            typed_slice[index] = value;

            // Mark as valid in bitmap
            if (self.validity_bitmap) |*bitmap| {
                const byte_index = index / 8;
                const bit_index = @as(u3, @intCast(index % 8));

                if (byte_index < bitmap.data.len) {
                    bitmap.data[byte_index] |= (@as(u8, 1) << bit_index);
                }
            }
        }
    };

    /// Record batch - columnar data structure
    pub const RecordBatch = struct {
        schema: Schema,
        columns: ArrayList(Array),
        num_rows: usize,
        allocator: Allocator,

        pub fn init(allocator: Allocator, schema: Schema) RecordBatch {
            return RecordBatch{
                .schema = schema,
                .columns = ArrayList(Array).init(allocator),
                .num_rows = 0,
                .allocator = allocator,
            };
        }

        pub fn deinit(self: *RecordBatch) void {
            for (self.columns.items) |*column| {
                column.deinit();
            }
            self.columns.deinit();
        }

        pub fn addColumn(self: *RecordBatch, column: Array) !void {
            if (self.columns.items.len == 0) {
                self.num_rows = column.length;
            } else if (column.length != self.num_rows) {
                return error.ColumnLengthMismatch;
            }

            try self.columns.append(column);
        }

        pub fn getColumn(self: *const RecordBatch, index: usize) ?*const Array {
            if (index >= self.columns.items.len) return null;
            return &self.columns.items[index];
        }

        pub fn getColumnByName(self: *const RecordBatch, name: []const u8) ?*const Array {
            for (self.schema.fields.items, 0..) |field, i| {
                if (std.mem.eql(u8, field.name, name)) {
                    return self.getColumn(i);
                }
            }
            return null;
        }

        pub fn numColumns(self: *const RecordBatch) usize {
            return self.columns.items.len;
        }

        pub fn numRows(self: *const RecordBatch) usize {
            return self.num_rows;
        }
    };

    /// Table - collection of record batches with same schema
    pub const Table = struct {
        schema: Schema,
        batches: ArrayList(RecordBatch),
        allocator: Allocator,

        pub fn init(allocator: Allocator, schema: Schema) Table {
            return Table{
                .schema = schema,
                .batches = ArrayList(RecordBatch).init(allocator),
                .allocator = allocator,
            };
        }

        pub fn deinit(self: *Table) void {
            for (self.batches.items) |*batch| {
                batch.deinit();
            }
            self.batches.deinit();
        }

        pub fn addBatch(self: *Table, batch: RecordBatch) !void {
            // Validate schema compatibility
            if (batch.schema.fields.items.len != self.schema.fields.items.len) {
                return error.SchemaIncompatible;
            }

            try self.batches.append(batch);
        }

        pub fn numRows(self: *const Table) usize {
            var total: usize = 0;
            for (self.batches.items) |*batch| {
                total += batch.num_rows;
            }
            return total;
        }

        pub fn numColumns(self: *const Table) usize {
            return self.schema.fields.items.len;
        }

        /// Concatenate all batches into a single batch
        pub fn concatenate(self: *const Table) !RecordBatch {
            if (self.batches.items.len == 0) {
                return RecordBatch.init(self.allocator, self.schema);
            }

            if (self.batches.items.len == 1) {
                // Return copy of single batch
                return self.batches.items[0];
            }

            const total_rows = self.numRows();
            var result = RecordBatch.init(self.allocator, self.schema);

            // Concatenate each column
            for (0..self.numColumns()) |col_idx| {
                const field = &self.schema.fields.items[col_idx];
                var concatenated_array = try Array.init(self.allocator, field.data_type, total_rows);

                // Allocate data buffer
                const element_size = field.data_type.sizeInBytes();
                const data_buffer = try Buffer.init(self.allocator, total_rows * element_size);
                try concatenated_array.addBuffer(data_buffer);

                // Copy data from all batches
                var row_offset: usize = 0;
                for (self.batches.items) |*batch| {
                    const source_column = batch.getColumn(col_idx).?;

                    switch (field.data_type) {
                        .float64 => {
                            const dest_slice = concatenated_array.buffers.items[0].asSlice(f64);
                            const src_slice = source_column.buffers.items[0].asSlice(f64);

                            for (0..source_column.length) |i| {
                                dest_slice[row_offset + i] = src_slice[i];
                            }
                        },
                        .int64 => {
                            const dest_slice = concatenated_array.buffers.items[0].asSlice(i64);
                            const src_slice = source_column.buffers.items[0].asSlice(i64);

                            for (0..source_column.length) |i| {
                                dest_slice[row_offset + i] = src_slice[i];
                            }
                        },
                        .boolean => {
                            const dest_slice = concatenated_array.buffers.items[0].asSlice(bool);
                            const src_slice = source_column.buffers.items[0].asSlice(bool);

                            for (0..source_column.length) |i| {
                                dest_slice[row_offset + i] = src_slice[i];
                            }
                        },
                        else => return error.UnsupportedDataType,
                    }

                    row_offset += source_column.length;
                }

                try result.addColumn(concatenated_array);
            }

            return result;
        }
    };

    /// Conversion utilities
    pub const Convert = struct {
        /// Convert VecLang Vector to Arrow Array
        pub fn vectorToArray(allocator: Allocator, vector: Vector) !Array {
            const data_type = DataType.fromVectorType(vector.getType());
            var array = try Array.init(allocator, data_type, vector.len());

            // Create data buffer
            const element_size = data_type.sizeInBytes();
            var buffer = try Buffer.init(allocator, vector.len() * element_size);

            switch (vector.getType()) {
                .float64 => {
                    const typed_slice = buffer.asSlice(f64);
                    for (0..vector.len()) |i| {
                        typed_slice[i] = vector.getFloatAt(i);
                    }
                },
                .int64 => {
                    const typed_slice = buffer.asSlice(i64);
                    for (0..vector.len()) |i| {
                        typed_slice[i] = vector.getIntAt(i);
                    }
                },
                .bool => {
                    const typed_slice = buffer.asSlice(bool);
                    for (0..vector.len()) |i| {
                        typed_slice[i] = vector.getBoolAt(i);
                    }
                },
            }

            try array.addBuffer(buffer);
            return array;
        }

        /// Convert Arrow Array to VecLang Vector
        pub fn arrayToVector(allocator: Allocator, array: Array) !Vector {
            const vector_type = array.data_type.toVectorType() orelse return error.UnsupportedDataType;

            var vector = Vector.init(allocator, vector_type);

            switch (vector_type) {
                .float64 => {
                    try vector.data.float64.ensureCapacity(array.length);
                    for (0..array.length) |i| {
                        const value = array.getValue(f64, i) orelse 0.0;
                        try vector.data.float64.append(value);
                    }
                },
                .int64 => {
                    try vector.data.int64.ensureCapacity(array.length);
                    for (0..array.length) |i| {
                        const value = array.getValue(i64, i) orelse 0;
                        try vector.data.int64.append(value);
                    }
                },
                .bool => {
                    try vector.data.bool.ensureCapacity(array.length);
                    for (0..array.length) |i| {
                        const value = array.getValue(bool, i) orelse false;
                        try vector.data.bool.append(value);
                    }
                },
            }

            return vector;
        }

        /// Create Arrow Table from multiple VecLang Vectors
        pub fn vectorsToTable(allocator: Allocator, column_names: []const []const u8, vectors: []Vector) !Table {
            if (column_names.len != vectors.len) {
                return error.ColumnCountMismatch;
            }

            // Create schema
            var schema = Schema.init(allocator);
            for (column_names, vectors) |name, vector| {
                const data_type = DataType.fromVectorType(vector.getType());
                const field = try Field.init(allocator, name, data_type, false);
                try schema.addField(field);
            }

            var table = Table.init(allocator, schema);

            // Create single record batch
            var batch = RecordBatch.init(allocator, schema);

            for (vectors) |vector| {
                const array = try vectorToArray(allocator, vector);
                try batch.addColumn(array);
            }

            try table.addBatch(batch);
            return table;
        }

        /// Extract column from Table as VecLang Vector
        pub fn extractColumn(allocator: Allocator, table: Table, column_name: []const u8) !Vector {
            // Find column index
            var column_index: ?usize = null;
            for (table.schema.fields.items, 0..) |field, i| {
                if (std.mem.eql(u8, field.name, column_name)) {
                    column_index = i;
                    break;
                }
            }

            if (column_index == null) {
                return error.ColumnNotFound;
            }

            const col_idx = column_index.?;
            const field = &table.schema.fields.items[col_idx];
            const vector_type = field.data_type.toVectorType() orelse return error.UnsupportedDataType;

            var result = Vector.init(allocator, vector_type);

            // Concatenate data from all batches
            for (table.batches.items) |*batch| {
                const column = batch.getColumn(col_idx).?;

                switch (vector_type) {
                    .float64 => {
                        for (0..column.length) |i| {
                            const value = column.getValue(f64, i) orelse 0.0;
                            try result.data.float64.append(value);
                        }
                    },
                    .int64 => {
                        for (0..column.length) |i| {
                            const value = column.getValue(i64, i) orelse 0;
                            try result.data.int64.append(value);
                        }
                    },
                    .bool => {
                        for (0..column.length) |i| {
                            const value = column.getValue(bool, i) orelse false;
                            try result.data.bool.append(value);
                        }
                    },
                }
            }

            return result;
        }
    };

    /// Arrow memory pool for efficient allocation
    pub const MemoryPool = struct {
        allocator: Allocator,
        buffers: ArrayList(*Buffer),
        total_allocated: usize,

        pub fn init(allocator: Allocator) MemoryPool {
            return MemoryPool{
                .allocator = allocator,
                .buffers = ArrayList(*Buffer).init(allocator),
                .total_allocated = 0,
            };
        }

        pub fn deinit(self: *MemoryPool) void {
            for (self.buffers.items) |buffer| {
                buffer.deinit();
                self.allocator.destroy(buffer);
            }
            self.buffers.deinit();
        }

        pub fn allocateBuffer(self: *MemoryPool, size: usize) !*Buffer {
            const buffer = try self.allocator.create(Buffer);
            buffer.* = try Buffer.init(self.allocator, size);
            try self.buffers.append(buffer);
            self.total_allocated += size;
            return buffer;
        }

        pub fn getTotalAllocated(self: *const MemoryPool) usize {
            return self.total_allocated;
        }
    };
};

// Tests
test "Arrow Schema creation" {
    const allocator = testing.allocator;

    var schema = Arrow.Schema.init(allocator);
    defer schema.deinit();

    const field1 = try Arrow.Field.init(allocator, "id", .int64, false);
    const field2 = try Arrow.Field.init(allocator, "value", .float64, true);

    try schema.addField(field1);
    try schema.addField(field2);

    try testing.expect(schema.numColumns() == 2);

    const found_field = schema.getField("value");
    try testing.expect(found_field != null);
    try testing.expect(found_field.?.data_type == .float64);
}

test "Arrow Array operations" {
    const allocator = testing.allocator;

    var array = try Arrow.Array.init(allocator, .float64, 5);
    defer array.deinit();

    const buffer = try Arrow.Buffer.init(allocator, 5 * @sizeOf(f64));
    try array.addBuffer(buffer);

    try array.setValue(f64, 0, 1.5);
    try array.setValue(f64, 1, 2.5);
    try array.setValue(f64, 2, 3.5);

    try testing.expect(array.getValue(f64, 0).? == 1.5);
    try testing.expect(array.getValue(f64, 1).? == 2.5);
    try testing.expect(array.getValue(f64, 2).? == 3.5);
}

test "Vector to Arrow conversion" {
    const allocator = testing.allocator;

    var vector = try Vector.fromFloats(allocator, &[_]f64{ 1.0, 2.0, 3.0, 4.0, 5.0 });
    defer vector.deinit();

    var array = try Arrow.Convert.vectorToArray(allocator, vector);
    defer array.deinit();

    try testing.expect(array.length == 5);
    try testing.expect(array.data_type == .float64);
    try testing.expect(array.getValue(f64, 0).? == 1.0);
    try testing.expect(array.getValue(f64, 4).? == 5.0);
}

test "Arrow Table creation" {
    const allocator = testing.allocator;

    var id_vector = try Vector.fromInts(allocator, &[_]i64{ 1, 2, 3 });
    defer id_vector.deinit();

    var value_vector = try Vector.fromFloats(allocator, &[_]f64{ 1.5, 2.5, 3.5 });
    defer value_vector.deinit();

    const column_names = [_][]const u8{ "id", "value" };
    const vectors = [_]Vector{ id_vector, value_vector };

    var table = try Arrow.Convert.vectorsToTable(allocator, &column_names, &vectors);
    defer table.deinit();

    try testing.expect(table.numRows() == 3);
    try testing.expect(table.numColumns() == 2);

    const id_column = try Arrow.Convert.extractColumn(allocator, table, "id");
    defer id_column.deinit();

    try testing.expect(id_column.len() == 3);
    try testing.expect(id_column.getIntAt(0) == 1);
    try testing.expect(id_column.getIntAt(2) == 3);
}
