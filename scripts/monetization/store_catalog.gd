class_name KrovoviStoreCatalog
extends RefCounted
## Authoritative commercial SKU definitions for Google Play Billing, Apple StoreKit 2,
## Web Checkout, and Supabase receipt verification.

const FREE_COINS_REWARD := 25
const FREE_COINS_DAILY_LIMIT := 5
const JOURNEY_CONTINUE_COINS := 15

const SKU_ORDER := [
	"starter_pack",
	"remove_interstitial",
	"city_pack",
	"cosmetic_pack",
	"founder_bundle",
	"coins_small",
	"coins_medium",
	"coins_large",
]

const SKUS := {
	"starter_pack": {
		"store_id": "com.ismailalibegovic.krovovi.starter_pack",
		"price_usd": "$1.99",
		"consumable": false,
		"featured": true,
		"badge_key": "shop.badge.best_value",
		"coins": 400,
		"entitlements": ["starter_pack", "remove_interstitial"],
		"items": [["scarf", "crimson"], ["trail", "ember"]],
	},
	"remove_interstitial": {
		"store_id": "com.ismailalibegovic.krovovi.remove_ads",
		"price_usd": "$2.99",
		"consumable": false,
		"featured": false,
		"badge_key": "shop.badge.ad_free",
		"coins": 100,
		"entitlements": ["remove_interstitial"],
		"items": [],
	},
	"city_pack": {
		"store_id": "com.ismailalibegovic.krovovi.grand_tour",
		"price_usd": "$2.99",
		"consumable": false,
		"featured": false,
		"badge_key": "shop.badge.popular",
		"coins": 0,
		"entitlements": ["city_pack"],
		"items": [["city", "istanbul"], ["city", "paris"], ["trail", "golden"]],
	},
	"cosmetic_pack": {
		"store_id": "com.ismailalibegovic.krovovi.wardrobe_pack",
		"price_usd": "$3.99",
		"consumable": false,
		"featured": false,
		"badge_key": "",
		"coins": 0,
		"entitlements": ["cosmetic_pack"],
		"items": [
			["cat", "orange"], ["cat", "white"], ["cat", "tabby"], ["cat", "siamese"], ["cat", "calico"],
			["scarf", "indigo"], ["scarf", "midnight"], ["scarf", "emerald"], ["scarf", "gold"],
			["trail", "stardust"],
		],
	},
	"founder_bundle": {
		"store_id": "com.ismailalibegovic.krovovi.founder_edition",
		"price_usd": "$7.99",
		"consumable": false,
		"featured": false,
		"badge_key": "shop.badge.all_in",
		"coins": 1000,
		"entitlements": ["founder_bundle", "remove_interstitial", "city_pack", "cosmetic_pack"],
		"items": [
			["city", "istanbul"], ["city", "paris"],
			["cat", "orange"], ["cat", "white"], ["cat", "tabby"], ["cat", "siamese"], ["cat", "calico"],
			["scarf", "indigo"], ["scarf", "midnight"], ["scarf", "crimson"], ["scarf", "emerald"], ["scarf", "aurora"], ["scarf", "gold"],
			["trail", "ember"], ["trail", "stardust"], ["trail", "sakura"], ["trail", "golden"],
		],
	},
	"coins_small": {
		"store_id": "com.ismailalibegovic.krovovi.coins_150",
		"price_usd": "$0.99",
		"consumable": true,
		"featured": false,
		"badge_key": "",
		"coins": 150,
		"entitlements": [],
		"items": [],
	},
	"coins_medium": {
		"store_id": "com.ismailalibegovic.krovovi.coins_550",
		"price_usd": "$2.99",
		"consumable": true,
		"featured": false,
		"badge_key": "shop.badge.bonus_22",
		"coins": 550,
		"entitlements": [],
		"items": [],
	},
	"coins_large": {
		"store_id": "com.ismailalibegovic.krovovi.coins_1500",
		"price_usd": "$6.99",
		"consumable": true,
		"featured": false,
		"badge_key": "shop.badge.bonus_50",
		"coins": 1500,
		"entitlements": [],
		"items": [],
	},
}


static func get_sku(sku: String) -> Dictionary:
	return SKUS.get(sku, {})


static func sku_for_store_id(store_id: String) -> String:
	if SKUS.has(store_id):
		return store_id
	for k: String in SKUS:
		if str(SKUS[k].store_id) == store_id:
			return k
	return ""


static func is_owned(sku: String, ledger: ProgressionStore) -> bool:
	var def := get_sku(sku)
	if def.is_empty() or bool(def.consumable):
		return false
	if sku == "remove_interstitial":
		return ledger.has_entitlement("remove_interstitial") or ledger.has_entitlement("starter_pack") or ledger.has_entitlement("founder_bundle")
	if sku == "city_pack":
		return ledger.has_entitlement("city_pack") or ledger.has_entitlement("founder_bundle")
	if sku == "cosmetic_pack":
		return ledger.has_entitlement("cosmetic_pack") or ledger.has_entitlement("founder_bundle")
	return ledger.has_entitlement(sku)
