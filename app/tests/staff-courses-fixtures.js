// Recorded from the demo district through the server's own functions (0409): a teacher's answers, then an HR Specialist's.
export const STAFF_COURSES = {
 "my_staff_courses": {
  "allowed": true,
  "courses": [
   {
    "id": "dc000000-0000-0000-0000-000000000001",
    "due": "2027-03-01",
    "done": 0,
    "about": "How to move boxes, chairs and yourself without getting hurt.",
    "steps": 6,
    "title": "Lifting and ladders",
    "status": "Not started",
    "minutes": 8,
    "required": true,
    "due_status": "To do",
    "finished_on": null
   },
   {
    "id": "dc000000-0000-0000-0000-000000000002",
    "due": null,
    "done": 0,
    "about": "Where to find your pay, your leave and help.",
    "steps": 3,
    "title": "Your first week",
    "status": "Not started",
    "minutes": 5,
    "required": false,
    "due_status": null,
    "finished_on": null
   }
  ]
 },
 "staff_course": {
  "id": "dc000000-0000-0000-0000-000000000001",
  "about": "How to move boxes, chairs and yourself without getting hurt.",
  "score": null,
  "steps": [
   {
    "id": "dc100000-0000-0000-0000-000000000001",
    "body": "Look at the load and the path first.\n\n- Is it heavier than you can hold close to your body? Get a cart or a second person.\n- Is the way clear, with the door already open?\n- Can it be two trips?",
    "kind": "read",
    "title": "Before you lift"
   },
   {
    "id": "dc100000-0000-0000-0000-000000000002",
    "kind": "check",
    "title": "A box of paper is on the floor. What comes first?",
    "choices": [
     "Bend at the waist and pull",
     "Look at the path and test the weight",
     "Lift it quickly so it is over with"
    ]
   },
   {
    "id": "dc100000-0000-0000-0000-000000000003",
    "kind": "check",
    "title": "Where should the load be while you carry it?",
    "choices": [
     "Close to your body",
     "At arm's length",
     "Above your shoulders"
    ]
   },
   {
    "id": "dc100000-0000-0000-0000-000000000004",
    "body": "Use a ladder or a step stool to hang something on a wall. A rolling chair is never a ladder.\n\nKeep both feet and one hand on the ladder, and climb down to move it.",
    "kind": "read",
    "title": "Ladders, not chairs"
   },
   {
    "id": "dc100000-0000-0000-0000-000000000005",
    "kind": "check",
    "title": "You need to hang a poster and the step stool is in another room. What do you do?",
    "choices": [
     "Stand on a desk",
     "Stand on a rolling chair while someone holds it",
     "Go get the step stool"
    ]
   },
   {
    "id": "dc100000-0000-0000-0000-000000000006",
    "kind": "check",
    "title": "You feel a sharp pain while lifting. What now?",
    "choices": [
     "Finish the job, then rest",
     "Stop, and tell your supervisor the same day",
     "Wait a week to see if it goes away"
    ]
   }
  ],
  "title": "Lifting and ladders",
  "passed": null,
  "allowed": true,
  "minutes": 8,
  "started": false,
  "finished": false,
  "pass_mark": 75,
  "finished_at": null
 },
 "staff_courses_overview": {
  "allowed": true,
  "courses": [
   {
    "id": "dc000000-0000-0000-0000-000000000001",
    "about": "How to move boxes, chairs and yourself without getting hurt.",
    "pages": 2,
    "title": "Lifting and ladders",
    "status": "Open",
    "taking": 1,
    "minutes": 8,
    "finished": 12,
    "pass_mark": 75,
    "questions": 4,
    "requirement": "Lifting and ladders"
   },
   {
    "id": "dc000000-0000-0000-0000-000000000003",
    "about": "For crews outside from May to September.",
    "pages": 1,
    "title": "Working in the heat",
    "status": "Draft",
    "taking": 0,
    "minutes": 10,
    "finished": 0,
    "pass_mark": 80,
    "questions": 0,
    "requirement": null
   },
   {
    "id": "dc000000-0000-0000-0000-000000000002",
    "about": "Where to find your pay, your leave and help.",
    "pages": 2,
    "title": "Your first week",
    "status": "Open",
    "taking": 0,
    "minutes": 5,
    "finished": 0,
    "pass_mark": 0,
    "questions": 1,
    "requirement": null
   }
  ],
  "can_edit": true,
  "requirements": [
   {
    "id": "BBP",
    "name": "Bloodborne pathogens"
   },
   {
    "id": "CHILD-ABUSE",
    "name": "Child abuse, trafficking and maltreatment prevention"
   },
   {
    "id": "CYBER",
    "name": "Cybersecurity awareness"
   },
   {
    "id": "DYSLEXIA",
    "name": "Dyslexia and related disorders"
   },
   {
    "id": "LIFTING",
    "name": "Lifting and ladders"
   },
   {
    "id": "SUICIDE",
    "name": "Suicide prevention"
   },
   {
    "id": "TITLE-IX",
    "name": "Title IX: sexual harassment"
   }
  ]
 },
 "staff_course_edit": {
  "id": "dc000000-0000-0000-0000-000000000001",
  "about": "How to move boxes, chairs and yourself without getting hurt.",
  "steps": [
   {
    "id": "dc100000-0000-0000-0000-000000000001",
    "body": "Look at the load and the path first.\n\n- Is it heavier than you can hold close to your body? Get a cart or a second person.\n- Is the way clear, with the door already open?\n- Can it be two trips?",
    "kind": "read",
    "title": "Before you lift"
   },
   {
    "id": "dc100000-0000-0000-0000-000000000002",
    "why": "A quick look tells you whether you need a cart.",
    "kind": "check",
    "title": "A box of paper is on the floor. What comes first?",
    "answer": 2,
    "choices": [
     "Bend at the waist and pull",
     "Look at the path and test the weight",
     "Lift it quickly so it is over with"
    ]
   },
   {
    "id": "dc100000-0000-0000-0000-000000000003",
    "why": "The closer it is, the less your back has to hold.",
    "kind": "check",
    "title": "Where should the load be while you carry it?",
    "answer": 1,
    "choices": [
     "Close to your body",
     "At arm's length",
     "Above your shoulders"
    ]
   },
   {
    "id": "dc100000-0000-0000-0000-000000000004",
    "body": "Use a ladder or a step stool to hang something on a wall. A rolling chair is never a ladder.\n\nKeep both feet and one hand on the ladder, and climb down to move it.",
    "kind": "read",
    "title": "Ladders, not chairs"
   },
   {
    "id": "dc100000-0000-0000-0000-000000000005",
    "why": "It takes two minutes, and a fall can take months.",
    "kind": "check",
    "title": "You need to hang a poster and the step stool is in another room. What do you do?",
    "answer": 3,
    "choices": [
     "Stand on a desk",
     "Stand on a rolling chair while someone holds it",
     "Go get the step stool"
    ]
   },
   {
    "id": "dc100000-0000-0000-0000-000000000006",
    "why": "Telling someone the same day gets you help sooner.",
    "kind": "check",
    "title": "You feel a sharp pain while lifting. What now?",
    "answer": 2,
    "choices": [
     "Finish the job, then rest",
     "Stop, and tell your supervisor the same day",
     "Wait a week to see if it goes away"
    ]
   }
  ],
  "title": "Lifting and ladders",
  "status": "Open",
  "allowed": true,
  "minutes": 8,
  "pass_mark": 75,
  "updated_at": "2026-12-23T10:28:03.008639+00:00",
  "requirement": "LIFTING"
 },
 "staff_course_people": {
  "title": "Lifting and ladders",
  "total": 14,
  "people": [
   {
    "on": "2026-12-22T10:28:03.008639+00:00",
    "name": "Demo HR Chief",
    "score": null,
    "title": "Chief Human Resources Officer",
    "tries": 1,
    "person": "d0000000-0000-0000-0000-00000000000e",
    "status": "Taking it"
   },
   {
    "on": "2026-12-07T10:37:03.008639+00:00",
    "name": "Demo HVAC Technician",
    "score": 50,
    "title": "HVAC Technician",
    "tries": 1,
    "person": "d0000000-0000-0000-0000-000000000009",
    "status": "Below the pass mark"
   },
   {
    "on": "2026-12-09T10:37:03.008639+00:00",
    "name": "Demo AP Clerk",
    "score": 100,
    "title": "AP Clerk",
    "tries": 1,
    "person": "d0000000-0000-0000-0000-00000000000a",
    "status": "Finished"
   },
   {
    "on": "2026-11-27T10:37:03.008639+00:00",
    "name": "Demo AP Manager",
    "score": 100,
    "title": "Accounts Payable Manager",
    "tries": 1,
    "person": "d0000000-0000-0000-0000-000000000004",
    "status": "Finished"
   },
   {
    "on": "2026-12-11T10:37:03.008639+00:00",
    "name": "Demo Buyer",
    "score": 100,
    "title": "Buyer",
    "tries": 1,
    "person": "d0000000-0000-0000-0000-00000000000b",
    "status": "Finished"
   },
   {
    "on": "2026-12-05T10:37:03.008639+00:00",
    "name": "Demo Construction Director",
    "score": 100,
    "title": "Director of Construction",
    "tries": 1,
    "person": "d0000000-0000-0000-0000-000000000008",
    "status": "Finished"
   }
  ],
  "allowed": true
 }
};
