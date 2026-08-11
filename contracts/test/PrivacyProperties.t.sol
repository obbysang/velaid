// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {Setup} from "./base/Setup.t.sol";
import {VeilAidCampaign} from "src/campaigns/VeilAidCampaign.sol";
import {Vm} from "forge-std/Vm.sol";

/// @notice These tests mirror the "privacy verification panel" from the spec:
/// the five properties a judge should be able to check independently.
contract PrivacyProperties is Setup {
    function test_IdentityUnlinkability_NoLogRevealsIdentityWallet() public {
        (uint256 campaignId, VeilAidCampaign campaign) = _createCampaign(institution);
        _fund(campaignId, institution, BUDGET);
        uint256 root = _setEligibility(campaign);

        uint256 nullifierA = uint256(keccak256(abi.encodePacked("secret-a", campaignId)));
        uint256[8] memory points = _proofFor(root, nullifierA, freshWalletA, campaign.externalNullifier());

        vm.warp(startTime + 1 days);

        vm.recordLogs();
        vm.prank(freshWalletA);
        campaign.claim(nullifierA, freshWalletA, points);

        Vm.Log[] memory logs = vm.getRecordedLogs();
        for (uint256 i = 0; i < logs.length; i++) {
            for (uint256 j = 0; j < logs[i].topics.length; j++) {
                assertNotEq(
                    address(uint160(uint256(logs[i].topics[j]))),
                    identityWalletA,
                    "identity wallet leaked into an event topic"
                );
            }
        }

        assertNotEq(identityWalletA, freshWalletA, "identity and payout wallets must differ");
    }

    function test_DoubleClaim_SameNullifierRejected() public {
        (uint256 campaignId, VeilAidCampaign campaign) = _createCampaign(institution);
        _fund(campaignId, institution, BUDGET);
        uint256 root = _setEligibility(campaign);

        uint256 nullifierA = uint256(keccak256(abi.encodePacked("secret-a", campaignId)));
        uint256 scope = campaign.externalNullifier();
        uint256[8] memory points = _proofFor(root, nullifierA, freshWalletA, scope);

        vm.warp(startTime + 1 days);

        vm.prank(freshWalletA);
        campaign.claim(nullifierA, freshWalletA, points);

        vm.expectRevert(VeilAidCampaign.Campaign__NullifierUsed.selector);
        vm.prank(freshWalletA);
        campaign.claim(nullifierA, freshWalletA, points);

        assertEq(campaign.totalClaims(), 1);
    }

    function test_InvalidEligibility_NonMemberRejected() public {
        (uint256 campaignId, VeilAidCampaign campaign) = _createCampaign(institution);
        _fund(campaignId, institution, BUDGET);
        _setEligibility(campaign);

        uint256 nullifierEvil = uint256(keccak256(abi.encodePacked("not-a-member", campaignId)));
        uint256 attackerRoot = uint256(keccak256("attacker-own-tree"));
        uint256[8] memory points = _proofFor(attackerRoot, nullifierEvil, freshWalletA, campaign.externalNullifier());

        vm.warp(startTime + 1 days);

        vm.expectRevert(VeilAidCampaign.Campaign__InvalidProof.selector);
        vm.prank(freshWalletA);
        campaign.claim(nullifierEvil, freshWalletA, points);
    }

    function test_CampaignIsolation_ProofDoesNotCrossCampaigns() public {
        (uint256 campaignIdA, VeilAidCampaign campaignA) = _createCampaign(institution);
        (uint256 campaignIdB, VeilAidCampaign campaignB) = _createCampaign(institution);
        _fund(campaignIdA, institution, BUDGET);
        _fund(campaignIdB, stranger, BUDGET);
        uint256 rootA = _setEligibility(campaignA);
        _setEligibility(campaignB);

        uint256 nullifierA = uint256(keccak256(abi.encodePacked("secret-a", campaignIdA)));
        uint256 scopeA = campaignA.externalNullifier();
        uint256[8] memory points = _proofFor(rootA, nullifierA, freshWalletA, scopeA);

        vm.warp(startTime + 1 days);

        vm.prank(freshWalletA);
        campaignA.claim(nullifierA, freshWalletA, points);

        vm.expectRevert(VeilAidCampaign.Campaign__InvalidProof.selector);
        vm.prank(freshWalletA);
        campaignB.claim(nullifierA, freshWalletA, points);

        assertEq(campaignA.totalClaims(), 1);
        assertEq(campaignB.totalClaims(), 0);
    }

    function test_AmountManipulation_ClaimAmountIsFixed() public {
        (uint256 campaignId, VeilAidCampaign campaign) = _createCampaign(institution);
        _fund(campaignId, institution, BUDGET);
        uint256 root = _setEligibility(campaign);

        uint256 nullifierA = uint256(keccak256(abi.encodePacked("secret-a", campaignId)));
        uint256[8] memory points = _proofFor(root, nullifierA, freshWalletA, campaign.externalNullifier());

        vm.warp(startTime + 1 days);

        vm.prank(freshWalletA);
        campaign.claim(nullifierA, freshWalletA, points);

        uint256 received = usdc.balanceOf(freshWalletA);
        assertEq(received, CLAIM_AMOUNT, "claim must pay exactly the fixed per-person amount");
        assertEq(usdc.balanceOf(freshWalletA), _claim(campaign, 1).amount);
    }

    function test_RecipientRedirect_ProofBoundToRecipient() public {
        (uint256 campaignId, VeilAidCampaign campaign) = _createCampaign(institution);
        _fund(campaignId, institution, BUDGET);
        uint256 root = _setEligibility(campaign);

        uint256 nullifierA = uint256(keccak256(abi.encodePacked("secret-a", campaignId)));
        uint256[8] memory points = _proofFor(root, nullifierA, freshWalletA, campaign.externalNullifier());

        vm.warp(startTime + 1 days);

        vm.expectRevert(VeilAidCampaign.Campaign__InvalidProof.selector);
        vm.prank(freshWalletB);
        campaign.claim(nullifierA, freshWalletB, points);
    }
}
