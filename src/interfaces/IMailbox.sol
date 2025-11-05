// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title IMailbox
 * @notice Simplified Hyperlane Mailbox interface for cross-chain messaging
 */
interface IMailbox {
    function dispatch(
        uint32 destinationDomain,
        bytes32 recipientAddress,
        bytes calldata messageBody
    ) external payable returns (bytes32 messageId);
    
    function quoteDispatch(
        uint32 destinationDomain,
        bytes32 recipientAddress,
        bytes calldata messageBody
    ) external view returns (uint256 fee);
}

