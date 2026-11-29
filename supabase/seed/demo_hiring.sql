-- Demo district data (synthetic). Load after supabase/seed/demo.sql; never run in a real district.
-- Applied to the dev project on 2026-11-28 as migration 20261128231547_hr_hiring_demo_seed.

-- Demo district: brand, templates, job descriptions, postings across every kind, and applicants at every step.
insert into demo_personas (key, label, description, person, sort, stack, role_label, is_default)
values ('hr_hiring_manager', 'Human Resource Stack', 'A principal hiring for her campus: review applicants, interview, check references, recommend',
  'd1000000-0000-0000-0000-000000000003', 66, 'hr', 'Principal (hiring manager)', false)
on conflict (key) do nothing;
update demo_personas set description = 'Positions, hiring, calendars, pay approvals' where key = 'hr_director';

do $$
declare o uuid := 'a0000000-0000-0000-0000-000000000001';
  fhs uuid := (select id from records where org_id = 'a0000000-0000-0000-0000-000000000001' and kind = 'location' and key = 'FHS'); rbe uuid := (select id from records where org_id = 'a0000000-0000-0000-0000-000000000001' and kind = 'location' and key = 'RBE'); lms uuid := (select id from records where org_id = 'a0000000-0000-0000-0000-000000000001' and kind = 'location' and key = 'LMS');
  renee uuid := 'd1000000-0000-0000-0000-000000000003'; maya uuid := 'd1000000-0000-0000-0000-000000000001'; marcus uuid := 'd1000000-0000-0000-0000-000000000002';
  hrdir uuid := 'd0000000-0000-0000-0000-00000000000f'; hrspec uuid := 'd0000000-0000-0000-0000-000000000010'; teacher uuid := 'd0000000-0000-0000-0000-000000000012';
  jd_math uuid; jd_elem uuid; jd_sped uuid; jd_para uuid; jd_cust uuid; jd_sub uuid;
  p_sped uuid; p_para uuid; p_cust uuid;
  j1 uuid; j2 uuid; j3 uuid; j4 uuid; j5 uuid; j6 uuid; j7 uuid;
  a uuid; iv uuid; guide jsonb; qs jsonb; aff_no jsonb;
begin
  perform set_config('k12.org', o::text, true);
  if exists (select 1 from job_postings where org_id = o) then return; end if;
  perform ensure_hiring_defaults();
  update brand_kits set display_name = 'Demo ISD', tagline = 'Small-town schools, big futures.', city = 'Cedar Springs', state = 'TX', region = 'Region 4',
    website = 'https://www.k12stack.org', phone = '(555) 010-2000', address = '100 Education Way, Cedar Springs, TX 77000',
    about = 'Demo ISD is a synthetic district of six campuses used to show K12 Stack. Its teachers know every student by name, its buses run on time, and its people stay because they are supported.',
    signer_name = 'Dana Ortiz', signer_title = 'Director of Human Resources', primary_color = '#1F4E79', accent_color = '#C8102E'
  where org_id = o;

  guide := '[{"q":"Tell us about a lesson that did not go as planned. What did you change?"},{"q":"How do you check that every student understood today''s objective?"},
    {"q":"Describe how you build relationships with families who are hard to reach."},{"q":"How do you support a student who is two grade levels behind?"},
    {"q":"What does a well-run classroom look like in your room on a Friday afternoon?"}]';
  qs := '[{"id":"cert","q":"Do you hold, or will you hold by the start date, a Texas certificate for this subject?","type":"choice","options":["Yes","No"],"required":true,"knockout":"No"},
    {"id":"years","q":"Years of full-time teaching experience","type":"choice","options":["None (new teacher)","1 to 3","4 to 10","More than 10"],"required":true},
    {"id":"why","q":"Why do you want to teach at this campus?","type":"text","required":false}]';
  aff_no := '{"q1":true,"q2":true,"q3":false,"q4":false,"q5":false,"q6":false,"q7":false,"q8":false}';

  -- job descriptions
  insert into job_descriptions (code, title, category, summary, duties, qualifications, credential_type, physical, flsa, pay_grade, work_days, reports_to, status, approved_by, approved_on, created_by)
  values ('JD-TCH-SEC', 'Teacher, Secondary', 'Teaching', 'Plans and delivers instruction in a secondary subject so every student masters the Texas Essential Knowledge and Skills (TEKS).',
    'Plan and teach lessons aligned to the TEKS. Assess progress and reteach. Keep accurate grades and attendance. Communicate with families. Follow IEPs, 504 plans and language accommodations. Supervise students at assigned duties. Take part in professional learning and PLCs.',
    'Bachelor''s degree. Valid Texas teaching certificate for the subject, or eligible for one by the start date. Strong classroom management and communication.',
    'SBEC-CLASS', 'Stands and walks for long periods; lifts up to 25 pounds occasionally.', 'Exempt', 'Teacher scale', 187, 'Campus principal', 'Approved', hrdir, '2026-08-01', hrspec)
  returning id into jd_math;
  insert into job_descriptions (code, title, category, summary, duties, qualifications, credential_type, flsa, pay_grade, work_days, reports_to, status, approved_by, approved_on, created_by)
  values ('JD-TCH-ELEM', 'Teacher, Elementary', 'Teaching', 'Teaches all core subjects to one elementary grade with a focus on early literacy and numeracy.',
    'Plan and teach reading, writing, math, science and social studies. Use the district''s reading assessments three times a year. Differentiate for every learner. Partner with families. Keep records.',
    'Bachelor''s degree. Texas Core Subjects EC-6 certificate (or eligible) and the Science of Teaching Reading exam.', 'SBEC-CLASS', 'Exempt', 'Teacher scale', 187, 'Campus principal', 'Approved', hrdir, '2026-08-01', hrspec)
  returning id into jd_elem;
  insert into job_descriptions (code, title, category, summary, duties, qualifications, credential_type, flsa, pay_grade, work_days, reports_to, status, approved_by, approved_on, created_by)
  values ('JD-SPED', 'Special Education Teacher', 'Special education', 'Provides specially designed instruction to students with disabilities in resource and inclusion settings.',
    'Write and carry out IEPs. Lead ARD meetings with the team and families. Co-teach and provide resource instruction. Track progress on goals. Supervise paraprofessionals assigned to the class.',
    'Bachelor''s degree. Texas Special Education EC-12 certificate (or eligible).', 'SBEC-SPED', 'Exempt', 'Teacher scale', 187, 'Campus principal', 'Approved', hrdir, '2026-08-01', hrspec)
  returning id into jd_sped;
  insert into job_descriptions (code, title, category, summary, duties, qualifications, flsa, pay_grade, work_days, reports_to, status, approved_by, approved_on, created_by)
  values ('JD-PARA', 'Instructional Paraprofessional', 'Paraprofessional', 'Supports teachers and students in classrooms and small groups.',
    'Work with small groups under the teacher''s direction. Help students with materials and routines. Supervise at lunch and recess. Keep records the teacher assigns.',
    'High school diploma or GED. Texas Educational Aide certificate (or eligible within 90 days). Title I campuses: two years of college or a passing paraprofessional assessment.',
    'Nonexempt', 'Aide 2', 187, 'Campus principal', 'Approved', hrdir, '2026-08-01', hrspec)
  returning id into jd_para;
  insert into job_descriptions (code, title, category, summary, duties, qualifications, physical, flsa, pay_grade, work_days, reports_to, status, approved_by, approved_on, created_by)
  values ('JD-CUST', 'Custodian', 'Auxiliary', 'Keeps a campus clean, safe and ready for students every day.',
    'Clean classrooms, restrooms and common areas on a schedule. Set up for events. Report repairs to Maintenance through work orders. Follow chemical safety rules.',
    'Able to read labels and follow safety procedures. Custodial experience preferred.', 'Lifts up to 50 pounds; stands, bends and climbs ladders.',
    'Nonexempt', 'Auxiliary 1', 226, 'Head custodian', 'Approved', hrdir, '2026-08-01', hrspec)
  returning id into jd_cust;
  insert into job_descriptions (code, title, category, summary, duties, qualifications, flsa, pay_grade, reports_to, status, created_by)
  values ('JD-SUB', 'Substitute Teacher', 'Substitute', 'Teaches classes when the regular teacher is absent, following the teacher''s plans.',
    'Follow lesson plans. Take attendance. Keep students safe and on task. Leave a note for the teacher.',
    'At least 60 college hours (bachelor''s preferred). District substitute orientation.', 'Nonexempt', 'Substitute daily', 'Campus principal', 'Draft', hrspec)
  returning id into jd_sub;

  update positions set job_description = jd_math where code = 'T-FHS-303';
  update positions set job_description = jd_elem where code = 'T-RBE-105';
  insert into positions (code, title, campus, calendar_code, fte, credential_type, pay_grade, status, reports_to, job_description)
  values ('T-LMS-210', 'Teacher, Special Education', lms, '187SEP', 1, 'SBEC-SPED', 'Teacher scale', 'Vacant', (select id from positions where org_id = 'a0000000-0000-0000-0000-000000000001' and code = 'P-LMS-001'), jd_sped) returning id into p_sped;
  insert into positions (code, title, campus, calendar_code, fte, pay_grade, status, reports_to, job_description)
  values ('A-RBE-310', 'Instructional Paraprofessional', rbe, '187SEP', 1, 'Aide 2', 'Vacant', (select id from positions where org_id = 'a0000000-0000-0000-0000-000000000001' and code = 'P-RBE-001'), jd_para) returning id into p_para;
  insert into positions (code, title, campus, fte, pay_grade, status, reports_to, job_description)
  values ('C-FHS-020', 'Custodian', fhs, 1, 'Auxiliary 1', 'Vacant', (select id from positions where org_id = 'a0000000-0000-0000-0000-000000000001' and code = 'P-FHS-001'), jd_cust) returning id into p_cust;

  -- postings
  insert into job_postings (job_no, position, job_description, title, category, campus, fte, employment_type, school_year, start_date, pay_grade, salary_min, salary_max, salary_note,
    visibility, listing, opens_on, closes_on, status, hiring_manager, summary, duties, qualifications, certification, attachments, questions, interview_guide, requested_by, approved_by, approved_at)
  values ('J-2026-0001', (select id from positions where org_id = 'a0000000-0000-0000-0000-000000000001' and code = 'T-FHS-303'), jd_math, 'Teacher, Algebra I', 'Teaching', fhs, 1, 'Full time', '2026-27', '2027-01-05', 'Teacher scale', 58500, 72000, '$3,000 math stipend',
    'Both', 'Global', '2026-11-02', '2026-12-18', 'Open', renee,
    'Founders High is looking for an Algebra I teacher who believes every ninth grader can succeed in math. Join a team with common planning every day and a mentor in your first year.',
    'Teach five sections of Algebra I aligned to the TEKS. Plan with the Algebra PLC. Use STAAR EOC data to reteach. Communicate with families every grading period.',
    'Bachelor''s degree and a Texas Mathematics 7-12 or 4-8 certificate (or eligible by the start date). Experience with ninth graders preferred.',
    'Standard Classroom Teacher certificate', '{Resume,"Letter of intent"}', qs, guide, hrspec, hrdir, '2026-11-02') returning id into j1;
  insert into job_postings (job_no, position, job_description, title, category, campus, fte, employment_type, school_year, start_date, pay_grade, salary_min, salary_max,
    visibility, listing, opens_on, status, hiring_manager, summary, duties, qualifications, certification, attachments, questions, interview_guide, requested_by, approved_by, approved_at)
  values ('J-2026-0002', (select id from positions where org_id = 'a0000000-0000-0000-0000-000000000001' and code = 'T-RBE-105'), jd_elem, 'Teacher, Grade 5', 'Teaching', rbe, 1, 'Full time', '2026-27', '2027-01-05', 'Teacher scale', 58500, 72000,
    'Both', 'Global', '2026-11-09', 'Open', maya,
    'Riverbend Elementary needs a fifth-grade teacher to join a close team that plans together and loves reading aloud.',
    'Teach all core subjects to one fifth-grade class. Prepare students for STAAR reading, math and science. Partner with families.',
    'Bachelor''s degree. Texas Core Subjects 4-8 or EC-6 certificate (or eligible) and the Science of Teaching Reading exam.',
    'Standard Classroom Teacher certificate', '{Resume}', qs, guide, hrspec, hrdir, '2026-11-09') returning id into j2;
  insert into job_postings (job_no, position, job_description, title, category, campus, fte, employment_type, school_year, start_date, pay_grade, salary_min, salary_max, salary_note,
    visibility, listing, opens_on, status, hiring_manager, summary, duties, qualifications, certification, attachments, questions, interview_guide, requested_by, approved_by, approved_at)
  values ('J-2026-0003', p_sped, jd_sped, 'Special Education Teacher', 'Special education', lms, 1, 'Full time', '2026-27', '2027-01-05', 'Teacher scale', 58500, 72000, '$4,000 special education stipend',
    'External', 'Global', '2026-11-12', 'Open', marcus,
    'Lakeview Middle is hiring a special education teacher for resource and inclusion classes. Small caseloads and a dedicated paraprofessional.',
    'Write and carry out IEPs. Lead ARD meetings. Co-teach in math and English classes and teach resource sections.',
    'Bachelor''s degree and a Texas Special Education EC-12 certificate (or eligible).', 'Special Education certificate', '{Resume,"Letter of intent",Certificate}', qs, guide, hrspec, hrdir, '2026-11-12') returning id into j3;
  insert into job_postings (job_no, position, job_description, title, category, campus, fte, employment_type, school_year, pay_grade, salary_min, salary_max,
    visibility, listing, opens_on, status, hiring_manager, summary, duties, qualifications, attachments, requested_by, approved_by, approved_at)
  values ('J-2026-0004', p_para, jd_para, 'Instructional Paraprofessional', 'Paraprofessional', rbe, 1, 'Full time', '2026-27', 'Aide 2', 21500, 27800,
    'Both', 'Local', '2026-11-16', 'Open', maya,
    'Help Riverbend''s kindergarten team with small groups, routines and lots of patience.',
    'Work with small groups under the teacher''s direction. Supervise at lunch and recess.', 'High school diploma or GED. Educational Aide certificate (or eligible within 90 days).',
    '{Resume}', hrspec, hrdir, '2026-11-16') returning id into j4;
  insert into job_postings (job_no, position, job_description, title, category, campus, fte, employment_type, pay_grade, salary_min, salary_max, salary_note,
    visibility, listing, opens_on, status, hiring_manager, summary, duties, qualifications, attachments, requested_by, approved_by, approved_at)
  values ('J-2026-0005', p_cust, jd_cust, 'Custodian (evening shift)', 'Auxiliary', fhs, 1, 'Full time', 'Auxiliary 1', 15.50, 18.25, 'Hourly; evening shift differential',
    'Internal', 'Local', '2026-11-18', 'Open', renee,
    'Posted to current employees first. Keep Founders High clean and ready for students and evening events.',
    'Clean classrooms, restrooms and common areas. Set up for events. Report repairs through work orders.', 'Able to follow safety procedures. Lifts up to 50 pounds.',
    '{Resume}', hrspec, hrdir, '2026-11-18') returning id into j5;
  insert into job_postings (job_no, job_description, title, category, openings, fte, employment_type, school_year, pay_grade, salary_note,
    visibility, listing, opens_on, status, hiring_manager, summary, duties, qualifications, attachments, questions, requested_by, approved_by, approved_at)
  values ('J-2026-0006', jd_sub, 'Substitute Teacher (2026-27 pool)', 'Substitute', 40, 0, 'Substitute', '2026-27', 'Substitute daily', '$110 a day; $135 with a teaching certificate',
    'External', 'Global', '2026-08-03', 'Open', hrdir,
    'Pick the days and campuses that fit your schedule. Substitutes are the reason learning keeps going when a teacher is out.',
    'Follow lesson plans, take attendance and keep students safe and on task.', 'At least 60 college hours. Substitute orientation (offered monthly).',
    '{Resume,Transcript}', '[{"id":"days","q":"Which days can you usually work?","type":"text","required":true}]', hrspec, hrdir, '2026-08-03') returning id into j6;
  insert into job_postings (job_no, title, category, fte, employment_type, school_year, pay_grade, visibility, listing, opens_on, status, hiring_manager, summary, qualifications, requested_by)
  values ('J-2026-0007', 'Head Girls Soccer Coach / Teacher', 'Athletics and coaching', 1, 'Full time', '2027-28', 'Teacher scale', 'Both', 'Global', '2026-11-20', 'Pending approval', renee,
    'Lead the Founders High girls soccer program and teach a core subject.', 'Texas teaching certificate; coaching experience at the varsity level.', hrspec) returning id into j7;

  -- applicants for Algebra I, at every step
  insert into applications (app_no, posting, snapshot, answers, files, letter, status, submitted_at, updated_at)
  values ('A-2026-00001', j1, '{"full_name":"Priya Raman (synthetic)","email":"priya.raman@example.com","phone":"(555) 010-4411","city":"Houston","state":"TX","headline":"Math teacher, 6 years","years_experience":6,"certifications":"Mathematics 7-12","education":[{"school":"University of Houston","degree":"B.S.","field":"Mathematics","year":"2020"}],"experience":[{"employer":"Bayside ISD","title":"Algebra I teacher","from":"2020-08","to":"","duties":"Five sections of Algebra I; PLC lead","reason_left":"Looking for a shorter commute"}]}',
    '{"cert":"Yes","years":"4 to 10","why":"I want to teach where ninth graders are given real support."}', '[{"kind":"Resume","name":"Raman_resume.pdf","path":"demo/raman-resume.pdf"},{"kind":"Letter of intent","name":"Raman_letter.pdf","path":"demo/raman-letter.pdf"}]', null, 'Submitted', '2026-11-19 09:12-06', '2026-11-19 09:12-06') returning id into a;
  insert into application_affidavits (application, answers, any_yes, signed_name, signed_at) values (a, aff_no, false, 'Priya Raman (synthetic)', '2026-11-19 09:12-06');
  insert into application_events (application, kind, body, visible_to_candidate, entered_at) values (a, 'Status', 'Application received.', true, '2026-11-19 09:12-06');
  insert into application_references (application, name, title, organization, relationship, email, supervisor) values
    (a, 'Gloria Fuentes', 'Principal', 'Bayside High School', 'Current principal', 'gfuentes@example.com', true),
    (a, 'Ken Ito', 'Math department chair', 'Bayside High School', 'Department chair', 'kito@example.com', false),
    (a, 'Dr. Amy Lowe', 'Professor', 'University of Houston', 'Student teaching supervisor', 'alowe@example.com', false);

  insert into applications (app_no, posting, snapshot, answers, files, status, meets_minimum, submitted_at, updated_at)
  values ('A-2026-00002', j1, '{"full_name":"Marcus Delgado (synthetic)","email":"mdelgado@example.com","phone":"(555) 010-3302","city":"Sugar Land","state":"TX","headline":"Career changer: engineer to teacher","years_experience":0,"certifications":"Mathematics 7-12 (intern certificate)","education":[{"school":"Texas A&M University","degree":"B.S.","field":"Civil Engineering","year":"2014"}],"experience":[{"employer":"Gulf Coast Engineering","title":"Project engineer","from":"2014-06","to":"2026-05"}]}',
    '{"cert":"Yes","years":"None (new teacher)","why":"I tutored algebra for ten years and want to do it full time."}', '[{"kind":"Resume","name":"Delgado_resume.pdf","path":"demo/delgado-resume.pdf"},{"kind":"Letter of intent","name":"Delgado_letter.pdf","path":"demo/delgado-letter.pdf"}]', 'HR screening', null, '2026-11-17 14:40-06', '2026-11-18 10:00-06') returning id into a;
  insert into application_affidavits (application, answers, any_yes, facts, signed_name, signed_at) values (a, '{"q1":false,"q2":true,"q3":false,"q4":false,"q5":true,"q6":false,"q7":false,"q8":false}', true,
    'In 2011 I was questioned as a witness by campus police about a fight at a summer camp where I was a counselor. I was never charged and the report found no wrongdoing on my part.', 'Marcus Delgado (synthetic)', '2026-11-17 14:40-06');
  insert into application_events (application, kind, body, visible_to_candidate, entered_at, entered_by) values
    (a, 'Status', 'Application received.', true, '2026-11-17 14:40-06', null), (a, 'Status', 'HR screening', false, '2026-11-18 10:00-06', hrspec);
  insert into application_references (application, name, title, organization, relationship, email, phone, supervisor) values
    (a, 'Janet Brooks', 'Engineering manager', 'Gulf Coast Engineering', 'Former supervisor', 'jbrooks@example.com', null, true),
    (a, 'Leo Park', 'Tutoring center director', 'Bright Minds Tutoring', 'Supervisor (part time)', null, '(555) 010-7781', true),
    (a, 'Sandra Kim', 'Program coordinator', 'Region 4 ACP', 'Alternative certification advisor', 'skim@example.com', null, false);

  insert into applications (app_no, posting, snapshot, answers, files, letter, status, meets_minimum, rating, assigned_to, submitted_at, updated_at)
  values ('A-2026-00003', j1, '{"full_name":"Alicia Moreno (synthetic)","email":"amoreno@example.com","phone":"(555) 010-2290","city":"Katy","state":"TX","headline":"Bilingual math teacher","years_experience":3,"certifications":"Mathematics 4-8; Bilingual Supplemental","education":[{"school":"Texas State University","degree":"B.A.","field":"Mathematics","year":"2023"}],"experience":[{"employer":"Westfield ISD","title":"8th grade math teacher","from":"2023-08","to":""}]}',
    '{"cert":"Yes","years":"1 to 3","why":"Founders High''s bilingual families are why I teach."}', '[{"kind":"Resume","name":"Moreno_resume.pdf","path":"demo/moreno-resume.pdf"}]', 'I would love to bring my bilingual math instruction to Founders High.', 'Manager review', true, 4, renee, '2026-11-10 08:05-06', '2026-11-16 09:30-06') returning id into a;
  insert into application_affidavits (application, answers, any_yes, signed_name, signed_at, reviewed_by, reviewed_at) values (a, aff_no, false, 'Alicia Moreno (synthetic)', '2026-11-10 08:05-06', hrspec, '2026-11-12 11:00-06');
  insert into application_events (application, kind, body, visible_to_candidate, entered_at, entered_by) values
    (a, 'Status', 'Application received.', true, '2026-11-10 08:05-06', null), (a, 'Note', 'Meets minimum qualifications. Rated 4 of 5. Strong bilingual instruction.', false, '2026-11-12 11:00-06', hrspec),
    (a, 'Status', 'Manager review', false, '2026-11-16 09:30-06', hrspec), (a, 'Status', 'Status: Under review.', true, '2026-11-16 09:30-06', hrspec);
  insert into application_references (application, name, title, organization, relationship, email, supervisor) values
    (a, 'Robert Chen', 'Assistant principal', 'Westfield Junior High', 'Appraiser', 'rchen@example.com', true),
    (a, 'Maria Vela', 'Teacher', 'Westfield Junior High', 'Team lead', 'mvela@example.com', false),
    (a, 'Dr. Paul Grant', 'Professor', 'Texas State University', 'Advisor', 'pgrant@example.com', false);

  insert into applications (app_no, posting, snapshot, answers, files, status, meets_minimum, rating, assigned_to, submitted_at, updated_at)
  values ('A-2026-00004', j1, '{"full_name":"Jamal Washington (synthetic)","email":"jwashington@example.com","phone":"(555) 010-6604","city":"Pearland","state":"TX","headline":"Algebra and AP Calculus teacher","years_experience":9,"certifications":"Mathematics 7-12","education":[{"school":"Prairie View A&M University","degree":"M.Ed.","field":"Curriculum and Instruction","year":"2019"}],"experience":[{"employer":"Southside ISD","title":"Math teacher and coach","from":"2017-08","to":""}]}',
    '{"cert":"Yes","years":"4 to 10","why":"I want to build an Algebra program that feeds AP."}', '[{"kind":"Resume","name":"Washington_resume.pdf","path":"demo/washington-resume.pdf"},{"kind":"Letter of intent","name":"Washington_letter.pdf","path":"demo/washington-letter.pdf"}]', 'Interview', true, 5, renee, '2026-11-04 19:22-06', '2026-11-18 15:00-06') returning id into a;
  insert into application_affidavits (application, answers, any_yes, signed_name, signed_at, reviewed_by, reviewed_at) values (a, aff_no, false, 'Jamal Washington (synthetic)', '2026-11-04 19:22-06', hrspec, '2026-11-06 10:00-06');
  insert into interviews (application, starts_at, minutes, mode, location, panel, questions, status, created_by) values
    (a, '2026-12-03 15:30-06', 45, 'In person', 'Founders High, main office conference room', array[renee, teacher], guide, 'Scheduled', renee);
  insert into application_events (application, kind, body, visible_to_candidate, entered_at, entered_by) values
    (a, 'Status', 'Application received.', true, '2026-11-04 19:22-06', null), (a, 'Status', 'Manager review', false, '2026-11-06 10:00-06', hrspec),
    (a, 'Interview', 'Interview scheduled: Thursday, December 3 at 3:30 PM, in person, Founders High, main office conference room.', true, '2026-11-18 15:00-06', renee);
  insert into application_references (application, name, title, organization, relationship, email, phone, supervisor, status, requested_at) values
    (a, 'Denise Hall', 'Principal', 'Southside High School', 'Principal', 'dhall@example.com', null, true, 'Requested', '2026-11-18 15:05-06'),
    (a, 'Coach Ray Ortiz', 'Athletic coordinator', 'Southside ISD', 'Supervisor for coaching', null, '(555) 010-9012', true, 'Not requested', null),
    (a, 'Tina Morales', 'Instructional coach', 'Southside ISD', 'Coach', 'tmorales@example.com', null, false, 'Not requested', null);

  insert into applications (app_no, posting, snapshot, answers, files, letter, status, meets_minimum, rating, assigned_to, submitted_at, updated_at)
  values ('A-2026-00005', j1, '{"full_name":"Hannah Brooks (synthetic)","email":"hbrooks@example.com","phone":"(555) 010-1187","city":"Cedar Springs","state":"TX","headline":"Math teacher, 5 years, former Founders student teacher","years_experience":5,"certifications":"Mathematics 7-12","education":[{"school":"Sam Houston State University","degree":"B.S.","field":"Mathematics","year":"2021"}],"experience":[{"employer":"Lakeside ISD","title":"Algebra I and Geometry teacher","from":"2021-08","to":""}]}',
    '{"cert":"Yes","years":"4 to 10","why":"I did my student teaching here and want to come home."}', '[{"kind":"Resume","name":"Brooks_resume.pdf","path":"demo/brooks-resume.pdf"},{"kind":"Letter of intent","name":"Brooks_letter.pdf","path":"demo/brooks-letter.pdf"}]', null, 'Recommended', true, 5, renee, '2026-11-03 07:48-06', '2026-11-20 16:10-06') returning id into a;
  insert into application_affidavits (application, answers, any_yes, signed_name, signed_at, reviewed_by, reviewed_at) values (a, aff_no, false, 'Hannah Brooks (synthetic)', '2026-11-03 07:48-06', hrspec, '2026-11-04 09:00-06');
  insert into interviews (application, starts_at, minutes, mode, location, panel, questions, status, created_by) values
    (a, '2026-11-13 10:00-06', 45, 'In person', 'Founders High, main office conference room', array[renee, teacher], guide, 'Completed', renee) returning id into iv;
  insert into interview_scores (interview, panelist, scores, total, recommendation, comments, submitted_at) values
    (iv, renee, '{"0":5,"1":4,"2":5,"3":4,"4":5}', 4.6, 'Strongly recommend', 'Clear, warm and data-driven. Knows our students.', '2026-11-13 11:00-06'),
    (iv, teacher, '{"0":4,"1":5,"2":4,"3":5,"4":4}', 4.4, 'Recommend', 'Great reteach strategies. Would be a strong PLC member.', '2026-11-13 11:10-06');
  insert into application_events (application, kind, body, visible_to_candidate, entered_at, entered_by) values
    (a, 'Status', 'Application received.', true, '2026-11-03 07:48-06', null), (a, 'Status', 'Manager review', false, '2026-11-04 09:00-06', hrspec),
    (a, 'Interview', 'Interview scheduled: Friday, November 13 at 10:00 AM, in person, Founders High, main office conference room.', true, '2026-11-06 12:00-06', renee),
    (a, 'Reference', 'Three references received.', false, '2026-11-19 13:00-06', renee), (a, 'Status', 'Recommended: the panel''s top choice.', false, '2026-11-20 16:10-06', renee);
  insert into application_references (application, name, title, organization, relationship, email, supervisor, status, requested_at, received_at, rating, responses, notes, checked_by) values
    (a, 'Carla Nguyen', 'Principal', 'Lakeside High School', 'Principal', 'cnguyen@example.com', true, 'Received', '2026-11-14 09:00-06', '2026-11-16 18:20-06', 5,
      '{"relationship":"Her principal for five years","strengths":"Relationships with students; clear explanations","growth":"Saying no to extra duties","students":"Patient and consistent; families trust her","rehire":"Yes","misconduct":"No","rating":"5 Outstanding"}', null, null),
    (a, 'Owen Price', 'Math department chair', 'Lakeside High School', 'Department chair', 'oprice@example.com', false, 'Received', '2026-11-14 09:00-06', '2026-11-17 07:45-06', 5,
      '{"relationship":"Department chair, four years","strengths":"Uses data well; shares materials","growth":"Wants to lead the PLC","students":"Strong","rehire":"Yes","misconduct":"No","rating":"5 Outstanding"}', null, null),
    (a, 'Dr. Lisa Ward', 'Professor', 'Sam Houston State University', 'Student teaching supervisor', 'lward@example.com', false, 'Received', '2026-11-14 09:00-06', '2026-11-19 12:30-06', 4,
      '{"by_phone":true,"misconduct":"No"}', 'Phone call. Remembers her as one of the strongest student teachers in her cohort.', renee);

  insert into applications (app_no, posting, snapshot, answers, files, status, meets_minimum, decision_note, submitted_at, updated_at)
  values ('A-2026-00006', j1, '{"full_name":"Trevor Ames (synthetic)","email":"tames@example.com","phone":"(555) 010-5550","city":"Austin","state":"TX","headline":"Recent graduate","years_experience":0,"certifications":"None yet","education":[{"school":"Austin Community College","degree":"A.A.","field":"General studies","year":"2026"}],"experience":[]}',
    '{"cert":"No","years":"None (new teacher)"}', '[{"kind":"Resume","name":"Ames_resume.pdf","path":"demo/ames-resume.pdf"},{"kind":"Letter of intent","name":"Ames_letter.pdf","path":"demo/ames-letter.pdf"}]', 'Not selected', false, 'No bachelor''s degree or certificate yet.', '2026-11-05 22:10-06', '2026-11-06 10:00-06') returning id into a;
  update applications set knockout = true where id = a;
  insert into application_affidavits (application, answers, any_yes, signed_name, signed_at, reviewed_by, reviewed_at) values (a, aff_no, false, 'Trevor Ames (synthetic)', '2026-11-05 22:10-06', hrspec, '2026-11-06 10:00-06');
  insert into application_events (application, kind, body, visible_to_candidate, entered_at, entered_by) values
    (a, 'Status', 'Application received. A screening answer didn''t meet the posted requirement; HR will review it.', true, '2026-11-05 22:10-06', null),
    (a, 'Status', 'Not selected: No bachelor''s degree or certificate yet.', false, '2026-11-06 10:00-06', hrspec), (a, 'Status', 'Status: Not selected.', true, '2026-11-06 10:00-06', hrspec);

  -- Grade 5 and substitutes
  insert into applications (app_no, posting, snapshot, answers, files, status, submitted_at, updated_at)
  values ('A-2026-00007', j2, '{"full_name":"Grace Okafor (synthetic)","email":"gokafor@example.com","phone":"(555) 010-8123","city":"Cedar Springs","state":"TX","headline":"4th grade teacher, 2 years","years_experience":2,"certifications":"Core Subjects EC-6; Science of Teaching Reading"}',
    '{"cert":"Yes","years":"1 to 3"}', '[{"kind":"Resume","name":"Okafor_resume.pdf","path":"demo/okafor-resume.pdf"}]', 'Submitted', '2026-11-18 20:31-06', '2026-11-18 20:31-06') returning id into a;
  insert into application_affidavits (application, answers, any_yes, signed_name, signed_at) values (a, aff_no, false, 'Grace Okafor (synthetic)', '2026-11-18 20:31-06');
  insert into application_events (application, kind, body, visible_to_candidate, entered_at) values (a, 'Status', 'Application received.', true, '2026-11-18 20:31-06');
  insert into application_references (application, name, title, organization, relationship, email, supervisor) values
    (a, 'Nina Patel', 'Principal', 'Oak Hollow Elementary', 'Principal', 'npatel@example.com', true), (a, 'Sam Reyes', 'Teacher', 'Oak Hollow Elementary', 'Grade-level lead', 'sreyes@example.com', false),
    (a, 'Beth Young', 'Mentor teacher', 'Oak Hollow Elementary', 'Mentor', 'byoung@example.com', false);

  insert into applications (app_no, posting, snapshot, answers, files, status, meets_minimum, submitted_at, updated_at)
  values ('A-2026-00008', j6, '{"full_name":"Ruth Castellanos (synthetic)","email":"rcastellanos@example.com","phone":"(555) 010-2468","city":"Cedar Springs","state":"TX","headline":"Retired teacher, 28 years","years_experience":28,"certifications":"Generalist EC-6 (lifetime)"}',
    '{"days":"Monday through Thursday"}', '[{"kind":"Resume","name":"Castellanos_resume.pdf","path":"demo/castellanos-resume.pdf"},{"kind":"Transcript","name":"Castellanos_transcript.pdf","path":"demo/castellanos-transcript.pdf"}]', 'HR screening', true, '2026-11-11 10:15-06', '2026-11-12 09:00-06') returning id into a;
  insert into application_affidavits (application, answers, any_yes, signed_name, signed_at, reviewed_by, reviewed_at) values (a, aff_no, false, 'Ruth Castellanos (synthetic)', '2026-11-11 10:15-06', hrspec, '2026-11-12 09:00-06');
  insert into application_events (application, kind, body, visible_to_candidate, entered_at) values (a, 'Status', 'Application received.', true, '2026-11-11 10:15-06');
  insert into application_references (application, name, organization, relationship, phone, supervisor) values
    (a, 'Frank Dillon', 'Demo ISD (retired principal)', 'Former principal', '(555) 010-1111', true), (a, 'Joy Adams', 'Cedar Springs Library', 'Volunteer coordinator', '(555) 010-2222', false),
    (a, 'Ben Torres', 'Neighbor', 'Personal', '(555) 010-3333', false);
end $$;
