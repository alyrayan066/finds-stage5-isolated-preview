-- DRAFT ONLY: incomplete Stage 5B. Do not deploy to production.
-- Atomic checkout model; seller lifecycle and commission integration remain unfinished.
begin;
create table public.finds_carts (
 buyer_id uuid not null references public.buyer_accounts(id) on delete cascade,
 product_id text not null references public.products(id),
 added_at timestamptz not null default now(), primary key(buyer_id,product_id)
);
alter table public.finds_carts enable row level security;
revoke all on public.finds_carts from public,anon,authenticated;
grant select,insert,delete on public.finds_carts to authenticated;
create policy cart_read on public.finds_carts for select to authenticated using (buyer_id=auth.uid());
create policy cart_insert on public.finds_carts for insert to authenticated with check (buyer_id=auth.uid() and exists(select 1 from public.buyer_accounts where id=auth.uid()));
create policy cart_delete on public.finds_carts for delete to authenticated using (buyer_id=auth.uid());
create table public.finds_checkouts (
 id uuid primary key, buyer_id uuid not null references public.buyer_accounts(id), created_at timestamptz not null default now(), unique(id,buyer_id)
);
alter table public.finds_checkouts enable row level security;
revoke all on public.finds_checkouts from public,anon,authenticated;
grant select on public.finds_checkouts to authenticated;
create policy checkout_read on public.finds_checkouts for select to authenticated using (buyer_id=auth.uid() or public.is_finds_admin());
alter table public.orders add column checkout_id uuid references public.finds_checkouts(id);
create index orders_checkout on public.orders(checkout_id) where checkout_id is not null;
create table public.finds_order_items (
 order_id bigint not null references public.orders(id) on delete cascade,
 product_id text not null references public.products(id), product_name text not null, price numeric(12,2) not null,
 primary key(order_id,product_id)
);
alter table public.finds_order_items enable row level security;
revoke all on public.finds_order_items from public,anon,authenticated;
grant select on public.finds_order_items to authenticated;
create policy order_items_read on public.finds_order_items for select to authenticated using (exists(select 1 from public.orders o where o.id=order_id));
-- The client-generated request ID makes retries idempotent for the same buyer.
-- Products are row-locked in a consistent order. If any is unavailable, no order is created.
create function public.finds_checkout_draft(request_id uuid, buyer_name text, buyer_phone text, buyer_city text, buyer_address text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare uid uuid:=auth.uid(); ids text[]; grouped record; shop_rec record; created_order public.orders%rowtype; days text; unavailable jsonb; response jsonb;
begin
 if uid is null or not exists(select 1 from public.buyer_accounts where id=uid) then raise exception 'Buyer account required'; end if;
 if request_id is null then raise exception 'Request ID required'; end if;
 perform pg_advisory_xact_lock(hashtextextended('finds-checkout:'||request_id::text,0));
 if exists(select 1 from public.finds_checkouts where id=request_id) then
  if not exists(select 1 from public.finds_checkouts where id=request_id and buyer_id=uid) then raise exception 'Invalid request'; end if;
  select coalesce(jsonb_agg(jsonb_build_object('orderNumber',o.order_number,'shopName',s.name,'deliveryDays',o.delivery_days,'productName',o.product_name,'price',o.price) order by o.id),'[]'::jsonb) into response from public.orders o join public.shops s on s.id=o.shop_id where o.checkout_id=request_id;
  return jsonb_build_object('checkoutId',request_id,'orders',response);
 end if;
 buyer_phone:=regexp_replace(coalesce(buyer_phone,''),'[^0-9+]','','g');
 if length(trim(coalesce(buyer_name,''))) not between 2 and 120 or buyer_phone !~ '^\+?[0-9]{8,15}$' or length(trim(coalesce(buyer_city,''))) not between 2 and 50 or length(trim(coalesce(buyer_address,''))) not between 10 and 1000 then raise exception 'Invalid order details'; end if;
 perform 1 from public.finds_carts where buyer_id=uid order by product_id for update;
 select array_agg(product_id order by product_id) into ids from public.finds_carts where buyer_id=uid;
 if ids is null then raise exception 'Your cart is empty'; end if;
 if cardinality(ids)>100 then raise exception 'Cart limit is 100 pieces'; end if;
 perform 1 from public.products where id=any(ids) order by id for update;
 select coalesce(jsonb_agg(jsonb_build_object('id',p.id,'name',p.name) order by p.id),'[]'::jsonb) into unavailable from public.products p where p.id=any(ids) and p.status<>'available';
 if jsonb_array_length(unavailable)>0 then return jsonb_build_object('unavailable',unavailable); end if;
 insert into public.finds_checkouts(id,buyer_id) values(request_id,uid);
 for shop_rec in select sh.id,sh.name,sh.delivery_times,sh.other_cities_days from public.shops sh where exists(select 1 from public.products p where p.id=any(ids) and p.shop_id=sh.id) order by sh.id loop
  select x->>'days' into days from jsonb_array_elements(shop_rec.delivery_times) x where lower(x->>'city')=lower(trim(buyer_city)) limit 1;
  days:=coalesce(nullif(days,''),nullif(shop_rec.other_cities_days,''),'Not specified');
  select min(id) id, string_agg(name,', ' order by id) names, sum(price) total into grouped from public.products where id=any(ids) and shop_id=shop_rec.id;
  update public.products set status='ordered' where id=any(ids) and shop_id=shop_rec.id;
  insert into public.orders(product_id,shop_id,product_name,price,buyer_name,phone,city,address,delivery_days,buyer_id,checkout_id)
   values(grouped.id,shop_rec.id,grouped.names,grouped.total,trim(buyer_name),buyer_phone,trim(buyer_city),trim(buyer_address),days,uid,request_id) returning * into created_order;
  insert into public.finds_order_items(order_id,product_id,product_name,price) select created_order.id,id,name,price from public.products where id=any(ids) and shop_id=shop_rec.id;
 end loop;
 delete from public.finds_carts where buyer_id=uid and product_id=any(ids);
 select jsonb_agg(jsonb_build_object('orderNumber',o.order_number,'shopName',s.name,'deliveryDays',o.delivery_days,'productName',o.product_name,'price',o.price) order by o.id) into response from public.orders o join public.shops s on s.id=o.shop_id where o.checkout_id=request_id;
 return jsonb_build_object('checkoutId',request_id,'orders',response);
end $$;
revoke all on function public.finds_checkout_draft(uuid,text,text,text,text) from public,anon;
grant execute on function public.finds_checkout_draft(uuid,text,text,text,text) to authenticated;
commit;
