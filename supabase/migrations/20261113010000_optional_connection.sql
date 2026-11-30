-- Connection details are optional when adding a user.
-- Unique (owner_id, pppoe_username) still applies; Postgres allows many NULLs.
alter table public.subscribers alter column pppoe_username drop not null;
