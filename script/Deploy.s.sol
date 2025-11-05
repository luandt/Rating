// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "../src/RatingConsumer.sol";
import "../src/RatingSender.sol";
import "../src/interfaces/IMailbox.sol";
import "../src/MailBox.sol";


/**
 * @title DeployRatingSystem
 * @notice Deployment script for cross-chain rating system
 * @dev Usage:
 *   Deploy to Ethereum (sender):
 *     forge script script/Deploy.s.sol:DeployRatingSystem --rpc-url $ETH_RPC_URL --broadcast --sig "deploySender()"
 *   
 *   Deploy to Arbitrum (consumer):
 *     forge script script/Deploy.s.sol:DeployRatingSystem --rpc-url $ARB_RPC_URL --broadcast --sig "deployConsumer()"
 */
contract DeployRatingSystem is Script {
    // Hyperlane Mailbox addresses
    // Mainnet: https://docs.hyperlane.xyz/docs/reference/addresses/deployments/mailbox
    address constant ETHEREUM_MAILBOX = 0xc005dc82818d67AF737725bD4bf75435d065D239;
    address constant ARBITRUM_MAILBOX = 0x979Ca5202784112f4738403dBec5D0F3B9daabB9;
    
    // Sepolia Testnet Mailbox
    address constant SEPOLIA_MAILBOX = 0xfFAEF09B3cd11D9b20d1a19bECca54EEC2884766;
    address constant ARBITRUM_SEPOLIA_MAILBOX = 0x598facE78a4302f11E3de0bee1894Da0b2Cb71F8;
    
    // Hyperlane domain IDs
    uint32 constant ETHEREUM_DOMAIN = 1;
    uint32 constant ARBITRUM_DOMAIN = 42161;
    uint32 constant SEPOLIA_DOMAIN = 11155111;
    uint32 constant ARBITRUM_SEPOLIA_DOMAIN = 421614;
    
    // Deployment addresses will be logged and used for consumer setup
    RatingSender public sender;
    RatingConsumer public consumer;
    
    /**
     * @notice Deploy RatingSender on Sepolia
     */
    function deploySepoliaSender() public {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        
        vm.startBroadcast(deployerPrivateKey);
        
        sender = new RatingSender(SEPOLIA_MAILBOX);
        
        console.log("=== RatingSender Deployed on Sepolia ===");
        console.log("Address:", address(sender));
        console.log("Mailbox:", SEPOLIA_MAILBOX);
        console.log("Owner:", sender.owner());
        console.log("\n>>> Save this address as SENDER_ADDRESS in .env <<<\n");
        
        vm.stopBroadcast();
    }
    
    /**
     * @notice Deploy RatingConsumer on Arbitrum Sepolia
     * @dev Requires SENDER_ADDRESS environment variable from Sepolia deployment
     */
    function deployArbitrumSepoliaConsumer() public {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address senderAddress = vm.envAddress("SENDER_ADDRESS");
        
        require(senderAddress != address(0), "SENDER_ADDRESS not set");
        
        vm.startBroadcast(deployerPrivateKey);
        
        consumer = new RatingConsumer(
            ARBITRUM_SEPOLIA_MAILBOX,
            SEPOLIA_DOMAIN,
            senderAddress
        );
        
        console.log("=== RatingConsumer Deployed on Arbitrum Sepolia ===");
        console.log("Address:", address(consumer));
        console.log("Mailbox:", ARBITRUM_SEPOLIA_MAILBOX);
        console.log("Source Chain Domain:", SEPOLIA_DOMAIN);
        console.log("Authorized Sender:", senderAddress);
        console.log("\n>>> Save this address as CONSUMER_ADDRESS in .env <<<\n");
        
        vm.stopBroadcast();
    }
    
    /**
     * @notice Deploy full system for testing on local fork
     * @dev Uses mock mailbox for integration testing
     */
    function deployLocalTest() public {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        
        vm.startBroadcast(deployerPrivateKey);
        
        // Deploy mock mailbox for testing
        MockMailbox mockMailbox = new MockMailbox();
        console.log("MockMailbox deployed at:", address(mockMailbox));
        
        // Deploy sender
        sender = new RatingSender(address(mockMailbox));
        console.log("RatingSender deployed at:", address(sender));
        
        // Deploy consumer
        consumer = new RatingConsumer(
            address(mockMailbox),
            ETHEREUM_DOMAIN,
            address(sender)
        );
        console.log("RatingConsumer deployed at:", address(consumer));
        
        vm.stopBroadcast();
    }
}

/**
 * @title ConfigureRatingSystem
 * @notice Post-deployment configuration script
 */
contract ConfigureRatingSystem is Script {
    /**
     * @notice Authorize raters on the sender contract
     * @dev Run after deploying sender
     */
    function authorizeRaters() public {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address senderAddress = vm.envAddress("SENDER_ADDRESS");
        address rater1 = vm.envAddress("RATER_1");
        address rater2 = vm.envAddress("RATER_2");
        
        RatingSender sender = RatingSender(senderAddress);
        
        vm.startBroadcast(deployerPrivateKey);
        
        sender.setAuthorizedRater(rater1, true);
        console.log("Authorized rater 1:", rater1);
        
        if (rater2 != address(0)) {
            sender.setAuthorizedRater(rater2, true);
            console.log("Authorized rater 2:", rater2);
        }
        
        vm.stopBroadcast();
    }
    
    /**
     * @notice Update authorized sender on consumer if needed
     */
    function updateAuthorizedSender() public {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address consumerAddress = vm.envAddress("CONSUMER_ADDRESS");
        address newSenderAddress = vm.envAddress("NEW_SENDER_ADDRESS");
        
        RatingConsumer consumer = RatingConsumer(consumerAddress);
        
        vm.startBroadcast(deployerPrivateKey);
        
        consumer.updateAuthorizedSender(newSenderAddress);
        console.log("Updated authorized sender to:", newSenderAddress);
        
        vm.stopBroadcast();
    }
}