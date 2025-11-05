// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title IInterchainSecurityModule
 * @notice Interface for Hyperlane ISM (security validation)
 */
interface IInterchainSecurityModule {
    enum Types {
        UNUSED,
        ROUTING,
        AGGREGATION,
        LEGACY_MULTISIG,
        MERKLE_ROOT_MULTISIG,
        MESSAGE_ID_MULTISIG,
        NULL,
        CCIP_READ,
        TRUSTED_RELAYER,
        OPTIMISTIC
    }
    
    function moduleType() external view returns (uint8);
    
    function verify(
        bytes calldata metadata,
        bytes calldata message
    ) external returns (bool);
}

