const std = @import("std");

pub fn build(b: *std.Build) void {
    const module = b.createModule(.{
        .root_source_file = b.path("src/main.zig"),
        .target = b.standardTargetOptions(.{}),
        .optimize = b.standardOptimizeOption(.{}),
    });
    const exe = b.addExecutable(.{ .name = "emrep", .root_module = module });
    b.installArtifact(exe);

    const tests = b.addRunArtifact(b.addTest(.{ .root_module = module }));
    b.step("test", "Check normalization rules").dependOn(&tests.step);
}
