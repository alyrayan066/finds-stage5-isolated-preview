-- Stage 5B integration, apply after 202612010007. Test thoroughly before any release.
begin;
-- A commission for a multi-piece shop order is earned when all its pieces are sold.
-- Existing single-piece commission rows and historical balances are not rewritten.
alter table public.finds_commissions add column order_id bigint references public.orders(id) on delete set null;
create unique index finds_one_current_order_commission on public.finds_commissions(order_id) where order_id is not null and status<>'Void';
create or replace function public.seller_order_decision(num text, decision text) returns void language plpgsql security definer set search_path='' as $$
declare o public.orders%rowtype;
begin
 select * into o from public.orders where order_number=num for update;
 if not found or not (public.owns_finds_shop(o.shop_id) or public.is_finds_admin()) then raise exception 'Order not found'; end if;
 if o.status <> 'received' then raise exception 'Order is no longer waiting for confirmation'; end if;
 if decision not in ('confirm','decline') then raise exception 'Invalid decision'; end if;
 if decision='confirm' and o.created_at <= now() - (select expiry_hours * interval '1 hour' from public.finds_order_settings where singleton) then raise exception 'This order has expired'; end if;
 if decision='confirm' then update public.orders set status='confirmed',updated_at=now() where id=o.id;
 else
  update public.orders set status='cancelled',updated_at=now() where id=o.id;
  update public.products set status='available' where status='ordered' and (id=o.product_id or id in (select product_id from public.finds_order_items where order_id=o.id));
 end if;
end $$;
create or replace function public.expire_finds_orders() returns integer language plpgsql security definer set search_path='' as $$
declare o record; n integer:=0;
begin
 perform set_config('finds.expiring','yes',true);
 for o in select id,product_id from public.orders where status='received' and created_at <= now()-(select expiry_hours * interval '1 hour' from public.finds_order_settings where singleton) for update skip locked loop
  update public.orders set status='cancelled',updated_at=now() where id=o.id;
  update public.products set status='available' where status='ordered' and (id=o.product_id or id in (select product_id from public.finds_order_items where order_id=o.id));
  n:=n+1;
 end loop;
 perform set_config('finds.expiring','no',true); return n;
end $$;
create or replace function public.admin_delete_test_order(num text) returns void language plpgsql security definer set search_path='' as $$
declare o public.orders%rowtype; ids text[];
begin
 if not public.is_finds_admin() then raise exception 'Admin access required'; end if;
 select * into o from public.orders where order_number=upper(trim(num)) for update;
 if not found then raise exception 'Order not found'; end if;
 select array_agg(product_id) into ids from public.finds_order_items where order_id=o.id;
 delete from public.orders where id=o.id;
 if o.status in ('received','confirmed','in_transit') then
  update public.products set status='available' where (id=o.product_id or id=any(coalesce(ids,array[]::text[]))) and status in ('ordered','in_transit');
 end if;
end $$;
-- Treat every item of a grouped order as belonging to its order, not only the representative piece.
create or replace function public.sync_finds_order_status() returns trigger language plpgsql security definer set search_path='' as $$
declare related bigint;
begin
 if old.status is not distinct from new.status then return new; end if;
 if new.status='available' and exists(select 1 from public.orders o where o.status in ('received','confirmed','in_transit') and (o.product_id=new.id or exists(select 1 from public.finds_order_items i where i.order_id=o.id and i.product_id=new.id))) then raise exception 'This piece has an active order; decline it first'; end if;
 if new.status<>'ordered' and exists(select 1 from public.orders o where o.status='received' and (o.product_id=new.id or exists(select 1 from public.finds_order_items i where i.order_id=o.id and i.product_id=new.id))) then raise exception 'Confirm or decline the waiting order first'; end if;
 if new.status='in_transit' then update public.orders o set status='in_transit',updated_at=now() where o.status='confirmed' and (o.product_id=new.id or exists(select 1 from public.finds_order_items i where i.order_id=o.id and i.product_id=new.id)); end if;
 if new.status='ordered' then update public.orders o set status='confirmed',updated_at=now() where o.status='in_transit' and (o.product_id=new.id or exists(select 1 from public.finds_order_items i where i.order_id=o.id and i.product_id=new.id)); end if;
 return new;
end $$;
create or replace function public.finds_log_product_order_event() returns trigger language plpgsql security definer set search_path='' as $$
declare oid bigint;
begin
 if old.status is not distinct from new.status then return new; end if;
 if new.status='sold' or (old.status='sold' and new.status<>'sold') then
  select o.id into oid from public.orders o where o.status in ('confirmed','in_transit') and (o.product_id=new.id or exists(select 1 from public.finds_order_items i where i.order_id=o.id and i.product_id=new.id)) order by o.created_at desc,o.id desc limit 1;
  if oid is not null then insert into public.finds_order_events(order_id,actor,message) values(oid,'Seller',new.name||': '||case when new.status='sold' then 'marked sold' else 'status reversed from sold to '||replace(new.status,'_',' ') end); end if;
 end if; return new;
end $$;
create or replace function public.finds_commission_product() returns trigger language plpgsql security definer set search_path='' as $$
declare s public.shops%rowtype; r numeric(4,3); cid bigint; ord public.orders%rowtype; all_sold boolean; has_group boolean;
begin
 if tg_op='UPDATE' and new.shop_id is distinct from old.shop_id and (exists(select 1 from public.finds_commissions where product_id=old.id) or exists(select 1 from public.finds_order_items where product_id=old.id)) then raise exception 'Cannot move a product with order or commission history'; end if;
 if tg_op='UPDATE' and old.status is not distinct from new.status then return new; end if;
 if tg_op='UPDATE' then
  select o.* into ord from public.orders o join public.finds_order_items i on i.order_id=o.id where i.product_id=new.id and o.status in ('confirmed','in_transit') order by o.created_at desc,o.id desc limit 1;
  has_group:=found;
 else has_group:=false; end if;
 if has_group then
  perform pg_advisory_xact_lock(hashtextextended('finds-commission:'||new.shop_id,0));
  if old.status='sold' and new.status<>'sold' then
   update public.finds_commissions set status='Void',voided_at=now() where order_id=ord.id and status<>'Void' returning id into cid;
   if cid is not null then insert into public.finds_commission_events(shop_id,commission_id,action,actor_id) values(new.shop_id,cid,'reversal',auth.uid()); end if;
  elsif new.status='sold' then
   select not exists(select 1 from public.finds_order_items i join public.products p on p.id=i.product_id where i.order_id=ord.id and p.status<>'sold') into all_sold;
   select * into s from public.shops where id=new.shop_id;
   if all_sold and s.commission_live_at is not null and s.commission_live_at<=now() and not exists(select 1 from public.finds_commissions where order_id=ord.id and status<>'Void') then
    r:=case when now()<s.commission_live_at+s.commission_free_days*interval '1 day' then 0 else 0.1 end;
    insert into public.finds_commissions(shop_id,product_id,product_name,price,rate,amount,sold_by,order_id) values(ord.shop_id,ord.product_id,ord.product_name,ord.price,r,round(ord.price*r,2),auth.uid(),ord.id) returning id into cid;
    insert into public.finds_commission_events(shop_id,commission_id,action,actor_id) values(ord.shop_id,cid,'sale',auth.uid());
   end if;
  end if;
  return new;
 end if;
 -- Preserve Stage 4 behavior for non-cart sales and legacy single-piece orders.
 if (tg_op='INSERT' and new.status='sold') or (tg_op='UPDATE' and old.status is distinct from new.status and new.status='sold') then
  perform pg_advisory_xact_lock(hashtextextended('finds-commission:'||new.shop_id,0)); select * into s from public.shops where id=new.shop_id;
  if s.commission_live_at is null or s.commission_live_at>now() then return new; end if;
  r:=case when now()<s.commission_live_at+s.commission_free_days*interval '1 day' then 0 else 0.1 end;
  insert into public.finds_commissions(shop_id,product_id,product_name,price,rate,amount,sold_by) values(new.shop_id,new.id,new.name,new.price,r,round(new.price*r,2),auth.uid()) returning id into cid;
  insert into public.finds_commission_events(shop_id,commission_id,action,actor_id) values(new.shop_id,cid,'sale',auth.uid());
 elsif tg_op='UPDATE' and old.status='sold' and new.status<>'sold' then
  perform pg_advisory_xact_lock(hashtextextended('finds-commission:'||old.shop_id,0));
  update public.finds_commissions set status='Void',voided_at=now() where product_id=old.id and order_id is null and status<>'Void' returning id into cid;
  if cid is not null then insert into public.finds_commission_events(shop_id,commission_id,action,actor_id) values(old.shop_id,cid,'reversal',auth.uid()); end if;
 end if;
 return new;
end $$;
-- Consent is required on the server, including on direct RPC calls.
revoke execute on function public.finds_checkout_draft(uuid,text,text,text,text) from authenticated;
create function public.finds_checkout(request_id uuid, buyer_name text, buyer_phone text, buyer_city text, buyer_address text, consent boolean) returns jsonb language plpgsql security definer set search_path='' as $$
begin
 if consent is distinct from true then raise exception 'Consent required'; end if;
 return public.finds_checkout_draft(request_id,buyer_name,buyer_phone,buyer_city,buyer_address);
end $$;
revoke all on function public.finds_checkout(uuid,text,text,text,text,boolean) from public,anon;
grant execute on function public.finds_checkout(uuid,text,text,text,text,boolean) to authenticated;
-- Return grouping and shop/delivery details only to the owning buyer.
drop function public.finds_my_orders();
create function public.finds_my_orders() returns table(order_number text,product_name text,price numeric,status text,created_at timestamptz,checkout_id uuid,shop_name text,delivery_days text)
language sql stable security definer set search_path='' as $$
 select o.order_number,o.product_name,o.price,
 case when o.status in ('confirmed','in_transit') and ((o.checkout_id is null and p.status='sold') or (o.checkout_id is not null and not exists(select 1 from public.finds_order_items i join public.products q on q.id=i.product_id where i.order_id=o.id and q.status<>'sold'))) then 'sold' else o.status end,
 o.created_at,o.checkout_id,s.name,o.delivery_days
 from public.orders o join public.products p on p.id=o.product_id join public.shops s on s.id=o.shop_id where o.buyer_id=auth.uid() order by o.created_at desc,o.id desc
$$;
revoke all on function public.finds_my_orders() from public,anon,authenticated;
grant execute on function public.finds_my_orders() to authenticated;
commit;
