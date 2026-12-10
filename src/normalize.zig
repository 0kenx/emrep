const std = @import("std");
const mem = std.mem;

pub fn dashes(bytes: []u8) bool {
    const em = "\u{2014}";
    var offset: usize = 0;
    var changed = false;
    while (mem.findPos(u8, bytes, offset, em)) |i| {
        bytes[i + 2] = 0x93; // U+2013 has the same UTF-8 prefix.
        offset = i + em.len;
        changed = true;
    }
    return changed;
}

const Line = struct {
    text: []const u8,
    text_end: usize,
    end: usize,

    fn at(input: []const u8, start: usize) Line {
        const newline = mem.findScalarPos(u8, input, start, '\n') orelse
            return .{ .text = input[start..], .text_end = input.len, .end = input.len };
        const text_end = if (newline > start and input[newline - 1] == '\r') newline - 1 else newline;
        return .{ .text = input[start..text_end], .text_end = text_end, .end = newline + 1 };
    }
};

const Comment = struct {
    prefix: []const u8,
    body: []const u8,

    fn parse(line: []const u8) ?Comment {
        const text = mem.trimStart(u8, line, " \t");
        if (!mem.startsWith(u8, text, "// ")) return null;
        const start = line.len - text.len + 3;
        return .{ .prefix = line[0..start], .body = mem.trimEnd(u8, line[start..], " \t") };
    }

    fn rule(self: Comment) bool {
        return self.body.len > 0 and mem.allEqual(u8, self.body, '=');
    }
};

const bar = "\u{2500}";

fn leadingMarker(text: []const u8) usize {
    if (text.len == 0) return 0;
    if (text[0] == '=' or text[0] == '-') return 1;
    return if (mem.startsWith(u8, text, bar)) bar.len else 0;
}

fn inlineTitle(body: []const u8) ?[]const u8 {
    var start: usize = 0;
    var count: usize = 0;
    while (leadingMarker(body[start..]) != 0) : (count += 1) {
        start += leadingMarker(body[start..]);
    }
    if (count < 2) return null;

    var end = body.len;
    count = 0;
    while (end > start) : (count += 1) {
        if (body[end - 1] == '=' or body[end - 1] == '-') {
            end -= 1;
        } else if (mem.endsWith(u8, body[start..end], bar)) {
            end -= bar.len;
        } else break;
    }
    if (count < 2) return null;
    const title = mem.trim(u8, body[start..end], " \t");
    return if (title.len > 0) title else null;
}

const Block = struct { title: []const u8, last: Line };

fn heading(input: []const u8, first: Line, comment: Comment) ?Block {
    if (!comment.rule()) return .{ .title = inlineTitle(comment.body) orelse return null, .last = first };
    const middle = Line.at(input, first.end);
    const label = Comment.parse(middle.text) orelse return null;
    const last = Line.at(input, middle.end);
    const close = Comment.parse(last.text) orelse return null;
    if (!mem.eql(u8, label.prefix, comment.prefix) or !mem.eql(u8, close.prefix, comment.prefix) or !close.rule()) return null;
    const title = mem.trim(u8, label.body, " \t");
    if (title.len == 0 or label.rule()) return null;
    return .{ .title = title, .last = last };
}

/// Write to scratch only when a heading changes. Untouched spans are copied in bulk.
pub fn comments(input: []const u8, scratch: *std.ArrayList(u8), alloc: mem.Allocator) !bool {
    scratch.clearRetainingCapacity();
    if (mem.find(u8, input, "// ") == null) return false;
    const left = "======== ";
    const right = " ========";
    var pos: usize = 0;
    var copied: usize = 0;
    while (pos < input.len) {
        const start = pos;
        const first = Line.at(input, pos);
        pos = first.end;
        const comment = Comment.parse(first.text) orelse continue;
        const block = heading(input, first, comment) orelse continue;
        pos = block.last.end;
        const body = first.text[comment.prefix.len..];
        if (pos == first.end and body.len == left.len + block.title.len + right.len and
            mem.startsWith(u8, body, left) and mem.endsWith(u8, body, right)) continue;
        try scratch.appendSlice(alloc, input[copied .. start + comment.prefix.len]);
        try scratch.appendSlice(alloc, left);
        try scratch.appendSlice(alloc, block.title);
        try scratch.appendSlice(alloc, right);
        // Retain the closing line's terminator, including CRLF or a missing final LF.
        copied = block.last.text_end;
    }
    if (copied == 0) return false;
    try scratch.appendSlice(alloc, input[copied..]);
    return true;
}

test "indented blocks, mixed Unicode markers, CRLF and no final newline" {
    const alloc = std.testing.allocator;
    var out: std.ArrayList(u8) = .empty;
    defer out.deinit(alloc);
    const input = "\r\n  // ===\r\n  // Setup\r\n  // = \r\n// ─- Work ─=\t";
    const expected = "\r\n  // ======== Setup ========\r\n// ======== Work ========";
    try std.testing.expect(try comments(input, &out, alloc));
    try std.testing.expectEqualStrings(expected, out.items);
    try std.testing.expect(!try comments(expected, &out, alloc));
}

test "leave ordinary comments, standalone rules and mismatched blocks alone" {
    var out: std.ArrayList(u8) = .empty;
    defer out.deinit(std.testing.allocator);
    try std.testing.expect(!try comments("// =====\n  // title\n// =====\n/// -- docs --\n// -- one-sided\n", &out, std.testing.allocator));
}

test "only change UTF-8 em dashes" {
    var data = "\u{2014}-\u{2013}\u{2014}".*;
    try std.testing.expect(dashes(&data));
    try std.testing.expectEqualStrings("\u{2013}-\u{2013}\u{2013}", &data);
    try std.testing.expect(!dashes(&data));
}
