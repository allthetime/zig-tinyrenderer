const std = @import("std");
const Io = std.Io;

const gfx = @import("gfx");
const graphics = @import("graphics.zig");
const Canvas = @import("canvas.zig").Canvas;

pub fn main() !void {
    const width = 64;
    const height = 64;

    var display = try graphics.Display.init("gfx", width, height);
    defer display.deinit();

    const allocator = std.heap.page_allocator;

    var canvas = try Canvas.init(allocator, @intCast(width), @intCast(height));
    defer canvas.deinit(allocator);

    const ax, const ay = .{ 7, 3 };
    const bx, const by = .{ 12, 37 };
    const cx, const cy = .{ 62, 53 };

    var frame: u64 = 0;
    while (display.pollEvents()) : (frame +%= 1) {
        canvas.clear();
        canvas.draw_line(
            .{ ax, ay },
            .{ bx, by },
            .{ 255, 0, 0, 255 },
        );
        canvas.draw_line(
            .{ cx, cy },
            .{ bx, by },
            .{ 0, 255, 0, 255 },
        );

        canvas.draw_line(
            .{ cx, cy },
            .{ ax, ay },
            .{ 0, 0, 255, 255 },
        );
        canvas.draw_line(
            .{ ax, ay },
            .{ cx, cy },
            .{ 0, 255, 255, 255 },
        );
        try display.present(canvas.pixels);
    }
}

test "simple test" {
    const gpa = std.testing.allocator;
    var list: std.ArrayList(i32) = .empty;
    defer list.deinit(gpa); // Try commenting this out and see if zig detects the memory leak!
    try list.append(gpa, 42);
    try std.testing.expectEqual(@as(i32, 42), list.pop());
}

test "fuzz example" {
    try std.testing.fuzz({}, testOne, .{});
}

fn testOne(context: void, smith: *std.testing.Smith) !void {
    _ = context;
    // Try command `zig build test --fuzz -Doptimize=ReleaseFast` to see if it manages to fail this test case!

    const gpa = std.testing.allocator;
    var list: std.ArrayList(u8) = .empty;
    defer list.deinit(gpa);
    while (!smith.eos()) switch (smith.value(enum { add_data, dup_data })) {
        .add_data => {
            const slice = try list.addManyAsSlice(gpa, smith.value(u4));
            smith.bytes(slice);
        },
        .dup_data => {
            if (list.items.len == 0) continue;
            if (list.items.len > std.math.maxInt(u32)) return error.SkipZigTest;
            const len = smith.valueRangeAtMost(u32, 1, @min(32, list.items.len));
            const off = smith.valueRangeAtMost(u32, 0, @intCast(list.items.len - len));
            try list.appendSlice(gpa, list.items[off..][0..len]);
            try std.testing.expectEqualSlices(
                u8,
                list.items[off..][0..len],
                list.items[list.items.len - len ..],
            );
        },
    };
}
