-- 離線補送：沒網路時孵化、通知主人，連上網路後才送到資料庫，所以讓 App 帶上「實際發生的時間」
-- 時間會被限制在合理範圍內（孵化：領取時間～現在；通知：7 天前～現在），不能填未來或太久以前

drop function public.hatch_companion(text);
create function public.hatch_companion(p_id text, p_at timestamptz default null) returns public.companions
language plpgsql security definer set search_path = '' as $$
declare r public.companions;
begin
  update public.companions
     set born_at = least(now(), greatest(registered_at, coalesce(p_at, now())))
   where id = p_id and owner_id = auth.uid() and born_at is null
  returning * into r;
  if not found then
    select * into r from public.companions where id = p_id and owner_id = auth.uid();
    if not found then raise exception '這不是你的心伴'; end if;
  end if;
  return r;
end $$;
revoke all on function public.hatch_companion(text, timestamptz) from public, anon;
grant execute on function public.hatch_companion(text, timestamptz) to authenticated;

drop function public.report_found(text, double precision, double precision, text);
create function public.report_found(p_id text, p_lat double precision, p_lon double precision, p_landmark text default null, p_at timestamptz default null) returns boolean
language plpgsql security definer set search_path = '' as $$
declare o uuid; t timestamptz := least(now(), greatest(now() - interval '7 days', coalesce(p_at, now())));
begin
  if auth.uid() is null then raise exception '需要登入' using errcode = '42501'; end if;
  select owner_id into o from public.companions where id = upper(p_id);
  if o is null or o = auth.uid() then return false; end if;
  if exists (select 1 from public.found_reports
              where companion_id = upper(p_id) and reporter_id = auth.uid() and reported_at > t - interval '6 hours') then
    return true;
  end if;
  insert into public.found_reports (companion_id, owner_id, reporter_id, lat, lon, landmark, reported_at)
  values (upper(p_id), o, auth.uid(), round(p_lat::numeric, 4)::double precision, round(p_lon::numeric, 4)::double precision, left(p_landmark, 40), t);
  return true;
end $$;
revoke all on function public.report_found(text, double precision, double precision, text, timestamptz) from public, anon;
grant execute on function public.report_found(text, double precision, double precision, text, timestamptz) to authenticated;
