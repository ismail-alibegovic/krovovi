-- All data stays out of the public REST schema. Only service-only RPCs are exposed.
create schema if not exists k4;
revoke all on schema k4 from public, anon, authenticated;
grant usage on schema k4 to service_role;

create table k4.flags (
  id boolean primary key default true check (id),
  ranked boolean not null default false,
  cloud boolean not null default false,
  ads boolean not null default false check (not ads),
  purchases boolean not null default false check (not purchases),
  interstitial_cooldown_seconds int not null default 180 check (interstitial_cooldown_seconds >= 180),
  interstitial_session_cap int not null default 0 check (interstitial_session_cap between 0 and 2)
);
insert into k4.flags default values;

create table k4.profiles (
  owner uuid primary key references auth.users(id) on delete cascade,
  alias text not null check (char_length(alias) between 3 and 24 and alias ~ '^[A-Za-z0-9 _-]+$'),
  updated_at timestamptz not null default now()
);

create table k4.backups (
  owner uuid primary key references auth.users(id) on delete cascade,
  revision bigint not null check (revision >= 1),
  digest text not null check (digest ~ '^[0-9a-f]{64}$'),
  payload jsonb not null check (jsonb_typeof(payload) = 'object' and octet_length(payload::text) <= 48000),
  updated_at timestamptz not null default now()
);

create table k4.rate_windows (
  owner uuid not null references auth.users(id) on delete cascade,
  action text not null check (action in ('ticket','submit','board','backup','profile','inventory')),
  bucket timestamptz not null,
  calls int not null check (calls > 0),
  primary key(owner, action)
);

create table k4.tickets (
  id uuid primary key default gen_random_uuid(),
  owner uuid not null references auth.users(id) on delete cascade,
  request_id uuid not null,
  mode text not null check (mode in ('endless','daily','weekly')),
  city text not null check (city in ('sarajevo','istanbul','paris')),
  board_period int not null,
  issue_week int not null,
  ruleset int not null default 1 check (ruleset = 1),
  seed int not null check (seed >= 0),
  target int not null check (target between 0 and 512),
  issued_at timestamptz not null,
  expires_at timestamptz not null check (expires_at > issued_at),
  unique(owner, request_id)
);
create index tickets_expired_idx on k4.tickets(expires_at);

create table k4.results (
  ticket uuid primary key references k4.tickets(id) on delete cascade,
  owner uuid not null references auth.users(id) on delete cascade,
  digest text not null check (digest ~ '^[0-9a-f]{64}$'),
  points int not null check (points between 0 and 1600),
  roofs int not null check (roofs between 0 and 512),
  perfects int not null check (perfects between 0 and roofs),
  assisted boolean not null default false check (not assisted),
  created_at timestamptz not null default now()
);
create index results_owner_idx on k4.results(owner, created_at desc);

-- One best per player/board, not one row for every attempt on the hot read path.
create table k4.bests (
  board text not null check (board in ('endless_all','endless_week','daily','weekly','endless_city')),
  period int not null,
  city text not null check (city in ('all','sarajevo','istanbul','paris')),
  owner uuid not null references auth.users(id) on delete cascade,
  points int not null check (points between 0 and 1600),
  roofs int not null,
  perfects int not null,
  ticket uuid not null,
  cursor_key uuid not null default gen_random_uuid(),
  assisted boolean not null default false check (not assisted),
  primary key(board,period,city,owner)
);
create index bests_sorted_idx on k4.bests(board,period,city,points desc,cursor_key) include (roofs,perfects) where not assisted;

create table k4.wallets (
  owner uuid primary key references auth.users(id) on delete cascade,
  coins int not null default 0 check (coins between 0 and 1000000)
);
create table k4.inventory (
  owner uuid not null references auth.users(id) on delete cascade,
  item text not null check (length(item) between 1 and 45),
  acquired_at timestamptz not null default now(),
  primary key(owner,item)
);
create table k4.ledger (
  owner uuid not null references auth.users(id) on delete cascade,
  namespace text not null check (namespace in ('daily','weekly','cosmetic','rewarded_test','purchase_test')),
  event_key text not null check (length(event_key) between 1 and 96),
  delta int not null check (delta between -1000000 and 1000000),
  created_at timestamptz not null default now(),
  primary key(owner,namespace,event_key)
);
-- Global receipt uniqueness prevents one provider receipt funding many users.
-- Disabled in M4; the authenticated app never writes receipts.
create table k4.commerce_events (
  provider text not null check (provider in ('admob_test','apple_sandbox','google_test')),
  event_id text not null check (length(event_id) between 1 and 150),
  owner uuid not null references auth.users(id) on delete cascade,
  product_code text not null check (length(product_code) between 1 and 60),
  verified_at timestamptz not null default now(),
  primary key(provider,event_id)
);
create table k4.audit (
  id bigint generated always as identity primary key,
  owner uuid references auth.users(id) on delete set null,
  action text not null,
  object_id text,
  created_at timestamptz not null default now()
);
create index audit_time_idx on k4.audit(created_at);

do $$
declare t text;
begin
  foreach t in array array['flags','profiles','backups','rate_windows','tickets','results','bests','wallets','inventory','ledger','commerce_events','audit'] loop
    execute format('alter table k4.%I enable row level security',t);
    execute format('alter table k4.%I force row level security',t);
    execute format('revoke all on k4.%I from public, anon, authenticated',t);
    execute format('grant select,insert,update,delete on k4.%I to service_role',t);
  end loop;
end $$;
grant usage, select on all sequences in schema k4 to service_role;

create function k4.period(p_now timestamptz, p_scope text) returns int
language sql immutable security invoker set search_path='' as $$
  select case when p_scope='daily' then pg_catalog.floor(extract(epoch from p_now)/86400)::int
  else pg_catalog.floor((pg_catalog.floor(extract(epoch from p_now)/86400)+3)/7)::int end
$$;

create function k4.seed(p_scope text, p_period int) returns int
language sql immutable security invoker set search_path='' as $$
  select ('x' || substr(encode(sha256(convert_to('krovovi:v1:' || p_scope || ':' || p_period, 'UTF8')), 'hex'),1,7))::bit(28)::int
$$;

create function public.k4_config() returns jsonb
language sql stable security invoker set search_path='' as $$
  select jsonb_build_object('flags',to_jsonb(f)-'id','ruleset',1,'time',now(),
    'daily',jsonb_build_object('period',d.day,'seed',k4.seed('daily',d.day),'target',12,'ends_at',to_timestamp((d.day+1)::bigint*86400)),
    'weekly',jsonb_build_object('period',d.week,'seed',k4.seed('weekly',d.week),'target',10,'ends_at',to_timestamp(((d.week+1)::bigint*7-3)*86400)))
  from k4.flags f cross join (select k4.period(now(),'daily') as day,k4.period(now(),'weekly') as week) d
$$;

create function public.k4_rate(p_user uuid, p_action text) returns boolean
language plpgsql security invoker set search_path='' as $$
declare n timestamptz:=date_trunc('minute',clock_timestamp()); c int;
declare cap int:=case p_action when 'ticket' then 12 when 'submit' then 24 when 'board' then 45 when 'backup' then 12 when 'profile' then 6 when 'inventory' then 8 else 0 end;
begin
  if cap=0 then return false; end if;
  insert into k4.rate_windows as w(owner,action,bucket,calls) values(p_user,p_action,n,1)
  on conflict(owner,action) do update set bucket=n,calls=case when w.bucket<n then 1 else w.calls+1 end
  where w.bucket<n or w.calls<cap
  returning calls into c;
  return c is not null;
end $$;

create function public.k4_ticket(p_user uuid,p_request uuid,p_mode text,p_city text) returns jsonb
language plpgsql security invoker set search_path='' as $$
declare n timestamptz:=clock_timestamp(); boundary timestamptz; phase int; w int; s int; t k4.tickets;
begin
  if not coalesce((select ranked from k4.flags),false) then return jsonb_build_object('error','disabled'); end if;
  if p_mode not in ('endless','daily','weekly') or p_city not in ('sarajevo','istanbul','paris') or (p_mode<>'endless' and p_city<>'sarajevo') then return jsonb_build_object('error','invalid_mode'); end if;
  if p_city<>'sarajevo' and not exists(select 1 from k4.inventory where owner=p_user and item='city:'||p_city) then return jsonb_build_object('error','city_locked'); end if;
  w:=k4.period(n,'weekly');
  phase:=case when p_mode='endless' then 0 else k4.period(n,p_mode) end;
  boundary:=case p_mode when 'daily' then to_timestamp((phase+1)::bigint*86400)
    when 'weekly' then to_timestamp(((phase+1)::bigint*7-3)*86400)
    else n+interval '25 minutes' end;
  s:=case when p_mode='endless' then floor(random()*2147483648)::int else k4.seed(p_mode,phase) end;
  insert into k4.tickets(owner,request_id,mode,city,board_period,issue_week,seed,target,issued_at,expires_at)
    values(p_user,p_request,p_mode,p_city,phase,w,s,case p_mode when 'daily' then 12 when 'weekly' then 10 else 0 end,n,least(boundary,n+interval '25 minutes'))
    on conflict(owner,request_id) do nothing;
  select * into t from k4.tickets where owner=p_user and request_id=p_request;
  if t.mode<>p_mode or t.city<>p_city then return jsonb_build_object('error','idempotency_conflict'); end if;
  return to_jsonb(t)-'owner'-'request_id';
end $$;

create function public.k4_read_ticket(p_user uuid,p_ticket uuid) returns jsonb
language sql stable security invoker set search_path='' as $$
  select to_jsonb(t)-'owner'-'request_id' || jsonb_build_object('receipt',
    (select to_jsonb(r)-'owner' from k4.results r where r.ticket=t.id))
  from k4.tickets t where t.id=p_ticket and t.owner=p_user
$$;

create function public.k4_commit(
  p_user uuid,p_ticket uuid,p_digest text,p_points int,p_roofs int,p_perfects int,p_complete boolean,p_last_ms int
) returns jsonb language plpgsql security invoker set search_path='' as $$
declare t k4.tickets; r k4.results; n timestamptz:=clock_timestamp(); grant_amount int:=0; reward_period text;
begin
  select * into t from k4.tickets where id=p_ticket and owner=p_user for update;
  if not found then return jsonb_build_object('error','not_found'); end if;
  select * into r from k4.results where ticket=p_ticket;
  if found then
    return case when r.digest=p_digest then to_jsonb(r)-'owner' else jsonb_build_object('error','idempotency_conflict') end;
  end if;
  if not (select ranked from k4.flags) or n>=t.expires_at or p_last_ms<0 or p_last_ms>extract(epoch from (n-t.issued_at))*1000+250 then
    return jsonb_build_object('error','expired_or_time');
  end if;
  if p_points>p_roofs*3 or (p_complete and t.target>0 and t.target<>p_roofs) or (t.target>0 and p_roofs>t.target) then return jsonb_build_object('error','invalid_result'); end if;
  insert into k4.results(ticket,owner,digest,points,roofs,perfects) values(p_ticket,p_user,p_digest,p_points,p_roofs,p_perfects) returning * into r;
  insert into k4.profiles(owner,alias) values(p_user,'Roofer '||substring(replace(p_user::text,'-',''),1,6)) on conflict(owner) do nothing;
  if p_roofs>0 then
    insert into k4.bests as b(board,period,city,owner,points,roofs,perfects,ticket)
      select keys.board, keys.period, keys.city, p_user,p_points,p_roofs,p_perfects,p_ticket
      from (values
        (case when t.mode='endless' then 'endless_all' else t.mode end,t.board_period,'all'),
        (case when t.mode='endless' and k4.period(n,'weekly')=t.issue_week then 'endless_week' end,t.issue_week,'all'),
        (case when t.mode='endless' then 'endless_city' end,0,t.city)
      ) keys(board,period,city) where keys.board is not null
    on conflict(board,period,city,owner) do update set points=excluded.points,roofs=excluded.roofs,perfects=excluded.perfects,ticket=excluded.ticket
    where excluded.points>b.points;
  end if;
  if p_complete and t.mode in ('daily','weekly') then
    reward_period:=t.board_period::text;
    insert into k4.ledger(owner,namespace,event_key,delta) values(p_user,t.mode,reward_period,case when t.mode='daily' then 20 else 45 end)
      on conflict do nothing returning delta into grant_amount;
    if grant_amount is not null and grant_amount>0 then
      insert into k4.wallets as w(owner,coins) values(p_user,grant_amount)
       on conflict(owner) do update set coins=least(1000000,w.coins+excluded.coins);
      insert into k4.audit(owner,action,object_id) values(p_user,'challenge_reward',t.mode||':'||reward_period);
    end if;
  end if;
  insert into k4.audit(owner,action,object_id) values(p_user,'verified_result',p_ticket::text);
  return to_jsonb(r)-'owner';
end $$;

create function public.k4_board(p_user uuid,p_board text,p_period int,p_city text,p_limit int,p_after_points int,p_after_owner uuid) returns jsonb
language sql stable security invoker set search_path='' as $$
  with self as (
    select b.points,b.cursor_key from k4.bests b
     where b.board=p_board and b.period=p_period and b.city=p_city and b.owner=p_user and not b.assisted
  ),
  page as (
    select b.points,b.roofs,b.perfects,b.owner,b.cursor_key,coalesce(p.alias,'Roofer') as alias
    from k4.bests b left join k4.profiles p on p.owner=b.owner
    where b.board=p_board and b.period=p_period and b.city=p_city and not b.assisted
      and (p_after_owner is null or b.points<p_after_points or (b.points=p_after_points and b.cursor_key>p_after_owner))
    order by b.points desc,b.cursor_key limit greatest(1,least(50,p_limit))
  )
  select jsonb_build_object(
    'items',coalesce((select jsonb_agg(jsonb_build_object('alias',alias,'points',points,'roofs',roofs,'perfects',perfects,'you',owner=p_user) order by points desc,cursor_key) from page),'[]'),
    'next',case when (select count(*) from page)=greatest(1,least(50,p_limit)) then (select jsonb_build_array(points,cursor_key) from page order by points asc,cursor_key desc limit 1) end,
    'my_rank',(select 1+(select count(*) from k4.bests other where other.board=p_board and other.period=p_period and other.city=p_city and not other.assisted and (other.points>s.points or (other.points=s.points and other.cursor_key<s.cursor_key))) from self s));
$$;

create function public.k4_profile(p_user uuid,p_alias text default null) returns jsonb
language plpgsql security invoker set search_path='' as $$
declare p k4.profiles;
begin
  if p_alias is not null and (char_length(p_alias) not between 3 and 24 or p_alias !~ '^[A-Za-z0-9 _-]+$') then return jsonb_build_object('error','invalid_alias'); end if;
  insert into k4.profiles(owner,alias) values(p_user,coalesce(p_alias,'Roofer '||substring(replace(p_user::text,'-',''),1,6)))
    on conflict(owner) do update set alias=excluded.alias,updated_at=now() where p_alias is not null;
  select * into p from k4.profiles where owner=p_user;
  return jsonb_build_object('alias',p.alias);
end $$;

create function public.k4_backup(p_user uuid,p_revision bigint,p_payload jsonb,p_digest text) returns jsonb
language plpgsql security invoker set search_path='' as $$
declare b k4.backups; expected bigint;
begin
  if not (select cloud from k4.flags) then return jsonb_build_object('error','disabled'); end if;
  if p_payload is null then
    select * into b from k4.backups where owner=p_user;
    if not found then return jsonb_build_object('revision',0); end if;
    return to_jsonb(b)-'owner'-'digest';
  end if;
  if p_revision<0 or octet_length(p_payload::text)>48000 or p_payload->>'format'<>'1' then return jsonb_build_object('error','invalid_backup'); end if;
  perform pg_advisory_xact_lock(hashtextextended('k4-backup:'||p_user::text,0));
  select * into b from k4.backups where owner=p_user;
  expected:=coalesce(b.revision,0);
  if b.digest=p_digest then return jsonb_build_object('revision',expected,'duplicate',true); end if;
  if p_revision<>expected then return jsonb_build_object('error','revision_conflict','revision',expected); end if;
  insert into k4.backups as o(owner,revision,digest,payload) values(p_user,expected+1,p_digest,p_payload)
  on conflict(owner) do update set revision=excluded.revision,digest=excluded.digest,payload=excluded.payload,updated_at=now();
  insert into k4.audit(owner,action,object_id) values(p_user,'backup_write',(expected+1)::text);
  return jsonb_build_object('revision',expected+1);
end $$;

create function public.k4_inventory(p_user uuid,p_item text default null) returns jsonb
language plpgsql security invoker set search_path='' as $$
declare cost int; current_coins int;
begin
  if not (select ranked from k4.flags) then return jsonb_build_object('error','disabled'); end if;
  if p_item is not null then
    cost:=case p_item when 'city:istanbul' then 160 when 'city:paris' then 300
      when 'cat:orange' then 18 when 'cat:white' then 45 when 'cat:tabby' then 65
      when 'cat:siamese' then 85 when 'cat:calico' then 110 when 'scarf:indigo' then 32 end;
    if cost is null then return jsonb_build_object('error','invalid_item'); end if;
    insert into k4.wallets(owner) values(p_user) on conflict do nothing;
    select coins into current_coins from k4.wallets where owner=p_user for update;
    if not exists(select 1 from k4.inventory where owner=p_user and item=p_item) then
      if current_coins<cost then return jsonb_build_object('error','not_enough_coins'); end if;
      insert into k4.inventory(owner,item) values(p_user,p_item);
      insert into k4.ledger(owner,namespace,event_key,delta) values(p_user,'cosmetic',p_item,-cost);
      update k4.wallets set coins=coins-cost where owner=p_user;
      insert into k4.audit(owner,action,object_id) values(p_user,'inventory_purchase',p_item);
    end if;
  end if;
  return jsonb_build_object('coins',coalesce((select coins from k4.wallets where owner=p_user),0),
    'owned',coalesce((select jsonb_agg(item order by item) from k4.inventory where owner=p_user),'[]'));
end $$;

-- Explicit least privilege even on hosts that supply permissive default grants.
do $$
declare fn record;
begin
  for fn in select p.oid::regprocedure as signature from pg_proc p join pg_namespace n on n.oid=p.pronamespace
            where n.nspname='k4' or (n.nspname='public' and p.proname like 'k4\_%' escape '\')
  loop
    execute 'revoke execute on function '||fn.signature||' from public,anon,authenticated';
    execute 'grant execute on function '||fn.signature||' to service_role';
  end loop;
end $$;
