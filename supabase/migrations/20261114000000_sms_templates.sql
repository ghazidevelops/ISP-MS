-- Owner-defined SMS templates. Placeholders like {name}, {amount}, {date}
-- are filled in by the app when sending.
create table if not exists public.sms_templates (
  id          uuid primary key default gen_random_uuid(),
  owner_id    uuid not null default auth.uid() references auth.users(id) on delete cascade,
  title       text not null check (length(trim(title)) > 0),
  body        text not null check (length(trim(body)) > 0),
  created_at  timestamptz not null default now()
);

create index if not exists sms_templates_owner on public.sms_templates (owner_id, created_at);

alter table public.sms_templates enable row level security;

drop policy if exists "own sms templates" on public.sms_templates;
create policy "own sms templates" on public.sms_templates
  for all using (owner_id = auth.uid()) with check (owner_id = auth.uid());
