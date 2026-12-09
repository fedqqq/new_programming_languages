// Zig 0.13.x
const std = @import("std");

fn put16(header: *[44]u8, offset: usize, value: u16) void {
    std.mem.writeInt(u16, header[offset..][0..2], value, .little);
}
fn put32(header: *[44]u8, offset: usize, value: u32) void {
    std.mem.writeInt(u32, header[offset..][0..4], value, .little);
}

fn run() !void {
    const allocator = std.heap.page_allocator;
    const args = try std.process.argsAlloc(allocator);
    defer std.process.argsFree(allocator, args);
    if (args.len != 4) return error.Usage_input_pcm_output_wav_sample_rate;
    const rate = std.fmt.parseInt(u32, args[3], 10) catch return error.InvalidSampleRate;
    if (rate < 8000 or rate > 192000) return error.InvalidSampleRate;
    const cwd = std.fs.cwd();
    const input = try cwd.openFile(args[1], .{});
    defer input.close();
    const info = try input.stat();
    if (info.kind != .file or info.size > 100000000 or info.size % 2 != 0) return error.InvalidPCMSize;
    if (cwd.openFile(args[2], .{})) |existing| {
        defer existing.close();
        // Canonical paths also catch the ordinary input == output case.
        const a = try cwd.realpathAlloc(allocator, args[1]);
        defer allocator.free(a);
        const b = try cwd.realpathAlloc(allocator, args[2]);
        defer allocator.free(b);
        if (std.mem.eql(u8, a, b) or (try existing.stat()).inode == info.inode) return error.InputEqualsOutput;
    } else |err| {
        if (err != error.FileNotFound) return err;
    }
    const size: u32 = @intCast(info.size);
    var header = [_]u8{0} ** 44;
    @memcpy(header[0..4], "RIFF");
    put32(&header, 4, 36 + size);
    @memcpy(header[8..16], "WAVEfmt ");
    put32(&header, 16, 16);
    put16(&header, 20, 1);
    put16(&header, 22, 1);
    put32(&header, 24, rate);
    put32(&header, 28, rate * 2);
    put16(&header, 32, 2);
    put16(&header, 34, 16);
    @memcpy(header[36..40], "data");
    put32(&header, 40, size);
    const temporary = try std.fmt.allocPrint(allocator, "{s}.tmp-{x}", .{ args[2], std.crypto.random.int(u64) });
    defer allocator.free(temporary);
    defer cwd.deleteFile(temporary) catch {};
    {
        const output = try cwd.createFile(temporary, .{ .exclusive = true });
        defer output.close();
        try output.writeAll(&header);
        var buffer: [65536]u8 = undefined;
        var copied: u64 = 0;
        while (true) {
            const count = try input.read(&buffer);
            if (count == 0) break;
            copied += count;
            if (copied > size) return error.InputChanged;
            try output.writeAll(buffer[0..count]);
        }
        if (copied != size) return error.InputChanged;
        try output.sync();
    }
    try cwd.rename(temporary, args[2]);
    const seconds = @as(f64, @floatFromInt(size)) / (2.0 * @as(f64, @floatFromInt(rate)));
    try std.io.getStdOut().writer().print("{d} {d:.6}\n", .{ size / 2, seconds });
}

pub fn main() void {
    run() catch |err| {
        std.io.getStdErr().writer().print("Error: {s}\n", .{@errorName(err)}) catch {};
        std.process.exit(1);
    };
}
