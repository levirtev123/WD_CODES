#!/bin/bash
echo $PATH

### colors ANSI escape codes
RED='\033[031m'
GREEN='\033[032m'
NC='\033[0m'

# Specify the path to jq and vault binary
JQ="jq"
VAULT="/opt/vault"

install_jq_and_vault() {
  # Check if jq is available and download it if needed
  if command -v "$JQ" &>/dev/null; then
    echo -e "$GREEN jq is already installed. $NC"
  else
    echo -e "$GREEN jq is not installed. Downloading... $NC"
    curl -L -o jq https://github.com/stedolan/jq/releases/download/jq-1.6/jq-win64.exe
    chmod +x jq
    echo -e "$GREEN jq has been downloaded and is ready for use. $NC"
  fi

  # Check if vault is available and download/install if needed
  if command -v "$VAULT" &>/dev/null; then
    echo -e "$GREEN Vault is already installed. $NC"
  else
    echo -e "$GREEN Vault is not installed. Downloading and installing... $NC"
    curl -L -o vault.zip https://releases.hashicorp.com/vault/1.8.4/vault_1.8.4_linux_amd64.zip
    unzip vault.zip
    rm vault.zip
    chmod +x vault
    echo -e "$GREEN Vault has been downloaded and installed. $NC"
  fi
}

read_json_config() {
  local config_file="$1/siocs_$2_config.json"
  echo $config_file
  # Ensure an environment parameter is provided
  if [ -z "$1" ]; then
    echo -e "$RED Usage: $0 <environment>. <environment> should be latest, stage, or production.$NC"
    exit 1
  fi

  # Source the environment-specific configuration from JSON file
  if [ ! -f "$config_file" ]; then
    echo -e "$RED Error: Configuration file $config_file not found. $NC"
    exit 1
  fi

  # List all keys with their values
  keys_and_values=$($JQ -r 'to_entries[] | "\(.key | ascii_upcase): \(.value)"' "$config_file")
  while IFS= read -r key_value; do
    # Extract key and value
    key=$(echo "$key_value" | cut -d':' -f1)
    value=$(echo "$key_value" | cut -d':' -f2-)

    # Trim leading and trailing whitespace
    key=$(echo "$key" | awk '{$1=$1;print}')
    value=$(echo "$value" | awk '{$1=$1;print}')

    sub_keys_and_values=$(echo "$value" | $JQ -r 'to_entries[] | "\(.key | ascii_upcase): \(.value)"')
    while IFS= read -r sub_key_value; do
      sub_key=$(echo "$sub_key_value" | cut -d':' -f1 | tr '[:lower:]' '[:upper:]')
      sub_value=$(echo "$sub_key_value" | cut -d':' -f2-)

      # Trim leading and trailing whitespace
      sub_key=$(echo "$sub_key" | awk '{$1=$1;print}')
      sub_value=$(echo "$sub_value" | awk '{$1=$1;print}')

      sub_key="${key}_${sub_key}"

      # Use export to set environment variables dynamically
      export "$sub_key=$sub_value"
    done <<<"$sub_keys_and_values"
  done <<<"$keys_and_values"
}

# Get a secret from Vault
get_vault_secret() {
  # Export VAULT_ADDR which is pre-defined variable for Vault (must not change variable name)
  export VAULT_ADDR=$VAULT_ADDRESS

  VAULT_TOKEN=$($VAULT login -no-store -method=aws header_value="$VAULT_ADDR" role="$VAULT_ROLE" | grep -o "^token .*" | awk '{print $2;}')
  if [ -z "$VAULT_TOKEN" ]; then
    echo -e "$RED Error: Unable to retrieve Vault Token from Vault. $NC"
    exit 1
  fi

  export VAULT_TOKEN
  CLIENT_SECRET=$($VAULT kv get -format=json "$VAULT_BASE_PATH" | $JQ -r ".data[\"${VAULT_SECRET_KEY}\"]")
  if [ -z "$CLIENT_SECRET" ]; then
    echo -e "$RED Error: Unable to retrieve secret from Vault. $NC"
    exit 1
  fi
}

# Get Access Token
get_access_token() {
  AUTH_HEADER=$(echo -n "$AUTH_CLIENT_ID:$CLIENT_SECRET" | base64 -w 0 | tr -d '=')
  ACCESS_TOKEN=$(curl -s -X POST \
    -H "Authorization: Basic $AUTH_HEADER" \
    -d "grant_type=$AUTH_GRANT_TYPE&scope=$AUTH_SCOPE" \
    "$AUTH_URL" | "$JQ" -r '.access_token')

  if [ -z "$ACCESS_TOKEN" ]; then
    echo -e "$RED Error: Unable to retrieve access token. $NC"
    exit 1
  fi
}

# Use Access Token to execute batch job
execute_batch_job() {
  data=$(curl -s -X POST -w "%{http_code}" -H "Authorization: Bearer $ACCESS_TOKEN" -H "Content-Type: application/json" -d "{\"batchName\": \"$BATCH_JOBNAME\",\"parameterId\": $1}" "$BATCH_URL")
echo $data

 if test "$data" == 202; then
    echo -e "$GREEN Calling batch job $BATCH_JOBNAME successfully. $NC"
  else
    echo -e "$RED ERROR : Cannot call batch job $BATCH_JOBNAME. $NC"
    exit 0
  fi
}

# Main Execution
install_jq_and_vault
read_json_config "$1" "$2"
get_vault_secret
get_access_token
execute_batch_job $3
