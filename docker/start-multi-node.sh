#!/bin/bash
set -e

# Multi-node startup script for OdysseyGo
# This script handles the complete multi-node setup process

echo "============================================="
echo "ODYSSEYGO MULTI-NODE SETUP"
echo "============================================="

# Check if local binary exists
if [ ! -f "./build/odysseygo" ]; then
    echo "ERROR: Local binary not found at ./build/odysseygo"
    echo "Please place your compiled odysseygo binary in the docker/build/ directory"
    exit 1
fi

# Create necessary directories
echo "Creating directories..."
mkdir -p shared
mkdir -p logs/{node1,node2,node3,node4,node5}
mkdir -p data/{data1,data2,data3,data4,data5}/{.odysseygo,db}

# Set permissions
chmod +x generate-keys.sh
chmod +x entrypoint-multi-node.sh

echo "Starting multi-node setup..."

# Start the services
echo "Starting Docker Compose services..."
docker-compose -f docker-compose-multi-node.yml up --build -d

echo "============================================="
echo "MULTI-NODE SETUP COMPLETED"
echo "============================================="
echo ""
echo "Services running:"
echo "  - Node 1: RPC http://localhost:9650, P2P :9651"
echo "  - Node 2: RPC http://localhost:9652, P2P :9653"
echo "  - Node 3: RPC http://localhost:9654, P2P :9655"
echo "  - Node 4: RPC http://localhost:9656, P2P :9657"
echo "  - Node 5: RPC http://localhost:9658, P2P :9659"
echo ""
echo "To view logs:"
echo "  docker-compose -f docker-compose-multi-node.yml logs -f"
echo ""
echo "To stop all services:"
echo "  docker-compose -f docker-compose-multi-node.yml down"
echo ""
echo "To view node registry:"
echo "  cat shared/nodes.json | jq"
echo "============================================="
