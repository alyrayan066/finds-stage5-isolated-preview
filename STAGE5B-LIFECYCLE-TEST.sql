begin;
insert into auth.users(id,email,raw_user_meta_data) values
('10000000-0000-0000-0000-000000000021','buyer21@example.invalid','{"finds_account_type":"buyer","name":"Test Buyer","phone":"01234567890"}'),
('10000000-0000-0000-0000-000000000022','seller22@example.invalid','{}'),
('10000000-0000-0000-0000-000000000023','seller23@example.invalid','{}'),
('10000000-0000-0000-0000-000000000024','admin24@example.invalid','{}');
insert into public.profiles(id,role) values ('10000000-0000-0000-0000-000000000022','seller'),('10000000-0000-0000-0000-000000000023','seller'),('10000000-0000-0000-0000-000000000024','admin');
insert into public.shops(id,name,owner_id,other_cities_days,delivery_times,commission_live_at,commission_free_days) values
('life-a','Synthetic A','10000000-0000-0000-0000-000000000022','4-5','[{"city":"Cairo","days":"2-3"}]',now()-interval '30 days',14),
('life-b','Synthetic B','10000000-0000-0000-0000-000000000023','4-5','[{"city":"Cairo","days":"5-6"}]',now()-interval '30 days',14);
insert into public.products(id,shop_id,name,price) values ('life-a1','life-a','A one',10),('life-a2','life-a','A two',20),('life-b1','life-b','B one',30),('life-b2','life-b','B two',40),('life-b3','life-b','B guest',10);
insert into public.finds_carts(buyer_id,product_id) select '10000000-0000-0000-0000-000000000021',id from public.products where id in ('life-a1','life-a2','life-b1','life-b2');
select set_config('request.jwt.claim.sub','10000000-0000-0000-0000-000000000021',true);
do $$ declare v jsonb; begin
 v:=public.finds_checkout('50000000-0000-0000-0000-000000000021','Test Buyer','01234567890','Cairo','A synthetic address',true);
 if jsonb_array_length(v->'orders')<>2 then raise exception 'not two shop orders %',v; end if;
 if (select count(*) from public.finds_my_orders() where checkout_id='50000000-0000-0000-0000-000000000021')<>2 then raise exception 'buyer order grouping failed'; end if;
end $$;
select set_config('request.jwt.claim.sub','10000000-0000-0000-0000-000000000022',true);
do $$ declare n text; begin select order_number into n from public.orders where shop_id='life-a'; perform public.seller_order_decision(n,'decline');
 if (select count(*) from public.products where id in ('life-a1','life-a2') and status='available')<>2 then raise exception 'decline did not release both'; end if;
 if (select count(*) from public.products where id in ('life-b1','life-b2') and status='ordered')<>2 then raise exception 'decline affected other shop'; end if;
end $$;
select set_config('request.jwt.claim.sub','10000000-0000-0000-0000-000000000023',true);
do $$ declare n text; begin select order_number into n from public.orders where shop_id='life-b'; perform public.seller_order_decision(n,'confirm');
 update public.products set status='sold' where id='life-b1';
 if exists(select 1 from public.finds_commissions where shop_id='life-b') then raise exception 'commission too early'; end if;
 update public.products set status='sold' where id='life-b2';
 if not exists(select 1 from public.finds_commissions where shop_id='life-b' and amount=7 and price=70 and order_id is not null and status='Unpaid') then raise exception 'aggregated commission wrong'; end if;
 update public.products set status='ordered' where id='life-b2';
 if not exists(select 1 from public.finds_commissions where shop_id='life-b' and amount=7 and status='Void') then raise exception 'reversal missing'; end if;
 update public.products set status='sold' where id='life-b2';
 if (select count(*) from public.finds_commissions where shop_id='life-b' and status='Unpaid')<>1 then raise exception 'replacement commission wrong'; end if;
end $$;
-- Test expiry on another checkout, without altering the confirmed other shop.
select set_config('request.jwt.claim.sub','10000000-0000-0000-0000-000000000021',true);
insert into public.finds_carts(buyer_id,product_id) values ('10000000-0000-0000-0000-000000000021','life-a1'),('10000000-0000-0000-0000-000000000021','life-a2');
select public.finds_checkout('50000000-0000-0000-0000-000000000022','Test Buyer','01234567890','Cairo','A synthetic address',true);
update public.orders set created_at=now()-interval '49 hours' where checkout_id='50000000-0000-0000-0000-000000000022';
select public.expire_finds_orders();
do $$ begin if (select count(*) from public.products where id in ('life-a1','life-a2') and status='available')<>2 then raise exception 'expiry release failed'; end if; if not exists(select from public.orders where shop_id='life-b' and status='confirmed') then raise exception 'other shop changed'; end if; end $$;
-- Existing guest single-piece RPC remains usable.
do $$ declare v jsonb; begin v:=public.place_finds_buyer_order('life-b3','Guest Test','01234567890','Cairo','A synthetic address',null,null); if public.track_finds_order(v->>'orderNumber','01234567890')->>'status'<>'received' then raise exception 'guest tracking failed'; end if; end $$;
select 'PASS: decline, expiry, commission reversal, buyer grouping, guest track' as result;
rollback;
