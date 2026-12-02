-- 移除測試用的資料與功能（2026-12-02）
-- 1) 測試過的心伴 OWL-01-000001、測試流水號 OWL-01-990001～990020 全部刪除；正式流水號從 000001 重新開始
delete from public.companions where id = 'OWL-01-000001' or is_test;
update public.species set next_serial = 1 where code = 'OWL-01';

-- 2) 不再提供綁定測試流水號
drop function if exists public.bind_test_companion(text);

-- 3) 訂購實體娃娃一律要真的成年（拿掉測試號不檢查年齡的例外）
create or replace function public.order_doll(p_id text, p_recipient text, p_phone text, p_address text, p_note text default null) returns public.doll_orders
language plpgsql security definer set search_path = '' as $$
declare c public.companions; r public.doll_orders;
begin
  if auth.uid() is null then raise exception '需要登入' using errcode = '42501'; end if;
  select * into c from public.companions where id = p_id and owner_id = auth.uid();
  if not found then raise exception '這不是你的心伴'; end if;
  if c.born_at is null then raise exception '心伴還沒孵化'; end if;
  if c.born_at > now() - interval '30 months' then raise exception '心伴成年後才能訂購實體娃娃'; end if;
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

-- 4) 寄測試信的紀錄表不再需要
drop table if exists public.mail_tests;
