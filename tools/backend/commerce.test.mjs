import test from "node:test";
import assert from "node:assert/strict";
import crypto from "node:crypto";
import { createCommerceHandler, LIVE_SKUS } from "../../supabase/functions/krovovi/commerce.mjs";

const OWNER = "11111111-1111-4111-8111-111111111111";

function makeInMemoryRpc() {
  const purchases = new Map();
  const ssv = new Set();
  return async (name, args) => {
    if (name === "k6_purchase_commit") {
      const key = `${args.p_provider}:${args.p_receipt}`;
      const existing = purchases.get(key);
      if (existing) {
        if (existing.owner !== args.p_owner || existing.sku !== args.p_sku) {
          return { error: "receipt_conflict" };
        }
        if (args.p_event === "refunded" && !existing.refunded) {
          existing.refunded = true;
          return { ok: true, active: false, changed: true, sku: existing.sku, coins: 0, entitlements: existing.entitlements };
        }
        return { ok: true, active: !existing.refunded, changed: false, sku: existing.sku, coins: 0, entitlements: existing.entitlements };
      }
      const row = {
        owner: args.p_owner,
        sku: args.p_sku,
        coins: args.p_event === "verified" ? args.p_coins : 0,
        entitlements: args.p_entitlements,
        refunded: args.p_event === "refunded",
      };
      purchases.set(key, row);
      return { ok: true, active: !row.refunded, changed: true, sku: row.sku, coins: row.coins, entitlements: row.entitlements };
    }
    if (name === "k6_purchase_restore") {
      const ents = new Set();
      const skus = new Set();
      for (const row of purchases.values()) {
        if (row.owner === args.p_owner && !row.refunded) {
          skus.add(row.sku);
          for (const e of row.entitlements) ents.add(e);
        }
      }
      return { ok: true, entitlements: [...ents].sort(), skus: [...skus].sort() };
    }
    if (name === "k6_ssv_credit") {
      if (ssv.has(args.p_receipt)) return { ok: true, credited: false, coins: 0 };
      ssv.add(args.p_receipt);
      return { ok: true, credited: true, coins: args.p_coins };
    }
    throw new Error("Unexpected RPC: " + name);
  };
}

test("Commerce handler: remote config enforces ad pacing guardrails", () => {
  const api = createCommerceHandler({
    enabled: true,
    rpc: makeInMemoryRpc(),
    remoteConfig: { cohort: "B", free_rounds: 1, min_session_ms: 1000, cooldown_ms: 5000, max_interstitials: 99 },
  });
  const cfg = api.config();
  assert.equal(cfg.enabled, true);
  assert.equal(cfg.policy.free_rounds, 5);
  assert.equal(cfg.policy.min_session_ms, 300000);
  assert.equal(cfg.policy.cooldown_ms, 120000);
  assert.equal(cfg.policy.max_interstitials, 2);
  assert.equal(cfg.skus.length, Object.keys(LIVE_SKUS).length);
});

test("Commerce handler: IAP verify is idempotent, restores active entitlements, and terminal refund wins", async () => {
  const api = createCommerceHandler({
    enabled: true,
    rpc: makeInMemoryRpc(),
    verifyReceipt: async ({ receiptId }) => ({ ok: !receiptId.includes("forged") }),
  });

  const forged = await api.verifyPurchase({ owner: OWNER, provider: "apple", receiptId: "apple_forged_123456", sku: "starter_pack" });
  assert.equal(forged.error, "receipt_unverified");

  const first = await api.verifyPurchase({ owner: OWNER, provider: "apple", receiptId: "apple_tx_00000001", sku: "starter_pack" });
  assert.equal(first.ok, true);
  assert.equal(first.changed, true);
  assert.equal(first.coins, 400);
  assert.deepEqual(first.entitlements, ["starter_pack", "remove_interstitial"]);

  const dup = await api.verifyPurchase({ owner: OWNER, provider: "apple", receiptId: "apple_tx_00000001", sku: "starter_pack" });
  assert.equal(dup.ok, true);
  assert.equal(dup.changed, false);
  assert.equal(dup.coins, 0);

  const restored = await api.restorePurchases(OWNER);
  assert.deepEqual(restored.entitlements, ["remove_interstitial", "starter_pack"]);

  const refunded = await api.refundPurchase({ owner: OWNER, provider: "apple", receiptId: "apple_tx_00000001", sku: "starter_pack" });
  assert.equal(refunded.active, false);

  const lateRetry = await api.verifyPurchase({ owner: OWNER, provider: "apple", receiptId: "apple_tx_00000001", sku: "starter_pack" });
  assert.equal(lateRetry.active, false);
  assert.equal(lateRetry.coins, 0);

  const restoredAfter = await api.restorePurchases(OWNER);
  assert.deepEqual(restoredAfter.entitlements, []);
});

test("Commerce handler: AdMob SSV verifies ECDSA signature and credits once", async () => {
  const { publicKey, privateKey } = crypto.generateKeyPairSync("ec", { namedCurve: "prime256v1" });
  const pubDerB64 = publicKey.export({ type: "spki", format: "der" }).toString("base64");
  const now = 1766400000000;
  const baseQuery = `ad_network=5450213213286189855&ad_unit=9876543210&custom_data=n1234567890abcdef&reward_amount=25&reward_item=krovovi_coins&timestamp=${now}&transaction_id=831da2450dd719eae977abce89000110&user_id=${OWNER}`;
  const sig = crypto.sign("sha256", Buffer.from(baseQuery, "utf8"), privateKey).toString("base64url");
  const signedUrl = `https://api.krovovi.app/ssv?${baseQuery}&signature=${sig}&key_id=1001`;

  const api = createCommerceHandler({
    enabled: true,
    adUnits: ["9876543210"],
    trustedKeys: { "1001": pubDerB64 },
    rpc: makeInMemoryRpc(),
    clock: () => now + 5000,
  });

  const first = await api.acceptAdMobSsv({ url: signedUrl, amount: 25, slot: "free_coins" });
  assert.equal(first.ok, true);
  assert.equal(first.credited, true);
  assert.equal(first.coins, 25);

  const replay = await api.acceptAdMobSsv({ url: signedUrl, amount: 25, slot: "free_coins" });
  assert.equal(replay.ok, true);
  assert.equal(replay.credited, false);
  assert.equal(replay.coins, 0);

  const tampered = await api.acceptAdMobSsv({ url: signedUrl.replace("reward_amount=25", "reward_amount=999"), amount: 25, slot: "free_coins" });
  assert.equal(tampered.error, "unverified_ssv");
});
