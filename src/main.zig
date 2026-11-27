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
