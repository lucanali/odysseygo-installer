# OdysseyGo Multi-Node Setup

This setup allows you to run 5 OdysseyGo nodes locally using a compiled binary, where each node generates its own keys and they all connect to each other as bootstrap nodes.

## Prerequisites

1. **Compiled Binary**: Place your compiled `odysseygo` binary in the `docker/build/` directory
2. **Docker & Docker Compose**: Ensure Docker and Docker Compose are installed
3. **jq**: Required for JSON processing (usually pre-installed in Docker images)

## Quick Start

1. **Place your binary**:
   ```bash
   cp /path/to/your/odysseygo docker/build/
   ```

2. **Start the multi-node setup**:
   ```bash
   cd docker
   chmod +x start-multi-node.sh
   ./start-multi-node.sh
   ```

3. **Check the status**:
   ```bash
   docker-compose -f docker-compose-multi-node.yml ps
   ```

## Architecture

The multi-node setup consists of:

- **5 OdysseyGo nodes** running on different ports
- **Shared key registry** (`shared/nodes.json`) containing all node information
- **Individual data directories** for each node
- **Automatic bootstrap configuration** where each node connects to all others

### Port Mapping

| Node | RPC Port | P2P Port | Container Name |
|------|----------|----------|----------------|
| 1    | 9650     | 9651     | odysseygo-node1 |
| 2    | 9652     | 9653     | odysseygo-node2 |
| 3    | 9654     | 9655     | odysseygo-node3 |
| 4    | 9656     | 9657     | odysseygo-node4 |
| 5    | 9658     | 9659     | odysseygo-node5 |

## How It Works

### 1. Key Generation Phase
- The `key-generator` service runs first
- Generates unique keys and certificates for each node
- Creates a shared registry (`shared/nodes.json`) with all node information

### 2. Node Startup Phase
- Each node reads its information from the shared registry
- Configures itself with the appropriate ports and keys
- Connects to all other nodes as bootstrap peers

### 3. Network Formation
- All 5 nodes form a peer-to-peer network
- Each node can discover and connect to others
- Consensus and block production begin

## Configuration

### Environment Variables

You can customize the setup using environment variables:

```bash
# Network configuration
export NETWORK=123456                    # Network ID
export RPC_ACCESS=private                # RPC access (public/private)
export STATE_SYNC=off                    # State sync (on/off)
export IP_MODE=dynamic                   # IP mode (dynamic/static)

# Logging
export LOG_LEVEL_NODE=info               # Node log level
export LOG_LEVEL_DCHAIN=info             # D-Chain log level

# Features
export INDEX_ENABLED=true                # Enable indexing
export ARCHIVAL_MODE=false               # Archival mode
export ADMIN_API=false                   # Admin API
export ETH_DEBUG_RPC=true                # ETH debug RPC
```

### Custom Genesis

The setup uses a default genesis file for network `123456`. To use a custom genesis:

1. Place your genesis file in each node's data directory
2. Update the `generate-keys.sh` script to use your genesis file

## Monitoring

### View Logs

```bash
# All nodes
docker-compose -f docker-compose-multi-node.yml logs -f

# Specific node
docker-compose -f docker-compose-multi-node.yml logs -f odysseygo-node1
```

### Check Node Status

```bash
# Check if nodes are healthy
docker-compose -f docker-compose-multi-node.yml ps

# View node registry
cat shared/nodes.json | jq
```

### Test RPC Endpoints

```bash
# Test Node 1 RPC
curl -X POST http://localhost:9650/ext/bc/D/rpc \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"eth_getBlockByNumber","params":["latest", true],"id":1}'

# Test Node 2 RPC
curl -X POST http://localhost:9652/ext/bc/D/rpc \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"eth_getBlockByNumber","params":["latest", true],"id":1}'
```

## Troubleshooting

### Common Issues

1. **Binary not found**:
   ```
   ERROR: Local binary not found at ./build/odysseygo
   ```
   Solution: Ensure your compiled binary is in `docker/build/odysseygo`

2. **Port conflicts**:
   ```
   bind: address already in use
   ```
   Solution: Check if ports 9650-9659 are already in use

3. **Key generation fails**:
   ```
   Failed to generate keys for Node X
   ```
   Solution: Check Docker logs for the key-generator service

4. **Nodes not connecting**:
   - Check that all nodes are running: `docker-compose ps`
   - Verify the node registry: `cat shared/nodes.json | jq`
   - Check individual node logs for connection errors

### Reset Everything

```bash
# Stop all services
docker-compose -f docker-compose-multi-node.yml down

# Remove all data
rm -rf shared/ logs/ data/

# Restart
./start-multi-node.sh
```

## Advanced Usage

### Custom Node Count

To run a different number of nodes:

1. Edit `generate-keys.sh` and change `NODES_COUNT=5`
2. Update `docker-compose-multi-node.yml` to add/remove node services
3. Adjust port mappings accordingly

### External Network Access

To allow external access to the nodes:

1. Change `RPC_ACCESS=public` in the environment variables
2. Update port mappings to bind to `0.0.0.0` instead of `127.0.0.1`
3. Configure firewall rules as needed

### Persistent Data

All node data is persisted in the `data/` directory. To preserve data across restarts:

```bash
# Stop services without removing volumes
docker-compose -f docker-compose-multi-node.yml stop

# Start services (data will be preserved)
docker-compose -f docker-compose-multi-node.yml start
```

## File Structure

```
docker/
├── build/
│   └── odysseygo                    # Your compiled binary
├── shared/
│   ├── nodes.json                   # Node registry
│   └── node1/                       # Node 1 data
│       ├── staking/
│       └── genesis_devnet.json
├── data/
│   ├── data1/                       # Node 1 persistent data
│   ├── data2/                       # Node 2 persistent data
│   └── ...
├── logs/
│   ├── node1/                       # Node 1 logs
│   ├── node2/                       # Node 2 logs
│   └── ...
├── docker-compose-multi-node.yml    # Multi-node compose file
├── generate-keys.sh                 # Key generation script
├── entrypoint-multi-node.sh         # Multi-node entrypoint
└── start-multi-node.sh              # Startup script
```
