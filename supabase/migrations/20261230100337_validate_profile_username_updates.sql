create or replace function public.sync_auth_username()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
declare
  profile_username text;
begin
  if new.raw_user_meta_data ? 'username' then
    profile_username := btrim(coalesce(new.raw_user_meta_data ->> 'username', ''));
    if char_length(profile_username) not between 1 and 32 then
      raise exception 'Username must be between 1 and 32 characters'
        using errcode = '22023';
    end if;

    update public.users
       set username = profile_username
     where user_id = new.id;
  end if;

  return new;
end;
$$;

revoke all on function public.sync_auth_username() from public, anon, authenticated;