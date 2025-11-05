# Deployment Guide: Ethereum Sepolia → Arbitrum Sepolia

This guide walks you through deploying the cross-chain rating system to Sepolia testnet.

---

## Prerequisites

### 1. Install Foundry
```bash
curl -L https://foundry.paradigm.xyz | bash
foundryup
```

### 2. Get Testnet ETH

**Sepolia ETH:**
- Faucet 1: https://sepoliafaucet.com/
- Faucet 2: https://www.alchemy.com/faucets/ethereum-sepolia
- Faucet 3: https://faucet.quicknode.com/ethereum/sepolia

**Arbitrum Sepolia ETH:**
- Bridge from Sepolia: https://bridge.arbitrum.io/?destinationChain=arbitrum-sepolia
- Or use faucet: https://www.alchemy.com/faucets/arbitrum-sepolia

**Recommended:** Get 0.5 ETH on Sepolia, bridge 0.1 ETH to Arbitrum Sepolia

### 3. Get RPC URLs

**Option A: Alchemy (Recommended)**
1. Sign up at https://www.alchemy.com/
2. Create apps for:
   - Ethereum Sepolia
   - Arbitrum Sepolia
3. Copy API URLs

**Option B: Public RPC (Free, may be slower)**
- Sepolia: `https://rpc.sepolia.org`
- Arbitrum Sepolia: `https://sepolia-rollup.arbitrum.io/rpc`

### 4. Get Etherscan API Key
1. Sign up at https://etherscan.io/
2. Go to https://etherscan.io/myapikey
3. Create new API key (free tier is sufficient)
4. Same key works for Sepolia and Arbitrum Sepolia

---

## Setup

### 1. Clone/Setup Project
```bash
# Navigate to your project directory
cd rating-system

# Install Foundry dependencies
forge install foundry-rs/forge-std
```

### 2. Configure Environment
```bash
# Copy example env file
cp .env.example .env

# Edit .env file
nano .env  # or use your preferred editor
```

**Fill in `.env` with your values:**
```bash
# Your wallet private key (without 0x prefix)
PRIVATE_KEY=your_private_key_here

# RPC URLs
SEPOLIA_RPC_URL=https://eth-sepolia.g.alchemy.com/v2/YOUR_API_KEY
ARB_SEPOLIA_RPC_URL=https://arb-sepolia.g.alchemy.com/v2/YOUR_API_KEY

# Etherscan API key
ETHERSCAN_API_KEY=your_etherscan_api_key

# These will be filled during deployment
SENDER_ADDRESS=
CONSUMER_ADDRESS=
```

**⚠️ Security Warning:** Never commit `.env` to git! It's already in `.gitignore`.

### 3. Verify Setup
```bash
# Load environment variables
source .env

# Check balances
cast balance $YOUR_WALLET_ADDRESS --rpc-url $SEPOLIA_RPC_URL
cast balance $YOUR_WALLET_ADDRESS --rpc-url $ARB_SEPOLIA_RPC_URL
```

---

## Deployment Steps

### Step 1: Deploy RatingSender on Sepolia

```bash
forge script script/Deploy.s.sol:DeployRatingSystem \
  --rpc-url $SEPOLIA_RPC_URL \
  --private-key $PRIVATE_KEY \
  --broadcast \
  --verify \
  --etherscan-api-key $ETHERSCAN_API_KEY \
  --sig "deploySepoliaSender()"
```

**Expected Output:**
```
=== RatingSender Deployed on Sepolia ===
Address: 0x1234...5678
Mailbox: 0xfFAEF09B3cd11D9b20d1a19bECca54EEC2884766
Owner: 0xYourWallet...

>>> Save this address as SENDER_ADDRESS in .env <<<
```

**Action Required:**
1. Copy the `Address` from output
2. Add to `.env` file:
   ```bash
   SENDER_ADDRESS=0x1234...5678
   ```

**Verify Deployment:**
```bash
# Check contract on Sepolia Etherscan
# Visit: https://sepolia.etherscan.io/address/YOUR_SENDER_ADDRESS

# Or verify programmatically
cast call $SENDER_ADDRESS "owner()" --rpc-url $SEPOLIA_RPC_URL
```

---

### Step 2: Deploy RatingConsumer on Arbitrum Sepolia

```bash
# Make sure SENDER_ADDRESS is set in .env
source .env

forge script script/Deploy.s.sol:DeployRatingSystem \
  --rpc-url $ARB_SEPOLIA_RPC_URL \
  --private-key $PRIVATE_KEY \
  --broadcast \
  --verify \
  --etherscan-api-key $ETHERSCAN_API_KEY \
  --sig "deployArbitrumSepoliaConsumer()"
```

**Expected Output:**
```
=== RatingConsumer Deployed on Arbitrum Sepolia ===
Address: 0xabcd...ef01
Mailbox: 0x3C5154a193D6e2955650f9305c8d80c18C814A68
Source Chain Domain: 11155111
Authorized Sender: 0x1234...5678

>>> Save this address as CONSUMER_ADDRESS in .env <<<
```

**Action Required:**
1. Copy the `Address` from output
2. Add to `.env` file:
   ```bash
   CONSUMER_ADDRESS=0xabcd...ef01
   ```

**Verify Deployment:**
```bash
# Check contract on Arbiscan
# Visit: https://sepolia.arbiscan.io/address/YOUR_CONSUMER_ADDRESS

# Or verify programmatically
cast call $CONSUMER_ADDRESS "authorizedSender()" --rpc-url $ARB_SEPOLIA_RPC_URL
# Should return your SENDER_ADDRESS
```

---

### Step 3: Configure Authorized Raters

```bash
# Set up authorized rater addresses in .env
# Add your rater address (could be your own wallet for testing)
RATER_1=0xYourRaterAddress...

# Authorize the rater
forge script script/Deploy.s.sol:ConfigureRatingSystem \
  --rpc-url $SEPOLIA_RPC_URL \
  --private-key $PRIVATE_KEY \
  --broadcast \
  --sig "authorizeRaters()"
```

**Or authorize manually via cast:**
```bash
cast send $SENDER_ADDRESS \
  "setAuthorizedRater(address,bool)" \
  $RATER_1 \
  true \
  --rpc-url $SEPOLIA_RPC_URL \
  --private-key $PRIVATE_KEY
```

**Verify Authorization:**
```bash
cast call $SENDER_ADDRESS \
  "authorizedRaters(address)" \
  $RATER_1 \
  --rpc-url $SEPOLIA_RPC_URL

# Should return: true (0x0000...0001)
```

---

## Testing the Integration

### Test 1: Send a Rating Update

```bash
# Define test borrower
BORROWER_ADDRESS=0x742d35Cc6634C0532925a3b844Bc9e7595f0bEb0

# Send rating of 85 for borrower
cast send $SENDER_ADDRESS \
  "sendRating(address,uint8,uint32,address)" \
  $BORROWER_ADDRESS \
  85 \
  421614 \
  $CONSUMER_ADDRESS \
  --rpc-url $SEPOLIA_RPC_URL \
  --private-key $PRIVATE_KEY
```

**Expected:** Transaction succeeds, event `RatingSent` emitted

### Test 2: Wait for Message Delivery

Hyperlane typically takes 2-5 minutes to relay messages between chains.

**Monitor Progress:**
1. Check Hyperlane Explorer: https://explorer.hyperlane.xyz/
2. Search for your transaction hash
3. Watch status: Dispatched → Relayed → Delivered

### Test 3: Verify Rating on Arbitrum Sepolia

```bash
# Check if rating was received
cast call $CONSUMER_ADDRESS \
  "getRating(address)" \
  $BORROWER_ADDRESS \
  --rpc-url $ARB_SEPOLIA_RPC_URL

# Get LTV for the borrower
cast call $CONSUMER_ADDRESS \
  "getBorrowerLTV(address)" \
  $BORROWER_ADDRESS \
  --rpc-url $ARB_SEPOLIA_RPC_URL

# Should return: 75 (0x4b in hex) for rating of 85
```

### Test 4: Test Different Rating Tiers

```bash
# High tier (80+) → 75% LTV
cast send $SENDER_ADDRESS "sendRating(address,uint8,uint32,address)" \
  0x0000000000000000000000000000000000000001 90 421614 $CONSUMER_ADDRESS \
  --rpc-url $SEPOLIA_RPC_URL --private-key $PRIVATE_KEY

# Medium tier (50-79) → 60% LTV
cast send $SENDER_ADDRESS "sendRating(address,uint8,uint32,address)" \
  0x0000000000000000000000000000000000000002 65 421614 $CONSUMER_ADDRESS \
  --rpc-url $SEPOLIA_RPC_URL --private-key $PRIVATE_KEY

# Low tier (<50) → 40% LTV
cast send $SENDER_ADDRESS "sendRating(address,uint8,uint32,address)" \
  0x0000000000000000000000000000000000000003 30 421614 $CONSUMER_ADDRESS \
  --rpc-url $SEPOLIA_RPC_URL --private-key $PRIVATE_KEY

# Wait 5 minutes, then verify on Arbitrum Sepolia:
cast call $CONSUMER_ADDRESS "getBorrowerLTV(address)" \
  0x0000000000000000000000000000000000000001 \
  --rpc-url $ARB_SEPOLIA_RPC_URL  # Should be 75

cast call $CONSUMER_ADDRESS "getBorrowerLTV(address)" \
  0x0000000000000000000000000000000000000002 \
  --rpc-url $ARB_SEPOLIA_RPC_URL  # Should be 60

cast call $CONSUMER_ADDRESS "getBorrowerLTV(address)" \
  0x0000000000000000000000000000000000000003 \
  --rpc-url $ARB_SEPOLIA_RPC_URL  # Should be 40
```

---

## Troubleshooting

### Issue: Contract verification fails
**Solution:** Try manual verification:
```bash
forge verify-contract \
  $SENDER_ADDRESS \
  src/RatingSender.sol:RatingSender \
  --chain sepolia \
  --etherscan-api-key $ETHERSCAN_API_KEY \
  --constructor-args $(cast abi-encode "constructor(address)" 0xfFAEF09B3cd11D9b20d1a19bECca54EEC2884766)
```

### Issue: Message not delivered after 10 minutes
**Possible Causes:**
1. **Insufficient gas payment:** Hyperlane requires gas to deliver message
   - Check Hyperlane Explorer for status
   - May need to manually fund delivery

2. **ISM validation failed:** Check message in Hyperlane Explorer
   - Ensure sender address is correct
   - Verify domain IDs match

3. **Relayer downtime:** Rare but possible
   - Wait longer (up to 30 minutes)
   - Check Hyperlane status page


Happy deploying! 🚀