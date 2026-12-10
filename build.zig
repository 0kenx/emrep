const std = @import("std");

pub fn build(b: *std.Build) void {
    const module = b.createModule(.{
        .root_source_file = b.path("src/main.zig"),
        .target = b.standardTargetOptions(.{}),
        .optimize = b.standardOptimizeOption(.{}),
    });
    const options = b.addOptions();
    options.addOption([]const u8, "version", std.mem.trimEnd(u8, @embedFile("VERSION"), "\r\n"));
    module.addOptions("build_options", options);

    const exe = b.addExecutable(.{ .name = "emrep", .root_module = module });
    b.installArtifact(exe);
    b.installFile("LICENSE", "share/licenses/emrep/LICENSE");
    b.installFile("README.md", "share/doc/emrep/README.md");
    b.installFile("CHANGELOG.md", "share/doc/emrep/CHANGELOG.md");
    b.installFile("docs/emrep.1", "share/man/man1/emrep.1");

    const tests = b.addRunArtifact(b.addTest(.{ .root_module = module }));
    b.step("test", "Check normalization rules").dependOn(&tests.step);
}
