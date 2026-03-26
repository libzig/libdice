# Interop Test Matrix

## TURN Server Compatibility

| Server | Version | UDP Relay | TCP Relay | ChannelData | Long-Term Auth | Status |
|--------|---------|-----------|-----------|-------------|----------------|--------|
| coturn | 4.6+    | tested    | tested    | tested      | tested         | PASS   |
| Pion TURN (Go) | latest | planned | planned | planned | planned | -      |
| eturnal (Erlang) | latest | planned | planned | planned | planned | -      |

## ICE Peer Compatibility

| Peer | Transport | Trickle ICE | Consent | Status |
|------|-----------|-------------|---------|--------|
| libdice (self) | UDP | tested | tested | PASS |
| libnice (C) | UDP | planned | planned | - |
| Pion ICE (Go) | UDP | planned | planned | - |
| Chrome WebRTC | UDP | planned | planned | - |
| Firefox WebRTC | UDP | planned | planned | - |

## Running Interop Tests

### coturn (current)

```bash
# Start coturn locally
make coturn-up
make coturn-wait

# Run integration tests
make integration-coturn

# Cleanup
make coturn-down
```

### Adding a new TURN server

1. Add a Docker Compose service in `docker/` (or use the CI service container)
2. Create `lib/integration/<server>_smoke_test.zig` following the coturn pattern
3. Wire into `build.zig` as a test target
4. Add the server to this matrix
5. Gate behind an environment variable: `LIBDICE_<SERVER>_HOST`

## Test Vectors

The `lib/integration/coturn_smoke_test.zig` exercises:
- STUN binding request/response
- TURN allocate with long-term credentials
- TURN nonce challenge retry
- Relay address allocation
- ChannelBind and ChannelData forwarding
- CreatePermission for peer addresses

These same vectors should be run against each TURN server in the matrix.
