# gfx

A Zig implementation of [tinyrenderer](https://github.com/ssloy/tinyrenderer).

Instead of writing frames out to image files (like `.tga` in tinyrenderer), this project includes an in-project SDL3 GPU renderer (`src/graphics.zig`) that uploads the CPU pixel buffer to a GPU texture and displays it live in a window.

## Requirements

- Zig `0.17.1`+ (might work with other versions, not sure)

## Build & Run

Generate the SDL3 bindings first (`src/sdl3_gen.zig` is gitignored; this step exists as a workaround so ZLS has type introspection for SDL3 on Zig 0.17):

```sh
zig build gen-sdl
```

Then build and run:

```sh
zig build run
```
