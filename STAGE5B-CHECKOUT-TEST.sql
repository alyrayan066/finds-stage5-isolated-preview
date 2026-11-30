-- Test project only. Run in Supabase SQL Editor; synthetic changes roll back.
begin;
insert into auth.users(id,email,raw_user_meta_data) values ('10000000-0000-0000-0000-000000000001','synthetic@example.invalid','{"finds_account_type":"buyer","name":"Test Buyer","phone":"01234567890"}');
insert into public.shops(id,name,delivery_times,other_cities_days) values ('s5b-test-a','Shop A','[{"city":"Cairo","days":"2-3"}]','4-5'),('s5b-test-b','Shop B','[{"city":"Cairo","days":"5-7"}]','8-9');
insert into public.products(id,shop_id,name,price,status) values ('s5b-p1','s5b-test-a','One',10,'available'),('s5b-p2','s5b-test-a','Two',20,'available'),('s5b-p3','s5b-test-b','Three',30,'available');
insert into public.finds_carts(buyer_id,product_id) values ('10000000-0000-0000-0000-000000000001','s5b-p1'),('10000000-0000-0000-0000-000000000001','s5b-p2'),('10000000-0000-0000-0000-000000000001','s5b-p3');
select set_config('request.jwt.claim.sub','10000000-0000-0000-0000-000000000001',true);
update public.products set status='sold' where id='s5b-p2';
do $$ declare r jsonb; begin r:=public.finds_checkout_draft('50000000-0000-0000-0000-000000000001','Test Buyer','01234567890','Cairo','An address long enough'); if jsonb_array_length(r->'unavailable')<>1 or r->'unavailable'->0->>'id'<>'s5b-p2' then raise exception 'unavailable test failed: %',r; end if; if exists(select from public.orders where checkout_id='50000000-0000-0000-0000-000000000001') then raise exception 'partial order created'; end if; end $$;
update public.products set status='available' where id='s5b-p2';
do $$ declare r jsonb; r2 jsonb; begin r:=public.finds_checkout_draft('50000000-0000-0000-0000-000000000001','Test Buyer','01234567890','Cairo','An address long enough'); r2:=public.finds_checkout_draft('50000000-0000-0000-0000-000000000001','Test Buyer','01234567890','Cairo','An address long enough'); if r<>r2 or jsonb_array_length(r->'orders')<>2 then raise exception 'grouping/idempotency failed: %',r; end if; if (select count(*) from public.finds_order_items)<>3 or (select count(*) from public.products where id like 's5b-p%' and status='ordered')<>3 then raise exception 'items not locked'; end if; if not exists(select from public.orders where shop_id='s5b-test-a' and delivery_days='2-3' and price=30) or not exists(select from public.orders where shop_id='s5b-test-b' and delivery_days='5-7' and price=30) then raise exception 'delivery totals failed'; end if; end $$;
select 'PASS: unavailable all-or-none, grouped orders, delivery, retry' as result;
rollback;
