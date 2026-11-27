const std = @import("std");

const BLACK: [4]u8 = .{ 0, 0, 0, 255 };
const WHITE: [4]u8 = .{ 255, 255, 255, 255 };

pub const Canvas = struct {
    width: i32,
    height: i32,
    pixels: [][4]u8,

    pub fn init(allocator: std.mem.Allocator, width: i32, height: i32) !Canvas {
        const size = width * height;
        const pixels = try allocator.alloc([4]u8, @intCast(size));
        @memset(pixels, BLACK);
        return .{
            .height = height,
            .width = width,
            .pixels = pixels,
        };
    }

    pub fn deinit(self: *Canvas, allocator: std.mem.Allocator) void {
        allocator.free(self.pixels);
    }

    pub fn clear(self: *Canvas) void {
        @memset(self.pixels, BLACK);
    }

    pub fn set_pixel(self: *Canvas, coord: [2]i32, color: [4]u8) void {
        const x, const y = coord;
        if (x < 0 or x >= self.width or y < 0 or y >= self.height) return;

        // (h - 1 - y) flips origin to bottom-left; multiply by width + x for 1D index
        const arr_pos: usize = @intCast((self.height - 1 - y) * self.width + x);
        self.pixels[arr_pos] = color;
    }

    pub fn draw_line(self: *Canvas, a: [2]i32, b: [2]i32, color: [4]u8) void {
        var ax, var ay = a;
        var bx, var by = b;

        const steep: bool = @abs(bx - ax) < @abs(by - ay);

        if (steep) {
            std.mem.swap(i32, &ax, &ay);
            std.mem.swap(i32, &bx, &by);
        }

        if (ax > bx) {
            std.mem.swap(i32, &ax, &bx);
            std.mem.swap(i32, &ay, &by);
        }

        if (ax == bx) {
            self.set_pixel(if (steep) .{ ay, ax } else .{ ax, ay }, color);
            return;
        }

        const dx: f32 = @floatFromInt(bx - ax);
        const dy: f32 = @floatFromInt(by - ay);
        const ay_f: f32 = @floatFromInt(ay);

        var x: i32 = ax;
        while (x <= bx) : (x += 1) {
            const offset: f32 = @floatFromInt(x - ax);
            const t = offset / dx;
            const y: i32 = @round(ay_f + t * dy);
            self.set_pixel(if (steep) .{ y, x } else .{ x, y }, color);
        }
    }

    pub fn draw_triangle(self: *Canvas, a: [2]i32, b: [2]i32, c: [2]i32) void {
        const ax, const ay = a;
        const bx, const by = b;
        const cx, const cy = c;
        self.draw_line(
            .{ ax, ay },
            .{ bx, by },
            WHITE,
        );
        self.draw_line(
            .{ cx, cy },
            .{ bx, by },
            WHITE,
        );

        self.draw_line(
            .{ cx, cy },
            .{ ax, ay },
            WHITE,
        );
    }
};
