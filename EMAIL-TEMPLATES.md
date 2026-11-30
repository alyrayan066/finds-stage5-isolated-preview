# Finds authentication email templates — review only

Set these on the isolated project's Authentication > Email Templates page. They use Supabase's one-use `{{ .ConfirmationURL }}`. Do not put real links or credentials in the repository. Disable Resend open/click tracking: link rewriting can break Supabase Auth links. A link scanner can consume a single-use link; investigate any expiry before release.

## Confirm signup
Subject: `Finds: confirm your email`

HTML:
```html
<p>Confirm your email address to finish creating your Finds account.</p>
<p><a href="{{ .ConfirmationURL }}">Confirm your email</a></p>
<p>If you did not create a Finds account, you can ignore this email.</p>
```
Plain-text content (for a sender that supports a multipart alternative):
```text
Confirm your email address to finish creating your Finds account.

{{ .ConfirmationURL }}

If you did not create a Finds account, you can ignore this email.
```

## Password reset
Subject: `Finds: reset your password`

HTML:
```html
<p>Use the link below to reset your Finds password.</p>
<p><a href="{{ .ConfirmationURL }}">Reset your password</a></p>
<p>If you did not request this, you can ignore this email.</p>
```
Plain-text content (for a sender that supports a multipart alternative):
```text
Use the link below to reset your Finds password.

{{ .ConfirmationURL }}

If you did not request this, you can ignore this email.
```

**NOT VERIFIED:** The HTML templates and plain-text alternatives are prepared but not installed or delivered. Supabase's hosted template editor documents HTML content, not a separate plain-text field. Do not assume it sends multipart/alternative: inspect original MIME. If it does not, implement and test a securely verified Supabase Send Email Hook that supports all existing Auth email types before replacing SMTP; do not switch on a partial signup/reset-only hook, which would break invitations and other flows. https://supabase.com/docs/guides/auth/auth-hooks/send-email-hook
