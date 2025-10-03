#!/bin/bash
set -e

# Multi-node entrypoint script for OdysseyGo
# This script reads the node registry and configures the current node

# Convert environment variables to lowercase (where applicable)
LOG_LEVEL_NODE="${LOG_LEVEL_NODE:-info}"
LOG_LEVEL_DCHAIN="${LOG_LEVEL_DCHAIN:-info}"
RPC_ACCESS="$(echo "${RPC_ACCESS:-public}" | tr '[:upper:]' '[:lower:]')"
ADMIN_API="$(echo "${ADMIN_API:-false}" | tr '[:upper:]' '[:lower:]')"
INDEX_ENABLED="$(echo "${INDEX_ENABLED:-false}" | tr '[:upper:]' '[:lower:]')"
NETWORK="$(echo "${NETWORK:-123456}" | tr '[:upper:]' '[:lower:]')"
DB_DIR="${DB_DIR:-/odysseygo/db}"
IP_MODE="$(echo "${IP_MODE:-dynamic}" | tr '[:upper:]' '[:lower:]')"
PUBLIC_IP="${PUBLIC_IP:-}"
STATE_SYNC="$(echo "${STATE_SYNC:-off}" | tr '[:upper:]' '[:lower:]')"
ARCHIVAL_MODE="$(echo "${ARCHIVAL_MODE:-false}" | tr '[:upper:]' '[:lower:]')"
ETH_DEBUG_RPC="$(echo "${ETH_DEBUG_RPC:-true}" | tr '[:upper:]' '[:lower:]')"
NODE_INDEX="${NODE_INDEX:-1}"
SHARED_DIR="/shared"
NODE_REGISTRY="$SHARED_DIR/nodes.json"

echo "============================================="
echo "STARTING MULTI-NODE SETUP"
echo "Node Index: $NODE_INDEX"
echo "Network: $NETWORK"
echo "============================================="

# Ensure necessary directories exist
mkdir -p /odysseygo/.odysseygo/configs/chains/D
mkdir -p /odysseygo/.odysseygo/configs
mkdir -p "$DB_DIR"
mkdir -p "$SHARED_DIR"

# Wait for node registry to be created
echo "Waiting for node registry to be created..."
timeout=60
while [ $timeout -gt 0 ]; do
    if [ -f "$NODE_REGISTRY" ]; then
        echo "Node registry found!"
        break
    fi
    echo "Waiting for key generation to complete... ($timeout seconds remaining)"
    sleep 2
    timeout=$((timeout - 2))
done

if [ ! -f "$NODE_REGISTRY" ]; then
    echo "ERROR: Node registry not found at $NODE_REGISTRY after waiting"
    echo "Key generation may have failed"
    exit 1
fi

# Get current node information from registry
current_node=$(cat "$NODE_REGISTRY" | jq -r ".[$((NODE_INDEX-1))]")
if [ "$current_node" = "null" ]; then
    echo "ERROR: Node $NODE_INDEX not found in registry"
    exit 1
fi

# Extract node information
node_id=$(echo "$current_node" | jq -r '.nodeId')
rpc_port=$(echo "$current_node" | jq -r '.rpcPort')
p2p_port=$(echo "$current_node" | jq -r '.p2pPort')
data_dir=$(echo "$current_node" | jq -r '.dataDir')

echo "Node ID: $node_id"
echo "RPC Port: $rpc_port"
echo "P2P Port: $p2p_port"
echo "Data Dir: $data_dir"

# Copy node data to the expected location
if [ -d "$data_dir" ]; then
    echo "Copying node data from $data_dir to /root/.odysseygo"
    cp -r "$data_dir"/* /root/.odysseygo/ 2>/dev/null || true
fi

# Function to validate IP address
validate_ip() {
    local ip=$1
    local stat=1

    if [[ $ip =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then
        IFS='.' read -r -a ip_arr <<< "$ip"
        for octet in "${ip_arr[@]}"; do
            if (( octet < 0 || octet > 255 )); then
                return 1
            fi
        done
        stat=0
    fi
    return $stat
}

# Function to create node configuration file using jq
create_node_config() {
    local config_path="/odysseygo/.odysseygo/configs/node.json"
    echo "Creating node configuration at $config_path"

    # Start with base JSON
    config=$(jq -n --arg log_level "$LOG_LEVEL_NODE" '{ "log-level": $log_level }')

    # RPC access
    if [ "$RPC_ACCESS" = "public" ]; then
        config=$(echo "$config" | jq '. + { "http-host": "" }')
    fi

    # Admin API
    if [ "$ADMIN_API" = "true" ]; then
        config=$(echo "$config" | jq '. + { "api-admin-enabled": true }')
    fi

    # Indexing
    if [ "$INDEX_ENABLED" = "true" ]; then
        config=$(echo "$config" | jq '. + { "index-enabled": true }')
    fi

    # Network selection and disable staking in local devnet
    config=$(echo "$config" | jq --arg network "$NETWORK" '. + { "network-id": $network }')
    if [ "$NETWORK" = "123456" ]; then
        config=$(echo "$config" | jq '. + { "staking-enabled": false }')
    fi

    # Database directory
    if [ -n "$DB_DIR" ]; then
        config=$(echo "$config" | jq --arg db_dir "$DB_DIR" '. + { "db-dir": $db_dir }')
    fi

    # IP handling
    if [ "$IP_MODE" = "static" ]; then
        if [ -z "$PUBLIC_IP" ]; then
            echo "Error: IP_MODE is set to 'static' but PUBLIC_IP is not provided."
            exit 1
        fi
        if ! validate_ip "$PUBLIC_IP"; then
            echo "Error: Provided PUBLIC_IP ('$PUBLIC_IP') is not a valid IP address."
            exit 1
        fi
        config=$(echo "$config" | jq --arg public_ip "$PUBLIC_IP" '. + { "public-ip": $public_ip }')
    elif [ "$IP_MODE" = "dynamic" ]; then
        config=$(echo "$config" | jq '. + { "public-ip-resolution-service": "opendns" }')
    else
        echo "Invalid IP_MODE: '$IP_MODE'. Allowed values are 'static' or 'dynamic'."
        exit 1
    fi

    # Write final config
    echo "$config" > "$config_path"
}

# Function to create D-Chain configuration file using jq
create_dchain_config() {
    local config_path="/odysseygo/.odysseygo/configs/chains/D/config.json"
    echo "Creating D-Chain configuration at $config_path"

    # Determine state sync as boolean
    if [ "$STATE_SYNC" = "on" ]; then
        state_sync_enabled=true
    elif [ "$STATE_SYNC" = "off" ]; then
        state_sync_enabled=false
    else
        echo "Invalid STATE_SYNC: '$STATE_SYNC'. Allowed values are 'on' or 'off'."
        exit 1
    fi

    # Build base configuration
    dchain=$(jq -n \
        --arg log_level_dchain "$LOG_LEVEL_DCHAIN" \
        --argjson state_sync_enabled "$state_sync_enabled" \
        '{
            "log-level": $log_level_dchain,
            "eth-apis": [
                "eth",
                "eth-filter",
                "net",
                "web3",
                "internal-eth",
                "internal-blockchain",
                "internal-personal",
                "internal-transaction",
                "internal-account"
            ],
            "state-sync-enabled": $state_sync_enabled
        }')

    # Enable ETH debug RPC if specified
    if [ "$ETH_DEBUG_RPC" = "true" ]; then
        dchain=$(echo "$dchain" | jq '. + { "eth-apis": (.["eth-apis"] + ["internal-debug", "debug-tracer"]) }')
    fi

    # Set archival mode (disabling pruning) if enabled
    if [ "$ARCHIVAL_MODE" = "true" ]; then
        dchain=$(echo "$dchain" | jq '. + { "pruning-enabled": false }')
    fi

    # Write final config
    echo "$dchain" > "$config_path"
}

# Create configuration files
create_node_config
create_dchain_config

# Generate bootstrap information for all other nodes
bootstrap_ips=""
bootstrap_ids=""

# Read all nodes from registry and create bootstrap lists
while IFS= read -r node_info; do
    if [ -n "$node_info" ] && [ "$node_info" != "null" ]; then
        other_node_id=$(echo "$node_info" | jq -r '.nodeId')
        other_p2p_port=$(echo "$node_info" | jq -r '.p2pPort')
        
        # Skip current node
        if [ "$other_node_id" != "$node_id" ]; then
            if [ -n "$bootstrap_ips" ]; then
                bootstrap_ips="$bootstrap_ips,127.0.0.1:$other_p2p_port"
                bootstrap_ids="$bootstrap_ids,$other_node_id"
            else
                bootstrap_ips="127.0.0.1:$other_p2p_port"
                bootstrap_ids="$other_node_id"
            fi
        fi
    fi
done < <(cat "$NODE_REGISTRY" | jq -c '.[]')

echo "Bootstrap IPs: $bootstrap_ips"
echo "Bootstrap IDs: $bootstrap_ids"

# Construct the OdysseyGo command
CMD="/odysseygo/odyssey-node/odysseygo --http-allowed-hosts=* --config-file=/odysseygo/.odysseygo/configs/node.json --log-dir=/var/log/odysseygo"

# Add network-specific parameters
if [ "$NETWORK" = "123456" ]; then
    CMD="$CMD --data-dir=/root/.odysseygo --genesis-file=/root/.odysseygo/genesis_devnet.json"
    # Do NOT pass staking flags; let node generate them on first run
    # Skip bootstrap to avoid relying on fake NodeIDs; nodes can be connected later
fi

echo "============================================="
echo "STARTING ODYSSEYGO NODE"
echo "Command: $CMD"
echo "============================================="

# Execute the command; use exec so that signals are properly propagated.
exec $CMD
