use types.{AuctionDatum, AuctionRedeemer, Bid, Close, CancelAuction}
use aiken/crypto.{VerificationKeyHash}
use aiken/interval.{Finite}
use cardano/address.{VerificationKey}
use aiken/collection/list         
use cardano/assets  
use cardano/assets.{PolicyId, AssetName}
use cardano/transaction.{InlineDatum, Output, Transaction, OutputReference}


fn paid_to(outputs: List<Output>, pkh: VerificationKeyHash) -> Int {
  outputs
    |> list.filter(
        fn(o) { o.address.payment_credential == VerificationKey(pkh) },
      )
    |> list.map(fn(o) { assets.lovelace_of(o.value) })
    |> list.foldl(0, fn(v, acc) { acc + v })
}

fn nft_sent_to(
  outputs: List<Output>,
  pkh: VerificationKeyHash,
  policy: PolicyId,
  name: AssetName,
) -> Bool {
  list.any(
    outputs,
    fn(o) {
      o.address.payment_credential == VerificationKey(pkh) &&
      assets.quantity_of(o.value, policy, name) == 1
    },
  )
}


validator auction_script {
	spend(
		datum_opt: Option<AuctionDatum>,
		redeemer: AuctionRedeemer,
		utxo_ref: OutputReference,
		self: Transaction
	) {
    expect Some(datum) = datum_opt
		
		when redeemer is {
			Bid -> {
				expect Finite(lower_limit) = self.validity_range.lower_bound.bound_type
				expect lower_limit < datum.deadline

				expect Some(own_input) = 
						list.find(self.inputs, fn(input) { input.output_reference == utxo_ref })
				let script_address = own_input.output.address

				expect Some(continuing_output) = 
						list.find(self.outputs, fn(output) { output.address == script_address })

				expect assets.quantity_of(continuing_output.value, datum.nft_policy, datum.nft_name) == 1

				expect InlineDatum(raw_datum) = continuing_output.datum
				expect new_datum: AuctionDatum = raw_datum

				expect new_datum.seller == datum.seller
				expect new_datum.nft_policy == datum.nft_policy
				expect new_datum.nft_name == datum.nft_name
				expect new_datum.deadline == datum.deadline
				expect new_datum.min_bid == datum.min_bid

				expect new_datum.highest_bid > datum.highest_bid
				expect new_datum.highest_bid >= datum.min_bid

				expect assets.lovelace_of(continuing_output.value) >= new_datum.highest_bid

				when datum.highest_bidder is {
						Some(prev_bidder) -> {
								expect paid_to(self.outputs, prev_bidder) >= datum.highest_bid
								True
						}
						None -> True
				}
			}

			Close -> {
				expect Some(winner) = datum.highest_bidder
				expect Finite(lower_limit) = self.validity_range.lower_bound.bound_type
				expect lower_limit >= datum.deadline
				expect list.has(self.extra_signatories, datum.seller) || list.has(self.extra_signatories, winner)
				expect nft_sent_to(self.outputs, winner, datum.nft_policy, datum.nft_name)
				expect paid_to(self.outputs, datum.seller) >= datum.highest_bid

				True
			}

			CancelAuction -> {
				expect datum.highest_bidder == None
				expect Finite(lower_limit) = self.validity_range.lower_bound.bound_type
				expect lower_limit < datum.deadline
				expect list.has(self.extra_signatories, datum.seller)
				expect nft_sent_to(self.outputs, datum.seller, datum.nft_policy, datum.nft_name)

				True
			}
		}
	}
}