const std = @import("std");
const sdl = @import("sdl3");

pub fn log_sdl_error(tag: []const u8) void {
    std.log.err("[SDL] {s} failed with: {s}", .{ tag, sdl.SDL_GetError() });
}
pub fn log_sdl(message: []const u8) void {
    std.log.info("[SDL] {s}", .{message});
}

pub fn scaleIntToFloat(num: u8) f32 {
    const u8_fl: f32 = @floatFromInt(num);
    return u8_fl / 255.0;
}

pub fn rgb_to_color(rgb: [3]u8) sdl.SDL_FColor {
    return .{
        .r = scaleIntToFloat(rgb[0]),
        .g = scaleIntToFloat(rgb[1]),
        .b = scaleIntToFloat(rgb[2]),
        .a = 1.0,
    };
}

pub const Display = struct {
    window: *sdl.SDL_Window,
    device: *sdl.SDL_GPUDevice,
    texture: *sdl.SDL_GPUTexture,
    transfer_buffer: *sdl.SDL_GPUTransferBuffer,
    width: u32,
    height: u32,

    //[:0]const u8 is a sentinel-terminated slice: it has both .ptr and .len
    //(the count of elements before the 0 terminator).
    //Coerces to [*:0]const u8, works with .len and slicing, and still accepts "hello" literals.
    //
    //[*:0]const u8 is just the pointer (no .len).
    //Good when passing straight into C APIs like SDL_CreateWindow(title, ...)
    //where you don't need the length in Zig.

    pub fn init(title: [*:0]const u8, width: u32, height: u32) !Display {
        std.log.info("display init called with: {s}, {d}, {d}", .{
            title,
            width,
            height,
        });

        // init sdl

        if (!sdl.SDL_Init(sdl.SDL_INIT_VIDEO | sdl.SDL_INIT_AUDIO)) {
            log_sdl_error("Init");
            return error.SDLInitFailed;
        }
        errdefer sdl.SDL_Quit();
        log_sdl("initialized");
        // create sdl window

        const window = sdl.SDL_CreateWindow(
            title,
            @intCast(width),
            @intCast(height),
            sdl.SDL_WINDOW_METAL | sdl.SDL_WINDOW_RESIZABLE,
        ) orelse {
            log_sdl_error("Window");
            return error.SDLWindowFailed;
        };
        errdefer sdl.SDL_DestroyWindow(window);
        log_sdl("window created");

        const device = sdl.SDL_CreateGPUDevice(
            sdl.SDL_GPU_SHADERFORMAT_MSL | sdl.SDL_GPU_SHADERFORMAT_SPIRV | sdl.SDL_GPU_SHADERFORMAT_DXIL,
            true,
            null,
        ) orelse {
            log_sdl_error("GPU Device");
            return error.SDLGPUFailed;
        };
        errdefer sdl.SDL_DestroyGPUDevice(device);
        log_sdl("device created");
        std.log.info("[SDL] device: {s}", .{sdl.SDL_GetGPUDeviceDriver(device)});

        if (!sdl.SDL_ClaimWindowForGPUDevice(device, window)) {
            log_sdl_error("Claim Window For Device");
            return error.SDL_ClaimWindowForGPUDevice;
        }
        errdefer sdl.SDL_ReleaseWindowFromGPUDevice(device, window);
        log_sdl("window claimed for device");

        const texture_info: sdl.SDL_GPUTextureCreateInfo = std.mem.zeroInit(sdl.SDL_GPUTextureCreateInfo, .{
            .type = sdl.SDL_GPU_TEXTURETYPE_2D,
            .format = sdl.SDL_GPU_TEXTUREFORMAT_R8G8B8A8_UNORM, // [4]u8
            .usage = sdl.SDL_GPU_TEXTUREUSAGE_SAMPLER, // required for texture to be blit source
            .width = width,
            .height = height,
            .layer_count_or_depth = 1,
            .num_levels = 1,
        });

        const texture = sdl.SDL_CreateGPUTexture(device, &texture_info) orelse {
            log_sdl_error("Create GPU Texture");
            return error.SDL_CreateGPUTexture;
        };
        errdefer sdl.SDL_ReleaseGPUTexture(device, texture);

        const buffer_info: sdl.SDL_GPUTransferBufferCreateInfo = .{
            .size = width * height * 4,
            .usage = sdl.SDL_GPU_TRANSFERBUFFERUSAGE_UPLOAD,
            .props = 0,
        };

        const transfer_buffer = sdl.SDL_CreateGPUTransferBuffer(device, &buffer_info) orelse {
            log_sdl_error("Create Transfer Buffer");
            return error.SDL_CreateTransferBuffer;
        };
        errdefer sdl.SDL_ReleaseGPUTransferBuffer(device, transfer_buffer);

        return .{
            .window = window,
            .device = device,
            .texture = texture,
            .transfer_buffer = transfer_buffer,
            .width = width,
            .height = height,
        };
    }

    pub fn deinit(self: *Display) void {
        log_sdl("starting deinit");
        // release
        sdl.SDL_ReleaseWindowFromGPUDevice(self.device, self.window);
        sdl.SDL_ReleaseGPUTransferBuffer(self.device, self.transfer_buffer);
        sdl.SDL_ReleaseGPUTexture(self.device, self.texture);
        // destroy d
        sdl.SDL_DestroyGPUDevice(self.device);
        // destroy w
        sdl.SDL_DestroyWindow(self.window);
        log_sdl("destruction complete");
        // quit
        return sdl.SDL_Quit();
    }

    pub fn present(self: *Display, pixels: []const [4]u8) !void {
        std.debug.assert(pixels.len == self.width * self.height);

        // 1. Unwrap ?*anyopaque -> *anyopaque
        const raw = sdl.SDL_MapGPUTransferBuffer(self.device, self.transfer_buffer, true) orelse {
            log_sdl_error("Map Transfer Buffer");
            return error.SDLMapFailed;
        };

        // 2. Cast *anyopaque -> many-item byte pointer ([*]u8)
        const dst: [*][4]u8 = @ptrCast(raw);
        @memcpy(dst[0..pixels.len], pixels);

        // unmap now,
        sdl.SDL_UnmapGPUTransferBuffer(self.device, self.transfer_buffer);

        const command_buffer = sdl.SDL_AcquireGPUCommandBuffer(self.device) orelse {
            log_sdl_error("Command Buffer Acquisition");
            return error.SDLCommandBufferFailed;
        };
        errdefer _ = sdl.SDL_CancelGPUCommandBuffer(command_buffer);

        const copy_pass = sdl.SDL_BeginGPUCopyPass(command_buffer) orelse {
            log_sdl_error("Copy Pass Error");
            return error.SDLGPUCopyPass;
        };

        const texture_source: sdl.SDL_GPUTextureTransferInfo = .{
            .transfer_buffer = self.transfer_buffer,
            .offset = 0,
            .pixels_per_row = self.width,
            .rows_per_layer = self.height,
        };

        const texture_destination: sdl.SDL_GPUTextureRegion = std.mem.zeroInit(sdl.SDL_GPUTextureRegion, .{
            .texture = self.texture,
            .w = self.width,
            .h = self.height,
            .d = 1,
        });

        sdl.SDL_UploadToGPUTexture(copy_pass, &texture_source, &texture_destination, true);
        sdl.SDL_EndGPUCopyPass(copy_pass);

        var swapchain_w: u32 = 0;
        var swapchain_h: u32 = 0;

        var swapchain_tex: ?*sdl.SDL_GPUTexture = null;
        if (!sdl.SDL_WaitAndAcquireGPUSwapchainTexture(
            command_buffer,
            self.window,
            &swapchain_tex,
            &swapchain_w,
            &swapchain_h,
        )) {
            log_sdl_error("Acquire Swapchain Texture");
            return error.SDLSwapchainFailed;
        }

        // Even when WaitAndAcquire... returns true, swapchain_tex can legitimately be null (e.g., while minimized or mid-resize). Only record a render pass when it's non-null.

        if (swapchain_tex) |tex| {
            const blit_info: sdl.SDL_GPUBlitInfo = std.mem.zeroInit(sdl.SDL_GPUBlitInfo, .{
                .source = .{
                    .texture = self.texture,
                    .w = self.width,
                    .h = self.height,
                },
                .destination = .{
                    .texture = tex,
                    .w = swapchain_w,
                    .h = swapchain_h,
                },
                .filter = sdl.SDL_GPU_FILTER_NEAREST,
                .load_op = sdl.SDL_GPU_LOADOP_DONT_CARE,
            });
            sdl.SDL_BlitGPUTexture(command_buffer, &blit_info);
        }

        _ = sdl.SDL_SubmitGPUCommandBuffer(command_buffer);
    }

    pub fn pollEvents(self: *Display) bool {
        _ = self;
        var event: sdl.SDL_Event = undefined;
        while (sdl.SDL_PollEvent(&event)) {
            switch (event.type) {
                sdl.SDL_EVENT_QUIT => return false,
                sdl.SDL_EVENT_KEY_DOWN, sdl.SDL_EVENT_KEY_UP => {
                    const key_event = event.key;
                    const key = key_event.key;
                    const pressed = key_event.down;
                    switch (key) {
                        sdl.SDLK_ESCAPE => {
                            if (!pressed) return false;
                        },
                        else => {},
                    }
                },
                else => {},
            }
        }
        return true;
    }

    // 1. step goes from 0..509 then wraps to 0
    // 2. step - 255 goes from -255..255
    // 3. @abs gives us the triangle, 255..0..255
    // 4. 255 - ... flips it
    fn triangleWave(frame: u64) u8 {
        const step: i16 = @intCast(frame % 510);
        return @intCast(255 - @abs(step - 255));
    }
};
