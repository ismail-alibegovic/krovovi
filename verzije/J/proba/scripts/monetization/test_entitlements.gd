class_name KrovoviTestEntitlements
extends RefCounted
## Mock only. No store, no persistent spend and no authoritative wallet changes.
const PRODUCTS := {
	"remove_interstitial": "$2.99",
	"cosmetic_pack": "$1.99",
	"city_pack": "$2.99",
	"theme_pack": "$0.99–$2.99",
}
var coins := 0
var earned: Dictionary = {}
var receipts: Dictionary = {}
var wardrobe := false
var reward_days: Dictionary = {}

func grant(offer: String, slot: String, amount: int, period: int = -1) -> bool:
	if offer.is_empty() or earned.has(offer) or slot not in ["double", "challenge", "cosmetic"]:
		return false
	if slot == "cosmetic":
		if wardrobe:
			return false
		wardrobe = true
	elif slot == "challenge":
		if period < 0 or reward_days.has(period) or amount != 5:
			return false
		reward_days[period] = true
		coins += amount
	else:
		if amount < 1 or amount > 10000:
			return false
		coins += amount
	earned[offer] = true
	return true

func apply_mock_receipt(id: String, product: String, status: String) -> bool:
	if id.is_empty() or not PRODUCTS.has(product) or status not in ["verified", "refunded"]:
		return false
	if receipts.has(id):
		if receipts[id].product != product or receipts[id].status == "refunded":
			return false
		if receipts[id].status == status:
			return false
	receipts[id] = {"product": product, "status": status}
	return true

func owns(product: String) -> bool:
	for row: Dictionary in receipts.values():
		if row.status == "verified" and row.product == product:
			return true
	return false

func restore() -> Array[String]:
	var products: Array[String] = []
	for product: String in PRODUCTS:
		if owns(product):
			products.append(product)
	return products
