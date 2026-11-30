-- ONLY the dedicated mksojjqyecfqoylbdwwe test project. Never run on production.
-- Removes only the explicitly named synthetic fixtures from the concurrency test.
begin;
do $$ begin
 if exists(select 1 from public.orders where shop_id in ('race-shop-a','race-shop-b') and (((checkout_id='50000000-0000-0000-0000-000000000031' and buyer_id='20000000-0000-0000-0000-000000000001') or (checkout_id='50000000-0000-0000-0000-000000000032' and buyer_id='20000000-0000-0000-0000-000000000002')) is not true)) or (select count(*) from public.orders where shop_id in ('race-shop-a','race-shop-b'))>1 then raise exception 'Unexpected order: stop and inspect'; end if;
 if exists(select 1 from public.products where shop_id in ('race-shop-a','race-shop-b') and id not in ('race-piece','race-a1','race-a2','race-b1','race-guest')) then raise exception 'Unexpected product: stop and inspect'; end if;
 if exists(select 1 from public.finds_carts where product_id in ('race-piece','race-a1','race-a2','race-b1','race-guest') and buyer_id not in ('20000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000002')) then raise exception 'Unexpected cart: stop and inspect'; end if;
 if exists(select 1 from public.finds_commissions where shop_id in ('race-shop-a','race-shop-b')) or exists(select 1 from public.finds_commission_payments where shop_id in ('race-shop-a','race-shop-b')) then raise exception 'Unexpected financial records: stop and inspect'; end if;
 if exists(select 1 from public.shops where id='race-shop-a' and (name<>'Synthetic 5B Shop A' or owner_id<>'20000000-0000-0000-0000-000000000003')) or exists(select 1 from public.shops where id='race-shop-b' and (name<>'Synthetic 5B Shop B' or owner_id<>'20000000-0000-0000-0000-000000000004')) then raise exception 'Unexpected shop identity: stop and inspect'; end if;
end $$;
delete from public.orders where shop_id='race-shop-a' and ((checkout_id='50000000-0000-0000-0000-000000000031' and buyer_id='20000000-0000-0000-0000-000000000001') or (checkout_id='50000000-0000-0000-0000-000000000032' and buyer_id='20000000-0000-0000-0000-000000000002'));
delete from public.finds_checkouts where (id='50000000-0000-0000-0000-000000000031' and buyer_id='20000000-0000-0000-0000-000000000001') or (id='50000000-0000-0000-0000-000000000032' and buyer_id='20000000-0000-0000-0000-000000000002');
delete from public.finds_carts where buyer_id in ('20000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000002') and product_id in ('race-piece','race-a1','race-a2','race-b1','race-guest');
delete from public.status_log where product_id in ('race-piece','race-a1','race-a2','race-b1','race-guest');
delete from public.products where id in ('race-piece','race-a1','race-a2','race-b1','race-guest') and shop_id in ('race-shop-a','race-shop-b');
delete from public.shops where id in ('race-shop-a','race-shop-b') and name in ('Synthetic 5B Shop A','Synthetic 5B Shop B');
delete from auth.users where id in ('20000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000002','20000000-0000-0000-0000-000000000003','20000000-0000-0000-0000-000000000004','20000000-0000-0000-0000-000000000005') and email like 'finds5b-%@example.invalid';
commit;
select 'Synthetic concurrency fixtures removed' as result;
