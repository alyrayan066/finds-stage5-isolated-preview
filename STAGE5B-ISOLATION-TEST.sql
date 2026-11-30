begin;
insert into auth.users(id,email,raw_user_meta_data) values
('10000000-0000-0000-0000-000000000011','test11@example.invalid','{"finds_account_type":"buyer","name":"Buyer Eleven","phone":"01234567890"}'),
('10000000-0000-0000-0000-000000000012','test12@example.invalid','{"finds_account_type":"buyer","name":"Buyer Twelve","phone":"01234567890"}');
insert into public.shops(id,name,other_cities_days) values ('rls-shop','RLS synthetic','3-5');
insert into public.products(id,shop_id,name,price) values ('rls-piece','rls-shop','RLS piece',10);
insert into public.finds_carts(buyer_id,product_id) values ('10000000-0000-0000-0000-000000000011','rls-piece');
set local role authenticated;
select set_config('request.jwt.claim.sub','10000000-0000-0000-0000-000000000012',true);
do $$ begin if exists(select 1 from public.finds_carts) then raise exception 'another buyer cart visible'; end if; begin insert into public.finds_carts(buyer_id,product_id) values ('10000000-0000-0000-0000-000000000011','rls-piece'); raise exception 'insert was allowed'; exception when insufficient_privilege then null; end; end $$;
select 'PASS: other buyer cart hidden and cross-buyer insert denied' as result;
rollback;
