# 💰 Price Oracle

**Real-time token price tracking and market data for Paxeer DeFi ecosystem**

## 🌐 Deployed Contract

- **Address**: `0x53ccF625b68eD5F037Ea8060aaC26156D7F9F6A0`
- **Network**: Paxeer (Chain ID: 1313161822) 
- **Explorer**: [View Contract](http://0x4e45425e.explorer.aurora-cloud.dev/address/0x53ccF625b68eD5F037Ea8060aaC26156D7F9F6A0#code)
- **Status**: ✅ Verified and Live

## 📈 Tracked Assets

The Price Oracle monitors key tokens in the Paxeer ecosystem:

### Supported Tokens
- **PAXUSD**: Primary stablecoin (`0x48db0E61f3A3FDc87ecdDd94bf81DFC48F1a015E`)
- **bETH**: Bridged Ethereum (`0xA923844D8C498C3Cb6d3f9C06Ba20D65f269f676`)
- **ETH**: Native Ethereum pricing
- **Custom Tokens**: Extensible for new assets

### Price Data Types
- **Spot Prices**: Current USD-denominated values
- **24h Volume**: Trading volume metrics
- **Market Cap**: Total token valuation
- **Price Changes**: 24h percentage movements
- **Liquidity**: Available trading depth
- **Market Sentiment**: Volatility indicators

## 🔑 Data Keys

```solidity
// Token price keys (append token symbol)
bytes32 PRICE_PAXUSD = keccak256("PRICE_PAXUSD");
bytes32 PRICE_BETH = keccak256("PRICE_BETH");
bytes32 PRICE_ETH = keccak256("PRICE_ETH");

// Volume keys
bytes32 VOLUME_24H_PAXUSD = keccak256("VOLUME_24H_PAXUSD");
bytes32 VOLUME_24H_BETH = keccak256("VOLUME_24H_BETH");

// Market data keys
bytes32 MARKET_CAP_PAXUSD = keccak256("MARKET_CAP_PAXUSD");
bytes32 LIQUIDITY_PAXUSD = keccak256("LIQUIDITY_PAXUSD");
bytes32 PRICE_CHANGE_24H_PAXUSD = keccak256("PRICE_CHANGE_24H_PAXUSD");
```

## 🔌 Contract Interface

### Core Functions

```solidity
// Get current token price (USD, 8 decimals)
function getCurrentPrice(string memory tokenSymbol) external view returns (uint256);

// Get token market data
function getTokenData(string memory tokenSymbol) external view returns (
    uint256 price,
    uint256 volume24h,
    uint256 marketCap,
    int256 priceChange24h
);

// Report comprehensive price data (reporters only)
function reportPriceData(
    string memory tokenSymbol,
    uint256 price,
    uint256 volume24h,
    uint256 marketCap,
    int256 priceChange24h,
    uint256 liquidity
) external;

// Bulk price reporting for efficiency
function reportMultiplePrices(
    string[] memory tokens,
    uint256[] memory prices,
    uint256[] memory volumes
) external;
```

### Events

```solidity
event PriceDataReported(
    address indexed reporter,
    string indexed tokenSymbol,
    uint256 price,
    uint256 volume24h,
    uint256 timestamp
);

event PriceAlert(
    string indexed tokenSymbol,
    uint256 oldPrice,
    uint256 newPrice,
    int256 changePercent,
    uint256 timestamp
);

event LiquidityAlert(
    string indexed tokenSymbol,
    uint256 liquidity,
    uint256 threshold,
    uint256 timestamp
);
```

## 🚀 Integration Examples

### JavaScript/Web3.js
```javascript
const { ethers } = require('ethers');

const PRICE_ORACLE_ADDRESS = '0x53ccF625b68eD5F037Ea8060aaC26156D7F9F6A0';
const PRICE_ORACLE_ABI = [
    "function getCurrentPrice(string tokenSymbol) view returns (uint256)",
    "function getTokenData(string tokenSymbol) view returns (uint256, uint256, uint256, int256)",
    "function getCurrentValue(bytes32 dataKey) view returns (uint256)",
    "event PriceDataReported(address indexed reporter, string indexed tokenSymbol, uint256 price, uint256 volume24h, uint256 timestamp)"
];

const provider = new ethers.JsonRpcProvider('https://0x4e45425e.rpc.aurora-cloud.dev');
const priceOracle = new ethers.Contract(PRICE_ORACLE_ADDRESS, PRICE_ORACLE_ABI, provider);

// Get PAXUSD price
async function getPAXUSDPrice() {
    try {
        const price = await priceOracle.getCurrentPrice("PAXUSD");
        // Price is in 8 decimals (like $1.00 = 100000000)
        const formattedPrice = parseFloat(price.toString()) / 100000000;
        console.log(`PAXUSD Price: $${formattedPrice.toFixed(6)}`);
        return formattedPrice;
    } catch (error) {
        console.error('Error fetching PAXUSD price:', error);
    }
}

// Get comprehensive token data  
async function getTokenMarketData(tokenSymbol) {
    try {
        const [price, volume24h, marketCap, priceChange24h] = await priceOracle.getTokenData(tokenSymbol);
        
        return {
            symbol: tokenSymbol,
            price: parseFloat(price.toString()) / 100000000,
            volume24h: parseFloat(volume24h.toString()) / 1e18,
            marketCap: parseFloat(marketCap.toString()) / 1e18,
            priceChange24h: parseFloat(priceChange24h.toString()) / 100 // percentage
        };
    } catch (error) {
        console.error(`Error fetching ${tokenSymbol} data:`, error);
    }
}

// Real-time price monitoring
priceOracle.on("PriceDataReported", (reporter, tokenSymbol, price, volume24h, timestamp) => {
    const formattedPrice = parseFloat(price.toString()) / 100000000;
    console.log(`🔄 Price Update: ${tokenSymbol} = $${formattedPrice.toFixed(6)}`);
    console.log(`   Volume 24h: $${parseFloat(volume24h.toString()) / 1e18}`);
    console.log(`   Reporter: ${reporter}`);
});

// Price alerts
priceOracle.on("PriceAlert", (tokenSymbol, oldPrice, newPrice, changePercent, timestamp) => {
    const change = parseFloat(changePercent.toString()) / 100;
    console.log(`🚨 Price Alert: ${tokenSymbol} moved ${change.toFixed(2)}%`);
});
```

### Python Integration
```python
from web3 import Web3
import json

w3 = Web3(Web3.HTTPProvider('https://0x4e45425e.rpc.aurora-cloud.dev'))

contract_address = '0x53ccF625b68eD5F037Ea8060aaC26156D7F9F6A0'
contract_abi = [...] # ABI from above

price_oracle = w3.eth.contract(address=contract_address, abi=contract_abi)

def get_token_price(token_symbol):
    """Get current token price in USD"""
    try:
        price_wei = price_oracle.functions.getCurrentPrice(token_symbol).call()
        price_usd = price_wei / 100000000  # Convert from 8 decimals
        return price_usd
    except Exception as e:
        print(f"Error getting {token_symbol} price: {e}")
        return None

def get_market_data(token_symbol):
    """Get comprehensive market data"""
    try:
        price, volume24h, market_cap, price_change = price_oracle.functions.getTokenData(token_symbol).call()
        
        return {
            'symbol': token_symbol,
            'price': price / 100000000,
            'volume_24h': volume24h / 1e18,
            'market_cap': market_cap / 1e18,
            'price_change_24h': price_change / 100
        }
    except Exception as e:
        print(f"Error getting {token_symbol} market data: {e}")
        return None

# Usage examples
paxusd_price = get_token_price("PAXUSD")
print(f"PAXUSD Price: ${paxusd_price:.6f}")

beth_data = get_market_data("bETH")
if beth_data:
    print(f"bETH: ${beth_data['price']:.2f} ({beth_data['price_change_24h']:+.2f}%)")
```

### REST API Access
```bash
# Get latest price data
curl "http://localhost:3001/api/prices/paxusd"

# Get all token prices
curl "http://localhost:3001/api/prices"

# Get price history
curl "http://localhost:3001/api/prices/paxusd?limit=100"

# WebSocket price feed
wscat -c "ws://localhost:3001/ws/prices"
```

## 📊 Data Formats

### Price Data Structure
```json
{
  "timestamp": "2025-08-04T18:15:00Z",
  "token_address": "0x48db0E61f3A3FDc87ecdDd94bf81DFC48F1a015E",
  "symbol": "PAXUSD",
  "price": 1.000234,
  "volume_24h": 1250000.50,
  "market_cap": 45000000.00,
  "price_change_24h": 0.12,
  "liquidity": 2500000.00,
  "reporter": "0xaEC4e11D398527209188F9d56622A7941ec047c3"
}
```

### Price Precision
- **Price Values**: 8 decimal places (like traditional forex)
- **Volume**: 18 decimal places (wei standard)
- **Percentages**: 2 decimal places (basis points)
- **Market Cap**: 18 decimal places

## 🔧 Deployment

### Deploy Script
```javascript
const { ethers } = require('hardhat');

async function deployPriceOracle() {
    const PriceOracle = await ethers.getContractFactory('PriceOracle');
    
    const oracle = await PriceOracle.deploy(
        "0xaEC4e11D398527209188F9d56622A7941ec047c3", // API endpoint
        { gasPrice: 0 } // Sponsored gas
    );
    
    await oracle.waitForDeployment();
    
    const address = await oracle.getAddress();
    console.log("PriceOracle deployed to:", address);
    
    // Add initial tokens
    await oracle.addSupportedToken("PAXUSD", "0x48db0E61f3A3FDc87ecdDd94bf81DFC48F1a015E");
    await oracle.addSupportedToken("bETH", "0xA923844D8C498C3Cb6d3f9C06Ba20D65f269f676");
    
    return address;
}
```

### Verification
```bash
npx hardhat verify --network paxeer-network \
  0x53ccF625b68eD5F037Ea8060aaC26156D7F9F6A0 \
  "0xaEC4e11D398527209188F9d56622A7941ec047c3"
```

## 🛡️ Security & Validation

### Price Validation
- **Outlier Detection**: Filters extreme price movements (>20% in 1 minute)
- **Multi-Source**: Requires 3+ reporters for price consensus
- **Time Decay**: Stale prices (>5 minutes) are rejected
- **Range Checking**: Prevents impossible values

### Oracle Manipulation Protection
- **Reputation Weighting**: Trusted reporters have higher weight
- **Median Calculation**: Uses median instead of average
- **Circuit Breakers**: Halts on excessive volatility
- **Source Diversity**: Multiple data sources required

## 📋 Use Cases

### DeFi Protocols
- **Lending**: Collateral valuation for loans
- **DEX**: Token pair pricing
- **Yield Farming**: APY calculations
- **Options**: Strike price determination

### Trading Applications
- **Portfolio Tracking**: Real-time valuations
- **Alert Systems**: Price movement notifications
- **Arbitrage**: Cross-platform price differences
- **Analytics**: Historical price analysis

### Risk Management
- **Liquidation**: Automated position closing
- **Margin Calls**: Collateral ratio monitoring
- **Value-at-Risk**: Portfolio risk assessment
- **Hedging**: Derivative position sizing

## 🔍 Monitoring & Alerts

### Price Alert Types
- **Threshold Alerts**: Price above/below levels
- **Volatility Alerts**: Rapid price movements
- **Volume Alerts**: Unusual trading activity
- **Liquidity Alerts**: Low available liquidity

### Dashboard Metrics
- **Real-time Prices**: Live price feeds
- **Price Charts**: Historical price movements
- **Volume Analysis**: Trading activity trends
- **Market Overview**: Multi-token summaries

## 📚 Additional Resources

- [Base Oracle Documentation](../base-oracle/README.md)
- [Liquidity Oracle Integration](../liquidity-oracle/README.md)
- [API Reference](../docs/api.md)
- [Price Feed Setup Guide](../docs/price-feeds.md)

---

**Part of the Paxeer Oracle Network ecosystem**
