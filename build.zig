const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // Main executable (REPL)
    const exe = b.addExecutable(.{
        .name = "veclang",
        .target = target,
        .optimize = optimize,
    });
    exe.root_module.root_source_file = b.path("src/main.zig");
    b.installArtifact(exe);

    // Benchmark executable
    const benchmark_exe = b.addExecutable(.{
        .name = "veclang-benchmark",
        .target = target,
        .optimize = optimize,
    });
    benchmark_exe.root_module.root_source_file = b.path("tests/benchmark.zig");
    b.installArtifact(benchmark_exe);

    // Arrow/Parquet demo executable
    const arrow_demo_exe = b.addExecutable(.{
        .name = "arrow-parquet-demo",
        .target = target,
        .optimize = optimize,
    });
    arrow_demo_exe.root_module.root_source_file = b.path("examples/arrow_parquet_demo.zig");
    b.installArtifact(arrow_demo_exe);

    // Comprehensive demo executable
    const comprehensive_demo_exe = b.addExecutable(.{
        .name = "comprehensive-demo",
        .target = target,
        .optimize = optimize,
    });
    comprehensive_demo_exe.root_module.root_source_file = b.path("examples/comprehensive_demo.zig");
    b.installArtifact(comprehensive_demo_exe);

    // HFT example executable
    const hft_example_exe = b.addExecutable(.{
        .name = "hft-example",
        .target = target,
        .optimize = optimize,
    });
    hft_example_exe.root_module.root_source_file = b.path("examples/hft_trading_example.zig");
    b.installArtifact(hft_example_exe);

    // Shared library for Python bindings
    const lib = b.addSharedLibrary(.{
        .name = "veclang",
        .target = target,
        .optimize = optimize,
    });
    lib.root_module.root_source_file = b.path("bindings/python_bindings.zig");
    b.installArtifact(lib);

    // Run commands
    const run_cmd = b.addRunArtifact(exe);
    if (b.args) |args| {
        run_cmd.addArgs(args);
    }

    const run_benchmark = b.addRunArtifact(benchmark_exe);
    const run_arrow_demo = b.addRunArtifact(arrow_demo_exe);
    const run_comprehensive_demo = b.addRunArtifact(comprehensive_demo_exe);
    const run_hft_example = b.addRunArtifact(hft_example_exe);

    // Build steps
    const run_step = b.step("run", "Run the main app (REPL)");
    run_step.dependOn(&run_cmd.step);

    const benchmark_step = b.step("benchmark", "Run performance benchmarks");
    benchmark_step.dependOn(&run_benchmark.step);

    const arrow_demo_step = b.step("arrow-demo", "Run Arrow/Parquet integration demo");
    arrow_demo_step.dependOn(&run_arrow_demo.step);

    const comprehensive_demo_step = b.step("comprehensive-demo", "Run comprehensive feature demo");
    comprehensive_demo_step.dependOn(&run_comprehensive_demo.step);

    const hft_example_step = b.step("hft-example", "Run HFT trading example");
    hft_example_step.dependOn(&run_hft_example.step);

    // Tests
    const main_tests = b.addTest(.{
        .target = target,
        .optimize = optimize,
    });
    main_tests.root_module.root_source_file = b.path("src/veclang.zig");

    const vector_tests = b.addTest(.{
        .target = target,
        .optimize = optimize,
    });
    vector_tests.root_module.root_source_file = b.path("src/vector.zig");

    const arrow_tests = b.addTest(.{
        .target = target,
        .optimize = optimize,
    });
    arrow_tests.root_module.root_source_file = b.path("src/arrow.zig");

    const parquet_tests = b.addTest(.{
        .target = target,
        .optimize = optimize,
    });
    parquet_tests.root_module.root_source_file = b.path("src/parquet.zig");

    const verbs_tests = b.addTest(.{
        .target = target,
        .optimize = optimize,
    });
    verbs_tests.root_module.root_source_file = b.path("src/verbs.zig");

    const timeseries_tests = b.addTest(.{
        .target = target,
        .optimize = optimize,
    });
    timeseries_tests.root_module.root_source_file = b.path("src/timeseries.zig");

    // Test run artifacts
    const run_main_tests = b.addRunArtifact(main_tests);
    const run_vector_tests = b.addRunArtifact(vector_tests);
    const run_arrow_tests = b.addRunArtifact(arrow_tests);
    const run_parquet_tests = b.addRunArtifact(parquet_tests);
    const run_verbs_tests = b.addRunArtifact(verbs_tests);
    const run_timeseries_tests = b.addRunArtifact(timeseries_tests);

    // Test steps
    const test_step = b.step("test", "Run all tests");
    test_step.dependOn(&run_main_tests.step);
    test_step.dependOn(&run_vector_tests.step);
    test_step.dependOn(&run_arrow_tests.step);
    test_step.dependOn(&run_parquet_tests.step);
    test_step.dependOn(&run_verbs_tests.step);
    test_step.dependOn(&run_timeseries_tests.step);

    // Individual test steps
    const test_main_step = b.step("test-main", "Run main VecLang tests");
    test_main_step.dependOn(&run_main_tests.step);

    const test_vector_step = b.step("test-vector", "Run Vector tests");
    test_vector_step.dependOn(&run_vector_tests.step);

    const test_arrow_step = b.step("test-arrow", "Run Arrow tests");
    test_arrow_step.dependOn(&run_arrow_tests.step);

    const test_parquet_step = b.step("test-parquet", "Run Parquet tests");
    test_parquet_step.dependOn(&run_parquet_tests.step);

    const test_verbs_step = b.step("test-verbs", "Run Verbs tests");
    test_verbs_step.dependOn(&run_verbs_tests.step);

    const test_timeseries_step = b.step("test-timeseries", "Run TimeSeries tests");
    test_timeseries_step.dependOn(&run_timeseries_tests.step);

    // Format step
    const fmt_step = b.step("fmt", "Format source code");
    const fmt_cmd = b.addFmt(.{
        .paths = &[_][]const u8{ "src", "tests", "examples", "bindings" },
    });
    fmt_step.dependOn(&fmt_cmd.step);
}
