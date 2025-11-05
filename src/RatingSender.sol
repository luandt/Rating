// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./interfaces/IMailbox.sol";

/**
 * @title RatingSender
 * @notice Sends cross-chain credit ratings via Hyperlane from Ethereum
 * @dev Source contract for transmitting borrower ratings to destination chains
 */
contract RatingSender {
    // ============ State Variables ============
    
    IMailbox public immutable mailbox;
    
    // Access control
    mapping(address => bool) public authorizedRaters;
    address public owner;
    
    // Message tracking for monitoring
    uint256 public messageCount;
    mapping(bytes32 => bool) public sentMessages;
    
    // ============ Events ============
    
    event RatingSent(
        address indexed borrower,
        uint8 score,
        uint32 indexed destinationDomain,
        bytes32 indexed messageId,
        uint256 timestamp
    );
    
    event RaterAuthorized(address indexed rater, bool authorized);
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    
    // ============ Errors ============
    
    error Unauthorized();
    error InvalidRating();
    error InvalidDestination();
    error MessageAlreadySent();
    
    // ============ Modifiers ============
    
    modifier onlyAuthorizedRater() {
        if (!authorizedRaters[msg.sender]) revert Unauthorized();
        _;
    }
    
    modifier onlyOwner() {
        if (msg.sender != owner) revert Unauthorized();
        _;
    }
    
    // ============ Constructor ============
    
    constructor(address _mailbox) {
        mailbox = IMailbox(_mailbox);
        owner = msg.sender;
        authorizedRaters[msg.sender] = true; // Owner is automatically authorized
    }
    
    // ============ External Functions ============
    
    /**
     * @notice Send a rating update to a destination chain
     * @dev Only callable by authorized raters
     * @param borrower Address of the borrower being rated
     * @param score Credit rating score (0-100)
     * @param destinationDomain Hyperlane domain ID of destination chain
     * @param recipientAddress Address of RatingConsumer on destination chain
     * @return messageId Hyperlane message ID for tracking
     */
    function sendRating(
        address borrower,
        uint8 score,
        uint32 destinationDomain,
        address recipientAddress
    ) external onlyAuthorizedRater returns (bytes32 messageId) {
        // Validation: Score must be 0-100
        if (score > 100) revert InvalidRating();
        
        // Validation: Recipient must be valid
        if (recipientAddress == address(0)) revert InvalidDestination();
        
        // Create unique message identifier for replay protection
        messageId = keccak256(
            abi.encodePacked(
                borrower,
                score,
                block.timestamp,
                block.number,
                messageCount
            )
        );
        
        // Ensure message hasn't been sent (additional safety check)
        if (sentMessages[messageId]) revert MessageAlreadySent();
        
        // Encode message payload
        bytes memory payload = abi.encode(
            borrower,
            score,
            block.timestamp,
            messageId
        );
        
        // Send message via Hyperlane Mailbox
        // Note: In production, would need to handle gas payment for destination execution
        bytes32 hyperlaneMessageId = mailbox.dispatch(
            destinationDomain,
            bytes32(uint256(uint160(recipientAddress))),
            payload
        );
        
        // Track sent message
        sentMessages[messageId] = true;
        messageCount++;
        
        emit RatingSent(
            borrower,
            score,
            destinationDomain,
            hyperlaneMessageId,
            block.timestamp
        );
        
        return hyperlaneMessageId;
    }
    
    /**
     * @notice Send rating updates to multiple borrowers in batch
     * @dev Gas-efficient batch operation for multiple ratings
     * @param borrowers Array of borrower addresses
     * @param scores Array of corresponding rating scores
     * @param destinationDomain Target chain domain ID
     * @param recipientAddress RatingConsumer address on destination
     * @return messageIds Array of Hyperlane message IDs
     */
    function sendRatingBatch(
        address[] calldata borrowers,
        uint8[] calldata scores,
        uint32 destinationDomain,
        address recipientAddress
    ) external onlyAuthorizedRater returns (bytes32[] memory messageIds) {
        uint256 length = borrowers.length;
        require(length == scores.length, "Array length mismatch");
        
        messageIds = new bytes32[](length);
        
        for (uint256 i = 0; i < length; i++) {
            messageIds[i] = this.sendRating(
                borrowers[i],
                scores[i],
                destinationDomain,
                recipientAddress
            );
        }
        
        return messageIds;
    }
    
    /**
     * @notice Authorize or revoke rater permissions
     * @dev Only callable by contract owner
     * @param rater Address to authorize/revoke
     * @param authorized True to authorize, false to revoke
     */
    function setAuthorizedRater(address rater, bool authorized) external onlyOwner {
        authorizedRaters[rater] = authorized;
        emit RaterAuthorized(rater, authorized);
    }
    
    /**
     * @notice Transfer contract ownership
     * @param newOwner Address of new owner
     */
    function transferOwnership(address newOwner) external onlyOwner {
        require(newOwner != address(0), "Invalid owner address");
        address previousOwner = owner;
        owner = newOwner;
        emit OwnershipTransferred(previousOwner, newOwner);
    }
    
    /**
     * @notice Quote the gas payment required for cross-chain message
     * @dev Helps raters estimate costs before sending
     * @param destinationDomain Target chain domain ID
     * @param recipientAddress Recipient address on destination
     * @param payload Message payload
     * @return gasPayment Required payment amount
     */
    function quoteDispatch(
        uint32 destinationDomain,
        address recipientAddress,
        bytes calldata payload
    ) external view returns (uint256 gasPayment) {
        return mailbox.quoteDispatch(
            destinationDomain,
            bytes32(uint256(uint160(recipientAddress))),
            payload
        );
    }
}