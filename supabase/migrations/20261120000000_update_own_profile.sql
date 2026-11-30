create or replace function public.update_own_profile(
  p_full_name text,
  p_avatar_url text default null
)
returns setof public.profiles
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
declare
  caller_id uuid := auth.uid();
begin
  if caller_id is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;
  if p_full_name is null or length(trim(p_full_name)) = 0 then
    raise exception 'Name is required' using errcode = '22023';
  end if;
  return query
    update public.profiles
       set full_name = trim(p_full_name),
           avatar_url = coalesce(p_avatar_url, avatar_url)
     where id = caller_id and account_status = 'active'
     returning *;
end;
$$;
revoke all on function public.update_own_profile(text, text) from public, anon;
grant execute on function public.update_own_profile(text, text) to authenticated;
