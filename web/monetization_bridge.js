/* KROVOVI Web Monetization Bridge
 * Connects the Godot WebAssembly build to:
 *  - Google AdSense H5 Games Ads (window.adBreak / window.adConfig)
 *  - Poki SDK (window.PokiSDK)
 *  - CrazyGames SDK (window.CrazyGames)
 *  - Web Checkout (Stripe Payment Links / LemonSqueezy / custom checkout handler)
 *  - Optional local/staging demo preview (?commerce_demo=1) with zero external requests.
 */
(function () {
  'use strict';

  var params = new URLSearchParams(window.location.search);
  var isE2E = params.has('e2e');
  var cfg = window.KROVOVI_COMMERCE_CONFIG || {};
  var demoMode = !isE2E && (params.get('commerce_demo') === '1' || cfg.demo === true);
  var activeOverlay = null;

  function removeOverlay() {
    if (activeOverlay && activeOverlay.parentNode) {
      activeOverlay.parentNode.removeChild(activeOverlay);
    }
    activeOverlay = null;
  }

  function detectAdNetwork() {
    if (typeof window.adBreak === 'function') return 'adsense_h5';
    if (window.PokiSDK && typeof window.PokiSDK.rewardedBreak === 'function') return 'poki';
    if (window.CrazyGames && window.CrazyGames.SDK && window.CrazyGames.SDK.ad) return 'crazygames';
    if (demoMode) return 'demo';
    return 'none';
  }

  function showDemoVideo(placement, token, callback) {
    removeOverlay();
    var isInterstitial = placement === 'interstitial';
    var duration = isInterstitial ? 3 : 4;
    var remaining = duration;
    var overlay = document.createElement('div');
    overlay.id = 'krovovi-ad-overlay';
    overlay.style.cssText = [
      'position:fixed', 'inset:0', 'z-index:9999', 'display:flex', 'flex-direction:column',
      'align-items:center', 'justify-content:center', 'background:rgba(12,18,34,0.94)',
      'color:#f4e9d7', 'font-family:Poppins,system-ui,sans-serif', 'padding:24px', 'text-align:center'
    ].join(';');

    var card = document.createElement('div');
    card.style.cssText = [
      'max-width:380px', 'width:100%', 'padding:28px 24px', 'border-radius:24px',
      'background:#1b2742', 'border:1px solid rgba(244,199,125,0.45)',
      'box-shadow:0 18px 48px rgba(0,0,0,0.45)'
    ].join(';');

    var title = document.createElement('div');
    title.style.cssText = 'font-size:13px;letter-spacing:0.18em;color:#f4c77d;margin-bottom:8px;text-transform:uppercase';
    title.textContent = isInterstitial ? 'Sponsor Break · Preview' : 'Rewarded Video · Preview';

    var body = document.createElement('div');
    body.style.cssText = 'font-size:20px;font-weight:600;margin-bottom:14px';
    body.textContent = 'KROVOVI Partner Ad Slot';

    var timerEl = document.createElement('div');
    timerEl.style.cssText = 'font-size:15px;opacity:0.85;margin-bottom:18px';
    timerEl.textContent = 'Reward unlocks in ' + remaining + 's…';

    var closeBtn = document.createElement('button');
    closeBtn.style.cssText = [
      'padding:10px 22px', 'border-radius:999px', 'border:1px solid rgba(244,233,215,0.28)',
      'background:#2a3a5c', 'color:#f4e9d7', 'font-size:14px', 'cursor:pointer'
    ].join(';');
    closeBtn.textContent = 'Skip (No reward)';

    card.appendChild(title);
    card.appendChild(body);
    card.appendChild(timerEl);
    card.appendChild(closeBtn);
    overlay.appendChild(card);
    document.body.appendChild(overlay);
    activeOverlay = overlay;

    callback(token, 'shown');
    var earned = false;

    var tick = setInterval(function () {
      remaining--;
      if (remaining > 0) {
        timerEl.textContent = isInterstitial ? 'Closing in ' + remaining + 's…' : 'Reward unlocks in ' + remaining + 's…';
        return;
      }
      clearInterval(tick);
      earned = !isInterstitial;
      timerEl.textContent = earned ? 'Reward earned!' : 'Done';
      closeBtn.textContent = earned ? 'Collect reward' : 'Continue';
      closeBtn.style.background = '#f4c77d';
      closeBtn.style.color = '#18243b';
      closeBtn.style.fontWeight = '600';
      if (earned) callback(token, 'earned');
    }, 1000);

    closeBtn.addEventListener('click', function () {
      clearInterval(tick);
      removeOverlay();
      callback(token, 'closed');
    });
  }

  window.KrovoviAds = {
    network: detectAdNetwork,
    isAvailable: function () {
      return detectAdNetwork() !== 'none';
    },
    isReady: function (_placement) {
      return detectAdNetwork() !== 'none';
    },
    show: function (placement, token, _customData, callback) {
      var net = detectAdNetwork();
      if (net === 'none') {
        callback(token, 'no_fill');
        return;
      }
      if (net === 'demo') {
        showDemoVideo(placement, token, callback);
        return;
      }
      if (net === 'adsense_h5') {
        var isReward = placement !== 'interstitial';
        window.adBreak({
          type: isReward ? 'reward' : 'next',
          name: 'krovovi_' + placement,
          beforeAd: function () { callback(token, 'shown'); },
          beforeReward: function (showAdFn) { showAdFn(); },
          adViewed: function () { callback(token, 'earned'); callback(token, 'closed'); },
          adDismissed: function () { callback(token, 'closed'); },
          adBreakDone: function (info) {
            if (!info || info.breakStatus === 'viewed' || info.breakStatus === 'dismissed') return;
            if (isReward) callback(token, 'no_fill');
            else callback(token, 'closed');
          }
        });
        return;
      }
      if (net === 'poki') {
        callback(token, 'shown');
        var p = placement === 'interstitial' ? window.PokiSDK.commercialBreak() : window.PokiSDK.rewardedBreak();
        Promise.resolve(p).then(function (ok) {
          if (placement !== 'interstitial' && ok) callback(token, 'earned');
          callback(token, 'closed');
        }).catch(function () { callback(token, 'error'); });
        return;
      }
      if (net === 'crazygames') {
        window.CrazyGames.SDK.ad.requestAd(placement === 'interstitial' ? 'midgame' : 'rewarded', {
          adStarted: function () { callback(token, 'shown'); },
          adFinished: function () {
            if (placement !== 'interstitial') callback(token, 'earned');
            callback(token, 'closed');
          },
          adError: function () { callback(token, 'no_fill'); }
        });
      }
    },
    cancel: function (_token) {
      removeOverlay();
    },
    openPrivacy: function () {
      if (typeof window.googlefc !== 'undefined' && window.googlefc.callbackQueue) {
        window.googlefc.callbackQueue.push(function () {
          if (window.googlefc.showRevocationMessage) window.googlefc.showRevocationMessage();
        });
        return true;
      }
      return false;
    }
  };

  if (cfg.checkoutHandler || cfg.checkoutUrls || demoMode) {
    window.KrovoviBilling = {
      getPrices: function (callback) {
        if (cfg.prices && typeof callback === 'function') {
          callback(JSON.stringify(cfg.prices));
        }
      },
      purchase: function (sku, storeId, callback) {
        if (typeof cfg.checkoutHandler === 'function') {
          Promise.resolve(cfg.checkoutHandler(sku, storeId)).then(function (res) {
            callback(JSON.stringify(res || { ok: false, reason: 'cancelled' }));
          }).catch(function () {
            callback(JSON.stringify({ ok: false, reason: 'error' }));
          });
          return;
        }
        if (cfg.checkoutUrls && cfg.checkoutUrls[sku]) {
          window.open(cfg.checkoutUrls[sku], '_blank', 'noopener');
          callback(JSON.stringify({ ok: false, reason: 'external_checkout' }));
          return;
        }
        if (demoMode) {
          var receipt = 'web_demo_' + sku + '_' + Date.now();
          var stored = [];
          try { stored = JSON.parse(localStorage.getItem('krovovi_web_demo_purchases') || '[]'); } catch (_) {}
          stored.push({ sku: sku, receipt: receipt });
          try { localStorage.setItem('krovovi_web_demo_purchases', JSON.stringify(stored)); } catch (_) {}
          setTimeout(function () {
            callback(JSON.stringify({ ok: true, sku: sku, receipt: receipt }));
          }, 250);
          return;
        }
        callback(JSON.stringify({ ok: false, reason: 'unavailable' }));
      },
      restore: function (callback) {
        if (typeof cfg.restoreHandler === 'function') {
          Promise.resolve(cfg.restoreHandler()).then(function (list) {
            callback(JSON.stringify(Array.isArray(list) ? list : []));
          }).catch(function () { callback('[]'); });
          return;
        }
        if (demoMode) {
          try {
            callback(localStorage.getItem('krovovi_web_demo_purchases') || '[]');
            return;
          } catch (_) {}
        }
        callback('[]');
      }
    };
  }
})();
