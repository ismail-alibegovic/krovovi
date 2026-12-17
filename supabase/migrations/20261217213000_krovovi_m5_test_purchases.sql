-- Separate sandbox entitlements. No production receipts or wallet movements.
create table k4.purchase_qa (
  provider text not null check (provider in ('apple_test','google_test')),
  reference text not null check (reference ~ '^[A-Fa-f0-9]{32,64}$'),
  owner uuid not null references auth.users(id) on delete cascade,
  product text not null check (product in ('remove_interstitial','cosmetic_pack','city_pack','theme_pack')),
  refunded boolean not null,
  updated_at timestamptz not null default now(),
  primary key(provider,reference)
);
create index purchase_qa_owner_idx on k4.purchase_qa(owner,product) where not refunded;
alter table k4.purchase_qa enable row level security;
alter table k4.purchase_qa force row level security;
revoke all on k4.purchase_qa from public, anon, authenticated;
grant select,insert,update on k4.purchase_qa to service_role;

-- Called only by a trusted local receipt fixture. No Edge route.
create function public.k5_purchase_qa(p_owner uuid,p_provider text,p_reference text,p_product text,p_event text)
returns jsonb language plpgsql security invoker set search_path='' as $$
declare existing k4.purchase_qa;
declare changed_count int;
begin
 if not coalesce((select enabled from k4.ad_qa_flags), false) then return jsonb_build_object('error','disabled'); end if;
 if p_owner is null or p_provider is null or p_reference is null or p_product is null or p_event is null
    or p_provider not in ('apple_test','google_test') or p_reference !~ '^[a-f0-9]{32,64}$'
    or p_product not in ('remove_interstitial','cosmetic_pack','city_pack','theme_pack')
    or p_event not in ('verified','refunded') then
   return jsonb_build_object('error','invalid');
 end if;
 -- Insert a tombstone even if the refund arrives first. Late receipts
 -- cannot re-enable a refunded item; matching parallel callbacks serialize.
 insert into k4.purchase_qa(provider,reference,owner,product,refunded)
 values(p_provider,p_reference,p_owner,p_product,p_event='refunded')
 on conflict(provider,reference) do nothing;
 get diagnostics changed_count = row_count;
 select * into strict existing from k4.purchase_qa
 where provider=p_provider and reference=p_reference for update;
 if existing.owner<>p_owner or existing.product<>p_product then
   return jsonb_build_object('error','reference_conflict');
 end if;
 if p_event='refunded' and not existing.refunded then
   update k4.purchase_qa set refunded=true,updated_at=now() where provider=p_provider and reference=p_reference;
   changed_count:=1;
   existing.refunded:=true;
 end if;
 if changed_count=1 then
  insert into k4.audit(owner,action,object_id)
  values(p_owner,'purchase_qa_'||p_event,p_provider||':'||p_reference);
 end if;
 return jsonb_build_object('test_only',true,'active',not existing.refunded,'changed',changed_count=1);
end $$;

create function public.k5_restore_qa(p_owner uuid)
returns jsonb language sql stable security invoker set search_path='' as $$
 select case when not coalesce((select enabled from k4.ad_qa_flags), false)
   then jsonb_build_object('error','disabled')
   else jsonb_build_object('test_only',true,'entitlements',coalesce((select jsonb_agg(product order by product)
   from (select distinct product from k4.purchase_qa where owner=p_owner and not refunded) p),'[]'::jsonb)) end
$$;
revoke execute on function public.k5_purchase_qa(uuid,text,text,text,text),public.k5_restore_qa(uuid) from public,anon,authenticated;
grant execute on function public.k5_purchase_qa(uuid,text,text,text,text),public.k5_restore_qa(uuid) to service_role;
