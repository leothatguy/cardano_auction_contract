use aiken/crypto.{VerificationKeyHash}
use cardano/assets.{PolicyId, AssetName}

pub type AuctionDatum {
	seller: VerificationKeyHash,
	nft_policy: PolicyId,
	nft_name: AssetName,
	min_bid: Int,
	highest_bid: Int,
	highest_bidder: Option<VerificationKeyHash>,
	deadline: Int,
}

pub type AuctionRedeemer {
	Bid
	Close
	CancelAuction
}