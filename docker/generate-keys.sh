#!/bin/bash
set -e

# Script to generate keys for 5 nodes and create a shared node registry
# This script should be run before starting the multi-node setup

NODES_COUNT=5
SHARED_DIR="/shared"
NODE_REGISTRY="$SHARED_DIR/nodes.json"

echo "============================================="
echo "GENERATING KEYS FOR $NODES_COUNT NODES"
echo "============================================="

# Create shared directory
mkdir -p "$SHARED_DIR"

# Initialize nodes array
nodes_array="[]"

# Generate keys for each node
for i in $(seq 1 $NODES_COUNT); do
    echo "Generating keys for Node $i..."
    
    # Create node directory
    node_dir="$SHARED_DIR/node$i"
    mkdir -p "$node_dir/staking"
    
    # Generate a simple genesis file for the devnet
    cat > "$node_dir/genesis_devnet.json" << 'EOF'
{
  "networkID": "123456",
  "allocations": [],
  "startTime": 1609459200,
  "initialStakeDuration": 31536000,
  "initialStakeDurationOffset": 5400,
  "initialStakedFunds": [],
  "initialStakers": [],
  "cChainGenesis": "{\"config\":{\"chainId\":43112,\"homesteadBlock\":0,\"eip150Block\":0,\"eip155Block\":0,\"eip158Block\":0,\"byzantiumBlock\":0,\"constantinopleBlock\":0,\"petersburgBlock\":0,\"istanbulBlock\":0,\"muirGlacierBlock\":0,\"apricotPhase1BlockTimestamp\":0,\"apricotPhase2BlockTimestamp\":0,\"apricotPhase3BlockTimestamp\":0,\"apricotPhase4BlockTimestamp\":0,\"apricotPhase5BlockTimestamp\":0,\"banffBlockTimestamp\":0,\"cortinaBlockTimestamp\":0,\"dUpgradeBlockTimestamp\":0},\"nonce\":\"0x0\",\"timestamp\":\"0x0\",\"extraData\":\"0x00\",\"gasLimit\":\"0x5f5e100\",\"difficulty\":\"0x0\",\"mixHash\":\"0x0000000000000000000000000000000000000000000000000000000000000000\",\"coinbase\":\"0x0000000000000000000000000000000000000000\",\"alloc\":{},\"number\":\"0x0\",\"gasUsed\":\"0x0\",\"parentHash\":\"0x0000000000000000000000000000000000000000000000000000000000000000\"}",
  "message": "This is a local test network"
}
EOF

    # Generate keys using openssl (simplified approach for demo)
    echo "  - Generating staking keys using openssl..."
    
    # Generate private key
    openssl genrsa -out "$node_dir/staking/staker.key" 2048 2>/dev/null
    
    # Generate certificate signing request
    openssl req -new -key "$node_dir/staking/staker.key" -out "$node_dir/staking/staker.csr" -subj "/CN=node$i" 2>/dev/null
    
    # Generate self-signed certificate
    openssl x509 -req -in "$node_dir/staking/staker.csr" -signkey "$node_dir/staking/staker.key" -out "$node_dir/staking/staker.crt" -days 365 2>/dev/null
    
    # Generate signer key (copy of staker key for simplicity)
    cp "$node_dir/staking/staker.key" "$node_dir/staking/signer.key"
    
    # Clean up CSR
    rm -f "$node_dir/staking/staker.csr"
    
    # Extract node information
    if [ -f "$node_dir/staking/staker.crt" ]; then
        # Generate a simple node ID (in practice, this would be extracted from the certificate)
        node_id="NodeID-$(echo "node$i" | sha256sum | cut -c1-20)"
        
        # Generate mock public key and proof of possession
        public_key="0x$(openssl rand -hex 64)"
        pop="0x$(openssl rand -hex 64)"
        
        # Add node to registry
        node_info=$(jq -n \
            --arg node_id "$node_id" \
            --arg public_key "$public_key" \
            --arg pop "$pop" \
            --arg rpc_port "965$((i*2-2))" \
            --arg p2p_port "965$((i*2-1))" \
            --arg data_dir "$node_dir" \
            '{
                "nodeId": $node_id,
                "publicKey": $public_key,
                "proofOfPossession": $pop,
                "rpcPort": $rpc_port,
                "p2pPort": $p2p_port,
                "dataDir": $data_dir
            }')
        
        nodes_array=$(echo "$nodes_array" | jq ". + [$node_info]")
        
        echo "  ✓ Node $i: $node_id (RPC: 965$((i*2-2)), P2P: 965$((i*2-1)))"
    else
        echo "  ✗ Failed to generate keys for Node $i"
        exit 1
    fi
done

# Write the complete node registry
echo "$nodes_array" > "$NODE_REGISTRY"

echo "============================================="
echo "KEY GENERATION COMPLETED"
echo "Node registry saved to: $NODE_REGISTRY"
echo "============================================="

# Display the node registry
echo "Generated nodes:"
cat "$NODE_REGISTRY" | jq -r '.[] | "\(.nodeId) - RPC: \(.rpcPort), P2P: \(.p2pPort)"'