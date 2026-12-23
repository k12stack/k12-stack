-- 0310: send in any document; K12 Stack recognizes it and offers the next step (2026-12-22).
--
-- Thomas: "I want to be able to process PDFs and Office Docs. If I get an invoice, packing slip, receipt, or other doc
-- I should be able to scan it and the app should recognize it and recommend an action. Would you like to submit for
-- reimbursement? Would you like to add this to inventory? Would you like to add this to the PO?"
--
-- How it works
--   1. The person's own device reads the words: PDF text, a Word, Excel or PowerPoint file, or a photo or scan
--      (app/doc-read.js on the website; Vision and K12StackCore on the phone). Nothing is sent to an AI and nothing
--      leaves the district: the words come here only to be compared with the signals below, and are not kept.
--   2. recognize_document says what it looks like, how sure it is and why, what it read off the page, and what the
--      person can do with it. The words of the document are data. They are matched, never followed.
--   3. The person confirms the kind and every field. Nothing is saved, sent or received on recognition alone.
--   4. The stacks' own functions do the work, with every rule they already have: upload_invoice, the requisition
--      process, submit_pay_app_upload (0250), start_expense_report (0133), receive_po (0025). New here: submit_receipt
--      (a receipt becomes an expense report line, with the receipt filed), attach_card_receipt (a receipt for a
--      district card), record_delivery (a packing slip receives an order, in whole or in part, and puts what arrived
--      in stock) and file_vendor_paper (a certificate or form goes in the vendor's file).
--   5. Contracts go to the contract review (0311).
--
-- What is never stored: a W-9 or a bank details letter. This system keeps the last four digits of a tax id and nothing
-- more, and a bank account is confirmed with the vendor by phone, so those files are recognized and turned away with
-- what to do instead. The website and the phone also cover tax id and card numbers before the words are sent here.

-- ---------------------------------------------------------------- the files the district's bucket takes
-- Word, Excel and PowerPoint in their open formats. The older binary formats and files with macros are not taken.
update storage.buckets set allowed_mime_types = array['application/pdf', 'image/png', 'image/jpeg', 'image/heic', 'image/webp',
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'application/vnd.openxmlformats-officedocument.presentationml.presentation']
 where id = 'district-documents';

create or replace function _doc_ext_ok(p_ext text) returns boolean language sql immutable set search_path = public as $$
  select coalesce(lower(p_ext), '') in ('pdf', 'png', 'jpg', 'jpeg', 'heic', 'webp', 'docx', 'xlsx', 'pptx')
$$;
revoke all on function _doc_ext_ok(text) from public, anon, authenticated;

-- 0250's two lists of file kinds now ask _doc_ext_ok.
do $do$
declare def text; was text;
begin
  def := pg_get_functiondef('_uploaded_doc(jsonb, text, text, jsonb)'::regprocedure);
  was := $s$coalesce(ext, '') not in ('pdf', 'png', 'jpg', 'jpeg', 'heic', 'webp')$s$;
  if position(was in def) = 0 then raise exception '0310: _uploaded_doc is not the function this migration expects'; end if;
  def := replace(def, was, 'not _doc_ext_ok(ext)');
  def := replace(def, 'Use a PDF or a photo.', 'Use a PDF, a photo, or a Word, Excel or PowerPoint file.');
  execute def;
  def := pg_get_functiondef('_quote_fact(jsonb)'::regprocedure);
  was := $s$lower(p_quote ->> 'ext') in ('pdf', 'png', 'jpg', 'jpeg', 'heic', 'webp')$s$;
  if position(was in def) = 0 then raise exception '0310: _quote_fact is not the function this migration expects'; end if;
  execute replace(def, was, $s$_doc_ext_ok(p_quote ->> 'ext')$s$);
end $do$;
revoke all on function _uploaded_doc(jsonb, text, text, jsonb) from public, anon, authenticated;
revoke all on function _quote_fact(jsonb) from public, anon, authenticated;

-- Why a file can't be used, or null when it is in the bucket. Asked before anything is entered.
create or replace function _doc_missing(p_doc jsonb) returns text
language plpgsql stable security definer set search_path = public as $$
declare sha text := lower(p_doc ->> 'sha256'); there boolean := true;
begin
  if p_doc is null or jsonb_typeof(p_doc) <> 'object' or coalesce(sha, '') !~ '^[0-9a-f]{64}$' then return 'There is no document yet. Choose a file or take a photo.'; end if;
  if not _doc_ext_ok(p_doc ->> 'ext') then return 'That file is not one K12 Stack keeps. Use a PDF, a photo, or a Word, Excel or PowerPoint file.'; end if;
  if to_regclass('storage.objects') is not null then
    execute 'select exists (select 1 from storage.objects where bucket_id = $1 and name = $2)' into there
      using 'district-documents', document_upload_path(sha, lower(p_doc ->> 'ext'));
  end if;
  return case when not coalesce(there, false) then 'The file did not finish uploading. Try again.' end;
end $$;
revoke all on function _doc_missing(jsonb) from public, anon, authenticated;

-- ---------------------------------------------------------------- what each kind of document looks like
-- Universal: an invoice looks like an invoice in every district. Outside the wall, read-only, written only by migrations.
-- signals: [{re, w, why, top}]. re is matched without regard to case; w is its weight (negative counts against);
-- top means it must be in the first short lines of the page, where a document names itself.
create table document_kinds (
  id       text primary key,
  name     text not null,
  sort     int  not null,
  signals  jsonb not null
);
alter table document_kinds enable row level security;
create policy document_kinds_read on document_kinds for select to authenticated using (true);
grant select on document_kinds to authenticated, k12_app;

insert into document_kinds (id, name, sort, signals) values
('invoice', 'Invoice', 10, '[
  {"re": "\\minvoice\\M", "w": 4, "top": true, "why": "It calls itself an invoice."},
  {"re": "\\minvoice\\s*(no\\M|number|num\\M|#|date)", "w": 3, "why": "It has an invoice number or date."},
  {"re": "\\m(remit(tance)?\\s+(to|address)|please\\s+remit|make\\s+checks?\\s+payable)", "w": 2, "why": "It says where to send payment."},
  {"re": "\\m(amount|balance|total)\\s+due\\M", "w": 2, "why": "It shows an amount due."},
  {"re": "\\m(due\\s+date|terms\\s*:?\\s*net|net\\s+(10|15|30|45|60))\\M", "w": 1, "why": "It has payment terms."},
  {"re": "\\mbill\\s+to\\M", "w": 1, "why": "It is billed to someone."},
  {"re": "\\m(packing\\s+(slip|list)|delivery\\s+ticket)\\M", "w": -4, "top": true, "why": ""},
  {"re": "\\m(quotation|quote|estimate|proposal)\\M", "w": -3, "top": true, "why": ""},
  {"re": "application\\s+and\\s+certificat(e|ion)\\s+for\\s+payment", "w": -6, "why": ""},
  {"re": "\\m(kwh|meter\\s+(number|reading))\\M", "w": -3, "why": ""}]'),
('receipt', 'Receipt', 20, '[
  {"re": "\\mreceipt\\M", "w": 3, "top": true, "why": "It calls itself a receipt."},
  {"re": "\\m(visa|mastercard|master\\s?card|amex|american\\s+express|discover|debit)\\M.{0,40}(\\*{2,}|x{2,}|ending)", "w": 4, "why": "It shows the card it was paid with."},
  {"re": "\\m(change\\s+due|cash\\s+tend(er)?|amount\\s+tendered|paid\\s+in\\s+full|payment\\s+received|amount\\s+paid)\\M", "w": 3, "why": "It shows it was already paid."},
  {"re": "\\m(auth(orization)?\\s*(code|no|#)|approval\\s+code|approved)\\M", "w": 2, "why": "It has a card approval."},
  {"re": "\\m(subtotal|sub\\s+total)\\M", "w": 1, "why": "It has a subtotal."},
  {"re": "\\mthank\\s+you\\M", "w": 1, "why": "It thanks the customer."},
  {"re": "\\m(store|register|cashier|server|table|terminal)\\s*(#|:|no)", "w": 2, "why": "It names a store or register."},
  {"re": "\\m(folio|room\\s+(no|number|rate)|check.?out)\\M", "w": 2, "why": "It looks like a hotel bill."},
  {"re": "\\m(amount|balance)\\s+due\\M", "w": -1, "why": ""},
  {"re": "\\minvoice\\M", "w": -2, "top": true, "why": ""},
  {"re": "\\magreement\\M", "w": -3, "top": true, "why": ""}]'),
('packing_slip', 'Packing slip', 30, '[
  {"re": "\\m(packing\\s+(slip|list)|delivery\\s+(ticket|receipt|note)|bill\\s+of\\s+lading|shipping\\s+list)\\M", "w": 7, "top": true, "why": "It calls itself a packing slip or delivery ticket."},
  {"re": "\\m(qty|quantity|units?)\\.?\\s+(shipped|ship|delivered)\\M|\\mshipped\\M", "w": 3, "why": "It counts what was shipped."},
  {"re": "\\m(back\\s?-?ordered|b/o)\\M", "w": 2, "why": "It shows what is still to come."},
  {"re": "\\mship\\s+to\\M", "w": 1, "why": "It has a delivery address."},
  {"re": "\\m(tracking|carrier|ups|fedex|freight)\\M", "w": 1, "why": "It names a carrier."},
  {"re": "\\m(amount|balance|total)\\s+due\\M", "w": -4, "why": ""}]'),
('quote', 'Quote', 40, '[
  {"re": "\\m(quote|quotation|estimate|price\\s+proposal|bid\\s+proposal)\\M", "w": 5, "top": true, "why": "It calls itself a quote or an estimate."},
  {"re": "\\m(quote|quotation|estimate)\\s*(no\\M|number|num\\M|#|date)", "w": 3, "why": "It has a quote number or date."},
  {"re": "\\m(valid\\s+(for|until|through)|expires|expiration\\s+date|good\\s+(for|through))\\M", "w": 2, "why": "The price is good for a limited time."},
  {"re": "\\m(prepared\\s+(for|by)|sales\\s+rep)\\M", "w": 1, "why": "Someone prepared it for a customer."},
  {"re": "\\minvoice\\s*(no\\M|number|#)", "w": -4, "why": ""}]'),
('contract', 'Contract or agreement', 50, '[
  {"re": "\\m(agreement|contract|memorandum\\s+of\\s+understanding|statement\\s+of\\s+work|terms\\s+and\\s+conditions|lease|addendum|amendment)\\M", "w": 4, "top": true, "why": "It calls itself an agreement."},
  {"re": "\\m(by\\s+and\\s+between|entered\\s+into|hereinafter|the\\s+parties\\s+agree|witnesseth)\\M", "w": 4, "why": "It is written between two parties."},
  {"re": "\\m(indemnif|hold\\s+harmless|governing\\s+law|governed\\s+by\\s+the\\s+laws|force\\s+majeure|severability|entire\\s+agreement)", "w": 3, "why": "It has contract clauses."},
  {"re": "\\m(terminat(e|ion)|renewal|initial\\s+term|term\\s+of\\s+this)\\M", "w": 2, "why": "It has a term or a way to end it."},
  {"re": "in\\s+witness\\s+whereof|authorized\\s+(signature|representative)", "w": 2, "why": "It has a place for both sides to sign."},
  {"re": "application\\s+and\\s+certificat(e|ion)\\s+for\\s+payment", "w": -6, "why": ""},
  {"re": "\\m(packing\\s+slip|receipt|invoice)\\M", "w": -4, "top": true, "why": ""}]'),
('pay_app', 'Pay application', 60, '[
  {"re": "application\\s+and\\s+certificat(e|ion)\\s+for\\s+payment|\\mpay(ment)?\\s+app(lication)?\\M", "w": 7, "why": "It is an application for payment."},
  {"re": "\\m(retainage|continuation\\s+sheet|schedule\\s+of\\s+values|current\\s+payment\\s+due)\\M", "w": 3, "why": "It shows retainage or a schedule of values."},
  {"re": "\\mg70[23]\\M", "w": 2, "why": "It uses the usual construction form."},
  {"re": "\\magreement\\M", "w": -2, "top": true, "why": ""}]'),
('purchase_order', 'Purchase order', 70, '[
  {"re": "\\mpurchase\\s+order\\M", "w": 5, "top": true, "why": "It calls itself a purchase order."},
  {"re": "\\m(authorized\\s+by|deliver\\s+to|ship\\s+via|f\\.?o\\.?b)\\M", "w": 1, "why": "It has delivery terms."},
  {"re": "\\m(invoice|packing\\s+(slip|list)|quote|quotation|receipt)\\M", "w": -5, "top": true, "why": ""}]'),
('insurance', 'Insurance certificate', 80, '[
  {"re": "certificate\\s+of\\s+(liability\\s+|property\\s+)?insurance", "w": 8, "why": "It is a certificate of insurance."},
  {"re": "\\macord\\M", "w": 3, "why": "It is on an ACORD form."},
  {"re": "\\m(certificate\\s+holder|additional\\s+insured|each\\s+occurrence|general\\s+aggregate)\\M", "w": 2, "why": "It lists coverage."}]'),
('conflict_disclosure', 'Conflict of interest questionnaire', 90, '[
  {"re": "conflict\\s+of\\s+interest\\s+questionnaire", "w": 9, "why": "It is a conflict of interest questionnaire."},
  {"re": "\\mform\\s+ciq\\M", "w": 4, "why": "It is Form CIQ."}]'),
('interested_parties', 'Certificate of interested parties', 100, '[
  {"re": "certificate\\s+of\\s+interested\\s+parties", "w": 9, "why": "It is a certificate of interested parties."},
  {"re": "\\mform\\s+1295\\M", "w": 4, "why": "It is Form 1295."},
  {"re": "\\magreement\\M", "w": -5, "top": true, "why": ""}]'),
('w9', 'W-9', 110, '[
  {"re": "request\\s+for\\s+taxpayer\\s+identification", "w": 9, "why": "It is a request for a taxpayer identification number."},
  {"re": "\\mform\\s+w-?\\s?9\\M", "w": 5, "why": "It is Form W-9."},
  {"re": "\\magreement\\M", "w": -5, "top": true, "why": ""}]'),
('bank_details', 'Bank details', 120, '[
  {"re": "\\m(new|updated?|changed?|change\\s+(of|in|to))\\s+(our\\s+)?(bank|banking|ach|remittance)", "w": 6, "why": "It asks to change where payments go."},
  {"re": "\\m(voided\\s+check|direct\\s+deposit\\s+(form|authorization)|ach\\s+(authorization|enrollment)|wire\\s+instructions)\\M", "w": 5, "why": "It carries bank account details."},
  {"re": "\\mrouting\\s*(no|number|#)", "w": 3, "why": "It has a routing number."},
  {"re": "\\m(invoice|agreement|receipt)\\M", "w": -3, "top": true, "why": ""}]'),
('utility_bill', 'Utility bill', 130, '[
  {"re": "\\mkwh\\M|\\mkilowatt", "w": 4, "why": "It charges for electricity used."},
  {"re": "\\m(meter\\s+(number|no|reading)|esi\\s?-?\\s?id|service\\s+(address|period))\\M", "w": 3, "why": "It has a meter or a service period."},
  {"re": "\\m(ccf|mcf|therms?|gallons\\s+used|water\\s+service|sewer)\\M", "w": 3, "why": "It charges for gas or water used."},
  {"re": "\\m(previous|current)\\s+(balance|reading|charges)\\M", "w": 1, "why": "It compares readings or balances."}]'),
('statement', 'Vendor statement', 140, '[
  {"re": "\\mstatement\\s+of\\s+account\\M|\\maccount\\s+statement\\M", "w": 6, "top": true, "why": "It is a statement of account."},
  {"re": "\\m(past\\s+due|current)\\M.{0,30}\\m(30|31)\\M.{0,20}\\m60\\M", "w": 3, "why": "It ages what is owed."}]');

-- ---------------------------------------------------------------- reading a field off the page
create or replace function _doc_lines(p_text text) returns table (n bigint, l text)
language sql immutable set search_path = public as $$
  select o, trim(regexp_replace(x, '[[:space:]]+', ' ', 'g')) from regexp_split_to_table(coalesce(p_text, ''), '\r?\n') with ordinality t(x, o)
   where trim(x) <> ''
$$;

-- "$1,234.50" and "1,234.50" as numbers. A bare whole number is not taken for money unless it has a dollar sign.
create or replace function _doc_amounts(p_line text) returns numeric[]
language sql immutable set search_path = public as $$
  select coalesce(array_agg(replace(coalesce(m[1], m[2]), ',', '')::numeric), '{}')
    from regexp_matches(coalesce(p_line, ''), '\$\s*([0-9]{1,3}(?:,[0-9]{3}){1,4}(?:\.[0-9]{2})?|[0-9]{1,9}(?:\.[0-9]{2})?)(?![0-9,]*[0-9])|(?<![0-9.,/-])([0-9]{1,3}(?:,[0-9]{3}){0,4}\.[0-9]{2})(?![0-9%])', 'g') m
$$;

-- The amount beside a label: the last one on its line, or the first on one of the next two lines.
create or replace function _doc_amount(p_text text, p_label text, p_not text default null) returns numeric
language sql immutable set search_path = public as $$
  with l as (select row_number() over (order by n) n, l from _doc_lines(p_text)),
       h as (select l.n, _doc_amounts(l.l) a, _doc_amounts(b.l) b, _doc_amounts(c.l) c
               from l left join l b on b.n = l.n + 1 left join l c on c.n = l.n + 2
              where l.l ~* p_label and (p_not is null or l.l !~* p_not))
  select coalesce(a[cardinality(a)], b[1], c[1]) from h
   where cardinality(a) > 0 or cardinality(b) > 0 or cardinality(c) > 0 order by (cardinality(a) > 0) desc, n desc limit 1
$$;

create or replace function _doc_to_date(p text) returns date
language plpgsql immutable set search_path = public as $$
declare m text[]; y int; mo int; d int; r date;
begin
  m := regexp_match(coalesce(p, ''), '(?<![0-9])([0-9]{4})-([0-9]{2})-([0-9]{2})(?![0-9])');
  if m is not null then y := m[1]; mo := m[2]; d := m[3];
  else
    m := regexp_match(p, '(?<![0-9])([0-9]{1,2})[/.-]([0-9]{1,2})[/.-]([0-9]{4}|[0-9]{2})(?![0-9])');
    if m is not null then mo := m[1]; d := m[2]; y := m[3]; if y < 100 then y := y + 2000; end if;
    else
      m := regexp_match(p, '\m(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\.?\s+([0-9]{1,2})(?:st|nd|rd|th)?,?\s+([0-9]{4})', 'i');
      if m is null then return null; end if;
      mo := array_position(array['jan','feb','mar','apr','may','jun','jul','aug','sep','oct','nov','dec'], lower(m[1])); d := m[2]; y := m[3];
    end if;
  end if;
  if y not between 1990 and 2100 or mo not between 1 and 12 or d not between 1 and 31 then return null; end if;
  begin r := make_date(y, mo, d); exception when others then return null; end;
  return r;
end $$;

-- The date beside a label (on its line or the next), or with no label the first date on the page.
create or replace function _doc_date(p_text text, p_label text default null) returns date
language sql immutable set search_path = public as $$
  with l as (select row_number() over (order by n) n, l from _doc_lines(p_text))
  select coalesce(_doc_to_date(regexp_replace(l.l, '^.*?(' || coalesce(p_label, '^') || ')', '', 'i')), case when p_label is not null then _doc_to_date(b.l) end)
    from l left join l b on b.n = l.n + 1
   where (p_label is null or l.l ~* p_label)
     and coalesce(_doc_to_date(regexp_replace(l.l, '^.*?(' || coalesce(p_label, '^') || ')', '', 'i')), case when p_label is not null then _doc_to_date(b.l) end) is not null
   order by l.n limit 1
$$;

-- The word beside a label: an invoice or quote number.
create or replace function _doc_number(p_text text, p_label text) returns text
language sql immutable set search_path = public as $$
  with l as (select row_number() over (order by n) n, l from _doc_lines(p_text)),
       h as (select l.n, (regexp_match(l.l, p_label || '\s*[:#.]*\s*([A-Z0-9][A-Z0-9./-]{1,29})', 'i')) m, l.l ~* (p_label || '\s*[:#.]*\s*$') ends, b.l nxt
               from l left join l b on b.n = l.n + 1 where l.l ~* p_label)
  select v from (select n, coalesce(case when m[cardinality(m)] ~ '[0-9]' then m[cardinality(m)] end,
                                    case when ends then (regexp_match(nxt, '^([A-Z0-9][A-Z0-9./-]{1,29})(\s|$)', 'i'))[1] end) v from h) x
   where v ~ '[0-9]' order by n limit 1
$$;

-- The first lines that read like a name, where a store or a vendor puts its own.
create or replace function _doc_header(p_text text, p_most int default 6) returns text
language sql immutable set search_path = public as $$
  select string_agg(l, E'\n' order by n) from (
    select n, l from _doc_lines(p_text)
     where length(l) between 3 and 80 and l ~ '[A-Za-z]{3}'
       and l !~* '^(invoice|receipt|packing slip|packing list|quote|quotation|estimate|page|date|sales receipt|customer copy|certificate)\M[^A-Za-z]*$'
     order by n limit p_most) x
$$;

-- The purchase order a document names, as K12 Stack writes it ("PO 2303" -> PO-2303).
create or replace function _doc_po(p_text text) returns text
language sql immutable set search_path = public as $$
  select 'PO-' || m[1] from regexp_matches(coalesce(p_text, ''),
    '(?:\mp\.?\s?o\.?|\mpurchase\s+order)\s*(?:no\.?|number|num|#)?\s*[:#-]*\s*(?:PO-)?([0-9]{3,8})(?![0-9])', 'ig') m limit 1
$$;

create or replace function _doc_fields(p_kind text, p_text text) returns jsonb
language plpgsql immutable set search_path = public as $$
declare total numeric; tax numeric; r jsonb; m text[]; head text := split_part(_doc_header(p_text, 1), E'\n', 1);
begin
  tax := _doc_amount(p_text, '\m(sales\s+)?tax\M', '\m(tax\s+(id|exempt)|before\s+tax)\M');
  total := coalesce(_doc_amount(p_text, '\m(grand\s+total|total\s+due|amount\s+due|balance\s+due|invoice\s+total|quote\s+total|total\s+paid|amount\s+paid)\M'),
                    _doc_amount(p_text, '\mtotal\M', '\m(sub\s?-?total|total\s+(savings|items|tax))\M'));
  r := case p_kind
    when 'invoice' then jsonb_build_object('invoice_no', _doc_number(p_text, '\minvoice\s*(?:no\M\.?|number|num\M\.?|#)'),
           'date', coalesce(_doc_date(p_text, '\minvoice\s+date\M'), _doc_date(p_text, '\mdate\M'), _doc_date(p_text)), 'amount', total, 'tax', tax)
    when 'receipt' then jsonb_build_object('merchant', head, 'date', _doc_date(p_text), 'amount', total, 'tax', tax)
    when 'quote' then jsonb_build_object('quote_no', _doc_number(p_text, '\m(?:quote|quotation|estimate)\s*(?:no\M\.?|number|num\M\.?|#)'), 'amount', total,
           'date', _doc_date(p_text), 'good_until', _doc_date(p_text, '\m(valid\s+(until|through)|expires|expiration\s+date|good\s+through)\M'))
    when 'packing_slip' then jsonb_build_object('date', _doc_date(p_text))
    when 'contract' then jsonb_build_object('title', head, 'date', _doc_date(p_text))
    when 'insurance' then jsonb_build_object('expires', (select max(d) from (select _doc_to_date(x[1]) d from regexp_matches(p_text, '([0-9]{1,2}/[0-9]{1,2}/[0-9]{2,4})', 'g') x) y))
    when 'utility_bill' then jsonb_build_object('amount', total, 'date', _doc_date(p_text))
    else jsonb_build_object('amount', total, 'date', _doc_date(p_text)) end;
  m := regexp_match(p_text, '(?:\*{2,}|x{2,}|ending\s+(?:in\s+)?)[\s-]*([0-9]{4})(?![0-9])', 'i');
  return jsonb_strip_nulls(r || jsonb_build_object('po', _doc_po(p_text), 'card_last4', case when p_kind = 'receipt' then m[1] end));
end $$;
revoke all on function _doc_lines(text), _doc_amounts(text), _doc_amount(text, text, text), _doc_to_date(text), _doc_date(text, text),
  _doc_number(text, text), _doc_header(text, int), _doc_po(text), _doc_fields(text, text) from public, anon, authenticated;

-- ---------------------------------------------------------------- who may receive an order
-- The rules receive_po checks, asked first so the screen can say why not. receive_po still checks them itself.
create or replace function _receive_stop(p_po purchase_orders) returns text
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); app text;
begin
  if p_po.status <> 'Issued' then return format('%s is %s, so it cannot be received. Only an open order can be.', p_po.id, lower(p_po.status)); end if;
  if me is null or person_rank(me, p_po.department) < 1 then return 'Only staff in the requesting department can receive this order. Ask someone there to receive it.'; end if;
  select app_id into app from catalog_departments where department_id = p_po.department limit 1;
  if exists (select 1 from capabilities where key = app || '.purchase.receive') and not has_capability(me, app || '.purchase.receive') then
    return 'Receiving needs the "Receive deliveries" permission. Ask whoever staffs your department to give it to you.';
  end if;
  if me = p_po.issued_by then return 'The person who approved the order cannot also receive it. Ask someone else in the department to receive it.'; end if;
  return null;
end $$;
revoke all on function _receive_stop(purchase_orders) from public, anon, authenticated;

-- A district card of the person's own, by its last four digits, and the statement line a receipt belongs to.
create or replace function _my_card_line(p_last4 text, p_amount numeric, p_on date) returns table (card text, statement text, line int, merchant text, posted_on date)
language sql stable security definer set search_path = public as $$
  select c.id, s.id, l.line, l.merchant, l.posted_on
    from purchasing_cards c
    left join card_statements s on s.card = c.id and s.status = 'Imported'
    left join card_lines l on l.statement = s.id and l.amount = p_amount and (p_on is null or abs(l.posted_on - p_on) <= 7)
         and not exists (select 1 from documents d where d.links @> jsonb_build_array(jsonb_build_object('kind', 'card_line', 'id', s.id || '-' || l.line)))
   where c.holder = current_person_id() and c.active and c.last4 = p_last4
   order by (l.line is null), abs(l.posted_on - p_on) limit 1
$$;
revoke all on function _my_card_line(text, numeric, date) from public, anon, authenticated;

-- ---------------------------------------------------------------- the next step for a document
-- [{id, ask, does, primary}]: ask is the question the person answers, does is what happens and who has it next.
create or replace function _doc_actions(p_kind text, p_fields jsonb, p_text text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); ap boolean := person_rank(me, dept_for('accounts_payable')) >= 1; buys boolean := person_rank(me, dept_for('purchasing')) >= 1;
  po purchase_orders; r jsonb := '[]'; c record; stop text; ven text; form jsonb; best text;
begin
  select * into po from purchase_orders where id = p_fields ->> 'po';
  if po.id is not null and not _po_visible(po) then po := null; end if;
  if p_kind = 'invoice' then
    form := invoice_upload_form(_doc_header(p_text), p_fields ->> 'po', p_fields ->> 'invoice_no', (p_fields ->> 'amount')::numeric, coalesce((p_fields ->> 'tax')::numeric, 0));
    best := form ->> 'best'; ven := form ->> 'vendor';
    r := jsonb_build_array(jsonb_build_object('id', 'invoice', 'primary', true, 'po', best,
      'ask', case when best is not null then format('Would you like to add this invoice to %s?', best) when ap then 'Would you like to enter this invoice?' else 'Would you like to send this invoice to Accounts Payable?' end,
      'label', case when best is not null then 'Add it to ' || best when ap then 'Enter it' else 'Send it' end,
      'does', case when ap then 'You check the fields, then K12 Stack matches it to the order and to what was received.'
                   else 'You check the fields, then it goes to Accounts Payable to enter. Nothing is paid from here.' end));
  elsif p_kind = 'receipt' then
    select * into c from _my_card_line(p_fields ->> 'card_last4', (p_fields ->> 'amount')::numeric, (p_fields ->> 'date')::date);
    if c.card is not null then
      r := jsonb_build_array(case when c.line is not null
        then jsonb_build_object('id', 'card', 'primary', true, 'statement', c.statement, 'line', c.line, 'label', 'Add it to my card statement',
               'ask', format('This was paid with your district card. Would you like to add it to %s?', c.statement),
               'does', format('It is filed with the %s charge on %s. You still say what it was for.', c.merchant, to_char(c.posted_on, 'FMMon FMDD')))
        else jsonb_build_object('id', 'file', 'primary', true, 'label', 'Keep it for the statement',
               'ask', 'This was paid with your district card. Would you like to keep it until the statement comes?',
               'does', 'The district already paid, so it is not reimbursed. It is filed under your name, ready to add to the charge.') end);
    end if;
    r := r || jsonb_build_array(jsonb_build_object('id', 'reimburse', 'primary', c.card is null, 'label', 'Ask to be reimbursed',
      'ask', 'Would you like to submit this for reimbursement?',
      'does', 'It becomes a line on an expense report, with the receipt filed. Your supervisor approves it, then Accounts Payable pays it.'));
  elsif p_kind = 'packing_slip' then
    stop := case when po.id is not null then _receive_stop(po) end;
    r := jsonb_build_array(jsonb_build_object('id', 'delivery', 'primary', true, 'po', po.id, 'label', case when po.id is not null and stop is null then 'Receive ' || po.id else 'Check the delivery' end,
      'ask', case when po.id is not null then format('Would you like to receive %s and add what arrived to inventory?', po.id) else 'Would you like to match this to an order and add what arrived to inventory?' end,
      'does', coalesce(stop, 'You count what arrived. Stock goes up by what you count, and the invoice can be matched.')));
  elsif p_kind = 'quote' then
    r := jsonb_build_array(jsonb_build_object('id', 'requisition', 'primary', true, 'label', 'Start a requisition', 'ask', 'Would you like to start a requisition from this quote?',
      'does', 'The quote is attached. The contract, competitive threshold and budget checks run before you send it for approval.'));
  elsif p_kind = 'contract' then
    r := jsonb_build_array(jsonb_build_object('id', 'contract', 'primary', true, 'label', 'Send it for review', 'ask', 'Would you like this contract reviewed before anyone signs it?',
      'does', 'K12 Stack checks it for blanks, mismatches, Texas law, purchasing rules and your district''s own rules. Purchasing decides, and counsel where a rule needs a lawyer.'));
  elsif p_kind = 'pay_app' then
    r := case when capital_staff() then jsonb_build_array(jsonb_build_object('id', 'pay_app', 'primary', true, 'label', 'Enter the pay application', 'ask', 'Would you like to enter this pay application?',
      'does', 'You choose the contract and check the lines. It goes to the construction manager to certify.')) else '[]'::jsonb end;
  elsif p_kind in ('insurance', 'conflict_disclosure', 'interested_parties') then
    r := jsonb_build_array(jsonb_build_object('id', 'vendor_file', 'primary', true, 'item', p_kind, 'label', case when buys then 'Add it to the vendor''s file' else 'Send it to Purchasing' end,
      'ask', case when buys then 'Would you like to add this to the vendor''s file?' else 'Would you like to send this to Purchasing for the vendor''s file?' end,
      'does', case when buys then 'Someone else in Purchasing verifies it.' else 'Purchasing checks it and records it on the vendor.' end));
  elsif p_kind = 'w9' then
    return jsonb_build_array(jsonb_build_object('id', 'none', 'primary', true, 'label', 'Do not upload it', 'ask', 'K12 Stack does not keep W-9s.',
      'does', 'A W-9 carries a whole tax id, and this system stores only the last four digits. Hand it to Purchasing, who record that it is on file in Vendors.'));
  elsif p_kind = 'bank_details' then
    return jsonb_build_array(jsonb_build_object('id', 'none', 'primary', true, 'label', 'Do not upload it', 'ask', 'Do not act on this yet.',
      'does', 'A changed bank account is the most common way a district is defrauded. Give it to Purchasing. They call the vendor on a number already on file before anything changes.'));
  elsif p_kind = 'utility_bill' and app_staff('energy') then
    r := jsonb_build_array(jsonb_build_object('id', 'utility_bill', 'primary', true, 'label', 'Add it to Energy bills', 'ask', 'Would you like to add this to the energy bills?',
      'does', 'It waits in Energy Management''s bill intake to be read and checked.'));
  elsif p_kind = 'utility_bill' then
    r := jsonb_build_array(jsonb_build_object('id', 'invoice', 'primary', true, 'label', case when ap then 'Enter it' else 'Send it' end,
      'ask', case when ap then 'Would you like to enter this bill?' else 'Would you like to send this bill to Accounts Payable?' end,
      'does', case when ap then 'You check the fields, then K12 Stack matches it.' else 'You check the fields, then Accounts Payable enters it. Nothing is paid from here.' end));
  end if;
  if po.id is not null and p_kind not in ('invoice', 'packing_slip', 'contract') then
    r := r || jsonb_build_array(jsonb_build_object('id', 'attach', 'primary', jsonb_array_length(r) = 0, 'po', po.id, 'label', 'Keep it with ' || po.id,
      'ask', format('Would you like to add this to %s?', po.id), 'does', 'It is filed with the order. Nothing else changes.'));
  end if;
  if not exists (select 1 from jsonb_array_elements(r) x where x ->> 'id' = 'file') then
    r := r || jsonb_build_array(jsonb_build_object('id', 'file', 'primary', jsonb_array_length(r) = 0, 'label', 'Just keep it',
      'ask', 'Would you like to keep this in K12 Stack?', 'does', 'It is filed once under your name. Nothing is sent to anyone.'));
  end if;
  return r;
end $$;
revoke all on function _doc_actions(text, jsonb, text) from public, anon, authenticated;

-- What is this, and what next? p_kind is the kind the person chose, when the first answer was wrong.
create or replace function recognize_document(p_text text, p_name text default null, p_sha256 text default null, p_kind text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare t text := left(coalesce(p_text, ''), 400000); top text; k record; best text; best_n int := 0; next_n int := 0; kinds jsonb; why jsonb; f jsonb; sure text; seen timestamptz;
begin
  if current_person_id() is null or coalesce(current_level(), -1) not between 1 and 5 then
    return jsonb_build_object('allowed', false, 'reason', 'Only district staff can send in documents. Sign in with your staff account.');
  end if;
  if p_kind is not null and p_kind <> 'other' and not exists (select 1 from document_kinds where id = p_kind) then
    return jsonb_build_object('allowed', false, 'reason', 'Choose one of the kinds on the list.');
  end if;
  select string_agg(l, E'\n' order by n) into top from (select n, l from _doc_lines(t) where length(l) <= 90 and l !~ '(\S+\s+){5,}\S+\.$' order by n limit 6) x;   -- names and headings, not sentences
  top := left(coalesce(top, '') || E'\n' || coalesce(regexp_replace(p_name, '[_.-]', ' ', 'g'), ''), 1200);
  for k in
    select d.id, greatest(coalesce(sum((s ->> 'w')::int) filter (where hit), 0), 0)::int n,
           coalesce(jsonb_agg(s ->> 'why' order by (s ->> 'w')::int desc) filter (where hit and (s ->> 'w')::int > 0 and s ->> 'why' <> ''), '[]') w
      from document_kinds d cross join lateral jsonb_array_elements(d.signals) s
      cross join lateral (select case when coalesce((s ->> 'top')::boolean, false) then top else t || E'\n' || top end ~* (s ->> 're') hit) h
     group by d.id, d.sort order by 2 desc, d.sort
  loop
    if best is null then best := k.id; best_n := k.n; why := k.w; elsif next_n = 0 then next_n := k.n; end if;
    if k.id = p_kind then f := k.w; end if;
  end loop;
  if best_n < 4 then best := 'other'; why := '[]'; end if;
  sure := case when best = 'other' then 'unsure' when best_n >= 7 and best_n - next_n >= 3 then 'sure' when best_n - next_n >= 2 then 'likely' else 'unsure' end;
  if p_kind is not null then why := coalesce(f, '[]'); best := p_kind; sure := 'chosen'; end if;
  f := case when length(trim(t)) = 0 then '{}'::jsonb else _doc_fields(best, t) end;
  select jsonb_agg(jsonb_build_object('id', id, 'name', name) order by sort) into kinds from document_kinds;
  if p_sha256 ~* '^[0-9a-f]{64}$' then select created_at into seen from documents where sha256 = lower(p_sha256); end if;
  return jsonb_strip_nulls(jsonb_build_object('allowed', true, 'kind', best, 'name', coalesce((select name from document_kinds where id = best), 'Something else'),
    'sure', sure, 'why', why, 'fields', f, 'actions', _doc_actions(best, f, t), 'kinds', kinds || jsonb_build_array(jsonb_build_object('id', 'other', 'name', 'Something else')),
    'say', case when length(trim(t)) < 20 then 'K12 Stack could not read words on this. Choose what it is, and fill in the fields yourself.'
                when best = 'other' then 'K12 Stack does not recognize this one. Choose what it is.'
                when sure = 'sure' then format('This looks like %s.', _doc_a(best)) when sure = 'chosen' then format('You said this is %s.', _doc_a(best))
                else format('This might be %s. Check before you go on.', _doc_a(best)) end,
    'seen', case when seen is not null then format('This exact file is already in K12 Stack, filed %s. It is kept once.', to_char(seen at time zone _tz(), 'FMMonth FMDD, YYYY')) end));
end $$;

create or replace function _doc_a(p_kind text) returns text language sql stable set search_path = public as $$
  select case p_kind when 'other' then 'something else' when 'bank_details' then 'a letter about bank details' else
    case when left(lower(name), 1) in ('a', 'e', 'i', 'o', 'u') and p_kind <> 'utility_bill' then 'an ' else 'a ' end
    || case when p_kind = 'w9' then name else lower(name) end end from (select (select name from document_kinds where id = p_kind) name) x
$$;
revoke all on function _doc_a(text) from public, anon, authenticated;

-- One file is worked on once at a time, so two presses cannot both use it. Held to the end of the transaction.
create or replace function _doc_lock(p_doc jsonb) returns void language sql volatile set search_path = public as $$
  select pg_advisory_xact_lock(hashtextextended(coalesce(current_org()::text, '') || lower(p_doc ->> 'sha256'), 0)) $$;
revoke all on function _doc_lock(jsonb) from public, anon, authenticated;

-- ---------------------------------------------------------------- a receipt: reimbursement
-- What the person needs to fill in: the accounts, their open expense reports, and what to know before sending.
create or replace function receipt_form(p_facts jsonb default '{}') returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); amt numeric := (p_facts ->> 'amount')::numeric; tax numeric := (p_facts ->> 'tax')::numeric; d date := (p_facts ->> 'date')::date; dup text; boss jsonb;
begin
  if me is null or coalesce(current_level(), -1) not between 1 and 5 then return jsonb_build_object('allowed', false, 'reason', 'Only district staff file expense reports. Sign in with your staff account.'); end if;
  select l.report into dup from expense_lines l join expense_reports r on r.id = l.report where r.traveler = me and l.on_date = d and l.amount = amt limit 1;
  select coalesce(jsonb_agg(distinct jsonb_build_object('name', p.full_name, 'title', p.title)), '[]') into boss
    from role_assignments a join people p on p.id = a.supervisor where a.person_id = me and assignment_active(a);
  return jsonb_strip_nulls(jsonb_build_object('allowed', true,
    'accounts', (select coalesce(jsonb_agg(jsonb_build_object('key', key, 'name', name) order by name), '[]') from records
                  where kind = 'account_code' and data -> 'fasrg' ->> 'object' ~ '^6[2-9]'),
    'kinds', jsonb_build_array('Other', 'Lodging', 'Registration'),
    'reports', (select coalesce(jsonb_agg(jsonb_build_object('id', r.id, 'account', (select key from records where id = r.account),
                   'total', (select coalesce(sum(amount), 0) from expense_lines where report = r.id)) order by r.created_at desc), '[]')
                  from expense_reports r where r.traveler = me and r.status in ('Draft', 'Returned') and r.mileage_month is null),
    'duplicate', case when dup is not null then format('%s already has a line for %s on this day. Check that this is not the same receipt.', dup, money_text(amt)) end,
    'tax', case when tax > 0 then format('It includes %s of sales tax. The district is exempt from sales tax, and your business office decides whether tax you paid is reimbursed.', money_text(tax)) end,
    'next', case when jsonb_array_length(boss) > 0 then 'Waiting on ' || _who_words(boss) || ' to approve it once you send it.' else 'Accounts Payable approves it once you send it.' end));
end $$;

-- p_facts: {merchant, date, amount, kind, purpose, account_key, report, duplicate_ok, replace_ok, send}. The receipt is
-- required. Sending the same receipt again while its report is still a draft corrects the line it is on.
create or replace function submit_receipt(p_facts jsonb, p_doc jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); rid text := nullif(p_facts ->> 'report', ''); amt numeric; d date; r jsonb; ln int; doc jsonb; bad text; m text := left(trim(coalesce(p_facts ->> 'merchant', '')), 80);
  sha text := lower(p_doc ->> 'sha256'); was text; form jsonb; old_id text; old_line int; old_amt numeric; fresh boolean := false;
begin
  if me is null or coalesce(current_level(), -1) not between 1 and 5 then return refuse('finance.travel.request', 'Only district staff file expense reports. Sign in with your staff account.', 'receipt'); end if;
  perform _doc_lock(p_doc);
  bad := _doc_missing(p_doc);
  if bad is not null then return jsonb_build_object('allowed', false, 'reason', bad); end if;
  begin amt := round((p_facts ->> 'amount')::numeric, 2); d := (p_facts ->> 'date')::date; exception when others then
    return jsonb_build_object('allowed', false, 'reason', 'Check the amount and the date. One of them is not a number or a day.'); end;
  if not coalesce(amt > 0 and amt < 1000000, false) then return jsonb_build_object('allowed', false, 'reason', 'Enter what you paid. It is the total on the receipt.'); end if;   -- "NaN" sorts above every number
  if d is null or d < '2000-01-01' or d > (now() at time zone _tz())::date then return jsonb_build_object('allowed', false, 'reason', 'Enter the day on the receipt. It cannot be later than today.'); end if;
  if m = '' then return jsonb_build_object('allowed', false, 'reason', 'Say who you paid. It is the name at the top of the receipt.'); end if;
  if nullif(trim(p_facts ->> 'purpose'), '') is null then return jsonb_build_object('allowed', false, 'reason', 'Say what it was for. Whoever approves it reads this.'); end if;
  if coalesce(p_facts ->> 'kind', 'Other') not in ('Lodging', 'Registration', 'Other') then
    return jsonb_build_object('allowed', false, 'reason', 'A receipt is lodging, registration or other. Mileage and per diem are worked out from the district''s rates.');
  end if;
  -- One receipt is paid once, whoever sends it.
  select l ->> 'id' into was from documents x, jsonb_array_elements(x.links) l where x.sha256 = sha and l ->> 'kind' in ('expense_report', 'card_line') limit 1;
  if was is not null then
    -- On the person's own report that has not gone anywhere yet, it is a correction, and they are asked first.
    select l.report, l.line, l.amount into old_id, old_line, old_amt from documents x, jsonb_array_elements(x.links) k join expense_lines l on k ->> 'id' = l.report || '-' || l.line join expense_reports e on e.id = l.report
     where x.sha256 = sha and k ->> 'kind' = 'expense_line' and e.traveler = me and e.status in ('Draft', 'Returned');
    if old_id is null then return refuse('finance.travel.request', format('This exact receipt was already used on %s. A receipt is paid once.', was), was); end if;
    if not coalesce((p_facts ->> 'replace_ok')::boolean, false) then
      return jsonb_build_object('allowed', false, 'needs', 'replace_ok', 'reason', format('This receipt is already on %s for %s, and that report has not been approved. Going on puts what you entered now in its place.', old_id, money_text(old_amt)));
    end if;
    delete from expense_lines where report = old_id and line = old_line;
    update documents set links = (select coalesce(jsonb_agg(k), '[]') from jsonb_array_elements(links) k where not (k ->> 'kind' in ('expense_report', 'expense_line') and k ->> 'id' in (old_id, old_id || '-' || old_line))) where sha256 = sha;
    rid := coalesce(rid, old_id);
    perform write_audit('finance.travel.request', 'Allowed', format('Line %s of %s, %s, replaced by its corrected receipt', old_line, old_id, money_text(old_amt)));
  end if;
  form := receipt_form(p_facts);
  if form ? 'duplicate' and old_id is null and not coalesce((p_facts ->> 'duplicate_ok')::boolean, false) then
    return jsonb_build_object('allowed', false, 'needs', 'duplicate_ok', 'reason', form ->> 'duplicate');
  end if;
  if rid is null then
    r := start_expense_report(null, p_facts ->> 'account_key');
    if not coalesce((r ->> 'allowed')::boolean, false) then return r; end if;
    rid := r ->> 'id'; fresh := true;
  end if;
  r := add_expense_line(rid, coalesce(p_facts ->> 'kind', 'Other'), d, null, amt, left(trim(p_facts ->> 'purpose'), 160) || ' (' || m || ')');
  if not coalesce((r ->> 'allowed')::boolean, false) then
    if fresh or old_id is not null then raise exception '%', r ->> 'reason'; end if;   -- nothing half done
    return r;
  end if;
  ln := (r ->> 'line')::int;
  doc := _uploaded_doc(p_doc, format('Receipt, %s, %s', m, to_char(d, 'YYYY-MM-DD')), 'receipt',
                       jsonb_build_array(jsonb_build_object('kind', 'expense_report', 'id', rid), jsonb_build_object('kind', 'expense_line', 'id', rid || '-' || ln)));
  if not coalesce((doc ->> 'allowed')::boolean, false) then raise exception '%', coalesce(doc ->> 'reason', 'The receipt could not be filed. Try again.'); end if;
  if coalesce((p_facts ->> 'send')::boolean, false) then
    r := submit_expense_report(rid);
    -- The line and its receipt stay. Only the sending did not happen, and the person is told why.
    if not coalesce((r ->> 'allowed')::boolean, false) then
      return jsonb_build_object('allowed', true, 'id', rid, 'line', ln, 'status', 'Draft', 'document', doc -> 'id', 'say', format('Saved on %s, and not sent yet.', rid), 'next', r ->> 'reason');
    end if;
    return jsonb_build_object('allowed', true, 'id', rid, 'line', ln, 'status', 'Submitted', 'document', doc -> 'id', 'total', r -> 'total',
      'say', format('Sent %s for %s.', rid, money_text((r ->> 'total')::numeric)), 'next', form ->> 'next');
  end if;
  return jsonb_build_object('allowed', true, 'id', rid, 'line', ln, 'status', 'Draft', 'document', doc -> 'id',
    'say', format('Added to %s: %s, %s.', rid, m, money_text(amt)), 'next', 'It is a draft. Add more receipts, or send it when you are ready.');
end $$;

-- A receipt for a charge on the person's own district card. They still code the charge on the website.
create or replace function attach_card_receipt(p_statement text, p_line int, p_doc jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); l record; bad text; doc jsonb; was text;
begin
  select cl.merchant, cl.amount, cl.posted_on, s.status, c.holder into l
    from card_lines cl join card_statements s on s.id = cl.statement join purchasing_cards c on c.id = s.card where cl.statement = p_statement and cl.line = p_line;
  if not found or me is null or l.holder <> me then return refuse('finance.card.code', 'That charge is not on your card. The person who holds the card adds its receipts.', p_statement); end if;
  if l.status <> 'Imported' then return jsonb_build_object('allowed', false, 'reason', format('%s is approved, so its charges no longer change. Ask Accounts Payable.', p_statement)); end if;
  bad := _doc_missing(p_doc);
  if bad is not null then return jsonb_build_object('allowed', false, 'reason', bad); end if;
  perform _doc_lock(p_doc);
  select x ->> 'id' into was from documents d, jsonb_array_elements(d.links) x where d.sha256 = lower(p_doc ->> 'sha256') and x ->> 'kind' in ('expense_report', 'card_line') limit 1;
  if was is not null then return refuse('finance.card.code', format('This exact receipt was already used on %s. Use the receipt for this charge.', was), was); end if;
  doc := _uploaded_doc(p_doc, format('Receipt, %s, %s', l.merchant, to_char(l.posted_on, 'YYYY-MM-DD')), 'receipt', jsonb_build_array(jsonb_build_object('kind', 'card_line', 'id', p_statement || '-' || p_line)));
  if not coalesce((doc ->> 'allowed')::boolean, false) then return doc; end if;
  perform write_audit('finance.card.code', 'Allowed', format('Receipt filed on %s line %s', p_statement, p_line));
  return jsonb_build_object('allowed', true, 'id', p_statement, 'document', doc -> 'id', 'say', format('The receipt is with the %s charge for %s.', l.merchant, money_text(l.amount)),
    'next', 'Say what it was for and which account pays, in Cards and travel on the website.');
end $$;

-- ---------------------------------------------------------------- a packing slip: receive the order, add to stock
create sequence po_delivery_seq;
create table po_deliveries (
  id           text primary key default ('DL-' || nextval('po_delivery_seq')),
  po           text references purchase_orders(id),
  document     uuid references documents(id),
  lines        jsonb not null default '[]',        -- [{item, name, location, qty, line}] as counted
  note         text,
  complete     boolean not null,                   -- the whole order has now arrived
  received_by  uuid not null references people(id),
  received_at  timestamptz not null default now()
);
select _org_table('po_deliveries');
select _legal_hold_guard_on('po_deliveries');
create index on po_deliveries (po);
revoke select, insert, update, delete on po_deliveries from authenticated;
grant usage on sequence po_delivery_seq to k12_app;

-- How many the slip says for an item: the row that names it, in the shipped column when the slip has one.
create or replace function _slip_qty(p_text text, p_key text, p_name text) returns numeric
language plpgsql immutable set search_path = public as $$
declare head text; col int; cols text[]; row_ text; nums text[]; words text[]; w text; hits int;
begin
  words := array(select x from regexp_split_to_table(lower(regexp_replace(coalesce(p_name, ''), '\(demo\)', '', 'gi')), '[^a-z0-9/]+') x where length(x) > 1);
  if cardinality(words) = 0 then return null; end if;
  select l into head from _doc_lines(p_text) where l ~* '\m(qty|quantity|ordered|shipped|delivered)\M' and _doc_amounts(l) = '{}' and l !~ '[0-9]' order by n limit 1;
  cols := array(select m[1] from regexp_matches(lower(coalesce(head, '')), '\m(ordered|shipped|delivered|back\s?-?ordered|b/o|qty|quantity)\M', 'g') m);
  -- "Qty ordered" and "Qty shipped" are one column each.
  if 'ordered' = any (cols) or 'shipped' = any (cols) then cols := array_remove(array_remove(cols, 'qty'), 'quantity'); end if;
  for row_ in select l from _doc_lines(p_text) order by n loop
    hits := 0;
    foreach w in array words loop if position(w in lower(row_)) > 0 then hits := hits + 1; end if; end loop;
    if (coalesce(p_key, '') <> '' and position(lower(p_key) in lower(row_)) > 0) or hits::numeric / cardinality(words) >= 0.75 then
      row_ := lower(row_);
      if coalesce(p_key, '') <> '' then row_ := replace(row_, lower(p_key), ' '); end if;
      foreach w in array words loop if w ~ '[0-9]' then row_ := replace(row_, w, ' '); end if; end loop;
      nums := array(select m[1] from regexp_matches(row_, '(?<![0-9.$/x-])([0-9]{1,6})(?![0-9./x-])', 'g') m);
      if cardinality(nums) = 0 then continue; end if;
      col := coalesce(array_position(cols, 'shipped'), array_position(cols, 'delivered'));
      return coalesce(nums[case when col is not null and cardinality(nums) >= cardinality(cols) then col else 1 end], nums[1])::numeric;
    end if;
  end loop;
  return null;
end $$;
revoke all on function _slip_qty(text, text, text) from public, anon, authenticated;

-- May the person add this item to stock outside an order? Purchasing's own rule, or IT's for its supplies.
create or replace function _may_stock(p_item uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select case when (select data ->> 'department' from records where id = p_item) = 'technology' then has_capability(current_person_id(), 'technology.inventory.adjust')
              else check_authority(current_person_id(), 'procurement.inventory.adjust', dept_for('purchasing'), null, '{}') is null end
$$;
revoke all on function _may_stock(uuid) from public, anon, authenticated;

create or replace function delivery_form(p_text text default null, p_po text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare me uuid := current_person_id(); po purchase_orders; ven text; orders jsonb; lines jsonb; extra jsonb; stop text; want text := coalesce(_po_id(p_po), _doc_po(p_text));
begin
  if me is null or coalesce(current_level(), -1) not between 1 and 5 then return jsonb_build_object('allowed', false, 'reason', 'Only district staff receive orders. Sign in with your staff account.'); end if;
  select * into po from purchase_orders where id = want;
  if po.id is not null and not _po_visible(po) then po := null; end if;
  select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'vendor', v.name, 'amount', o.amount, 'what', q.title,
           'stop', _receive_stop(o)) order by (v.key in (select key from _vendor_fits(_doc_header(p_text)))) desc, o.issued_at desc), '[]')
    into orders from purchase_orders o join records v on v.id = o.vendor left join requisitions q on q.id = o.requisition where o.status = 'Issued' and _po_visible(o);
  if po.id is not null then
    ven := (select name from records where id = po.vendor); stop := _receive_stop(po);
    select coalesce(jsonb_agg(jsonb_build_object('line', l.id, 'item', i.key, 'name', i.name, 'location', w.name, 'ordered', l.qty, 'received', l.received_qty,
             'left', l.qty - l.received_qty, 'slip', _slip_qty(p_text, i.key, i.name)) order by l.id), '[]')
      into lines from requisition_lines l join records i on i.id = l.item left join records w on w.id = l.location where l.requisition = po.requisition and l.received_qty < l.qty;
  end if;
  -- Stock items the slip names that the order does not carry line by line.
  if nullif(trim(p_text), '') is not null then
    select coalesce(jsonb_agg(jsonb_build_object('item', s.key, 'name', s.name, 'location_key', s.lk, 'location', s.ln, 'on_hand', s.on_hand, 'slip', s.q, 'may', _may_stock(s.item)) order by s.name), '[]') into extra
      from (select i.item, r.key, r.name, w.key lk, w.name ln, i.on_hand, _slip_qty(p_text, r.key, r.name) q from inventory i join records r on r.id = i.item join records w on w.id = i.location) s
     where s.q is not null and not exists (select 1 from requisition_lines l where po.id is not null and l.requisition = po.requisition and l.item = s.item);
  end if;
  return jsonb_strip_nulls(jsonb_build_object('allowed', true, 'po', po.id, 'vendor', ven, 'amount', po.amount, 'stop', stop, 'orders', orders, 'lines', coalesce(lines, '[]'), 'stock', coalesce(extra, '[]'),
    'not_found', case when want is not null and po.id is null then format('The slip names %s, which is not an order you can see. Choose the right one.', want) end,
    'next', 'Count what is in the box, not what the slip says. Accounts Payable pays against what you receive.'));
end $$;

-- p_lines: [{line, qty}] for the order's own lines, [{item, location, qty}] for other stock. p_all_here is the person's
-- answer when the order has no lines to count. A short delivery leaves the order open for the rest.
create or replace function record_delivery(p_po text, p_lines jsonb, p_doc jsonb default null, p_note text default null, p_all_here boolean default false) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); po purchase_orders; stop text; x jsonb; l record; q numeric; got jsonb := '[]'; has_lines boolean; whole boolean; r jsonb; doc jsonb; did text; bad text; it uuid; loc uuid; v_hand numeric; used record;
begin
  if me is null or coalesce(current_level(), -1) not between 1 and 5 then return refuse('procurement.goods.receive', 'Only district staff receive orders. Sign in with your staff account.', p_po); end if;
  if p_doc is not null then bad := _doc_missing(p_doc); if bad is not null then return jsonb_build_object('allowed', false, 'reason', bad); end if; end if;
  if jsonb_typeof(coalesce(p_lines, '[]')) <> 'array' then return jsonb_build_object('allowed', false, 'reason', 'Nothing is counted yet. Enter how many of each arrived.'); end if;
  if p_po is not null then
    select * into po from purchase_orders where id = p_po and org_id = current_org() for update;
    if not found or not _po_visible(po) then return jsonb_build_object('allowed', false, 'reason', 'That order is not one you can see. Ask Purchasing for its number.'); end if;
    stop := _receive_stop(po);
    if stop is not null then return refuse('procurement.goods.receive', stop, p_po); end if;
    has_lines := exists (select 1 from requisition_lines where requisition = po.requisition);
  end if;
  if p_doc is not null then
    perform _doc_lock(p_doc);
    -- One slip is counted once. On an order, a second count from the same slip is for boxes opened later, so only the very same count is stopped.
    select d.id, d.po into used from po_deliveries d join documents f on f.id = d.document
     where f.sha256 = lower(p_doc ->> 'sha256')
       and (po.id is null or d.po is null or d.complete or (d.po = po.id and (select coalesce(jsonb_object_agg(e ->> 'line', (e ->> 'qty')::numeric), '{}') from jsonb_array_elements(d.lines) e where e ? 'line')
            = (select coalesce(jsonb_object_agg(e ->> 'line', (e ->> 'qty')::numeric), '{}') from jsonb_array_elements(coalesce(p_lines, '[]')) e where e ? 'line' and e ->> 'qty' ~ '^[0-9]{1,9}(\.[0-9]{1,2})?$' and (e ->> 'qty')::numeric > 0)))
     order by d.received_at desc limit 1;
    if used.id is not null then
      return jsonb_build_object('allowed', false, 'reason', format('This packing slip was already counted, on %s%s. If more arrived, scan its own slip.', used.id, coalesce(' for ' || used.po, '')));
    end if;
  end if;
  -- Everything is checked before anything moves.
  for x in select * from jsonb_array_elements(coalesce(p_lines, '[]')) loop
    if coalesce(x ->> 'qty', '') !~ '^[0-9]{1,9}(\.[0-9]{1,2})?$' then return jsonb_build_object('allowed', false, 'reason', 'Each count is a number, zero or more. Fix the one that is not.'); end if;
    q := (x ->> 'qty')::numeric;
    if x ? 'line' and coalesce(x ->> 'line', '') !~ '^[1-9][0-9]{0,17}$' then return jsonb_build_object('allowed', false, 'reason', 'One of those lines is not on this order. Open the order again and count from there.'); end if;
    if x ? 'line' then
      select rl.*, r2.name into l from requisition_lines rl join records r2 on r2.id = rl.item where rl.id = (x ->> 'line')::bigint and po.id is not null and rl.requisition = po.requisition;
      if not found then return jsonb_build_object('allowed', false, 'reason', 'One of those lines is not on this order. Open the order again and count from there.'); end if;
      if q > l.qty - l.received_qty then
        return jsonb_build_object('allowed', false, 'reason', format('%s: you counted %s and the order has %s left to come. Receive %s, and ask Purchasing what to do with the rest.', l.name, _qty(q), _qty(l.qty - l.received_qty), _qty(l.qty - l.received_qty)));
      end if;
    elsif q > 0 then
      select i.item, i.location into it, loc from inventory i where i.item = (select id from records where kind = 'item' and key = x ->> 'item')
                                                                        and i.location = (select id from records where kind = 'location' and key = x ->> 'location');
      if not found then return jsonb_build_object('allowed', false, 'reason', format('%s is not stocked there. Purchasing sets up a new stock item first.', coalesce(x ->> 'item', 'That item'))); end if;
      if not _may_stock(it) then return refuse('procurement.inventory.adjust', 'Adding stock that is not on an order is Purchasing''s step. Send them the slip, or receive the order it belongs to.', x ->> 'item'); end if;
    end if;
  end loop;
  if (select count(*) - count(distinct coalesce(e ->> 'line', (e ->> 'item') || '|' || (e ->> 'location'))) from jsonb_array_elements(coalesce(p_lines, '[]')) e) > 0 then
    return jsonb_build_object('allowed', false, 'reason', 'The same line is there twice. Put one count on each.');
  end if;
  if coalesce((select sum((e ->> 'qty')::numeric) from jsonb_array_elements(coalesce(p_lines, '[]')) e), 0) = 0 and (po.id is null or has_lines or not coalesce(p_all_here, false)) then
    return jsonb_build_object('allowed', false, 'reason', case when po.id is not null and not has_lines then 'Say whether everything on the order arrived. If something is short, tell Purchasing and receive it when the rest comes.' else 'Count what arrived first. Every count is zero.' end);
  end if;
  for x in select * from jsonb_array_elements(coalesce(p_lines, '[]')) loop
    q := (x ->> 'qty')::numeric;
    continue when q = 0;
    if x ? 'line' then
      update requisition_lines set received_qty = received_qty + q where id = (x ->> 'line')::bigint and received_qty + q <= qty returning * into l;
      if not found then raise exception 'That is more than the order has left to come.'; end if;
      update inventory set on_hand = on_hand + q, unit_cost = l.unit_cost where item = l.item and location = l.location;
      got := got || jsonb_build_array(jsonb_build_object('line', l.id, 'item', (select key from records where id = l.item), 'name', (select name from records where id = l.item), 'location', (select name from records where id = l.location), 'qty', q));
    else
      update inventory set on_hand = on_hand + q where item = record_id('item', x ->> 'item') and location = record_id('location', x ->> 'location') returning on_hand into v_hand;
      got := got || jsonb_build_array(jsonb_build_object('item', x ->> 'item', 'name', (select name from records where kind = 'item' and key = x ->> 'item'), 'location', (select name from records where kind = 'location' and key = x ->> 'location'), 'qty', q));
      perform write_audit('procurement.inventory.adjust', 'Allowed', format('%s +%s from a packing slip, now %s', x ->> 'item', q, v_hand));
    end if;
  end loop;
  whole := po.id is not null and case when has_lines then not exists (select 1 from requisition_lines where requisition = po.requisition and received_qty < qty) else coalesce(p_all_here, false) end;
  insert into po_deliveries (po, lines, note, complete, received_by) values (po.id, got, nullif(left(trim(p_note), 500), ''), whole, me) returning id into did;
  if p_doc is not null then
    doc := _uploaded_doc(p_doc, case when po.id is not null then 'Packing slip, ' || po.id else 'Packing slip, ' || did end, 'packing_slip',
      jsonb_build_array(jsonb_build_object('kind', 'delivery', 'id', did)) || case when po.id is not null then jsonb_build_array(jsonb_build_object('kind', 'purchase_order', 'id', po.id)) else '[]'::jsonb end);
    if not coalesce((doc ->> 'allowed')::boolean, false) then raise exception '%', coalesce(doc ->> 'reason', 'The packing slip could not be filed. Try again.'); end if;
    update po_deliveries set document = (doc ->> 'id')::uuid where id = did;
  end if;
  if whole then
    r := receive_po(po.id, coalesce(nullif(trim(p_note), ''), 'All here'));
    if not coalesce((r ->> 'allowed')::boolean, false) then raise exception '%', r ->> 'reason'; end if;
  elsif po.id is not null then
    perform write_audit('procurement.goods.receive', 'Allowed', format('%s part received on %s', po.id, did));
  end if;
  return jsonb_build_object('allowed', true, 'id', did, 'po', po.id, 'complete', whole, 'document', doc -> 'id',
    'say', concat_ws(' ', case when whole then po.id || ' is received.' when po.id is not null then format('Part of %s is received.', po.id) end,
                     case when jsonb_array_length(got) > 0 then format('Stock went up on %s item%s.', jsonb_array_length(got), case when jsonb_array_length(got) = 1 then '' else 's' end) end),
    'next', case when whole then 'Accounts Payable can match the invoice now.' when po.id is not null then 'The order stays open for the rest. Its invoice waits until everything is in.' else 'The new counts show in Inventory.' end);
end $$;

-- ---------------------------------------------------------------- a certificate or form for a vendor's file
insert into notification_topics (topic, module, label, required, default_channels, subject, body, link) values
  ('procurement.vendor_paper', 'procurement', 'A document was sent in for a vendor''s file', false, '{inapp}', 'A document for a vendor''s file',
   '{sender} sent the {item} for {vendor}. Check it, then record it on the vendor.', '#/business_office/vendors')
on conflict (topic) do nothing;
insert into notification_templates (org_id, topic, subject, body)
select o.id, t.topic, t.subject, t.body from organizations o, notification_topics t where t.topic = 'procurement.vendor_paper' on conflict do nothing;

create or replace function vendor_matches(p_text text) returns jsonb
language sql stable security definer set search_path = public as $$
  select case when current_person_id() is null or coalesce(current_level(), -1) not between 1 and 5 then jsonb_build_object('allowed', false, 'reason', 'Only district staff can send in documents. Sign in with your staff account.')
  else jsonb_build_object('allowed', true, 'fits', (select coalesce(jsonb_agg(jsonb_build_object('key', f.key, 'name', f.name)), '[]') from _vendor_fits(p_text) f),
    'vendors', (select coalesce(jsonb_agg(jsonb_build_object('key', key, 'name', name) order by name), '[]') from records where kind = 'vendor' and not data ? 'employee')) end
$$;

create or replace function file_vendor_paper(p_vendor_key text, p_item text, p_expires date, p_doc jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); ven records; bad text; doc jsonb; r jsonb; label text; who uuid; buys boolean;
begin
  if me is null or coalesce(current_level(), -1) not between 1 and 5 then return jsonb_build_object('allowed', false, 'reason', 'Only district staff can send in documents. Sign in with your staff account.'); end if;
  label := case p_item when 'insurance' then 'insurance certificate' when 'conflict_disclosure' then 'conflict of interest questionnaire' when 'interested_parties' then 'certificate of interested parties' end;
  if label is null then return refuse('procurement.vendor.compliance', 'K12 Stack files insurance certificates, conflict questionnaires and certificates of interested parties. A W-9 is never uploaded, because it carries a whole tax id.', p_item); end if;
  select * into ven from records where kind = 'vendor' and key = p_vendor_key;
  if not found then return jsonb_build_object('allowed', false, 'reason', 'Choose the vendor. If it is not in K12 Stack yet, Purchasing adds it first.'); end if;
  bad := _doc_missing(p_doc);
  if bad is not null then return jsonb_build_object('allowed', false, 'reason', bad); end if;
  if p_item = 'insurance' and p_expires is null then return jsonb_build_object('allowed', false, 'reason', 'Add the day the coverage ends. It is on the certificate, under Policy Exp.'); end if;
  perform _doc_lock(p_doc);
  buys := check_authority(me, 'procurement.vendor.compliance', dept_for('purchasing'), null, '{}') is null;
  doc := _uploaded_doc(p_doc, format('%s, %s', initcap(left(label, 1)) || substr(label, 2), ven.name), 'vendor_paper', jsonb_build_array(jsonb_build_object('kind', 'vendor', 'id', ven.key)));
  if not coalesce((doc ->> 'allowed')::boolean, false) then return doc; end if;
  if buys then
    r := save_vendor_compliance(ven.key, p_item, 'On file', p_expires, null, null, null);
    if not coalesce((r ->> 'allowed')::boolean, false) then raise exception '%', r ->> 'reason'; end if;
    update vendor_compliance set document = doc ->> 'id' where vendor = ven.id and kind = p_item;
    return jsonb_build_object('allowed', true, 'document', doc -> 'id', 'say', format('The %s is in %s''s file.', label, ven.name), 'next', 'Someone else in Purchasing verifies it.');
  end if;
  for who in select w.id from _who_may('procurement.vendor.compliance', dept_for('purchasing')) w loop
    perform notify(who, 'procurement.vendor_paper', jsonb_build_object('sender', (select full_name from people where id = me), 'item', label, 'vendor', ven.name));
  end loop;
  return jsonb_build_object('allowed', true, 'document', doc -> 'id', 'say', format('Sent the %s for %s to Purchasing.', label, ven.name), 'next', 'Purchasing checks it and records it on the vendor.');
end $$;

-- ---------------------------------------------------------------- keep it, on its own or with an order
create or replace function keep_document(p_doc jsonb, p_kind text, p_title text, p_po text default null) returns jsonb
language plpgsql security definer set search_path = public as $$
declare me uuid := current_person_id(); po purchase_orders; bad text; doc jsonb; t text := nullif(left(trim(p_title), 160), '');
begin
  if me is null or coalesce(current_level(), -1) not between 1 and 5 then return jsonb_build_object('allowed', false, 'reason', 'Only district staff can file documents.'); end if;
  if p_kind in ('w9', 'bank_details') then return refuse('core.document.file', 'K12 Stack does not keep tax ids or bank details. Hand it to Purchasing.', p_kind); end if;
  if p_kind is null or (p_kind <> 'other' and not exists (select 1 from document_kinds where id = p_kind)) then return jsonb_build_object('allowed', false, 'reason', 'Choose what kind of document it is.'); end if;
  if t is null then return jsonb_build_object('allowed', false, 'reason', 'Give it a name you will recognize later.'); end if;
  bad := _doc_missing(p_doc);
  if bad is not null then return jsonb_build_object('allowed', false, 'reason', bad); end if;
  if p_po is not null then
    select * into po from purchase_orders where id = p_po and org_id = current_org();
    if not found or not _po_visible(po) then return jsonb_build_object('allowed', false, 'reason', 'That order is not one you can see. Ask Purchasing for its number.'); end if;
  end if;
  doc := _uploaded_doc(p_doc, t, p_kind, case when po.id is not null then jsonb_build_array(jsonb_build_object('kind', 'purchase_order', 'id', po.id)) else '[]'::jsonb end);
  if not coalesce((doc ->> 'allowed')::boolean, false) then return doc; end if;
  return jsonb_build_object('allowed', true, 'document', doc -> 'id', 'say', case when po.id is not null then format('It is with %s now.', po.id) else 'It is filed.' end,
    'next', case when po.id is not null then 'Whoever opens the order can see it.' else 'Nothing was sent to anyone.' end);
end $$;

grant execute on function recognize_document(text, text, text, text), receipt_form(jsonb), submit_receipt(jsonb, jsonb), attach_card_receipt(text, int, jsonb),
  delivery_form(text, text), record_delivery(text, jsonb, jsonb, text, boolean), vendor_matches(text), file_vendor_paper(text, text, date, jsonb),
  keep_document(jsonb, text, text, text) to authenticated;
revoke execute on function recognize_document(text, text, text, text), receipt_form(jsonb), submit_receipt(jsonb, jsonb), attach_card_receipt(text, int, jsonb),
  delivery_form(text, text), record_delivery(text, jsonb, jsonb, text, boolean), vendor_matches(text), file_vendor_paper(text, text, date, jsonb),
  keep_document(jsonb, text, text, text) from public, anon;

select _hand_functions_to_app();
