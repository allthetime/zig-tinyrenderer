const std = @import("std");
const Io = std.Io;

const gfx = @import("gfx");
const graphics = @import("graphics.zig");
const Canvas = @import("canvas.zig").Canvas;
const obj = @import("obj_parse.zig");

// Maps normalized world coords [-1, 1] (span of 2) to pixels [0, size - 1]:
// +1.0 shifts to [0, 2], *0.5 normalizes to [0, 1], *(size - 1) scales to screen.
fn worldToScreen(v: [3]f32, width: i32, height: i32) [2]i32 {
    const w: f32 = @floatFromInt(width - 1);
    const h: f32 = @floatFromInt(height - 1);

    const sx: i32 = @intFromFloat(@round((v[0] + 1.0) * 0.5 * w));
    const sy: i32 = @intFromFloat(@round((v[1] + 1.0) * 0.5 * h));

    return .{ sx, sy };
}

pub fn main(init: std.process.Init) !void {
    const width = 666;
    const height = 666;

    const io = init.io;
    const gpa = init.arena;

    var display = try graphics.Display.init("gfx", width, height);
    defer display.deinit();

    const allocator = gpa.allocator();

    const obj_bytes = try std.Io.Dir.cwd().readFileAlloc(
        io,
        //"./tinyrenderer/obj/african_head/african_head.obj",
        "./tinyrenderer/obj/boggie/body.obj",
        allocator,
        .unlimited,
    );
    const model: obj.Model = try obj.parse(allocator, obj_bytes);

    var canvas = try Canvas.init(allocator, @intCast(width), @intCast(height));
    defer canvas.deinit(allocator);

    var frame: u64 = 0;
    while (display.pollEvents()) : (frame +%= 1) {
        canvas.clear();

        for (model.faces) |face| {
            canvas.draw_triangle(
                worldToScreen(model.verts[face[0]], width, height),
                worldToScreen(model.verts[face[1]], width, height),
                worldToScreen(model.verts[face[2]], width, height),
            );
        }

        try display.present(canvas.pixels);
    }
}
