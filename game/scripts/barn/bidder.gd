class_name Bidder
extends RefCounted
## Someone in the seats with a buyer number. Auction asks them each time the price
## changes whether, and how soon, they'll take it. (You're one too: your bids come from
## the button, not from here.)

var number := 0  ## the buyer number the ringmen call
var you := false
var limit := 0.0  ## the most they'll pay, $/cwt or $/head
var open_share := 0.88  ## while the auctioneer's coming down, they start it no higher than this share of their limit
var quickness := Vector2(0.15, 0.6)  ## how soon they answer an ask, in shares of a beat
var many := false  ## the crowd: a lot of buyers bidding as one, so against each other too (it takes an ask over its own bid)


## How long after an ask this bidder takes it (seconds), or INF if they won't.
func answer(auction: Auction, rng: RandomNumberGenerator) -> float:
	if you or (auction.high == self and not many):
		return INF
	var most := limit * (open_share if auction.state == Auction.State.OPENING else 1.0)
	if auction.ask > most + 0.001:
		return INF
	return rng.randf_range(quickness.x, quickness.y) * auction.beat()


## They took an ask (the bid's theirs now).
func took(_auction: Auction) -> void:
	pass


## Somebody took the bid off them.
func outbid(_by: Bidder) -> void:
	pass
