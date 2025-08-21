const std = @import("std");
const veclang = @import("../src/veclang.zig");
const Vector = @import("../src/vector.zig").Vector;
const Arrow = @import("../src/arrow.zig").Arrow;
const Parquet = @import("../src/parquet.zig").Parquet;
const print = std.debug.print;

/// Comprehensive demonstration of VecLang's Arrow and Parquet integration
/// Shows columnar data processing, zero-copy operations, and file I/O
pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    print("🏹 VecLang Arrow & Parquet Integration Demo\n");
    print("===========================================\n\n");

    try demonstrateArrowArrays(allocator);
    try demonstrateArrowTables(allocator);
    try demonstrateParquetIO(allocator);
    try demonstrateDataPipeline(allocator);
    try demonstratePerformanceFeatures(allocator);

    print("\n🎉 Arrow/Parquet Demo Complete!\n");
    print("================================\n");
    print("VecLang now supports:\n");
    print("  ✅ Apache Arrow in-memory format\n");
    print("  ✅ Apache Parquet file format\n");
    print("  ✅ Zero-copy data operations\n");
    print("  ✅ Schema inference and validation\n");
    print("  ✅ Columnar data processing\n");
    print("  ✅ Compression and optimization\n");
    print("  ✅ Batch processing for large datasets\n");
}

fn demonstrateArrowArrays(allocator: std.mem.Allocator) !void {
    print("🔢 Arrow Arrays Demo\n");
    print("====================\n");

    // Create VecLang vectors
    var prices = try Vector.fromFloats(allocator, &[_]f64{ 100.5, 102.3, 98.7, 105.2, 103.8 });
    defer prices.deinit();

    var volumes = try Vector.fromInts(allocator, &[_]i64{ 1000, 1500, 800, 2000, 1200 });
    defer volumes.deinit();

    print("Original VecLang vectors:\n");
    print("Prices: ");
    prices.print();
    print("Volumes: ");
    volumes.print();

    // Convert to Arrow arrays
    var price_array = try Arrow.Convert.vectorToArray(allocator, prices);
    defer price_array.deinit();

    var volume_array = try Arrow.Convert.vectorToArray(allocator, volumes);
    defer volume_array.deinit();

    print("\nArrow arrays created:\n");
    print("Price array - Type: {s}, Length: {}, Null count: {}\n", .{ @tagName(price_array.data_type), price_array.length, price_array.null_count });
    print("Volume array - Type: {s}, Length: {}, Null count: {}\n", .{ @tagName(volume_array.data_type), volume_array.length, volume_array.null_count });

    // Access individual values
    print("\nAccessing array values:\n");
    for (0..price_array.length) |i| {
        const price = price_array.getValue(f64, i) orelse 0.0;
        const volume = volume_array.getValue(i64, i) orelse 0;
        print("Row {}: Price={d:.2f}, Volume={}\n", .{ i, price, volume });
    }

    // Convert back to VecLang vectors
    var prices_restored = try Arrow.Convert.arrayToVector(allocator, price_array);
    defer prices_restored.deinit();

    var volumes_restored = try Arrow.Convert.arrayToVector(allocator, volume_array);
    defer volumes_restored.deinit();

    print("\nRestored VecLang vectors:\n");
    print("Prices: ");
    prices_restored.print();
    print("Volumes: ");
    volumes_restored.print();

    print("\n");
}

fn demonstrateArrowTables(allocator: std.mem.Allocator) !void {
    print("📊 Arrow Tables Demo\n");
    print("====================\n");

    // Create sample financial data
    var timestamps = try Vector.fromInts(allocator, &[_]i64{ 1640995200, 1640995260, 1640995320, 1640995380, 1640995440 });
    defer timestamps.deinit();

    var prices = try Vector.fromFloats(allocator, &[_]f64{ 150.25, 151.30, 150.80, 152.15, 151.95 });
    defer prices.deinit();

    var volumes = try Vector.fromInts(allocator, &[_]i64{ 5000, 7500, 3200, 9800, 6400 });
    defer volumes.deinit();

    // Create Arrow table
    const column_names = [_][]const u8{ "timestamp", "price", "volume" };
    const vectors = [_]Vector{ timestamps, prices, volumes };

    var table = try Arrow.Convert.vectorsToTable(allocator, &column_names, &vectors);
    defer table.deinit();

    print("Created Arrow table:\n");
    print("Rows: {}, Columns: {}\n", .{ table.numRows(), table.numColumns() });

    // Print schema
    print("\nSchema:\n");
    for (table.schema.fields.items) |field| {
        print("  {s}: {s}\n", .{ field.name, @tagName(field.data_type) });
    }

    // Access columns by name
    const price_column = table.getColumnByName("price");
    if (price_column) |col| {
        print("\nPrice column data:\n");
        for (0..col.length) |i| {
            const value = col.getValue(f64, i) orelse 0.0;
            print("  Row {}: {d:.2f}\n", .{ i, value });
        }
    }

    // Extract column as VecLang vector
    var extracted_prices = try Arrow.Convert.extractColumn(allocator, table, "price");
    defer extracted_prices.deinit();

    print("\nExtracted prices as VecLang vector: ");
    extracted_prices.print();

    print("\n");
}

fn demonstrateParquetIO(allocator: std.mem.Allocator) !void {
    print("💾 Parquet File I/O Demo\n");
    print("=========================\n");

    // Create sample dataset
    var ids = try Vector.fromInts(allocator, &[_]i64{ 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 });
    defer ids.deinit();

    var values = try Vector.fromFloats(allocator, &[_]f64{ 10.5, 20.3, 15.7, 25.2, 18.8, 30.1, 22.4, 28.9, 19.6, 24.7 });
    defer values.deinit();

    var flags = try Vector.fromBools(allocator, &[_]bool{ true, false, true, true, false, true, false, true, false, true });
    defer flags.deinit();

    print("Sample dataset:\n");
    print("IDs: ");
    ids.print();
    print("Values: ");
    values.print();
    print("Flags: ");
    flags.print();

    // Write to Parquet file
    const output_file = "sample_data.parquet";

    var writer = try Parquet.Writer.create(allocator, output_file);
    defer writer.deinit();

    const column_names = [_][]const u8{ "id", "value", "flag" };
    const vectors = [_]Vector{ ids, values, flags };

    try writer.writeVectors(&column_names, &vectors);
    print("\n✅ Data written to '{s}'\n", .{output_file});

    // Read back from Parquet file
    var reader = try Parquet.Reader.open(allocator, output_file);
    defer reader.deinit();

    print("\n📖 Reading metadata:\n");
    print("Total rows: {}\n", .{reader.metadata.num_rows});
    print("Columns: {}\n", .{reader.metadata.schema.items.len});

    for (reader.metadata.schema.items) |column| {
        print("  {s}: {s}\n", .{ column.name, @tagName(column.physical_type) });
    }

    // Read specific columns
    const read_columns = [_][]const u8{ "id", "value" };
    const loaded_vectors = try reader.readColumns(&read_columns);
    defer {
        for (loaded_vectors) |*vec| {
            vec.deinit();
        }
        allocator.free(loaded_vectors);
    }

    print("\n📊 Loaded data:\n");
    for (read_columns, loaded_vectors) |name, vector| {
        print("{s}: ", .{name});
        vector.print();
    }

    // Clean up test file
    std.fs.cwd().deleteFile(output_file) catch {};

    print("\n");
}

fn demonstrateDataPipeline(allocator: std.mem.Allocator) !void {
    print("🔄 Data Pipeline Demo\n");
    print("=====================\n");

    // Simulate a data processing pipeline
    print("Step 1: Generate sample time series data\n");

    // Generate time series data
    var timestamps = std.ArrayList(i64).init(allocator);
    defer timestamps.deinit();
    var prices = std.ArrayList(f64).init(allocator);
    defer prices.deinit();
    var volumes = std.ArrayList(i64).init(allocator);
    defer volumes.deinit();

    // Generate 100 data points
    var rng = std.rand.DefaultPrng.init(@bitCast(std.time.timestamp()));
    const random = rng.random();

    var base_price: f64 = 100.0;
    var base_time: i64 = 1640995200; // Start timestamp

    for (0..100) |i| {
        try timestamps.append(base_time + @as(i64, @intCast(i)) * 60); // 1 minute intervals

        // Random walk for price
        const price_change = (random.float(f64) - 0.5) * 2.0; // -1 to +1
        base_price += price_change;
        try prices.append(@max(50.0, base_price)); // Floor at $50

        // Random volume
        const volume = 1000 + random.intRangeAtMost(i64, 0, 9000);
        try volumes.append(volume);
    }

    var timestamp_vec = try Vector.fromInts(allocator, timestamps.items);
    defer timestamp_vec.deinit();
    var price_vec = try Vector.fromFloats(allocator, prices.items);
    defer price_vec.deinit();
    var volume_vec = try Vector.fromInts(allocator, volumes.items);
    defer volume_vec.deinit();

    print("Generated {} time series points\n", .{price_vec.len()});

    print("\nStep 2: Create Arrow table and analyze\n");

    // Create Arrow table
    const column_names = [_][]const u8{ "timestamp", "price", "volume" };
    const vectors = [_]Vector{ timestamp_vec, price_vec, volume_vec };

    var table = try Arrow.Convert.vectorsToTable(allocator, &column_names, &vectors);
    defer table.deinit();

    // Calculate some statistics
    var price_sum = try price_vec.sum();
    defer price_sum.deinit();
    var price_max = try price_vec.max();
    defer price_max.deinit();
    var price_min = try price_vec.min();
    defer price_min.deinit();

    const avg_price = price_sum.toScalarFloat().? / @as(f64, @floatFromInt(price_vec.len()));
    const max_price = price_max.toScalarFloat().?;
    const min_price = price_min.toScalarFloat().?;

    print("Price statistics:\n");
    print("  Average: ${d:.2f}\n", .{avg_price});
    print("  Maximum: ${d:.2f}\n", .{max_price});
    print("  Minimum: ${d:.2f}\n", .{min_price});
    print("  Range: ${d:.2f}\n", .{max_price - min_price});

    print("\nStep 3: Save processed data to Parquet\n");

    // Save to Parquet
    const pipeline_output = "pipeline_output.parquet";

    var writer = try Parquet.Writer.create(allocator, pipeline_output);
    defer writer.deinit();

    try writer.writeVectors(&column_names, &vectors);
    print("✅ Pipeline output saved to '{s}'\n", .{pipeline_output});

    // Estimate file size
    const estimated_size = Parquet.Utils.estimateFileSize(100, 3, .snappy);
    print("Estimated compressed size: {} bytes\n", .{estimated_size});

    // Clean up
    std.fs.cwd().deleteFile(pipeline_output) catch {};

    print("\n");
}

fn demonstratePerformanceFeatures(allocator: std.mem.Allocator) !void {
    print("⚡ Performance Features Demo\n");
    print("============================\n");

    // Create large dataset for performance testing
    const dataset_size = 10000;
    print("Creating dataset with {} rows\n", .{dataset_size});

    var large_data = try allocator.alloc(f64, dataset_size);
    defer allocator.free(large_data);

    // Fill with sample data
    for (0..dataset_size) |i| {
        large_data[i] = @as(f64, @floatFromInt(i)) * 0.1 + 100.0;
    }

    var large_vector = try Vector.fromFloats(allocator, large_data);
    defer large_vector.deinit();

    print("Created vector with {} elements\n", .{large_vector.len()});

    // Convert to Arrow array (demonstrates zero-copy potential)
    print("\nTesting Arrow conversion performance...\n");

    const start_time = std.time.nanoTimestamp();

    var arrow_array = try Arrow.Convert.vectorToArray(allocator, large_vector);
    defer arrow_array.deinit();

    const conversion_time = std.time.nanoTimestamp() - start_time;
    print("Vector → Arrow conversion: {}ns ({d:.2f}ms)\n", .{ conversion_time, @as(f64, @floatFromInt(conversion_time)) / 1_000_000.0 });

    // Test memory usage
    var memory_pool = Arrow.MemoryPool.init(allocator);
    defer memory_pool.deinit();

    const buffer = try memory_pool.allocateBuffer(dataset_size * @sizeOf(f64));
    print("Allocated buffer: {} bytes\n", .{buffer.data.len});
    print("Total pool allocation: {} bytes\n", .{memory_pool.getTotalAllocated()});

    // Test optimal row group sizing
    const optimal_row_group = Parquet.Utils.getOptimalRowGroupSize(dataset_size, 5);
    print("\nOptimal row group size for {}×5 dataset: {} rows\n", .{ dataset_size, optimal_row_group });

    // Test compression recommendations
    const small_size = 100;
    const large_size = 100000;

    print("Compression recommendations:\n");
    print("  Small dataset ({}): {}\n", .{ small_size, Parquet.Utils.shouldCompress(small_size, .gzip) });
    print("  Large dataset ({}): {}\n", .{ large_size, Parquet.Utils.shouldCompress(large_size, .gzip) });

    // Estimate file sizes with different compression
    print("\nFile size estimates for {} rows, 5 columns:\n", .{dataset_size});
    const compressions = [_]Parquet.Compression{ .uncompressed, .snappy, .gzip, .zstd };

    for (compressions) |compression| {
        const size = Parquet.Utils.estimateFileSize(dataset_size, 5, compression);
        print("  {s}: {} bytes ({d:.1f} KB)\n", .{ @tagName(compression), size, @as(f64, @floatFromInt(size)) / 1024.0 });
    }

    print("\n");
}

// Utility function to create test data
fn createTestFinancialData(allocator: std.mem.Allocator, num_rows: usize) !struct {
    timestamps: Vector,
    prices: Vector,
    volumes: Vector,
    symbols: [][]const u8,
} {
    var timestamps = try allocator.alloc(i64, num_rows);
    defer allocator.free(timestamps);
    var prices = try allocator.alloc(f64, num_rows);
    defer allocator.free(prices);
    var volumes = try allocator.alloc(i64, num_rows);
    defer allocator.free(volumes);

    var rng = std.rand.DefaultPrng.init(@bitCast(std.time.timestamp()));
    const random = rng.random();

    const base_time: i64 = 1640995200;
    var base_price: f64 = 100.0;

    for (0..num_rows) |i| {
        timestamps[i] = base_time + @as(i64, @intCast(i)) * 60;

        base_price += (random.float(f64) - 0.5) * 2.0;
        prices[i] = @max(50.0, base_price);

        volumes[i] = 1000 + random.intRangeAtMost(i64, 0, 9000);
    }

    const symbols = [_][]const u8{ "AAPL", "GOOGL", "MSFT", "TSLA", "AMZN" };

    return .{
        .timestamps = try Vector.fromInts(allocator, timestamps),
        .prices = try Vector.fromFloats(allocator, prices),
        .volumes = try Vector.fromInts(allocator, volumes),
        .symbols = &symbols,
    };
}
