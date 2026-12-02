-- 寄測試信的紀錄（只有雲端函式用 service role 讀寫，用來限制次數：每個帳號 10 分鐘內最多 3 封）
create table public.mail_tests (
  id       bigint generated always as identity primary key,
  user_id  uuid not null references auth.users(id) on delete cascade,
  sent_at  timestamptz not null default now()
);
create index mail_tests_user_idx on public.mail_tests(user_id, sent_at desc);
alter table public.mail_tests enable row level security;
revoke all on public.mail_tests from anon, authenticated;
