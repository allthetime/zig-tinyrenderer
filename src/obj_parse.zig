const std = @import("std");

pub const Vec3 = [3]f32;
pub const Face = [3]usize;

pub const Model = struct {
    verts: []Vec3,
    faces: []Face,
};

pub fn parse(arena: std.mem.Allocator, content: []const u8) !Model {
    //var verts: std.ArrayList(Vec3) = .empty;
    //var faces: std.ArrayList(Face) = .empty;

    _ = arena;

    var lines = std.mem.tokenizeAny(u8, content, "\r\n");

    while (lines.next()) |line| {
        std.log.info("{s}", .{line});
    }

    return std.mem.zeroInit(Model, .{});
}
