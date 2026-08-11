// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {Setup} from "./base/Setup.t.sol";
import {VeilAidCampaign} from "src/campaigns/VeilAidCampaign.sol";

contract Permissions is Setup {
    function test_OnlyOwnerCanUpdateEligibilityRoot() public {
        (, VeilAidCampaign campaign) = _createCampaign(institution);

        uint256 root = uint256(keccak256("some-root"));
        vm.expectRevert(VeilAidCampaign.Campaign__NotOwner.selector);
        vm.prank(stranger);
        campaign.updateEligibilityRoot(root);
    }

    function test_Claim_WithoutRootReverts() public {
        (uint256 campaignId, VeilAidCampaign campaign) = _createCampaign(institution);
        _fund(campaignId, institution, BUDGET);

        uint256 nullifierA = uint256(keccak256(abi.encodePacked("secret-a", campaignId)));
        uint256[8] memory points = _proofFor(0, nullifierA, freshWalletA, campaign.externalNullifier());

        vm.warp(startTime + 1 days);

        vm.expectRevert(VeilAidCampaign.Campaign__RootNotSet.selector);
        vm.prank(freshWalletA);
        campaign.claim(nullifierA, freshWalletA, points);
    }

    function test_Claim_BeforeStartReverts() public {
        (uint256 campaignId, VeilAidCampaign campaign) = _createCampaign(institution);
        _fund(campaignId, institution, BUDGET);
        uint256 root = _setEligibility(campaign);

        uint256 nullifierA = uint256(keccak256(abi.encodePacked("secret-a", campaignId)));
        uint256[8] memory points = _proofFor(root, nullifierA, freshWalletA, campaign.externalNullifier());

        vm.expectRevert(VeilAidCampaign.Campaign__NotInWindow.selector);
        vm.prank(freshWalletA);
        campaign.claim(nullifierA, freshWalletA, points);
    }

    function test_Claim_AfterEndReverts() public {
        (uint256 campaignId, VeilAidCampaign campaign) = _createCampaign(institution);
        _fund(campaignId, institution, BUDGET);
        uint256 root = _setEligibility(campaign);

        uint256 nullifierA = uint256(keccak256(abi.encodePacked("secret-a", campaignId)));
        uint256[8] memory points = _proofFor(root, nullifierA, freshWalletA, campaign.externalNullifier());

        vm.warp(endTime + 1);

        vm.expectRevert(VeilAidCampaign.Campaign__NotInWindow.selector);
        vm.prank(freshWalletA);
        campaign.claim(nullifierA, freshWalletA, points);
    }

    function test_Claim_ToZeroAddressReverts() public {
        (uint256 campaignId, VeilAidCampaign campaign) = _createCampaign(institution);
        _fund(campaignId, institution, BUDGET);
        uint256 root = _setEligibility(campaign);

        uint256 nullifierA = uint256(keccak256(abi.encodePacked("secret-a", campaignId)));
        uint256[8] memory points = _proofFor(root, nullifierA, address(0), campaign.externalNullifier());

        vm.warp(startTime + 1 days);

        vm.expectRevert(VeilAidCampaign.Campaign__ZeroRecipient.selector);
        vm.prank(relayer);
        campaign.claim(nullifierA, address(0), points);
    }

    function test_Close_OnlyOwnerAndAfterEnd() public {
        (, VeilAidCampaign campaign) = _createCampaign(institution);

        vm.expectRevert(VeilAidCampaign.Campaign__NotInWindow.selector);
        vm.prank(institution);
        campaign.close();

        vm.expectRevert(VeilAidCampaign.Campaign__NotOwner.selector);
        vm.warp(endTime + 1);
        vm.prank(stranger);
        campaign.close();

        vm.prank(institution);
        campaign.close();
        assertTrue(campaign.closed());
    }

    function test_Refund_AfterClose() public {
        (uint256 campaignId, VeilAidCampaign campaign) = _createCampaign(institution);
        _fund(campaignId, institution, BUDGET);
        uint256 root = _setEligibility(campaign);

        uint256 nullifierA = uint256(keccak256(abi.encodePacked("secret-a", campaignId)));
        uint256[8] memory points = _proofFor(root, nullifierA, freshWalletA, campaign.externalNullifier());

        vm.warp(startTime + 1 days);
        vm.prank(freshWalletA);
        campaign.claim(nullifierA, freshWalletA, points);

        vm.warp(endTime + 1);
        vm.prank(institution);
        campaign.close();

        uint256 remaining = treasury.balanceOf(campaignId);
        assertEq(remaining, BUDGET - CLAIM_AMOUNT);

        vm.prank(institution);
        campaign.refund(institution, remaining);
        assertEq(usdc.balanceOf(institution), BUDGET - CLAIM_AMOUNT);
    }

    function test_Refund_BeforeCloseReverts() public {
        (uint256 campaignId, VeilAidCampaign campaign) = _createCampaign(institution);
        _fund(campaignId, institution, BUDGET);

        vm.expectRevert(VeilAidCampaign.Campaign__Closed.selector);
        vm.prank(institution);
        campaign.refund(institution, CLAIM_AMOUNT);
    }

    function test_ThirdPartyCannotCallTreasuryDirectly() public {
        (uint256 campaignId,) = _createCampaign(institution);

        vm.prank(stranger);
        vm.expectRevert();
        treasury.payout(campaignId, stranger, CLAIM_AMOUNT);

        vm.prank(stranger);
        vm.expectRevert();
        treasury.deposit(campaignId, stranger, CLAIM_AMOUNT);
    }

    function test_ThirdPartyCannotSetEligibilityThroughRegistry() public {
        (uint256 campaignId,) = _createCampaign(institution);

        vm.expectRevert();
        vm.prank(stranger);
        eligibilityRegistry.setRoot(campaignId, 123);
    }
}
