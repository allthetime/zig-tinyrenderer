const std = @import("std");

pub const Vec2 = [2]f32;
pub const Vec3 = [3]f32;
pub const Face = [3]usize;

pub const Model = struct {
    verts: []Vec3,
    faces: []Face,
    texs: []Vec2,
    norms: []Vec3,
};

const Tag = enum { v, f };

pub fn parse(arena: std.mem.Allocator, content: []const u8) !Model {
    var verts: std.ArrayList(Vec3) = .empty;
    var faces: std.ArrayList(Face) = .empty;

    var lines = std.mem.tokenizeAny(u8, content, "\r\n");

    while (lines.next()) |line| {
        std.log.info("{s}", .{line});
        var tokens = std.mem.tokenizeScalar(u8, line, ' ');
        const tag_str = tokens.next() orelse continue;
        const tag = std.meta.stringToEnum(Tag, tag_str) orelse continue;

        switch (tag) {
            .v => {
                const x = try std.fmt.parseFloat(f32, tokens.next() orelse return error.InvalidObject);
                const y = try std.fmt.parseFloat(f32, tokens.next() orelse return error.InvalidObject);
                const z = try std.fmt.parseFloat(f32, tokens.next() orelse return error.InvalidObject);
                try verts.append(arena, .{ x, y, z });
            },
            .f => {
                // initializes triangle face: 3 vert index array [3]usize
                var face: Face = undefined;
                // for the address of face, iterate over each slot/index | *idx is pointer to it
                for (&face) |*idx| {
                    const vert_spec = tokens.next() orelse return error.InvalidObject;
                    var parts = std.mem.splitScalar(u8, vert_spec, '/');
                    // get the vert index
                    const raw_idx = try std.fmt.parseInt(usize, parts.first(), 10);
                    // its 1-indexed so make it 0-indexed
                    idx.* = raw_idx - 1;
                }
                try faces.append(arena, face);
            },
        }
    }
    return std.mem.zeroInit(Model, .{
        .faces = faces.items,
        .verts = verts.items,
    });
}
