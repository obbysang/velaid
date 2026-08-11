// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {IVeilAidFactory} from "../interfaces/IVeilAidFactory.sol";

/// @title EligibilityRegistry
/// @notice Stores the Semaphore Merkle root that defines "who is eligible" for
/// each campaign. The root is a public commitment over the set of eligible
/// students; it reveals nothing about individual members.
contract EligibilityRegistry {
    IVeilAidFactory public immutable factory;

    mapping(uint256 campaignId => uint256 root) public campaignRoots;

    event EligibilityRootUpdated(uint256 indexed campaignId, uint256 root);

    modifier onlyCampaign(uint256 campaignId) {
        require(factory.campaigns(campaignId) == msg.sender, "EligibilityRegistry: not the campaign contract");
        _;
    }

    constructor() {
        factory = IVeilAidFactory(msg.sender);
    }

    /// @notice Sets (or rotates) the eligibility root for a campaign.
    /// @dev Only callable by the campaign contract, which restricts the root
    /// update to the campaign owner (the institution).
    function setRoot(uint256 campaignId, uint256 root) external onlyCampaign(campaignId) {
        require(root != 0, "EligibilityRegistry: root is zero");
        campaignRoots[campaignId] = root;
        emit EligibilityRootUpdated(campaignId, root);
    }

    function getRoot(uint256 campaignId) external view returns (uint256) {
        return campaignRoots[campaignId];
    }

    /// @notice True when a campaign has an active eligibility root.
    function isConfigured(uint256 campaignId) external view returns (bool) {
        return campaignRoots[campaignId] != 0;
    }
}
