const std = @import("std");
const normalize = @import("normalize.zig");
const Io = std.Io;
const mem = std.mem;

const usage =
    \\Usage: emrep [--check] [--dashes-only | --comments-only]
    \\       emrep --help | --version
    \\Normalize tracked files under the current directory. By default both passes run.
    \\--check lists pending changes without writing (exit 1 for drift, 2 for errors).
    \\
;

const Options = struct {
    check: bool = false,
    dashes: bool = true,
    comments: bool = true,
};

const dash_exts = std.StaticStringMap(void).initComptime(.{
    .{".c"},   .{".cpp"},   .{".h"},    .{".hpp"},   .{".cmake"}, .{".mk"},     .{".bzl"},
    .{".py"},  .{".ipynb"}, .{".js"},   .{".jsx"},   .{".ts"},    .{".svelte"}, .{".css"},
    .{".htm"}, .{".html"},  .{".htmx"}, .{".xhtml"}, .{".go"},    .{".java"},   .{".hs"},
    .{".fut"}, .{".sol"},   .{".move"}, .{".mo"},    .{".rs"},    .{".zig"},    .{".sh"},
    .{".tf"},  .{".lua"},   .{".yml"},  .{".json"},  .{".proto"}, .{".gql"},    .{".sql"},
    .{".txt"}, .{".md"},    .{".tla"},
});
const comment_exts = std.StaticStringMap(void).initComptime(.{
    .{".rs"}, .{".ts"}, .{".tsx"}, .{".js"}, .{".jsx"},
});

/// Open each component relative to its parent so a replaced directory cannot
/// redirect tracked paths through a working-tree symlink.
fn openParent(io: Io, path: []const u8) !Io.Dir {
    var dir = Io.Dir.cwd();
    var parts = mem.tokenizeScalar(u8, path, '/');
    while (parts.next()) |part| {
        const next = dir.openDir(io, part, .{ .follow_symlinks = false });
        if (dir.handle != Io.Dir.cwd().handle) dir.close(io);
        dir = try next;
    }
    return dir;
}

const Scanner = struct {
    alloc: mem.Allocator,
    io: Io,
    bytes: std.ArrayList(u8) = .empty,
    output: std.ArrayList(u8) = .empty,
    parent: ?[]const u8 = "",
    dir: Io.Dir = .cwd(),

    fn closeDir(s: *Scanner) void {
        if (s.dir.handle != Io.Dir.cwd().handle) s.dir.close(s.io);
        s.dir = .cwd();
        s.parent = null;
    }

    fn scan(s: *Scanner, path: []const u8, opts: Options) !bool {
        const name = std.fs.path.basename(path);
        const ext = name[mem.findScalarLast(u8, name, '.') orelse name.len ..];
        const dashes = opts.dashes and dash_exts.has(ext);
        const comments = opts.comments and comment_exts.has(ext);
        if (!dashes and !comments) return false;

        const parent = std.fs.path.dirname(path) orelse "";
        if (s.parent == null or !mem.eql(u8, s.parent.?, parent)) {
            s.closeDir();
            s.dir = try openParent(s.io, parent);
            s.parent = parent;
        }
        const stat = try s.dir.statFile(s.io, name, .{ .follow_symlinks = false });
        if (stat.kind != .file or stat.size == 0) return false;
        const file = try s.dir.openFile(s.io, name, .{ .follow_symlinks = false });
        defer file.close(s.io);
        try s.bytes.resize(s.alloc, std.math.cast(usize, stat.size) orelse return error.FileTooBig);
        if (try file.readPositionalAll(s.io, s.bytes.items, 0) != stat.size) return error.FileChangedDuringScan;

        const changed_dash = dashes and normalize.dashes(s.bytes.items);
        const changed_comment = comments and try normalize.comments(s.bytes.items, &s.output, s.alloc);
        if (!changed_dash and !changed_comment) return false;
        if (!opts.check) {
            var tmp = try s.dir.createFileAtomic(s.io, name, .{ .replace = true, .permissions = stat.permissions });
            defer tmp.deinit(s.io);
            try tmp.file.writeStreamingAll(s.io, if (changed_comment) s.output.items else s.bytes.items);
            try tmp.file.setPermissions(s.io, stat.permissions);
            const current = try s.dir.statFile(s.io, name, .{ .follow_symlinks = false });
            if (current.inode != stat.inode or current.ctime.nanoseconds != stat.ctime.nanoseconds) return error.FileChangedDuringScan;
            try tmp.replace(s.io);
        }
        return true;
    }
};

fn run(init: std.process.Init) !u8 {
    const alloc = init.gpa;
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    var opts: Options = .{};
    for (args[1..]) |arg| {
        if (mem.eql(u8, arg, "--check")) {
            opts.check = true;
        } else if (mem.eql(u8, arg, "--dashes-only") and opts.dashes) {
            opts.comments = false;
        } else if (mem.eql(u8, arg, "--comments-only") and opts.comments) {
            opts.dashes = false;
        } else if (mem.eql(u8, arg, "--version")) {
            try Io.File.stdout().writeStreamingAll(init.io, "emrep " ++ @import("build_options").version ++ "\n");
            return 0;
        } else if (mem.eql(u8, arg, "--help") or mem.eql(u8, arg, "-h")) {
            try Io.File.stdout().writeStreamingAll(init.io, usage);
            return 0;
        } else {
            std.debug.print("emrep: invalid argument {s}\n{s}", .{ arg, usage });
            return 2;
        }
    }

    const git = try std.process.run(alloc, init.io, .{ .argv = &.{
        "git",                                        "ls-files",                                                                       "--cached", "--deduplicate", "-z", "--", ".",
        ":(top,exclude)vendor/curve25519-dalek-4/**", ":(top,exclude)crates/sigid-server/assets/scalar/scalar-api-reference-1.65.1.js",
    } });
    defer alloc.free(git.stdout);
    defer alloc.free(git.stderr);
    if (!git.term.success()) {
        std.debug.print("emrep: git ls-files failed\n{s}", .{git.stderr});
        return 2;
    }

    var scanner: Scanner = .{ .alloc = alloc, .io = init.io };
    defer scanner.closeDir();
    defer scanner.bytes.deinit(alloc);
    defer scanner.output.deinit(alloc);
    var paths = mem.tokenizeScalar(u8, git.stdout, 0);
    var status: u8 = 0;
    while (paths.next()) |path| {
        const changed = scanner.scan(path, opts) catch |err| switch (err) {
            error.FileNotFound, error.NotDir, error.SymLinkLoop => continue,
            else => {
                std.debug.print("emrep: {s}: {s}\n", .{ path, @errorName(err) });
                status = 2;
                continue;
            },
        };
        if (changed and opts.check) {
            std.debug.print("{s}\n", .{path});
            status = @max(status, 1);
        }
    }
    return status;
}

pub fn main(init: std.process.Init) void {
    const status = run(init) catch |err| {
        std.debug.print("emrep: {s}\n", .{@errorName(err)});
        std.process.exit(2);
    };
    std.process.exit(status);
}

test {
    _ = normalize;
}
