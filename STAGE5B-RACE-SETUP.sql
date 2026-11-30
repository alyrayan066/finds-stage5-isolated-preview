-- Isolated test database ONLY. These synthetic fixtures persist until the companion cleanup script runs.
begin;
insert into auth.users(id,email,aud,role,raw_user_meta_data) values
('20000000-0000-0000-0000-000000000001','finds5b-buyer-a@example.invalid','authenticated','authenticated','{"finds_account_type":"buyer","name":"Synthetic Buyer A","phone":"01234567890"}'),
('20000000-0000-0000-0000-000000000002','finds5b-buyer-b@example.invalid','authenticated','authenticated','{"finds_account_type":"buyer","name":"Synthetic Buyer B","phone":"01234567891"}'),
('20000000-0000-0000-0000-000000000003','finds5b-seller-a@example.invalid','authenticated','authenticated','{}'),
('20000000-0000-0000-0000-000000000004','finds5b-seller-b@example.invalid','authenticated','authenticated','{}');
insert into public.profiles(id,role) values ('20000000-0000-0000-0000-000000000003','seller'),('20000000-0000-0000-0000-000000000004','seller');
insert into public.shops(id,name,owner_id,other_cities_days,delivery_times) values
('race-shop-a','Synthetic 5B Shop A','20000000-0000-0000-0000-000000000003','4-5','[{"city":"Cairo","days":"1-2"}]'),
('race-shop-b','Synthetic 5B Shop B','20000000-0000-0000-0000-000000000004','8-9','[{"city":"Cairo","days":"3-4"}]');
insert into public.products(id,shop_id,name,price) values ('race-piece','race-shop-a','Race piece',5),('race-a1','race-shop-a','Synthetic Jacket',10),('race-a2','race-shop-a','Synthetic Shirt',20),('race-b1','race-shop-b','Synthetic Shoes',30),('race-guest','race-shop-b','Synthetic Guest Piece',40);
insert into public.finds_carts(buyer_id,product_id) values ('20000000-0000-0000-0000-000000000001','race-piece'),('20000000-0000-0000-0000-000000000002','race-piece');
commit;
