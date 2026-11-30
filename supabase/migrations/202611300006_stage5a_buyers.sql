-- Stage 5A. Apply after 202611300005_stage4.sql; no existing orders are backfilled.
begin;
create table public.buyer_accounts (
 id uuid primary key references auth.users(id) on delete cascade,
 name text not null check (length(trim(name)) between 2 and 120),
 phone text not null check (phone ~ '^\+?[0-9]{8,15}$')
);
alter table public.buyer_accounts enable row level security;
revoke all on public.buyer_accounts from public, anon, authenticated;
grant select on public.buyer_accounts to authenticated;
create policy buyer_accounts_own_read on public.buyer_accounts for select to authenticated using (id = auth.uid());
grant all on public.buyer_accounts to service_role;

-- Only new public signups marked as buyers get a buyer record; no seller/admin role is created.
create function public.create_buyer_account() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.raw_user_meta_data->>'finds_account_type' = 'buyer' then
  insert into public.buyer_accounts(id,name,phone) values(new.id,trim(new.raw_user_meta_data->>'name'),regexp_replace(new.raw_user_meta_data->>'phone','[^0-9+]','','g'));
 end if;
 return new;
end $$;
revoke all on function public.create_buyer_account() from public, anon, authenticated;
create trigger finds_create_buyer_account after insert on auth.users for each row execute function public.create_buyer_account();

alter table public.orders add column buyer_id uuid references auth.users(id) on delete set null;
create index orders_buyer_id_created_at on public.orders(buyer_id,created_at desc) where buyer_id is not null;
create policy orders_buyer_own_read on public.orders for select to authenticated using (buyer_id = auth.uid());

-- Service-only wrapper: identity is verified by the Edge Function, never supplied by the browser.
-- Original order insertion and linking occur in one transaction, or neither does.
create function public.place_finds_buyer_order(pid text, buyer text, buyer_phone text, buyer_city text, buyer_address text, pin text, account_id uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare result jsonb;
begin
 if account_id is not null and not exists(select 1 from public.buyer_accounts where id=account_id) then
  raise exception 'Buyer account required';
 end if;
 result := public.place_finds_order(pid,buyer,buyer_phone,buyer_city,buyer_address,pin);
 if account_id is not null then
  update public.orders set buyer_id=account_id where order_number=result->>'orderNumber';
  if not found then raise exception 'Order linking failed'; end if;
 end if;
 return result;
end $$;
revoke all on function public.place_finds_buyer_order(text,text,text,text,text,text,uuid) from public, anon, authenticated;
grant execute on function public.place_finds_buyer_order(text,text,text,text,text,text,uuid) to service_role;

-- Sold is represented by the product state in Stages 2–4, not by orders.status.
-- Return only the authenticated buyer's own minimal order fields.
create function public.finds_my_orders() returns table(order_number text,product_name text,price numeric,status text,created_at timestamptz)
language sql stable security definer set search_path='' as $$
 select o.order_number,o.product_name,o.price,
  case when p.status='sold' and o.status in ('confirmed','in_transit') then 'sold' else o.status end,
  o.created_at
 from public.orders o join public.products p on p.id=o.product_id
 where o.buyer_id=auth.uid() order by o.created_at desc
$$;
revoke all on function public.finds_my_orders() from public, anon, authenticated;
grant execute on function public.finds_my_orders() to authenticated;
commit;
