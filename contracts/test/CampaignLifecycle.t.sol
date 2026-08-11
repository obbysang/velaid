// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {Setup} from "./base/Setup.t.sol";
import {VeilAidCampaign} from "src/campaigns/VeilAidCampaign.sol";
import {CampaignTreasury} from "src/treasury/CampaignTreasury.sol";

contract CampaignLifecycle is Setup {
    function test_CreateCampaign_SetsConfig() public {
        (uint256 campaignId, VeilAidCampaign campaign) = _createCampaign(institution);
        VeilAidCampaign.Config memory cfg = _config(campaign);

        assertEq(campaignId, 1);
        assertEq(cfg.id, campaignId);
        assertEq(cfg.owner, institution);
        assertEq(cfg.token, address(usdc));
        assertEq(cfg.budget, BUDGET);
        assertEq(cfg.claimAmount, CLAIM_AMOUNT);
        assertEq(cfg.merkleTreeDepth, TREE_DEPTH);
        assertEq(cfg.startTime, startTime);
        assertEq(cfg.endTime, endTime);
        assertFalse(campaign.closed());
    }

    function test_Fund_TracksTotalFunded() public {
        (uint256 campaignId, VeilAidCampaign campaign) = _createCampaign(institution);

        _fund(campaignId, institution, BUDGET);

        assertEq(campaign.totalFunded(), BUDGET);
        assertEq(treasury.balanceOf(campaignId), BUDGET);
    }

    function test_Fund_OverBudgetReverts() public {
        (uint256 campaignId, VeilAidCampaign campaign) = _createCampaign(institution);

        _fund(campaignId, institution, BUDGET);
        vm.startPrank(institution);
        usdc.approve(address(treasury), 1);
        vm.expectRevert(VeilAidCampaign.Campaign__BudgetExceeded.selector);
        campaign.fund(1);
        vm.stopPrank();
    }

    function test_Claim_HappyPath() public {
        (uint256 campaignId, VeilAidCampaign campaign) = _createCampaign(institution);
        _fund(campaignId, institution, BUDGET);
        uint256 root = _setEligibility(campaign);

        uint256 nullifierA = uint256(keccak256(abi.encodePacked("secret-a", campaignId)));
        uint256 scope = campaign.externalNullifier();
        uint256[8] memory points = _proofFor(root, nullifierA, freshWalletA, scope);

        vm.warp(startTime + 1 days);

        vm.prank(freshWalletA);
        uint256 claimId = campaign.claim(nullifierA, freshWalletA, points);

        assertEq(claimId, 1);
        assertEq(campaign.totalClaims(), 1);
        assertEq(campaign.totalDistributed(), CLAIM_AMOUNT);
        assertEq(usdc.balanceOf(freshWalletA), CLAIM_AMOUNT);
        assertEq(treasury.balanceOf(campaignId), BUDGET - CLAIM_AMOUNT);
        assertTrue(nullifierRegistry.isNullifierUsed(campaignId, nullifierA));
        assertEq(_claim(campaign, claimId).recipient, freshWalletA);
    }

    function test_Claim_AnyoneMayRelay() public {
        (uint256 campaignId, VeilAidCampaign campaign) = _createCampaign(institution);
        _fund(campaignId, institution, BUDGET);
        uint256 root = _setEligibility(campaign);

        uint256 nullifierA = uint256(keccak256(abi.encodePacked("secret-a", campaignId)));
        uint256[8] memory points = _proofFor(root, nullifierA, freshWalletA, campaign.externalNullifier());

        vm.warp(startTime + 1 days);

        vm.prank(relayer);
        campaign.claim(nullifierA, freshWalletA, points);

        assertEq(usdc.balanceOf(freshWalletA), CLAIM_AMOUNT);
    }

    function test_Explorer_AggregateViewRevealsNoIdentity() public {
        (uint256 campaignId, VeilAidCampaign campaign) = _createCampaign(institution);
        _fund(campaignId, institution, BUDGET);
        uint256 root = _setEligibility(campaign);

        uint256 nullifierA = uint256(keccak256(abi.encodePacked("secret-a", campaignId)));
        uint256 nullifierB = uint256(keccak256(abi.encodePacked("secret-b", campaignId)));
        uint256 scope = campaign.externalNullifier();

        vm.warp(startTime + 1 days);

        vm.prank(freshWalletA);
        campaign.claim(nullifierA, freshWalletA, _proofFor(root, nullifierA, freshWalletA, scope));
        vm.prank(freshWalletB);
        campaign.claim(nullifierB, freshWalletB, _proofFor(root, nullifierB, freshWalletB, scope));

        assertEq(campaign.totalClaims(), 2);
        assertEq(campaign.totalDistributed(), 2 * CLAIM_AMOUNT);
        assertEq(campaign.availableBalance(), BUDGET - 2 * CLAIM_AMOUNT);
        assertEq(campaign.totalFunded(), BUDGET);

        assertFalse(nullifierRegistry.isNullifierUsed(campaignId, 0));
        assertTrue(nullifierRegistry.isNullifierUsed(campaignId, nullifierA));
        assertTrue(nullifierRegistry.isNullifierUsed(campaignId, nullifierB));
    }

    function test_Claim_EntireBudget() public {
        (uint256 campaignId, VeilAidCampaign campaign) = _createCampaign(institution);
        _fund(campaignId, institution, BUDGET);
        uint256 root = _setEligibility(campaign);
        uint256 scope = campaign.externalNullifier();

        vm.warp(startTime + 1 days);

        uint256 claims = BUDGET / CLAIM_AMOUNT;
        for (uint256 i = 1; i <= claims; i++) {
            uint256 nullifier = uint256(keccak256(abi.encodePacked("student", i, campaignId)));
            vm.prank(freshWalletA);
            campaign.claim(nullifier, freshWalletA, _proofFor(root, nullifier, freshWalletA, scope));
        }

        assertEq(campaign.totalClaims(), claims);
        assertEq(campaign.totalDistributed(), BUDGET);
        assertEq(treasury.balanceOf(campaignId), 0);
    }

    function test_Claim_InsufficientFundsReverts() public {
        (uint256 campaignId, VeilAidCampaign campaign) = _createCampaign(institution);
        _fund(campaignId, institution, CLAIM_AMOUNT / 2);
        uint256 root = _setEligibility(campaign);

        uint256 nullifierA = uint256(keccak256(abi.encodePacked("secret-a", campaignId)));
        uint256[8] memory points = _proofFor(root, nullifierA, freshWalletA, campaign.externalNullifier());

        vm.warp(startTime + 1 days);

        vm.expectRevert(VeilAidCampaign.Campaign__InsufficientFunds.selector);
        vm.prank(freshWalletA);
        campaign.claim(nullifierA, freshWalletA, points);
    }
}
