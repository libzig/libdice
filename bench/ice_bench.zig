const std = @import("std");
const libdice = @import("libdice");

fn monotonicNs() u64 {
    const io = std.Io.Threaded.global_single_threaded.io();
    const ns = std.Io.Clock.awake.now(io).toNanoseconds();
    return if (ns > 0) @intCast(ns) else 0;
}

fn benchCandidatePriority(iterations: usize) !u64 {
    const start = monotonicNs();
    for (0..iterations) |i| {
        _ = libdice.candidate_compute_priority(
            .host,
            @intCast(i % 65536),
            1,
        );
    }
    return monotonicNs() -| start;
}

fn benchStunEncode(iterations: usize) !u64 {
    const txn_id: [12]u8 = @splat(0x42);

    const start = monotonicNs();
    for (0..iterations) |_| {
        var packet: [256]u8 = undefined;
        var builder = libdice.StunMessageBuilder.init(&packet, 0x0001, txn_id) catch unreachable;
        _ = builder.finish() catch unreachable;
    }
    return monotonicNs() -| start;
}

fn benchAgentStreamSetup(allocator: std.mem.Allocator, iterations: usize) !u64 {
    const start = monotonicNs();
    for (0..iterations) |_| {
        var agent = libdice.Agent.init(allocator);
        _ = try agent.add_stream(1);
        agent.deinit();
    }
    return monotonicNs() -| start;
}

pub fn main() !void {
    var gpa: std.heap.DebugAllocator(.{}) = .init;
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    std.debug.print("\n=== libdice benchmarks ===\n\n", .{});

    {
        const iters: usize = 100_000;
        const ns = try benchCandidatePriority(iters);
        const ops = @as(f64, @floatFromInt(iters)) / (@as(f64, @floatFromInt(ns)) / 1e9);
        std.debug.print("candidate priority  {d:.0}M ops/s\n", .{ops / 1e6});
    }

    {
        const iters: usize = 100_000;
        const ns = try benchStunEncode(iters);
        const ops = @as(f64, @floatFromInt(iters)) / (@as(f64, @floatFromInt(ns)) / 1e9);
        std.debug.print("stun bind encode    {d:.0}K ops/s\n", .{ops / 1e3});
    }

    {
        const iters: usize = 10_000;
        const ns = try benchAgentStreamSetup(allocator, iters);
        const ops = @as(f64, @floatFromInt(iters)) / (@as(f64, @floatFromInt(ns)) / 1e9);
        std.debug.print("agent+stream setup  {d:.0}K ops/s\n", .{ops / 1e3});
    }

    std.debug.print("\n", .{});
}

test "benchmark functions complete without error" {
    const allocator = std.testing.allocator;
    try std.testing.expect((try benchCandidatePriority(10)) > 0);
    try std.testing.expect((try benchStunEncode(10)) > 0);
    try std.testing.expect((try benchAgentStreamSetup(allocator, 10)) > 0);
}
