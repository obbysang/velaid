// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {IVeilAidFactory} from "./interfaces/IVeilAidFactory.sol";
import {ISemaphoreVerifier} from "./interfaces/ISemaphoreVerifier.sol";
import {VeilAidCampaign} from "./campaigns/VeilAidCampaign.sol";
import {EligibilityRegistry} from "./registries/EligibilityRegistry.sol";
import {NullifierRegistry} from "./registries/NullifierRegistry.sol";
import {CampaignTreasury} from "./treasury/CampaignTreasury.sol";

/// @title VeilAidFactory
/// @notice Deploys aid campaigns and owns the shared registries and treasury.
///
/// The factory is the bootstrap point: it creates the `EligibilityRegistry`,
/// `NullifierRegistry` and `CampaignTreasury` once, then each campaign is an
/// independent `VeilAidCampaign` with its own budget, claim rules and
/// eligibility root.
contract VeilAidFactory is IVeilAidFactory {
    struct CreateCampaignParams {
        string name;
        address token;
        uint256 budget;
        uint256 claimAmount;
        uint256 merkleTreeDepth;
        uint256 startTime;
        uint256 endTime;
    }

    ISemaphoreVerifier public immutable verifier;
    address public immutable eligibilityRegistry;
    address public immutable nullifierRegistry;
    address public immutable treasury;

    uint256 public campaignCount;
    mapping(uint256 campaignId => address campaign) public campaigns;

    event CampaignCreated(
        uint256 indexed campaignId,
        address indexed campaign,
        address indexed owner,
        address token,
        string name,
        uint256 budget,
        uint256 claimAmount,
        uint256 startTime,
        uint256 endTime
    );

    error VeilAidFactory__ZeroAddress();
    error VeilAidFactory__InvalidCampaignParams();

    constructor(ISemaphoreVerifier _verifier) {
        if (address(_verifier) == address(0)) revert VeilAidFactory__ZeroAddress();

        verifier = _verifier;
        eligibilityRegistry = address(new EligibilityRegistry());
        nullifierRegistry = address(new NullifierRegistry());
        treasury = address(new CampaignTreasury());
    }

    /// @notice Creates a new aid campaign. `msg.sender` becomes the campaign
    /// owner (the institution) and is the only account allowed to update the
    /// eligibility root, close the campaign and refund undistributed funds.
    /// @return campaignId The id of the newly created campaign.
    function createCampaign(CreateCampaignParams calldata params) external returns (uint256 campaignId) {
        if (params.token == address(0)) revert VeilAidFactory__ZeroAddress();
        if (params.budget == 0 || params.claimAmount == 0) revert VeilAidFactory__InvalidCampaignParams();
        if (params.budget < params.claimAmount) revert VeilAidFactory__InvalidCampaignParams();
        if (params.merkleTreeDepth == 0) revert VeilAidFactory__InvalidCampaignParams();

        campaignId = ++campaignCount;

        VeilAidCampaign.Config memory cfg = VeilAidCampaign.Config({
            id: campaignId,
            name: params.name,
            token: params.token,
            budget: params.budget,
            claimAmount: params.claimAmount,
            merkleTreeDepth: params.merkleTreeDepth,
            startTime: params.startTime,
            endTime: params.endTime,
            owner: msg.sender
        });

        VeilAidCampaign campaign = new VeilAidCampaign(IVeilAidFactory(address(this)), cfg);
        campaigns[campaignId] = address(campaign);

        CampaignTreasury campaignTreasury = CampaignTreasury(treasury);
        campaignTreasury.registerToken(campaignId, params.token);

        emit CampaignCreated(
            campaignId, address(campaign), msg.sender, params.token, params.name, params.budget, params.claimAmount,
            params.startTime, params.endTime
        );
    }
}
