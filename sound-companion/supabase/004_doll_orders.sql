-- 實體打卡娃娃訂單：心伴成年後可以訂購實體娃娃（先不收錢，只送出訂單）。
-- 收到娃娃、第一次感應後（doll_activated_at）這隻心伴就只能用娃娃打卡。

alter table public.companions add column doll_activated_at timestamptz;
comment on column public.companions.doll_activated_at is '第一次感應到實體娃娃的時間；有值之後只能用娃娃（NFC）打卡';

create table public.doll_orders (
  id            bigint generated always as identity primary key,
  companion_id  text not null unique references public.companions(id) on delete cascade,
  owner_id      uuid not null references auth.users(id) on delete cascade,
  recipient     text not null check (char_length(recipient) between 1 and 40),
  phone         text not null check (phone ~ '^[0-9+()\- ]{6,20}$'),
  address       text not null check (char_length(address) between 5 and 200),
  note          text check (char_length(note) <= 200),
  status        text not null default 'requested' check (status in ('requested', 'producing', 'shipped', 'delivered', 'cancelled')),
  notified_at   timestamptz,
  shipped_at    timestamptz,
  tracking      text check (char_length(tracking) <= 60),
  created_at    timestamptz not null default now()
);
comment on table public.doll_orders is '實體打卡娃娃訂單。status：requested 已送出／producing 製作中／shipped 已寄出／delivered 已送達／cancelled 已取消。notified_at＝通知信寄出時間。';
create index doll_orders_owner_idx on public.doll_orders(owner_id);

alter table public.doll_orders enable row level security;
revoke all on public.doll_orders from anon, authenticated;
grant select on public.doll_orders to authenticated;
create policy "主人看得到自己的娃娃訂單" on public.doll_orders for select to authenticated using (owner_id = (select auth.uid()));

-- 訂購：只有主人；心伴要成年（出生滿 30 個月；測試流水號不檢查年齡，方便調手機日期測試）；同一隻只能有一張有效訂單（取消後可以重訂）
create function public.order_doll(p_id text, p_recipient text, p_phone text, p_address text, p_note text default null) returns public.doll_orders
language plpgsql security definer set search_path = '' as $$
declare c public.companions; r public.doll_orders;
begin
  if auth.uid() is null then raise exception '需要登入' using errcode = '42501'; end if;
  select * into c from public.companions where id = p_id and owner_id = auth.uid();
  if not found then raise exception '這不是你的心伴'; end if;
  if c.born_at is null then raise exception '心伴還沒孵化'; end if;
  if not c.is_test and c.born_at > now() - interval '30 months' then raise exception '心伴成年後才能訂購實體娃娃'; end if;
  insert into public.doll_orders (companion_id, owner_id, recipient, phone, address, note)
  values (c.id, auth.uid(), btrim(p_recipient), btrim(p_phone), btrim(p_address), nullif(btrim(coalesce(p_note, '')), ''))
  on conflict (companion_id) do update
     set owner_id = excluded.owner_id, recipient = excluded.recipient, phone = excluded.phone, address = excluded.address,
         note = excluded.note, status = 'requested', notified_at = null, shipped_at = null, tracking = null, created_at = now()
   where public.doll_orders.status = 'cancelled'
  returning * into r;
  if r.id is null then raise exception '這隻心伴已經訂購過實體娃娃了'; end if;
  return r;
end $$;

-- 第一次感應到娃娃：記下時間，之後只能用娃娃打卡（要有有效訂單；時間限制在訂購時間～現在）
create function public.activate_doll(p_id text, p_at timestamptz default null) returns timestamptz
language plpgsql security definer set search_path = '' as $$
declare o public.doll_orders; t timestamptz;
begin
  if auth.uid() is null then raise exception '需要登入' using errcode = '42501'; end if;
  select * into o from public.doll_orders where companion_id = p_id and owner_id = auth.uid() and status <> 'cancelled';
  if not found then return null; end if;
  update public.companions
     set doll_activated_at = least(now(), greatest(o.created_at, coalesce(p_at, now())))
   where id = p_id and owner_id = auth.uid() and doll_activated_at is null
  returning doll_activated_at into t;
  if t is null then select doll_activated_at into t from public.companions where id = p_id; end if;
  return t;
end $$;

revoke all on function public.order_doll(text, text, text, text, text), public.activate_doll(text, timestamptz) from public, anon;
grant execute on function public.order_doll(text, text, text, text, text), public.activate_doll(text, timestamptz) to authenticated;

-- 管理用：訂單總表（Supabase 後台 SQL Editor 查詢）
create view admin.doll_orders with (security_invoker = true) as
select o.id as order_no, o.status, o.created_at as ordered_at, o.notified_at,
       c.id as companion_id, s.name_zh as species, c.name as companion_name, c.born_at, c.egg_pattern, c.fate_stem,
       (array['庚','辛','壬','癸','甲','乙','丙','丁','戊','己'])[c.fate_stem + 1] as fate_stem_zh,
       'https://xlong928.github.io/Soul/sound-companion/#tap=' || c.id as nfc_url,
       o.recipient, o.phone, o.address, o.note, u.email as owner_email,
       o.shipped_at, o.tracking, c.doll_activated_at
  from public.doll_orders o
  join public.companions c on c.id = o.companion_id
  join public.species s on s.code = c.species_code
  left join auth.users u on u.id = o.owner_id;
