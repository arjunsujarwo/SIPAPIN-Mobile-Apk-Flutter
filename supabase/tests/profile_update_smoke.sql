begin;
create temporary table profile_test_accounts on commit drop as
select distinct on (role) id, role, full_name, avatar_url
from public.profiles
where role in ('admin', 'user') and account_status = 'active'
order by role, id;
grant select on profile_test_accounts to authenticated;
set local role authenticated;
do $$
declare
  account record;
  result public.profiles%rowtype;
  tested integer := 0;
begin
  for account in select * from profile_test_accounts loop
    perform set_config('request.jwt.claim.sub', account.id::text, true);
    select * into result from public.update_own_profile(account.full_name, null);
    if result.id is distinct from account.id or result.full_name is distinct from trim(account.full_name)
       or result.avatar_url is distinct from account.avatar_url then
      raise exception 'Profile update failed for role %', account.role;
    end if;
    select * into result from public.update_own_profile(account.full_name, 'https://example.invalid/test-avatar.jpg');
    if result.id is distinct from account.id or result.avatar_url is distinct from 'https://example.invalid/test-avatar.jpg' then
      raise exception 'Profile avatar update failed for role %', account.role;
    end if;
    tested := tested + 1;
  end loop;
  if tested <> 2 then
    raise exception 'Expected active admin and user accounts; found %', tested;
  end if;
  if has_function_privilege('anon', 'public.update_own_profile(text,text)', 'execute') then
    raise exception 'Anonymous role can execute profile update';
  end if;
end $$;
rollback;
