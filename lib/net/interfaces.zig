const std = @import("std");
const builtin = @import("builtin");
const discovery = @import("../core/discovery.zig");

pub const DiscoverLocalOptions = struct {
    exclude_loopback: bool = true,
    exclude_overlays: bool = true,
    exclude_link_local: bool = true,
};

const SIOCGIFCONF: u32 = 0x8912;

const IfReq = extern struct {
    name: [16]u8,
    addr: std.posix.sockaddr,
    _pad: [8]u8,
};

const IfConf = extern struct {
    len: i32,
    _pad: i32 = 0,
    buf: [*]u8,
};

pub fn isOverlayOrVirtualInterface(name: []const u8) bool {
    const prefixes = [_][]const u8{
        "lo",        "netbird",  "tailscale", "wt",
        "knot",      "vine",     "zt",        "wg",
        "docker",    "veth",     "virbr",     "br-",
        "cni",       "flannel",  "podman",    "tun",
        "tap",       "skynet",   "tph",       "uph",
        "cali",      "kube",
    };
    for (prefixes) |p| {
        if (std.mem.startsWith(u8, name, p)) return true;
    }
    return false;
}

pub fn isLinkLocalV4(ip: [4]u8) bool {
    return ip[0] == 169 and ip[1] == 254;
}

pub fn isLoopbackV4(ip: [4]u8) bool {
    return ip[0] == 127;
}

// Enumerate local IPv4 host interfaces for ICE candidate gathering via Linux SIOCGIFCONF.
pub fn discover_local_interfaces(
    allocator: std.mem.Allocator,
    port: u16,
    options: DiscoverLocalOptions,
) ![]discovery.InterfaceAddress {
    var out: std.ArrayList(discovery.InterfaceAddress) = .empty;
    errdefer out.deinit(allocator);

    if (builtin.os.tag != .linux) return out.toOwnedSlice(allocator);

    const linux = std.os.linux;
    const sock_rc = linux.socket(std.posix.AF.INET, std.posix.SOCK.DGRAM | std.posix.SOCK.CLOEXEC, 0);
    if (linux.errno(sock_rc) != .SUCCESS) return out.toOwnedSlice(allocator);
    const fd: std.posix.fd_t = @intCast(sock_rc);
    defer _ = linux.close(fd);

    var reqs: [64]IfReq = undefined;
    var ifc = IfConf{
        .len = @intCast(@sizeOf(@TypeOf(reqs))),
        .buf = @ptrCast(&reqs),
    };
    const irc = linux.ioctl(fd, SIOCGIFCONF, @intFromPtr(&ifc));
    if (linux.errno(irc) != .SUCCESS or ifc.len <= 0) return out.toOwnedSlice(allocator);

    const count: usize = @min(@as(usize, @intCast(ifc.len)) / @sizeOf(IfReq), reqs.len);
    for (reqs[0..count]) |req| {
        if (req.addr.family != std.posix.AF.INET) continue;
        const name = std.mem.sliceTo(&req.name, 0);
        if (options.exclude_overlays and isOverlayOrVirtualInterface(name)) continue;

        const sin: *const std.posix.sockaddr.in = @ptrCast(@alignCast(&req.addr));
        const ip_bytes: [4]u8 = @bitCast(sin.addr);
        if (options.exclude_loopback and isLoopbackV4(ip_bytes)) continue;
        if (options.exclude_link_local and isLinkLocalV4(ip_bytes)) continue;
        if (ip_bytes[0] == 0 and ip_bytes[1] == 0 and ip_bytes[2] == 0 and ip_bytes[3] == 0) continue;

        var dup = false;
        for (out.items) |existing| {
            switch (existing.address) {
                .ipv4 => |v4| if (std.mem.eql(u8, &v4.ip, &ip_bytes)) {
                    dup = true;
                    break;
                },
                .ipv6 => {},
            }
        }
        if (dup) continue;

        const pref: u16 = if (out.items.len < 65000) @intCast(65535 - out.items.len) else 100;
        try out.append(allocator, .{
            .address = .{ .ipv4 = .{ .ip = ip_bytes, .port = port } },
            .transport = .udp,
            .local_preference = pref,
        });
    }
    return out.toOwnedSlice(allocator);
}

test "overlay filter excludes virtual and overlay interfaces" {
    try std.testing.expect(isOverlayOrVirtualInterface("netbird0"));
    try std.testing.expect(isOverlayOrVirtualInterface("tailscale0"));
    try std.testing.expect(isOverlayOrVirtualInterface("knot0"));
    try std.testing.expect(isOverlayOrVirtualInterface("ztmjffowwq"));
    try std.testing.expect(isOverlayOrVirtualInterface("veth-tor"));
    try std.testing.expect(!isOverlayOrVirtualInterface("enp7s0"));
    try std.testing.expect(!isOverlayOrVirtualInterface("wlan0"));
    try std.testing.expect(!isOverlayOrVirtualInterface("eth0"));
}

test "discover_local_interfaces runs cleanly on linux" {
    const ifaces = try discover_local_interfaces(std.testing.allocator, 7443, .{});
    defer std.testing.allocator.free(ifaces);
    for (ifaces) |iface| {
        switch (iface.address) {
            .ipv4 => |v4| {
                try std.testing.expect(!isLoopbackV4(v4.ip));
                try std.testing.expectEqual(@as(u16, 7443), v4.port);
            },
            .ipv6 => {},
        }
    }
}
