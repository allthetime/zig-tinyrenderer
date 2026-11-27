const std = @import("std");
const translate_c = @import("translate_c");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const mod = b.addModule("gfx", .{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
    });

    const app_mod = b.createModule(.{
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{ .name = "gfx", .module = mod },
        },
    });

    const exe = b.addExecutable(.{ .name = "gfx", .root_module = app_mod });

    const sdl_zig_dep = b.dependency("sdl", .{
        .target = target,
        .optimize = optimize,
    });
    const sdl_lib = sdl_zig_dep.artifact("SDL3");
    app_mod.linkLibrary(sdl_lib);

    const translate_c_dep = b.dependency("translate_c", .{});
    const translator: translate_c.Translator = .init(translate_c_dep, .{
        .c_source_file = b.path("headers/sdl3.h"),
        .target = target,
        .optimize = optimize,
    });
    translator.linkLibrary(sdl_lib);

    // big shitty workaround for zig 17 zls lack of introspection
    // must run `zig build gen-sdl`

    const update_sdl = b.addUpdateSourceFiles();
    update_sdl.addCopyFileToSource(translator.output_file, "src/sdl3_gen.zig");
    const gen_sdl_step = b.step("gen-sdl", "Write translated SDL3 bindings to src/sdl3_gen.zig");
    gen_sdl_step.dependOn(&update_sdl.step);

    const sdl_mod = b.createModule(.{
        .root_source_file = b.path("src/sdl3_gen.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
        .imports = &.{
            .{ .name = "helpers", .module = translate_c_dep.module("helpers") },
            .{ .name = "c_builtins", .module = translate_c_dep.module("c_builtins") },
        },
    });
    sdl_mod.linkLibrary(sdl_lib);

    app_mod.addImport("sdl3", sdl_mod);

    // end big shitty

    b.installArtifact(exe);

    const run_step = b.step("run", "Run the app");

    const run_cmd = b.addRunArtifact(exe);
    run_step.dependOn(&run_cmd.step);

    run_cmd.step.dependOn(b.getInstallStep());

    run_cmd.addPassthruArgs();

    const mod_tests = b.addTest(.{
        .root_module = mod,
    });

    const run_mod_tests = b.addRunArtifact(mod_tests);

    const exe_tests = b.addTest(.{
        .root_module = exe.root_module,
    });

    const run_exe_tests = b.addRunArtifact(exe_tests);
    const test_step = b.step("test", "Run tests");
    test_step.dependOn(&run_mod_tests.step);
    test_step.dependOn(&run_exe_tests.step);
}
