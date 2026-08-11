// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {IVeilAidFactory} from "../interfaces/IVeilAidFactory.sol";

/// @title NullifierRegistry
/// @notice Prevents the same anonymous identity from claiming a campaign more
/// than once. The registry only stores `nullifierHash` values, which are
/// irreversible and reveal nothing about the claimant.
contract NullifierRegistry {
    IVeilAidFactory public immutable factory;

    mapping(uint256 campaignId => mapping(uint256 nullifierHash => bool used)) public usedNullifiers;

    event NullifierUsed(uint256 indexed campaignId, uint256 nullifierHash);

    modifier onlyCampaign(uint256 campaignId) {
        require(factory.campaigns(campaignId) == msg.sender, "NullifierRegistry: not the campaign contract");
        _;
    }

    constructor() {
        factory = IVeilAidFactory(msg.sender);
    }

    /// @notice Marks a nullifier as used if it is still fresh.
    /// @return False if the nullifier was already used, otherwise True.
    function useNullifier(uint256 campaignId, uint256 nullifierHash) external onlyCampaign(campaignId) returns (bool) {
        if (usedNullifiers[campaignId][nullifierHash]) {
            return false;
        }
        usedNullifiers[campaignId][nullifierHash] = true;
        emit NullifierUsed(campaignId, nullifierHash);
        return true;
    }

    function isNullifierUsed(uint256 campaignId, uint256 nullifierHash) external view returns (bool) {
        return usedNullifiers[campaignId][nullifierHash];
    }
}
