-- Core › Signatures demo (0204). Synthetic. Load after supabase/seed/demo.sql; never run in a real district.
-- Two envelopes on papers the app serves itself (app/samples, built by scripts/build_signature_samples.mjs):
--   * a vendor agreement the vendor has signed, now waiting on the Demo Operations Chief (sign it from Signatures › Sign now);
--   * a field trip permission form out to a guardian, who proves who she is with an emailed code.
-- The trail is written through _sig_log, so its hash chain is real. Demo districts log emails but never send them.
do $$
declare o uuid := 'a0000000-0000-0000-0000-000000000001';
  buyer uuid := 'd0000000-0000-0000-0000-000000000005'; coo uuid := 'd0000000-0000-0000-0000-000000000003'; teacher uuid := 'd0000000-0000-0000-0000-000000000012';
  e1 uuid := '5a9e0000-0000-4000-8000-000000000001'; e2 uuid := '5a9e0000-0000-4000-8000-000000000002';
  v uuid := '5a9e0000-0000-4000-8000-0000000000a1'; c uuid := '5a9e0000-0000-4000-8000-0000000000a2'; g uuid := '5a9e0000-0000-4000-8000-0000000000a3';
  sig text := 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAPAAAABGCAYAAADyxhn6AAAABmJLR0QA/wD/AP+gvaeTAAANw0lEQVR4nO3de3Bc1X0H8O/33JW0T4s1lq1dm1dKzMN9JLiGhKczQyF6rKkzqANuYQhTYJzOpGkDaZq2g5khQCYzENqBFMijJBBMaUNiWTaEljo8kvJwyvtVGsDYWhtsFml3tStr7/n2j70GISRrJa1kWzqfv/aee+/Zn+z96Zx7ztkjwHEcx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3Ecx3EcxzmE8EAHcKDEF61eSFbaZXQ0oRJgXmnay4d3796QP9CxOU6t5lwCJ9KZBZKuA/BFAKERpwdA3mk9Xjvw9obeAxSi4wAA4qmOE0jP5ns3vDrWNXMqgeOpjhMIbhZw1DiX5gldmc/23D5DoTnOBxKL25dK3rWQzgfgk+Z3x0piM/PhHRjNizLHANwyLHl/Q+ALNmQWG898kuRlAJ4JziUE3hZPdd7d0tIVP4BhO3NIdMG5qXiq87uS9wKkrloa2LnRAqcz0bj0JIBlQcn3CtnCWmBLZcSVTKQ7L5FwM4BEUPaiT6+t1Pvzt2c4ameOCKfajwrRXAXhUgCRD06Q/2VlrxrI9mwd6945kcDxVOYmQF8BAAj3FnZuvBCAxro+sbh9qXxzH4jfD4rehrzPF3b+/KWZinnWOnplOLY3cSahU2HxaRCfAJACEAMQBpAHUBSwjdSbsnyTxBvG2v/pjww8ize3lA/0j1AvsUXtv2c876sC1kBqGHbqWcF+vZjd9MB4dcz6BE4s7vysLB4LHhf+t0B+Cr3dA+PeuKQrEvdLdwNYHZS8Z6xt79+16YlpD3oWSqRXnSbZtQAyAOZNqhJyiNJzAp4S+CtL/LLU272t7sFOp2PbmmJF73xCawGeNuLss6BuKPSu+Fdgna2lulmewCtD8VT8aQB/AMCSPCvf2/1Y7fd3efFU+VZAlwcF/aRpz/dueHy6Ip5tEunM6ZK+BeDUUU7nCLwuYDuBgsASYBMiExSOEXA0qy3zmAS9acBHQGwxFf+Rvnc2/9/0/TSTxkQ6c5pgL4T4JwAWfPS0HjfC9f07ezbtr2c4asV1DXJx52cktkFYBmgeAIjaDosXZLyHB3o3PDPRAKcilsr8FaEbg8M7CtmNl49zyxj1dF5P4OvBYQFCprBz45b6RToxicWrD4cqLbLG+N7e/tKOzTtm8t+1FsF03c0ALhz2OROAx0D+G2QfKmR7Xhkv7nhrWwtNw1IrfwXBPwSwAsAn9/PZ3QFgC6FHJPN4Yefyl2ttzepqSVck5g+cSbAt6MUdOeKKMsl76fvfnUqvri4JHG/tPB/ENwEsHefSVwTdFmrAnX3benL1eO+xJNKrjrOyW4Pf4LtpGo7P77h/z2Tri7d2Xg1iXXA4IHJ1sbf7F/WLeGyJdGaBrO0imVH1AzziNzgGALxK4HmJPQ2DpQdzuf/om4nYRhNv7VwJ4i4Ai4MiS/LHsvh2YWf3i1Otf96Sc+fLNp4B2bMAningUwC8MS7vB/G0hCcM+aTx7XN9u6JvAff5U41juPnz2+YNhs3JtPgsyNMAnPmRAakPPSvgR5439C/92x98b6rvO6UEnrfk3PnyG+4S0DbiVD+A3QQ8kekRD+gAUALxA7t36JsDux/MTiWGUR3b1hQver8G8GkAEHhxMdv946lWm0h1/q2A64LDQRJd+d6N3VOOdwzhVPtRnszVJC4MBnhqU31WfAjUbfneaE+9P6xjW2firU/9Hcir9yWUyCcEfGmgt/s30/WuyeTZzX5T0+m+4VkAz6S0fJRFOsMNgnwN0quAXiX4lqA9EN+T7B41hvY00C/1bVvRB6yzixadEysiFvOwNy5ygYxaBR4p4EiAJ0I6kdXpybGmZV8DeS+sWV/vgdBJJ3BicftSa80DBI4JikqkbrG+flTcten5D69cGUqk550CaLWkSwAcPqyaAYn/FGq036pnixxPdd4B4M+rR7qnkO1ZU6+6Y6mOrxC8EQBBDgm4pNjb/ZN61Q8AWNbVGM+V/x7SVcMTV0DRgI+C9gUrZquT/EjC4ngAJ4BYNkpLtI3Qbdb3vl98Z8OuusY5TPSIVWlTsT8AcG5Q5AO4vpAtXDPKdN20amnpig80lE+ltafI8GQKpwBomcEQ+kU+SqvNnvUfmM7n8kklcPOizDG+0S8BHBEUPeaTfzruiODRK8OxwUQXpSuHTdEAQE7AtcWYfwte3zw4mZj2iac710G4Ojj8bUO5fFK9u5PxVOYKQLcGv3FF8hv53u4b6lF3Ir3qOMmuR7VbCAStGICbiyb8M2y/rzT2vZkF1toOEqsBdoxohfZC+CmpW/PZnkfrEWvVOpNIb71U0rcBHBYUviODNcUdG/+zfu8zNc2LMsf4xAoAxwM6AcRxApaON0hWg/cAvATgZQJPyerXhV0rXpqp5+4JJ/BhR//xYZXBypPBQAJI3pnv7b0M2DpUey3rTCy99QJaXQPi2H2lAt4A8A/FbGT9JLp9jKcy1wL6RnC8B9AZhWzPyxOspyaxdGYNpR8CaKyW6LbC/OiX8eJ9eyddZ6r986S3HlJzULQN4F8Xst3/PtG6Iks6F3sWl8HiMhDpj5wkn4d0a6gptP79N3/2/iTDZbS1s80Q1wWj/EEpHraeuegQWUvOSPq8JQ3WT1XAw0nNJ3k4oPkQkgCD3o9KAIuk7ZfM+6R6fXCHsZW3Czs3v3tAf4CJXh9PddwP8Lzqoe4pZKMXTf4Za3lDvDV9GairASwcduJVQdcWs9F7aqk73trWAnq3Ajgf+7qa1Dn53p5fTS6u2sRbOz4H8qf7Wh4CW2HsmvyOTa9NuK505suQbhzWBb67oVz+i6n3HpY3xFtT58FgLYTPjfg/HwSwGcR6WP/hWj6M0SNWpY2v8yF7BcATh53qB/i1Qrb79oNtRHw2m1ACx1Kdf0ngOwi6dcVo5aypdnkRjODtbQr9TbBaKjrs1HaS9/rAT0YbBAlGIy+X9NVhI7PvGqGzf+fGJ6caVy3irZllorqHjQUUAF5ZyC6/o5Zu1Pz5bfMGG72bSFwaFPkCvlbMbrxxnFsnHmuq4wSIXwJx8RiLKV4W9QSrLf+7sHyHRjFACyUeC+AzAE4cMVhTAXmHKrxmOp+xndHVnMDhVPtRIZgXAMQB7PbJ5fVeBRNbuGqRCflXWnHtx55NyCyFZwXtAdVA8Xc+Nn1A/Lcx5qL+7Rter2dc40kmz24eagr/M4gLhhU/A+m6ws7i/aMO4izrakzkBv5M4rphYwl5K1wwsHPjpumMt6WlKz7glb5gyAsFnT3OiO3oyD4IP/Qs/rFvV/cb0xKoM66aEziWzmyk1IHq6peLitmeu6YrqHhrWwsQWgtqDYDjxr2BzAK4odAbvmXmpkw+LpHu/KLAm4Y9w6L6LI4HST0HIQciCXFZMPU2fD73BVm75qMj+NMv3trWIhP6IwKnQzpjlBZ2HwF4BeCjpO3JNxZ/MZvWJR+qakrgWKrjXILBwmo9VMj2nDPNcX0gms6cRKmLxMmwOF5EM6tTFDtIPinYBwpRe389uvL1EF+0eiG8yjpIlwJoquGWPIgbC8nIdVMZAKufLi/WUmxBU2ghZFsMMAAxl49W3jhY/o2dD9WQwOtMPPX008GiiAqNXTaZQZq5JtbS3moazMUCVkM46cPRagCAhfAEgftNo7433avSnNlr3ASOpzsugHhPcPnthWz3FTMQ1yyzvKF54cIjhzxzmGeUz0f0lmvNnHoYL4EZT3U+H3wRvuQbf2lpx+btMxSb4zjj2O+WOtHWzrZhu1jc4ZLXcQ4u+01gQ1wVvPQ9q5tnJiTHcWo1ZgLHWzPLAKwEAAj39e3q+e1MBuY4zvjGnMCnYUVSBQDkoS4L9R3HmUGJ9KrjEulV4y+kcBzHcRxnYmb5pnbOnJfORJtDtgmDSPoMhS0rEWNNs6XCBorRICFrwjQ2ITEuooliM4GoiCYJ3fXYzWW6THwRu+PUWTJ5dvPehmg4RD9WCTHhVWzY95gwMHFBTZSaLRA1RJO1JkkqDDACqRnV17HqTpYKBxvyx0E2QWqGBH+IwXCtDwMCRsHoLSEBoCoS8wCKtCiT6hNQglA+2Nu4gzs65+CxpCvSbAbCQ/IiZkhJSxv2aCKAkrIKC4yASBoGr4MvxBOKiAwLilBKEtXXoEmimnDz9rMh3UhlkDlIJUBlADmAJRFlgiVKZQE5iSUalSXkDFSyYtkY5CxUMjBlWeQ82dJQo1eu7n116C5ldQk8myzpikQ5mGzY64d9mggNkhY2bMCItdXksmBktCSzRJJCGFAECHajICOQkhPYUK9c3bCQ5dGSzAi56t7PKoPIMUguqPqahuXRkmxgXtPug+OLHgcfl8AzaYxWbLQkI5GUZZhUhEBy1FbswyQ7fMSXJfZnWJLZHMGSoLLI3Git2GhJBjDny5aMTNk2MFdtxaL9B/KrnHOVS+CRXFfROYTMqQSOpTIXEboYQJhAREIziHDwh7USNQ/qkX2QBqvb5yAvskwpD6gIsQyyD1BJYtkYm7PCoKluBt9HcNDCFjxfeT9kyqGK8hV5xcahgfKB3IzdOTTNvVFoMkdhUMCAjPooDJIqyJo8jS3LIm/BohHL1tg+o1DJU6WMJuT6Kmawpj+MNgnF6ajUcRzHcRzHcRzHcRzHcRzHcRzHcRzHcRzHcRzHcRzHcWav/wecgiQuJ+fmmgAAAABJRU5ErkJggg==';
begin
  perform set_config('k12.org', o::text, true);
  if exists (select 1 from sig_envelopes where id = e1) then return; end if;   -- once only

  -- 1. Vendor agreement: the vendor signed (step 1); the Operations Chief signs for the district (step 2)
  insert into sig_envelopes (id, title, message, status, source_stack, source_kind, source_id, source_ref, file_name, file_path, file_sha256, file_bytes, pages,
                             link_days, reminder_days, created_by, created_at, sent_at, expires_at, sample)
  values (e1, 'Vendor agreement: Coastal HVAC (demo)', 'Preventive maintenance for calendar 2027. The vendor has signed; the district signs last.', 'Sent',
          'procurement', 'contract', 'C-2027-HVAC', '#/business_office/contracts', 'vendor-agreement.pdf', 'sample:vendor-agreement.pdf',
          '433ac3d8f97324d7e0a949322da752f7f6beea43367b4063ef89dda96f98d1ab', 3178, '[{"w":612,"h":792},{"w":612,"h":792}]', 30, 3,
          buyer, now() - interval '2 days', now() - interval '2 days', now() + interval '28 days', true);
  insert into sig_recipients (id, envelope, role, step, person, name, email, title, verify, status, notified_at, viewed_at, consent_at, consent_sha256,
                              signature_png, signature_method, signed_name, signed_at, signed_ip, signed_agent)
  values (v, e1, 'Signer', 1, null, 'Casey Morgan (synthetic)', 'casey@coastalhvac.example', 'Vendor', 'Email code', 'Signed',
          now() - interval '2 days', now() - interval '1 day 20 hours', now() - interval '1 day 20 hours', _sig_hash(_setting('signature_consent_text') #>> '{}'),
          sig, 'drawn', 'Casey Morgan (synthetic)', now() - interval '1 day 19 hours', '198.51.100.24', 'Demo browser');
  insert into sig_recipients (id, envelope, role, step, person, name, email, title, verify, status, notified_at)
  values (c, e1, 'Signer', 2, coo, 'Demo Operations Chief', 'coo@demo.k12stack.org', 'Chief Operations Officer', 'Sign-in', 'Notified', now() - interval '1 day 19 hours');
  insert into sig_fields (envelope, recipient, kind, page, x, y, w, h, required, label, value, filled_at) values
    (e1, v, 'Signature', 2, 0.098, 0.130, 0.30, 0.05, true, null, 'signed', now() - interval '1 day 19 hours'),
    (e1, v, 'Text', 2, 0.20, 0.212, 0.30, 0.025, true, 'Vendor ID', 'V-CHVAC-0193', now() - interval '1 day 19 hours'),
    (e1, v, 'Initials', 1, 0.82, 0.90, 0.09, 0.04, true, null, 'initialed', now() - interval '1 day 19 hours'),
    (e1, c, 'Signature', 2, 0.098, 0.297, 0.30, 0.05, true, null, null, null),
    (e1, c, 'Date signed', 2, 0.55, 0.322, 0.16, 0.025, true, null, null, null);
  update sig_recipients set initials_png = sig where id = v;
  perform _sig_log(e1, 'created', 'Vendor agreement: Coastal HVAC (demo)', null, 'Demo Purchasing Manager');
  perform _sig_log(e1, 'document', 'vendor-agreement.pdf, 2 pages, SHA-256 433ac3d8f97324d7e0a949322da752f7f6beea43367b4063ef89dda96f98d1ab', null, 'Demo Purchasing Manager');
  perform _sig_log(e1, 'sent', '2 signer(s), 0 copy recipient(s)', null, 'Demo Purchasing Manager');
  perform _sig_log(e1, 'notified', 'Casey Morgan (synthetic) (casey@coastalhvac.example)', v, 'K12 Stack');
  perform _sig_log(e1, 'code sent', 'casey@coastalhvac.example', v, 'K12 Stack');
  perform _sig_log(e1, 'identity checked', 'Casey Morgan (synthetic), by email code', v, 'Casey Morgan (synthetic)');
  perform _sig_log(e1, 'viewed', 'Casey Morgan (synthetic)', v, 'Casey Morgan (synthetic)');
  perform _sig_log(e1, 'consented', 'Casey Morgan (synthetic) agreed to use electronic records and signatures', v, 'Casey Morgan (synthetic)');
  perform _sig_log(e1, 'signed', 'Casey Morgan (synthetic) signed (drawn signature)', v, 'Casey Morgan (synthetic)');
  perform _sig_log(e1, 'notified', 'Demo Operations Chief (coo@demo.k12stack.org)', c, 'K12 Stack');

  -- 2. Field trip permission: out to a guardian, who confirms it's her with an emailed code
  insert into sig_envelopes (id, title, message, status, file_name, file_path, file_sha256, file_bytes, pages, link_days, reminder_days, created_by, created_at, sent_at, expires_at, sample)
  values (e2, 'Field trip permission: Grade 5 museum (demo)', 'Please return by January 8. Questions? Reply to this email.', 'Sent', 'permission-slip.pdf', 'sample:permission-slip.pdf',
          '93cd3341384778ffecc47fe6532023859c0a9a3ec34e27adc3169a96d2f81877', 2497, '[{"w":612,"h":792}]', 14, 3, teacher, now() - interval '1 day', now() - interval '1 day', now() + interval '13 days', true);
  insert into sig_recipients (id, envelope, role, step, name, email, title, verify, status, notified_at)
  values (g, e2, 'Signer', 1, 'Gina Alvarez (synthetic)', 'gina.alvarez@home.example', 'Parent or guardian', 'Email code', 'Notified', now() - interval '1 day');
  insert into sig_fields (envelope, recipient, kind, page, x, y, w, h, required, label) values
    (e2, g, 'Text', 1, 0.098, 0.262, 0.40, 0.027, true, 'Student name'),
    (e2, g, 'Text', 1, 0.098, 0.335, 0.40, 0.027, true, 'Emergency phone'),
    (e2, g, 'Checkbox', 1, 0.093, 0.383, 0.026, 0.02, false, 'Medication'),
    (e2, g, 'Signature', 1, 0.098, 0.448, 0.30, 0.05, true, null),
    (e2, g, 'Date signed', 1, 0.55, 0.475, 0.16, 0.025, true, null);
  perform _sig_log(e2, 'created', 'Field trip permission: Grade 5 museum (demo)', null, 'Demo Teacher');
  perform _sig_log(e2, 'document', 'permission-slip.pdf, 1 page, SHA-256 93cd3341384778ffecc47fe6532023859c0a9a3ec34e27adc3169a96d2f81877', null, 'Demo Teacher');
  perform _sig_log(e2, 'sent', '1 signer(s), 0 copy recipient(s)', null, 'Demo Teacher');
  perform _sig_log(e2, 'notified', 'Gina Alvarez (synthetic) (gina.alvarez@home.example)', g, 'K12 Stack');

  -- 3. A template any member of staff may start from (0843): the permission form, its boxes and one role
  insert into sig_templates (id, name, title, message, file_name, file_path, file_sha256, file_bytes, pages, roles, fields, link_days, reminder_days, shared, sample, created_by)
  values ('5a9e0000-0000-4000-8000-0000000000d1', 'Field trip permission (demo)', 'Field trip permission (demo)', 'Please return it a week before the trip. Questions? Reply to this email.', 'permission-slip.pdf', 'sample:permission-slip.pdf',
          '93cd3341384778ffecc47fe6532023859c0a9a3ec34e27adc3169a96d2f81877', 2497, '[{"w":612,"h":792}]',
          '[{"key": "r1", "name": "Parent or guardian", "role": "Signer", "step": 1, "verify": "Email code", "person": null}]',
          '[{"role": "r1", "kind": "Text", "page": 1, "x": 0.098, "y": 0.262, "w": 0.40, "h": 0.027, "required": true, "label": "Student name"},
            {"role": "r1", "kind": "Text", "page": 1, "x": 0.098, "y": 0.335, "w": 0.40, "h": 0.027, "required": true, "label": "Emergency phone"},
            {"role": "r1", "kind": "Checkbox", "page": 1, "x": 0.093, "y": 0.383, "w": 0.026, "h": 0.02, "required": false, "label": "Medication"},
            {"role": "r1", "kind": "Signature", "page": 1, "x": 0.098, "y": 0.448, "w": 0.30, "h": 0.05, "required": true, "label": null},
            {"role": "r1", "kind": "Date signed", "page": 1, "x": 0.55, "y": 0.475, "w": 0.16, "h": 0.025, "required": true, "label": null}]', 14, 3, true, true, teacher);
end $$;
