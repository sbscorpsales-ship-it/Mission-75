-- Daily action progress is private member data.
-- RLS policies already scope rows to auth.uid(); remove the unnecessary
-- table-level anon grants as an additional defense-in-depth boundary.
REVOKE ALL ON TABLE public.daily_action_progress FROM anon;
