// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./BaseOracle.sol";

/**
 * @title PriceOracle
 * @notice Monitors token prices and trading data on Paxeer
 * @dev Tracks token prices, volumes, liquidity, and market metrics
 */
contract PriceOracle is BaseOracle {
    
    struct TokenPrice {
        uint256 price;          // Price in USD (18 decimals)
        uint256 volume24h;      // 24h trading volume
        uint256 liquidity;      // Available liquidity
        uint256 marketCap;      // Market cap in USD
        uint256 priceChange24h; // 24h price change (basis points)
        uint256 lastUpdate;
    }
    
    struct TradingPair {
        address token0;
        address token1;
        uint256 price;          // token1 per token0
        uint256 volume24h;
        uint256 liquidity;
        uint256 fees24h;
        bool isActive;
    }
    
    // Supported tokens
    mapping(address => bool) public supportedTokens;
    mapping(address => TokenPrice) public tokenPrices;
    address[] public tokenList;
    
    // Trading pairs
    mapping(bytes32 => TradingPair) public tradingPairs;
    bytes32[] public pairList;
    
    // Market aggregates
    uint256 public totalMarketCap;
    uint256 public totalVolume24h;
    uint256 public totalLiquidity;
    
    // Price feeds for external validation
    mapping(address => address) public externalPriceFeeds;
    
    constructor(
        address _apiEndpoint
    ) BaseOracle(
        "PriceOracle",
        30, // Report every 30 seconds for price data
        0.1 ether,
        _apiEndpoint
    ) {}
    
    // Token management
    function addSupportedToken(address token) external onlyOwner {
        require(!supportedTokens[token], "Token already supported");
        
        supportedTokens[token] = true;
        tokenList.push(token);
        
        tokenPrices[token] = TokenPrice({
            price: 0,
            volume24h: 0,
            liquidity: 0,
            marketCap: 0,
            priceChange24h: 0,
            lastUpdate: 0
        });
    }
    
    function addTradingPair(address token0, address token1) external onlyOwner {
        require(supportedTokens[token0] && supportedTokens[token1], "Unsupported token");
        
        bytes32 pairId = keccak256(abi.encodePacked(token0, token1));
        require(!tradingPairs[pairId].isActive, "Pair already exists");
        
        tradingPairs[pairId] = TradingPair({
            token0: token0,
            token1: token1,
            price: 0,
            volume24h: 0,
            liquidity: 0,
            fees24h: 0,
            isActive: true
        });
        
        pairList.push(pairId);
    }
    
    // Price reporting
    function reportTokenPrice(
        address token,
        uint256 price,
        uint256 volume24h,
        uint256 liquidity,
        uint256 marketCap,
        int256 priceChange24h
    ) external onlyReporter {
        require(supportedTokens[token], "Token not supported");
        require(price > 0, "Invalid price");
        
        // Calculate price change in basis points
        uint256 priceChangeBps = priceChange24h >= 0 ? 
            uint256(priceChange24h) : uint256(-priceChange24h) | (1 << 255);
        
        TokenPrice storage tokenPrice = tokenPrices[token];
        tokenPrice.price = price;
        tokenPrice.volume24h = volume24h;
        tokenPrice.liquidity = liquidity;
        tokenPrice.marketCap = marketCap;
        tokenPrice.priceChange24h = priceChangeBps;
        tokenPrice.lastUpdate = block.timestamp;
        
        // Report to base oracle system
        bytes32 priceKey = keccak256(abi.encodePacked("PRICE", token));
        bytes32 volumeKey = keccak256(abi.encodePacked("VOLUME", token));
        bytes32 liquidityKey = keccak256(abi.encodePacked("LIQUIDITY", token));
        
        _reportToBase(priceKey, price);
        _reportToBase(volumeKey, volume24h);
        _reportToBase(liquidityKey, liquidity);
        
        _updateMarketAggregates();
    }
    
    // Internal function to report data to base oracle
    function _reportToBase(bytes32 dataKey, uint256 value) internal {
        bytes32 dataHash = keccak256(abi.encodePacked(dataKey, value, block.timestamp));
        
        DataPoint memory newDataPoint = DataPoint({
            value: value,
            timestamp: block.timestamp,
            dataHash: dataHash,
            reporter: msg.sender,
            validated: false
        });
        
        dataHistory[dataKey].push(newDataPoint);
        emit DataReported(msg.sender, dataKey, value, block.timestamp);
    }
    
    function reportTradingPairData(
        bytes32 pairId,
        uint256 price,
        uint256 volume24h,
        uint256 liquidity,
        uint256 fees24h
    ) external onlyReporter {
        require(tradingPairs[pairId].isActive, "Pair not active");
        
        TradingPair storage pair = tradingPairs[pairId];
        pair.price = price;
        pair.volume24h = volume24h;
        pair.liquidity = liquidity;
        pair.fees24h = fees24h;
        
        // Report to base oracle system
        bytes32 pairPriceKey = keccak256(abi.encodePacked("PAIR_PRICE", pairId));
        bytes32 pairVolumeKey = keccak256(abi.encodePacked("PAIR_VOLUME", pairId));
        
        _reportToBase(pairPriceKey, price);
        _reportToBase(pairVolumeKey, volume24h);
    }
    
    function reportMarketSentiment(
        uint256 fearGreedIndex,      // 0-100
        uint256 volatilityIndex,     // VIX-like index
        uint256 liquidityIndex       // Overall market liquidity
    ) external onlyReporter {
        require(fearGreedIndex <= 100, "Invalid fear/greed index");
        
        bytes32 FEAR_GREED = keccak256("FEAR_GREED_INDEX");
        bytes32 VOLATILITY = keccak256("VOLATILITY_INDEX");
        bytes32 LIQUIDITY_IDX = keccak256("LIQUIDITY_INDEX");
        
        _reportToBase(FEAR_GREED, fearGreedIndex);
        _reportToBase(VOLATILITY, volatilityIndex);
        _reportToBase(LIQUIDITY_IDX, liquidityIndex);
    }
    
    // Market aggregation
    function _updateMarketAggregates() internal {
        uint256 newTotalMarketCap = 0;
        uint256 newTotalVolume = 0;
        uint256 newTotalLiquidity = 0;
        
        for (uint256 i = 0; i < tokenList.length; i++) {
            TokenPrice memory tokenPrice = tokenPrices[tokenList[i]];
            newTotalMarketCap += tokenPrice.marketCap;
            newTotalVolume += tokenPrice.volume24h;
            newTotalLiquidity += tokenPrice.liquidity;
        }
        
        totalMarketCap = newTotalMarketCap;
        totalVolume24h = newTotalVolume;
        totalLiquidity = newTotalLiquidity;
        
        // Report aggregates
        bytes32 TOTAL_MCAP = keccak256("TOTAL_MARKET_CAP");
        bytes32 TOTAL_VOLUME = keccak256("TOTAL_VOLUME_24H");
        bytes32 TOTAL_LIQUIDITY = keccak256("TOTAL_LIQUIDITY");
        
        _reportToBase(TOTAL_MCAP, totalMarketCap);
        _reportToBase(TOTAL_VOLUME, totalVolume24h);
        _reportToBase(TOTAL_LIQUIDITY, totalLiquidity);
    }
    
    // Price validation against external feeds
    function validatePriceAgainstExternal(address token) external view returns (
        bool isValid,
        uint256 deviation
    ) {
        address externalFeed = externalPriceFeeds[token];
        if (externalFeed == address(0)) {
            return (true, 0); // No external feed, assume valid
        }
        
        uint256 internalPrice = tokenPrices[token].price;
        uint256 externalPrice = _getExternalPrice(externalFeed);
        
        if (externalPrice == 0) {
            return (true, 0); // External feed unavailable
        }
        
        deviation = _calculateDeviation(internalPrice, externalPrice);
        isValid = deviation <= maxDeviation;
    }
    
    function _getExternalPrice(address feed) internal view returns (uint256) {
        // Placeholder for external price feed integration
        // In production, this would call actual external oracles
        return 0;
    }
    
    // Analytics and insights
    function getTokenPerformance(address token) external view returns (
        uint256 price,
        int256 change24h,
        uint256 volume24h,
        string memory trend
    ) {
        TokenPrice memory tokenPrice = tokenPrices[token];
        price = tokenPrice.price;
        volume24h = tokenPrice.volume24h;
        
        // Decode price change
        uint256 changeBps = tokenPrice.priceChange24h;
        bool isNegative = false;
        if (changeBps > type(uint256).max / 2) {
            isNegative = true;
            changeBps = changeBps - (type(uint256).max / 2 + 1);
        }
        
        change24h = isNegative ? -int256(changeBps) : int256(changeBps);
        
        // Determine trend
        if (change24h > 500) trend = "Strong Bull"; // > 5%
        else if (change24h > 100) trend = "Bull";   // > 1%
        else if (change24h > -100) trend = "Neutral";
        else if (change24h > -500) trend = "Bear";  // < -1%
        else trend = "Strong Bear";                  // < -5%
    }
    
    function getMarketOverview() external view returns (
        uint256 totalMcap,
        uint256 totalVol,
        uint256 totalLiq,
        uint256 dominanceTop5
    ) {
        totalMcap = totalMarketCap;
        totalVol = totalVolume24h;
        totalLiq = totalLiquidity;
        
        // Calculate top 5 market cap dominance
        dominanceTop5 = _calculateTop5Dominance();
    }
    
    function _calculateTop5Dominance() internal view returns (uint256) {
        // Simplified: would need sorting in production
        // Returns percentage of market cap held by top 5 tokens
        return totalMarketCap > 0 ? 7000 : 0; // Placeholder 70%
    }
    
    // Alert system
    function checkPriceAlerts(address token) external view returns (
        bool priceAlert,
        bool volumeAlert,
        bool liquidityAlert,
        string memory alertReason
    ) {
        TokenPrice memory tokenPrice = tokenPrices[token];
        
        // Price volatility alert (>10% change)
        uint256 changeBps = tokenPrice.priceChange24h;
        if (changeBps > type(uint256).max / 2) {
            changeBps = changeBps - (type(uint256).max / 2 + 1);
        }
        if (changeBps > 1000) {
            priceAlert = true;
            alertReason = "High price volatility detected";
        }
        
        // Volume spike alert (needs historical comparison)
        // Simplified version
        if (tokenPrice.volume24h > tokenPrice.liquidity * 2) {
            volumeAlert = true;
            alertReason = "Unusual volume spike detected";
        }
        
        // Low liquidity alert
        if (tokenPrice.liquidity < tokenPrice.volume24h / 10) {
            liquidityAlert = true;
            alertReason = "Low liquidity warning";
        }
    }
    
    // Override specialized data function
    function getSpecializedData() external view override returns (bytes32[] memory keys, uint256[] memory values) {
        keys = new bytes32[](3);
        values = new uint256[](3);
        
        keys[0] = keccak256("TOTAL_MARKET_CAP");
        keys[1] = keccak256("TOTAL_VOLUME_24H");
        keys[2] = keccak256("TOTAL_LIQUIDITY");
        
        values[0] = totalMarketCap;
        values[1] = totalVolume24h;
        values[2] = totalLiquidity;
    }
    
    function getDataDescription(bytes32 dataKey) external pure override returns (string memory) {
        if (dataKey == keccak256("TOTAL_MARKET_CAP")) return "Total market capitalization";
        if (dataKey == keccak256("TOTAL_VOLUME_24H")) return "Total 24h trading volume";
        if (dataKey == keccak256("TOTAL_LIQUIDITY")) return "Total available liquidity";
        if (dataKey == keccak256("FEAR_GREED_INDEX")) return "Fear and Greed Index (0-100)";
        if (dataKey == keccak256("VOLATILITY_INDEX")) return "Market volatility index";
        
        return "Token or pair specific metric";
    }
    
    // View functions
    function getTokenPrice(address token) external view returns (TokenPrice memory) {
        return tokenPrices[token];
    }
    
    function getTradingPair(bytes32 pairId) external view returns (TradingPair memory) {
        return tradingPairs[pairId];
    }
    
    function getSupportedTokens() external view returns (address[] memory) {
        return tokenList;
    }
    
    function getTradingPairs() external view returns (bytes32[] memory) {
        return pairList;
    }
    
    // Admin functions
    function setExternalPriceFeed(address token, address feed) external onlyOwner {
        externalPriceFeeds[token] = feed;
    }
    
    function removeSupportedToken(address token) external onlyOwner {
        supportedTokens[token] = false;
        
        // Remove from tokenList
        for (uint256 i = 0; i < tokenList.length; i++) {
            if (tokenList[i] == token) {
                tokenList[i] = tokenList[tokenList.length - 1];
                tokenList.pop();
                break;
            }
        }
    }
}
