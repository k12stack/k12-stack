# Sign-in (Wave 1, Phase A and ID-03)

Work order `docs/work-orders/2026-12-03-money-and-people-loop.md`. Decision 0003 (G6): build every provider now; a
provider the project has not turned on says "not connected in this demo".

## What exists (0143)

- **Buttons.** `app/signin.js` draws "Continue with Google" and "Continue with Microsoft" on every sign-in screen (the
  start page, careers, district portals). It asks Supabase which providers are on (`/auth/v1/settings`, `external`);
  one that is off is a disabled button saying "not connected in this demo".
- **Microsoft** is Supabase's `azure` provider with the `email` scope. Source:
  https://supabase.com/docs/guides/auth/social-sign-in/auth-azure, read 2026-12-03. That page also recommends the
  optional `xms_edov` claim on the Entra app, so Supabase can tell whether Microsoft verified the email: set it when
  the app is registered.
- **One person, one staff record.** `link_staff_account` links a sign-in to a staff record only once the provider has
  verified the email (`email_confirmed_at`). A second account with the same email finds the record taken and gets
  nothing.
- **District rules** (`org_sign_in`, `save_org_sign_in`, Core › Sign-in, import kind `sign_in_rules`): allowed
  providers, email domains and Microsoft tenant ids. Enforced inside `current_person_id()`, so a sign-in outside the
  rules is no staff member for any server function or row policy. `check_sign_in()` logs the refusal at session start
  and the app signs the person out with the reason. A save that would lock out the person saving is refused.
- The action is `system.sign_in.configure` (the work order wrote `core.sign_in.configure`): `check_authority` gives
  `system.%` to the System Architect alone, which is what the card asked for.

## For the owner, to turn Microsoft on

1. Entra ID › App registrations › New registration. Redirect URI `https://<project-ref>.supabase.co/auth/v1/callback`.
2. Add a client secret; put the client id and secret in Supabase › Authentication › Providers › Azure.
3. Add the `xms_edov` and `email` optional claims (Supabase's page above shows the manifest change).
4. Optional: a tenant URL there limits Microsoft sign-in to one directory for the whole project; a district's own
   tenant list in Core › Sign-in limits it per district.

## Open

- Which claim Supabase fills with the Entra tenant id (`user_metadata.custom_claims.tid` or the issuer URL): both are
  read. Confirm on the first live Entra sign-in.
