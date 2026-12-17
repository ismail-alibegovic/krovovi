-- Offline-only development hooks: no payable currency, no live SDK callbacks.
create table k4.ad_qa_flags(
  id boolean primary key default true check(id),
  enabled boolean not null default false
);
insert into k4.ad_qa_flags default values;

create table k4.ad_qa_reservations(
  nonce text primary key default replace(gen_random_uuid()::text,'-',''),
  owner uuid not null references auth.users(id) on delete cascade,
  request_id uuid not null,
  slot text not null check(slot in ('revive','double','cosmetic')),
  unit text not null check(unit in ('5224354917','1712485313')),
  reserved_at timestamptz not null default now(),
  expires_at timestamptz not null default now()+interval '3 minutes',
  receipt text unique,
  unique(owner,request_id)
);
create index ad_qa_expiry on k4.ad_qa_reservations(expires_at);
alter table k4.ad_qa_flags enable row level security;
alter table k4.ad_qa_flags force row level security;
alter table k4.ad_qa_reservations enable row level security;
alter table k4.ad_qa_reservations force row level security;
revoke all on k4.ad_qa_flags,k4.ad_qa_reservations from public,anon,authenticated;
grant select,insert,update,delete on k4.ad_qa_flags,k4.ad_qa_reservations to service_role;

create function public.k5_reserve(p_owner uuid,p_request uuid,p_slot text,p_unit text)
returns jsonb language plpgsql security invoker set search_path='' as $$
declare out_row k4.ad_qa_reservations;
begin
  if not coalesce((select enabled from k4.ad_qa_flags), false) then return jsonb_build_object('error','disabled'); end if;
  if p_owner is null or p_request is null or p_slot is null or p_unit is null or p_slot not in ('revive','double','cosmetic') or p_unit not in ('5224354917','1712485313') then return jsonb_build_object('error','invalid'); end if;
  insert into k4.ad_qa_reservations(owner,request_id,slot,unit)
  values(p_owner,p_request,p_slot,p_unit) on conflict(owner,request_id) do nothing;
  select * into strict out_row from k4.ad_qa_reservations where owner=p_owner and request_id=p_request;
  if out_row.slot<>p_slot or out_row.unit<>p_unit then return jsonb_build_object('error','idempotency_conflict'); end if;
  return jsonb_build_object('nonce',out_row.nonce,'expires',out_row.expires_at);
end $$;

create function public.k5_accept(p_nonce text,p_receipt text,p_unit text,p_event_ms bigint)
returns jsonb language plpgsql security invoker set search_path='' as $$
declare r k4.ad_qa_reservations;
declare accepted text;
declare provider_time timestamptz;
begin
  if not coalesce((select enabled from k4.ad_qa_flags), false) then return jsonb_build_object('error','disabled'); end if;
  if p_nonce is null or p_receipt is null or p_unit is null or p_event_ms is null or p_nonce !~ '^[a-f0-9]{32}$' or p_receipt !~ '^[a-fA-F0-9]{16,80}$' or p_event_ms not between 1000000000000 and 4102444800000 then
    return jsonb_build_object('error','invalid');
  end if;
  -- Hex receipts have one canonical identity regardless of case.
  p_receipt := lower(p_receipt);
  select * into r from k4.ad_qa_reservations where nonce=p_nonce for update;
  if not found or r.unit<>p_unit then return jsonb_build_object('error','not_found'); end if;
  if r.receipt is not null then
    return case when r.receipt=p_receipt then jsonb_build_object('accepted',true,'test_only',true,'duplicate',true)
      else jsonb_build_object('error','already_consumed') end;
  end if;
  provider_time := to_timestamp(p_event_ms::double precision/1000);
  if now()>r.expires_at or provider_time<r.reserved_at-interval '5 seconds' or provider_time>least(r.expires_at,now()+interval '1 minute') then
    return jsonb_build_object('error','expired');
  end if;
  insert into k4.commerce_events(provider,event_id,owner,product_code)
    values('admob_test',p_receipt,r.owner,r.slot) on conflict do nothing returning event_id into accepted;
  if accepted is null then return jsonb_build_object('error','receipt_reused'); end if;
  update k4.ad_qa_reservations set receipt=p_receipt where nonce=p_nonce;
  insert into k4.ledger(owner,namespace,event_key,delta) values(r.owner,'rewarded_test',p_receipt,0);
  insert into k4.audit(owner,action,object_id) values(r.owner,'rewarded_test_receipt',p_receipt);
  return jsonb_build_object('accepted',true,'test_only',true,'duplicate',false);
end $$;

revoke execute on function public.k5_reserve(uuid,uuid,text,text),public.k5_accept(text,text,text,bigint) from public,anon,authenticated;
grant execute on function public.k5_reserve(uuid,uuid,text,text),public.k5_accept(text,text,text,bigint) to service_role;
