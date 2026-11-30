-- Run only in the isolated Stage 4 + 5A test project; everything rolls back.
begin;
insert into auth.users(id,email,aud,role,raw_user_meta_data) values
 ('55555555-0000-4000-8000-000000000001','stage5a-one@finds.invalid','authenticated','authenticated','{"finds_account_type":"buyer","name":"Test One","phone":"+201111111111"}'),
 ('55555555-0000-4000-8000-000000000002','stage5a-two@finds.invalid','authenticated','authenticated','{"finds_account_type":"buyer","name":"Test Two","phone":"+202222222222"}');
insert into public.shops(id,name,other_cities_days) values ('stage5a-test','Synthetic shop','3-5');
insert into public.products(id,shop_id,name,price) values ('stage5a-p1','stage5a-test','Synthetic one',10),('stage5a-p2','stage5a-test','Synthetic two',20),('stage5a-p3','stage5a-test','Synthetic guest',30);
select public.place_finds_buyer_order('stage5a-p1','Test One','+201111111111','Cairo','Synthetic street address 1',null,'55555555-0000-4000-8000-000000000001');
select public.place_finds_buyer_order('stage5a-p2','Test Two','+202222222222','Cairo','Synthetic street address 2',null,'55555555-0000-4000-8000-000000000002');
select public.place_finds_buyer_order('stage5a-p3','Test Guest','+203333333333','Cairo','Synthetic street address 3',null,null);
do $$ declare n text; begin
 if (select count(*) from public.buyer_accounts where id in ('55555555-0000-4000-8000-000000000001','55555555-0000-4000-8000-000000000002'))<>2 then raise exception 'Signup trigger failed'; end if;
 if exists(select 1 from public.profiles where id in ('55555555-0000-4000-8000-000000000001','55555555-0000-4000-8000-000000000002')) then raise exception 'Buyer gained a role'; end if;
 select order_number into n from public.orders where product_id='stage5a-p3' and buyer_id is null;
 if n is null or public.track_finds_order(n,'+203333333333')->>'status'<>'received' then raise exception 'Guest tracking failed'; end if;
 if public.track_finds_order(n,'+209999999999') is not null then raise exception 'Guest tracking leaked'; end if;
end $$;
update public.orders set status='confirmed' where product_id='stage5a-p1';
update public.products set status='sold' where id='stage5a-p1';
select set_config('request.jwt.claim.sub','55555555-0000-4000-8000-000000000001',true);
set local role authenticated;
do $$ begin
 if (select count(*) from public.buyer_accounts)<>1 or not exists(select 1 from public.buyer_accounts where name='Test One') then raise exception 'Buyer profile RLS failed'; end if;
 if (select count(*) from public.orders)<>1 or not exists(select 1 from public.orders where product_id='stage5a-p1' and buyer_id=auth.uid()) then raise exception 'Buyer order RLS failed'; end if;
 if (select count(*) from public.finds_my_orders())<>1 or not exists(select 1 from public.finds_my_orders() where product_name='Synthetic one' and status='sold') then raise exception 'Buyer order list isolation failed'; end if;
 if public.is_finds_admin() or exists(select 1 from public.profiles) or exists(select 1 from public.shops) then raise exception 'Buyer seller/admin isolation failed'; end if;
 begin perform public.place_finds_buyer_order('stage5a-p1','x','x','x','x',null,auth.uid()); raise exception 'Buyer invoked privileged order wrapper'; exception when insufficient_privilege then null; end;
 begin update public.buyer_accounts set name='Forged' where id=auth.uid(); raise exception 'Buyer changed protected account'; exception when insufficient_privilege then null; end;
end $$;
select set_config('request.jwt.claim.sub','55555555-0000-4000-8000-000000000002',true);
do $$ begin if (select count(*) from public.orders)<>1 or not exists(select 1 from public.orders where product_id='stage5a-p2') or (select count(*) from public.finds_my_orders())<>1 or not exists(select 1 from public.finds_my_orders() where product_name='Synthetic two') then raise exception 'Second buyer isolation failed'; end if; end $$;
reset role;
select 'PASS: signup trigger, buyer ownership RLS, role isolation, guest order and tracking, service-only linking' as result;
rollback;
