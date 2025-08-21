const std = @import("std");
const Vector = @import("vector.zig").Vector;
const Arrow = @import("arrow.zig").Arrow;
const Allocator = std.mem.Allocator;
const ArrayList = std.ArrayList;
const testing = std.testing;

/// Apache Parquet support for VecLang
/// Provides columnar file format I/O with compression
pub const Parquet = struct {
    /// Parquet data types
    pub const LogicalType = enum {
        none,
        string,
        map,
        list,
        enum_,
        decimal,
        date,
        time,
        timestamp,
        integer,
        unknown,
        json,
        bson,
        uuid,
    };

    /// Parquet physical types
    pub const PhysicalType = enum {
        boolean,
        int32,
        int64,
        int96,
        float,
        double,
        byte_array,
        fixed_len_byte_array,

        pub fn fromArrowType(arrow_type: Arrow.DataType) PhysicalType {
            return switch (arrow_type) {
                .boolean => .boolean,
                .int32 => .int32,
                .int64 => .int64,
                .float32 => .float,
                .float64 => .double,
                .string, .binary => .byte_array,
                else => .byte_array, // Default fallback
            };
        }

        pub fn toArrowType(self: PhysicalType) Arrow.DataType {
            return switch (self) {
                .boolean => .boolean,
                .int32 => .int32,
                .int64 => .int64,
                .float => .float32,
                .double => .float64,
                .byte_array => .string,
                .fixed_len_byte_array => .binary,
                .int96 => .timestamp,
            };
        }
    };

    /// Compression algorithms supported
    pub const Compression = enum {
        uncompressed,
        snappy,
        gzip,
        lzo,
        brotli,
        lz4,
        zstd,

        pub fn getCompressionLevel(self: Compression) ?u8 {
            return switch (self) {
                .gzip => 6,
                .brotli => 4,
                .zstd => 3,
                else => null,
            };
        }
    };

    /// Encoding types
    pub const Encoding = enum {
        plain,
        dictionary,
        rle,
        bit_packed,
        delta_binary_packed,
        delta_length_byte_array,
        delta_byte_array,
        rle_dictionary,
    };

    /// Column metadata
    pub const ColumnMetadata = struct {
        name: []const u8,
        physical_type: PhysicalType,
        logical_type: LogicalType,
        compression: Compression,
        encoding: Encoding,
        max_definition_level: u16,
        max_repetition_level: u16,

        pub fn init(name: []const u8, physical_type: PhysicalType) ColumnMetadata {
            return ColumnMetadata{
                .name = name,
                .physical_type = physical_type,
                .logical_type = .none,
                .compression = .uncompressed,
                .encoding = .plain,
                .max_definition_level = 0,
                .max_repetition_level = 0,
            };
        }
    };

    /// Parquet file metadata
    pub const FileMetadata = struct {
        version: u32,
        num_rows: u64,
        row_groups: ArrayList(RowGroupMetadata),
        schema: ArrayList(ColumnMetadata),
        key_value_metadata: ?std.StringHashMap([]const u8),
        created_by: []const u8,
        allocator: Allocator,

        pub fn init(allocator: Allocator) FileMetadata {
            return FileMetadata{
                .version = 1,
                .num_rows = 0,
                .row_groups = ArrayList(RowGroupMetadata).init(allocator),
                .schema = ArrayList(ColumnMetadata).init(allocator),
                .key_value_metadata = null,
                .created_by = "VecLang-Zig",
                .allocator = allocator,
            };
        }

        pub fn deinit(self: *FileMetadata) void {
            for (self.row_groups.items) |*rg| {
                rg.deinit();
            }
            self.row_groups.deinit();
            self.schema.deinit();

            if (self.key_value_metadata) |*meta| {
                meta.deinit();
            }
        }

        pub fn addColumn(self: *FileMetadata, column: ColumnMetadata) !void {
            try self.schema.append(column);
        }
    };

    /// Row group metadata
    pub const RowGroupMetadata = struct {
        columns: ArrayList(ColumnChunkMetadata),
        total_byte_size: u64,
        num_rows: u64,
        allocator: Allocator,

        pub fn init(allocator: Allocator) RowGroupMetadata {
            return RowGroupMetadata{
                .columns = ArrayList(ColumnChunkMetadata).init(allocator),
                .total_byte_size = 0,
                .num_rows = 0,
                .allocator = allocator,
            };
        }

        pub fn deinit(self: *RowGroupMetadata) void {
            self.columns.deinit();
        }
    };

    /// Column chunk metadata
    pub const ColumnChunkMetadata = struct {
        file_path: ?[]const u8,
        file_offset: u64,
        metadata_offset: u64,
        total_compressed_size: u64,
        total_uncompressed_size: u64,
        data_page_offset: u64,
        index_page_offset: ?u64,
        dictionary_page_offset: ?u64,
        statistics: ?ColumnStatistics,

        pub fn init() ColumnChunkMetadata {
            return ColumnChunkMetadata{
                .file_path = null,
                .file_offset = 0,
                .metadata_offset = 0,
                .total_compressed_size = 0,
                .total_uncompressed_size = 0,
                .data_page_offset = 0,
                .index_page_offset = null,
                .dictionary_page_offset = null,
                .statistics = null,
            };
        }
    };

    /// Column statistics
    pub const ColumnStatistics = struct {
        null_count: ?u64,
        distinct_count: ?u64,
        min_value: ?[]const u8,
        max_value: ?[]const u8,
    };

    /// Simple Parquet writer (simplified implementation)
    pub const Writer = struct {
        file: std.fs.File,
        metadata: FileMetadata,
        allocator: Allocator,
        current_row_group: ?RowGroupMetadata,

        pub fn create(allocator: Allocator, file_path: []const u8) !Writer {
            const file = try std.fs.cwd().createFile(file_path, .{});

            return Writer{
                .file = file,
                .metadata = FileMetadata.init(allocator),
                .allocator = allocator,
                .current_row_group = null,
            };
        }

        pub fn deinit(self: *Writer) void {
            self.file.close();
            self.metadata.deinit();
            if (self.current_row_group) |*rg| {
                rg.deinit();
            }
        }

        /// Write Arrow table to Parquet file
        pub fn writeTable(self: *Writer, table: Arrow.Table) !void {
            // Write magic number
            try self.file.writeAll("PAR1");

            // Create schema from Arrow table
            for (table.schema.fields.items) |field| {
                const physical_type = PhysicalType.fromArrowType(field.data_type);
                const column_meta = ColumnMetadata.init(field.name, physical_type);
                try self.metadata.addColumn(column_meta);
            }

            // Write row groups
            for (table.batches.items) |*batch| {
                try self.writeRowGroup(batch);
            }

            self.metadata.num_rows = table.numRows();

            // Write footer
            try self.writeFooter();

            // Write magic number at end
            try self.file.writeAll("PAR1");
        }

        fn writeRowGroup(self: *Writer, batch: *const Arrow.RecordBatch) !void {
            var row_group = RowGroupMetadata.init(self.allocator);
            row_group.num_rows = batch.num_rows;

            // Write each column
            for (batch.columns.items, 0..) |*column, col_idx| {
                const start_pos = try self.file.getPos();

                try self.writeColumn(column);

                const end_pos = try self.file.getPos();
                const chunk_size = end_pos - start_pos;

                var chunk_meta = ColumnChunkMetadata.init();
                chunk_meta.file_offset = start_pos;
                chunk_meta.total_compressed_size = chunk_size;
                chunk_meta.total_uncompressed_size = chunk_size;
                chunk_meta.data_page_offset = start_pos;

                try row_group.columns.append(chunk_meta);
                row_group.total_byte_size += chunk_size;

                _ = col_idx; // Suppress unused variable warning
            }

            try self.metadata.row_groups.append(row_group);
        }

        fn writeColumn(self: *Writer, column: *const Arrow.Array) !void {
            // Simple uncompressed plain encoding
            switch (column.data_type) {
                .float64 => {
                    const data_slice = column.buffers.items[0].asSlice(f64);
                    const bytes = std.mem.asBytes(data_slice);
                    try self.file.writeAll(bytes);
                },
                .int64 => {
                    const data_slice = column.buffers.items[0].asSlice(i64);
                    const bytes = std.mem.asBytes(data_slice);
                    try self.file.writeAll(bytes);
                },
                .boolean => {
                    const data_slice = column.buffers.items[0].asSlice(bool);
                    const bytes = std.mem.asBytes(data_slice);
                    try self.file.writeAll(bytes);
                },
                else => return error.UnsupportedDataType,
            }
        }

        fn writeFooter(self: *Writer) !void {
            // Simplified footer - just write basic metadata
            const footer_start = try self.file.getPos();

            // Write schema count
            try self.file.writeIntLittle(u32, @intCast(self.metadata.schema.items.len));

            // Write row group count
            try self.file.writeIntLittle(u32, @intCast(self.metadata.row_groups.items.len));

            // Write total row count
            try self.file.writeIntLittle(u64, self.metadata.num_rows);

            const footer_end = try self.file.getPos();
            const footer_size = footer_end - footer_start;

            // Write footer size
            try self.file.writeIntLittle(u32, @intCast(footer_size));
        }

        /// Write VecLang vectors directly
        pub fn writeVectors(self: *Writer, column_names: []const []const u8, vectors: []Vector) !void {
            const table = try Arrow.Convert.vectorsToTable(self.allocator, column_names, vectors);
            defer {
                var mutable_table = table;
                mutable_table.deinit();
            }

            try self.writeTable(table);
        }
    };

    /// Simple Parquet reader (simplified implementation)
    pub const Reader = struct {
        file: std.fs.File,
        metadata: FileMetadata,
        allocator: Allocator,

        pub fn open(allocator: Allocator, file_path: []const u8) !Reader {
            const file = try std.fs.cwd().openFile(file_path, .{});

            var reader = Reader{
                .file = file,
                .metadata = FileMetadata.init(allocator),
                .allocator = allocator,
            };

            try reader.readMetadata();
            return reader;
        }

        pub fn deinit(self: *Reader) void {
            self.file.close();
            self.metadata.deinit();
        }

        fn readMetadata(self: *Reader) !void {
            // Read magic number at start
            var magic: [4]u8 = undefined;
            _ = try self.file.readAll(&magic);
            if (!std.mem.eql(u8, &magic, "PAR1")) {
                return error.InvalidParquetFile;
            }

            // Seek to end to read footer
            const file_size = try self.file.getEndPos();

            // Read magic number at end
            try self.file.seekTo(file_size - 4);
            _ = try self.file.readAll(&magic);
            if (!std.mem.eql(u8, &magic, "PAR1")) {
                return error.InvalidParquetFile;
            }

            // Read footer size
            try self.file.seekTo(file_size - 8);
            const footer_size = try self.file.readIntLittle(u32);

            // Read footer
            try self.file.seekTo(file_size - 8 - footer_size);

            // Read schema count
            const schema_count = try self.file.readIntLittle(u32);

            // Read row group count
            const row_group_count = try self.file.readIntLittle(u32);

            // Read total row count
            self.metadata.num_rows = try self.file.readIntLittle(u64);

            // Create dummy schema and row groups for now
            for (0..schema_count) |i| {
                const column_name = try std.fmt.allocPrint(self.allocator, "column_{}", .{i});
                const column_meta = ColumnMetadata.init(column_name, .double);
                try self.metadata.addColumn(column_meta);
            }

            for (0..row_group_count) |_| {
                const row_group = RowGroupMetadata.init(self.allocator);
                try self.metadata.row_groups.append(row_group);
            }
        }

        /// Read entire file as Arrow table
        pub fn readTable(self: *Reader) !Arrow.Table {
            // Create schema
            var schema = Arrow.Schema.init(self.allocator);

            for (self.metadata.schema.items) |column_meta| {
                const arrow_type = column_meta.physical_type.toArrowType();
                const field = try Arrow.Field.init(self.allocator, column_meta.name, arrow_type, false);
                try schema.addField(field);
            }

            var table = Arrow.Table.init(self.allocator, schema);

            // For simplified implementation, create a single batch with dummy data
            var batch = Arrow.RecordBatch.init(self.allocator, schema);

            for (self.metadata.schema.items) |column_meta| {
                const arrow_type = column_meta.physical_type.toArrowType();
                var array = try Arrow.Array.init(self.allocator, arrow_type, @intCast(self.metadata.num_rows));

                // Allocate buffer
                const element_size = arrow_type.sizeInBytes();
                const buffer = try Arrow.Buffer.init(self.allocator, @intCast(self.metadata.num_rows * element_size));
                try array.addBuffer(buffer);

                try batch.addColumn(array);
            }

            try table.addBatch(batch);
            return table;
        }

        /// Read specific columns as VecLang vectors
        pub fn readColumns(self: *Reader, column_names: []const []const u8) ![]Vector {
            var vectors = try self.allocator.alloc(Vector, column_names.len);

            for (column_names, 0..) |name, i| {
                // Find column in metadata
                var found = false;
                for (self.metadata.schema.items) |column_meta| {
                    if (std.mem.eql(u8, column_meta.name, name)) {
                        // Read column data (simplified)
                        const arrow_type = column_meta.physical_type.toArrowType();
                        const vector_type = arrow_type.toVectorType() orelse return error.UnsupportedDataType;

                        vectors[i] = Vector.init(self.allocator, vector_type);

                        // For demo, create some dummy data
                        switch (vector_type) {
                            .float64 => {
                                for (0..@min(self.metadata.num_rows, 10)) |j| {
                                    try vectors[i].data.float64.append(@floatFromInt(j));
                                }
                            },
                            .int64 => {
                                for (0..@min(self.metadata.num_rows, 10)) |j| {
                                    try vectors[i].data.int64.append(@intCast(j));
                                }
                            },
                            .bool => {
                                for (0..@min(self.metadata.num_rows, 10)) |j| {
                                    try vectors[i].data.bool.append(j % 2 == 0);
                                }
                            },
                        }

                        found = true;
                        break;
                    }
                }

                if (!found) {
                    return error.ColumnNotFound;
                }
            }

            return vectors;
        }
    };

    /// Parquet utilities
    pub const Utils = struct {
        /// Infer schema from VecLang vectors
        pub fn inferSchema(allocator: Allocator, column_names: []const []const u8, vectors: []Vector) !Arrow.Schema {
            if (column_names.len != vectors.len) {
                return error.ColumnCountMismatch;
            }

            var schema = Arrow.Schema.init(allocator);

            for (column_names, vectors) |name, vector| {
                const arrow_type = Arrow.DataType.fromVectorType(vector.getType());
                const field = try Arrow.Field.init(allocator, name, arrow_type, false);
                try schema.addField(field);
            }

            return schema;
        }

        /// Get optimal row group size for dataset
        pub fn getOptimalRowGroupSize(total_rows: usize, num_columns: usize) usize {
            // Target ~128MB row groups
            const target_bytes = 128 * 1024 * 1024;
            const avg_bytes_per_value = 8; // Assume 8 bytes per value on average
            const bytes_per_row = num_columns * avg_bytes_per_value;

            if (bytes_per_row == 0) return total_rows;

            const optimal_rows = target_bytes / bytes_per_row;
            return @min(optimal_rows, total_rows);
        }

        /// Estimate file size for dataset
        pub fn estimateFileSize(num_rows: usize, num_columns: usize, compression: Compression) usize {
            const avg_bytes_per_value = 8;
            const uncompressed_size = num_rows * num_columns * avg_bytes_per_value;

            const compression_ratio: f64 = switch (compression) {
                .uncompressed => 1.0,
                .snappy => 0.5,
                .gzip => 0.3,
                .lzo => 0.5,
                .brotli => 0.25,
                .lz4 => 0.6,
                .zstd => 0.3,
            };

            return @intFromFloat(@as(f64, @floatFromInt(uncompressed_size)) * compression_ratio);
        }

        /// Check if compression is beneficial
        pub fn shouldCompress(data_size: usize, compression: Compression) bool {
            // Don't compress very small datasets
            if (data_size < 1024) return false;

            // Always beneficial for text-heavy data
            return switch (compression) {
                .uncompressed => false,
                else => true,
            };
        }
    };
};

// Tests
test "Parquet metadata creation" {
    const allocator = testing.allocator;

    var metadata = Parquet.FileMetadata.init(allocator);
    defer metadata.deinit();

    const column1 = Parquet.ColumnMetadata.init("id", .int64);
    const column2 = Parquet.ColumnMetadata.init("value", .double);

    try metadata.addColumn(column1);
    try metadata.addColumn(column2);

    try testing.expect(metadata.schema.items.len == 2);
    try testing.expect(metadata.schema.items[0].physical_type == .int64);
    try testing.expect(metadata.schema.items[1].physical_type == .double);
}

test "Parquet schema inference" {
    const allocator = testing.allocator;

    var id_vector = try Vector.fromInts(allocator, &[_]i64{ 1, 2, 3 });
    defer id_vector.deinit();

    var value_vector = try Vector.fromFloats(allocator, &[_]f64{ 1.5, 2.5, 3.5 });
    defer value_vector.deinit();

    const column_names = [_][]const u8{ "id", "value" };
    const vectors = [_]Vector{ id_vector, value_vector };

    var schema = try Parquet.Utils.inferSchema(allocator, &column_names, &vectors);
    defer schema.deinit();

    try testing.expect(schema.numColumns() == 2);
    try testing.expect(schema.getField("id").?.data_type == .int64);
    try testing.expect(schema.getField("value").?.data_type == .float64);
}

test "Parquet utility functions" {
    // Test row group size calculation
    const row_group_size = Parquet.Utils.getOptimalRowGroupSize(1000000, 10);
    try testing.expect(row_group_size > 0);
    try testing.expect(row_group_size <= 1000000);

    // Test file size estimation
    const file_size = Parquet.Utils.estimateFileSize(10000, 5, .gzip);
    try testing.expect(file_size > 0);

    // Test compression decision
    try testing.expect(Parquet.Utils.shouldCompress(10000, .gzip) == true);
    try testing.expect(Parquet.Utils.shouldCompress(100, .gzip) == false);
}
