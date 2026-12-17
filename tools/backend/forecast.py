"""Model, not a provider quote or a load-test extrapolation."""
from math import ceil
for dau in (1_000,10_000,100_000,1_000_000):
    online=.20*dau
    mau=4*online
    calls=online*8*30
    verified=online*2*30
    disk=verified*2500/1e9+mau*8000/1e9
    egress=calls*6000/1e9
    b=25+max(0,mau-100000)*.00325+ceil(max(0,calls-2e6)/1e6)*2+max(0,disk-8)*.125+max(0,egress-250)*.09
    print(f'{dau:>10,.0f} | {calls:>11,.0f} | {verified:>10,.0f} | {mau:>9,.0f} | {disk:>6.2f} | {egress:>7.2f} | {calls/2592000*10:>6.1f} | ${b:,.2f}')
