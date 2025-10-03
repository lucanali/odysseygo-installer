# OdysseyGo Multi-Node Quick Start

This guide shows you how to run 5 OdysseyGo nodes locally using your compiled binary, where each node generates its own keys and they all connect to each other.

## Prerequisites

1. **Compiled Binary**: Place your `odysseygo` binary in `docker/build/`
2. **Docker & Docker Compose**: Installed and running

## Quick Start (3 steps)

### 1. Prepare Your Binary
```bash
# Place your compiled odysseygo binary
cp /path/to/your/odysseygo docker/build/
```

### 2. Start Multi-Node Setup
```bash
cd docker
./start-multi-node.sh
```

### 3. Verify Setup
```bash
# Check if all nodes are running
docker-compose -f docker-compose-multi-node.yml ps

# Test the setup
./test-multi-node.sh
```

## What You Get

- **5 OdysseyGo nodes** running on different ports
- **Each node has unique keys** and certificates
- **All nodes connect to each other** as bootstrap peers
- **Individual RPC endpoints** for each node

## Port Mapping

| Node | RPC Port | P2P Port | Access URL |
|------|----------|----------|------------|
| 1    | 9650     | 9651     | http://localhost:9650 |
| 2    | 9652     | 9653     | http://localhost:9652 |
| 3    | 9654     | 9655     | http://localhost:9654 |
| 4    | 9656     | 9657     | http://localhost:9656 |
| 5    | 9658     | 9659     | http://localhost:9658 |

## Useful Commands

```bash
# View all logs
docker-compose -f docker-compose-multi-node.yml logs -f

# View specific node logs
docker-compose -f docker-compose-multi-node.yml logs -f odysseygo-node1

# Stop all nodes
docker-compose -f docker-compose-multi-node.yml down

# View node registry
cat shared/nodes.json | jq

# Test RPC endpoint
curl -X POST http://localhost:9650/ext/bc/D/rpc \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"eth_getBlockByNumber","params":["latest", true],"id":1}'
```

## Troubleshooting

**Binary not found?**
```bash
# Make sure your binary is in the right place
ls -la docker/build/odysseygo
```

**Port conflicts?**
```bash
# Check what's using the ports
netstat -tulpn | grep :965
```

**Nodes not connecting?**
```bash
# Check the logs
docker-compose -f docker-compose-multi-node.yml logs | grep -i error
```

## File Structure

```
docker/
├── build/
│   └── odysseygo                    # Your binary here
├── shared/
│   └── nodes.json                   # Node registry (auto-generated)
├── data/
│   ├── data1/                       # Node 1 data
│   ├── data2/                       # Node 2 data
│   └── ...
├── logs/
│   ├── node1/                       # Node 1 logs
│   ├── node2/                       # Node 2 logs
│   └── ...
├── docker-compose-multi-node.yml    # Multi-node setup
├── start-multi-node.sh              # Start script
└── test-multi-node.sh               # Test script
```

## Next Steps

- **Customize configuration**: Edit environment variables in `docker-compose-multi-node.yml`
- **Add more nodes**: Modify `generate-keys.sh` and `docker-compose-multi-node.yml`
- **External access**: Change `RPC_ACCESS=public` and update port bindings
- **Persistent data**: All data is stored in the `data/` directory

For detailed documentation, see `docker/README_MULTI_NODE.md`.
