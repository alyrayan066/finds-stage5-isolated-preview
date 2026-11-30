-- Isolated test project only: run in parallel with STAGE5B-RACE-A.sql in a separate SQL Editor session.
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','20000000-0000-0000-0000-000000000002',true);
select jsonb_build_object('checkout',public.finds_checkout('50000000-0000-0000-0000-000000000032','Synthetic Buyer','01234567890','Cairo','Synthetic address long enough',true),'hold',pg_sleep(4)) as result;
commit;
