-- Production commerce ledger: idempotent IAP verification, restore, refund tombstones,
-- and AdMob Server-Side Verification (SSV) rewarded coin credits.
create table if not exists k4.purchases (
  provider text not null check (provider in ('apple','google','web')),
  receipt_id text not null check (receipt_id ~ '^[A-Za-z0-9._:-]{12,128}$'),
  owner uuid not null references auth.users(id) on delete cascade,
  sku text not null check (sku in ('starter_pack','remove_interstitial','city_pack','cosmetic_pack','founder_bundle','coins_small','coins_medium','coins_large')),
  coins_granted int not null default 0 check (coins_granted >= 0),
  entitlements text[] not null default '{}',
  refunded boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key(provider, receipt_id)
);
create index if not exists purchases_owner_active_idx on k4.purchases(owner, sku) where not refunded;
alter table k4.purchases enable row level security;
alter table k4.purchases force row level security;
revoke all on k4.purchases from public, anon, authenticated;
grant select, insert, update on k4.purchases to service_role;

create table if not exists k4.ssv_receipts (
  receipt_id text primary key,
  nonce text not null,
  ad_unit text not null,
  slot text not null,
  coins_granted int not null default 0 check (coins_granted >= 0),
  event_ms bigint not null,
  created_at timestamptz not null default now()
);
alter table k4.ssv_receipts enable row level security;
alter table k4.ssv_receipts force row level security;
revoke all on k4.ssv_receipts from public, anon, authenticated;
grant select, insert on k4.ssv_receipts to service_role;

create or replace function public.k6_purchase_commit(
  p_owner uuid,
  p_provider text,
  p_receipt text,
  p_sku text,
  p_coins int,
  p_entitlements text[],
  p_items text[],
  p_event text
) returns jsonb language plpgsql security invoker set search_path='' as $$
declare
  existing k4.purchases;
  changed_count int;
begin
  if p_owner is null or p_provider not in ('apple','google','web')
     or p_receipt is null or p_receipt !~ '^[A-Za-z0-9._:-]{12,128}$'
     or p_event not in ('verified','refunded') then
    return jsonb_build_object('error', 'invalid');
  end if;

  insert into k4.purchases(provider, receipt_id, owner, sku, coins_granted, entitlements, refunded)
  values(p_provider, p_receipt, p_owner, p_sku, case when p_event = 'verified' then greatest(p_coins, 0) else 0 end, coalesce(p_entitlements, '{}'), p_event = 'refunded')
  on conflict(provider, receipt_id) do nothing;
  get diagnostics changed_count = row_count;

  select * into strict existing from k4.purchases
  where provider = p_provider and receipt_id = p_receipt for update;

  if existing.owner <> p_owner or existing.sku <> p_sku then
    return jsonb_build_object('error', 'receipt_conflict');
  end if;

  -- Terminal refund always wins over late verify retries.
  if p_event = 'refunded' and not existing.refunded then
    update k4.purchases set refunded = true, updated_at = now()
    where provider = p_provider and receipt_id = p_receipt;
    changed_count := 1;
    existing.refunded := true;
  end if;

  if changed_count = 1 then
    insert into k4.audit(owner, action, object_id)
    values(p_owner, 'purchase_' || p_event, p_provider || ':' || p_receipt);
  end if;

  return jsonb_build_object(
    'ok', true,
    'active', not existing.refunded,
    'changed', changed_count = 1,
    'sku', existing.sku,
    'coins', case when changed_count = 1 and not existing.refunded then existing.coins_granted else 0 end,
    'entitlements', existing.entitlements
  );
end $$;

create or replace function public.k6_purchase_restore(p_owner uuid)
returns jsonb language sql stable security invoker set search_path='' as $$
  select jsonb_build_object(
    'ok', true,
    'entitlements', coalesce((
      select jsonb_agg(distinct e order by e)
      from k4.purchases, unnest(entitlements) as e
      where owner = p_owner and not refunded
    ), '[]'::jsonb),
    'skus', coalesce((
      select jsonb_agg(distinct sku order by sku)
      from k4.purchases
      where owner = p_owner and not refunded
    ), '[]'::jsonb)
  );
$$;

create or replace function public.k6_ssv_credit(
  p_nonce text,
  p_receipt text,
  p_unit text,
  p_slot text,
  p_coins int,
  p_event_ms bigint
) returns jsonb language plpgsql security invoker set search_path='' as $$
declare
  inserted int;
begin
  insert into k4.ssv_receipts(receipt_id, nonce, ad_unit, slot, coins_granted, event_ms)
  values(p_receipt, p_nonce, p_unit, p_slot, greatest(p_coins, 0), p_event_ms)
  on conflict(receipt_id) do nothing;
  get diagnostics inserted = row_count;
  return jsonb_build_object('ok', true, 'credited', inserted = 1, 'coins', case when inserted = 1 then greatest(p_coins, 0) else 0 end);
end $$;

revoke execute on function public.k6_purchase_commit(uuid,text,text,text,int,text[],text[],text),
  public.k6_purchase_restore(uuid),
  public.k6_ssv_credit(text,text,text,text,int,bigint) from public, anon, authenticated;
grant execute on function public.k6_purchase_commit(uuid,text,text,text,int,text[],text[],text),
  public.k6_purchase_restore(uuid),
  public.k6_ssv_credit(text,text,text,text,int,bigint) to service_role;
