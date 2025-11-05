// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "./interfaces/IMailbox.sol";

/**
 * @title MockMailbox
 * @notice Mock implementation of Hyperlane Mailbox for testing
 */
contract MockMailbox is IMailbox {
    uint256 public messageCount;
    mapping(bytes32 => bool) public processedMessages;
    
    event Dispatch(
        uint32 indexed destinationDomain,
        bytes32 indexed recipientAddress,
        bytes messageBody,
        bytes32 messageId
    );
    
    event MessageProcessed(
        uint32 indexed origin,
        bytes32 indexed sender,
        address indexed recipient,
        bytes messageBody
    );
    
    function dispatch(
        uint32 destinationDomain,
        bytes32 recipientAddress,
        bytes calldata messageBody
    ) external payable returns (bytes32 messageId) {
        messageId = keccak256(
            abi.encodePacked(
                destinationDomain,
                recipientAddress,
                messageBody,
                messageCount++
            )
        );
        
        emit Dispatch(destinationDomain, recipientAddress, messageBody, messageId);
        return messageId;
    }
    
    function quoteDispatch(
        uint32 /* destinationDomain */,
        bytes32 /* recipientAddress */,
        bytes calldata /* messageBody */
    ) external pure returns (uint256 fee) {
        // Mock: return fixed fee for testing
        return 0.001 ether;
    }
    
    /**
     * @notice Simulate message delivery to recipient contract
     * @dev Helper function for testing - simulates Hyperlane relayer delivery
     */
    function processMessage(
        uint32 origin,
        bytes32 sender,
        address recipient,
        bytes calldata messageBody
    ) external {
        // Call the recipient's handle function
        (bool success, ) = recipient.call(
            abi.encodeWithSignature(
                "handle(uint32,bytes32,bytes)",
                origin,
                sender,
                messageBody
            )
        );
        require(success, "Message processing failed");
        
        emit MessageProcessed(origin, sender, recipient, messageBody);
    }
}