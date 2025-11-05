// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./interfaces/IMailbox.sol";

/**
 * @title RatingConsumer
 * @notice Receives cross-chain credit ratings via Hyperlane on Arbitrum
 * @dev Consumes ratings to provide dynamic LTV ratios for Aave integration
 */
contract RatingConsumer {
    // ============ State Variables ============
    
    IMailbox public immutable mailbox;
    uint32 public immutable sourceChainDomain; // Ethereum domain ID
    address public authorizedSender; // Ethereum rating sender address

    address public owner;

    // Rating storage: borrower => RatingData
    mapping(address => RatingData) public ratings;
    
    // Security parameters
    uint256 public constant MAX_RATING_AGE = 7 days;
    uint256 public constant DEFAULT_LTV = 40; // Conservative default: 40%
    
    // LTV tier thresholds
    uint256 public constant TIER_1_THRESHOLD = 80; // 75% LTV
    uint256 public constant TIER_2_THRESHOLD = 50; // 60% LTV
    // < 50 = 40% LTV
    
    struct RatingData {
        uint8 score; // 0-100
        uint256 timestamp;
        uint256 blockNumber;
        bytes32 messageId; // For replay protection
    }
    
    // ============ Events ============
    
    event RatingUpdated(
        address indexed borrower,
        uint8 score,
        uint256 timestamp,
        bytes32 messageId
    );
    
    event AuthorizedSenderUpdated(address indexed oldSender, address indexed newSender);
    
    // ============ Errors ============
    
    error UnauthorizedMailbox();
    error UnauthorizedSender();
    error InvalidRating();
    error StaleRating();
    error ReplayedMessage();
    error UnauthorizedOwner();

    // modifier to only allow the owner to call the function
    modifier onlyOwner() {
        if (msg.sender != owner) revert UnauthorizedOwner();
        _;
    }
    
    // ============ Constructor ============
    
    constructor(
        address _mailbox,
        uint32 _sourceChainDomain,
        address _authorizedSender
    ) {
        mailbox = IMailbox(_mailbox);
        sourceChainDomain = _sourceChainDomain;
        authorizedSender = _authorizedSender;
    }
    
    // ============ External Functions ============
    
    /**
     * @notice Handle incoming cross-chain rating message
     * @dev Called by Hyperlane Mailbox after message verification
     * @param _origin Source chain domain ID
     * @param _sender Address of sender on source chain
     * @param _body Encoded rating data
     */
    function handle(
        uint32 _origin,
        bytes32 _sender,
        bytes calldata _body
    ) external {
        // Security check 1: Only accept calls from Hyperlane Mailbox
        if (msg.sender != address(mailbox)) revert UnauthorizedMailbox();
        
        // Security check 2: Verify message origin chain
        if (_origin != sourceChainDomain) revert UnauthorizedSender();
        
        // Security check 3: Verify sender is authorized
        if (_sender != bytes32(uint256(uint160(authorizedSender)))) {
            revert UnauthorizedSender();
        }
        
        // Decode message body
        (address borrower, uint8 score, uint256 timestamp, bytes32 messageId) = 
            abi.decode(_body, (address, uint8, uint256, bytes32));
        
        // Security check 4: Validate rating score range
        if (score > 100) revert InvalidRating();
        
        // Security check 5: Reject stale ratings
        if (block.timestamp > timestamp + MAX_RATING_AGE) {
            revert StaleRating();
        }
        
        // Security check 6: Replay protection
        // Ensure we haven't processed this exact message before
        if (ratings[borrower].messageId == messageId && messageId != bytes32(0)) {
            revert ReplayedMessage();
        }
        
        // Store rating data
        ratings[borrower] = RatingData({
            score: score,
            timestamp: timestamp,
            blockNumber: block.number,
            messageId: messageId
        });
        
        emit RatingUpdated(borrower, score, timestamp, messageId);
    }
    
    /**
     * @notice Get dynamic LTV ratio for a borrower based on credit rating
     * @dev Called by Aave or other lending protocols
     * @param borrower Address of the borrower
     * @return ltv Loan-to-Value ratio (percentage, e.g., 75 = 75%)
     */
    function getBorrowerLTV(address borrower) external view returns (uint256 ltv) {
        RatingData memory rating = ratings[borrower];
        
        // Case 1: No rating exists - return conservative default
        if (rating.timestamp == 0) {
            return DEFAULT_LTV;
        }
        
        // Case 2: Rating is stale - return conservative default
        if (block.timestamp > rating.timestamp + MAX_RATING_AGE) {
            return DEFAULT_LTV;
        }
        
        // Case 3: Valid rating - return tier-based LTV
        if (rating.score >= TIER_1_THRESHOLD) {
            return 75; // High rating: 75% LTV
        } else if (rating.score >= TIER_2_THRESHOLD) {
            return 60; // Medium rating: 60% LTV
        } else {
            return 40; // Low rating: 40% LTV
        }
    }
    
    /**
     * @notice Get raw rating data for a borrower
     * @param borrower Address of the borrower
     * @return RatingData struct containing score, timestamp, block, and messageId
     */
    function getRating(address borrower) external view returns (RatingData memory) {
        return ratings[borrower];
    }
    
    /**
     * @notice Update authorized sender address
     * @dev Should be called through governance in production
     * @param _newSender New authorized sender address on source chain
     */
    function updateAuthorizedSender(address _newSender) external onlyOwner{
        // NOTE: In production, this should be protected by governance/multisig 
        // Simplified for assessment purposes
        address oldSender = authorizedSender;
        authorizedSender = _newSender;
        emit AuthorizedSenderUpdated(oldSender, _newSender);
    }
}