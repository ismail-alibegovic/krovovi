#!/usr/bin/env python3
"""KROVOVI scenario model; all inputs are assumptions, not publisher reports."""
import argparse
import csv
import sys

SCENARIOS = {
    # eligible, sessions, offered R, accepted R, fill R, show R, complete R,
    # opportunities I, fill I, show I, high market mix, R hi/low, I hi/low,
    # monthly buyers, basket, refunds, fee, paid-install/DAU budget, CPI
    "conservative": (.45, 1.2, .70, .15, .60, .85, .70, .10, .65, .85, .15, 6, 1.5, 3, .6, .002, 2.5, .05, .30, .10, 1.5),
    "base": (.65, 1.5, .90, .25, .78, .92, .82, .20, .80, .92, .35, 11, 3, 5, 1.2, .005, 3.5, .03, .25, .15, 1.25),
    "optimistic": (.80, 1.8, 1.10, .35, .88, .95, .90, .30, .90, .95, .55, 17, 5, 8, 2.5, .012, 4.5, .02, .30, .20, 1),
}
# Backend, score verifier/SSV workers, infra/logging/other service allowances.
COSTS = {1000:(25, 8, 12), 10000:(25, 25, 50), 100000:(120, 180, 300), 1000000:(3600, 1400, 2400)}

def row(dau, name, rewarded_only=False):
    e, s, r, a, rf, rs, rc, i, inf, ins, mix, rh, rl, ih, il, conv, basket, refunds, fee, acquisitions, cpi = SCENARIOS[name]
    qualified = 30 * dau * e * s
    r_req = qualified * r * a
    r_imp = r_req * rf * rs
    i_imp = 0 if rewarded_only else qualified * i * inf * ins
    ads = (r_imp * (mix*rh+(1-mix)*rl) + i_imp * (mix*ih+(1-mix)*il))/1000
    net_iap = 4 * dau * conv * basket * (1-refunds) * (1-fee)
    db, workers, infra = COSTS[dau]
    ua = dau * acquisitions * cpi
    margin = ads + net_iap - db - workers - infra
    return (name, dau, round(r_imp), round(i_imp), round(r_imp*rc), round(ads, 2),
            round(net_iap, 2), db, workers, infra, round(ua, 2),
            round(margin, 2), round(margin - ua, 2), round((ads+net_iap)/(30*dau), 5))

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--rewarded-only", action="store_true", help="Cohort A; excludes interstitial revenue without assuming behavior changes.")
    args=p.parse_args()
    out=csv.writer(sys.stdout)
    out.writerow(("scenario_simulated","dau","rewarded_impressions","break_impressions","ssv_callbacks","ads_usd","net_iap_usd","backend_usd","verifier_workers_usd","infra_usd","acquisition_usd","before_acquisition_usd","net_before_labor_tax_usd","arpdau_usd"))
    for dau in COSTS:
        for scenario in SCENARIOS:
            out.writerow(row(dau,scenario,args.rewarded_only))

if __name__ == "__main__":
    main()
