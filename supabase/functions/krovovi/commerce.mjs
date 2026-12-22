import { validateSsv } from "./reward_receipt.mjs";

export const LIVE_SKUS = Object.freeze({
  starter_pack:        { coins: 400,  consumable: false, entitlements: ["starter_pack", "remove_interstitial"], items: ["scarf:crimson", "trail:ember"] },
  remove_interstitial: { coins: 100,  consumable: false, entitlements: ["remove_interstitial"], items: [] },
  city_pack:           { coins: 0,    consumable: false, entitlements: ["city_pack"], items: ["city:istanbul", "city:paris", "trail:golden"] },
  cosmetic_pack:       { coins: 0,    consumable: false, entitlements: ["cosmetic_pack"], items: ["cat:orange", "cat:white", "cat:tabby", "cat:siamese", "cat:calico", "scarf:indigo", "scarf:midnight", "scarf:emerald", "scarf:gold", "trail:stardust"] },
  founder_bundle:      { coins: 1000, consumable: false, entitlements: ["founder_bundle", "remove_interstitial", "city_pack", "cosmetic_pack"], items: ["city:istanbul", "city:paris", "cat:orange", "cat:white", "cat:tabby", "cat:siamese", "cat:calico", "scarf:indigo", "scarf:midnight", "scarf:crimson", "scarf:emerald", "scarf:aurora", "scarf:gold", "trail:ember", "trail:stardust", "trail:sakura", "trail:golden"] },
  coins_small:         { coins: 150,  consumable: true,  entitlements: [], items: [] },
  coins_medium:        { coins: 550,  consumable: true,  entitlements: [], items: [] },
  coins_large:         { coins: 1500, consumable: true,  entitlements: [], items: [] },
});

const PROVIDERS = ["apple", "google", "web"];
const REWARD_SLOTS = ["revive", "double", "daily_double", "free_coins", "trial"];
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const RECEIPT_ID = /^[A-Za-z0-9._:-]{12,128}$/;

/**
 * Commercial monetization handler for Supabase Edge Functions.
 * Supports:
 *  - Remote monetization config (cohorts & ad pacing floors)
 *  - Apple / Google / Web IAP receipt verification & idempotent crediting
 *  - Purchase restore & terminal refund tombstones
 *  - AdMob SSV ECDSA verification & idempotent rewarded credit
 */
export function createCommerceHandler({
  enabled = false,
  adUnits = [],
  trustedKeys = {},
  verifyReceipt = null,
  rpc,
  clock = Date.now,
  remoteConfig = {
    cohort: "B",
    rewarded: true,
    interstitials: true,
    free_rounds: 5,
    min_session_ms: 300000,
    cooldown_ms: 150000,
    max_interstitials: 2,
    min_after_reward_ms: 180000,
    max_ads: 5,
  },
}) {
  return {
    config() {
      return {
        enabled,
        policy: {
          ...remoteConfig,
          free_rounds: Math.max(5, Number(remoteConfig.free_rounds || 5)),
          min_session_ms: Math.max(300000, Number(remoteConfig.min_session_ms || 300000)),
          cooldown_ms: Math.max(120000, Number(remoteConfig.cooldown_ms || 120000)),
          max_interstitials: Math.min(2, Math.max(0, Number(remoteConfig.max_interstitials ?? 2))),
        },
        skus: Object.keys(LIVE_SKUS),
      };
    },

    async verifyPurchase({ owner, provider, receiptId, sku, rawReceipt = null }) {
      if (!enabled) return { error: "disabled" };
      if (!UUID.test(String(owner || "")) || !PROVIDERS.includes(provider) || !RECEIPT_ID.test(String(receiptId || "")) || !LIVE_SKUS[sku]) {
        return { error: "invalid_purchase" };
      }
      if (typeof verifyReceipt === "function") {
        const verified = await verifyReceipt({ provider, receiptId, sku, rawReceipt });
        if (!verified?.ok) return { error: "receipt_unverified", reason: verified?.reason || "rejected" };
      }
      const def = LIVE_SKUS[sku];
      return rpc("k6_purchase_commit", {
        p_owner: owner,
        p_provider: provider,
        p_receipt: receiptId,
        p_sku: sku,
        p_coins: def.coins,
        p_entitlements: def.entitlements,
        p_items: def.items,
        p_event: "verified",
      });
    },

    async refundPurchase({ owner, provider, receiptId, sku }) {
      if (!enabled) return { error: "disabled" };
      if (!UUID.test(String(owner || "")) || !PROVIDERS.includes(provider) || !RECEIPT_ID.test(String(receiptId || "")) || !LIVE_SKUS[sku]) {
        return { error: "invalid_refund" };
      }
      const def = LIVE_SKUS[sku];
      return rpc("k6_purchase_commit", {
        p_owner: owner,
        p_provider: provider,
        p_receipt: receiptId,
        p_sku: sku,
        p_coins: 0,
        p_entitlements: def.entitlements,
        p_items: [],
        p_event: "refunded",
      });
    },

    async restorePurchases(owner) {
      if (!enabled) return { error: "disabled" };
      if (!UUID.test(String(owner || ""))) return { error: "invalid_owner" };
      return rpc("k6_purchase_restore", { p_owner: owner });
    },

    async acceptAdMobSsv({ url, rewardItem = "krovovi_coins", amount = 25, slot = "free_coins" }) {
      if (!enabled) return { error: "disabled" };
      if (!REWARD_SLOTS.includes(slot)) return { error: "invalid_slot" };
      for (const unit of adUnits) {
        const proof = await validateSsv({ url, trustedKeys, adUnit: unit, rewardItem, amount, clock, maxAge: 180000 });
        if (proof) {
          return rpc("k6_ssv_credit", {
            p_nonce: proof.nonce,
            p_receipt: proof.receipt,
            p_unit: unit,
            p_slot: slot,
            p_coins: amount,
            p_event_ms: proof.timestamp,
          });
        }
      }
      return { error: "unverified_ssv" };
    },
  };
}
