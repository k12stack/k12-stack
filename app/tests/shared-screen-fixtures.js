// Recorded by scripts/shared-screen-fixtures.mjs from the demo district. Do not edit by hand.
export const SCREENS = {
 "business_office/Benefit deductions": {
  "ref": null,
  "intro": "Deductions for benefits start, change and end by themselves when Human Resources accepts what someone chose.",
  "stack": "business_office",
  "tiles": [
   {
    "tone": "warn",
    "label": "To settle",
    "value": "3"
   },
   {
    "label": "People with benefits",
    "value": "17"
   },
   {
    "label": "From employees' pay, a month",
    "value": "$5,545"
   },
   {
    "label": "The district's part, a month",
    "value": "$6,575"
   }
  ],
  "screen": "Benefit deductions",
  "allowed": true,
  "private": true,
  "sections": [
   {
    "rows": [
     {
      "id": 57,
      "title": "Omar Haddad (synthetic)",
      "value": "$3.70",
      "detail": "VISION: 1 check paid since Dec 15, 2026 took too little. Enter an adjustment for the rest.",
      "actions": [
       {
        "id": "done",
        "args": {
         "p_id": 57
        },
        "call": "settle_benefit_note",
        "done": "Settled.",
        "label": "Settle it",
        "fields": [],
        "confirm": "Is the adjustment entered, or is there nothing to correct?"
       }
      ]
     },
     {
      "id": 58,
      "title": "Dana Whitfield (synthetic)",
      "value": "$95.00",
      "detail": "HEALTH starts Feb 1, 2025. They have no pay group yet.",
      "actions": [
       {
        "id": "done",
        "args": {
         "p_id": 58
        },
        "call": "settle_benefit_note",
        "done": "Settled. The deductions are in place.",
        "label": "Settle it",
        "fields": []
       }
      ]
     },
     {
      "id": 59,
      "title": "Dana Whitfield (synthetic)",
      "value": "$375.00",
      "detail": "HEALTH_D starts Feb 1, 2025. They have no pay group yet.",
      "actions": [
       {
        "id": "done",
        "args": {
         "p_id": 59
        },
        "call": "settle_benefit_note",
        "done": "Settled. The deductions are in place.",
        "label": "Settle it",
        "fields": []
       }
      ]
     }
    ],
    "empty": "Nothing to settle. Every accepted choice is in the deductions.",
    "title": "To settle by hand"
   },
   {
    "rows": [
     {
      "id": "HEALTH_D",
      "title": "Health plan, the district's part",
      "value": "$6,575 a month",
      "detail": "HEALTH_D · 17 people · the district pays it"
     },
     {
      "id": "HEALTH",
      "title": "Health plan",
      "value": "$4,575 a month",
      "detail": "HEALTH · 17 people"
     },
     {
      "id": "HSA",
      "title": "Health savings account",
      "value": "$600 a month",
      "detail": "HSA · 5 people"
     },
     {
      "id": "DENTAL",
      "title": "Dental plan",
      "value": "$319 a month",
      "detail": "DENTAL · 13 people"
     },
     {
      "id": "VISION",
      "title": "Vision plan",
      "value": "$52 a month",
      "detail": "VISION · 7 people"
     }
    ],
    "empty": "No benefit deductions are running today.",
    "title": "By deduction code"
   }
  ]
 },
 "business_office/Cash flow": {
  "ref": null,
  "note": null,
  "pick": null,
  "chart": {
   "x": [
    "Jul",
    "Aug",
    "Sep",
    "Oct",
    "Nov",
    "Dec",
    "Jan",
    "Feb",
    "Mar",
    "Apr",
    "May",
    "Jun"
   ],
   "kind": "line",
   "unit": "money",
   "title": "Cash at the end of each month",
   "series": [
    {
     "name": "Cash",
     "values": [
      6593800,
      5876200,
      5355100,
      4549600,
      3809700,
      3483496.35,
      7367740.11,
      11543047.89,
      11005434,
      10266627.59,
      9529427.63,
      8824437.09
     ]
    }
   ]
  },
  "intro": "FY 2027, from Steady (demo).",
  "stack": "business_office",
  "tiles": [
   {
    "tone": "ok",
    "label": "Lowest month",
    "value": "December",
    "detail": "$3.48 million at the end of the month"
   },
   {
    "label": "Cash after the last month entered",
    "value": "$3.81 million",
    "detail": "November"
   },
   {
    "tone": "warn",
    "label": "Cash at the end of the year",
    "value": "$8.82 million",
    "detail": "$8.9 million when it started"
   }
  ],
  "screen": "Cash flow",
  "actions": [
   {
    "id": "month",
    "args": {},
    "call": "save_cash_month",
    "done": "Saved.",
    "label": "Enter a month that is over",
    "style": "primary",
    "fields": [
     {
      "arg": "p_month",
      "kind": "date",
      "name": "p_month",
      "label": "Any day in the month",
      "required": true
     },
     {
      "arg": "p_line",
      "kind": "choice",
      "name": "p_line",
      "label": "What",
      "options": [
       {
        "label": "Property taxes",
        "value": "property"
       },
       {
        "label": "State aid",
        "value": "state"
       },
       {
        "label": "Federal money",
        "value": "federal"
       },
       {
        "label": "Other money in",
        "value": "local"
       },
       {
        "label": "One-time money in",
        "value": "once_in"
       },
       {
        "label": "Payroll and benefits",
        "value": "payroll"
       },
       {
        "label": "Bills and contracts",
        "value": "bills"
       },
       {
        "label": "Debt payments",
        "value": "debt"
       },
       {
        "label": "Other money out",
        "value": "other"
       },
       {
        "label": "One-time spending",
        "value": "once_out"
       }
      ],
      "required": true
     },
     {
      "as": "number",
      "arg": "p_amount",
      "kind": "number",
      "name": "p_amount",
      "label": "Amount",
      "required": true
     },
     {
      "arg": "p_source",
      "kind": "text",
      "name": "p_source",
      "label": "Where it is from",
      "required": false
     }
    ]
   },
   {
    "id": "date",
    "args": {},
    "call": "save_cash_date",
    "done": "Saved.",
    "intro": "Once a kind of money has dated amounts, those dates stand for that kind for the whole year. Enter all of them.",
    "label": "Enter a dated amount",
    "fields": [
     {
      "arg": "p_on",
      "kind": "date",
      "name": "p_on",
      "label": "Date",
      "required": true
     },
     {
      "arg": "p_line",
      "kind": "choice",
      "name": "p_line",
      "label": "What kind",
      "options": [
       {
        "label": "Property taxes",
        "value": "property"
       },
       {
        "label": "State aid",
        "value": "state"
       },
       {
        "label": "Federal money",
        "value": "federal"
       },
       {
        "label": "Other money in",
        "value": "local"
       },
       {
        "label": "One-time money in",
        "value": "once_in"
       },
       {
        "label": "Payroll and benefits",
        "value": "payroll"
       },
       {
        "label": "Bills and contracts",
        "value": "bills"
       },
       {
        "label": "Debt payments",
        "value": "debt"
       },
       {
        "label": "Other money out",
        "value": "other"
       },
       {
        "label": "One-time spending",
        "value": "once_out"
       }
      ],
      "required": true
     },
     {
      "arg": "p_what",
      "help": "Like the October state payment.",
      "kind": "text",
      "name": "p_what",
      "label": "What it is",
      "required": true
     },
     {
      "as": "number",
      "arg": "p_amount",
      "kind": "number",
      "name": "p_amount",
      "label": "Amount",
      "required": true
     },
     {
      "arg": "p_source",
      "kind": "text",
      "name": "p_source",
      "label": "Where it is from",
      "required": true
     }
    ]
   },
   {
    "id": "setup",
    "args": {},
    "call": "set_cash_year",
    "done": "Saved.",
    "label": "Change the start of the year",
    "fields": [
     {
      "as": "int",
      "arg": "p_year",
      "help": "The year it ends.",
      "kind": "number",
      "name": "p_year",
      "label": "Fiscal year",
      "value": "2027",
      "required": true
     },
     {
      "arg": "p_plan",
      "kind": "choice",
      "name": "p_plan",
      "label": "Forecast the totals come from",
      "value": "FP-1",
      "options": [
       {
        "label": "Steady (demo)",
        "value": "FP-1"
       },
       {
        "label": "3 percent every year (demo)",
        "value": "FP-2"
       }
      ],
      "required": true
     },
     {
      "as": "number",
      "arg": "p_opening",
      "kind": "number",
      "name": "p_opening",
      "label": "Cash on the first day",
      "value": "8900000.00",
      "required": true
     },
     {
      "arg": "p_source",
      "kind": "text",
      "name": "p_source",
      "label": "Where the figure is from",
      "value": "July 1 bank reconciliation (made up)",
      "required": true
     }
    ]
   }
  ],
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "2026-07-01",
      "tone": "",
      "facts": [
       [
        "Property taxes",
        "$63,400, happened"
       ],
       [
        "State aid",
        "$294,200, happened"
       ],
       [
        "Federal money",
        "$17,000, happened"
       ],
       [
        "Other money in",
        "$55,700, happened"
       ],
       [
        "Payroll and benefits",
        "$2.11 million, happened"
       ],
       [
        "Bills and contracts",
        "$627,600, happened"
       ]
      ],
      "title": "July 2026",
      "value": "$6.59 million",
      "detail": "$430,300 in, $2.74 million out",
      "status": "Happened"
     },
     {
      "id": "2026-08-01",
      "tone": "",
      "facts": [
       [
        "Property taxes",
        "$49,500, happened"
       ],
       [
        "State aid",
        "$1.94 million, happened"
       ],
       [
        "Federal money",
        "$27,300, happened"
       ],
       [
        "Other money in",
        "$70,900, happened"
       ],
       [
        "Payroll and benefits",
        "$2.15 million, happened"
       ],
       [
        "Bills and contracts",
        "$658,300, happened"
       ]
      ],
      "title": "August 2026",
      "value": "$5.88 million",
      "detail": "$2.09 million in, $2.8 million out",
      "status": "Happened"
     },
     {
      "id": "2026-09-01",
      "tone": "",
      "facts": [
       [
        "Property taxes",
        "$48,000, happened"
       ],
       [
        "State aid",
        "$2.04 million, happened"
       ],
       [
        "Federal money",
        "$36,800, happened"
       ],
       [
        "Other money in",
        "$70,100, happened"
       ],
       [
        "Payroll and benefits",
        "$2.24 million, happened"
       ],
       [
        "Bills and contracts",
        "$479,000, happened"
       ]
      ],
      "title": "September 2026",
      "value": "$5.36 million",
      "detail": "$2.19 million in, $2.72 million out",
      "status": "Happened"
     },
     {
      "id": "2026-10-01",
      "tone": "",
      "facts": [
       [
        "Property taxes",
        "$62,100, happened"
       ],
       [
        "State aid",
        "$1.71 million, happened"
       ],
       [
        "Federal money",
        "$40,100, happened"
       ],
       [
        "Other money in",
        "$71,600, happened"
       ],
       [
        "Payroll and benefits",
        "$2.24 million, happened"
       ],
       [
        "Bills and contracts",
        "$456,400, happened"
       ]
      ],
      "title": "October 2026",
      "value": "$4.55 million",
      "detail": "$1.89 million in, $2.69 million out",
      "status": "Happened"
     },
     {
      "id": "2026-11-01",
      "tone": "",
      "facts": [
       [
        "Property taxes",
        "$404,000, happened"
       ],
       [
        "State aid",
        "$1.31 million, happened"
       ],
       [
        "Federal money",
        "$38,500, happened"
       ],
       [
        "Other money in",
        "$65,600, happened"
       ],
       [
        "Payroll and benefits",
        "$2.17 million, happened"
       ],
       [
        "Bills and contracts",
        "$387,900, happened"
       ]
      ],
      "title": "November 2026",
      "value": "$3.81 million",
      "detail": "$1.82 million in, $2.56 million out",
      "status": "Happened"
     },
     {
      "id": "2026-12-01",
      "tone": "warn",
      "facts": [
       [
        "Property taxes",
        "$1.27 million"
       ],
       [
        "State aid",
        "$865,200"
       ],
       [
        "Federal money",
        "$39,733"
       ],
       [
        "Other money in",
        "$56,233"
       ],
       [
        "Payroll and benefits",
        "$2.17 million"
       ],
       [
        "Bills and contracts",
        "$384,042"
       ]
      ],
      "title": "December 2026",
      "value": "$3.48 million",
      "detail": "$2.23 million in, $2.55 million out",
      "status": "Lowest month"
     },
     {
      "id": "2027-01-01",
      "tone": "",
      "facts": [
       [
        "Property taxes",
        "$6.02 million"
       ],
       [
        "State aid",
        "$288,400"
       ],
       [
        "Federal money",
        "$39,733"
       ],
       [
        "Other money in",
        "$64,307"
       ],
       [
        "Payroll and benefits",
        "$2.15 million"
       ],
       [
        "Bills and contracts",
        "$384,042"
       ]
      ],
      "title": "January 2027",
      "value": "$7.37 million",
      "detail": "$6.41 million in, $2.53 million out"
     },
     {
      "id": "2027-02-01",
      "tone": "",
      "facts": [
       [
        "Property taxes",
        "$6.34 million"
       ],
       [
        "State aid",
        "$288,400"
       ],
       [
        "Federal money",
        "$39,733"
       ],
       [
        "Other money in",
        "$64,307"
       ],
       [
        "Payroll and benefits",
        "$2.17 million"
       ],
       [
        "Bills and contracts",
        "$384,042"
       ]
      ],
      "title": "February 2027",
      "value": "$11.54 million",
      "detail": "$6.73 million in, $2.55 million out"
     },
     {
      "id": "2027-03-01",
      "tone": "",
      "facts": [
       [
        "Property taxes",
        "$950,689"
       ],
       [
        "State aid",
        "$1.01 million"
       ],
       [
        "Federal money",
        "$39,733"
       ],
       [
        "Other money in",
        "$72,310"
       ],
       [
        "Payroll and benefits",
        "$2.17 million"
       ],
       [
        "Bills and contracts",
        "$438,867"
       ]
      ],
      "title": "March 2027",
      "value": "$11.01 million",
      "detail": "$2.07 million in, $2.61 million out"
     },
     {
      "id": "2027-04-01",
      "tone": "",
      "facts": [
       [
        "Property taxes",
        "$316,897"
       ],
       [
        "State aid",
        "$1.44 million"
       ],
       [
        "Federal money",
        "$39,733"
       ],
       [
        "Other money in",
        "$72,310"
       ],
       [
        "Payroll and benefits",
        "$2.17 million"
       ],
       [
        "Bills and contracts",
        "$438,867"
       ]
      ],
      "title": "April 2027",
      "value": "$10.27 million",
      "detail": "$1.87 million in, $2.61 million out"
     },
     {
      "id": "2027-05-01",
      "tone": "",
      "facts": [
       [
        "Property taxes",
        "$174,303"
       ],
       [
        "State aid",
        "$1.59 million"
       ],
       [
        "Federal money",
        "$39,733"
       ],
       [
        "Other money in",
        "$72,310"
       ],
       [
        "Payroll and benefits",
        "$2.17 million"
       ],
       [
        "Bills and contracts",
        "$438,867"
       ]
      ],
      "title": "May 2027",
      "value": "$9.53 million",
      "detail": "$1.87 million in, $2.61 million out"
     },
     {
      "id": "2027-06-01",
      "tone": "",
      "facts": [
       [
        "Property taxes",
        "$158,414"
       ],
       [
        "State aid",
        "$1.59 million"
       ],
       [
        "Federal money",
        "$44,170"
       ],
       [
        "Other money in",
        "$64,307"
       ],
       [
        "Payroll and benefits",
        "$2.12 million"
       ],
       [
        "Bills and contracts",
        "$438,867"
       ]
      ],
      "title": "June 2027",
      "value": "$8.82 million",
      "detail": "$1.85 million in, $2.56 million out"
     }
    ],
    "table": {
     "cols": [
      "Month",
      "Property taxes",
      "State aid",
      "Federal money",
      "Other money in",
      "One-time money in",
      "Payroll and benefits",
      "Bills and contracts",
      "Debt payments",
      "Other money out",
      "One-time spending",
      "Cash at the end"
     ],
     "rows": [
      [
       "Jul 2026 *",
       "$63,400",
       "$294,200",
       "$17,000",
       "$55,700",
       "",
       "$2.11 million",
       "$627,600",
       "",
       "",
       "",
       "$6.59 million"
      ],
      [
       "Aug 2026 *",
       "$49,500",
       "$1.94 million",
       "$27,300",
       "$70,900",
       "",
       "$2.15 million",
       "$658,300",
       "",
       "",
       "",
       "$5.88 million"
      ],
      [
       "Sep 2026 *",
       "$48,000",
       "$2.04 million",
       "$36,800",
       "$70,100",
       "",
       "$2.24 million",
       "$479,000",
       "",
       "",
       "",
       "$5.36 million"
      ],
      [
       "Oct 2026 *",
       "$62,100",
       "$1.71 million",
       "$40,100",
       "$71,600",
       "",
       "$2.24 million",
       "$456,400",
       "",
       "",
       "",
       "$4.55 million"
      ],
      [
       "Nov 2026 *",
       "$404,000",
       "$1.31 million",
       "$38,500",
       "$65,600",
       "",
       "$2.17 million",
       "$387,900",
       "",
       "",
       "",
       "$3.81 million"
      ],
      [
       "Dec 2026",
       "$1.27 million",
       "$865,200",
       "$39,733",
       "$56,233",
       "",
       "$2.17 million",
       "$384,042",
       "",
       "",
       "",
       "$3.48 million"
      ],
      [
       "Jan 2027",
       "$6.02 million",
       "$288,400",
       "$39,733",
       "$64,307",
       "",
       "$2.15 million",
       "$384,042",
       "",
       "",
       "",
       "$7.37 million"
      ],
      [
       "Feb 2027",
       "$6.34 million",
       "$288,400",
       "$39,733",
       "$64,307",
       "",
       "$2.17 million",
       "$384,042",
       "",
       "",
       "",
       "$11.54 million"
      ],
      [
       "Mar 2027",
       "$950,689",
       "$1.01 million",
       "$39,733",
       "$72,310",
       "",
       "$2.17 million",
       "$438,867",
       "",
       "",
       "",
       "$11.01 million"
      ],
      [
       "Apr 2027",
       "$316,897",
       "$1.44 million",
       "$39,733",
       "$72,310",
       "",
       "$2.17 million",
       "$438,867",
       "",
       "",
       "",
       "$10.27 million"
      ],
      [
       "May 2027",
       "$174,303",
       "$1.59 million",
       "$39,733",
       "$72,310",
       "",
       "$2.17 million",
       "$438,867",
       "",
       "",
       "",
       "$9.53 million"
      ],
      [
       "Jun 2027",
       "$158,414",
       "$1.59 million",
       "$44,170",
       "$64,307",
       "",
       "$2.12 million",
       "$438,867",
       "",
       "",
       "",
       "$8.82 million"
      ]
     ]
    },
    "title": "Month by month",
    "footer": "A star marks a month that is over, with what happened entered."
   },
   {
    "rows": [],
    "empty": "None entered.",
    "title": "Dated amounts"
   }
  ]
 },
 "business_office/Forecast": {
  "ref": "FP-1",
  "pick": {
   "ref": "FP-1",
   "label": "Forecast",
   "options": [
    {
     "label": "Steady (demo) (draft)",
     "value": "FP-1"
    },
    {
     "label": "3 percent every year (demo) (draft)",
     "value": "FP-2"
    }
   ]
  },
  "chart": {
   "x": [
    "FY 2026",
    "FY 2027",
    "FY 2028",
    "FY 2029",
    "FY 2030",
    "FY 2031"
   ],
   "kind": "line",
   "unit": "money",
   "title": "Money in and money out",
   "series": [
    {
     "name": "Money in",
     "values": [
      31258400,
      31509629.6,
      31923777,
      32347907.56,
      32782269.63,
      33227117.8
     ]
    },
    {
     "name": "Money out",
     "values": [
      30847100,
      31329861.61,
      31823218.23,
      32327476.36,
      32842952.93,
      33369975.47
     ]
    }
   ]
  },
  "intro": "A budget carried forward with the figures your district enters. K12 Stack supplies no rate, no tax figure and no state aid figure.",
  "stack": "business_office",
  "tiles": [
   {
    "tone": "bad",
    "label": "First gap",
    "value": "FY 2030",
    "detail": "The first year that spends more than it takes in"
   },
   {
    "label": "Left over in FY 2027",
    "value": "$179,768"
   },
   {
    "tone": "bad",
    "label": "Left over in FY 2031",
    "value": "-$142,858"
   },
   {
    "label": "Fund balance at the end",
    "value": "$9.54 million",
    "detail": "104 days of spending"
   }
  ],
  "title": "Forecast",
  "screen": "Forecast",
  "actions": [
   {
    "id": "assume",
    "args": {
     "p_plan": "FP-1"
    },
    "call": "set_forecast_assumption",
    "done": "{say}",
    "intro": "K12 Stack supplies no rate and no state aid figure. Every figure is yours, with where it came from.",
    "label": "Enter an assumption",
    "style": "primary",
    "fields": [
     {
      "arg": "p_key",
      "kind": "choice",
      "name": "p_key",
      "label": "What",
      "options": [
       {
        "label": "Students: Students",
        "value": "enrollment"
       },
       {
        "label": "Students: Attendance rate",
        "value": "attendance_rate"
       },
       {
        "label": "Students: Spending that follows each student",
        "value": "per_student"
       },
       {
        "label": "Money in: Taxable property value",
        "value": "taxable_value"
       },
       {
        "label": "Money in: Tax rate for this fund",
        "value": "tax_rate"
       },
       {
        "label": "Money in: Taxes collected",
        "value": "collection_rate"
       },
       {
        "label": "Money in: State aid",
        "value": "state_aid"
       },
       {
        "label": "Money in: Other local money, change",
        "value": "local_growth"
       },
       {
        "label": "Money in: Federal money, change",
        "value": "federal_growth"
       },
       {
        "label": "People: Raise",
        "value": "raise_percent"
       },
       {
        "label": "People: Steps on the pay schedule",
        "value": "step_percent"
       },
       {
        "label": "People: Flat raise for each full-time position",
        "value": "raise_flat"
       },
       {
        "label": "People: Full-time positions",
        "value": "staff_fte"
       },
       {
        "label": "People: Positions added or cut",
        "value": "positions_change"
       }
      ],
      "required": true
     },
     {
      "arg": "p_years",
      "kind": "choice",
      "name": "p_years",
      "label": "Year",
      "value": "all",
      "options": [
       {
        "label": "Every year",
        "value": "all"
       },
       {
        "label": "FY 2027",
        "value": "2027"
       },
       {
        "label": "FY 2028",
        "value": "2028"
       },
       {
        "label": "FY 2029",
        "value": "2029"
       },
       {
        "label": "FY 2030",
        "value": "2030"
       },
       {
        "label": "FY 2031",
        "value": "2031"
       }
      ],
      "required": true
     },
     {
      "as": "number",
      "arg": "p_value",
      "help": "Percents as 3 for 3 percent, tax rates as 0.7575. Blank holds it flat.",
      "kind": "number",
      "name": "p_value",
      "label": "Figure",
      "required": false
     },
     {
      "arg": "p_source",
      "help": "Like the certified roll, the service center's template, or the pay study.",
      "kind": "text",
      "name": "p_source",
      "label": "Where it is from",
      "required": false
     }
    ]
   },
   {
    "id": "raise",
    "args": {
     "p_plan": "FP-1"
    },
    "call": "save_forecast_raise",
    "done": "Priced.",
    "label": "Price a raise",
    "fields": [
     {
      "arg": "p_name",
      "kind": "text",
      "name": "p_name",
      "label": "Name",
      "required": true
     },
     {
      "as": "number",
      "arg": "p_percent",
      "kind": "number",
      "name": "p_percent",
      "label": "Percent",
      "required": false
     },
     {
      "as": "number",
      "arg": "p_flat",
      "kind": "number",
      "name": "p_flat",
      "label": "Flat dollars for each full-time position",
      "required": false
     },
     {
      "as": "number",
      "arg": "p_step",
      "kind": "number",
      "name": "p_step",
      "label": "Step, percent",
      "required": false
     }
    ]
   },
   {
    "id": "opening",
    "args": {
     "p_plan": "FP-1"
    },
    "call": "set_forecast_opening",
    "done": "Saved.",
    "label": "Set the fund balance",
    "fields": [
     {
      "as": "number",
      "arg": "p_amount",
      "kind": "number",
      "name": "p_amount",
      "label": "Fund balance when FY 2026 starts",
      "value": "9480000.00",
      "required": true
     },
     {
      "arg": "p_source",
      "kind": "text",
      "name": "p_source",
      "label": "Where it is from",
      "value": "FY 2025, on file",
      "required": true
     }
    ]
   },
   {
    "id": "students",
    "args": {
     "p_plan": "FP-1"
    },
    "call": "use_shared_enrollment",
    "done": "Students updated for {years} years.",
    "label": "Use the shared enrollment",
    "fields": [],
    "confirm": "Replace the students in this forecast with the middle figure Student Records shared?"
   },
   {
    "id": "new",
    "args": {},
    "call": "start_forecast",
    "done": "Started. Enter what it assumes next.",
    "label": "New forecast",
    "fields": [
     {
      "arg": "p_name",
      "help": "Like Steady growth, or 3 percent raise.",
      "kind": "text",
      "name": "p_name",
      "label": "Name",
      "required": true
     },
     {
      "arg": "p_from",
      "kind": "choice",
      "name": "p_from",
      "label": "Start from",
      "options": [
       {
        "label": "The budget for FY 2027",
        "value": "budget:2027"
       },
       {
        "label": "Working budget version BV-1, FY 2028",
        "value": "version:BV-1"
       },
       {
        "label": "What happened in FY 2024",
        "value": "year:2024"
       },
       {
        "label": "What happened in FY 2025",
        "value": "year:2025"
       },
       {
        "label": "What happened in FY 2026",
        "value": "year:2026"
       },
       {
        "label": "A copy of Steady (demo) (draft)",
        "value": "copy:FP-1"
       },
       {
        "label": "A copy of 3 percent every year (demo) (draft)",
        "value": "copy:FP-2"
       }
      ],
      "required": true
     },
     {
      "as": "int",
      "arg": "p_years",
      "kind": "number",
      "name": "p_years",
      "label": "Years ahead",
      "value": "5",
      "required": true
     },
     {
      "arg": "p_funds",
      "help": "Three-digit funds, separated by commas.",
      "kind": "text",
      "name": "p_funds",
      "label": "Funds",
      "value": "199",
      "required": true
     },
     {
      "as": "number",
      "arg": "p_opening",
      "help": "Blank uses the balance on file for the year before, if there is one.",
      "kind": "number",
      "name": "p_opening",
      "label": "Fund balance when the first year starts",
      "required": false
     }
    ]
   },
   {
    "id": "compare",
    "args": {
     "p_plan": "FP-1",
     "p_what": "compare"
    },
    "call": "mark_forecast",
    "done": "Done.",
    "label": "Take out of the comparison",
    "fields": []
   },
   {
    "id": "version",
    "args": {
     "p_plan": "FP-1"
    },
    "call": "propose_forecast_version",
    "done": "Frozen. Someone else checks it and seals it.",
    "intro": "The figures are frozen as they stand now. A second person seals the version.",
    "label": "Propose a version for the Board",
    "fields": [
     {
      "arg": "p_name",
      "help": "Like January workshop.",
      "kind": "text",
      "name": "p_name",
      "label": "Name",
      "required": true
     }
    ]
   },
   {
    "id": "away",
    "args": {
     "p_plan": "FP-1",
     "p_what": "put away"
    },
    "call": "mark_forecast",
    "done": "Put away.",
    "label": "Put it away",
    "style": "destructive",
    "fields": [],
    "confirm": "Take this forecast off the screen? Its record is kept."
   }
  ],
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "y2026",
      "tone": "ok",
      "facts": [
       [
        "Money in",
        "$31.26 million"
       ],
       [
        "Money out",
        "$30.85 million"
       ],
       [
        "Fund balance at the end",
        "$9.89 million"
       ],
       [
        "Days of spending it covers",
        "117"
       ]
      ],
      "title": "FY 2026 (start)",
      "value": "$411,300",
      "detail": "Takes in what it spends",
      "status": "Balance covers 117 days"
     },
     {
      "id": "y2027",
      "tone": "ok",
      "facts": [
       [
        "Money in",
        "$31.51 million"
       ],
       [
        "Money out",
        "$31.33 million"
       ],
       [
        "Fund balance at the end",
        "$10.07 million"
       ],
       [
        "Days of spending it covers",
        "117"
       ]
      ],
      "title": "FY 2027",
      "value": "$179,768",
      "detail": "Takes in what it spends",
      "status": "Balance covers 117 days"
     },
     {
      "id": "y2028",
      "tone": "bad",
      "facts": [
       [
        "Money in",
        "$31.92 million"
       ],
       [
        "Money out",
        "$31.82 million"
       ],
       [
        "One-time and other",
        "-$450,000"
       ],
       [
        "Fund balance at the end",
        "$9.72 million"
       ],
       [
        "Days of spending it covers",
        "112"
       ]
      ],
      "title": "FY 2028",
      "value": "-$349,441",
      "detail": "Short only because of one-time spending",
      "status": "Balance covers 112 days"
     },
     {
      "id": "y2029",
      "tone": "ok",
      "facts": [
       [
        "Money in",
        "$32.35 million"
       ],
       [
        "Money out",
        "$32.33 million"
       ],
       [
        "Fund balance at the end",
        "$9.74 million"
       ],
       [
        "Days of spending it covers",
        "110"
       ]
      ],
      "title": "FY 2029",
      "value": "$20,431",
      "detail": "Takes in what it spends",
      "status": "Balance covers 110 days"
     },
     {
      "id": "y2030",
      "tone": "bad",
      "facts": [
       [
        "Money in",
        "$32.78 million"
       ],
       [
        "Money out",
        "$32.84 million"
       ],
       [
        "Fund balance at the end",
        "$9.68 million"
       ],
       [
        "Days of spending it covers",
        "108"
       ]
      ],
      "title": "FY 2030",
      "value": "-$60,683",
      "detail": "Spends more than it takes in",
      "status": "Balance covers 108 days"
     },
     {
      "id": "y2031",
      "tone": "bad",
      "facts": [
       [
        "Money in",
        "$33.23 million"
       ],
       [
        "Money out",
        "$33.37 million"
       ],
       [
        "Fund balance at the end",
        "$9.54 million"
       ],
       [
        "Days of spending it covers",
        "104"
       ]
      ],
      "title": "FY 2031",
      "value": "-$142,858",
      "detail": "Spends more than it takes in",
      "status": "Balance covers 104 days"
     }
    ],
    "table": {
     "cols": [
      "Year",
      "Money in",
      "Money out",
      "One-time and other",
      "Left over",
      "Fund balance",
      "Days covered"
     ],
     "rows": [
      [
       "FY 2026",
       "$31.26 million",
       "$30.85 million",
       "",
       "$411,300",
       "$9.89 million",
       "117"
      ],
      [
       "FY 2027",
       "$31.51 million",
       "$31.33 million",
       "",
       "$179,768",
       "$10.07 million",
       "117"
      ],
      [
       "FY 2028",
       "$31.92 million",
       "$31.82 million",
       "-$450,000",
       "-$349,441",
       "$9.72 million",
       "112"
      ],
      [
       "FY 2029",
       "$32.35 million",
       "$32.33 million",
       "",
       "$20,431",
       "$9.74 million",
       "110"
      ],
      [
       "FY 2030",
       "$32.78 million",
       "$32.84 million",
       "",
       "-$60,683",
       "$9.68 million",
       "108"
      ],
      [
       "FY 2031",
       "$33.23 million",
       "$33.37 million",
       "",
       "-$142,858",
       "$9.54 million",
       "104"
      ]
     ]
    },
    "title": "Year by year"
   },
   {
    "rows": [
     {
      "id": "ffederal_growth",
      "tone": "warn",
      "title": "Federal money, change",
      "detail": "Nothing entered for any year",
      "status": "Held flat"
     },
     {
      "id": "fraise_percent",
      "tone": "warn",
      "title": "Raise",
      "detail": "Nothing entered for any year",
      "status": "Held flat"
     }
    ],
    "empty": "Every assumption has a figure.",
    "title": "What was held flat",
    "footer": "A blank is not a prediction. The amount from the year before is carried as it is until someone enters a figure."
   },
   {
    "rows": [
     {
      "id": "aenrollment",
      "facts": [
       [
        "FY 2027",
        "2,985"
       ],
       [
        "FY 2028",
        "2,969"
       ],
       [
        "FY 2029",
        "2,974"
       ],
       [
        "FY 2030",
        "2,942"
       ],
       [
        "FY 2031",
        "2,907"
       ]
      ],
      "title": "Students",
      "value": "2,907 to 2,985",
      "detail": "Student Records, outlook EO-1"
     },
     {
      "id": "aattendance_rate",
      "facts": [
       [
        "FY 2027",
        "94.6%"
       ],
       [
        "FY 2028",
        "94.6%"
       ],
       [
        "FY 2029",
        "94.6%"
       ],
       [
        "FY 2030",
        "94.6%"
       ],
       [
        "FY 2031",
        "94.6%"
       ]
      ],
      "title": "Attendance rate",
      "value": "94.6%",
      "detail": "Three-year average (made up)"
     },
     {
      "id": "ataxable_value",
      "facts": [
       [
        "FY 2027",
        "$2.13 billion"
       ],
       [
        "FY 2028",
        "$2.18 billion"
       ],
       [
        "FY 2029",
        "$2.24 billion"
       ],
       [
        "FY 2030",
        "$2.29 billion"
       ],
       [
        "FY 2031",
        "$2.35 billion"
       ]
      ],
      "title": "Taxable property value",
      "value": "$2.13 billion to $2.35 billion",
      "detail": "Appraisal district estimate (made up)"
     },
     {
      "id": "atax_rate",
      "facts": [
       [
        "FY 2027",
        "$0.7552"
       ],
       [
        "FY 2028",
        "$0.7552"
       ],
       [
        "FY 2029",
        "$0.7552"
       ],
       [
        "FY 2030",
        "$0.7552"
       ],
       [
        "FY 2031",
        "$0.7552"
       ]
      ],
      "title": "Tax rate for this fund",
      "value": "$0.7552",
      "detail": "Adopted rate (made up)"
     },
     {
      "id": "acollection_rate",
      "facts": [
       [
        "FY 2027",
        "98.5%"
       ],
       [
        "FY 2028",
        "98.5%"
       ],
       [
        "FY 2029",
        "98.5%"
       ],
       [
        "FY 2030",
        "98.5%"
       ],
       [
        "FY 2031",
        "98.5%"
       ]
      ],
      "title": "Taxes collected",
      "value": "98.5%",
      "detail": "Average of three years (made up)"
     },
     {
      "id": "astate_aid",
      "facts": [
       [
        "FY 2027",
        "$14.42 million"
       ],
       [
        "FY 2028",
        "$14.43 million"
       ],
       [
        "FY 2029",
        "$14.44 million"
       ],
       [
        "FY 2030",
        "$14.45 million"
       ],
       [
        "FY 2031",
        "$14.46 million"
       ]
      ],
      "title": "State aid",
      "value": "$14.42 million to $14.46 million",
      "detail": "Service center template, middle enrollment (made up)"
     },
     {
      "id": "alocal_growth",
      "facts": [
       [
        "FY 2027",
        "1%"
       ],
       [
        "FY 2028",
        "1%"
       ],
       [
        "FY 2029",
        "1%"
       ],
       [
        "FY 2030",
        "1%"
       ],
       [
        "FY 2031",
        "1%"
       ]
      ],
      "title": "Other local money, change",
      "value": "1%",
      "detail": "Finance estimate (made up)"
     },
     {
      "id": "astep_percent",
      "facts": [
       [
        "FY 2027",
        "1%"
       ],
       [
        "FY 2028",
        "1%"
       ],
       [
        "FY 2029",
        "1%"
       ],
       [
        "FY 2030",
        "1%"
       ],
       [
        "FY 2031",
        "1%"
       ]
      ],
      "title": "Steps on the pay schedule",
      "value": "1%",
      "detail": "Pay schedule (made up)"
     },
     {
      "id": "astaff_fte",
      "facts": [
       [
        "FY 2027",
        "402"
       ],
       [
        "FY 2028",
        "402"
       ],
       [
        "FY 2029",
        "402"
       ],
       [
        "FY 2030",
        "402"
       ],
       [
        "FY 2031",
        "402"
       ]
      ],
      "title": "Full-time positions",
      "value": "402",
      "detail": "Position count for the whole district (made up)"
     },
     {
      "id": "abenefits_growth",
      "facts": [
       [
        "FY 2027",
        "4%"
       ],
       [
        "FY 2028",
        "4%"
       ],
       [
        "FY 2029",
        "4%"
       ],
       [
        "FY 2030",
        "4%"
       ],
       [
        "FY 2031",
        "4%"
       ]
      ],
      "title": "Benefits, change",
      "value": "4%",
      "detail": "Health plan renewal (made up)"
     },
     {
      "id": "aretirement_rate",
      "facts": [
       [
        "FY 2027",
        "9%"
       ],
       [
        "FY 2028",
        "9%"
       ],
       [
        "FY 2029",
        "9%"
       ],
       [
        "FY 2030",
        "9%"
       ],
       [
        "FY 2031",
        "9%"
       ]
      ],
      "title": "Retirement and taxes on new pay",
      "value": "9%",
      "detail": "Finance estimate (made up)"
     },
     {
      "id": "aprice_growth",
      "facts": [
       [
        "FY 2027",
        "2.5%"
       ],
       [
        "FY 2028",
        "2.5%"
       ],
       [
        "FY 2029",
        "2.5%"
       ],
       [
        "FY 2030",
        "2.5%"
       ],
       [
        "FY 2031",
        "2.5%"
       ]
      ],
      "title": "Prices, change",
      "value": "2.5%",
      "detail": "Finance estimate (made up)"
     },
     {
      "id": "aone_time_out",
      "facts": [
       [
        "FY 2028",
        "$450,000"
       ]
      ],
      "title": "One-time spending",
      "value": "$450,000",
      "detail": "Two buses (made up)"
     }
    ],
    "empty": "Nothing entered yet, so every year repeats the first.",
    "title": "What it assumes"
   },
   {
    "rows": [
     {
      "id": "g571",
      "title": "Property taxes",
      "value": "$17.49 million",
      "detail": "$15.95 million in FY 2026, up 9.6%"
     },
     {
      "id": "g57",
      "title": "Other local money",
      "value": "$836,184",
      "detail": "$795,600 in FY 2026, up 5.1%"
     },
     {
      "id": "g58",
      "title": "State money",
      "value": "$14.46 million",
      "detail": "$14.07 million in FY 2026, up 2.8%"
     },
     {
      "id": "g59",
      "title": "Federal money",
      "value": "$441,600",
      "detail": "$441,600 in FY 2026, no change"
     },
     {
      "id": "g611",
      "title": "Pay, teachers and professionals",
      "value": "$19.98 million",
      "detail": "$19.01 million in FY 2026, up 5.1%"
     },
     {
      "id": "g612",
      "title": "Pay, support staff",
      "value": "$4.24 million",
      "detail": "$4.04 million in FY 2026, up 5.1%"
     },
     {
      "id": "g614",
      "title": "Benefits",
      "value": "$3.09 million",
      "detail": "$2.44 million in FY 2026, up 26.4%"
     },
     {
      "id": "g62",
      "title": "Contracted services",
      "value": "$3.53 million",
      "detail": "$3.12 million in FY 2026, up 13.1%"
     },
     {
      "id": "g63",
      "title": "Supplies",
      "value": "$1.79 million",
      "detail": "$1.59 million in FY 2026, up 13.1%"
     },
     {
      "id": "g64",
      "title": "Other operating",
      "value": "$729,532",
      "detail": "$644,800 in FY 2026, up 13.1%"
     }
    ],
    "table": {
     "cols": [
      "Money",
      "FY 2026",
      "FY 2027",
      "FY 2028",
      "FY 2029",
      "FY 2030",
      "FY 2031"
     ],
     "rows": [
      [
       "Property taxes",
       "$15.95 million",
       "$15.84 million",
       "$16.24 million",
       "$16.65 million",
       "$17.06 million",
       "$17.49 million"
      ],
      [
       "Other local money",
       "$795,600",
       "$803,556",
       "$811,592",
       "$819,707",
       "$827,905",
       "$836,184"
      ],
      [
       "State money",
       "$14.07 million",
       "$14.42 million",
       "$14.43 million",
       "$14.44 million",
       "$14.45 million",
       "$14.46 million"
      ],
      [
       "Federal money",
       "$441,600",
       "$441,600",
       "$441,600",
       "$441,600",
       "$441,600",
       "$441,600"
      ],
      [
       "Pay, teachers and professionals",
       "$19.01 million",
       "$19.2 million",
       "$19.4 million",
       "$19.59 million",
       "$19.79 million",
       "$19.98 million"
      ],
      [
       "Pay, support staff",
       "$4.04 million",
       "$4.08 million",
       "$4.12 million",
       "$4.16 million",
       "$4.2 million",
       "$4.24 million"
      ],
      [
       "Benefits",
       "$2.44 million",
       "$2.56 million",
       "$2.68 million",
       "$2.81 million",
       "$2.95 million",
       "$3.09 million"
      ],
      [
       "Contracted services",
       "$3.12 million",
       "$3.2 million",
       "$3.28 million",
       "$3.36 million",
       "$3.45 million",
       "$3.53 million"
      ],
      [
       "Supplies",
       "$1.59 million",
       "$1.63 million",
       "$1.67 million",
       "$1.71 million",
       "$1.75 million",
       "$1.79 million"
      ],
      [
       "Other operating",
       "$644,800",
       "$660,920",
       "$677,443",
       "$694,379",
       "$711,739",
       "$729,532"
      ]
     ]
    },
    "title": "Where the money goes",
    "footer": "In FY 2031, against FY 2026."
   },
   {
    "rows": [
     {
      "id": "fad80f75-b37d-434d-acc2-ba317f9e91b9",
      "tone": "bad",
      "facts": [
       [
        "Percent",
        "2%"
       ],
       [
        "Cost in FY 2027",
        "$502,553"
       ],
       [
        "Cost in FY 2031",
        "$530,110"
       ]
      ],
      "title": "2 percent",
      "value": "$502,553",
      "detail": "$530,110 in FY 2031, and $2.58 million over 5 years",
      "status": "First gap: FY 2027",
      "actions": [
       {
        "id": "drop",
        "args": {
         "p_id": "fad80f75-b37d-434d-acc2-ba317f9e91b9"
        },
        "call": "remove_forecast_raise",
        "done": "Taken out.",
        "label": "Take this option out",
        "fields": []
       }
      ]
     },
     {
      "id": "789a5cec-eca2-4b85-8999-ca85a8b707a2",
      "tone": "bad",
      "facts": [
       [
        "Percent",
        "3%"
       ],
       [
        "Cost in FY 2027",
        "$753,830"
       ],
       [
        "Cost in FY 2031",
        "$795,165"
       ]
      ],
      "title": "3 percent",
      "value": "$753,830",
      "detail": "$795,165 in FY 2031, and $3.87 million over 5 years",
      "status": "First gap: FY 2027",
      "actions": [
       {
        "id": "drop",
        "args": {
         "p_id": "789a5cec-eca2-4b85-8999-ca85a8b707a2"
        },
        "call": "remove_forecast_raise",
        "done": "Taken out.",
        "label": "Take this option out",
        "fields": []
       }
      ]
     },
     {
      "id": "f9d3d9c6-3e5a-4e24-9e93-5ea780974b84",
      "tone": "bad",
      "facts": [
       [
        "Flat amount",
        "$1,500"
       ],
       [
        "Full-time positions it covers",
        "402"
       ],
       [
        "Cost in FY 2027",
        "$657,270"
       ],
       [
        "Cost in FY 2031",
        "$693,311"
       ]
      ],
      "title": "$1,500 for everyone",
      "value": "$657,270",
      "detail": "$693,311 in FY 2031, and $3.38 million over 5 years",
      "status": "First gap: FY 2027",
      "actions": [
       {
        "id": "drop",
        "args": {
         "p_id": "f9d3d9c6-3e5a-4e24-9e93-5ea780974b84"
        },
        "call": "remove_forecast_raise",
        "done": "Taken out.",
        "label": "Take this option out",
        "fields": []
       }
      ]
     }
    ],
    "empty": "No raise priced yet.",
    "title": "What a raise costs",
    "footer": "Each option is priced against no raise in FY 2027, with the retirement and taxes that follow pay when you have entered that rate. Later years keep what the forecast assumes."
   },
   {
    "rows": [
     {
      "id": "sFP-1",
      "open": {
       "ref": "FP-1"
      },
      "tone": "bad",
      "title": "Steady (demo)",
      "value": "$9.54 million",
      "detail": "Fund balance at the end of FY 2031",
      "status": "First gap: FY 2030"
     },
     {
      "id": "sFP-2",
      "open": {
       "ref": "FP-2"
      },
      "tone": "bad",
      "facts": [
       [
        "Raise",
        "3%"
       ]
      ],
      "title": "3 percent every year (demo)",
      "value": "-$2.6 million",
      "detail": "Fund balance at the end of FY 2031",
      "status": "First gap: FY 2027"
     }
    ],
    "table": {
     "cols": [
      "Left over",
      "Steady (demo)",
      "3 percent every year (demo)"
     ],
     "rows": [
      [
       "FY 2026",
       "$411,300",
       "$411,300"
      ],
      [
       "FY 2027",
       "$179,768",
       "-$574,062"
      ],
      [
       "FY 2028",
       "-$349,441",
       "-$1.9 million"
      ],
      [
       "FY 2029",
       "$20,431",
       "-$2.36 million"
      ],
      [
       "FY 2030",
       "-$60,683",
       "-$3.32 million"
      ],
      [
       "FY 2031",
       "-$142,858",
       "-$4.33 million"
      ]
     ]
    },
    "title": "Side by side",
    "footer": "Open one to see only the assumptions that differ."
   },
   {
    "rows": [
     {
      "id": "ddfc42fa-2f61-4ee7-bb51-da62f8e61a70",
      "tone": "warn",
      "facts": [
       [
        "Fingerprint",
        "d6b2833d1b1f35f4"
       ],
       [
        "FY 2026",
        "Left over $411,300"
       ],
       [
        "FY 2027",
        "Left over $179,768"
       ],
       [
        "FY 2028",
        "Left over -$349,441"
       ],
       [
        "FY 2029",
        "Left over $20,431"
       ],
       [
        "FY 2030",
        "Left over -$60,683"
       ],
       [
        "FY 2031",
        "Left over -$142,858"
       ]
      ],
      "title": "January workshop",
      "detail": "Proposed by Demo AP Manager, Dec 23, 2026",
      "status": "Waiting",
      "actions": [
       {
        "id": "back",
        "args": {
         "p_id": "ddfc42fa-2f61-4ee7-bb51-da62f8e61a70",
         "p_seal": false
        },
        "call": "decide_forecast_version",
        "done": "Taken back.",
        "label": "Take it back",
        "fields": []
       }
      ]
     }
    ],
    "empty": "None yet.",
    "title": "Versions for the Board"
   },
   {
    "rows": [
     {
      "id": "start",
      "title": "What happened in FY 2026",
      "detail": "Fund 199."
     },
     {
      "id": "open",
      "title": "Fund balance when it starts",
      "value": "$9.48 million",
      "detail": "FY 2025, on file"
     },
     {
      "id": "pos",
      "title": "Pay and benefits it starts from",
      "value": "$25.49 million",
      "detail": "The position list prices pay at $1.55 million. If the two are far apart, find out why before you rely on this."
     }
    ],
    "empty": "Nothing here.",
    "title": "Where it starts"
   },
   {
    "rows": [
     {
      "id": "02e53a07-63fd-455b-b2d9-6b5f4b3e2b91",
      "tone": "ok",
      "facts": [
       [
        "More pay",
        "$26,545"
       ],
       [
        "District's share on it",
        "$2,920"
       ]
      ],
      "title": "3 percent",
      "value": "$29,465",
      "detail": "12 people, sent Dec 24, 2026 for FY 2028",
      "actions": [
       {
        "id": "add",
        "args": {
         "p_id": "02e53a07-63fd-455b-b2d9-6b5f4b3e2b91"
        },
        "call": "add_raise_to_budget",
        "done": "{say}",
        "label": "Add it to next year's budget",
        "style": "primary",
        "fields": [
         {
          "arg": "p_share_account",
          "help": "The share goes on the benefit account beside each salary account. Name one here for the rest, or leave it empty.",
          "kind": "text",
          "name": "p_share_account",
          "label": "Account for any of the district's share that has none",
          "required": false
         }
        ]
       }
      ]
     }
    ],
    "title": "Raises Human Resources sent",
    "footer": "Totals by account. No one's name or pay comes with them."
   }
  ]
 },
 "business_office/Positions to fund": {
  "ref": null,
  "note": null,
  "intro": "New positions and job postings that wait for you to say the money is there.",
  "stack": "business_office",
  "tiles": [
   {
    "label": "New positions",
    "value": "1"
   },
   {
    "label": "Job postings",
    "value": "0"
   }
  ],
  "screen": "Positions to fund",
  "actions": [],
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "67de5f33-f974-4e2b-859a-09ce0bca0cd0",
      "facts": [
       [
        "Why",
        "Two grade 4 classes are over 22 students and 31 more enrolled since August (demo)."
       ],
       [
        "Share of a full job",
        "1"
       ],
       [
        "Pay grade",
        "Teacher scale"
       ],
       [
        "Needed by",
        "Aug 10, 2027"
       ],
       [
        "Asked for by",
        "Maya Ellison, Dec 23, 2026"
       ],
       [
        "A year",
        "$127,800 at the middle of the pay grade, before benefits"
       ]
      ],
      "title": "2 of Teacher, Grade 4",
      "value": "$127,800",
      "detail": "Riverbend Elementary (demo)",
      "actions": [
       {
        "id": "ok",
        "args": {
         "p_id": "67de5f33-f974-4e2b-859a-09ce0bca0cd0",
         "p_ok": true
        },
        "call": "fund_position",
        "done": "Sent to Human Resources.",
        "label": "The money is there",
        "fields": [
         {
          "arg": "p_account",
          "help": "The full account code. Leave it empty to keep the one on file.",
          "kind": "text",
          "name": "p_account",
          "label": "Account that pays",
          "required": false
         },
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Note",
          "required": false
         }
        ]
       },
       {
        "id": "no",
        "args": {
         "p_id": "67de5f33-f974-4e2b-859a-09ce0bca0cd0",
         "p_ok": false
        },
        "call": "fund_position",
        "done": "Saved.",
        "label": "No money for it",
        "style": "destructive",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     }
    ],
    "empty": "None waiting.",
    "title": "New positions"
   },
   {
    "rows": [],
    "empty": "None waiting.",
    "title": "Job postings"
   }
  ]
 },
 "business_office/Price lists": {
  "ref": null,
  "note": "Load a whole list from a file in Import, under Vendor prices.",
  "intro": "The prices your vendors agreed to. Staff find them in Shop.",
  "sites": [],
  "stack": "business_office",
  "screen": "Price lists",
  "actions": [
   {
    "id": "add",
    "args": {},
    "call": "save_vendor_price",
    "done": "Saved.",
    "label": "Add one item",
    "style": "primary",
    "fields": [
     {
      "arg": "p_vendor_key",
      "kind": "choice",
      "name": "p_vendor_key",
      "label": "Vendor",
      "options": [
       {
        "label": "Bayou Janitorial Products (demo)",
        "value": "V-CLEANCO"
       },
       {
        "label": "Brazos Design Group (demo)",
        "value": "V-ARCH"
       },
       {
        "label": "Brightline Electrical (demo)",
        "value": "V-BRIGHT"
       },
       {
        "label": "Coastal HVAC Supply (demo)",
        "value": "V-COASTAL"
       },
       {
        "label": "Gulf Coast Builders (demo)",
        "value": "V-BUILDCO"
       },
       {
        "label": "Gulf Coast Print Supply (demo)",
        "value": "V-PRINT"
       },
       {
        "label": "Lone Star School Supply (demo)",
        "value": "V-LONESTAR"
       },
       {
        "label": "Lone Star Technology Supply (demo)",
        "value": "V-TECH"
       },
       {
        "label": "Prairie Roofing (demo)",
        "value": "V-ROOF"
       },
       {
        "label": "Texas Gridline Energy (demo)",
        "value": "V-POWER"
       }
      ],
      "required": true
     },
     {
      "arg": "p_item_no",
      "kind": "text",
      "name": "p_item_no",
      "label": "The vendor's item number",
      "required": true
     },
     {
      "arg": "p_description",
      "kind": "text",
      "name": "p_description",
      "label": "What it is",
      "required": true
     },
     {
      "as": "number",
      "arg": "p_price",
      "kind": "number",
      "name": "p_price",
      "label": "Price of one",
      "required": true
     },
     {
      "arg": "p_unit",
      "kind": "text",
      "name": "p_unit",
      "label": "Sold by",
      "value": "each",
      "required": false
     },
     {
      "arg": "p_category",
      "help": "Picks the account by itself.",
      "kind": "choice",
      "name": "p_category",
      "label": "Category",
      "options": [
       "Classroom supplies",
       "Contracted repairs",
       "Custodial supplies",
       "HVAC parts",
       "Maintenance supplies"
      ],
      "required": false
     },
     {
      "arg": "p_contract",
      "kind": "text",
      "name": "p_contract",
      "label": "Contract or bid it comes from",
      "required": false
     },
     {
      "arg": "p_good_through",
      "kind": "date",
      "name": "p_good_through",
      "label": "Price good through",
      "required": false
     }
    ]
   },
   {
    "id": "site",
    "args": {},
    "call": "save_vendor_site",
    "done": "Saved. Enter the shared word next.",
    "intro": "For vendors that offer connected shopping, also called cXML punchout. It stays off until you open it.",
    "label": "Set up a vendor's own site",
    "fields": [
     {
      "arg": "p_vendor_key",
      "kind": "choice",
      "name": "p_vendor_key",
      "label": "Vendor",
      "options": [
       {
        "label": "Bayou Janitorial Products (demo)",
        "value": "V-CLEANCO"
       },
       {
        "label": "Brazos Design Group (demo)",
        "value": "V-ARCH"
       },
       {
        "label": "Brightline Electrical (demo)",
        "value": "V-BRIGHT"
       },
       {
        "label": "Coastal HVAC Supply (demo)",
        "value": "V-COASTAL"
       },
       {
        "label": "Gulf Coast Builders (demo)",
        "value": "V-BUILDCO"
       },
       {
        "label": "Gulf Coast Print Supply (demo)",
        "value": "V-PRINT"
       },
       {
        "label": "Lone Star School Supply (demo)",
        "value": "V-LONESTAR"
       },
       {
        "label": "Lone Star Technology Supply (demo)",
        "value": "V-TECH"
       },
       {
        "label": "Prairie Roofing (demo)",
        "value": "V-ROOF"
       },
       {
        "label": "Texas Gridline Energy (demo)",
        "value": "V-POWER"
       }
      ],
      "required": true
     },
     {
      "arg": "p_address",
      "kind": "url",
      "name": "p_address",
      "label": "Address the vendor gave you",
      "required": true
     },
     {
      "arg": "p_from_id",
      "kind": "text",
      "name": "p_from_id",
      "label": "Your number with them",
      "required": true
     },
     {
      "arg": "p_to_id",
      "kind": "text",
      "name": "p_to_id",
      "label": "Their number",
      "required": true
     },
     {
      "arg": "p_id_kind",
      "kind": "choice",
      "name": "p_id_kind",
      "label": "What kind of numbers",
      "value": "DUNS",
      "options": [
       "DUNS",
       "NetworkID",
       "DistrictID"
      ],
      "required": true
     }
    ]
   }
  ],
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "V-CLEANCO",
      "open": {
       "ref": "V-CLEANCO",
       "screen": "Price lists"
      },
      "title": "Bayou Janitorial Products (demo)",
      "detail": "4 items · changed Dec 24, 2026",
      "status": "First ends Jun 30, 2027"
     },
     {
      "id": "V-COASTAL",
      "open": {
       "ref": "V-COASTAL",
       "screen": "Price lists"
      },
      "title": "Coastal HVAC Supply (demo)",
      "detail": "4 items · changed Dec 24, 2026",
      "status": "First ends Jun 30, 2027"
     },
     {
      "id": "V-LONESTAR",
      "open": {
       "ref": "V-LONESTAR",
       "screen": "Price lists"
      },
      "tone": "warn",
      "title": "Lone Star School Supply (demo)",
      "detail": "8 items · changed Dec 24, 2026",
      "status": "First ends Jan 14, 2027"
     }
    ],
    "empty": "No price list yet. Load one in Import.",
    "title": "Vendors with a price list"
   },
   {
    "rows": [
     {
      "id": "9b2e3e43-d24f-4d89-b1f8-706c4904149c",
      "tone": "warn",
      "title": "Lone Star School Supply (demo)",
      "detail": "shop.lonestarschool.example",
      "status": "Needs the shared word",
      "actions": []
     }
    ],
    "empty": "None set up.",
    "title": "Vendors' own sites"
   }
  ]
 },
 "business_office/Sealed bids": {
  "ref": null,
  "note": null,
  "intro": "Bid packages firms get online, and the bids they send back. A bid stays sealed until two people open it after the deadline.",
  "stack": "business_office",
  "screen": "Sealed bids",
  "actions": [],
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "SOL-DEMO-3",
      "open": {
       "ref": "SOL-DEMO-3"
      },
      "tone": "warn",
      "title": "Roof repair at Riverbend Elementary (demo)",
      "detail": "SOL-DEMO-3 · Was due Dec 22, 2026, 2:00 PM",
      "status": "Sealed"
     }
    ],
    "empty": "Nothing is waiting to be opened.",
    "title": "Ready to open"
   },
   {
    "rows": [
     {
      "id": "SOL-DEMO-2",
      "open": {
       "ref": "SOL-DEMO-2"
      },
      "tone": "warn",
      "title": "Stadium lighting at Founders High (demo)",
      "detail": "SOL-DEMO-2 · Due Jan 3, 2027, 2:00 PM",
      "status": "A question needs an answer"
     }
    ],
    "empty": "Nothing is out for bid.",
    "title": "Out for bid"
   },
   {
    "rows": [
     {
      "id": "SOL-DEMO-4",
      "open": {
       "ref": "SOL-DEMO-4"
      },
      "title": "Playground shade at three campuses (demo)",
      "value": "4 bids",
      "detail": "SOL-DEMO-4 · Opened Dec 23, 2026, 4:17 PM",
      "status": "Not awarded yet"
     }
    ],
    "empty": "None yet.",
    "title": "Opened"
   }
  ]
 },
 "business_office/Similar districts": {
  "ref": "e730499c-89a2-4501-89bc-64ce3c7333fb",
  "pick": {
   "ref": "e730499c-89a2-4501-89bc-64ce3c7333fb",
   "label": "Compare with",
   "options": [
    {
     "label": "About our size",
     "value": "e730499c-89a2-4501-89bc-64ce3c7333fb"
    },
    {
     "label": "Our region",
     "value": "4c1261ae-6476-4139-bac4-6bb8e414ba57"
    },
    {
     "label": "Growing suburbs",
     "value": "39f25f51-c3a0-4356-aa97-88e7edc92494"
    }
   ]
  },
  "chart": {
   "x": [
    "Instruction",
    "Facilities Maintenance and O",
    "School Leadership",
    "General Administration",
    "Student Transportation",
    "Guidance, Counseling, and Ev",
    "Data Processing Services",
    "Extracurricular Activities"
   ],
   "kind": "bar",
   "unit": "money",
   "title": "Dollars for each student",
   "series": [
    {
     "name": "You",
     "values": [
      6042,
      1112,
      730,
      416,
      393,
      335,
      219,
      183
     ]
    },
    {
     "name": "Middle",
     "values": [
      6087,
      1134,
      730,
      425,
      384,
      339,
      215,
      182
     ]
    }
   ]
  },
  "intro": "FY 2026, actual spending. Dollars for each student. \"The middle\" is the middle district of the group, so one unusual district does not move it.",
  "stack": "business_office",
  "tiles": [
   {
    "label": "Spending for each student",
    "value": "$10,132",
    "detail": "$10,372 in the middle district"
   },
   {
    "label": "Where that puts you",
    "value": "5 of 8",
    "detail": "From the highest"
   },
   {
    "label": "Students for each teacher",
    "value": "14.6",
    "detail": "14.9 in the middle district"
   },
   {
    "label": "Average teacher pay",
    "value": "$61,200",
    "detail": "$60,100 in the middle district"
   },
   {
    "label": "Fund balance for each student",
    "value": "$3,261",
    "detail": "$3,552 in the middle district"
   }
  ],
  "screen": "Similar districts",
  "actions": [
   {
    "id": "group",
    "args": {},
    "call": "save_peer_group",
    "done": "Saved.",
    "label": "New group",
    "style": "primary",
    "fields": [
     {
      "arg": "p_name",
      "kind": "text",
      "name": "p_name",
      "label": "Name",
      "required": true
     },
     {
      "arg": "p_picked_by",
      "kind": "choice",
      "name": "p_picked_by",
      "label": "Picked by",
      "value": "Enrollment",
      "options": [
       {
        "label": "Enrollment",
        "value": "Enrollment"
       },
       {
        "label": "Region",
        "value": "Region"
       },
       {
        "label": "Property value",
        "value": "Property value"
       },
       {
        "label": "By hand",
        "value": "By hand"
       }
      ],
      "required": true
     },
     {
      "as": "number",
      "arg": "p_within",
      "help": "For enrollment and property value.",
      "kind": "number",
      "name": "p_within",
      "label": "Within, percent of your district",
      "value": "25",
      "required": false
     },
     {
      "arg": "p_members",
      "help": "For a group picked by hand, separated by commas.",
      "kind": "text",
      "name": "p_members",
      "label": "District numbers",
      "required": false
     },
     {
      "arg": "p_reason",
      "help": "For a group picked by hand.",
      "kind": "long",
      "name": "p_reason",
      "label": "Why these districts",
      "required": false
     }
    ]
   },
   {
    "id": "drop",
    "args": {
     "p_id": "e730499c-89a2-4501-89bc-64ce3c7333fb"
    },
    "call": "remove_peer_group",
    "done": "Taken out.",
    "label": "Take this group out",
    "style": "destructive",
    "fields": [],
    "confirm": "Take this group out? The districts' figures stay on file."
   }
  ],
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "f52",
      "facts": [
       [
        "Lowest in the group",
        "$138"
       ],
       [
        "Highest in the group",
        "$250"
       ],
       [
        "The difference across all your students",
        "-$214,590"
       ]
      ],
      "title": "Security and Monitoring Services",
      "value": "$133",
      "detail": "$206 in the middle district",
      "status": "Below the middle"
     },
     {
      "id": "f11",
      "facts": [
       [
        "Lowest in the group",
        "$5,969"
       ],
       [
        "Highest in the group",
        "$6,818"
       ],
       [
        "The difference across all your students",
        "-$131,763"
       ]
      ],
      "title": "Instruction",
      "value": "$6,042",
      "detail": "$6,087 in the middle district",
      "status": "Near the middle"
     },
     {
      "id": "f51",
      "facts": [
       [
        "Lowest in the group",
        "$1,058"
       ],
       [
        "Highest in the group",
        "$1,579"
       ],
       [
        "The difference across all your students",
        "-$65,486"
       ]
      ],
      "title": "Facilities Maintenance and Operations",
      "value": "$1,112",
      "detail": "$1,134 in the middle district",
      "status": "Near the middle"
     },
     {
      "id": "f12",
      "facts": [
       [
        "Lowest in the group",
        "$106"
       ],
       [
        "Highest in the group",
        "$127"
       ],
       [
        "The difference across all your students",
        "$40,669"
       ]
      ],
      "title": "Instructional Resources and Media Services",
      "value": "$121",
      "detail": "$107 in the middle district",
      "status": "Above the middle"
     },
     {
      "id": "f34",
      "facts": [
       [
        "Lowest in the group",
        "$293"
       ],
       [
        "Highest in the group",
        "$439"
       ],
       [
        "The difference across all your students",
        "$26,744"
       ]
      ],
      "title": "Student Transportation",
      "value": "$393",
      "detail": "$384 in the middle district",
      "status": "Near the middle"
     },
     {
      "id": "f41",
      "facts": [
       [
        "Lowest in the group",
        "$323"
       ],
       [
        "Highest in the group",
        "$540"
       ],
       [
        "The difference across all your students",
        "-$24,520"
       ]
      ],
      "title": "General Administration",
      "value": "$416",
      "detail": "$425 in the middle district",
      "status": "Near the middle"
     },
     {
      "id": "f53",
      "facts": [
       [
        "Lowest in the group",
        "$206"
       ],
       [
        "Highest in the group",
        "$244"
       ],
       [
        "The difference across all your students",
        "$11,271"
       ]
      ],
      "title": "Data Processing Services",
      "value": "$219",
      "detail": "$215 in the middle district",
      "status": "Near the middle"
     },
     {
      "id": "f31",
      "facts": [
       [
        "Lowest in the group",
        "$328"
       ],
       [
        "Highest in the group",
        "$373"
       ],
       [
        "The difference across all your students",
        "-$10,388"
       ]
      ],
      "title": "Guidance, Counseling, and Evaluation Services",
      "value": "$335",
      "detail": "$339 in the middle district",
      "status": "Near the middle"
     },
     {
      "id": "f21",
      "facts": [
       [
        "Lowest in the group",
        "$128"
       ],
       [
        "Highest in the group",
        "$161"
       ],
       [
        "The difference across all your students",
        "-$8,357"
       ]
      ],
      "title": "Instructional Leadership",
      "value": "$142",
      "detail": "$145 in the middle district",
      "status": "Near the middle"
     },
     {
      "id": "f99",
      "facts": [
       [
        "Lowest in the group",
        "$74"
       ],
       [
        "Highest in the group",
        "$86"
       ],
       [
        "The difference across all your students",
        "-$6,498"
       ]
      ],
      "title": "Other Intergovernmental Charges",
      "value": "$75",
      "detail": "$78 in the middle district",
      "status": "Near the middle"
     },
     {
      "id": "f36",
      "facts": [
       [
        "Lowest in the group",
        "$173"
       ],
       [
        "Highest in the group",
        "$197"
       ],
       [
        "The difference across all your students",
        "$5,512"
       ]
      ],
      "title": "Extracurricular Activities",
      "value": "$183",
      "detail": "$182 in the middle district",
      "status": "Near the middle"
     },
     {
      "id": "f13",
      "facts": [
       [
        "Lowest in the group",
        "$117"
       ],
       [
        "Highest in the group",
        "$135"
       ],
       [
        "The difference across all your students",
        "$4,194"
       ]
      ],
      "title": "Curriculum Development and Instructional Staff Development",
      "value": "$127",
      "detail": "$126 in the middle district",
      "status": "Near the middle"
     },
     {
      "id": "f33",
      "facts": [
       [
        "Lowest in the group",
        "$93"
       ],
       [
        "Highest in the group",
        "$115"
       ],
       [
        "The difference across all your students",
        "-$2,654"
       ]
      ],
      "title": "Health Services",
      "value": "$102",
      "detail": "$103 in the middle district",
      "status": "Near the middle"
     },
     {
      "id": "f23",
      "facts": [
       [
        "Lowest in the group",
        "$673"
       ],
       [
        "Highest in the group",
        "$812"
       ],
       [
        "The difference across all your students",
        "-$389"
       ]
      ],
      "title": "School Leadership",
      "value": "$730",
      "detail": "$730 in the middle district",
      "status": "Near the middle"
     }
    ],
    "empty": "No district in this group has figures for the year.",
    "table": {
     "cols": [
      "Purpose",
      "You",
      "Middle",
      "Lowest",
      "Highest",
      "Difference, all students"
     ],
     "rows": [
      [
       "Security and Monitoring Services",
       "$133",
       "$206",
       "$138",
       "$250",
       "-$214,590"
      ],
      [
       "Instruction",
       "$6,042",
       "$6,087",
       "$5,969",
       "$6,818",
       "-$131,763"
      ],
      [
       "Facilities Maintenance and Operations",
       "$1,112",
       "$1,134",
       "$1,058",
       "$1,579",
       "-$65,486"
      ],
      [
       "Instructional Resources and Media Services",
       "$121",
       "$107",
       "$106",
       "$127",
       "$40,669"
      ],
      [
       "Student Transportation",
       "$393",
       "$384",
       "$293",
       "$439",
       "$26,744"
      ],
      [
       "General Administration",
       "$416",
       "$425",
       "$323",
       "$540",
       "-$24,520"
      ],
      [
       "Data Processing Services",
       "$219",
       "$215",
       "$206",
       "$244",
       "$11,271"
      ],
      [
       "Guidance, Counseling, and Evaluation Services",
       "$335",
       "$339",
       "$328",
       "$373",
       "-$10,388"
      ],
      [
       "Instructional Leadership",
       "$142",
       "$145",
       "$128",
       "$161",
       "-$8,357"
      ],
      [
       "Other Intergovernmental Charges",
       "$75",
       "$78",
       "$74",
       "$86",
       "-$6,498"
      ],
      [
       "Extracurricular Activities",
       "$183",
       "$182",
       "$173",
       "$197",
       "$5,512"
      ],
      [
       "Curriculum Development and Instructional Staff Development",
       "$127",
       "$126",
       "$117",
       "$135",
       "$4,194"
      ],
      [
       "Health Services",
       "$102",
       "$103",
       "$93",
       "$115",
       "-$2,654"
      ],
      [
       "School Leadership",
       "$730",
       "$730",
       "$673",
       "$812",
       "-$389"
      ]
     ]
    },
    "title": "By purpose",
    "footer": "Biggest differences first. A difference is a question to ask, not a finding."
   },
   {
    "rows": [
     {
      "id": "b611",
      "title": "Pay, teachers and professionals",
      "value": "$6,310",
      "detail": "$6,309 in the middle district"
     },
     {
      "id": "b612",
      "title": "Pay, support staff",
      "value": "$1,310",
      "detail": "$1,344 in the middle district"
     },
     {
      "id": "b614",
      "title": "Benefits",
      "value": "$818",
      "detail": "$828 in the middle district"
     },
     {
      "id": "b62",
      "title": "Contracted services",
      "value": "$936",
      "detail": "$1,044 in the middle district"
     },
     {
      "id": "b63",
      "title": "Supplies",
      "value": "$545",
      "detail": "$528 in the middle district"
     },
     {
      "id": "b64",
      "title": "Other operating",
      "value": "$214",
      "detail": "$213 in the middle district"
     }
    ],
    "empty": "Nothing here.",
    "title": "By what it buys"
   },
   {
    "rows": [
     {
      "id": "999008",
      "title": "Caprock Hills ISD (made up)",
      "value": "2,250",
      "detail": "Region 17 · $455,000 of property value for each student"
     },
     {
      "id": "999002",
      "title": "Cedar Flats ISD (made up)",
      "value": "2,710",
      "detail": "Region 4 · $610,000 of property value for each student"
     },
     {
      "id": "999004",
      "title": "Lantana Bend ISD (made up)",
      "value": "3,105",
      "detail": "Region 4 · $805,000 of property value for each student"
     },
     {
      "id": "999003",
      "title": "Mesa Verde ISD (made up)",
      "value": "3,350",
      "detail": "Region 4 · $560,000 of property value for each student"
     },
     {
      "id": "999005",
      "title": "Post Oak ISD (made up)",
      "value": "2,890",
      "detail": "Region 6 · $495,000 of property value for each student"
     },
     {
      "id": "999007",
      "title": "Prairie Star ISD (made up)",
      "value": "3,620",
      "detail": "Region 10 · $880,000 of property value for each student"
     },
     {
      "id": "999006",
      "title": "Salt Fork ISD (made up)",
      "value": "2,480",
      "detail": "Region 6 · $690,000 of property value for each student"
     }
    ],
    "empty": "No district on file fits this group.",
    "title": "In this group",
    "footer": "Within 25% of your enrollment. Source: Made-up file for the demo."
   }
  ]
 },
 "business_office/Vendor sign-ins": {
  "ref": null,
  "note": null,
  "intro": "Who can sign in for each vendor, and what they asked you to change.",
  "stack": "business_office",
  "tiles": [
   {
    "label": "Vendors with a sign-in",
    "value": "2"
   },
   {
    "label": "Signed in at least once",
    "value": "1",
    "detail": "of 2"
   },
   {
    "tone": "warn",
    "label": "Requests waiting",
    "value": "1"
   }
  ],
  "screen": "Vendor sign-ins",
  "search": {
   "q": null,
   "prompt": "Find a vendor or a person"
  },
  "actions": [
   {
    "id": "invite",
    "args": {},
    "call": "invite_vendor_person",
    "done": "Invited. The email is on its way.",
    "intro": "Check the address against a paper you already have, not an email that asked for access.",
    "label": "Invite a person",
    "style": "primary",
    "fields": [
     {
      "arg": "p_vendor_key",
      "kind": "choice",
      "name": "p_vendor_key",
      "label": "Vendor",
      "options": [
       {
        "label": "Bayou Janitorial Products (demo)",
        "value": "V-CLEANCO"
       },
       {
        "label": "Brazos Design Group (demo)",
        "value": "V-ARCH"
       },
       {
        "label": "Brightline Electrical (demo)",
        "value": "V-BRIGHT"
       },
       {
        "label": "Coastal HVAC Supply (demo)",
        "value": "V-COASTAL"
       },
       {
        "label": "Gulf Coast Builders (demo)",
        "value": "V-BUILDCO"
       },
       {
        "label": "Gulf Coast Print Supply (demo)",
        "value": "V-PRINT"
       },
       {
        "label": "Lone Star School Supply (demo)",
        "value": "V-LONESTAR"
       },
       {
        "label": "Lone Star Technology Supply (demo)",
        "value": "V-TECH"
       },
       {
        "label": "Prairie Roofing (demo)",
        "value": "V-ROOF"
       },
       {
        "label": "Texas Gridline Energy (demo)",
        "value": "V-POWER"
       }
      ],
      "required": true
     },
     {
      "arg": "p_name",
      "kind": "text",
      "name": "p_name",
      "label": "Their name",
      "required": true
     },
     {
      "arg": "p_email",
      "kind": "text",
      "name": "p_email",
      "label": "Their own work email",
      "required": true
     }
    ]
   }
  ],
  "allowed": true,
  "private": true,
  "sections": [
   {
    "rows": [
     {
      "id": "bd3d1978-ea17-46a5-84ef-d2c76c9ec6bb",
      "body": "We changed banks this month. Please call our office before the next payment.",
      "tone": "warn",
      "facts": [
       [
        "Before you change it",
        "Call the number you already have for this vendor, not one in this request."
       ]
      ],
      "title": "Coastal HVAC Supply (demo): Bank account",
      "detail": "Renata Solis (demo) · Dec 23, 2026",
      "status": "Call first",
      "actions": [
       {
        "id": "done",
        "args": {
         "p_id": "bd3d1978-ea17-46a5-84ef-d2c76c9ec6bb",
         "p_done": true
        },
        "call": "settle_vendor_request",
        "done": "Answered.",
        "label": "It is done",
        "style": "primary",
        "fields": [
         {
          "arg": "p_answer",
          "kind": "long",
          "name": "p_answer",
          "label": "Who you called, and how you knew it was them",
          "required": true
         }
        ]
       },
       {
        "id": "no",
        "args": {
         "p_id": "bd3d1978-ea17-46a5-84ef-d2c76c9ec6bb",
         "p_done": false
        },
        "call": "settle_vendor_request",
        "done": "Answered.",
        "label": "Not changing it",
        "fields": [
         {
          "arg": "p_answer",
          "kind": "long",
          "name": "p_answer",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     }
    ],
    "empty": "No request is waiting.",
    "title": "Asked for"
   },
   {
    "rows": [
     {
      "id": "96669b83-0c4b-4b7a-a3cc-c5495017eff2",
      "title": "Bayou Janitorial Products (demo)",
      "detail": "Theo Marsh (demo) · theo.marsh@bayoujanitorial.example",
      "status": "Not signed in yet",
      "actions": [
       {
        "id": "again",
        "args": {
         "p_id": "96669b83-0c4b-4b7a-a3cc-c5495017eff2"
        },
        "call": "resend_vendor_invite",
        "done": "Sent.",
        "label": "Send the email again",
        "fields": []
       },
       {
        "id": "end",
        "args": {
         "p_id": "96669b83-0c4b-4b7a-a3cc-c5495017eff2"
        },
        "call": "end_vendor_access",
        "done": "Ended.",
        "label": "End their access",
        "style": "destructive",
        "fields": [],
        "confirm": "End this person's sign-in now?"
       }
      ]
     },
     {
      "id": "1dcc4cde-8fa5-44e9-9874-4e70d7e87594",
      "title": "Coastal HVAC Supply (demo)",
      "value": "Last in Dec 23, 2026",
      "detail": "Renata Solis (demo) · renata.solis@coastalhvac.example",
      "actions": [
       {
        "id": "again",
        "args": {
         "p_id": "1dcc4cde-8fa5-44e9-9874-4e70d7e87594"
        },
        "call": "resend_vendor_invite",
        "done": "Sent.",
        "label": "Send the email again",
        "fields": []
       },
       {
        "id": "end",
        "args": {
         "p_id": "1dcc4cde-8fa5-44e9-9874-4e70d7e87594"
        },
        "call": "end_vendor_access",
        "done": "Ended.",
        "label": "End their access",
        "style": "destructive",
        "fields": [],
        "confirm": "End this person's sign-in now?"
       }
      ]
     }
    ],
    "empty": "No one yet.",
    "title": "People who can sign in"
   }
  ]
 },
 "campus/My benefits": {
  "ref": null,
  "intro": "Your health plan and other benefits: what you have, and what you can change now.",
  "stack": "campus",
  "tiles": [
   {
    "label": "From my pay each month",
    "value": "$406.90"
   },
   {
    "label": "The district pays each month",
    "value": "$425.00"
   },
   {
    "label": "Family covered",
    "value": "1"
   }
  ],
  "screen": "My benefits",
  "actions": [
   {
    "id": "drop-3f0d97cf-a17e-45fe-bbf4-6814ef2e3162",
    "args": {
     "p_id": "82615aa0-3a41-4fe9-80eb-a54a727a3076"
    },
    "call": "drop_my_choices",
    "done": "Cleared.",
    "label": "Start over",
    "style": "destructive",
    "fields": [],
    "confirm": "Clear these choices? What you have today stays."
   },
   {
    "id": "family",
    "args": {
     "p_id": null
    },
    "call": "save_my_family",
    "done": "Added.",
    "intro": "Their name and birth date only. Human Resources will ask to see a paper, like a birth or marriage certificate.",
    "label": "Add someone in my family",
    "fields": [
     {
      "arg": "p_name",
      "kind": "text",
      "name": "p_name",
      "label": "Name",
      "required": true
     },
     {
      "arg": "p_relation",
      "kind": "choice",
      "name": "p_relation",
      "label": "They are my",
      "options": [
       {
        "label": "Spouse",
        "value": "Spouse"
       },
       {
        "label": "Child",
        "value": "Child"
       }
      ],
      "required": true
     },
     {
      "arg": "p_born",
      "kind": "date",
      "name": "p_born",
      "label": "Birth date",
      "required": true
     }
    ]
   },
   {
    "id": "event",
    "args": {},
    "call": "start_my_life_event",
    "done": "Now change what you need below, then send it.",
    "intro": "This lets you change your benefits outside sign-up. Human Resources checks a paper about it.",
    "label": "Something changed in my life",
    "fields": [
     {
      "arg": "p_event",
      "kind": "choice",
      "name": "p_event",
      "label": "What changed",
      "options": [
       "Marriage",
       "Divorce",
       "Birth or adoption",
       "My family lost other coverage",
       "My family gained other coverage",
       "A death in my family",
       "My hours changed",
       "Something else"
      ],
      "required": true
     },
     {
      "arg": "p_on",
      "kind": "date",
      "name": "p_on",
      "label": "The day it happened",
      "required": true
     }
    ]
   }
  ],
  "allowed": true,
  "private": true,
  "sections": [
   {
    "id": "choose-3f0d97cf-a17e-45fe-bbf4-6814ef2e3162",
    "rows": [
     {
      "id": "3f0d97cf-a17e-45fe-bbf4-6814ef2e3162:Medical",
      "tone": "warn",
      "facts": [
       [
        "Covers",
        "Robin Teacher (synthetic)"
       ]
      ],
      "title": "Medical",
      "value": "$400.00 a month",
      "detail": "Demo Health High Deductible, employee and children",
      "actions": [
       {
        "id": "choose",
        "args": {
         "p_kind": "Medical",
         "p_year": "3f0d97cf-a17e-45fe-bbf4-6814ef2e3162"
        },
        "call": "choose_my_benefit",
        "done": "Saved. Send your choices when you are finished.",
        "label": "Change",
        "fields": [
         {
          "as": "pair",
          "arg": "p_plan,p_covers",
          "kind": "choice",
          "name": "pick",
          "label": "Medical",
          "value": "c50d9844-b849-4da9-8980-5ecf04bdcb81|Employee and children",
          "options": [
           {
            "label": "Demo Health Copay, employee only: $190.00 a month",
            "value": "54dd6cf7-0c94-4535-ad96-c0c6bc5ade2e|Employee only"
           },
           {
            "label": "Demo Health Copay, employee and spouse: $995.00 a month",
            "value": "54dd6cf7-0c94-4535-ad96-c0c6bc5ade2e|Employee and spouse"
           },
           {
            "label": "Demo Health Copay, employee and children: $535.00 a month",
            "value": "54dd6cf7-0c94-4535-ad96-c0c6bc5ade2e|Employee and children"
           },
           {
            "label": "Demo Health Copay, employee and family: $1,390.00 a month",
            "value": "54dd6cf7-0c94-4535-ad96-c0c6bc5ade2e|Employee and family"
           },
           {
            "label": "Demo Health High Deductible, employee only: $105.00 a month",
            "value": "c50d9844-b849-4da9-8980-5ecf04bdcb81|Employee only"
           },
           {
            "label": "Demo Health High Deductible, employee and spouse: $800.00 a month",
            "value": "c50d9844-b849-4da9-8980-5ecf04bdcb81|Employee and spouse"
           },
           {
            "label": "Demo Health High Deductible, employee and children: $400.00 a month",
            "value": "c50d9844-b849-4da9-8980-5ecf04bdcb81|Employee and children"
           },
           {
            "label": "Demo Health High Deductible, employee and family: $1,145.00 a month",
            "value": "c50d9844-b849-4da9-8980-5ecf04bdcb81|Employee and family"
           },
           {
            "label": "No, thank you",
            "value": "none|"
           }
          ],
          "required": true
         },
         {
          "as": "flag",
          "arg": "p_leave",
          "item": "a9ccb35e-834d-40f9-bac8-c9f24a2e0429",
          "kind": "yesno",
          "name": "leave_a9ccb35e834d40f9bac8c9f24a2e0429",
          "label": "Leave Robin out",
          "value": "No",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "3f0d97cf-a17e-45fe-bbf4-6814ef2e3162:Dental",
      "tone": "warn",
      "facts": [],
      "title": "Dental",
      "detail": "Not chosen yet",
      "status": "To choose",
      "actions": [
       {
        "id": "choose",
        "args": {
         "p_kind": "Dental",
         "p_year": "3f0d97cf-a17e-45fe-bbf4-6814ef2e3162"
        },
        "call": "choose_my_benefit",
        "done": "Saved. Send your choices when you are finished.",
        "label": "Choose",
        "style": "primary",
        "fields": [
         {
          "as": "pair",
          "arg": "p_plan,p_covers",
          "kind": "choice",
          "name": "pick",
          "label": "Dental",
          "options": [
           {
            "label": "Demo Dental, employee only: $24.50 a month",
            "value": "1c1bb3ea-3284-455a-ad08-e46a1905c4a5|Employee only"
           },
           {
            "label": "Demo Dental, employee and family: $71.00 a month",
            "value": "1c1bb3ea-3284-455a-ad08-e46a1905c4a5|Employee and family"
           },
           {
            "label": "No, thank you",
            "value": "none|"
           }
          ],
          "required": true
         },
         {
          "as": "flag",
          "arg": "p_leave",
          "item": "a9ccb35e-834d-40f9-bac8-c9f24a2e0429",
          "kind": "yesno",
          "name": "leave_a9ccb35e834d40f9bac8c9f24a2e0429",
          "label": "Leave Robin out",
          "value": "No",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "3f0d97cf-a17e-45fe-bbf4-6814ef2e3162:Vision",
      "tone": "warn",
      "facts": [],
      "title": "Vision",
      "detail": "Not chosen yet",
      "status": "To choose",
      "actions": [
       {
        "id": "choose",
        "args": {
         "p_kind": "Vision",
         "p_year": "3f0d97cf-a17e-45fe-bbf4-6814ef2e3162"
        },
        "call": "choose_my_benefit",
        "done": "Saved. Send your choices when you are finished.",
        "label": "Choose",
        "style": "primary",
        "fields": [
         {
          "as": "pair",
          "arg": "p_plan,p_covers",
          "kind": "choice",
          "name": "pick",
          "label": "Vision",
          "options": [
           {
            "label": "Demo Vision, employee only: $7.40 a month",
            "value": "cc73ee55-3f78-4a6b-973a-d2a00bb21d13|Employee only"
           },
           {
            "label": "Demo Vision, employee and family: $19.60 a month",
            "value": "cc73ee55-3f78-4a6b-973a-d2a00bb21d13|Employee and family"
           },
           {
            "label": "No, thank you",
            "value": "none|"
           }
          ],
          "required": true
         },
         {
          "as": "flag",
          "arg": "p_leave",
          "item": "a9ccb35e-834d-40f9-bac8-c9f24a2e0429",
          "kind": "yesno",
          "name": "leave_a9ccb35e834d40f9bac8c9f24a2e0429",
          "label": "Leave Robin out",
          "value": "No",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "3f0d97cf-a17e-45fe-bbf4-6814ef2e3162:Health savings",
      "tone": "warn",
      "facts": [],
      "title": "Health savings",
      "detail": "Not chosen yet",
      "status": "To choose",
      "actions": [
       {
        "id": "choose",
        "args": {
         "p_kind": "Health savings",
         "p_year": "3f0d97cf-a17e-45fe-bbf4-6814ef2e3162"
        },
        "call": "choose_my_benefit",
        "done": "Saved. Send your choices when you are finished.",
        "label": "Choose",
        "style": "primary",
        "fields": [
         {
          "as": "pair",
          "arg": "p_plan,p_covers",
          "kind": "choice",
          "name": "pick",
          "label": "Health savings",
          "options": [
           {
            "label": "Demo Savings Account",
            "value": "ff5f9189-4951-4e85-b292-ab79367a3dc9|"
           },
           {
            "label": "No, thank you",
            "value": "none|"
           }
          ],
          "required": true
         },
         {
          "as": "number",
          "arg": "p_yearly",
          "help": "Up to $4,400.",
          "kind": "number",
          "name": "p_yearly",
          "label": "How much for the year",
          "required": false
         }
        ]
       }
      ]
     }
    ],
    "title": "Choose for February 2027 to January 2028",
    "footer": "It starts Feb 1, 2027. Send it by Jan 8, 2027. $400.00 a month comes from your pay."
   },
   {
    "rows": [
     {
      "id": 173,
      "facts": [
       [
        "Covers",
        "Robin Teacher (synthetic)"
       ],
       [
        "The district pays",
        "$425.00 a month"
       ]
      ],
      "title": "Medical",
      "value": "$375.00 a month",
      "detail": "Demo Health High Deductible, employee and children"
     },
     {
      "id": 174,
      "facts": [],
      "title": "Dental",
      "value": "$24.50 a month",
      "detail": "Demo Dental, employee only"
     },
     {
      "id": 175,
      "facts": [],
      "title": "Vision",
      "value": "$7.40 a month",
      "detail": "Demo Vision, employee only"
     },
     {
      "id": 176,
      "facts": [],
      "title": "Health savings",
      "detail": "No, thank you"
     }
    ],
    "empty": "Nothing through the district today.",
    "title": "What I have now"
   },
   {
    "rows": [
     {
      "id": "a9ccb35e-834d-40f9-bac8-c9f24a2e0429",
      "tone": "warn",
      "title": "Robin Teacher (synthetic)",
      "detail": "Child · born Jan 15, 2019",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "a9ccb35e-834d-40f9-bac8-c9f24a2e0429"
        },
        "call": "save_my_family",
        "done": "{say}",
        "intro": "They are covered, so Human Resources looks at a paper before this changes.",
        "label": "Correct it",
        "fields": [
         {
          "arg": "p_name",
          "kind": "text",
          "name": "p_name",
          "label": "Name",
          "value": "Robin Teacher (synthetic)",
          "required": true
         },
         {
          "arg": "p_relation",
          "kind": "choice",
          "name": "p_relation",
          "label": "They are my",
          "value": "Child",
          "options": [
           {
            "label": "Spouse",
            "value": "Spouse"
           },
           {
            "label": "Child",
            "value": "Child"
           }
          ],
          "required": true
         },
         {
          "arg": "p_born",
          "kind": "date",
          "name": "p_born",
          "label": "Birth date",
          "value": "2019-01-15",
          "required": true
         }
        ]
       },
       {
        "id": "off",
        "args": {
         "p_id": "a9ccb35e-834d-40f9-bac8-c9f24a2e0429"
        },
        "call": "take_off_my_family",
        "done": "Taken off.",
        "label": "Take off the list",
        "style": "destructive",
        "fields": [],
        "confirm": "Take them off your list?"
       }
      ]
     }
    ],
    "empty": "No one yet. Add your spouse and children here if you want to cover them.",
    "title": "My family",
    "footer": "Only you, Human Resources and the superintendent see this list. Never put a Social Security number on it."
   },
   {
    "rows": [
     {
      "id": "54dd6cf7-0c94-4535-ad96-c0c6bc5ade2e",
      "body": "$30 for a doctor visit from the first day. A higher price each month.",
      "facts": [
       [
        "Employee only",
        "$190.00 a month. The district pays $375.00"
       ],
       [
        "Employee and spouse",
        "$995.00 a month. The district pays $425.00"
       ],
       [
        "Employee and children",
        "$535.00 a month. The district pays $425.00"
       ],
       [
        "Employee and family",
        "$1,390.00 a month. The district pays $425.00"
       ]
      ],
      "title": "Demo Health Copay",
      "detail": "Medical · Practice Health (made up)"
     },
     {
      "id": "c50d9844-b849-4da9-8980-5ecf04bdcb81",
      "body": "You pay the first $3,500 yourself, then 30 percent. The lowest price, and it works with a savings account.",
      "facts": [
       [
        "Employee only",
        "$105.00 a month. The district pays $390.00"
       ],
       [
        "Employee and spouse",
        "$800.00 a month. The district pays $440.00"
       ],
       [
        "Employee and children",
        "$400.00 a month. The district pays $440.00"
       ],
       [
        "Employee and family",
        "$1,145.00 a month. The district pays $440.00"
       ]
      ],
      "title": "Demo Health High Deductible",
      "detail": "Medical · Practice Health (made up)"
     },
     {
      "id": "1c1bb3ea-3284-455a-ad08-e46a1905c4a5",
      "body": "Two cleanings a year at no cost.",
      "facts": [
       [
        "Employee only",
        "$24.50 a month"
       ],
       [
        "Employee and family",
        "$71.00 a month"
       ]
      ],
      "title": "Demo Dental",
      "detail": "Dental · Practice Dental (made up)"
     },
     {
      "id": "cc73ee55-3f78-4a6b-973a-d2a00bb21d13",
      "body": "An exam each year and $150 toward glasses.",
      "facts": [
       [
        "Employee only",
        "$7.40 a month"
       ],
       [
        "Employee and family",
        "$19.60 a month"
       ]
      ],
      "title": "Demo Vision",
      "detail": "Vision · Practice Vision (made up)"
     },
     {
      "id": "ff5f9189-4951-4e85-b292-ab79367a3dc9",
      "body": "Money you set aside before tax for care. It stays yours. Only with the high deductible plan.",
      "title": "Demo Savings Account",
      "detail": "Health savings · Demo Practice Bank"
     }
    ],
    "title": "About the plans"
   }
  ]
 },
 "campus/My job": {
  "ref": null,
  "intro": "Your contract, your job description, your years of service and your place on the pay plan.",
  "stack": "campus",
  "tiles": [
   {
    "label": "Contract",
    "value": "Probationary"
   },
   {
    "label": "Years counted",
    "value": "0",
    "detail": "4 being checked"
   },
   {
    "label": "First hired here",
    "value": "Dec 2, 2026"
   },
   {
    "label": "Pay plan",
    "value": "Teacher scale, step 0",
    "detail": "Teachers, librarians, counselors and nurses 2026-2027"
   }
  ],
  "screen": "My job",
  "actions": [
   {
    "id": "sign",
    "args": {
     "p_id": "1c29f3d2-aac2-4db6-baa4-ee58b59aa016"
    },
    "call": "answer_my_contract",
    "done": "Signed. Human Resources has it.",
    "intro": "Read it below first. Typing your name signs it.",
    "label": "Sign my contract",
    "style": "primary",
    "fields": [
     {
      "arg": "p_name",
      "kind": "text",
      "name": "p_name",
      "label": "Type your full name",
      "required": true
     }
    ]
   },
   {
    "id": "print-contract_paper",
    "args": {
     "p_id": "1c29f3d2-aac2-4db6-baa4-ee58b59aa016"
    },
    "call": "contract_paper",
    "kind": "print",
    "label": "Print my contract",
    "fields": []
   },
   {
    "id": "decline",
    "args": {
     "p_id": "1c29f3d2-aac2-4db6-baa4-ee58b59aa016"
    },
    "call": "answer_my_contract",
    "done": "Human Resources has your answer.",
    "label": "Turn it down",
    "style": "destructive",
    "fields": [
     {
      "arg": "p_no_why",
      "kind": "long",
      "name": "p_no_why",
      "label": "Why",
      "required": true
     }
    ],
    "confirm": "Turn down this contract? Human Resources is told today."
   },
   {
    "id": "jd",
    "args": {
     "p_version": "90ff04cc-ef01-477e-96d2-309f3e8f24c9"
    },
    "call": "sign_my_job_description",
    "done": "Signed.",
    "intro": "Read it below first. Signing says you have read it.",
    "label": "Sign my job description",
    "fields": [
     {
      "arg": "p_name",
      "kind": "text",
      "name": "p_name",
      "label": "Type your full name",
      "required": true
     }
    ]
   },
   {
    "id": "print-service_record_paper",
    "args": {
     "p_person": "d0000000-0000-0000-0000-000000000012"
    },
    "call": "service_record_paper",
    "kind": "print",
    "label": "Print my service record",
    "fields": []
   },
   {
    "id": "resign",
    "args": {},
    "call": "send_resignation",
    "done": "Sent to Human Resources.",
    "intro": "If you are under contract, the day you resign can matter. Ask Human Resources first if you aren't sure.",
    "label": "Resign or retire",
    "style": "destructive",
    "fields": [
     {
      "arg": "p_reason",
      "kind": "choice",
      "name": "p_reason",
      "label": "I am",
      "options": [
       {
        "label": "Resigning",
        "value": "Resignation"
       },
       {
        "label": "Retiring",
        "value": "Retirement"
       }
      ],
      "required": true
     },
     {
      "arg": "p_last_day",
      "kind": "date",
      "name": "p_last_day",
      "label": "My last day",
      "required": true
     },
     {
      "arg": "p_words",
      "kind": "long",
      "name": "p_words",
      "label": "Anything to say",
      "required": false
     }
    ],
    "confirm": "Send this to Human Resources? Your supervisor hears from them, not from this form."
   }
  ],
  "allowed": true,
  "private": true,
  "sections": [
   {
    "read": true,
    "rows": [
     {
      "id": "1c29f3d2-aac2-4db6-baa4-ee58b59aa016",
      "body": "Demo wording only. A real district uses its own contract, read by its counsel.\n\nDemo ISD (synthetic) employs Demo Teacher as Teacher, Grade 3 at Riverbend Elementary (demo) from Jun 27, 2027 to Jun 26, 2028, on a probationary contract.",
      "title": "Probationary contract",
      "detail": "Signed contracts are due Mar 23, 2027"
     }
    ],
    "title": "My contract for 2027-2028"
   },
   {
    "read": true,
    "rows": [
     {
      "id": "Title",
      "body": "Teacher, Elementary",
      "title": "Title"
     },
     {
      "id": "About the job",
      "body": "Teaches all core subjects to one elementary grade with a focus on early literacy and numeracy.",
      "title": "About the job"
     },
     {
      "id": "Essential duties",
      "body": "Plan and teach reading, writing, math, science and social studies. Use the district's reading assessments three times a year. Differentiate for every learner. Partner with families. Keep records.",
      "title": "Essential duties"
     },
     {
      "id": "Qualifications",
      "body": "Bachelor's degree. Texas Core Subjects EC-6 certificate (or eligible) and the Science of Teaching Reading exam.",
      "title": "Qualifications"
     },
     {
      "id": "Reports to",
      "body": "Campus principal",
      "title": "Reports to"
     }
    ],
    "title": "My job description",
    "footer": "Version 1. You haven't signed this version yet."
   },
   {
    "rows": [
     {
      "id": "312e9871-f670-4a9e-87a7-2aaf59526bdd",
      "tone": "warn",
      "title": "2025-2026, Lakeside Charter Schools (synthetic)",
      "detail": "Teacher, Grade 2 · 100% of the day · 180 days",
      "status": "Being checked"
     },
     {
      "id": "a62fe880-05a0-462d-b4e6-a60f8c7d53cd",
      "tone": "warn",
      "title": "2024-2025, Lakeside Charter Schools (synthetic)",
      "detail": "Teacher, Grade 2 · 100% of the day · 180 days",
      "status": "Being checked"
     },
     {
      "id": "3e5eef39-12df-471e-8ce1-e5f2cd184347",
      "tone": "warn",
      "title": "2023-2024, Lakeside Charter Schools (synthetic)",
      "detail": "Teacher, Grade 2 · 100% of the day · 180 days",
      "status": "Being checked"
     },
     {
      "id": "16bd2c81-080c-4217-a625-6d8aa76ba6b5",
      "tone": "warn",
      "title": "2022-2023, Lakeside Charter Schools (synthetic)",
      "detail": "Teacher, Grade 2 · 100% of the day · 180 days",
      "status": "Being checked"
     }
    ],
    "empty": "Nothing on it yet. Ask Human Resources if you worked in another district.",
    "title": "My service record",
    "footer": "Something missing or wrong? Tell Human Resources, and bring the record from your last district."
   }
  ]
 },
 "campus/Shop": {
  "ref": null,
  "intro": "Find it, add it, send it once. Each vendor gets its own request, with the prices filled in.",
  "sites": [],
  "stack": "campus",
  "tiles": [
   {
    "label": "In your cart",
    "value": "$298.70",
    "detail": "2 lines"
   },
   {
    "label": "Vendors with prices on file",
    "value": "3"
   }
  ],
  "screen": "Shop",
  "search": {
   "q": null,
   "prompt": "What do you need"
  },
  "actions": [
   {
    "id": "send",
    "args": {},
    "call": "send_cart",
    "done": "{say}",
    "label": "Send the cart",
    "style": "primary",
    "fields": [
     {
      "arg": "p_title",
      "help": "Your approver reads this first.",
      "kind": "text",
      "name": "p_title",
      "label": "What is it for",
      "required": true
     },
     {
      "arg": "p_department",
      "kind": "choice",
      "name": "p_department",
      "label": "Department",
      "value": "maintenance",
      "options": [
       {
        "label": "Maintenance",
        "value": "maintenance"
       },
       {
        "label": "Accounts Payable",
        "value": "accounts_payable"
       },
       {
        "label": "Board Services and Governance",
        "value": "board_services"
       },
       {
        "label": "Campus Services",
        "value": "campus_services"
       },
       {
        "label": "Communications",
        "value": "communications"
       },
       {
        "label": "Construction and Capital Projects",
        "value": "construction"
       },
       {
        "label": "Curriculum and Instruction",
        "value": "curriculum_instruction"
       },
       {
        "label": "Educator Effectiveness",
        "value": "educator_effectiveness"
       },
       {
        "label": "Energy Management",
        "value": "energy"
       },
       {
        "label": "Facility Rentals",
        "value": "facility_rentals"
       },
       {
        "label": "Federal Programs",
        "value": "federal_programs"
       },
       {
        "label": "Human Resources",
        "value": "human_resources"
       },
       {
        "label": "Information Technology",
        "value": "technology"
       },
       {
        "label": "Payroll",
        "value": "payroll"
       }
      ],
      "required": true
     }
    ]
   }
  ],
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "421fd9df-e68e-4949-8de9-a234737c26e8",
      "tone": "warn",
      "title": "Trash can liners, 55 gallon, case of 100",
      "value": "$63.50",
      "detail": "Bayou Janitorial Products (demo) · item LNR-55 · 2 case at $31.75",
      "actions": [
       {
        "id": "qty",
        "args": {
         "p_id": "421fd9df-e68e-4949-8de9-a234737c26e8"
        },
        "call": "change_cart_line",
        "done": "Changed.",
        "label": "Change",
        "fields": [
         {
          "as": "number",
          "arg": "p_qty",
          "kind": "number",
          "name": "p_qty",
          "label": "How many. Zero takes it out",
          "value": "2",
          "required": true
         }
        ]
       },
       {
        "id": "out",
        "args": {
         "p_id": "421fd9df-e68e-4949-8de9-a234737c26e8",
         "p_qty": 0
        },
        "call": "change_cart_line",
        "done": "Taken out.",
        "label": "Take out",
        "fields": []
       }
      ]
     },
     {
      "id": "7d58dc64-59cc-4adb-943f-3589d0abdcb0",
      "tone": "warn",
      "title": "Air filter, 20 by 25 by 2, MERV 13",
      "value": "$235.20",
      "detail": "Coastal HVAC Supply (demo) · item FLT-2025 · 24 each at $9.80",
      "actions": [
       {
        "id": "qty",
        "args": {
         "p_id": "7d58dc64-59cc-4adb-943f-3589d0abdcb0"
        },
        "call": "change_cart_line",
        "done": "Changed.",
        "label": "Change",
        "fields": [
         {
          "as": "number",
          "arg": "p_qty",
          "kind": "number",
          "name": "p_qty",
          "label": "How many. Zero takes it out",
          "value": "24",
          "required": true
         }
        ]
       },
       {
        "id": "out",
        "args": {
         "p_id": "7d58dc64-59cc-4adb-943f-3589d0abdcb0",
         "p_qty": 0
        },
        "call": "change_cart_line",
        "done": "Taken out.",
        "label": "Take out",
        "fields": []
       }
      ]
     }
    ],
    "title": "Your cart"
   },
   {
    "rows": [
     {
      "id": 10,
      "title": "Shop vacuum, 16 gallon",
      "value": "$189.00",
      "detail": "Lone Star School Supply (demo) · last time 2 each, Dec 23, 2026",
      "actions": [
       {
        "id": "again",
        "args": {
         "p_line": 10
        },
        "call": "buy_again",
        "done": "{say}",
        "label": "Add",
        "fields": [
         {
          "as": "number",
          "arg": "p_qty",
          "kind": "number",
          "name": "p_qty",
          "label": "How many",
          "value": "2",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": 11,
      "title": "Vacuum filter",
      "value": "$14.50",
      "detail": "Lone Star School Supply (demo) · last time 10 each, Dec 23, 2026",
      "actions": [
       {
        "id": "again",
        "args": {
         "p_line": 11
        },
        "call": "buy_again",
        "done": "{say}",
        "label": "Add",
        "fields": [
         {
          "as": "number",
          "arg": "p_qty",
          "kind": "number",
          "name": "p_qty",
          "label": "How many",
          "value": "10",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": 4,
      "title": "Circulating pump, 1/6 hp",
      "value": "$385.00",
      "detail": "Bayou Janitorial Products (demo) · last time 4 each, Dec 23, 2026",
      "actions": [
       {
        "id": "again",
        "args": {
         "p_line": 4
        },
        "call": "buy_again",
        "done": "{say}",
        "label": "Add",
        "fields": [
         {
          "as": "number",
          "arg": "p_qty",
          "kind": "number",
          "name": "p_qty",
          "label": "How many",
          "value": "4",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": 7,
      "title": "Entry mat, 4 x 10 ft",
      "value": "$145.00",
      "detail": "Bayou Janitorial Products (demo) · last time 16 each, Dec 23, 2026",
      "actions": [
       {
        "id": "again",
        "args": {
         "p_line": 7
        },
        "call": "buy_again",
        "done": "{say}",
        "label": "Add",
        "fields": [
         {
          "as": "number",
          "arg": "p_qty",
          "kind": "number",
          "name": "p_qty",
          "label": "How many",
          "value": "16",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": 5,
      "title": "Floor finish, 5 gallon",
      "value": "$62.50",
      "detail": "Bayou Janitorial Products (demo) · last time 20 pail, Dec 23, 2026",
      "actions": [
       {
        "id": "again",
        "args": {
         "p_line": 5
        },
        "call": "buy_again",
        "done": "{say}",
        "label": "Add",
        "fields": [
         {
          "as": "number",
          "arg": "p_qty",
          "kind": "number",
          "name": "p_qty",
          "label": "How many",
          "value": "20",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": 6,
      "title": "Mop heads, 24 oz",
      "value": "$41.25",
      "detail": "Bayou Janitorial Products (demo) · last time 12 box, Dec 23, 2026",
      "actions": [
       {
        "id": "again",
        "args": {
         "p_line": 6
        },
        "call": "buy_again",
        "done": "{say}",
        "label": "Add",
        "fields": [
         {
          "as": "number",
          "arg": "p_qty",
          "kind": "number",
          "name": "p_qty",
          "label": "How many",
          "value": "12",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": 9,
      "title": "Scrub brush, 20 inch",
      "value": "$94.00",
      "detail": "Bayou Janitorial Products (demo) · last time 6 each, Dec 23, 2026",
      "actions": [
       {
        "id": "again",
        "args": {
         "p_line": 9
        },
        "call": "buy_again",
        "done": "{say}",
        "label": "Add",
        "fields": [
         {
          "as": "number",
          "arg": "p_qty",
          "kind": "number",
          "name": "p_qty",
          "label": "How many",
          "value": "6",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": 8,
      "title": "Walk-behind floor scrubber",
      "value": "$7,100.00",
      "detail": "Bayou Janitorial Products (demo) · last time 3 each, Dec 23, 2026",
      "actions": [
       {
        "id": "again",
        "args": {
         "p_line": 8
        },
        "call": "buy_again",
        "done": "{say}",
        "label": "Add",
        "fields": [
         {
          "as": "number",
          "arg": "p_qty",
          "kind": "number",
          "name": "p_qty",
          "label": "How many",
          "value": "3",
          "required": true
         }
        ]
       }
      ]
     }
    ],
    "empty": "What you buy shows here, ready to buy again.",
    "title": "Buy again"
   }
  ]
 },
 "campus/Staffing": {
  "ref": null,
  "intro": "Who you want back next year, and the positions you have asked for.",
  "stack": "campus",
  "tiles": [
   {
    "label": "Left to recommend",
    "value": "0",
    "detail": "Due Jan 13, 2027"
   },
   {
    "label": "Recommended",
    "value": "3"
   }
  ],
  "screen": "Staffing",
  "actions": [
   {
    "id": "ask",
    "args": {},
    "call": "request_position",
    "done": "Sent.",
    "intro": "The business office checks the money, then Human Resources answers.",
    "label": "Ask for a position",
    "fields": [
     {
      "arg": "p.title",
      "kind": "text",
      "name": "title",
      "label": "Position",
      "required": true
     },
     {
      "arg": "p.why",
      "kind": "long",
      "name": "why",
      "label": "Why it is needed",
      "required": true
     },
     {
      "arg": "p.campus",
      "kind": "choice",
      "name": "campus",
      "none": "Not at a campus",
      "label": "Campus",
      "value": "03c57036-50b7-4809-885e-6fb75251d2f3",
      "options": [
       {
        "label": "Central warehouse (demo)",
        "value": "1c0962e5-88b2-4ba8-88df-13351043088f"
       },
       {
        "label": "Cypress Creek Elementary (demo)",
        "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a"
       },
       {
        "label": "Founders High (demo)",
        "value": "99fec84f-2cb4-4784-8138-863c17516717"
       },
       {
        "label": "Lakeview Middle (demo)",
        "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3"
       },
       {
        "label": "Oak Park Middle (demo)",
        "value": "64fcc9a9-bf61-4880-886c-83eaecac53fb"
       },
       {
        "label": "Pecan Grove Elementary (demo)",
        "value": "62748a1d-f082-4455-9524-eb3210312f08"
       },
       {
        "label": "Riverbend Elementary (demo)",
        "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
       },
       {
        "label": "Technology depot (demo)",
        "value": "b527896b-c5ed-40f4-992c-8a635b64566c"
       }
      ],
      "required": false
     },
     {
      "as": "int",
      "arg": "p.how_many",
      "kind": "number",
      "name": "how_many",
      "label": "How many",
      "value": "1",
      "required": false
     },
     {
      "as": "number",
      "arg": "p.fte",
      "help": "1 is full time, 0.5 is half.",
      "kind": "number",
      "name": "fte",
      "label": "Share of a full job",
      "value": "1",
      "required": false
     },
     {
      "arg": "p.pay_grade",
      "kind": "choice",
      "name": "pay_grade",
      "label": "Pay grade",
      "options": [
       {
        "label": "Admin 2",
        "value": "Admin 2"
       },
       {
        "label": "Admin 5",
        "value": "Admin 5"
       },
       {
        "label": "Admin 6",
        "value": "Admin 6"
       },
       {
        "label": "Admin 7",
        "value": "Admin 7"
       },
       {
        "label": "Aide 2",
        "value": "Aide 2"
       },
       {
        "label": "Auxiliary 1",
        "value": "Auxiliary 1"
       },
       {
        "label": "Auxiliary 2",
        "value": "Auxiliary 2"
       },
       {
        "label": "Auxiliary 3",
        "value": "Auxiliary 3"
       },
       {
        "label": "Clerical 3",
        "value": "Clerical 3"
       },
       {
        "label": "Executive",
        "value": "Executive"
       },
       {
        "label": "Paraprofessional 2",
        "value": "Paraprofessional 2"
       },
       {
        "label": "Teacher scale",
        "value": "Teacher scale"
       },
       {
        "label": "Teacher scale + coaching",
        "value": "Teacher scale + coaching"
       }
      ],
      "required": false
     },
     {
      "arg": "p.calendar_code",
      "kind": "choice",
      "name": "calendar_code",
      "label": "Work calendar",
      "options": [
       {
        "label": "12-month staff, 260 days (holidays paid)",
        "value": "260JUL"
       },
       {
        "label": "Campus administrators, 226 days",
        "value": "226JUL"
       },
       {
        "label": "Teachers, 187 days",
        "value": "187SEP"
       }
      ],
      "required": false
     },
     {
      "arg": "p.needed_by",
      "kind": "date",
      "name": "needed_by",
      "label": "Needed by",
      "required": false
     }
    ]
   }
  ],
  "allowed": true,
  "private": true,
  "sections": [
   {
    "rows": [
     {
      "id": "1c29f3d2-aac2-4db6-baa4-ee58b59aa016",
      "tone": "ok",
      "facts": [
       [
        "Human Resources agreed",
        "Dec 23, 2026"
       ]
      ],
      "title": "Demo Teacher",
      "detail": "Teacher, Grade 3 · Probationary · Ends Jun 26, 2027",
      "status": "Renew"
     },
     {
      "id": "59035513-6ee0-4687-b918-fa2e6f6ab387",
      "tone": "ok",
      "facts": [
       [
        "Human Resources agreed",
        "Dec 23, 2026"
       ]
      ],
      "title": "Jordan Patel (synthetic)",
      "detail": "Teacher, Grade 4 · Term · Ends Jun 26, 2027",
      "status": "Renew"
     },
     {
      "id": "17cee61a-134d-4360-9b03-04d4091e213c",
      "tone": "ok",
      "facts": [
       [
        "Human Resources agreed",
        "Dec 23, 2026"
       ],
       [
        "Signed",
        "Dec 22, 2026, 6:00 AM"
       ]
      ],
      "title": "Sam Rivera (synthetic)",
      "detail": "Teacher, Special Education · Term · Ends Jun 26, 2027",
      "status": "Renew"
     }
    ],
    "empty": "Nobody you supervise has a contract that runs out.",
    "title": "Contracts for 2027-2028"
   },
   {
    "rows": [
     {
      "id": "67de5f33-f974-4e2b-859a-09ce0bca0cd0",
      "tone": "warn",
      "facts": [
       [
        "Why",
        "Two grade 4 classes are over 22 students and 31 more enrolled since August (demo)."
       ],
       [
        "Share of a full job",
        "1"
       ],
       [
        "Pay grade",
        "Teacher scale"
       ],
       [
        "Needed by",
        "Aug 10, 2027"
       ],
       [
        "Asked for by",
        "Maya Ellison, Dec 23, 2026"
       ],
       [
        "A year",
        "$127,800 at the middle of the pay grade, before benefits"
       ]
      ],
      "title": "2 of Teacher, Grade 4",
      "detail": "Riverbend Elementary (demo) · Asked Dec 23, 2026",
      "status": "Waiting on the business office",
      "actions": [
       {
        "id": "back",
        "args": {
         "p_id": "67de5f33-f974-4e2b-859a-09ce0bca0cd0"
        },
        "call": "take_back_position_request",
        "done": "Taken back.",
        "label": "Take it back",
        "fields": [],
        "confirm": "Take this request back?"
       }
      ]
     }
    ],
    "empty": "None yet.",
    "title": "Positions you asked for"
   }
  ]
 },
 "hr/Benefits": {
  "ref": null,
  "intro": "February 2027 to January 2028: what each plan costs, and what employees chose.",
  "stack": "hr",
  "tiles": [
   {
    "label": "Answered",
    "value": "15 of 27"
   },
   {
    "tone": "warn",
    "label": "To check",
    "value": "11"
   },
   {
    "label": "The district pays, a month",
    "value": "$1,935"
   },
   {
    "label": "Sign-up",
    "value": "Ends Jan 8, 2027"
   }
  ],
  "screen": "Benefits",
  "actions": [
   {
    "id": "year",
    "args": {
     "p_id": null
    },
    "call": "save_benefit_year",
    "done": "Added.",
    "intro": "Last year's plans come along at the same prices, so you only change what is different.",
    "label": "Start another plan year",
    "fields": [
     {
      "arg": "p_name",
      "help": "Like 2026-2027.",
      "kind": "text",
      "name": "p_name",
      "label": "Name",
      "required": true
     },
     {
      "arg": "p_starts",
      "kind": "date",
      "name": "p_starts",
      "label": "Benefits start",
      "required": true
     },
     {
      "arg": "p_ends",
      "kind": "date",
      "name": "p_ends",
      "label": "Benefits end",
      "required": true
     },
     {
      "arg": "p_from",
      "kind": "date",
      "name": "p_from",
      "label": "Sign-up opens",
      "required": true
     },
     {
      "arg": "p_to",
      "kind": "date",
      "name": "p_to",
      "label": "Sign-up ends",
      "required": true
     },
     {
      "as": "int",
      "arg": "p_days",
      "help": "Your plan papers give the number.",
      "kind": "number",
      "name": "p_days",
      "label": "Days to choose when hired, or after a life event",
      "required": true
     },
     {
      "arg": "p_new_hire",
      "kind": "choice",
      "name": "p_new_hire",
      "label": "A new employee's benefits start",
      "value": "The first of the next month",
      "options": [
       "The first of the next month",
       "The day they start"
      ],
      "required": true
     },
     {
      "arg": "p_cover_ends",
      "kind": "choice",
      "name": "p_cover_ends",
      "label": "When someone leaves, coverage lasts until",
      "value": "The end of that month",
      "options": [
       "The end of that month",
       "The last day worked"
      ],
      "required": true
     },
     {
      "arg": "p_no_answer",
      "kind": "choice",
      "name": "p_no_answer",
      "label": "Someone who doesn't answer",
      "value": "Keep what they have",
      "options": [
       {
        "label": "Keeps what they have",
        "value": "Keep what they have"
       },
       {
        "label": "Goes without",
        "value": "No coverage"
       }
      ],
      "required": true
     },
     {
      "arg": "p_words",
      "help": "Your counsel or benefits adviser gives you these. They say the person agrees to the deductions and that what they told you is true.",
      "kind": "long",
      "name": "p_words",
      "label": "What people agree to when they send it",
      "required": false
     }
    ]
   },
   {
    "id": "dates",
    "args": {
     "p_id": "3f0d97cf-a17e-45fe-bbf4-6814ef2e3162"
    },
    "call": "save_benefit_year",
    "done": "Saved.",
    "label": "Change when sign-up ends",
    "fields": [
     {
      "arg": "p_name",
      "help": "Like 2026-2027.",
      "kind": "text",
      "name": "p_name",
      "label": "Name",
      "value": "February 2027 to January 2028",
      "required": true
     },
     {
      "arg": "p_starts",
      "kind": "date",
      "name": "p_starts",
      "label": "Benefits start",
      "value": "2027-02-01",
      "required": true
     },
     {
      "arg": "p_ends",
      "kind": "date",
      "name": "p_ends",
      "label": "Benefits end",
      "value": "2028-01-31",
      "required": true
     },
     {
      "arg": "p_from",
      "kind": "date",
      "name": "p_from",
      "label": "Sign-up opens",
      "value": "2026-12-18",
      "required": true
     },
     {
      "arg": "p_to",
      "kind": "date",
      "name": "p_to",
      "label": "Sign-up ends",
      "value": "2027-01-08",
      "required": true
     },
     {
      "as": "int",
      "arg": "p_days",
      "help": "Your plan papers give the number.",
      "kind": "number",
      "name": "p_days",
      "label": "Days to choose when hired, or after a life event",
      "value": "31",
      "required": true
     },
     {
      "arg": "p_new_hire",
      "kind": "choice",
      "name": "p_new_hire",
      "label": "A new employee's benefits start",
      "value": "The day they start",
      "options": [
       "The first of the next month",
       "The day they start"
      ],
      "required": true
     },
     {
      "arg": "p_cover_ends",
      "kind": "choice",
      "name": "p_cover_ends",
      "label": "When someone leaves, coverage lasts until",
      "value": "The end of that month",
      "options": [
       "The end of that month",
       "The last day worked"
      ],
      "required": true
     },
     {
      "arg": "p_no_answer",
      "kind": "choice",
      "name": "p_no_answer",
      "label": "Someone who doesn't answer",
      "value": "Keep what they have",
      "options": [
       {
        "label": "Keeps what they have",
        "value": "Keep what they have"
       },
       {
        "label": "Goes without",
        "value": "No coverage"
       }
      ],
      "required": true
     },
     {
      "arg": "p_words",
      "help": "Your counsel or benefits adviser gives you these. They say the person agrees to the deductions and that what they told you is true.",
      "kind": "long",
      "name": "p_words",
      "label": "What people agree to when they send it",
      "value": "I choose these benefits and agree that my part of the cost comes out of my pay each check. What I said about my family is true. (Demo wording only; a district's counsel writes its own.)",
      "required": false
     }
    ]
   },
   {
    "id": "plain",
    "args": {
     "p_year": "3f0d97cf-a17e-45fe-bbf4-6814ef2e3162"
    },
    "call": "accept_plain_benefits",
    "done": "{say}",
    "label": "Accept the 10 that need no paper",
    "style": "primary",
    "fields": [],
    "confirm": "Accept them all? Their deductions start by themselves. Life events and new family members stay for you to look at."
   }
  ],
  "allowed": true,
  "private": true,
  "sections": [
   {
    "rows": [
     {
      "id": "2414585e-ca49-4173-827d-58f8d63fa123",
      "tone": "warn",
      "facts": [
       [
        "Medical",
        "Demo Health High Deductible, employee and children: Min Kim (synthetic), Jae Kim (synthetic)"
       ],
       [
        "Dental",
        "Demo Dental, employee only"
       ],
       [
        "Vision",
        "Demo Vision, employee only"
       ],
       [
        "Health savings",
        "No, thank you"
       ],
       [
        "No paper seen yet for",
        "Jae Kim (synthetic)"
       ]
      ],
      "title": "Grace Kim",
      "value": "$406.90 a month",
      "detail": "Birth or adoption, Dec 18, 2026 · starts Dec 18, 2026 · February 2026 to January 2027 · sent Dec 24, 2026",
      "status": "Paper needed",
      "actions": [
       {
        "id": "yes",
        "args": {
         "p_id": "2414585e-ca49-4173-827d-58f8d63fa123",
         "p_yes": true
        },
        "call": "check_benefits",
        "done": "Accepted. Payroll's deductions follow.",
        "label": "Accept",
        "style": "primary",
        "fields": [
         {
          "arg": "p_seen",
          "help": "Like a birth certificate. Leave its number out, and don't keep a copy here.",
          "kind": "text",
          "name": "p_seen",
          "label": "What paper did you see?",
          "required": true
         },
         {
          "arg": "p_starts",
          "kind": "date",
          "name": "p_starts",
          "label": "Starts",
          "value": "2026-12-18",
          "required": true
         }
        ]
       },
       {
        "id": "no",
        "args": {
         "p_id": "2414585e-ca49-4173-827d-58f8d63fa123",
         "p_yes": false
        },
        "call": "check_benefits",
        "done": "Sent back.",
        "label": "Send it back",
        "fields": [
         {
          "arg": "p_why",
          "kind": "long",
          "name": "p_why",
          "label": "What to fix or bring",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "385b8d65-70a4-4e39-858f-04e9bdc003db",
      "tone": "warn",
      "facts": [
       [
        "Medical",
        "Demo Health Copay, employee only"
       ],
       [
        "Dental",
        "Demo Dental, employee only"
       ],
       [
        "Vision",
        "Demo Vision, employee only"
       ],
       [
        "Health savings",
        "No, thank you"
       ]
      ],
      "title": "Ray Thompson",
      "value": "$221.90 a month",
      "detail": "Sign-up · starts Feb 1, 2027 · sent Dec 18, 2026",
      "actions": [
       {
        "id": "yes",
        "args": {
         "p_id": "385b8d65-70a4-4e39-858f-04e9bdc003db",
         "p_yes": true
        },
        "call": "check_benefits",
        "done": "Accepted. Payroll's deductions follow.",
        "label": "Accept",
        "style": "primary",
        "fields": []
       },
       {
        "id": "no",
        "args": {
         "p_id": "385b8d65-70a4-4e39-858f-04e9bdc003db",
         "p_yes": false
        },
        "call": "check_benefits",
        "done": "Sent back.",
        "label": "Send it back",
        "fields": [
         {
          "arg": "p_why",
          "kind": "long",
          "name": "p_why",
          "label": "What to fix or bring",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "294c2887-8834-4c91-b7ee-d628d13d1a8e",
      "tone": "warn",
      "facts": [
       [
        "Medical",
        "Demo Health Copay, employee only"
       ],
       [
        "Dental",
        "No, thank you"
       ],
       [
        "Vision",
        "No, thank you"
       ],
       [
        "Health savings",
        "No, thank you"
       ]
      ],
      "title": "Dana Whitfield",
      "value": "$190.00 a month",
      "detail": "Sign-up · starts Feb 1, 2027 · sent Dec 19, 2026",
      "actions": [
       {
        "id": "yes",
        "args": {
         "p_id": "294c2887-8834-4c91-b7ee-d628d13d1a8e",
         "p_yes": true
        },
        "call": "check_benefits",
        "done": "Accepted. Payroll's deductions follow.",
        "label": "Accept",
        "style": "primary",
        "fields": []
       },
       {
        "id": "no",
        "args": {
         "p_id": "294c2887-8834-4c91-b7ee-d628d13d1a8e",
         "p_yes": false
        },
        "call": "check_benefits",
        "done": "Sent back.",
        "label": "Send it back",
        "fields": [
         {
          "arg": "p_why",
          "kind": "long",
          "name": "p_why",
          "label": "What to fix or bring",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "0c7acdf1-617b-4307-b2e4-354009169c63",
      "tone": "warn",
      "facts": [
       [
        "Medical",
        "Demo Health Copay, employee only"
       ],
       [
        "Dental",
        "Demo Dental, employee only"
       ],
       [
        "Vision",
        "Demo Vision, employee only"
       ],
       [
        "Health savings",
        "No, thank you"
       ]
      ],
      "title": "Rosa Mendez",
      "value": "$221.90 a month",
      "detail": "Sign-up · starts Feb 1, 2027 · sent Dec 20, 2026",
      "actions": [
       {
        "id": "yes",
        "args": {
         "p_id": "0c7acdf1-617b-4307-b2e4-354009169c63",
         "p_yes": true
        },
        "call": "check_benefits",
        "done": "Accepted. Payroll's deductions follow.",
        "label": "Accept",
        "style": "primary",
        "fields": []
       },
       {
        "id": "no",
        "args": {
         "p_id": "0c7acdf1-617b-4307-b2e4-354009169c63",
         "p_yes": false
        },
        "call": "check_benefits",
        "done": "Sent back.",
        "label": "Send it back",
        "fields": [
         {
          "arg": "p_why",
          "kind": "long",
          "name": "p_why",
          "label": "What to fix or bring",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "cdc8a223-b497-4482-a20a-0b276a71a487",
      "tone": "warn",
      "facts": [
       [
        "Medical",
        "Demo Health High Deductible, employee only"
       ],
       [
        "Health savings",
        "Demo Savings Account, $1,200 a year"
       ],
       [
        "Dental",
        "No, thank you"
       ],
       [
        "Vision",
        "No, thank you"
       ]
      ],
      "title": "Aaron Fisher",
      "value": "$205.00 a month",
      "detail": "Sign-up · starts Feb 1, 2027 · sent Dec 20, 2026",
      "actions": [
       {
        "id": "yes",
        "args": {
         "p_id": "cdc8a223-b497-4482-a20a-0b276a71a487",
         "p_yes": true
        },
        "call": "check_benefits",
        "done": "Accepted. Payroll's deductions follow.",
        "label": "Accept",
        "style": "primary",
        "fields": []
       },
       {
        "id": "no",
        "args": {
         "p_id": "cdc8a223-b497-4482-a20a-0b276a71a487",
         "p_yes": false
        },
        "call": "check_benefits",
        "done": "Sent back.",
        "label": "Send it back",
        "fields": [
         {
          "arg": "p_why",
          "kind": "long",
          "name": "p_why",
          "label": "What to fix or bring",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "d178a940-946b-4b91-afb8-6e17fc9b98d7",
      "tone": "warn",
      "facts": [
       [
        "Medical",
        "Demo Health Copay, employee only"
       ],
       [
        "Dental",
        "Demo Dental, employee only"
       ],
       [
        "Vision",
        "Demo Vision, employee only"
       ],
       [
        "Health savings",
        "No, thank you"
       ]
      ],
      "title": "Hannah Lee",
      "value": "$221.90 a month",
      "detail": "Sign-up · starts Feb 1, 2027 · sent Dec 21, 2026",
      "actions": [
       {
        "id": "yes",
        "args": {
         "p_id": "d178a940-946b-4b91-afb8-6e17fc9b98d7",
         "p_yes": true
        },
        "call": "check_benefits",
        "done": "Accepted. Payroll's deductions follow.",
        "label": "Accept",
        "style": "primary",
        "fields": []
       },
       {
        "id": "no",
        "args": {
         "p_id": "d178a940-946b-4b91-afb8-6e17fc9b98d7",
         "p_yes": false
        },
        "call": "check_benefits",
        "done": "Sent back.",
        "label": "Send it back",
        "fields": [
         {
          "arg": "p_why",
          "kind": "long",
          "name": "p_why",
          "label": "What to fix or bring",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "8bb3afa7-db99-4b53-9226-020ea2f3cc8c",
      "tone": "warn",
      "facts": [
       [
        "Medical",
        "Demo Health High Deductible, employee only"
       ],
       [
        "Dental",
        "No, thank you"
       ],
       [
        "Vision",
        "No, thank you"
       ],
       [
        "Health savings",
        "No, thank you"
       ]
      ],
      "title": "Tyrell Brooks",
      "value": "$105.00 a month",
      "detail": "Sign-up · starts Feb 1, 2027 · sent Dec 21, 2026",
      "actions": [
       {
        "id": "yes",
        "args": {
         "p_id": "8bb3afa7-db99-4b53-9226-020ea2f3cc8c",
         "p_yes": true
        },
        "call": "check_benefits",
        "done": "Accepted. Payroll's deductions follow.",
        "label": "Accept",
        "style": "primary",
        "fields": []
       },
       {
        "id": "no",
        "args": {
         "p_id": "8bb3afa7-db99-4b53-9226-020ea2f3cc8c",
         "p_yes": false
        },
        "call": "check_benefits",
        "done": "Sent back.",
        "label": "Send it back",
        "fields": [
         {
          "arg": "p_why",
          "kind": "long",
          "name": "p_why",
          "label": "What to fix or bring",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "7adf91b0-0f8b-4ec0-9ad7-89f361b0cbc9",
      "tone": "warn",
      "facts": [
       [
        "Medical",
        "Demo Health Copay, employee and children: Min Kim (synthetic)"
       ],
       [
        "Dental",
        "Demo Dental, employee only"
       ],
       [
        "Vision",
        "Demo Vision, employee only"
       ],
       [
        "Health savings",
        "No, thank you"
       ]
      ],
      "title": "Grace Kim",
      "value": "$566.90 a month",
      "detail": "Sign-up · starts Feb 1, 2027 · sent Dec 22, 2026",
      "actions": [
       {
        "id": "yes",
        "args": {
         "p_id": "7adf91b0-0f8b-4ec0-9ad7-89f361b0cbc9",
         "p_yes": true
        },
        "call": "check_benefits",
        "done": "Accepted. Payroll's deductions follow.",
        "label": "Accept",
        "style": "primary",
        "fields": []
       },
       {
        "id": "no",
        "args": {
         "p_id": "7adf91b0-0f8b-4ec0-9ad7-89f361b0cbc9",
         "p_yes": false
        },
        "call": "check_benefits",
        "done": "Sent back.",
        "label": "Send it back",
        "fields": [
         {
          "arg": "p_why",
          "kind": "long",
          "name": "p_why",
          "label": "What to fix or bring",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "9f208101-ea61-459c-9efe-9133c295fd6d",
      "tone": "warn",
      "facts": [
       [
        "Medical",
        "Demo Health High Deductible, employee and spouse: Mateo Ortiz (synthetic)"
       ],
       [
        "Dental",
        "No, thank you"
       ],
       [
        "Vision",
        "No, thank you"
       ],
       [
        "Health savings",
        "No, thank you"
       ]
      ],
      "title": "Lena Ortiz",
      "value": "$800.00 a month",
      "detail": "Sign-up · starts Feb 1, 2027 · sent Dec 22, 2026",
      "actions": [
       {
        "id": "yes",
        "args": {
         "p_id": "9f208101-ea61-459c-9efe-9133c295fd6d",
         "p_yes": true
        },
        "call": "check_benefits",
        "done": "Accepted. Payroll's deductions follow.",
        "label": "Accept",
        "style": "primary",
        "fields": []
       },
       {
        "id": "no",
        "args": {
         "p_id": "9f208101-ea61-459c-9efe-9133c295fd6d",
         "p_yes": false
        },
        "call": "check_benefits",
        "done": "Sent back.",
        "label": "Send it back",
        "fields": [
         {
          "arg": "p_why",
          "kind": "long",
          "name": "p_why",
          "label": "What to fix or bring",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "9452580e-1f74-4279-8462-33a45b8d6f37",
      "tone": "warn",
      "facts": [
       [
        "Medical",
        "Demo Health High Deductible, employee only"
       ],
       [
        "Dental",
        "Demo Dental, employee only"
       ],
       [
        "Vision",
        "Demo Vision, employee only"
       ],
       [
        "Health savings",
        "Demo Savings Account, $1,200 a year"
       ]
      ],
      "title": "Demo HR Specialist",
      "value": "$236.90 a month",
      "detail": "Sign-up · starts Feb 1, 2027 · sent Dec 23, 2026",
      "actions": [
       {
        "id": "yes",
        "args": {
         "p_id": "9452580e-1f74-4279-8462-33a45b8d6f37",
         "p_yes": true
        },
        "call": "check_benefits",
        "done": "Accepted. Payroll's deductions follow.",
        "label": "Accept",
        "style": "primary",
        "fields": []
       },
       {
        "id": "no",
        "args": {
         "p_id": "9452580e-1f74-4279-8462-33a45b8d6f37",
         "p_yes": false
        },
        "call": "check_benefits",
        "done": "Sent back.",
        "label": "Send it back",
        "fields": [
         {
          "arg": "p_why",
          "kind": "long",
          "name": "p_why",
          "label": "What to fix or bring",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "ebc5cdfa-2646-4a29-adaa-a814461e4e47",
      "tone": "warn",
      "facts": [
       [
        "Medical",
        "Demo Health High Deductible, employee only"
       ],
       [
        "Dental",
        "Demo Dental, employee only"
       ],
       [
        "Vision",
        "Demo Vision, employee only"
       ],
       [
        "Health savings",
        "No, thank you"
       ]
      ],
      "title": "Demo HR Chief",
      "value": "$136.90 a month",
      "detail": "Sign-up · starts Feb 1, 2027 · sent Dec 24, 2026",
      "actions": [
       {
        "id": "yes",
        "args": {
         "p_id": "ebc5cdfa-2646-4a29-adaa-a814461e4e47",
         "p_yes": true
        },
        "call": "check_benefits",
        "done": "Accepted. Payroll's deductions follow.",
        "label": "Accept",
        "style": "primary",
        "fields": []
       },
       {
        "id": "no",
        "args": {
         "p_id": "ebc5cdfa-2646-4a29-adaa-a814461e4e47",
         "p_yes": false
        },
        "call": "check_benefits",
        "done": "Sent back.",
        "label": "Send it back",
        "fields": [
         {
          "arg": "p_why",
          "kind": "long",
          "name": "p_why",
          "label": "What to fix or bring",
          "required": true
         }
        ]
       }
      ]
     }
    ],
    "empty": "Nothing is waiting.",
    "title": "To check"
   },
   {
    "rows": [
     {
      "id": "d2000000-0000-0000-0000-000000000005",
      "title": "Bettye Morales",
      "detail": "Not started · hired Nov 14, 2022"
     },
     {
      "id": "d2000000-0000-0000-0000-000000000001",
      "title": "Carmen Ruiz",
      "detail": "Not started · hired Dec 25, 2016"
     },
     {
      "id": "d1000000-0000-0000-0000-000000000013",
      "title": "David Chen",
      "detail": "Not started · hired Feb 13, 2017"
     },
     {
      "id": "d0000000-0000-0000-0000-00000000000f",
      "title": "Demo HR Director",
      "detail": "Not started · hired Oct 10, 2021"
     },
     {
      "id": "d0000000-0000-0000-0000-000000000013",
      "title": "Demo Instructional Aide",
      "detail": "Not started · hired Jul 6, 2025"
     },
     {
      "id": "d0000000-0000-0000-0000-000000000012",
      "title": "Demo Teacher",
      "detail": "Started, not sent · hired Dec 2, 2026"
     },
     {
      "id": "d1000000-0000-0000-0000-000000000011",
      "title": "Elena Vasquez",
      "detail": "Not started · hired Jan 13, 2027"
     },
     {
      "id": "d1000000-0000-0000-0000-000000000004",
      "title": "Jordan Patel",
      "detail": "Not started · hired Jun 2, 2023"
     },
     {
      "id": "d1000000-0000-0000-0000-000000000002",
      "title": "Marcus Webb",
      "detail": "Not started · hired Nov 14, 2022"
     },
     {
      "id": "d1000000-0000-0000-0000-000000000001",
      "title": "Maya Ellison",
      "detail": "Not started · hired May 28, 2020"
     },
     {
      "id": "d1000000-0000-0000-0000-000000000008",
      "title": "Omar Haddad",
      "detail": "Not started · hired May 2, 2025"
     },
     {
      "id": "d1000000-0000-0000-0000-000000000003",
      "title": "Renee Castillo",
      "detail": "Not started · hired Jun 28, 2018"
     }
    ],
    "empty": "Everyone has answered.",
    "title": "Haven't answered",
    "footer": "It is on each person's My day until they send it."
   },
   {
    "rows": [
     {
      "id": "54dd6cf7-0c94-4535-ad96-c0c6bc5ade2e",
      "body": "$30 for a doctor visit from the first day. A higher price each month.",
      "facts": [
       [
        "Employee only",
        "$190.00 from pay, $375.00 from the district"
       ],
       [
        "Employee and spouse",
        "$995.00 from pay, $425.00 from the district"
       ],
       [
        "Employee and children",
        "$535.00 from pay, $425.00 from the district"
       ],
       [
        "Employee and family",
        "$1,390.00 from pay, $425.00 from the district"
       ],
       [
        "For the 1095-C",
        "meets minimum value"
       ]
      ],
      "title": "Demo Health Copay",
      "value": "1 person",
      "detail": "Medical · Practice Health (made up) · full time only · code HEALTH",
      "actions": []
     },
     {
      "id": "c50d9844-b849-4da9-8980-5ecf04bdcb81",
      "body": "You pay the first $3,500 yourself, then 30 percent. The lowest price, and it works with a savings account.",
      "facts": [
       [
        "Employee only",
        "$105.00 from pay, $390.00 from the district"
       ],
       [
        "Employee and spouse",
        "$800.00 from pay, $440.00 from the district"
       ],
       [
        "Employee and children",
        "$400.00 from pay, $440.00 from the district"
       ],
       [
        "Employee and family",
        "$1,145.00 from pay, $440.00 from the district"
       ],
       [
        "For the 1095-C",
        "meets minimum value"
       ]
      ],
      "title": "Demo Health High Deductible",
      "value": "4 people",
      "detail": "Medical · Practice Health (made up) · full time only · code HEALTH",
      "actions": []
     },
     {
      "id": "1c1bb3ea-3284-455a-ad08-e46a1905c4a5",
      "body": "Two cleanings a year at no cost.",
      "facts": [
       [
        "Employee only",
        "$24.50 from pay"
       ],
       [
        "Employee and family",
        "$71.00 from pay"
       ]
      ],
      "title": "Demo Dental",
      "value": "3 people",
      "detail": "Dental · Practice Dental (made up) · everyone · code DENTAL",
      "actions": []
     },
     {
      "id": "cc73ee55-3f78-4a6b-973a-d2a00bb21d13",
      "body": "An exam each year and $150 toward glasses.",
      "facts": [
       [
        "Employee only",
        "$7.40 from pay"
       ],
       [
        "Employee and family",
        "$19.60 from pay"
       ]
      ],
      "title": "Demo Vision",
      "value": "1 person",
      "detail": "Vision · Practice Vision (made up) · everyone · code VISION",
      "actions": []
     },
     {
      "id": "ff5f9189-4951-4e85-b292-ab79367a3dc9",
      "body": "Money you set aside before tax for care. It stays yours. Only with the high deductible plan.",
      "facts": [
       [
        "Most a person can set aside",
        "$4,400 a year"
       ]
      ],
      "title": "Demo Savings Account",
      "value": "3 people",
      "detail": "Health savings · Demo Practice Bank · full time only · code HSA",
      "actions": []
     }
    ],
    "empty": "No plans yet. Add the medical plan first.",
    "title": "Plans for February 2027 to January 2028"
   },
   {
    "rows": [
     {
      "id": "3f0d97cf-a17e-45fe-bbf4-6814ef2e3162",
      "tone": "ok",
      "title": "February 2027 to January 2028",
      "detail": "Feb 1, 2027 to Jan 31, 2028, sign-up Dec 18, 2026 to Jan 8, 2027",
      "status": "Sign-up is open"
     },
     {
      "id": "4830eed1-6925-41bf-aad7-25417e2b745d",
      "open": {
       "ref": "4830eed1-6925-41bf-aad7-25417e2b745d"
      },
      "tone": "ok",
      "title": "February 2026 to January 2027",
      "detail": "Feb 1, 2026 to Jan 31, 2027, sign-up Dec 18, 2025 to Jan 12, 2026",
      "status": "This year"
     },
     {
      "id": "df60195c-299a-42e5-b73b-65ee956ba79f",
      "open": {
       "ref": "df60195c-299a-42e5-b73b-65ee956ba79f"
      },
      "tone": "ok",
      "title": "February 2025 to January 2026",
      "detail": "Feb 1, 2025 to Jan 31, 2026, sign-up Dec 18, 2024 to Jan 12, 2025"
     }
    ],
    "title": "Plan years"
   }
  ]
 },
 "hr/Contracts": {
  "ref": "4f42fb46-4fca-4946-be80-1e61049ba2d8",
  "note": null,
  "pick": {
   "ref": "4f42fb46-4fca-4946-be80-1e61049ba2d8",
   "label": "Season",
   "options": [
    {
     "label": "2027-2028",
     "value": "4f42fb46-4fca-4946-be80-1e61049ba2d8"
    }
   ]
  },
  "intro": "Who is renewed for next year, from each supervisor's recommendation to the signed contract.",
  "stack": "hr",
  "tiles": [
   {
    "open": {
     "ref": "4f42fb46-4fca-4946-be80-1e61049ba2d8|To recommend",
     "screen": "Contracts"
    },
    "label": "To recommend",
    "value": "4",
    "detail": "Due Jan 13, 2027"
   },
   {
    "open": {
     "ref": "4f42fb46-4fca-4946-be80-1e61049ba2d8|To review",
     "screen": "Contracts"
    },
    "label": "To review",
    "value": "1"
   },
   {
    "open": {
     "ref": "4f42fb46-4fca-4946-be80-1e61049ba2d8|Waiting for a signature",
     "screen": "Contracts"
    },
    "label": "Waiting for a signature",
    "value": "2",
    "detail": "Due Mar 23, 2027"
   },
   {
    "open": {
     "ref": "4f42fb46-4fca-4946-be80-1e61049ba2d8|Signed",
     "screen": "Contracts"
    },
    "label": "Signed",
    "value": "1"
   }
  ],
  "screen": "Contracts",
  "search": {
   "q": null,
   "prompt": "Find someone in this season"
  },
  "actions": [
   {
    "id": "review",
    "args": {
     "p_season": "4f42fb46-4fca-4946-be80-1e61049ba2d8"
    },
    "call": "review_contracts",
    "done": "{say}",
    "label": "Agree with every renewal",
    "style": "primary",
    "fields": [],
    "confirm": "Agree with every renewal that is waiting? Anyone not being renewed stays on the list to read one at a time."
   },
   {
    "id": "words",
    "args": {
     "p_season": "4f42fb46-4fca-4946-be80-1e61049ba2d8"
    },
    "call": "save_contract_words",
    "done": "Saved.",
    "label": "Words of a contract",
    "fields": [
     {
      "arg": "p_type",
      "kind": "choice",
      "name": "p_type",
      "label": "Kind",
      "options": [
       {
        "label": "Probationary",
        "value": "Probationary"
       },
       {
        "label": "Term",
        "value": "Term"
       },
       {
        "label": "Continuing",
        "value": "Continuing"
       },
       {
        "label": "Non-Chapter 21",
        "value": "Non-Chapter 21"
       }
      ],
      "required": true
     },
     {
      "arg": "p_words",
      "help": "Your attorney's words. {name}, {position}, {place}, {year}, {starts}, {ends} and {district} are filled in for each person.",
      "kind": "long",
      "name": "p_words",
      "label": "The words",
      "required": false
     }
    ]
   },
   {
    "id": "days",
    "args": {
     "p_season": "4f42fb46-4fca-4946-be80-1e61049ba2d8"
    },
    "call": "change_contract_season",
    "done": "{say}",
    "label": "Change the days",
    "fields": [
     {
      "arg": "p_recommend_by",
      "kind": "date",
      "name": "p_recommend_by",
      "label": "Recommendations are due",
      "value": "2027-01-13",
      "required": true
     },
     {
      "arg": "p_notice_by",
      "help": "From your attorney. K12 Stack doesn't set this day.",
      "kind": "date",
      "name": "p_notice_by",
      "label": "Last day to give notice of nonrenewal",
      "value": "2027-03-08",
      "required": false
     },
     {
      "arg": "p_sign_by",
      "kind": "date",
      "name": "p_sign_by",
      "label": "Signed contracts are due",
      "value": "2027-03-23",
      "required": false
     },
     {
      "arg": "p_resign_free_until",
      "help": "From your attorney. K12 Stack doesn't set this day.",
      "kind": "date",
      "name": "p_resign_free_until",
      "label": "Last day to resign without the district's consent",
      "value": "2027-04-22",
      "required": false
     }
    ]
   },
   {
    "id": "close",
    "args": {
     "p_season": "4f42fb46-4fca-4946-be80-1e61049ba2d8"
    },
    "call": "close_contract_season",
    "done": "Closed.",
    "label": "Close the season",
    "fields": [],
    "confirm": "Close this season? Nothing on it can change after that."
   },
   {
    "id": "open",
    "args": {},
    "call": "open_contract_season",
    "done": "{say}",
    "intro": "This lists everyone whose contract runs out, and asks each supervisor who to renew.",
    "label": "Open a season",
    "fields": [
     {
      "arg": "p_school_year",
      "kind": "text",
      "name": "p_school_year",
      "label": "School year the contracts cover",
      "value": "2027-2028",
      "required": true
     },
     {
      "arg": "p_recommend_by",
      "kind": "date",
      "name": "p_recommend_by",
      "label": "Recommendations are due",
      "required": true
     },
     {
      "arg": "p_notice_by",
      "help": "From your attorney. K12 Stack doesn't set this day.",
      "kind": "date",
      "name": "p_notice_by",
      "label": "Last day to give notice of nonrenewal",
      "required": false
     },
     {
      "arg": "p_sign_by",
      "kind": "date",
      "name": "p_sign_by",
      "label": "Signed contracts are due",
      "required": false
     },
     {
      "arg": "p_resign_free_until",
      "help": "From your attorney. K12 Stack doesn't set this day.",
      "kind": "date",
      "name": "p_resign_free_until",
      "label": "Last day to resign without the district's consent",
      "required": false
     }
    ]
   }
  ],
  "allowed": true,
  "private": true,
  "sections": [
   {
    "rows": [
     {
      "id": "da0640a7-ef32-433c-8334-d1479f0dc39d",
      "facts": [
       [
        "Supervisor",
        "Renee Castillo"
       ],
       [
        "Recommended by",
        "Renee Castillo, Dec 23, 2026"
       ],
       [
        "New contract",
        "Term"
       ]
      ],
      "title": "Hannah Lee (synthetic)",
      "detail": "Teacher, Biology · Founders High (demo) · Term · Ends Jun 26, 2027",
      "actions": [
       {
        "id": "ok",
        "args": {
         "p_id": "da0640a7-ef32-433c-8334-d1479f0dc39d"
        },
        "call": "review_contracts",
        "done": "Ready for the Board.",
        "label": "Agree",
        "fields": []
       },
       {
        "id": "back",
        "args": {
         "p_id": "da0640a7-ef32-433c-8334-d1479f0dc39d"
        },
        "call": "review_contracts",
        "done": "Sent back to the supervisor.",
        "label": "Send it back",
        "fields": [
         {
          "arg": "p_back",
          "kind": "text",
          "name": "p_back",
          "label": "What to change",
          "required": true
         }
        ]
       }
      ]
     }
    ],
    "empty": "Nobody here now.",
    "title": "To review"
   }
  ]
 },
 "hr/Health coverage forms": {
  "ref": null,
  "note": "2026 isn't over. This is where it stands today.",
  "intro": "What each full-time employee was offered in 2026, for Form 1095-C.",
  "stack": "hr",
  "tiles": [
   {
    "label": "Forms",
    "value": "28"
   },
   {
    "tone": "warn",
    "label": "To look at",
    "value": "6"
   },
   {
    "label": "Lowest month, full time and offered",
    "value": "100%"
   },
   {
    "label": "Give them to employees by",
    "value": "Mar 2, 2027"
   }
  ],
  "screen": "Health coverage forms",
  "search": {
   "q": null,
   "prompt": "Find an employee by name or ID"
  },
  "actions": [
   {
    "id": "how",
    "args": {
     "p_year": 2026
    },
    "call": "save_health_form_year",
    "done": "Saved.",
    "intro": "For 2026, a plan year that starts in it may charge one person up to 9.96 percent of the income you choose here, for its lowest price.",
    "label": "How the price was affordable",
    "fields": [
     {
      "arg": "p_harbor",
      "help": "Your benefits adviser or counsel tells you which one.",
      "kind": "choice",
      "name": "p_harbor",
      "label": "Safe harbor",
      "value": "Rate of pay",
      "options": [
       {
        "label": "None",
        "value": "None"
       },
       {
        "label": "The federal poverty line",
        "value": "Poverty line"
       },
       {
        "label": "Each person's rate of pay",
        "value": "Rate of pay"
       }
      ],
      "required": true
     },
     {
      "as": "number",
      "arg": "p_poverty_line",
      "help": "Only for the poverty line. Copy it from the Health and Human Services page.",
      "kind": "number",
      "name": "p_poverty_line",
      "label": "Federal poverty line for one person, a year",
      "required": false
     }
    ]
   }
  ],
  "allowed": true,
  "private": true,
  "sections": [
   {
    "rows": [
     {
      "id": "e5000000-0000-0000-0000-000000000002",
      "open": {
       "ref": "2026:e5000000-0000-0000-0000-000000000002"
      },
      "tone": "warn",
      "title": "Dale Pruitt (synthetic)",
      "detail": "Turned it down, and no safe harbor covers the price (Jan, Feb, Mar, Apr, May, Jun, Jul, Aug, Sep, Oct, Nov)"
     },
     {
      "id": "d0000000-0000-0000-0000-000000000013",
      "open": {
       "ref": "2026:d0000000-0000-0000-0000-000000000013"
      },
      "tone": "warn",
      "title": "Demo Instructional Aide",
      "detail": "Turned it down, and no safe harbor covers the price (Jan, Feb, Mar, Apr, May, Jun, Jul)"
     },
     {
      "id": "e5000000-0000-0000-0000-000000000003",
      "open": {
       "ref": "2026:e5000000-0000-0000-0000-000000000003"
      },
      "tone": "warn",
      "title": "Iris Fontaine (synthetic)",
      "detail": "Turned it down, and no safe harbor covers the price (Jan, Feb, Mar, Apr, May, Jun, Jul)"
     },
     {
      "id": "d1000000-0000-0000-0000-000000000002",
      "open": {
       "ref": "2026:d1000000-0000-0000-0000-000000000002"
      },
      "tone": "warn",
      "title": "Marcus Webb (synthetic)",
      "detail": "Turned it down, and no safe harbor covers the price (Jan, Feb, Mar, Apr, May, Jun)"
     },
     {
      "id": "e5000000-0000-0000-0000-000000000001",
      "open": {
       "ref": "2026:e5000000-0000-0000-0000-000000000001"
      },
      "tone": "warn",
      "title": "Nina Calder (synthetic)",
      "detail": "Turned it down, and no safe harbor covers the price (Jan, Feb, Mar, Apr, May, Jun, Jul, Aug, Sep, Oct, Nov, Dec)"
     },
     {
      "id": "d1000000-0000-0000-0000-000000000003",
      "open": {
       "ref": "2026:d1000000-0000-0000-0000-000000000003"
      },
      "tone": "warn",
      "title": "Renee Castillo (synthetic)",
      "detail": "Turned it down, and no safe harbor covers the price (Jan, Feb, Mar, Apr, May, Jun)"
     }
    ],
    "empty": "Nothing. Every month adds up.",
    "title": "To look at"
   },
   {
    "rows": [
     {
      "id": "d1000000-0000-0000-0000-000000000014",
      "open": {
       "ref": "2026:d1000000-0000-0000-0000-000000000014"
      },
      "title": "Aaron Fisher (synthetic)",
      "value": "1E, 1H",
      "detail": "DEMO-1114"
     },
     {
      "id": "d2000000-0000-0000-0000-000000000005",
      "open": {
       "ref": "2026:d2000000-0000-0000-0000-000000000005"
      },
      "title": "Bettye Morales (synthetic)",
      "value": "1E"
     },
     {
      "id": "d2000000-0000-0000-0000-000000000001",
      "open": {
       "ref": "2026:d2000000-0000-0000-0000-000000000001"
      },
      "title": "Carmen Ruiz (synthetic)",
      "value": "1E"
     },
     {
      "id": "e5000000-0000-0000-0000-000000000002",
      "open": {
       "ref": "2026:e5000000-0000-0000-0000-000000000002"
      },
      "title": "Dale Pruitt (synthetic)",
      "value": "1E, 1H",
      "detail": "DEMO-2402"
     },
     {
      "id": "d2000000-0000-0000-0000-000000000002",
      "open": {
       "ref": "2026:d2000000-0000-0000-0000-000000000002"
      },
      "title": "Dana Whitfield (synthetic)",
      "value": "1E"
     },
     {
      "id": "d1000000-0000-0000-0000-000000000013",
      "open": {
       "ref": "2026:d1000000-0000-0000-0000-000000000013"
      },
      "title": "David Chen (synthetic)",
      "value": "1E",
      "detail": "DEMO-1113"
     },
     {
      "id": "d0000000-0000-0000-0000-00000000000e",
      "open": {
       "ref": "2026:d0000000-0000-0000-0000-00000000000e"
      },
      "title": "Demo HR Chief",
      "value": "1E",
      "detail": "DEMO-0014"
     },
     {
      "id": "d0000000-0000-0000-0000-000000000011",
      "open": {
       "ref": "2026:d0000000-0000-0000-0000-000000000011"
      },
      "title": "Demo HR Clerk",
      "value": "1E",
      "detail": "DEMO-0017"
     },
     {
      "id": "d0000000-0000-0000-0000-00000000000f",
      "open": {
       "ref": "2026:d0000000-0000-0000-0000-00000000000f"
      },
      "title": "Demo HR Director",
      "value": "1E",
      "detail": "DEMO-0015"
     },
     {
      "id": "d0000000-0000-0000-0000-000000000010",
      "open": {
       "ref": "2026:d0000000-0000-0000-0000-000000000010"
      },
      "title": "Demo HR Specialist",
      "value": "1E",
      "detail": "DEMO-0016"
     },
     {
      "id": "d0000000-0000-0000-0000-000000000013",
      "open": {
       "ref": "2026:d0000000-0000-0000-0000-000000000013"
      },
      "title": "Demo Instructional Aide",
      "value": "1E",
      "detail": "DEMO-0019"
     },
     {
      "id": "d2000000-0000-0000-0000-000000000003",
      "open": {
       "ref": "2026:d2000000-0000-0000-0000-000000000003"
      },
      "title": "Gloria Pham (synthetic)",
      "value": "1E"
     },
     {
      "id": "d1000000-0000-0000-0000-000000000007",
      "open": {
       "ref": "2026:d1000000-0000-0000-0000-000000000007"
      },
      "title": "Grace Kim (synthetic)",
      "value": "1E",
      "detail": "DEMO-1107"
     },
     {
      "id": "d1000000-0000-0000-0000-000000000012",
      "open": {
       "ref": "2026:d1000000-0000-0000-0000-000000000012"
      },
      "title": "Hannah Lee (synthetic)",
      "value": "1E",
      "detail": "DEMO-1112"
     }
    ],
    "empty": "No one yet.",
    "title": "Everyone with a form"
   },
   {
    "rows": [],
    "empty": "",
    "table": {
     "cols": [
      "Month",
      "Full time",
      "Offered",
      "All employees"
     ],
     "rows": [
      [
       "Jan",
       "27",
       "27",
       "27"
      ],
      [
       "Feb",
       "27",
       "27",
       "27"
      ],
      [
       "Mar",
       "27",
       "27",
       "27"
      ],
      [
       "Apr",
       "27",
       "27",
       "27"
      ],
      [
       "May",
       "27",
       "27",
       "27"
      ],
      [
       "Jun",
       "27",
       "27",
       "27"
      ],
      [
       "Jul",
       "27",
       "27",
       "27"
      ],
      [
       "Aug",
       "26",
       "26",
       "27"
      ],
      [
       "Sep",
       "27",
       "27",
       "27"
      ],
      [
       "Oct",
       "27",
       "27",
       "27"
      ],
      [
       "Nov",
       "27",
       "27",
       "27"
      ],
      [
       "Dec",
       "26",
       "26",
       "27"
      ]
     ]
    },
    "title": "For Form 1094-C",
    "footer": "Full time leaves out people in a waiting period. Someone hired by the hour counts as full time in a month with 30 hours a week on their timesheets. A district that measures hours over a longer stretch sets those months by hand."
   },
   {
    "rows": [
     {
      "id": 2025,
      "open": {
       "ref": "2025"
      },
      "title": "2025"
     }
    ],
    "title": "Other years"
   }
  ]
 },
 "hr/Hiring desk": {
  "ref": null,
  "intro": "Every open job, how long it has been open, and what is waiting on Human Resources.",
  "stack": "hr",
  "tiles": [
   {
    "label": "Open jobs",
    "value": "6"
   },
   {
    "label": "Vacant positions",
    "value": "5"
   },
   {
    "tone": "warn",
    "label": "Applicants to screen",
    "value": "38"
   },
   {
    "label": "Days to fill a job",
    "value": "Not known",
    "detail": "Posted to filled, last 12 months"
   }
  ],
  "screen": "Hiring desk",
  "search": {
   "q": null,
   "prompt": "Find a job by title, number or campus"
  },
  "actions": [],
  "allowed": true,
  "private": true,
  "sections": [
   {
    "rows": [
     {
      "id": "36c7b1a3-448e-4aaf-acff-84d4aa1ac648",
      "facts": [
       [
        "Why",
        "Fourteen years, and the job has been open since October (demo)."
       ],
       [
        "Starts",
        "Jan 6, 2027"
       ]
      ],
      "title": "Nadia Farrow (synthetic)",
      "value": "$73,500.00",
      "detail": "Special Education Teacher · Posted at $58,500.00 to $72,000.00 · Offered by Demo HR Chief",
      "actions": [
       {
        "id": "ok",
        "args": {
         "p_id": "36c7b1a3-448e-4aaf-acff-84d4aa1ac648",
         "p_ok": true
        },
        "call": "answer_offer_request",
        "done": "Sent.",
        "label": "Approve and send",
        "fields": [],
        "confirm": "Send this offer to the candidate?"
       },
       {
        "id": "no",
        "args": {
         "p_id": "36c7b1a3-448e-4aaf-acff-84d4aa1ac648",
         "p_ok": false
        },
        "call": "answer_offer_request",
        "done": "Saved.",
        "label": "Don't approve",
        "style": "destructive",
        "fields": [
         {
          "arg": "p_why",
          "kind": "text",
          "name": "p_why",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     }
    ],
    "empty": "Nothing here.",
    "title": "Offers a second person approves"
   },
   {
    "rows": [
     {
      "id": "a887b341-95e5-40a4-a756-7c0bfc457dc9",
      "tone": "warn",
      "facts": [
       [
        "Why",
        "Three students' plans call for a second adult in the room (demo)."
       ],
       [
        "Share of a full job",
        "1"
       ],
       [
        "Pay grade",
        "Paraprofessional 2"
       ],
       [
        "Needed by",
        "Jan 22, 2027"
       ],
       [
        "Asked for by",
        "Renee Castillo, Dec 23, 2026"
       ],
       [
        "Account",
        "INSTR 199-11-6399.00-999 Instructional supplies (demo)"
       ],
       [
        "Business office",
        "Demo AP Manager, Dec 23, 2026, Salary savings from two open positions (demo)"
       ]
      ],
      "title": "Instructional Aide, Special Education",
      "detail": "Founders High (demo) · Asked Dec 23, 2026",
      "status": "Waiting on Human Resources",
      "actions": [
       {
        "id": "ok",
        "args": {
         "p_id": "a887b341-95e5-40a4-a756-7c0bfc457dc9",
         "p_ok": true
        },
        "call": "decide_position",
        "done": "{say}",
        "label": "Approve it",
        "fields": [
         {
          "arg": "p_code",
          "kind": "text",
          "name": "p_code",
          "label": "Position number",
          "required": true
         }
        ]
       },
       {
        "id": "no",
        "args": {
         "p_id": "a887b341-95e5-40a4-a756-7c0bfc457dc9",
         "p_ok": false
        },
        "call": "decide_position",
        "done": "Saved.",
        "label": "Don't approve it",
        "style": "destructive",
        "fields": [
         {
          "arg": "p_why",
          "kind": "text",
          "name": "p_why",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "67de5f33-f974-4e2b-859a-09ce0bca0cd0",
      "tone": "warn",
      "facts": [
       [
        "Why",
        "Two grade 4 classes are over 22 students and 31 more enrolled since August (demo)."
       ],
       [
        "Share of a full job",
        "1"
       ],
       [
        "Pay grade",
        "Teacher scale"
       ],
       [
        "Needed by",
        "Aug 10, 2027"
       ],
       [
        "Asked for by",
        "Maya Ellison, Dec 23, 2026"
       ],
       [
        "A year",
        "$127,800 at the middle of the pay grade, before benefits"
       ]
      ],
      "title": "2 of Teacher, Grade 4",
      "value": "$127,800",
      "detail": "Riverbend Elementary (demo) · Asked Dec 23, 2026",
      "status": "Waiting on the business office"
     }
    ],
    "empty": "Nothing here.",
    "title": "New positions asked for"
   },
   {
    "rows": [
     {
      "id": "be251521-174c-472c-873b-b888f9958ba2",
      "open": {
       "ref": "be251521-174c-472c-873b-b888f9958ba2",
       "screen": "Hiring desk"
      },
      "tone": "warn",
      "title": "Substitute Teacher (2026-27 pool)",
      "value": "1 applicant",
      "detail": "J-2026-0006 · Open 143 days",
      "status": "1 to screen"
     },
     {
      "id": "321c460d-41f5-457b-8b16-6d9b1b5c72c9",
      "open": {
       "ref": "321c460d-41f5-457b-8b16-6d9b1b5c72c9",
       "screen": "Hiring desk"
      },
      "tone": "warn",
      "title": "Teacher, Algebra I",
      "value": "6 applicants",
      "detail": "J-2026-0001 · Founders High (demo) · Open 52 days · Closes Dec 18, 2026",
      "status": "2 to screen"
     },
     {
      "id": "e5259513-366f-49bd-bdd8-e5ea983cb843",
      "open": {
       "ref": "e5259513-366f-49bd-bdd8-e5ea983cb843",
       "screen": "Hiring desk"
      },
      "tone": "warn",
      "title": "Teacher, Grade 5",
      "value": "1 applicant",
      "detail": "J-2026-0002 · Riverbend Elementary (demo) · Open 45 days",
      "status": "1 to screen"
     },
     {
      "id": "1a09a48f-9f5e-4b32-ac71-ee09c2c7490a",
      "open": {
       "ref": "1a09a48f-9f5e-4b32-ac71-ee09c2c7490a",
       "screen": "Hiring desk"
      },
      "tone": "warn",
      "title": "Special Education Teacher",
      "value": "1 applicant",
      "detail": "J-2026-0003 · Lakeview Middle (demo) · Open 42 days"
     },
     {
      "id": "0eceb9cd-782c-48d5-8faa-e6014bc2e543",
      "open": {
       "ref": "0eceb9cd-782c-48d5-8faa-e6014bc2e543",
       "screen": "Hiring desk"
      },
      "tone": "warn",
      "title": "Instructional Paraprofessional",
      "value": "0 applicants",
      "detail": "J-2026-0004 · Riverbend Elementary (demo) · Open 38 days",
      "status": "Nobody yet"
     },
     {
      "id": "1cff576e-bb7f-44dd-a98b-d28770d92501",
      "open": {
       "ref": "1cff576e-bb7f-44dd-a98b-d28770d92501",
       "screen": "Hiring desk"
      },
      "tone": "warn",
      "title": "Custodian (evening shift)",
      "value": "40 applicants",
      "detail": "J-2026-0005 · Founders High (demo) · Open 36 days",
      "status": "34 to screen"
     }
    ],
    "empty": "No job is open.",
    "title": "Open jobs, longest first"
   },
   {
    "rows": [],
    "empty": "Every vacant position is posted.",
    "title": "Vacant and not posted"
   },
   {
    "rows": [],
    "empty": "No job was filled here in the last 12 months.",
    "title": "How long jobs take to fill",
    "footer": "From the day it was posted to the day it was filled, over the last 12 months."
   }
  ]
 },
 "hr/Job descriptions": {
  "ref": null,
  "note": null,
  "intro": "What each job is, every version that was approved, and who has read theirs.",
  "stack": "hr",
  "tiles": [
   {
    "label": "Job descriptions",
    "value": "6"
   },
   {
    "tone": "warn",
    "label": "Drafts to approve",
    "value": "2"
   },
   {
    "tone": "warn",
    "label": "Positions without one",
    "value": "65"
   }
  ],
  "screen": "Job descriptions",
  "search": {
   "q": null,
   "prompt": "Find a job by title or code"
  },
  "actions": [
   {
    "id": "new",
    "args": {
     "p_id": null
    },
    "call": "save_job_description",
    "done": "Saved as a draft.",
    "label": "Write one",
    "style": "primary",
    "fields": [
     {
      "arg": "p.code",
      "kind": "text",
      "name": "code",
      "label": "Code",
      "required": true
     },
     {
      "arg": "p.title",
      "kind": "text",
      "name": "title",
      "label": "Title",
      "required": true
     },
     {
      "arg": "p.category",
      "kind": "choice",
      "name": "category",
      "label": "Kind of job",
      "value": "Teaching",
      "options": [
       {
        "label": "Teaching",
        "value": "Teaching"
       },
       {
        "label": "Special education",
        "value": "Special education"
       },
       {
        "label": "Campus leadership",
        "value": "Campus leadership"
       },
       {
        "label": "Central office",
        "value": "Central office"
       },
       {
        "label": "Professional support",
        "value": "Professional support"
       },
       {
        "label": "Paraprofessional",
        "value": "Paraprofessional"
       },
       {
        "label": "Auxiliary",
        "value": "Auxiliary"
       },
       {
        "label": "Transportation",
        "value": "Transportation"
       },
       {
        "label": "Substitute",
        "value": "Substitute"
       },
       {
        "label": "Athletics and coaching",
        "value": "Athletics and coaching"
       },
       {
        "label": "Other",
        "value": "Other"
       }
      ],
      "required": false
     },
     {
      "arg": "p.summary",
      "kind": "long",
      "name": "summary",
      "label": "About the job",
      "required": false
     },
     {
      "arg": "p.duties",
      "kind": "long",
      "name": "duties",
      "label": "Essential duties",
      "required": true
     },
     {
      "arg": "p.qualifications",
      "kind": "long",
      "name": "qualifications",
      "label": "Qualifications",
      "required": true
     },
     {
      "arg": "p.credential_type",
      "kind": "choice",
      "name": "credential_type",
      "label": "Certificate",
      "options": [
       {
        "label": "Annual compliance training",
        "value": "COMPLIANCE"
       },
       {
        "label": "CPR and first aid",
        "value": "CPR"
       },
       {
        "label": "Medical examiner's certificate (sample)",
        "value": "DOT-MEDICAL"
       },
       {
        "label": "Professional HR certification",
        "value": "HR-CERT"
       },
       {
        "label": "School bus driver certificate (sample)",
        "value": "SCHOOL-BUS"
       },
       {
        "label": "Special Education certificate",
        "value": "SBEC-SPED"
       },
       {
        "label": "Standard Classroom Teacher certificate",
        "value": "SBEC-CLASS"
       },
       {
        "label": "Standard Principal certificate",
        "value": "SBEC-PRIN"
       }
      ],
      "required": false
     },
     {
      "arg": "p.physical",
      "kind": "long",
      "name": "physical",
      "label": "Physical demands",
      "required": false
     },
     {
      "arg": "p.flsa",
      "kind": "choice",
      "name": "flsa",
      "label": "Overtime",
      "value": "Exempt",
      "options": [
       {
        "label": "Not paid overtime",
        "value": "Exempt"
       },
       {
        "label": "Paid overtime",
        "value": "Nonexempt"
       }
      ],
      "required": false
     },
     {
      "arg": "p.pay_grade",
      "kind": "text",
      "name": "pay_grade",
      "label": "Pay grade",
      "required": false
     },
     {
      "as": "int",
      "arg": "p.work_days",
      "kind": "number",
      "name": "work_days",
      "label": "Days a year",
      "required": false
     },
     {
      "arg": "p.reports_to",
      "kind": "text",
      "name": "reports_to",
      "label": "Reports to",
      "required": false
     }
    ]
   }
  ],
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "d4030080-9f4b-4f72-a504-fd506ed8c985",
      "open": {
       "ref": "d4030080-9f4b-4f72-a504-fd506ed8c985",
       "screen": "Job descriptions"
      },
      "tone": "warn",
      "title": "Custodian",
      "value": "3 positions",
      "detail": "JD-CUST · Auxiliary · Version 2",
      "status": "Draft"
     },
     {
      "id": "4c2d65e3-1f63-4c9b-a4d9-40e9c91b45d9",
      "open": {
       "ref": "4c2d65e3-1f63-4c9b-a4d9-40e9c91b45d9",
       "screen": "Job descriptions"
      },
      "tone": "ok",
      "title": "Instructional Paraprofessional",
      "value": "1 position",
      "detail": "JD-PARA · Paraprofessional · Version 1",
      "status": "Approved"
     },
     {
      "id": "56f6d6c0-af92-4c00-b621-47826e3a67e7",
      "open": {
       "ref": "56f6d6c0-af92-4c00-b621-47826e3a67e7",
       "screen": "Job descriptions"
      },
      "tone": "ok",
      "title": "Special Education Teacher",
      "value": "1 position",
      "detail": "JD-SPED · Special education · Version 1",
      "status": "Approved"
     },
     {
      "id": "4da30d2a-bdf4-4695-a496-078a15783e9a",
      "open": {
       "ref": "4da30d2a-bdf4-4695-a496-078a15783e9a",
       "screen": "Job descriptions"
      },
      "tone": "warn",
      "title": "Substitute Teacher",
      "value": "0 positions",
      "detail": "JD-SUB · Substitute · Version 1",
      "status": "Draft"
     },
     {
      "id": "37dd8f8a-7fdc-49b7-b295-9f27d0da0b97",
      "open": {
       "ref": "37dd8f8a-7fdc-49b7-b295-9f27d0da0b97",
       "screen": "Job descriptions"
      },
      "tone": "ok",
      "title": "Teacher, Elementary",
      "value": "3 positions",
      "detail": "JD-TCH-ELEM · Teaching · Version 1",
      "status": "Approved"
     },
     {
      "id": "66e66012-c0af-4686-9081-f3f80b8cb705",
      "open": {
       "ref": "66e66012-c0af-4686-9081-f3f80b8cb705",
       "screen": "Job descriptions"
      },
      "tone": "ok",
      "title": "Teacher, Secondary",
      "value": "1 position",
      "detail": "JD-TCH-SEC · Teaching · Version 1",
      "status": "Approved"
     }
    ],
    "empty": "None yet. Write one, or load them from a file.",
    "title": "Jobs"
   }
  ]
 },
 "hr/Pay plans": {
  "ref": "61edea78-66c3-4308-a6e0-5eac5997b19f",
  "note": null,
  "pick": {
   "ref": "61edea78-66c3-4308-a6e0-5eac5997b19f",
   "label": "Plan",
   "options": [
    {
     "label": "Operations and support, 2027-2028 (draft)",
     "value": "61edea78-66c3-4308-a6e0-5eac5997b19f"
    },
    {
     "label": "Teachers, librarians, counselors and nurses, 2027-2028 (draft)",
     "value": "4759765f-8cdb-445c-974a-aa2d130faf39"
    },
    {
     "label": "Teachers, librarians, counselors and nurses, 2026-2027 (approved)",
     "value": "12bde83f-392d-4b18-b087-ff12cd632249"
    }
   ]
  },
  "intro": "What each job pays, for each school year. Model a raise here before the Board votes on it.",
  "stack": "hr",
  "tiles": [
   {
    "label": "People on it",
    "value": "4",
    "detail": "4 with no work calendar yet"
   },
   {
    "label": "A year under this plan",
    "value": "$141,648"
   },
   {
    "label": "Compared with now",
    "value": "+$4,644",
    "detail": "3.4%"
   },
   {
    "label": "To look at",
    "value": "0"
   }
  ],
  "screen": "Pay plans",
  "search": {
   "q": null,
   "prompt": "Find someone on this plan"
  },
  "actions": [
   {
    "id": "edit",
    "args": {
     "p_id": "61edea78-66c3-4308-a6e0-5eac5997b19f"
    },
    "call": "save_pay_plan",
    "done": "Saved.",
    "label": "Change the plan",
    "fields": [
     {
      "arg": "p_name",
      "help": "Like Teachers, or Operations staff.",
      "kind": "text",
      "name": "p_name",
      "label": "Name",
      "value": "Operations and support",
      "required": true
     },
     {
      "arg": "p_school_year",
      "kind": "text",
      "name": "p_school_year",
      "label": "School year",
      "value": "2027-2028",
      "required": true
     },
     {
      "arg": "p_kind",
      "kind": "choice",
      "name": "p_kind",
      "label": "It has",
      "value": "Ranges",
      "options": [
       {
        "label": "Steps, by years",
        "value": "Steps"
       },
       {
        "label": "A low, middle and high",
        "value": "Ranges"
       }
      ],
      "required": true
     },
     {
      "arg": "p_basis",
      "kind": "choice",
      "name": "p_basis",
      "label": "Amounts are",
      "value": "Hourly",
      "options": [
       {
        "label": "By the year",
        "value": "Yearly"
       },
       {
        "label": "By the day",
        "value": "Daily"
       },
       {
        "label": "By the hour",
        "value": "Hourly"
       }
      ],
      "required": true
     },
     {
      "as": "int",
      "arg": "p_days",
      "kind": "number",
      "name": "p_days",
      "label": "Days the yearly amounts cover",
      "required": false
     },
     {
      "as": "bool",
      "arg": "p_state_minimum",
      "help": "Yes for teachers, librarians, counselors and nurses.",
      "kind": "yesno",
      "name": "p_state_minimum",
      "label": "Compare with the State's minimum?",
      "value": "No",
      "required": false
     },
     {
      "as": "number",
      "arg": "p_raise_percent",
      "help": "For ranges: what each person gets when they are placed.",
      "kind": "number",
      "name": "p_raise_percent",
      "label": "Raise, percent",
      "value": "3",
      "required": false
     },
     {
      "arg": "p_raise_of",
      "kind": "choice",
      "name": "p_raise_of",
      "label": "The percent is of",
      "value": "Middle of the range",
      "options": [
       {
        "label": "Middle of the range",
        "value": "Middle of the range"
       },
       {
        "label": "Their own pay",
        "value": "Their own pay"
       }
      ],
      "required": false
     }
    ]
   },
   {
    "id": "line",
    "args": {
     "p_plan": "61edea78-66c3-4308-a6e0-5eac5997b19f"
    },
    "call": "save_pay_plan_line",
    "done": "Saved.",
    "label": "Add or change a range",
    "fields": [
     {
      "arg": "p_grade",
      "help": "Written the way your positions have it.",
      "kind": "text",
      "name": "p_grade",
      "label": "Pay grade",
      "required": true
     },
     {
      "as": "number",
      "arg": "p_low",
      "help": "Leave all three empty to take the range off.",
      "kind": "number",
      "name": "p_low",
      "label": "Low",
      "required": false
     },
     {
      "as": "number",
      "arg": "p_middle",
      "kind": "number",
      "name": "p_middle",
      "label": "Middle",
      "required": false
     },
     {
      "as": "number",
      "arg": "p_high",
      "kind": "number",
      "name": "p_high",
      "label": "High",
      "required": false
     }
    ]
   },
   {
    "id": "stipend",
    "args": {
     "p_plan": "61edea78-66c3-4308-a6e0-5eac5997b19f"
    },
    "call": "save_pay_stipend",
    "done": "Saved.",
    "label": "Add or change a stipend",
    "fields": [
     {
      "arg": "p_name",
      "kind": "text",
      "name": "p_name",
      "label": "Name",
      "required": true
     },
     {
      "as": "number",
      "arg": "p_amount",
      "help": "Leave it empty to take the stipend off.",
      "kind": "number",
      "name": "p_amount",
      "label": "Amount a year",
      "required": false
     },
     {
      "arg": "p_who",
      "kind": "text",
      "name": "p_who",
      "label": "Who gets it",
      "required": false
     }
    ]
   },
   {
    "id": "place",
    "args": {
     "p_plan": "61edea78-66c3-4308-a6e0-5eac5997b19f"
    },
    "call": "place_people",
    "done": "{say}",
    "label": "Place everyone",
    "style": "primary",
    "fields": []
   },
   {
    "id": "submit",
    "args": {
     "p_plan": "61edea78-66c3-4308-a6e0-5eac5997b19f"
    },
    "call": "submit_pay_plan",
    "done": "Sent.",
    "label": "Send for approval",
    "fields": [],
    "confirm": "Send this plan for approval? It can't change while it waits."
   },
   {
    "id": "copy",
    "args": {
     "p_plan": "61edea78-66c3-4308-a6e0-5eac5997b19f"
    },
    "call": "copy_pay_plan",
    "done": "Copied as a draft.",
    "label": "Copy it to a new year",
    "fields": [
     {
      "arg": "p_school_year",
      "kind": "text",
      "name": "p_school_year",
      "label": "School year",
      "value": "2028-2029",
      "required": true
     },
     {
      "as": "number",
      "arg": "p_percent",
      "kind": "number",
      "name": "p_percent",
      "label": "Raise every amount, percent",
      "value": "0",
      "required": false
     },
     {
      "as": "number",
      "arg": "p_flat",
      "kind": "number",
      "name": "p_flat",
      "label": "And add",
      "value": "0",
      "required": false
     }
    ]
   },
   {
    "id": "away",
    "args": {
     "p_plan": "61edea78-66c3-4308-a6e0-5eac5997b19f"
    },
    "call": "put_away_pay_plan",
    "done": "Put away.",
    "label": "Put it away",
    "style": "destructive",
    "fields": [],
    "confirm": "Take this plan off the list? Pay rates made from it stay."
   },
   {
    "id": "new",
    "args": {
     "p_id": null
    },
    "call": "save_pay_plan",
    "done": "Started. Add its amounts, or load them from a file.",
    "label": "Start a plan",
    "fields": [
     {
      "arg": "p_name",
      "help": "Like Teachers, or Operations staff.",
      "kind": "text",
      "name": "p_name",
      "label": "Name",
      "required": true
     },
     {
      "arg": "p_school_year",
      "kind": "text",
      "name": "p_school_year",
      "label": "School year",
      "value": "2027-2028",
      "required": true
     },
     {
      "arg": "p_kind",
      "kind": "choice",
      "name": "p_kind",
      "label": "It has",
      "options": [
       {
        "label": "Steps, by years",
        "value": "Steps"
       },
       {
        "label": "A low, middle and high",
        "value": "Ranges"
       }
      ],
      "required": true
     },
     {
      "arg": "p_basis",
      "kind": "choice",
      "name": "p_basis",
      "label": "Amounts are",
      "value": "Yearly",
      "options": [
       {
        "label": "By the year",
        "value": "Yearly"
       },
       {
        "label": "By the day",
        "value": "Daily"
       },
       {
        "label": "By the hour",
        "value": "Hourly"
       }
      ],
      "required": true
     },
     {
      "as": "int",
      "arg": "p_days",
      "kind": "number",
      "name": "p_days",
      "label": "Days the yearly amounts cover",
      "required": false
     },
     {
      "as": "bool",
      "arg": "p_state_minimum",
      "help": "Yes for teachers, librarians, counselors and nurses.",
      "kind": "yesno",
      "name": "p_state_minimum",
      "label": "Compare with the State's minimum?",
      "value": "No",
      "required": false
     },
     {
      "as": "number",
      "arg": "p_raise_percent",
      "help": "For ranges: what each person gets when they are placed.",
      "kind": "number",
      "name": "p_raise_percent",
      "label": "Raise, percent",
      "value": "0",
      "required": false
     },
     {
      "arg": "p_raise_of",
      "kind": "choice",
      "name": "p_raise_of",
      "label": "The percent is of",
      "value": "Middle of the range",
      "options": [
       {
        "label": "Middle of the range",
        "value": "Middle of the range"
       },
       {
        "label": "Their own pay",
        "value": "Their own pay"
       }
      ],
      "required": false
     }
    ]
   }
  ],
  "allowed": true,
  "private": true,
  "sections": [
   {
    "rows": [],
    "empty": "Nobody needs a second look.",
    "title": "People to look at",
    "footer": "Pay is for a full year, before benefits. Until 2027-2028 has its work calendars, this year's days are used."
   },
   {
    "rows": [
     {
      "id": "Auxiliary 2",
      "title": "Auxiliary 2",
      "value": "$37,024",
      "detail": "1 person · now $35,880"
     },
     {
      "id": "Auxiliary 3",
      "title": "Auxiliary 3",
      "value": "$37,690",
      "detail": "1 person · now $36,400"
     },
     {
      "id": "Clerical 3",
      "title": "Clerical 3",
      "value": "$41,413",
      "detail": "1 person · now $40,040"
     },
     {
      "id": "Paraprofessional 2",
      "title": "Paraprofessional 2",
      "value": "$25,522",
      "detail": "1 person · now $24,684"
     }
    ],
    "empty": "Nobody is placed yet.",
    "title": "What it costs, by pay grade"
   },
   {
    "rows": [
     {
      "id": "Auxiliary 2",
      "title": "Auxiliary 2",
      "value": "$14.75 an hour to $21.90 an hour",
      "detail": "Middle $18.25 an hour"
     },
     {
      "id": "Auxiliary 3",
      "title": "Auxiliary 3",
      "value": "$16.40 an hour to $24.60 an hour",
      "detail": "Middle $20.50 an hour"
     },
     {
      "id": "Clerical 3",
      "title": "Clerical 3",
      "value": "$17.80 an hour to $26.40 an hour",
      "detail": "Middle $22.00 an hour"
     },
     {
      "id": "Paraprofessional 2",
      "title": "Paraprofessional 2",
      "value": "$15.10 an hour to $22.30 an hour",
      "detail": "Middle $18.60 an hour"
     }
    ],
    "empty": "No amounts yet.",
    "title": "Amounts"
   },
   {
    "rows": [],
    "empty": "No stipends.",
    "title": "Stipends",
    "footer": "A stipend is paid with the yearly amount, over the same paychecks."
   },
   {
    "rows": [],
    "empty": "None yet.",
    "title": "Pay rates made",
    "footer": "A second person approves these on Pay rates."
   }
  ]
 },
 "hr/Raise options": {
  "ref": null,
  "note": null,
  "intro": "Compare ways to raise pay for 2027-2028 before anyone chooses one.",
  "stack": "hr",
  "tiles": [
   {
    "label": "People on this year's plans",
    "value": "12"
   },
   {
    "label": "Not on an adopted plan",
    "value": "15",
    "detail": "No option counts them"
   },
   {
    "label": "Lowest cost",
    "value": "$5,606"
   },
   {
    "label": "Highest cost",
    "value": "$29,465"
   }
  ],
  "screen": "Raise options",
  "actions": [
   {
    "id": "new",
    "args": {
     "p_id": null,
     "p_school_year": "2027-2028"
    },
    "call": "save_raise_option",
    "done": "Added.",
    "label": "Add an option",
    "style": "primary",
    "fields": [
     {
      "arg": "p_name",
      "help": "Short, like 3 percent, or Steps only.",
      "kind": "text",
      "name": "p_name",
      "label": "Name",
      "required": true
     },
     {
      "as": "number",
      "arg": "p_percent",
      "kind": "number",
      "name": "p_percent",
      "label": "Raise, percent",
      "value": "0",
      "required": false
     },
     {
      "as": "number",
      "arg": "p_flat_year",
      "help": "For pay set by the year.",
      "kind": "number",
      "name": "p_flat_year",
      "label": "And a flat amount a year",
      "value": "0",
      "required": false
     },
     {
      "as": "bool",
      "arg": "p_step",
      "kind": "yesno",
      "name": "p_step",
      "label": "Does everyone move up a step?",
      "value": "Yes",
      "required": false
     },
     {
      "as": "number",
      "arg": "p_share",
      "help": "Retirement, Medicare and workers' compensation that follow pay. Ask Payroll. Leave it empty to count pay alone.",
      "kind": "number",
      "name": "p_share",
      "label": "District's share on the extra pay, percent",
      "required": false
     }
    ]
   }
  ],
  "allowed": true,
  "private": true,
  "sections": [
   {
    "rows": [
     {
      "id": "33a6143d-d714-4106-8c48-d4fabe30ce6d",
      "facts": [
       [
        "More pay",
        "$5,050"
       ],
       [
        "District's share on it",
        "$556, at 11 percent"
       ],
       [
        "Smallest raise",
        "$420"
       ],
       [
        "Largest raise",
        "$430"
       ],
       [
        "Teachers, librarians, counselors and nurses",
        "a step up, costs $5,050"
       ]
      ],
      "title": "Steps only",
      "value": "$5,606",
      "detail": "0.7% more pay · average $421",
      "actions": [
       {
        "id": "choose",
        "args": {
         "p_id": "33a6143d-d714-4106-8c48-d4fabe30ce6d"
        },
        "call": "choose_raise_option",
        "done": "{say}",
        "label": "Make next year's plans",
        "fields": [],
        "confirm": "Start draft pay plans for 2027-2028 with this raise and place everyone on them? Nobody's pay changes until the Board adopts them."
       },
       {
        "id": "edit",
        "args": {
         "p_id": "33a6143d-d714-4106-8c48-d4fabe30ce6d",
         "p_school_year": "2027-2028"
        },
        "call": "save_raise_option",
        "done": "Saved.",
        "label": "Change it for everyone",
        "fields": [
         {
          "arg": "p_name",
          "help": "Short, like 3 percent, or Steps only.",
          "kind": "text",
          "name": "p_name",
          "label": "Name",
          "value": "Steps only",
          "required": true
         },
         {
          "as": "number",
          "arg": "p_percent",
          "kind": "number",
          "name": "p_percent",
          "label": "Raise, percent",
          "value": "0",
          "required": false
         },
         {
          "as": "number",
          "arg": "p_flat_year",
          "help": "For pay set by the year.",
          "kind": "number",
          "name": "p_flat_year",
          "label": "And a flat amount a year",
          "value": "0",
          "required": false
         },
         {
          "as": "bool",
          "arg": "p_step",
          "kind": "yesno",
          "name": "p_step",
          "label": "Does everyone move up a step?",
          "value": "Yes",
          "required": false
         },
         {
          "as": "number",
          "arg": "p_share",
          "help": "Retirement, Medicare and workers' compensation that follow pay. Ask Payroll. Leave it empty to count pay alone.",
          "kind": "number",
          "name": "p_share",
          "label": "District's share on the extra pay, percent",
          "value": "11",
          "required": false
         }
        ]
       },
       {
        "id": "out",
        "args": {
         "p_id": "33a6143d-d714-4106-8c48-d4fabe30ce6d"
        },
        "call": "take_out_raise_option",
        "done": "Taken out.",
        "label": "Take it out",
        "style": "destructive",
        "fields": []
       },
       {
        "id": "share",
        "args": {
         "p_id": "33a6143d-d714-4106-8c48-d4fabe30ce6d"
        },
        "call": "share_raise_option",
        "done": "Sent to Finance.",
        "label": "Send the cost to Finance",
        "fields": [],
        "confirm": "Finance gets the total for each account, and no names. Send it?"
       }
      ]
     },
     {
      "id": "ec3bd4cb-0157-4058-94b8-01f293eaf56a",
      "facts": [
       [
        "More pay",
        "$26,545"
       ],
       [
        "District's share on it",
        "$2,920, at 11 percent"
       ],
       [
        "Smallest raise",
        "$2,188"
       ],
       [
        "Largest raise",
        "$2,276"
       ],
       [
        "Teachers, librarians, counselors and nurses",
        "3 percent, a step up, costs $26,545"
       ]
      ],
      "title": "3 percent",
      "value": "$29,465",
      "detail": "3.7% more pay · average $2,212",
      "status": "Sent to Finance",
      "actions": [
       {
        "id": "choose",
        "args": {
         "p_id": "ec3bd4cb-0157-4058-94b8-01f293eaf56a"
        },
        "call": "choose_raise_option",
        "done": "{say}",
        "label": "Make next year's plans",
        "fields": [],
        "confirm": "Start draft pay plans for 2027-2028 with this raise and place everyone on them? Nobody's pay changes until the Board adopts them."
       },
       {
        "id": "edit",
        "args": {
         "p_id": "ec3bd4cb-0157-4058-94b8-01f293eaf56a",
         "p_school_year": "2027-2028"
        },
        "call": "save_raise_option",
        "done": "Saved.",
        "label": "Change it for everyone",
        "fields": [
         {
          "arg": "p_name",
          "help": "Short, like 3 percent, or Steps only.",
          "kind": "text",
          "name": "p_name",
          "label": "Name",
          "value": "3 percent",
          "required": true
         },
         {
          "as": "number",
          "arg": "p_percent",
          "kind": "number",
          "name": "p_percent",
          "label": "Raise, percent",
          "value": "3",
          "required": false
         },
         {
          "as": "number",
          "arg": "p_flat_year",
          "help": "For pay set by the year.",
          "kind": "number",
          "name": "p_flat_year",
          "label": "And a flat amount a year",
          "value": "0",
          "required": false
         },
         {
          "as": "bool",
          "arg": "p_step",
          "kind": "yesno",
          "name": "p_step",
          "label": "Does everyone move up a step?",
          "value": "Yes",
          "required": false
         },
         {
          "as": "number",
          "arg": "p_share",
          "help": "Retirement, Medicare and workers' compensation that follow pay. Ask Payroll. Leave it empty to count pay alone.",
          "kind": "number",
          "name": "p_share",
          "label": "District's share on the extra pay, percent",
          "value": "11",
          "required": false
         }
        ]
       },
       {
        "id": "out",
        "args": {
         "p_id": "ec3bd4cb-0157-4058-94b8-01f293eaf56a"
        },
        "call": "take_out_raise_option",
        "done": "Taken out.",
        "label": "Take it out",
        "style": "destructive",
        "fields": []
       },
       {
        "id": "share",
        "args": {
         "p_id": "ec3bd4cb-0157-4058-94b8-01f293eaf56a"
        },
        "call": "share_raise_option",
        "done": "Sent to Finance.",
        "label": "Send it to Finance again",
        "fields": [],
        "confirm": "Finance gets the total for each account, and no names. Send it?"
       }
      ]
     },
     {
      "id": "868fdb96-9c2f-424b-8474-d138bda81e4a",
      "facts": [
       [
        "More pay",
        "$23,050"
       ],
       [
        "District's share on it",
        "$2,536, at 11 percent"
       ],
       [
        "Smallest raise",
        "$1,920"
       ],
       [
        "Largest raise",
        "$1,930"
       ],
       [
        "Teachers, librarians, counselors and nurses",
        "$1,500 each, a step up, costs $23,050"
       ]
      ],
      "title": "$1,500 each",
      "value": "$25,586",
      "detail": "3.2% more pay · average $1,921",
      "actions": [
       {
        "id": "choose",
        "args": {
         "p_id": "868fdb96-9c2f-424b-8474-d138bda81e4a"
        },
        "call": "choose_raise_option",
        "done": "{say}",
        "label": "Make next year's plans",
        "fields": [],
        "confirm": "Start draft pay plans for 2027-2028 with this raise and place everyone on them? Nobody's pay changes until the Board adopts them."
       },
       {
        "id": "edit",
        "args": {
         "p_id": "868fdb96-9c2f-424b-8474-d138bda81e4a",
         "p_school_year": "2027-2028"
        },
        "call": "save_raise_option",
        "done": "Saved.",
        "label": "Change it for everyone",
        "fields": [
         {
          "arg": "p_name",
          "help": "Short, like 3 percent, or Steps only.",
          "kind": "text",
          "name": "p_name",
          "label": "Name",
          "value": "$1,500 each",
          "required": true
         },
         {
          "as": "number",
          "arg": "p_percent",
          "kind": "number",
          "name": "p_percent",
          "label": "Raise, percent",
          "value": "0",
          "required": false
         },
         {
          "as": "number",
          "arg": "p_flat_year",
          "help": "For pay set by the year.",
          "kind": "number",
          "name": "p_flat_year",
          "label": "And a flat amount a year",
          "value": "1500",
          "required": false
         },
         {
          "as": "bool",
          "arg": "p_step",
          "kind": "yesno",
          "name": "p_step",
          "label": "Does everyone move up a step?",
          "value": "Yes",
          "required": false
         },
         {
          "as": "number",
          "arg": "p_share",
          "help": "Retirement, Medicare and workers' compensation that follow pay. Ask Payroll. Leave it empty to count pay alone.",
          "kind": "number",
          "name": "p_share",
          "label": "District's share on the extra pay, percent",
          "value": "11",
          "required": false
         }
        ]
       },
       {
        "id": "out",
        "args": {
         "p_id": "868fdb96-9c2f-424b-8474-d138bda81e4a"
        },
        "call": "take_out_raise_option",
        "done": "Taken out.",
        "label": "Take it out",
        "style": "destructive",
        "fields": []
       },
       {
        "id": "share",
        "args": {
         "p_id": "868fdb96-9c2f-424b-8474-d138bda81e4a"
        },
        "call": "share_raise_option",
        "done": "Sent to Finance.",
        "label": "Send the cost to Finance",
        "fields": [],
        "confirm": "Finance gets the total for each account, and no names. Send it?"
       }
      ]
     }
    ],
    "empty": "No option yet. Add two or three and they show side by side.",
    "table": {
     "cols": [
      "Each option",
      "Steps only",
      "3 percent",
      "$1,500 each"
     ],
     "rows": [
      [
       "More pay",
       "$5,050",
       "$26,545",
       "$23,050"
      ],
      [
       "District's share on it",
       "$556",
       "$2,920",
       "$2,536"
      ],
      [
       "In all",
       "$5,606",
       "$29,465",
       "$25,586"
      ],
      [
       "Pay goes up",
       "0.7%",
       "3.7%",
       "3.2%"
      ],
      [
       "Average raise",
       "$421",
       "$2,212",
       "$1,921"
      ],
      [
       "Smallest raise",
       "$420",
       "$2,188",
       "$1,920"
      ],
      [
       "Largest raise",
       "$430",
       "$2,276",
       "$1,930"
      ],
      [
       "Under the State's minimum",
       "0",
       "0",
       "0"
      ]
     ]
    },
    "title": "Side by side",
    "footer": "Pay for a full year, before benefits, for people on this year's adopted plans. A person whose year is too short to count keeps their step in the plan itself."
   },
   {
    "rows": [
     {
      "id": "12bde83f-392d-4b18-b087-ff12cd632249:0",
      "facts": [
       [
        "Steps only",
        "$58,920"
       ],
       [
        "3 percent",
        "$60,688"
       ],
       [
        "$1,500 each",
        "$60,420"
       ]
      ],
      "title": "Teacher scale, step 0",
      "value": "$58,500",
      "detail": "now"
     },
     {
      "id": "12bde83f-392d-4b18-b087-ff12cd632249:5",
      "facts": [
       [
        "Steps only",
        "$61,020"
       ],
       [
        "3 percent",
        "$62,851"
       ],
       [
        "$1,500 each",
        "$62,520"
       ]
      ],
      "title": "Teacher scale, step 5",
      "value": "$60,600",
      "detail": "now"
     },
     {
      "id": "12bde83f-392d-4b18-b087-ff12cd632249:10",
      "facts": [
       [
        "Steps only",
        "$63,285"
       ],
       [
        "3 percent",
        "$65,184"
       ],
       [
        "$1,500 each",
        "$64,785"
       ]
      ],
      "title": "Teacher scale, step 10",
      "value": "$62,700",
      "detail": "now"
     },
     {
      "id": "12bde83f-392d-4b18-b087-ff12cd632249:15",
      "facts": [
       [
        "Steps only",
        "$66,660"
       ],
       [
        "3 percent",
        "$68,660"
       ],
       [
        "$1,500 each",
        "$68,160"
       ]
      ],
      "title": "Teacher scale, step 15",
      "value": "$65,925",
      "detail": "now"
     },
     {
      "id": "12bde83f-392d-4b18-b087-ff12cd632249:20",
      "facts": [
       [
        "Steps only",
        "$70,785"
       ],
       [
        "3 percent",
        "$72,909"
       ],
       [
        "$1,500 each",
        "$72,285"
       ]
      ],
      "title": "Teacher scale, step 20",
      "value": "$69,900",
      "detail": "now"
     }
    ],
    "empty": "These plans have no steps.",
    "title": "What a person would earn",
    "footer": "The pay grade with the most people on each plan. Next year they are a step further on, unless the option holds steps."
   }
  ]
 },
 "hr/Required training": {
  "ref": null,
  "intro": "Who still owes a required training, and the trainings themselves. Finishing a staff course that counts for one clears it here.",
  "stack": "hr",
  "tiles": [
   {
    "tone": "bad",
    "label": "People overdue",
    "value": "16"
   },
   {
    "label": "Due in 30 days",
    "value": "0"
   },
   {
    "label": "Done",
    "value": "50%",
    "detail": "102 of 206"
   }
  ],
  "screen": "Required training",
  "search": {
   "q": null,
   "prompt": "Find a person, finished or not"
  },
  "actions": [
   {
    "id": "new",
    "args": {
     "p_id": null,
     "p_active": true
    },
    "call": "save_training_requirement",
    "done": "Added. It shows on the page of everyone it is for.",
    "label": "Add a required training",
    "style": "primary",
    "fields": [
     {
      "arg": "p_title",
      "kind": "text",
      "name": "p_title",
      "label": "Training",
      "required": true
     },
     {
      "arg": "p_basis",
      "help": "The law or the district policy. Leave it empty if you haven't read it.",
      "kind": "text",
      "name": "p_basis",
      "label": "What requires it",
      "required": false
     },
     {
      "arg": "p_audience",
      "kind": "choice",
      "name": "p_audience",
      "label": "Who takes it",
      "value": "All staff",
      "options": [
       {
        "label": "All staff",
        "value": "All staff"
       },
       {
        "label": "Campus staff",
        "value": "Campus staff"
       },
       {
        "label": "Teachers",
        "value": "Teachers"
       },
       {
        "label": "Hourly",
        "value": "Hourly"
       }
      ],
      "required": true
     },
     {
      "arg": "p_renews",
      "kind": "choice",
      "name": "p_renews",
      "label": "How often",
      "value": "Yearly",
      "options": [
       {
        "label": "Yearly",
        "value": "Yearly"
       },
       {
        "label": "Once",
        "value": "Once"
       },
       {
        "label": "Every 2 years",
        "value": "Every 2 years"
       }
      ],
      "required": true
     },
     {
      "as": "int",
      "arg": "p_due_month",
      "kind": "choice",
      "name": "p_due_month",
      "label": "Due month",
      "value": "10",
      "options": [
       {
        "label": "January",
        "value": "1"
       },
       {
        "label": "February",
        "value": "2"
       },
       {
        "label": "March",
        "value": "3"
       },
       {
        "label": "April",
        "value": "4"
       },
       {
        "label": "May",
        "value": "5"
       },
       {
        "label": "June",
        "value": "6"
       },
       {
        "label": "July",
        "value": "7"
       },
       {
        "label": "August",
        "value": "8"
       },
       {
        "label": "September",
        "value": "9"
       },
       {
        "label": "October",
        "value": "10"
       },
       {
        "label": "November",
        "value": "11"
       },
       {
        "label": "December",
        "value": "12"
       }
      ],
      "required": true
     },
     {
      "as": "int",
      "arg": "p_due_day",
      "kind": "number",
      "name": "p_due_day",
      "label": "Due day",
      "value": "1",
      "required": true
     }
    ]
   }
  ],
  "allowed": true,
  "private": true,
  "sections": [
   {
    "rows": [
     {
      "id": "d1000000-0000-0000-0000-000000000014|SUICIDE",
      "tone": "bad",
      "title": "Aaron Fisher",
      "value": "Due Oct 1, 2026",
      "detail": "Teacher, Chemistry · Suicide prevention",
      "status": "Overdue",
      "actions": [
       {
        "id": "done",
        "args": {
         "p_person": "d1000000-0000-0000-0000-000000000014",
         "p_requirement": "SUICIDE"
        },
        "call": "record_training",
        "done": "Recorded.",
        "label": "Record a finish",
        "fields": [
         {
          "arg": "p_completed_on",
          "kind": "date",
          "name": "p_completed_on",
          "label": "Day they finished",
          "value": "2026-12-29",
          "required": true
         },
         {
          "arg": "p_source",
          "kind": "text",
          "name": "p_source",
          "label": "Where they took it, or who provided it",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "d2000000-0000-0000-0000-000000000018|CHILD-ABUSE",
      "tone": "bad",
      "title": "Ana Delgado",
      "value": "Due Oct 1, 2026",
      "detail": "Substitute · Child abuse, trafficking and maltreatment prevention",
      "status": "Overdue",
      "actions": [
       {
        "id": "done",
        "args": {
         "p_person": "d2000000-0000-0000-0000-000000000018",
         "p_requirement": "CHILD-ABUSE"
        },
        "call": "record_training",
        "done": "Recorded.",
        "label": "Record a finish",
        "fields": [
         {
          "arg": "p_completed_on",
          "kind": "date",
          "name": "p_completed_on",
          "label": "Day they finished",
          "value": "2026-12-29",
          "required": true
         },
         {
          "arg": "p_source",
          "kind": "text",
          "name": "p_source",
          "label": "Where they took it, or who provided it",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "d2000000-0000-0000-0000-000000000015|CHILD-ABUSE",
      "tone": "bad",
      "title": "Ben Alvarez",
      "value": "Due Oct 1, 2026",
      "detail": "Substitute · Child abuse, trafficking and maltreatment prevention",
      "status": "Overdue",
      "actions": [
       {
        "id": "done",
        "args": {
         "p_person": "d2000000-0000-0000-0000-000000000015",
         "p_requirement": "CHILD-ABUSE"
        },
        "call": "record_training",
        "done": "Recorded.",
        "label": "Record a finish",
        "fields": [
         {
          "arg": "p_completed_on",
          "kind": "date",
          "name": "p_completed_on",
          "label": "Day they finished",
          "value": "2026-12-29",
          "required": true
         },
         {
          "arg": "p_source",
          "kind": "text",
          "name": "p_source",
          "label": "Where they took it, or who provided it",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "d2000000-0000-0000-0000-000000000005|SUICIDE",
      "tone": "bad",
      "title": "Bettye Morales",
      "value": "Due Oct 1, 2026",
      "detail": "Cafeteria Worker, Riverbend Elementary · Suicide prevention",
      "status": "Overdue",
      "actions": [
       {
        "id": "done",
        "args": {
         "p_person": "d2000000-0000-0000-0000-000000000005",
         "p_requirement": "SUICIDE"
        },
        "call": "record_training",
        "done": "Recorded.",
        "label": "Record a finish",
        "fields": [
         {
          "arg": "p_completed_on",
          "kind": "date",
          "name": "p_completed_on",
          "label": "Day they finished",
          "value": "2026-12-29",
          "required": true
         },
         {
          "arg": "p_source",
          "kind": "text",
          "name": "p_source",
          "label": "Where they took it, or who provided it",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "d1000000-0000-0000-0000-000000000007|SUICIDE",
      "tone": "bad",
      "title": "Grace Kim",
      "value": "Due Oct 1, 2026",
      "detail": "Teacher, Math 7 · Suicide prevention",
      "status": "Overdue",
      "actions": [
       {
        "id": "done",
        "args": {
         "p_person": "d1000000-0000-0000-0000-000000000007",
         "p_requirement": "SUICIDE"
        },
        "call": "record_training",
        "done": "Recorded.",
        "label": "Record a finish",
        "fields": [
         {
          "arg": "p_completed_on",
          "kind": "date",
          "name": "p_completed_on",
          "label": "Day they finished",
          "value": "2026-12-29",
          "required": true
         },
         {
          "arg": "p_source",
          "kind": "text",
          "name": "p_source",
          "label": "Where they took it, or who provided it",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "d1000000-0000-0000-0000-000000000004|SUICIDE",
      "tone": "bad",
      "title": "Jordan Patel",
      "value": "Due Oct 1, 2026",
      "detail": "Teacher, Grade 4 · Suicide prevention",
      "status": "Overdue",
      "actions": [
       {
        "id": "done",
        "args": {
         "p_person": "d1000000-0000-0000-0000-000000000004",
         "p_requirement": "SUICIDE"
        },
        "call": "record_training",
        "done": "Recorded.",
        "label": "Record a finish",
        "fields": [
         {
          "arg": "p_completed_on",
          "kind": "date",
          "name": "p_completed_on",
          "label": "Day they finished",
          "value": "2026-12-29",
          "required": true
         },
         {
          "arg": "p_source",
          "kind": "text",
          "name": "p_source",
          "label": "Where they took it, or who provided it",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "d1000000-0000-0000-0000-000000000005|SUICIDE",
      "tone": "bad",
      "title": "Lena Ortiz",
      "value": "Due Oct 1, 2026",
      "detail": "Teacher, Kindergarten · Suicide prevention",
      "status": "Overdue",
      "actions": [
       {
        "id": "done",
        "args": {
         "p_person": "d1000000-0000-0000-0000-000000000005",
         "p_requirement": "SUICIDE"
        },
        "call": "record_training",
        "done": "Recorded.",
        "label": "Record a finish",
        "fields": [
         {
          "arg": "p_completed_on",
          "kind": "date",
          "name": "p_completed_on",
          "label": "Day they finished",
          "value": "2026-12-29",
          "required": true
         },
         {
          "arg": "p_source",
          "kind": "text",
          "name": "p_source",
          "label": "Where they took it, or who provided it",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "d1000000-0000-0000-0000-000000000003|SUICIDE",
      "tone": "bad",
      "title": "Renee Castillo",
      "value": "Due Oct 1, 2026",
      "detail": "Principal, Founders High · Suicide prevention",
      "status": "Overdue",
      "actions": [
       {
        "id": "done",
        "args": {
         "p_person": "d1000000-0000-0000-0000-000000000003",
         "p_requirement": "SUICIDE"
        },
        "call": "record_training",
        "done": "Recorded.",
        "label": "Record a finish",
        "fields": [
         {
          "arg": "p_completed_on",
          "kind": "date",
          "name": "p_completed_on",
          "label": "Day they finished",
          "value": "2026-12-29",
          "required": true
         },
         {
          "arg": "p_source",
          "kind": "text",
          "name": "p_source",
          "label": "Where they took it, or who provided it",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "d1000000-0000-0000-0000-000000000006|CHILD-ABUSE",
      "tone": "bad",
      "title": "Sam Rivera",
      "value": "Due Oct 1, 2026",
      "detail": "Teacher, Special Education · Child abuse, trafficking and maltreatment prevention",
      "status": "Overdue",
      "actions": [
       {
        "id": "done",
        "args": {
         "p_person": "d1000000-0000-0000-0000-000000000006",
         "p_requirement": "CHILD-ABUSE"
        },
        "call": "record_training",
        "done": "Recorded.",
        "label": "Record a finish",
        "fields": [
         {
          "arg": "p_completed_on",
          "kind": "date",
          "name": "p_completed_on",
          "label": "Day they finished",
          "value": "2026-12-29",
          "required": true
         },
         {
          "arg": "p_source",
          "kind": "text",
          "name": "p_source",
          "label": "Where they took it, or who provided it",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "d2000000-0000-0000-0000-000000000001|BBP",
      "tone": "bad",
      "title": "Carmen Ruiz",
      "value": "Due Oct 15, 2026",
      "detail": "Assistant Principal, Riverbend Elementary · Bloodborne pathogens",
      "status": "Overdue",
      "actions": [
       {
        "id": "done",
        "args": {
         "p_person": "d2000000-0000-0000-0000-000000000001",
         "p_requirement": "BBP"
        },
        "call": "record_training",
        "done": "Recorded.",
        "label": "Record a finish",
        "fields": [
         {
          "arg": "p_completed_on",
          "kind": "date",
          "name": "p_completed_on",
          "label": "Day they finished",
          "value": "2026-12-29",
          "required": true
         },
         {
          "arg": "p_source",
          "kind": "text",
          "name": "p_source",
          "label": "Where they took it, or who provided it",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "d2000000-0000-0000-0000-000000000002|BBP",
      "tone": "bad",
      "title": "Dana Whitfield",
      "value": "Due Oct 15, 2026",
      "detail": "Counselor, Riverbend Elementary · Bloodborne pathogens",
      "status": "Overdue",
      "actions": [
       {
        "id": "done",
        "args": {
         "p_person": "d2000000-0000-0000-0000-000000000002",
         "p_requirement": "BBP"
        },
        "call": "record_training",
        "done": "Recorded.",
        "label": "Record a finish",
        "fields": [
         {
          "arg": "p_completed_on",
          "kind": "date",
          "name": "p_completed_on",
          "label": "Day they finished",
          "value": "2026-12-29",
          "required": true
         },
         {
          "arg": "p_source",
          "kind": "text",
          "name": "p_source",
          "label": "Where they took it, or who provided it",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "d1000000-0000-0000-0000-000000000003|BBP",
      "tone": "bad",
      "title": "Renee Castillo",
      "value": "Due Oct 15, 2026",
      "detail": "Principal, Founders High · Bloodborne pathogens",
      "status": "Overdue",
      "actions": [
       {
        "id": "done",
        "args": {
         "p_person": "d1000000-0000-0000-0000-000000000003",
         "p_requirement": "BBP"
        },
        "call": "record_training",
        "done": "Recorded.",
        "label": "Record a finish",
        "fields": [
         {
          "arg": "p_completed_on",
          "kind": "date",
          "name": "p_completed_on",
          "label": "Day they finished",
          "value": "2026-12-29",
          "required": true
         },
         {
          "arg": "p_source",
          "kind": "text",
          "name": "p_source",
          "label": "Where they took it, or who provided it",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "d1000000-0000-0000-0000-000000000014|TITLE-IX",
      "tone": "bad",
      "title": "Aaron Fisher",
      "value": "Due Nov 1, 2026",
      "detail": "Teacher, Chemistry · Title IX: sexual harassment",
      "status": "Overdue",
      "actions": [
       {
        "id": "done",
        "args": {
         "p_person": "d1000000-0000-0000-0000-000000000014",
         "p_requirement": "TITLE-IX"
        },
        "call": "record_training",
        "done": "Recorded.",
        "label": "Record a finish",
        "fields": [
         {
          "arg": "p_completed_on",
          "kind": "date",
          "name": "p_completed_on",
          "label": "Day they finished",
          "value": "2026-12-29",
          "required": true
         },
         {
          "arg": "p_source",
          "kind": "text",
          "name": "p_source",
          "label": "Where they took it, or who provided it",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "d2000000-0000-0000-0000-000000000018|TITLE-IX",
      "tone": "bad",
      "title": "Ana Delgado",
      "value": "Due Nov 1, 2026",
      "detail": "Substitute · Title IX: sexual harassment",
      "status": "Overdue",
      "actions": [
       {
        "id": "done",
        "args": {
         "p_person": "d2000000-0000-0000-0000-000000000018",
         "p_requirement": "TITLE-IX"
        },
        "call": "record_training",
        "done": "Recorded.",
        "label": "Record a finish",
        "fields": [
         {
          "arg": "p_completed_on",
          "kind": "date",
          "name": "p_completed_on",
          "label": "Day they finished",
          "value": "2026-12-29",
          "required": true
         },
         {
          "arg": "p_source",
          "kind": "text",
          "name": "p_source",
          "label": "Where they took it, or who provided it",
          "required": true
         }
        ]
       }
      ]
     }
    ],
    "empty": "Nobody owes any training.",
    "title": "Still to finish",
    "footer": "The first 100 of 104, earliest due date first. Find anyone else by name. Someone new has 30 days from the first day, or until everyone's date if that is later."
   },
   {
    "rows": [
     {
      "id": "CHILD-ABUSE",
      "open": {
       "ref": "CHILD-ABUSE",
       "screen": "Required training"
      },
      "facts": [
       [
        "What requires it",
        "TEC 38.0041; FFG(LEGAL)"
       ]
      ],
      "title": "Child abuse, trafficking and maltreatment prevention",
      "value": "34 of 37 done",
      "detail": "All staff · Yearly · Due October 1",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "CHILD-ABUSE"
        },
        "call": "save_training_requirement",
        "done": "Saved.",
        "label": "Change it",
        "fields": [
         {
          "arg": "p_title",
          "kind": "text",
          "name": "p_title",
          "label": "Training",
          "value": "Child abuse, trafficking and maltreatment prevention",
          "required": true
         },
         {
          "arg": "p_basis",
          "help": "The law or the district policy. Leave it empty if you haven't read it.",
          "kind": "text",
          "name": "p_basis",
          "label": "What requires it",
          "value": "TEC 38.0041; FFG(LEGAL)",
          "required": false
         },
         {
          "arg": "p_audience",
          "kind": "choice",
          "name": "p_audience",
          "label": "Who takes it",
          "value": "All staff",
          "options": [
           {
            "label": "All staff",
            "value": "All staff"
           },
           {
            "label": "Campus staff",
            "value": "Campus staff"
           },
           {
            "label": "Teachers",
            "value": "Teachers"
           },
           {
            "label": "Hourly",
            "value": "Hourly"
           }
          ],
          "required": true
         },
         {
          "arg": "p_renews",
          "kind": "choice",
          "name": "p_renews",
          "label": "How often",
          "value": "Yearly",
          "options": [
           {
            "label": "Yearly",
            "value": "Yearly"
           },
           {
            "label": "Once",
            "value": "Once"
           },
           {
            "label": "Every 2 years",
            "value": "Every 2 years"
           }
          ],
          "required": true
         },
         {
          "as": "int",
          "arg": "p_due_month",
          "kind": "choice",
          "name": "p_due_month",
          "label": "Due month",
          "value": "10",
          "options": [
           {
            "label": "January",
            "value": "1"
           },
           {
            "label": "February",
            "value": "2"
           },
           {
            "label": "March",
            "value": "3"
           },
           {
            "label": "April",
            "value": "4"
           },
           {
            "label": "May",
            "value": "5"
           },
           {
            "label": "June",
            "value": "6"
           },
           {
            "label": "July",
            "value": "7"
           },
           {
            "label": "August",
            "value": "8"
           },
           {
            "label": "September",
            "value": "9"
           },
           {
            "label": "October",
            "value": "10"
           },
           {
            "label": "November",
            "value": "11"
           },
           {
            "label": "December",
            "value": "12"
           }
          ],
          "required": true
         },
         {
          "as": "int",
          "arg": "p_due_day",
          "kind": "number",
          "name": "p_due_day",
          "label": "Due day",
          "value": "1",
          "required": true
         },
         {
          "as": "bool",
          "arg": "p_active",
          "kind": "yesno",
          "name": "p_active",
          "label": "Ask for it now?",
          "value": "Yes",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "SUICIDE",
      "open": {
       "ref": "SUICIDE",
       "screen": "Required training"
      },
      "facts": [
       [
        "What requires it",
        "TEC 21.451; Health and Safety Code 161.325"
       ]
      ],
      "title": "Suicide prevention",
      "value": "17 of 23 done",
      "detail": "Campus staff · Yearly · Due October 1",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "SUICIDE"
        },
        "call": "save_training_requirement",
        "done": "Saved.",
        "label": "Change it",
        "fields": [
         {
          "arg": "p_title",
          "kind": "text",
          "name": "p_title",
          "label": "Training",
          "value": "Suicide prevention",
          "required": true
         },
         {
          "arg": "p_basis",
          "help": "The law or the district policy. Leave it empty if you haven't read it.",
          "kind": "text",
          "name": "p_basis",
          "label": "What requires it",
          "value": "TEC 21.451; Health and Safety Code 161.325",
          "required": false
         },
         {
          "arg": "p_audience",
          "kind": "choice",
          "name": "p_audience",
          "label": "Who takes it",
          "value": "Campus staff",
          "options": [
           {
            "label": "All staff",
            "value": "All staff"
           },
           {
            "label": "Campus staff",
            "value": "Campus staff"
           },
           {
            "label": "Teachers",
            "value": "Teachers"
           },
           {
            "label": "Hourly",
            "value": "Hourly"
           }
          ],
          "required": true
         },
         {
          "arg": "p_renews",
          "kind": "choice",
          "name": "p_renews",
          "label": "How often",
          "value": "Yearly",
          "options": [
           {
            "label": "Yearly",
            "value": "Yearly"
           },
           {
            "label": "Once",
            "value": "Once"
           },
           {
            "label": "Every 2 years",
            "value": "Every 2 years"
           }
          ],
          "required": true
         },
         {
          "as": "int",
          "arg": "p_due_month",
          "kind": "choice",
          "name": "p_due_month",
          "label": "Due month",
          "value": "10",
          "options": [
           {
            "label": "January",
            "value": "1"
           },
           {
            "label": "February",
            "value": "2"
           },
           {
            "label": "March",
            "value": "3"
           },
           {
            "label": "April",
            "value": "4"
           },
           {
            "label": "May",
            "value": "5"
           },
           {
            "label": "June",
            "value": "6"
           },
           {
            "label": "July",
            "value": "7"
           },
           {
            "label": "August",
            "value": "8"
           },
           {
            "label": "September",
            "value": "9"
           },
           {
            "label": "October",
            "value": "10"
           },
           {
            "label": "November",
            "value": "11"
           },
           {
            "label": "December",
            "value": "12"
           }
          ],
          "required": true
         },
         {
          "as": "int",
          "arg": "p_due_day",
          "kind": "number",
          "name": "p_due_day",
          "label": "Due day",
          "value": "1",
          "required": true
         },
         {
          "as": "bool",
          "arg": "p_active",
          "kind": "yesno",
          "name": "p_active",
          "label": "Ask for it now?",
          "value": "Yes",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "BBP",
      "open": {
       "ref": "BBP",
       "screen": "Required training"
      },
      "facts": [
       [
        "What requires it",
        "29 CFR 1910.1030 (district practice for campus staff)"
       ]
      ],
      "title": "Bloodborne pathogens",
      "value": "20 of 23 done",
      "detail": "Campus staff · Yearly · Due October 15",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "BBP"
        },
        "call": "save_training_requirement",
        "done": "Saved.",
        "label": "Change it",
        "fields": [
         {
          "arg": "p_title",
          "kind": "text",
          "name": "p_title",
          "label": "Training",
          "value": "Bloodborne pathogens",
          "required": true
         },
         {
          "arg": "p_basis",
          "help": "The law or the district policy. Leave it empty if you haven't read it.",
          "kind": "text",
          "name": "p_basis",
          "label": "What requires it",
          "value": "29 CFR 1910.1030 (district practice for campus staff)",
          "required": false
         },
         {
          "arg": "p_audience",
          "kind": "choice",
          "name": "p_audience",
          "label": "Who takes it",
          "value": "Campus staff",
          "options": [
           {
            "label": "All staff",
            "value": "All staff"
           },
           {
            "label": "Campus staff",
            "value": "Campus staff"
           },
           {
            "label": "Teachers",
            "value": "Teachers"
           },
           {
            "label": "Hourly",
            "value": "Hourly"
           }
          ],
          "required": true
         },
         {
          "arg": "p_renews",
          "kind": "choice",
          "name": "p_renews",
          "label": "How often",
          "value": "Yearly",
          "options": [
           {
            "label": "Yearly",
            "value": "Yearly"
           },
           {
            "label": "Once",
            "value": "Once"
           },
           {
            "label": "Every 2 years",
            "value": "Every 2 years"
           }
          ],
          "required": true
         },
         {
          "as": "int",
          "arg": "p_due_month",
          "kind": "choice",
          "name": "p_due_month",
          "label": "Due month",
          "value": "10",
          "options": [
           {
            "label": "January",
            "value": "1"
           },
           {
            "label": "February",
            "value": "2"
           },
           {
            "label": "March",
            "value": "3"
           },
           {
            "label": "April",
            "value": "4"
           },
           {
            "label": "May",
            "value": "5"
           },
           {
            "label": "June",
            "value": "6"
           },
           {
            "label": "July",
            "value": "7"
           },
           {
            "label": "August",
            "value": "8"
           },
           {
            "label": "September",
            "value": "9"
           },
           {
            "label": "October",
            "value": "10"
           },
           {
            "label": "November",
            "value": "11"
           },
           {
            "label": "December",
            "value": "12"
           }
          ],
          "required": true
         },
         {
          "as": "int",
          "arg": "p_due_day",
          "kind": "number",
          "name": "p_due_day",
          "label": "Due day",
          "value": "15",
          "required": true
         },
         {
          "as": "bool",
          "arg": "p_active",
          "kind": "yesno",
          "name": "p_active",
          "label": "Ask for it now?",
          "value": "Yes",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "TITLE-IX",
      "open": {
       "ref": "TITLE-IX",
       "screen": "Required training"
      },
      "facts": [
       [
        "What requires it",
        "34 CFR 106.45(b)(1)(iii)"
       ]
      ],
      "title": "Title IX: sexual harassment",
      "value": "29 of 37 done",
      "detail": "All staff · Yearly · Due November 1",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "TITLE-IX"
        },
        "call": "save_training_requirement",
        "done": "Saved.",
        "label": "Change it",
        "fields": [
         {
          "arg": "p_title",
          "kind": "text",
          "name": "p_title",
          "label": "Training",
          "value": "Title IX: sexual harassment",
          "required": true
         },
         {
          "arg": "p_basis",
          "help": "The law or the district policy. Leave it empty if you haven't read it.",
          "kind": "text",
          "name": "p_basis",
          "label": "What requires it",
          "value": "34 CFR 106.45(b)(1)(iii)",
          "required": false
         },
         {
          "arg": "p_audience",
          "kind": "choice",
          "name": "p_audience",
          "label": "Who takes it",
          "value": "All staff",
          "options": [
           {
            "label": "All staff",
            "value": "All staff"
           },
           {
            "label": "Campus staff",
            "value": "Campus staff"
           },
           {
            "label": "Teachers",
            "value": "Teachers"
           },
           {
            "label": "Hourly",
            "value": "Hourly"
           }
          ],
          "required": true
         },
         {
          "arg": "p_renews",
          "kind": "choice",
          "name": "p_renews",
          "label": "How often",
          "value": "Yearly",
          "options": [
           {
            "label": "Yearly",
            "value": "Yearly"
           },
           {
            "label": "Once",
            "value": "Once"
           },
           {
            "label": "Every 2 years",
            "value": "Every 2 years"
           }
          ],
          "required": true
         },
         {
          "as": "int",
          "arg": "p_due_month",
          "kind": "choice",
          "name": "p_due_month",
          "label": "Due month",
          "value": "11",
          "options": [
           {
            "label": "January",
            "value": "1"
           },
           {
            "label": "February",
            "value": "2"
           },
           {
            "label": "March",
            "value": "3"
           },
           {
            "label": "April",
            "value": "4"
           },
           {
            "label": "May",
            "value": "5"
           },
           {
            "label": "June",
            "value": "6"
           },
           {
            "label": "July",
            "value": "7"
           },
           {
            "label": "August",
            "value": "8"
           },
           {
            "label": "September",
            "value": "9"
           },
           {
            "label": "October",
            "value": "10"
           },
           {
            "label": "November",
            "value": "11"
           },
           {
            "label": "December",
            "value": "12"
           }
          ],
          "required": true
         },
         {
          "as": "int",
          "arg": "p_due_day",
          "kind": "number",
          "name": "p_due_day",
          "label": "Due day",
          "value": "1",
          "required": true
         },
         {
          "as": "bool",
          "arg": "p_active",
          "kind": "yesno",
          "name": "p_active",
          "label": "Ask for it now?",
          "value": "Yes",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "CYBER",
      "open": {
       "ref": "CYBER",
       "screen": "Required training"
      },
      "facts": [
       [
        "What requires it",
        "Gov't Code 2054.5191"
       ]
      ],
      "title": "Cybersecurity awareness",
      "value": "1 of 37 done",
      "detail": "All staff · Yearly · Due June 14",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "CYBER"
        },
        "call": "save_training_requirement",
        "done": "Saved.",
        "label": "Change it",
        "fields": [
         {
          "arg": "p_title",
          "kind": "text",
          "name": "p_title",
          "label": "Training",
          "value": "Cybersecurity awareness",
          "required": true
         },
         {
          "arg": "p_basis",
          "help": "The law or the district policy. Leave it empty if you haven't read it.",
          "kind": "text",
          "name": "p_basis",
          "label": "What requires it",
          "value": "Gov't Code 2054.5191",
          "required": false
         },
         {
          "arg": "p_audience",
          "kind": "choice",
          "name": "p_audience",
          "label": "Who takes it",
          "value": "All staff",
          "options": [
           {
            "label": "All staff",
            "value": "All staff"
           },
           {
            "label": "Campus staff",
            "value": "Campus staff"
           },
           {
            "label": "Teachers",
            "value": "Teachers"
           },
           {
            "label": "Hourly",
            "value": "Hourly"
           }
          ],
          "required": true
         },
         {
          "arg": "p_renews",
          "kind": "choice",
          "name": "p_renews",
          "label": "How often",
          "value": "Yearly",
          "options": [
           {
            "label": "Yearly",
            "value": "Yearly"
           },
           {
            "label": "Once",
            "value": "Once"
           },
           {
            "label": "Every 2 years",
            "value": "Every 2 years"
           }
          ],
          "required": true
         },
         {
          "as": "int",
          "arg": "p_due_month",
          "kind": "choice",
          "name": "p_due_month",
          "label": "Due month",
          "value": "6",
          "options": [
           {
            "label": "January",
            "value": "1"
           },
           {
            "label": "February",
            "value": "2"
           },
           {
            "label": "March",
            "value": "3"
           },
           {
            "label": "April",
            "value": "4"
           },
           {
            "label": "May",
            "value": "5"
           },
           {
            "label": "June",
            "value": "6"
           },
           {
            "label": "July",
            "value": "7"
           },
           {
            "label": "August",
            "value": "8"
           },
           {
            "label": "September",
            "value": "9"
           },
           {
            "label": "October",
            "value": "10"
           },
           {
            "label": "November",
            "value": "11"
           },
           {
            "label": "December",
            "value": "12"
           }
          ],
          "required": true
         },
         {
          "as": "int",
          "arg": "p_due_day",
          "kind": "number",
          "name": "p_due_day",
          "label": "Due day",
          "value": "14",
          "required": true
         },
         {
          "as": "bool",
          "arg": "p_active",
          "kind": "yesno",
          "name": "p_active",
          "label": "Ask for it now?",
          "value": "Yes",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "DYSLEXIA",
      "open": {
       "ref": "DYSLEXIA",
       "screen": "Required training"
      },
      "facts": [
       [
        "What requires it",
        "TEC 21.054(b)"
       ]
      ],
      "title": "Dyslexia and related disorders",
      "value": "1 of 12 done",
      "detail": "Teachers · Once · Due June 1",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "DYSLEXIA"
        },
        "call": "save_training_requirement",
        "done": "Saved.",
        "label": "Change it",
        "fields": [
         {
          "arg": "p_title",
          "kind": "text",
          "name": "p_title",
          "label": "Training",
          "value": "Dyslexia and related disorders",
          "required": true
         },
         {
          "arg": "p_basis",
          "help": "The law or the district policy. Leave it empty if you haven't read it.",
          "kind": "text",
          "name": "p_basis",
          "label": "What requires it",
          "value": "TEC 21.054(b)",
          "required": false
         },
         {
          "arg": "p_audience",
          "kind": "choice",
          "name": "p_audience",
          "label": "Who takes it",
          "value": "Teachers",
          "options": [
           {
            "label": "All staff",
            "value": "All staff"
           },
           {
            "label": "Campus staff",
            "value": "Campus staff"
           },
           {
            "label": "Teachers",
            "value": "Teachers"
           },
           {
            "label": "Hourly",
            "value": "Hourly"
           }
          ],
          "required": true
         },
         {
          "arg": "p_renews",
          "kind": "choice",
          "name": "p_renews",
          "label": "How often",
          "value": "Once",
          "options": [
           {
            "label": "Yearly",
            "value": "Yearly"
           },
           {
            "label": "Once",
            "value": "Once"
           },
           {
            "label": "Every 2 years",
            "value": "Every 2 years"
           }
          ],
          "required": true
         },
         {
          "as": "int",
          "arg": "p_due_month",
          "kind": "choice",
          "name": "p_due_month",
          "label": "Due month",
          "value": "6",
          "options": [
           {
            "label": "January",
            "value": "1"
           },
           {
            "label": "February",
            "value": "2"
           },
           {
            "label": "March",
            "value": "3"
           },
           {
            "label": "April",
            "value": "4"
           },
           {
            "label": "May",
            "value": "5"
           },
           {
            "label": "June",
            "value": "6"
           },
           {
            "label": "July",
            "value": "7"
           },
           {
            "label": "August",
            "value": "8"
           },
           {
            "label": "September",
            "value": "9"
           },
           {
            "label": "October",
            "value": "10"
           },
           {
            "label": "November",
            "value": "11"
           },
           {
            "label": "December",
            "value": "12"
           }
          ],
          "required": true
         },
         {
          "as": "int",
          "arg": "p_due_day",
          "kind": "number",
          "name": "p_due_day",
          "label": "Due day",
          "value": "1",
          "required": true
         },
         {
          "as": "bool",
          "arg": "p_active",
          "kind": "yesno",
          "name": "p_active",
          "label": "Ask for it now?",
          "value": "Yes",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "LIFTING",
      "open": {
       "ref": "LIFTING",
       "screen": "Required training"
      },
      "facts": [
       [
        "What requires it",
        "District practice"
       ]
      ],
      "title": "Lifting and ladders",
      "value": "0 of 37 done",
      "detail": "All staff · Yearly · Due March 1",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "LIFTING"
        },
        "call": "save_training_requirement",
        "done": "Saved.",
        "label": "Change it",
        "fields": [
         {
          "arg": "p_title",
          "kind": "text",
          "name": "p_title",
          "label": "Training",
          "value": "Lifting and ladders",
          "required": true
         },
         {
          "arg": "p_basis",
          "help": "The law or the district policy. Leave it empty if you haven't read it.",
          "kind": "text",
          "name": "p_basis",
          "label": "What requires it",
          "value": "District practice",
          "required": false
         },
         {
          "arg": "p_audience",
          "kind": "choice",
          "name": "p_audience",
          "label": "Who takes it",
          "value": "All staff",
          "options": [
           {
            "label": "All staff",
            "value": "All staff"
           },
           {
            "label": "Campus staff",
            "value": "Campus staff"
           },
           {
            "label": "Teachers",
            "value": "Teachers"
           },
           {
            "label": "Hourly",
            "value": "Hourly"
           }
          ],
          "required": true
         },
         {
          "arg": "p_renews",
          "kind": "choice",
          "name": "p_renews",
          "label": "How often",
          "value": "Yearly",
          "options": [
           {
            "label": "Yearly",
            "value": "Yearly"
           },
           {
            "label": "Once",
            "value": "Once"
           },
           {
            "label": "Every 2 years",
            "value": "Every 2 years"
           }
          ],
          "required": true
         },
         {
          "as": "int",
          "arg": "p_due_month",
          "kind": "choice",
          "name": "p_due_month",
          "label": "Due month",
          "value": "3",
          "options": [
           {
            "label": "January",
            "value": "1"
           },
           {
            "label": "February",
            "value": "2"
           },
           {
            "label": "March",
            "value": "3"
           },
           {
            "label": "April",
            "value": "4"
           },
           {
            "label": "May",
            "value": "5"
           },
           {
            "label": "June",
            "value": "6"
           },
           {
            "label": "July",
            "value": "7"
           },
           {
            "label": "August",
            "value": "8"
           },
           {
            "label": "September",
            "value": "9"
           },
           {
            "label": "October",
            "value": "10"
           },
           {
            "label": "November",
            "value": "11"
           },
           {
            "label": "December",
            "value": "12"
           }
          ],
          "required": true
         },
         {
          "as": "int",
          "arg": "p_due_day",
          "kind": "number",
          "name": "p_due_day",
          "label": "Due day",
          "value": "1",
          "required": true
         },
         {
          "as": "bool",
          "arg": "p_active",
          "kind": "yesno",
          "name": "p_active",
          "label": "Ask for it now?",
          "value": "Yes",
          "required": true
         }
        ]
       }
      ]
     }
    ],
    "empty": "No training is asked for yet.",
    "title": "Required trainings"
   }
  ]
 },
 "hr/Service records": {
  "ref": null,
  "intro": "Where each person has worked, and how many years count for pay.",
  "stack": "hr",
  "tiles": [
   {
    "label": "Employees with a record",
    "value": "7",
    "detail": "of 27"
   },
   {
    "tone": "warn",
    "label": "Years waiting for a second person",
    "value": "6"
   },
   {
    "label": "Records asked for",
    "value": "2"
   },
   {
    "label": "Retirees working",
    "value": "1"
   }
  ],
  "screen": "Service records",
  "search": {
   "q": null,
   "prompt": "Find an employee by name or ID"
  },
  "actions": [],
  "allowed": true,
  "private": true,
  "sections": [
   {
    "rows": [
     {
      "id": "d2000000-0000-0000-0000-000000000002",
      "open": {
       "ref": "d2000000-0000-0000-0000-000000000002",
       "screen": "Service records"
      },
      "title": "Dana Whitfield (synthetic)",
      "value": "1 year",
      "detail": "Old Mill Schools (synthetic) · Entered by Demo HR Specialist"
     },
     {
      "id": "d0000000-0000-0000-0000-000000000012",
      "open": {
       "ref": "d0000000-0000-0000-0000-000000000012",
       "screen": "Service records"
      },
      "title": "Demo Teacher",
      "value": "4 years",
      "detail": "Lakeside Charter Schools (synthetic) · Entered by Demo HR Specialist"
     },
     {
      "id": "d1000000-0000-0000-0000-000000000005",
      "open": {
       "ref": "d1000000-0000-0000-0000-000000000005",
       "screen": "Service records"
      },
      "title": "Lena Ortiz (synthetic)",
      "value": "1 year",
      "detail": "Pine Hollow ISD (synthetic) · Entered by Demo HR Specialist"
     }
    ],
    "empty": "Every year has been checked.",
    "title": "Waiting for a second person"
   },
   {
    "rows": [
     {
      "id": "24926798-422a-4ff4-8e29-f68e92f7112c",
      "open": {
       "ref": "d1000000-0000-0000-0000-000000000005",
       "screen": "Service records"
      },
      "tone": "warn",
      "title": "Lena Ortiz (synthetic)",
      "detail": "Asked Old Mill Schools (synthetic) · Nov 19, 2026 · records@oldmill.example · Two years, she says. Called on the second week.",
      "status": "35 days",
      "actions": [
       {
        "id": "done",
        "args": {
         "p_id": "24926798-422a-4ff4-8e29-f68e92f7112c",
         "p_way": "Ask for it",
         "p_note": "Two years, she says. Called on the second week.",
         "p_person": "d1000000-0000-0000-0000-000000000005",
         "p_contact": "records@oldmill.example",
         "p_asked_on": "2026-11-19",
         "p_district": "Old Mill Schools (synthetic)"
        },
        "call": "save_service_request",
        "done": "Saved.",
        "label": "It came in",
        "fields": [
         {
          "arg": "p_closed_on",
          "kind": "date",
          "name": "p_closed_on",
          "label": "Day",
          "value": "2026-12-24",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "b4925c40-9bfc-4702-a9ae-71715365134d",
      "open": {
       "ref": "e5000000-0000-0000-0000-000000000001",
       "screen": "Service records"
      },
      "title": "Nina Calder (synthetic)",
      "detail": "Cypress Bend ISD (synthetic) asked for it · Dec 20, 2026 · hr@cypressbend.example",
      "status": "4 days",
      "actions": [
       {
        "id": "done",
        "args": {
         "p_id": "b4925c40-9bfc-4702-a9ae-71715365134d",
         "p_way": "Send it",
         "p_note": null,
         "p_person": "e5000000-0000-0000-0000-000000000001",
         "p_contact": "hr@cypressbend.example",
         "p_asked_on": "2026-12-20",
         "p_district": "Cypress Bend ISD (synthetic)"
        },
        "call": "save_service_request",
        "done": "Saved.",
        "label": "It was sent",
        "fields": [
         {
          "arg": "p_closed_on",
          "kind": "date",
          "name": "p_closed_on",
          "label": "Day",
          "value": "2026-12-24",
          "required": true
         }
        ]
       }
      ]
     }
    ],
    "empty": "No record is out.",
    "title": "Asked for or sent"
   },
   {
    "rows": [
     {
      "id": "d1000000-0000-0000-0000-000000000015",
      "open": {
       "ref": "d1000000-0000-0000-0000-000000000015",
       "screen": "Service records"
      },
      "tone": "bad",
      "title": "Rosa Mendez (synthetic)",
      "value": "140.6 hours",
      "detail": "Retired May 31, 2018 · 8.5 hours last month",
      "status": "Over the hours"
     }
    ],
    "empty": "Nobody is marked as a retiree.",
    "title": "Retirees working here",
    "footer": "Past 92 hours in a month, check with TRS before they work more. Work for another covered employer counts too, and isn't known here."
   }
  ]
 },
 "learning/Class lists and grades": {
  "ref": "period:d9b63bb2-4351-40ad-98b1-1e48800df83b",
  "note": "Not connected in this demo. The preview and the file work on made-up data.",
  "pick": {
   "ref": "period:d9b63bb2-4351-40ad-98b1-1e48800df83b",
   "label": "Grading period",
   "options": [
    {
     "label": "Six weeks 4",
     "value": "period:d9b63bb2-4351-40ad-98b1-1e48800df83b"
    },
    {
     "label": "Six weeks 3",
     "value": "period:d61d3e83-db5c-41a7-bfbb-cd95f44f2f31"
    },
    {
     "label": "Six weeks 2",
     "value": "period:2a50dfc4-1f55-4a41-a082-b2340b14091a"
    },
    {
     "label": "Six weeks 1",
     "value": "period:7d09b4e5-9b91-4ad1-b7ce-c80f669eda34"
    }
   ]
  },
  "empty": "No grading period has started yet.",
  "intro": "Class lists from the student system, and grades back to it.",
  "stack": "learning",
  "tiles": [],
  "screen": "Class lists and grades",
  "actions": [],
  "allowed": true,
  "private": true,
  "sections": [
   {
    "rows": [
     {
      "id": "ce02dea9-01ba-4fd3-acac-eb25836e1beb",
      "open": {
       "ref": "ce02dea9-01ba-4fd3-acac-eb25836e1beb:d9b63bb2-4351-40ad-98b1-1e48800df83b",
       "screen": "Class lists and grades"
      },
      "title": "Math, Grade 3 (period 1)",
      "detail": "10 of 12 have an average.",
      "status": "Not sent"
     },
     {
      "id": "9a00619e-f533-460f-9107-fad57d34f8f0",
      "open": {
       "ref": "9a00619e-f533-460f-9107-fad57d34f8f0:d9b63bb2-4351-40ad-98b1-1e48800df83b",
       "screen": "Class lists and grades"
      },
      "title": "Reading, Grade 3 (period 2)",
      "detail": "9 of 12 have an average.",
      "status": "Not sent"
     },
     {
      "id": "176989be-cb3f-4e40-8b79-772d19eb1d43",
      "open": {
       "ref": "176989be-cb3f-4e40-8b79-772d19eb1d43:d9b63bb2-4351-40ad-98b1-1e48800df83b",
       "screen": "Class lists and grades"
      },
      "title": "Story and number time, Kindergarten (demo)",
      "detail": "0 of 6 have an average.",
      "status": "No averages yet"
     }
    ],
    "empty": "None of your classes has this period.",
    "title": "Your classes",
    "footer": "Open a class to see every average before it goes.",
    "actions": [
     {
      "id": "all",
      "args": {
       "p_period": "d9b63bb2-4351-40ad-98b1-1e48800df83b"
      },
      "call": "send_grades",
      "done": "{said}",
      "label": "Make the file for all my classes",
      "fields": [],
      "confirm": "Make the files with every average of all your classes?"
     }
    ]
   }
  ]
 },
 "learning/Class notices": {
  "ref": null,
  "note": null,
  "intro": "What we tell you about the classes you teach.",
  "stack": "learning",
  "screen": "Class notices",
  "actions": [
   {
    "id": "choose",
    "args": {
     "p_as": "staff"
    },
    "call": "save_class_notices",
    "done": "Saved.",
    "intro": "However much happens, you get one notice at a time.",
    "label": "Change what we tell you",
    "style": "primary",
    "fields": [
     {
      "arg": "p_waiting",
      "help": "Turned in, and waiting for a grade longer than your district allows.",
      "kind": "choice",
      "name": "p_waiting",
      "label": "Work waiting too long",
      "value": "weekly",
      "options": [
       {
        "label": "Don't tell me",
        "value": "off"
       },
       {
        "label": "Once a day, in the afternoon",
        "value": "daily"
       },
       {
        "label": "Once a week, on Friday",
        "value": "weekly"
       }
      ],
      "required": true
     },
     {
      "arg": "p_late_in",
      "help": "Work that came in after it was due.",
      "kind": "choice",
      "name": "p_late_in",
      "label": "Turned in late",
      "value": "off",
      "options": [
       {
        "label": "Don't tell me",
        "value": "off"
       },
       {
        "label": "Soon after it happens",
        "value": "now"
       },
       {
        "label": "Once a day, in the afternoon",
        "value": "daily"
       },
       {
        "label": "Once a week, on Friday",
        "value": "weekly"
       }
      ],
      "required": true
     },
     {
      "as": "bool",
      "arg": "p_email",
      "kind": "yesno",
      "name": "p_email",
      "label": "By email",
      "value": "No",
      "required": false
     },
     {
      "arg": "p_quiet_from",
      "kind": "choice",
      "name": "p_quiet_from",
      "label": "Quiet hours start",
      "value": "21:00",
      "options": [
       {
        "label": "12:00 AM",
        "value": "00:00"
       },
       {
        "label": "1:00 AM",
        "value": "01:00"
       },
       {
        "label": "2:00 AM",
        "value": "02:00"
       },
       {
        "label": "3:00 AM",
        "value": "03:00"
       },
       {
        "label": "4:00 AM",
        "value": "04:00"
       },
       {
        "label": "5:00 AM",
        "value": "05:00"
       },
       {
        "label": "6:00 AM",
        "value": "06:00"
       },
       {
        "label": "7:00 AM",
        "value": "07:00"
       },
       {
        "label": "8:00 AM",
        "value": "08:00"
       },
       {
        "label": "9:00 AM",
        "value": "09:00"
       },
       {
        "label": "10:00 AM",
        "value": "10:00"
       },
       {
        "label": "11:00 AM",
        "value": "11:00"
       },
       {
        "label": "12:00 PM",
        "value": "12:00"
       },
       {
        "label": "1:00 PM",
        "value": "13:00"
       },
       {
        "label": "9:00 PM",
        "value": "21:00"
       }
      ],
      "required": false
     },
     {
      "arg": "p_quiet_to",
      "kind": "choice",
      "name": "p_quiet_to",
      "label": "Quiet hours end",
      "value": "06:00",
      "options": [
       {
        "label": "12:00 AM",
        "value": "00:00"
       },
       {
        "label": "1:00 AM",
        "value": "01:00"
       },
       {
        "label": "2:00 AM",
        "value": "02:00"
       },
       {
        "label": "3:00 AM",
        "value": "03:00"
       },
       {
        "label": "4:00 AM",
        "value": "04:00"
       },
       {
        "label": "5:00 AM",
        "value": "05:00"
       },
       {
        "label": "6:00 AM",
        "value": "06:00"
       },
       {
        "label": "7:00 AM",
        "value": "07:00"
       },
       {
        "label": "8:00 AM",
        "value": "08:00"
       },
       {
        "label": "9:00 AM",
        "value": "09:00"
       },
       {
        "label": "10:00 AM",
        "value": "10:00"
       },
       {
        "label": "11:00 AM",
        "value": "11:00"
       },
       {
        "label": "12:00 PM",
        "value": "12:00"
       },
       {
        "label": "1:00 PM",
        "value": "13:00"
       }
      ],
      "required": false
     }
    ],
    "submit": "Save"
   }
  ],
  "allowed": true,
  "private": true,
  "sections": [
   {
    "rows": [
     {
      "id": "de680000-0000-0000-0000-000000000005",
      "tone": "warn",
      "title": "Waiting too long for a grade: 2.",
      "detail": "Sun, Dec 20, 10:35 AM",
      "status": "New"
     }
    ],
    "empty": "Nothing yet.",
    "title": "Lately",
    "footer": "These are in your bell too."
   },
   {
    "rows": [
     {
      "id": "waiting",
      "title": "Work waiting too long",
      "value": "Once a week, on Friday",
      "detail": "Turned in, and waiting for a grade longer than your district allows."
     },
     {
      "id": "late_in",
      "title": "Turned in late",
      "value": "Don't tell me",
      "detail": "Work that came in after it was due."
     },
     {
      "id": "email",
      "title": "By email",
      "value": "No",
      "detail": "One short email. It says only that there is something new."
     },
     {
      "id": "quiet",
      "title": "Quiet hours",
      "value": "9:00 PM to 6:00 AM",
      "detail": "Nothing is sent then. What happens waits until they end."
     }
    ],
    "empty": "Nothing.",
    "title": "What we tell you",
    "footer": "An email or a notice on a phone never names a student, a grade or an amount."
   }
  ]
 },
 "learning/District tests": {
  "ref": null,
  "intro": "One test, written once and given to every class of a course. Each class gets its own copy, and the results come back together.",
  "stack": "learning",
  "tiles": [],
  "screen": "District tests",
  "actions": [
   {
    "id": "new",
    "args": {},
    "call": "create_district_test",
    "done": "Started. Open it to write the questions and choose the days.",
    "label": "New district test",
    "style": "primary",
    "fields": [
     {
      "arg": "p_title",
      "kind": "text",
      "name": "p_title",
      "label": "Name",
      "required": true
     },
     {
      "arg": "p_course",
      "help": "You can add more courses next.",
      "kind": "choice",
      "name": "p_course",
      "label": "Course",
      "options": [
       {
        "label": "Algebra II",
        "value": "67ba56ce-2ac1-4ca3-81d4-d5f305d359a4"
       },
       {
        "label": "Art I",
        "value": "f395202c-bc65-4546-b6e9-92946418ecd4"
       },
       {
        "label": "Biology",
        "value": "04ed9506-894c-41ea-9391-215e848420eb"
       },
       {
        "label": "Chemistry",
        "value": "1afaf98a-f816-444c-91bb-6714138ec004"
       },
       {
        "label": "English III",
        "value": "ea702b58-36ab-4e37-a23a-7cccbfb67a6c"
       },
       {
        "label": "English, Grade 6",
        "value": "34fcea2e-84a0-4e6b-844e-691748869c73"
       },
       {
        "label": "Health",
        "value": "4555b6b0-52bd-4380-9900-e22b69ae26cf"
       },
       {
        "label": "Kindergarten",
        "value": "f05d2d51-fef3-4c99-932e-09be55d985d8"
       },
       {
        "label": "Math, Grade 3",
        "value": "99d19007-f491-456e-ac3c-ced760f25504"
       },
       {
        "label": "Math, Grade 7",
        "value": "2066b13f-8eec-4c60-8d9a-4e138bd0bc77"
       },
       {
        "label": "Reading, Grade 3",
        "value": "aedf6c72-4a60-4a66-987b-51528acd423f"
       },
       {
        "label": "Spanish II",
        "value": "b0aac78e-1bf4-4393-9ea8-99e1d5b659ca"
       },
       {
        "label": "Speech",
        "value": "3fe62b09-8496-4b75-923b-87653d18b947"
       },
       {
        "label": "Story and number time, Kindergarten",
        "value": "82da83a6-c85e-4a4b-a97f-407a7bf90277"
       }
      ],
      "required": true
     }
    ],
    "submit": "Start it"
   }
  ],
  "allowed": true,
  "private": true,
  "sections": [
   {
    "rows": [
     {
      "id": "c31241b9-5447-402d-a458-e2a265cda096",
      "open": {
       "ref": "c31241b9-5447-402d-a458-e2a265cda096",
       "screen": "District tests"
      },
      "title": "Fall math check, Grade 3 (demo)",
      "value": "2 classes",
      "detail": "Math, Grade 3 · Dec 15, 2026, 8:00 AM to Dec 21, 2026, 3:30 PM",
      "status": "Closed"
     },
     {
      "id": "b6920cd6-e6de-48ec-b089-5a803be3fc57",
      "open": {
       "ref": "b6920cd6-e6de-48ec-b089-5a803be3fc57",
       "screen": "District tests"
      },
      "tone": "warn",
      "title": "Winter math check, Grade 3 (demo)",
      "detail": "Math, Grade 3 · No days yet",
      "status": "Draft"
     }
    ],
    "empty": "No district test yet.",
    "title": "Tests"
   }
  ]
 },
 "learning/Easy for everyone": {
  "ref": "ce02dea9-01ba-4fd3-acac-eb25836e1beb",
  "look": [
   {
    "id": "94cbc20d-0bec-465f-bb3d-fca8aa83b984",
    "ext": "pdf",
    "url": "/app/samples/class-fractions-worksheet.pdf",
    "name": "Comparing fractions.pdf",
    "path": "demo/class-fractions-worksheet.pdf"
   }
  ],
  "note": "This finds only what a machine can tell. It can't say whether the words are good, or that a page works for everyone.",
  "pick": {
   "ref": "ce02dea9-01ba-4fd3-acac-eb25836e1beb",
   "label": "Class",
   "options": [
    {
     "label": "Math, Grade 3 (period 1)",
     "value": "ce02dea9-01ba-4fd3-acac-eb25836e1beb"
    },
    {
     "label": "Reading, Grade 3 (period 2)",
     "value": "9a00619e-f533-460f-9107-fad57d34f8f0"
    },
    {
     "label": "Story and number time, Kindergarten (demo)",
     "value": "176989be-cb3f-4e40-8b79-772d19eb1d43"
    }
   ]
  },
  "intro": "What would help someone who listens to this class instead of seeing it, or reads it on a small screen.",
  "stack": "learning",
  "tiles": [
   {
    "tone": "ok",
    "label": "To fix in this class",
    "value": "0"
   }
  ],
  "screen": "Easy for everyone",
  "actions": [],
  "allowed": true,
  "sections": [
   {
    "rows": [],
    "empty": "Nothing to fix that a machine can find.",
    "title": "In this class"
   },
   {
    "rows": [
     {
      "id": "pdf_look1",
      "body": "Nobody has checked whether \"Comparing fractions.pdf\" can be read aloud. K12 Stack opens it and looks.",
      "files": [
       {
        "path": "sample/class-fractions-worksheet.pdf",
        "title": "Comparing fractions.pdf"
       }
      ],
      "title": "Comparing fractions.pdf",
      "detail": "In the directions for \"Comparing fractions: show your thinking\". On the page \"What a fraction means\"",
      "link_label": "Open the video"
     }
    ],
    "title": "PDFs nobody has checked yet",
    "footer": "K12 Stack opens each one here and looks for words it can read. The file goes nowhere else."
   }
  ]
 },
 "learning/Falling behind": {
  "ref": null,
  "pick": null,
  "intro": "Students who may need a hand, from what the gradebook and the roll already say.",
  "stack": "learning",
  "tiles": [],
  "screen": "Falling behind",
  "search": null,
  "allowed": true,
  "private": true,
  "sections": [
   {
    "rows": [
     {
      "id": "ce02dea9-01ba-4fd3-acac-eb25836e1beb:d5000000-0000-0000-0000-000000000001",
      "open": {
       "ref": "ce02dea9-01ba-4fd3-acac-eb25836e1beb:d5000000-0000-0000-0000-000000000001",
       "screen": "Falling behind"
      },
      "title": "Rivera, Mia",
      "detail": "1 piece of work missing and 1 turned in late since Dec 4. Family last reached Dec 22, a message."
     },
     {
      "id": "ce02dea9-01ba-4fd3-acac-eb25836e1beb:d5100000-0000-0000-0000-000000000089",
      "open": {
       "ref": "ce02dea9-01ba-4fd3-acac-eb25836e1beb:d5100000-0000-0000-0000-000000000089",
       "screen": "Falling behind"
      },
      "title": "Wright, Hugo",
      "detail": "2 pieces of work missing since Dec 4. No one has reached the family here yet."
     }
    ],
    "empty": "",
    "table": {
     "cols": [
      "Student",
      "Why",
      "Missing or late lately",
      "Average",
      "Days absent this month",
      "Last opened class work",
      "Family last reached"
     ],
     "rows": [
      [
       "Rivera, Mia",
       "1 piece of work missing and 1 turned in late since Dec 4",
       "1 missing, 1 late",
       "83.2",
       "0",
       "Dec 24",
       "Dec 22, a message"
      ],
      [
       "Wright, Hugo",
       "2 pieces of work missing since Dec 4",
       "2 missing",
       "80.4",
       "0",
       "Dec 23",
       "Nothing on record"
      ]
     ]
    },
    "title": "Math, Grade 3 (period 1)"
   },
   {
    "rows": [
     {
      "id": "176989be-cb3f-4e40-8b79-772d19eb1d43:d5100000-0000-0000-0000-000000000068",
      "open": {
       "ref": "176989be-cb3f-4e40-8b79-772d19eb1d43:d5100000-0000-0000-0000-000000000068",
       "screen": "Falling behind"
      },
      "title": "Ellis, Tariq",
      "detail": "3 days absent this month. No one has reached the family here yet."
     }
    ],
    "empty": "",
    "table": {
     "cols": [
      "Student",
      "Why",
      "Missing or late lately",
      "Average",
      "Days absent this month",
      "Last opened class work",
      "Family last reached"
     ],
     "rows": [
      [
       "Ellis, Tariq",
       "3 days absent this month",
       "0",
       "None yet",
       "No roll here",
       "Not yet",
       "Nothing on record"
      ]
     ]
    },
    "title": "Story and number time, Kindergarten (demo)"
   },
   {
    "rows": [],
    "text": "Reading, Grade 3 (period 2)",
    "title": "No one on the list"
   },
   {
    "rows": [
     {
      "id": "ce02dea9-01ba-4fd3-acac-eb25836e1beb",
      "open": {
       "ref": "ce02dea9-01ba-4fd3-acac-eb25836e1beb",
       "screen": "Falling behind"
      },
      "title": "Math, Grade 3 (period 1)",
      "detail": "Everyone in it, on the list or not"
     },
     {
      "id": "9a00619e-f533-460f-9107-fad57d34f8f0",
      "open": {
       "ref": "9a00619e-f533-460f-9107-fad57d34f8f0",
       "screen": "Falling behind"
      },
      "title": "Reading, Grade 3 (period 2)",
      "detail": "Everyone in it, on the list or not"
     },
     {
      "id": "176989be-cb3f-4e40-8b79-772d19eb1d43",
      "open": {
       "ref": "176989be-cb3f-4e40-8b79-772d19eb1d43",
       "screen": "Falling behind"
      },
      "title": "Story and number time, Kindergarten (demo)",
      "detail": "Everyone in it, on the list or not"
     }
    ],
    "empty": "Nothing here.",
    "title": "A whole class"
   },
   {
    "rows": [],
    "text": "A student is on this list for any of these: 2 or more pieces of work missing or late, of the work due in the last 21 days; an average below 70; scores in the last 21 days that average 10 or more points lower than the ones before; 3 or more days absent this month; no class work opened here in 10 school days. Your district sets these numbers. They are facts to start a conversation, not a prediction.",
    "title": "How this list is made"
   }
  ]
 },
 "learning/Family messages": {
  "ref": null,
  "note": null,
  "intro": "Write to the families of the students you teach, and read what they send you.",
  "stack": "learning",
  "tiles": [
   {
    "tone": "warn",
    "label": "Waiting for you",
    "value": "2"
   }
  ],
  "screen": "Family messages",
  "actions": [
   {
    "id": "write",
    "args": {
     "p_mark": "{new}"
    },
    "call": "write_to_a_family",
    "done": "Sent.",
    "label": "Write to a family",
    "style": "primary",
    "fields": [
     {
      "arg": "p_who",
      "help": "Each parent has a conversation of their own. They can't see each other's.",
      "kind": "choice",
      "name": "p_who",
      "label": "Who",
      "options": [
       {
        "label": "Elena Bennett, about Rhys Bennett",
        "value": "d5100000-0000-0000-0000-000000000087:d6100000-0000-0000-0000-000000000087"
       },
       {
        "label": "Ava Brooks, about Cole Brooks",
        "value": "d5100000-0000-0000-0000-000000000066:d6100000-0000-0000-0000-000000000066"
       },
       {
        "label": "Zoe Ellis, about Tariq Ellis",
        "value": "d5100000-0000-0000-0000-000000000068:d6100000-0000-0000-0000-000000000068"
       },
       {
        "label": "Caleb Foster, about Talia Foster",
        "value": "d5100000-0000-0000-0000-000000000088:d6100000-0000-0000-0000-000000000088"
       },
       {
        "label": "Noah Harper, about Esme Harper",
        "value": "d5100000-0000-0000-0000-000000000067:d6100000-0000-0000-0000-000000000067"
       },
       {
        "label": "Owen Ibarra, about Lena Ibarra",
        "value": "d5100000-0000-0000-0000-000000000082:d6100000-0000-0000-0000-000000000082"
       },
       {
        "label": "Ruby Kim, about Dean Kim",
        "value": "d5100000-0000-0000-0000-000000000085:d6100000-0000-0000-0000-000000000085"
       },
       {
        "label": "Theo Mensah, about Mina Mensah",
        "value": "d5100000-0000-0000-0000-000000000090:d6100000-0000-0000-0000-000000000090"
       },
       {
        "label": "Soren Mensah, about Willa Mensah",
        "value": "d5100000-0000-0000-0000-000000000061:d6100000-0000-0000-0000-000000000061"
       },
       {
        "label": "Maya Meyer, about Abel Meyer",
        "value": "d5100000-0000-0000-0000-000000000083:d6100000-0000-0000-0000-000000000083"
       },
       {
        "label": "Finn Morales, about Opal Morales",
        "value": "d5100000-0000-0000-0000-000000000086:d6100000-0000-0000-0000-000000000086"
       },
       {
        "label": "Luke Nguyen, about Kira Nguyen",
        "value": "d5100000-0000-0000-0000-000000000084:d6100000-0000-0000-0000-000000000084"
       },
       {
        "label": "Ivy Novak, about Wyatt Novak",
        "value": "d5100000-0000-0000-0000-000000000081:d6100000-0000-0000-0000-000000000081"
       },
       {
        "label": "Liam Okoye, about June Okoye",
        "value": "d5100000-0000-0000-0000-000000000069:d6100000-0000-0000-0000-000000000069"
       }
      ],
      "required": true
     },
     {
      "arg": "p_body",
      "help": "Leave out home addresses, phone numbers and anything another parent told you.",
      "kind": "long",
      "name": "p_body",
      "label": "Message",
      "required": true
     }
    ],
    "submit": "Send"
   }
  ],
  "allowed": true,
  "private": true,
  "sections": [
   {
    "rows": [
     {
      "id": "6391510b-e71e-4297-b235-e633890cbbe4",
      "open": {
       "ref": "6391510b-e71e-4297-b235-e633890cbbe4",
       "screen": "Family messages"
      },
      "tone": "warn",
      "title": "Maya Meyer",
      "detail": "About Abel Meyer · Dec 24, 2026, 7:35 AM",
      "status": "1 new"
     },
     {
      "id": "027d96d3-d004-4443-a459-e1a40f9f347c",
      "open": {
       "ref": "027d96d3-d004-4443-a459-e1a40f9f347c",
       "screen": "Family messages"
      },
      "tone": "warn",
      "title": "Elena Bennett",
      "detail": "About Rhys Bennett · Dec 23, 2026, 11:17 AM",
      "status": "1 new"
     },
     {
      "id": "03b7df28-c59e-42fa-85e4-d42ac12eb9b5",
      "open": {
       "ref": "03b7df28-c59e-42fa-85e4-d42ac12eb9b5",
       "screen": "Family messages"
      },
      "title": "Maria Rivera",
      "detail": "About Mia Rivera · Dec 22, 2026, 8:17 PM"
     }
    ],
    "empty": "No family has written to you yet.",
    "title": "Your conversations"
   }
  ]
 },
 "learning/Live class": {
  "ref": "ce02dea9-01ba-4fd3-acac-eb25836e1beb",
  "note": "Not connected in this demo.",
  "pick": {
   "ref": "ce02dea9-01ba-4fd3-acac-eb25836e1beb",
   "label": "Class",
   "options": [
    {
     "label": "Math, Grade 3 (period 1)",
     "value": "ce02dea9-01ba-4fd3-acac-eb25836e1beb"
    },
    {
     "label": "Reading, Grade 3 (period 2)",
     "value": "9a00619e-f533-460f-9107-fad57d34f8f0"
    },
    {
     "label": "Story and number time, Kindergarten (demo)",
     "value": "176989be-cb3f-4e40-8b79-772d19eb1d43"
    }
   ]
  },
  "intro": "Put a video meeting on your class. Students see Join from ten minutes before it starts until it ends.",
  "stack": "learning",
  "title": "Live class",
  "screen": "Live class",
  "actions": [],
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "0e695000-0000-0000-0000-000000000001",
      "title": "Math help by video",
      "detail": "Wed, Jan 6, 10:00 AM, 30 minutes. Every week until Fri, Apr 23. On Zoom.",
      "actions": [
       {
        "id": "stop",
        "args": {
         "p_id": "0e695000-0000-0000-0000-000000000001"
        },
        "call": "stop_class_meeting",
        "done": "Taken off.",
        "label": "Take it off",
        "style": "destructive",
        "fields": [],
        "confirm": "Take this meeting off the class? The room itself stays open in the service until you close it there."
       }
      ]
     }
    ],
    "empty": "No meeting is planned for this class.",
    "title": "Meetings",
    "footer": "The address never goes in a notice or an email, and families don't get it. K12 Stack doesn't note who joined, and there is no recording here."
   }
  ]
 },
 "learning/Master courses": {
  "ref": null,
  "intro": "A course built once, that classes follow. When you change it, press Send the changes and every class gets them.",
  "stack": "learning",
  "tiles": [],
  "screen": "Master courses",
  "actions": [
   {
    "id": "new",
    "args": {},
    "call": "create_master_course",
    "done": "Started. Open it to build its page and choose the classes.",
    "label": "New master course",
    "style": "primary",
    "fields": [
     {
      "arg": "p_title",
      "help": "Like Algebra 1, district master.",
      "kind": "text",
      "name": "p_title",
      "label": "Name",
      "required": true
     },
     {
      "arg": "p_course",
      "kind": "choice",
      "name": "p_course",
      "label": "Course",
      "options": [
       {
        "label": "Algebra II",
        "value": "67ba56ce-2ac1-4ca3-81d4-d5f305d359a4"
       },
       {
        "label": "Art I",
        "value": "f395202c-bc65-4546-b6e9-92946418ecd4"
       },
       {
        "label": "Biology",
        "value": "04ed9506-894c-41ea-9391-215e848420eb"
       },
       {
        "label": "Chemistry",
        "value": "1afaf98a-f816-444c-91bb-6714138ec004"
       },
       {
        "label": "English III",
        "value": "ea702b58-36ab-4e37-a23a-7cccbfb67a6c"
       },
       {
        "label": "English, Grade 6",
        "value": "34fcea2e-84a0-4e6b-844e-691748869c73"
       },
       {
        "label": "Health",
        "value": "4555b6b0-52bd-4380-9900-e22b69ae26cf"
       },
       {
        "label": "Kindergarten",
        "value": "f05d2d51-fef3-4c99-932e-09be55d985d8"
       },
       {
        "label": "Math, Grade 3",
        "value": "99d19007-f491-456e-ac3c-ced760f25504"
       },
       {
        "label": "Math, Grade 7",
        "value": "2066b13f-8eec-4c60-8d9a-4e138bd0bc77"
       },
       {
        "label": "Reading, Grade 3",
        "value": "aedf6c72-4a60-4a66-987b-51528acd423f"
       },
       {
        "label": "Spanish II",
        "value": "b0aac78e-1bf4-4393-9ea8-99e1d5b659ca"
       },
       {
        "label": "Speech",
        "value": "3fe62b09-8496-4b75-923b-87653d18b947"
       },
       {
        "label": "Story and number time, Kindergarten",
        "value": "82da83a6-c85e-4a4b-a97f-407a7bf90277"
       }
      ],
      "required": true
     }
    ],
    "submit": "Start it"
   }
  ],
  "allowed": true,
  "private": true,
  "sections": [
   {
    "rows": [
     {
      "id": "a5a63ae7-83a1-4650-9f7f-02fc2caf3885",
      "open": {
       "ref": "a5a63ae7-83a1-4650-9f7f-02fc2caf3885",
       "screen": "Master courses"
      },
      "title": "Math, Grade 3: district master (demo)",
      "value": "2 classes",
      "detail": "Math, Grade 3 · Last sent Dec 24, 2026, 10:35 AM"
     }
    ],
    "empty": "No master course yet.",
    "title": "Master courses"
   }
  ]
 },
 "learning/Outside tools": {
  "ref": null,
  "note": "Not connected in this demo.",
  "intro": "Learning tools from other companies that open from a class. Each gets as little as it can, and nobody sends a name unless policy says so.",
  "stack": "learning",
  "tiles": [
   {
    "label": "Open to classes",
    "value": "2"
   },
   {
    "tone": "warn",
    "label": "Waiting for approval",
    "value": "1"
   },
   {
    "tone": "warn",
    "label": "Contracts ending soon",
    "value": "2"
   },
   {
    "tone": "warn",
    "label": "Asked for",
    "value": "1"
   }
  ],
  "title": "Outside tools",
  "screen": "Outside tools",
  "actions": [],
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "0e694000-0000-0000-0000-000000000002",
      "tone": "warn",
      "facts": [
       [
        "What it gets",
        "A made-up code for each person, whether they are a teacher or a student, and the name of the class. No student's name. No email address. It sends back scores, which wait for the teacher."
       ],
       [
        "What its maker says it collects",
        "Which pages a device tried to open during a test (made up for the demo)."
       ],
       [
        "For",
        "Every grade, every campus"
       ],
       [
        "Students",
        "Can't open it"
       ],
       [
        "Contract",
        "None on file"
       ],
       [
        "Its last day",
        "Not on file"
       ],
       [
        "Approved",
        "Not yet"
       ],
       [
        "Last opened",
        "Never"
       ],
       [
        "Classes that have it",
        "0"
       ]
      ],
      "title": "Quiet Test (synthetic)",
      "detail": "Demo vendor · Locked-down tests · Every grade, every campus",
      "status": "Waiting for approval",
      "actions": [
       {
        "id": "approve",
        "args": {
         "p_id": "0e694000-0000-0000-0000-000000000002",
         "p_campuses": []
        },
        "call": "approve_lti_tool",
        "done": "Approved.",
        "intro": "A made-up code for each person, whether they are a teacher or a student, and the name of the class. No student's name. No email address. It sends back scores, which wait for the teacher. With every campus on No, it is for every campus.",
        "label": "Approve it",
        "style": "primary",
        "title": "Approve Quiet Test (synthetic)",
        "fields": [
         {
          "as": "bool",
          "arg": "p_students",
          "help": "Only with the district's contract on file (TEC §32.153(d)).",
          "kind": "yesno",
          "name": "p_students",
          "label": "Students can open it",
          "value": "No",
          "required": true
         },
         {
          "arg": "p_contract",
          "kind": "choice",
          "name": "p_contract",
          "none": "Not in Purchasing's list",
          "label": "Contract",
          "options": [
           {
            "label": "Architect, Lakeview Middle addition, to Nov 22, 2028",
            "value": "01937219-82bd-4a80-849a-a22c5d767714"
           },
           {
            "label": "CMAR GMP, Riverbend renovation, to Aug 14, 2028",
            "value": "4812dec2-40e0-4aab-b35e-9f5f06df97d0"
           },
           {
            "label": "Classroom and office supplies, to Jan 27, 2028",
            "value": "6c193edd-1d2e-4814-9290-d51da1400658"
           },
           {
            "label": "Custodial chemicals and paper, to Jun 5, 2028",
            "value": "6159e67b-556d-49e3-b910-39f9587b0031"
           },
           {
            "label": "Electrical services, on call, to Jan 27, 2027",
            "value": "2390a4dd-860d-4395-a069-1e15688ef3a8"
           },
           {
            "label": "HVAC parts and filters, to Feb 26, 2028",
            "value": "ea1e8148-d5fe-4492-a8e7-c4894c8baf38"
           },
           {
            "label": "Technology accessories and peripherals (DIR) (demo), to Jul 8, 2027",
            "value": "f3231783-c71f-40b5-8e25-1a81fd593465"
           }
          ],
          "required": false
         },
         {
          "arg": "p_paper",
          "kind": "text",
          "name": "p_paper",
          "label": "What the contract is called, if it isn't in the list",
          "required": false
         },
         {
          "arg": "p_ends",
          "kind": "date",
          "name": "p_ends",
          "label": "Its last day, if it isn't in the list",
          "required": false
         },
         {
          "as": "list",
          "arg": "p_grades",
          "help": "Like 6, 7, 8. Leave it empty for every grade.",
          "kind": "text",
          "name": "p_grades",
          "blank": "omit",
          "label": "Grades",
          "value": "",
          "required": false
         },
         {
          "as": "flag",
          "arg": "p_campuses",
          "item": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a",
          "kind": "yesno",
          "name": "campus_3283ff05-984b-4b2c-88f0-7b6ea8765e6a",
          "label": "Cypress Creek Elementary (demo)",
          "value": "No",
          "required": false
         },
         {
          "as": "flag",
          "arg": "p_campuses",
          "item": "99fec84f-2cb4-4784-8138-863c17516717",
          "kind": "yesno",
          "name": "campus_99fec84f-2cb4-4784-8138-863c17516717",
          "label": "Founders High (demo)",
          "value": "No",
          "required": false
         },
         {
          "as": "flag",
          "arg": "p_campuses",
          "item": "c4338554-2c0d-4107-8969-d8a1cc5107d3",
          "kind": "yesno",
          "name": "campus_c4338554-2c0d-4107-8969-d8a1cc5107d3",
          "label": "Lakeview Middle (demo)",
          "value": "No",
          "required": false
         },
         {
          "as": "flag",
          "arg": "p_campuses",
          "item": "03c57036-50b7-4809-885e-6fb75251d2f3",
          "kind": "yesno",
          "name": "campus_03c57036-50b7-4809-885e-6fb75251d2f3",
          "label": "Riverbend Elementary (demo)",
          "value": "No",
          "required": false
         }
        ],
        "submit": "Approve it"
       },
       {
        "id": "stop",
        "args": {
         "p_id": "0e694000-0000-0000-0000-000000000002"
        },
        "call": "stop_lti_tool",
        "done": "Stopped.",
        "label": "Stop it now",
        "style": "destructive",
        "fields": [],
        "confirm": "Stop Quiet Test (synthetic) for everyone? It can't be opened again until the System Architect starts it and the curriculum office approves it. Scores already in the gradebook stay."
       },
       {
        "id": "delete",
        "args": {
         "p_tool": "0e694000-0000-0000-0000-000000000002"
        },
        "call": "request_lti_deletion",
        "done": "Written down. Due {due_on}.",
        "intro": "This writes down the request and its due day. Send it to the maker yourself, then record their answer. 60 days unless the contract says otherwise (TEC §32.156).",
        "label": "Ask its maker to delete student data",
        "fields": [
         {
          "as": "int",
          "arg": "p_days",
          "kind": "number",
          "name": "p_days",
          "label": "Days the contract allows",
          "value": "60",
          "required": true
         },
         {
          "arg": "p_note",
          "kind": "long",
          "name": "p_note",
          "label": "Note",
          "required": false
         }
        ],
        "submit": "Write it down"
       }
      ]
     },
     {
      "id": "a813afeb-6c3c-4bac-9468-acdb20f6589a",
      "tone": "warn",
      "facts": [
       [
        "What it gets",
        "A made-up code for each person, whether they are a teacher or a student, and the name of the class. No student's name. No email address. It can ask for the class list, by those codes. It sends back scores, which wait for the teacher."
       ],
       [
        "What its maker says it collects",
        "How fast and how well a student reads aloud, and when they practiced (made up for the demo)."
       ],
       [
        "For",
        "Grades 2, 3, 4, every campus"
       ],
       [
        "Students",
        "Can open it"
       ],
       [
        "Contract",
        "Demo agreement (synthetic), TEC §32.153(d)"
       ],
       [
        "Its last day",
        "Thu, Jan 14"
       ],
       [
        "Approved",
        "Dr. Alicia Grant (synthetic), Sun, Oct 25"
       ],
       [
        "Last opened",
        "Never"
       ],
       [
        "Classes that have it",
        "1"
       ]
      ],
      "title": "Fluency Lab (synthetic)",
      "detail": "Demo vendor · Learning · Grades 2, 3, 4, every campus",
      "status": "Contract ends soon",
      "actions": [
       {
        "id": "approve",
        "args": {
         "p_id": "a813afeb-6c3c-4bac-9468-acdb20f6589a",
         "p_campuses": []
        },
        "call": "approve_lti_tool",
        "done": "Approved.",
        "intro": "A made-up code for each person, whether they are a teacher or a student, and the name of the class. No student's name. No email address. It can ask for the class list, by those codes. It sends back scores, which wait for the teacher. With every campus on No, it is for every campus.",
        "label": "Change who it is for",
        "style": "primary",
        "title": "Approve Fluency Lab (synthetic)",
        "fields": [
         {
          "as": "bool",
          "arg": "p_students",
          "help": "Only with the district's contract on file (TEC §32.153(d)).",
          "kind": "yesno",
          "name": "p_students",
          "label": "Students can open it",
          "value": "Yes",
          "required": true
         },
         {
          "arg": "p_contract",
          "kind": "choice",
          "name": "p_contract",
          "none": "Not in Purchasing's list",
          "label": "Contract",
          "options": [
           {
            "label": "Architect, Lakeview Middle addition, to Nov 22, 2028",
            "value": "01937219-82bd-4a80-849a-a22c5d767714"
           },
           {
            "label": "CMAR GMP, Riverbend renovation, to Aug 14, 2028",
            "value": "4812dec2-40e0-4aab-b35e-9f5f06df97d0"
           },
           {
            "label": "Classroom and office supplies, to Jan 27, 2028",
            "value": "6c193edd-1d2e-4814-9290-d51da1400658"
           },
           {
            "label": "Custodial chemicals and paper, to Jun 5, 2028",
            "value": "6159e67b-556d-49e3-b910-39f9587b0031"
           },
           {
            "label": "Electrical services, on call, to Jan 27, 2027",
            "value": "2390a4dd-860d-4395-a069-1e15688ef3a8"
           },
           {
            "label": "HVAC parts and filters, to Feb 26, 2028",
            "value": "ea1e8148-d5fe-4492-a8e7-c4894c8baf38"
           },
           {
            "label": "Technology accessories and peripherals (DIR) (demo), to Jul 8, 2027",
            "value": "f3231783-c71f-40b5-8e25-1a81fd593465"
           }
          ],
          "required": false
         },
         {
          "arg": "p_paper",
          "kind": "text",
          "name": "p_paper",
          "label": "What the contract is called, if it isn't in the list",
          "value": "Demo agreement (synthetic), TEC §32.153(d)",
          "required": false
         },
         {
          "arg": "p_ends",
          "kind": "date",
          "name": "p_ends",
          "label": "Its last day, if it isn't in the list",
          "value": "2027-01-14",
          "required": false
         },
         {
          "as": "list",
          "arg": "p_grades",
          "help": "Like 6, 7, 8. Leave it empty for every grade.",
          "kind": "text",
          "name": "p_grades",
          "blank": "omit",
          "label": "Grades",
          "value": "2, 3, 4",
          "required": false
         },
         {
          "as": "flag",
          "arg": "p_campuses",
          "item": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a",
          "kind": "yesno",
          "name": "campus_3283ff05-984b-4b2c-88f0-7b6ea8765e6a",
          "label": "Cypress Creek Elementary (demo)",
          "value": "No",
          "required": false
         },
         {
          "as": "flag",
          "arg": "p_campuses",
          "item": "99fec84f-2cb4-4784-8138-863c17516717",
          "kind": "yesno",
          "name": "campus_99fec84f-2cb4-4784-8138-863c17516717",
          "label": "Founders High (demo)",
          "value": "No",
          "required": false
         },
         {
          "as": "flag",
          "arg": "p_campuses",
          "item": "c4338554-2c0d-4107-8969-d8a1cc5107d3",
          "kind": "yesno",
          "name": "campus_c4338554-2c0d-4107-8969-d8a1cc5107d3",
          "label": "Lakeview Middle (demo)",
          "value": "No",
          "required": false
         },
         {
          "as": "flag",
          "arg": "p_campuses",
          "item": "03c57036-50b7-4809-885e-6fb75251d2f3",
          "kind": "yesno",
          "name": "campus_03c57036-50b7-4809-885e-6fb75251d2f3",
          "label": "Riverbend Elementary (demo)",
          "value": "No",
          "required": false
         }
        ],
        "submit": "Approve it"
       },
       {
        "id": "stop",
        "args": {
         "p_id": "a813afeb-6c3c-4bac-9468-acdb20f6589a"
        },
        "call": "stop_lti_tool",
        "done": "Stopped.",
        "label": "Stop it now",
        "style": "destructive",
        "fields": [],
        "confirm": "Stop Fluency Lab (synthetic) for everyone? It can't be opened again until the System Architect starts it and the curriculum office approves it. Scores already in the gradebook stay."
       },
       {
        "id": "delete",
        "args": {
         "p_tool": "a813afeb-6c3c-4bac-9468-acdb20f6589a"
        },
        "call": "request_lti_deletion",
        "done": "Written down. Due {due_on}.",
        "intro": "This writes down the request and its due day. Send it to the maker yourself, then record their answer. 60 days unless the contract says otherwise (TEC §32.156).",
        "label": "Ask its maker to delete student data",
        "fields": [
         {
          "as": "int",
          "arg": "p_days",
          "kind": "number",
          "name": "p_days",
          "label": "Days the contract allows",
          "value": "60",
          "required": true
         },
         {
          "arg": "p_note",
          "kind": "long",
          "name": "p_note",
          "label": "Note",
          "required": false
         }
        ],
        "submit": "Write it down"
       }
      ]
     },
     {
      "id": "0e694000-0000-0000-0000-000000000003",
      "tone": "bad",
      "facts": [
       [
        "What it gets",
        "A made-up code for each person, whether they are a teacher or a student, and the name of the class. No student's name. No email address. It sends back no scores."
       ],
       [
        "What its maker says it collects",
        "Nobody has written it down."
       ],
       [
        "For",
        "Every grade, every campus"
       ],
       [
        "Students",
        "Can open it"
       ],
       [
        "Contract",
        "Demo agreement (synthetic)"
       ],
       [
        "Its last day",
        "Tue, Dec 15"
       ],
       [
        "Approved",
        "Dr. Alicia Grant (synthetic), Fri, Feb 27"
       ],
       [
        "Last opened",
        "Never"
       ],
       [
        "Classes that have it",
        "0"
       ]
      ],
      "title": "Number Garden (synthetic)",
      "detail": "Demo vendor · Learning · Every grade, every campus",
      "status": "Contract ended",
      "actions": [
       {
        "id": "approve",
        "args": {
         "p_id": "0e694000-0000-0000-0000-000000000003",
         "p_campuses": []
        },
        "call": "approve_lti_tool",
        "done": "Approved.",
        "intro": "A made-up code for each person, whether they are a teacher or a student, and the name of the class. No student's name. No email address. It sends back no scores. With every campus on No, it is for every campus.",
        "label": "Change who it is for",
        "style": "primary",
        "title": "Approve Number Garden (synthetic)",
        "fields": [
         {
          "as": "bool",
          "arg": "p_students",
          "help": "Only with the district's contract on file (TEC §32.153(d)).",
          "kind": "yesno",
          "name": "p_students",
          "label": "Students can open it",
          "value": "Yes",
          "required": true
         },
         {
          "arg": "p_contract",
          "kind": "choice",
          "name": "p_contract",
          "none": "Not in Purchasing's list",
          "label": "Contract",
          "options": [
           {
            "label": "Architect, Lakeview Middle addition, to Nov 22, 2028",
            "value": "01937219-82bd-4a80-849a-a22c5d767714"
           },
           {
            "label": "CMAR GMP, Riverbend renovation, to Aug 14, 2028",
            "value": "4812dec2-40e0-4aab-b35e-9f5f06df97d0"
           },
           {
            "label": "Classroom and office supplies, to Jan 27, 2028",
            "value": "6c193edd-1d2e-4814-9290-d51da1400658"
           },
           {
            "label": "Custodial chemicals and paper, to Jun 5, 2028",
            "value": "6159e67b-556d-49e3-b910-39f9587b0031"
           },
           {
            "label": "Electrical services, on call, to Jan 27, 2027",
            "value": "2390a4dd-860d-4395-a069-1e15688ef3a8"
           },
           {
            "label": "HVAC parts and filters, to Feb 26, 2028",
            "value": "ea1e8148-d5fe-4492-a8e7-c4894c8baf38"
           },
           {
            "label": "Technology accessories and peripherals (DIR) (demo), to Jul 8, 2027",
            "value": "f3231783-c71f-40b5-8e25-1a81fd593465"
           }
          ],
          "required": false
         },
         {
          "arg": "p_paper",
          "kind": "text",
          "name": "p_paper",
          "label": "What the contract is called, if it isn't in the list",
          "value": "Demo agreement (synthetic)",
          "required": false
         },
         {
          "arg": "p_ends",
          "kind": "date",
          "name": "p_ends",
          "label": "Its last day, if it isn't in the list",
          "value": "2026-12-15",
          "required": false
         },
         {
          "as": "list",
          "arg": "p_grades",
          "help": "Like 6, 7, 8. Leave it empty for every grade.",
          "kind": "text",
          "name": "p_grades",
          "blank": "omit",
          "label": "Grades",
          "value": "",
          "required": false
         },
         {
          "as": "flag",
          "arg": "p_campuses",
          "item": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a",
          "kind": "yesno",
          "name": "campus_3283ff05-984b-4b2c-88f0-7b6ea8765e6a",
          "label": "Cypress Creek Elementary (demo)",
          "value": "No",
          "required": false
         },
         {
          "as": "flag",
          "arg": "p_campuses",
          "item": "99fec84f-2cb4-4784-8138-863c17516717",
          "kind": "yesno",
          "name": "campus_99fec84f-2cb4-4784-8138-863c17516717",
          "label": "Founders High (demo)",
          "value": "No",
          "required": false
         },
         {
          "as": "flag",
          "arg": "p_campuses",
          "item": "c4338554-2c0d-4107-8969-d8a1cc5107d3",
          "kind": "yesno",
          "name": "campus_c4338554-2c0d-4107-8969-d8a1cc5107d3",
          "label": "Lakeview Middle (demo)",
          "value": "No",
          "required": false
         },
         {
          "as": "flag",
          "arg": "p_campuses",
          "item": "03c57036-50b7-4809-885e-6fb75251d2f3",
          "kind": "yesno",
          "name": "campus_03c57036-50b7-4809-885e-6fb75251d2f3",
          "label": "Riverbend Elementary (demo)",
          "value": "No",
          "required": false
         }
        ],
        "submit": "Approve it"
       },
       {
        "id": "stop",
        "args": {
         "p_id": "0e694000-0000-0000-0000-000000000003"
        },
        "call": "stop_lti_tool",
        "done": "Stopped.",
        "label": "Stop it now",
        "style": "destructive",
        "fields": [],
        "confirm": "Stop Number Garden (synthetic) for everyone? It can't be opened again until the System Architect starts it and the curriculum office approves it. Scores already in the gradebook stay."
       },
       {
        "id": "delete",
        "args": {
         "p_tool": "0e694000-0000-0000-0000-000000000003"
        },
        "call": "request_lti_deletion",
        "done": "Written down. Due {due_on}.",
        "intro": "This writes down the request and its due day. Send it to the maker yourself, then record their answer. 60 days unless the contract says otherwise (TEC §32.156).",
        "label": "Ask its maker to delete student data",
        "fields": [
         {
          "as": "int",
          "arg": "p_days",
          "kind": "number",
          "name": "p_days",
          "label": "Days the contract allows",
          "value": "60",
          "required": true
         },
         {
          "arg": "p_note",
          "kind": "long",
          "name": "p_note",
          "label": "Note",
          "required": false
         }
        ],
        "submit": "Write it down"
       }
      ]
     }
    ],
    "empty": "No tool is registered.",
    "title": "Tools",
    "footer": "The System Architect registers a tool. The curriculum office approves it. A tool stops for students once the last day of its contract has passed."
   },
   {
    "rows": [
     {
      "id": "0e694100-0000-0000-0000-000000000001",
      "body": "My third graders would record themselves reading the stories they write.",
      "link": "https://story.demo.example",
      "tone": "warn",
      "facts": [],
      "title": "Story Maker (synthetic)",
      "detail": "Demo Teacher · Tue, Dec 22",
      "status": "Needs an answer",
      "actions": [
       {
        "id": "answer",
        "args": {
         "p_id": "0e694100-0000-0000-0000-000000000001"
        },
        "call": "answer_tool_request",
        "done": "Answered.",
        "label": "Answer",
        "fields": [
         {
          "arg": "p_status",
          "kind": "choice",
          "name": "p_status",
          "label": "Your answer",
          "options": [
           {
            "label": "We are looking at it",
            "value": "looking"
           },
           {
            "label": "No",
            "value": "declined"
           }
          ],
          "required": true
         },
         {
          "arg": "p_answer",
          "kind": "long",
          "name": "p_answer",
          "label": "A line back to the teacher",
          "required": true
         }
        ],
        "submit": "Send the answer"
       }
      ],
      "link_label": "Its website"
     },
     {
      "id": "0e694100-0000-0000-0000-000000000002",
      "body": "A fast check at the end of a lesson.",
      "facts": [
       [
        "Answer",
        "It asks students for their own email address. Quizzes here do the same job without that."
       ]
      ],
      "title": "Quick Polls (synthetic)",
      "detail": "Demo Teacher · Sat, Nov 14",
      "status": "No",
      "link_label": "Its website"
     }
    ],
    "empty": "Nobody has asked for one.",
    "title": "Asked for by teachers"
   }
  ]
 },
 "learning/Picture sign-in": {
  "ref": "176989be-cb3f-4e40-8b79-772d19eb1d43",
  "note": "Open all day today.",
  "pick": {
   "ref": "176989be-cb3f-4e40-8b79-772d19eb1d43",
   "label": "Class",
   "options": [
    {
     "label": "Math, Grade 3 (period 1)",
     "value": "ce02dea9-01ba-4fd3-acac-eb25836e1beb"
    },
    {
     "label": "Reading, Grade 3 (period 2)",
     "value": "9a00619e-f533-460f-9107-fad57d34f8f0"
    },
    {
     "label": "Story and number time, Kindergarten (demo)",
     "value": "176989be-cb3f-4e40-8b79-772d19eb1d43"
    }
   ]
  },
  "intro": "Young children sign in to this class with a badge or a picture, with no email and no password. They see today's class work and nothing else.",
  "stack": "learning",
  "tiles": [
   {
    "label": "Children",
    "value": "6"
   },
   {
    "tone": "ok",
    "label": "Need you",
    "value": "0"
   }
  ],
  "screen": "Picture sign-in",
  "actions": [
   {
    "id": "open",
    "args": {
     "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43"
    },
    "call": "open_picture_device",
    "kind": "picture_open",
    "label": "Open the class on this device",
    "style": "primary",
    "fields": [],
    "submit": "Open it here",
    "confirm": "You are signed out on this device, and it shows only the children's pictures until the school day closes. Use it on a device children share."
   },
   {
    "id": "print",
    "args": {
     "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43"
    },
    "call": "picture_badge_sheet",
    "kind": "print",
    "label": "Print the badges",
    "fields": []
   },
   {
    "id": "how",
    "args": {
     "p_open": true,
     "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43"
    },
    "call": "save_picture_class",
    "done": "Saved.",
    "label": "Change how it works",
    "fields": [
     {
      "as": "bool",
      "arg": "p_tap",
      "help": "You open the class on the device first. Badges work either way.",
      "kind": "choice",
      "name": "p_tap",
      "label": "Can children tap their picture on a class device?",
      "value": "true",
      "options": [
       {
        "label": "Yes",
        "value": "true"
       },
       {
        "label": "No",
        "value": "false"
       }
      ],
      "required": true
     },
     {
      "as": "bool",
      "arg": "p_password",
      "help": "Each child gets two pictures to remember, and you can see them here. It keeps children from opening each other's work.",
      "kind": "choice",
      "name": "p_password",
      "label": "Ask for two secret pictures after they tap?",
      "value": "false",
      "options": [
       {
        "label": "Yes",
        "value": "true"
       },
       {
        "label": "No",
        "value": "false"
       }
      ],
      "required": true
     }
    ]
   },
   {
    "id": "off",
    "args": {
     "p_tap": true,
     "p_open": false,
     "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43",
     "p_password": false
    },
    "call": "save_picture_class",
    "done": "It is off for this class.",
    "label": "Stop using it",
    "style": "destructive",
    "fields": [],
    "confirm": "Every child is signed out and every device closes. Badges stop working until you turn it on again."
   }
  ],
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "d5100000-0000-0000-0000-000000000066",
      "title": "🐶 Cole Brooks",
      "value": "1 of 3 in",
      "detail": "Dog",
      "actions": [
       {
        "id": "show",
        "args": {
         "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43",
         "p_student": "d5100000-0000-0000-0000-000000000066"
        },
        "call": "picture_badge_sheet",
        "kind": "print",
        "label": "Show the badge",
        "fields": []
       },
       {
        "id": "new",
        "args": {
         "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43",
         "p_student": "d5100000-0000-0000-0000-000000000066"
        },
        "call": "new_picture_badge",
        "done": "The new badge is ready. The old one stopped working.",
        "label": "New badge",
        "fields": []
       },
       {
        "id": "icon",
        "args": {
         "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43",
         "p_student": "d5100000-0000-0000-0000-000000000066"
        },
        "call": "set_child_picture",
        "done": "Changed.",
        "label": "Change the picture",
        "fields": [
         {
          "arg": "p_icon",
          "help": "If another child has it, the two trade. A picture that changed means a badge to print again.",
          "kind": "choice",
          "name": "p_icon",
          "label": "Picture",
          "value": "dog",
          "options": [
           {
            "label": "🐶 Dog",
            "value": "dog"
           },
           {
            "label": "🐱 Cat",
            "value": "cat"
           },
           {
            "label": "🐰 Rabbit",
            "value": "rabbit"
           },
           {
            "label": "🐻 Bear",
            "value": "bear"
           },
           {
            "label": "🦊 Fox",
            "value": "fox"
           },
           {
            "label": "🐼 Panda",
            "value": "panda"
           },
           {
            "label": "🦁 Lion",
            "value": "lion"
           },
           {
            "label": "🐯 Tiger",
            "value": "tiger"
           },
           {
            "label": "🐸 Frog",
            "value": "frog"
           },
           {
            "label": "🐥 Chick",
            "value": "chick"
           },
           {
            "label": "🐧 Penguin",
            "value": "penguin"
           },
           {
            "label": "🦆 Duck",
            "value": "duck"
           },
           {
            "label": "🦉 Owl",
            "value": "owl"
           },
           {
            "label": "🐝 Bee",
            "value": "bee"
           }
          ],
          "required": true
         }
        ]
       },
       {
        "id": "voice",
        "args": {
         "p_ok": false,
         "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43",
         "p_student": "d5100000-0000-0000-0000-000000000066"
        },
        "call": "set_child_voice",
        "done": "Saved.",
        "label": "No voice recordings",
        "fields": []
       },
       {
        "id": "stop",
        "args": {
         "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43",
         "p_student": "d5100000-0000-0000-0000-000000000066"
        },
        "call": "stop_picture_badge",
        "done": "The badge stopped working.",
        "label": "Stop the badge",
        "style": "destructive",
        "fields": [],
        "confirm": "This badge stops working now. You can make a new one when you want."
       }
      ]
     },
     {
      "id": "d5100000-0000-0000-0000-000000000068",
      "title": "🐱 Tariq Ellis",
      "value": "1 of 3 in",
      "detail": "Cat",
      "actions": [
       {
        "id": "show",
        "args": {
         "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43",
         "p_student": "d5100000-0000-0000-0000-000000000068"
        },
        "call": "picture_badge_sheet",
        "kind": "print",
        "label": "Show the badge",
        "fields": []
       },
       {
        "id": "new",
        "args": {
         "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43",
         "p_student": "d5100000-0000-0000-0000-000000000068"
        },
        "call": "new_picture_badge",
        "done": "The new badge is ready. The old one stopped working.",
        "label": "New badge",
        "fields": []
       },
       {
        "id": "icon",
        "args": {
         "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43",
         "p_student": "d5100000-0000-0000-0000-000000000068"
        },
        "call": "set_child_picture",
        "done": "Changed.",
        "label": "Change the picture",
        "fields": [
         {
          "arg": "p_icon",
          "help": "If another child has it, the two trade. A picture that changed means a badge to print again.",
          "kind": "choice",
          "name": "p_icon",
          "label": "Picture",
          "value": "cat",
          "options": [
           {
            "label": "🐶 Dog",
            "value": "dog"
           },
           {
            "label": "🐱 Cat",
            "value": "cat"
           },
           {
            "label": "🐰 Rabbit",
            "value": "rabbit"
           },
           {
            "label": "🐻 Bear",
            "value": "bear"
           },
           {
            "label": "🦊 Fox",
            "value": "fox"
           },
           {
            "label": "🐼 Panda",
            "value": "panda"
           },
           {
            "label": "🦁 Lion",
            "value": "lion"
           },
           {
            "label": "🐯 Tiger",
            "value": "tiger"
           },
           {
            "label": "🐸 Frog",
            "value": "frog"
           },
           {
            "label": "🐥 Chick",
            "value": "chick"
           },
           {
            "label": "🐧 Penguin",
            "value": "penguin"
           },
           {
            "label": "🦆 Duck",
            "value": "duck"
           },
           {
            "label": "🦉 Owl",
            "value": "owl"
           },
           {
            "label": "🐝 Bee",
            "value": "bee"
           }
          ],
          "required": true
         }
        ]
       },
       {
        "id": "voice",
        "args": {
         "p_ok": false,
         "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43",
         "p_student": "d5100000-0000-0000-0000-000000000068"
        },
        "call": "set_child_voice",
        "done": "Saved.",
        "label": "No voice recordings",
        "fields": []
       },
       {
        "id": "stop",
        "args": {
         "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43",
         "p_student": "d5100000-0000-0000-0000-000000000068"
        },
        "call": "stop_picture_badge",
        "done": "The badge stopped working.",
        "label": "Stop the badge",
        "style": "destructive",
        "fields": [],
        "confirm": "This badge stops working now. You can make a new one when you want."
       }
      ]
     },
     {
      "id": "d5100000-0000-0000-0000-000000000067",
      "title": "🐰 Esme Harper",
      "value": "0 of 3 in",
      "detail": "Rabbit",
      "actions": [
       {
        "id": "show",
        "args": {
         "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43",
         "p_student": "d5100000-0000-0000-0000-000000000067"
        },
        "call": "picture_badge_sheet",
        "kind": "print",
        "label": "Show the badge",
        "fields": []
       },
       {
        "id": "new",
        "args": {
         "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43",
         "p_student": "d5100000-0000-0000-0000-000000000067"
        },
        "call": "new_picture_badge",
        "done": "The new badge is ready. The old one stopped working.",
        "label": "New badge",
        "fields": []
       },
       {
        "id": "icon",
        "args": {
         "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43",
         "p_student": "d5100000-0000-0000-0000-000000000067"
        },
        "call": "set_child_picture",
        "done": "Changed.",
        "label": "Change the picture",
        "fields": [
         {
          "arg": "p_icon",
          "help": "If another child has it, the two trade. A picture that changed means a badge to print again.",
          "kind": "choice",
          "name": "p_icon",
          "label": "Picture",
          "value": "rabbit",
          "options": [
           {
            "label": "🐶 Dog",
            "value": "dog"
           },
           {
            "label": "🐱 Cat",
            "value": "cat"
           },
           {
            "label": "🐰 Rabbit",
            "value": "rabbit"
           },
           {
            "label": "🐻 Bear",
            "value": "bear"
           },
           {
            "label": "🦊 Fox",
            "value": "fox"
           },
           {
            "label": "🐼 Panda",
            "value": "panda"
           },
           {
            "label": "🦁 Lion",
            "value": "lion"
           },
           {
            "label": "🐯 Tiger",
            "value": "tiger"
           },
           {
            "label": "🐸 Frog",
            "value": "frog"
           },
           {
            "label": "🐥 Chick",
            "value": "chick"
           },
           {
            "label": "🐧 Penguin",
            "value": "penguin"
           },
           {
            "label": "🦆 Duck",
            "value": "duck"
           },
           {
            "label": "🦉 Owl",
            "value": "owl"
           },
           {
            "label": "🐝 Bee",
            "value": "bee"
           }
          ],
          "required": true
         }
        ]
       },
       {
        "id": "voice",
        "args": {
         "p_ok": false,
         "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43",
         "p_student": "d5100000-0000-0000-0000-000000000067"
        },
        "call": "set_child_voice",
        "done": "Saved.",
        "label": "No voice recordings",
        "fields": []
       },
       {
        "id": "stop",
        "args": {
         "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43",
         "p_student": "d5100000-0000-0000-0000-000000000067"
        },
        "call": "stop_picture_badge",
        "done": "The badge stopped working.",
        "label": "Stop the badge",
        "style": "destructive",
        "fields": [],
        "confirm": "This badge stops working now. You can make a new one when you want."
       }
      ]
     },
     {
      "id": "d5100000-0000-0000-0000-000000000061",
      "title": "🐻 Willa Mensah",
      "value": "0 of 3 in",
      "detail": "Bear",
      "actions": [
       {
        "id": "show",
        "args": {
         "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43",
         "p_student": "d5100000-0000-0000-0000-000000000061"
        },
        "call": "picture_badge_sheet",
        "kind": "print",
        "label": "Show the badge",
        "fields": []
       },
       {
        "id": "new",
        "args": {
         "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43",
         "p_student": "d5100000-0000-0000-0000-000000000061"
        },
        "call": "new_picture_badge",
        "done": "The new badge is ready. The old one stopped working.",
        "label": "New badge",
        "fields": []
       },
       {
        "id": "icon",
        "args": {
         "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43",
         "p_student": "d5100000-0000-0000-0000-000000000061"
        },
        "call": "set_child_picture",
        "done": "Changed.",
        "label": "Change the picture",
        "fields": [
         {
          "arg": "p_icon",
          "help": "If another child has it, the two trade. A picture that changed means a badge to print again.",
          "kind": "choice",
          "name": "p_icon",
          "label": "Picture",
          "value": "bear",
          "options": [
           {
            "label": "🐶 Dog",
            "value": "dog"
           },
           {
            "label": "🐱 Cat",
            "value": "cat"
           },
           {
            "label": "🐰 Rabbit",
            "value": "rabbit"
           },
           {
            "label": "🐻 Bear",
            "value": "bear"
           },
           {
            "label": "🦊 Fox",
            "value": "fox"
           },
           {
            "label": "🐼 Panda",
            "value": "panda"
           },
           {
            "label": "🦁 Lion",
            "value": "lion"
           },
           {
            "label": "🐯 Tiger",
            "value": "tiger"
           },
           {
            "label": "🐸 Frog",
            "value": "frog"
           },
           {
            "label": "🐥 Chick",
            "value": "chick"
           },
           {
            "label": "🐧 Penguin",
            "value": "penguin"
           },
           {
            "label": "🦆 Duck",
            "value": "duck"
           },
           {
            "label": "🦉 Owl",
            "value": "owl"
           },
           {
            "label": "🐝 Bee",
            "value": "bee"
           }
          ],
          "required": true
         }
        ]
       },
       {
        "id": "voice",
        "args": {
         "p_ok": false,
         "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43",
         "p_student": "d5100000-0000-0000-0000-000000000061"
        },
        "call": "set_child_voice",
        "done": "Saved.",
        "label": "No voice recordings",
        "fields": []
       },
       {
        "id": "stop",
        "args": {
         "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43",
         "p_student": "d5100000-0000-0000-0000-000000000061"
        },
        "call": "stop_picture_badge",
        "done": "The badge stopped working.",
        "label": "Stop the badge",
        "style": "destructive",
        "fields": [],
        "confirm": "This badge stops working now. You can make a new one when you want."
       }
      ]
     },
     {
      "id": "d5100000-0000-0000-0000-000000000069",
      "title": "🦊 June Okoye",
      "value": "0 of 3 in",
      "detail": "Fox",
      "actions": [
       {
        "id": "show",
        "args": {
         "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43",
         "p_student": "d5100000-0000-0000-0000-000000000069"
        },
        "call": "picture_badge_sheet",
        "kind": "print",
        "label": "Show the badge",
        "fields": []
       },
       {
        "id": "new",
        "args": {
         "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43",
         "p_student": "d5100000-0000-0000-0000-000000000069"
        },
        "call": "new_picture_badge",
        "done": "The new badge is ready. The old one stopped working.",
        "label": "New badge",
        "fields": []
       },
       {
        "id": "icon",
        "args": {
         "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43",
         "p_student": "d5100000-0000-0000-0000-000000000069"
        },
        "call": "set_child_picture",
        "done": "Changed.",
        "label": "Change the picture",
        "fields": [
         {
          "arg": "p_icon",
          "help": "If another child has it, the two trade. A picture that changed means a badge to print again.",
          "kind": "choice",
          "name": "p_icon",
          "label": "Picture",
          "value": "fox",
          "options": [
           {
            "label": "🐶 Dog",
            "value": "dog"
           },
           {
            "label": "🐱 Cat",
            "value": "cat"
           },
           {
            "label": "🐰 Rabbit",
            "value": "rabbit"
           },
           {
            "label": "🐻 Bear",
            "value": "bear"
           },
           {
            "label": "🦊 Fox",
            "value": "fox"
           },
           {
            "label": "🐼 Panda",
            "value": "panda"
           },
           {
            "label": "🦁 Lion",
            "value": "lion"
           },
           {
            "label": "🐯 Tiger",
            "value": "tiger"
           },
           {
            "label": "🐸 Frog",
            "value": "frog"
           },
           {
            "label": "🐥 Chick",
            "value": "chick"
           },
           {
            "label": "🐧 Penguin",
            "value": "penguin"
           },
           {
            "label": "🦆 Duck",
            "value": "duck"
           },
           {
            "label": "🦉 Owl",
            "value": "owl"
           },
           {
            "label": "🐝 Bee",
            "value": "bee"
           }
          ],
          "required": true
         }
        ]
       },
       {
        "id": "voice",
        "args": {
         "p_ok": false,
         "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43",
         "p_student": "d5100000-0000-0000-0000-000000000069"
        },
        "call": "set_child_voice",
        "done": "Saved.",
        "label": "No voice recordings",
        "fields": []
       },
       {
        "id": "stop",
        "args": {
         "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43",
         "p_student": "d5100000-0000-0000-0000-000000000069"
        },
        "call": "stop_picture_badge",
        "done": "The badge stopped working.",
        "label": "Stop the badge",
        "style": "destructive",
        "fields": [],
        "confirm": "This badge stops working now. You can make a new one when you want."
       }
      ]
     },
     {
      "id": "d5100000-0000-0000-0000-000000000065",
      "title": "🐼 Naomi Ortega",
      "value": "0 of 3 in",
      "detail": "Panda",
      "actions": [
       {
        "id": "show",
        "args": {
         "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43",
         "p_student": "d5100000-0000-0000-0000-000000000065"
        },
        "call": "picture_badge_sheet",
        "kind": "print",
        "label": "Show the badge",
        "fields": []
       },
       {
        "id": "new",
        "args": {
         "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43",
         "p_student": "d5100000-0000-0000-0000-000000000065"
        },
        "call": "new_picture_badge",
        "done": "The new badge is ready. The old one stopped working.",
        "label": "New badge",
        "fields": []
       },
       {
        "id": "icon",
        "args": {
         "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43",
         "p_student": "d5100000-0000-0000-0000-000000000065"
        },
        "call": "set_child_picture",
        "done": "Changed.",
        "label": "Change the picture",
        "fields": [
         {
          "arg": "p_icon",
          "help": "If another child has it, the two trade. A picture that changed means a badge to print again.",
          "kind": "choice",
          "name": "p_icon",
          "label": "Picture",
          "value": "panda",
          "options": [
           {
            "label": "🐶 Dog",
            "value": "dog"
           },
           {
            "label": "🐱 Cat",
            "value": "cat"
           },
           {
            "label": "🐰 Rabbit",
            "value": "rabbit"
           },
           {
            "label": "🐻 Bear",
            "value": "bear"
           },
           {
            "label": "🦊 Fox",
            "value": "fox"
           },
           {
            "label": "🐼 Panda",
            "value": "panda"
           },
           {
            "label": "🦁 Lion",
            "value": "lion"
           },
           {
            "label": "🐯 Tiger",
            "value": "tiger"
           },
           {
            "label": "🐸 Frog",
            "value": "frog"
           },
           {
            "label": "🐥 Chick",
            "value": "chick"
           },
           {
            "label": "🐧 Penguin",
            "value": "penguin"
           },
           {
            "label": "🦆 Duck",
            "value": "duck"
           },
           {
            "label": "🦉 Owl",
            "value": "owl"
           },
           {
            "label": "🐝 Bee",
            "value": "bee"
           }
          ],
          "required": true
         }
        ]
       },
       {
        "id": "voice",
        "args": {
         "p_ok": false,
         "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43",
         "p_student": "d5100000-0000-0000-0000-000000000065"
        },
        "call": "set_child_voice",
        "done": "Saved.",
        "label": "No voice recordings",
        "fields": []
       },
       {
        "id": "stop",
        "args": {
         "p_class": "176989be-cb3f-4e40-8b79-772d19eb1d43",
         "p_student": "d5100000-0000-0000-0000-000000000065"
        },
        "call": "stop_picture_badge",
        "done": "The badge stopped working.",
        "label": "Stop the badge",
        "style": "destructive",
        "fields": [],
        "confirm": "This badge stops working now. You can make a new one when you want."
       }
      ]
     }
    ],
    "empty": "Nobody here can use it. It is for the grades the district chose.",
    "title": "Children",
    "footer": "Badges and class devices show no names, so keep this list."
   },
   {
    "rows": [
     {
      "id": "5fa2cb09-92a2-4af5-9172-61f802f4c712",
      "open": {
       "ref": "5fa2cb09-92a2-4af5-9172-61f802f4c712",
       "screen": "Quizzes"
      },
      "title": "Count the apples",
      "value": "0 of 6 in",
      "detail": "Quiz"
     },
     {
      "id": "8cfb2cad-ac1c-4f04-8ff4-fdaf30baccdd",
      "open": {
       "ref": "8cfb2cad-ac1c-4f04-8ff4-fdaf30baccdd/d5100000-0000-0000-0000-000000000066",
       "screen": "Grade work"
      },
      "title": "Draw your favorite animal",
      "value": "2 of 6 in"
     },
     {
      "id": "fd0a1c63-44c4-4887-99f7-5b704a58c21a",
      "open": {
       "ref": "fd0a1c63-44c4-4887-99f7-5b704a58c21a/d5100000-0000-0000-0000-000000000061",
       "screen": "Grade work"
      },
      "title": "Tell us about your day",
      "value": "0 of 6 in"
     }
    ],
    "empty": "Nothing is due or opens today. Children see work on the day it opens and the day it is due.",
    "title": "Today's work"
   },
   {
    "rows": [],
    "empty": "No device has this class open.",
    "title": "Devices open now"
   }
  ]
 },
 "projects/Capital plan": {
  "ref": null,
  "chart": {
   "x": [
    "FY 2028",
    "FY 2029",
    "FY 2030",
    "FY 2031",
    "FY 2032"
   ],
   "kind": "bar",
   "unit": "money",
   "title": "What there is to spend, and what the plan uses",
   "series": [
    {
     "name": "To spend",
     "values": [
      1500000,
      1500000,
      1800000,
      1800000,
      2000000
     ]
    },
    {
     "name": "Used",
     "values": [
      1496074,
      1391082,
      1608612,
      1296029,
      1888277
     ]
    }
   ]
  },
  "intro": "FY 2028 to FY 2032. Costs grow 4.5% a year (What the last three bids did (synthetic)). Safety counts 40, condition 30, rooms 15 and learning 15, out of 100.",
  "stack": "projects",
  "tiles": [
   {
    "label": "Confirmed needs",
    "value": "11",
    "detail": "$10.27 million at the costs on file"
   },
   {
    "tone": "warn",
    "label": "Waiting to be confirmed",
    "value": "6"
   },
   {
    "label": "Funded in this plan",
    "value": "$7.68 million",
    "detail": "9 needs"
   },
   {
    "tone": "bad",
    "label": "Left out",
    "value": "$4.25 million",
    "detail": "2 needs"
   }
  ],
  "screen": "Capital plan",
  "actions": [
   {
    "id": "need",
    "args": {},
    "call": "save_facility_need",
    "done": "Added.",
    "label": "Add a need",
    "style": "primary",
    "fields": [
     {
      "arg": "p_location",
      "kind": "choice",
      "name": "p_location",
      "label": "Building",
      "options": [
       {
        "label": "Central warehouse (demo)",
        "value": "1c0962e5-88b2-4ba8-88df-13351043088f"
       },
       {
        "label": "Cypress Creek Elementary (demo)",
        "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a"
       },
       {
        "label": "Founders High (demo)",
        "value": "99fec84f-2cb4-4784-8138-863c17516717"
       },
       {
        "label": "Lakeview Middle (demo)",
        "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3"
       },
       {
        "label": "Oak Park Middle (demo)",
        "value": "64fcc9a9-bf61-4880-886c-83eaecac53fb"
       },
       {
        "label": "Pecan Grove Elementary (demo)",
        "value": "62748a1d-f082-4455-9524-eb3210312f08"
       },
       {
        "label": "Riverbend Elementary (demo)",
        "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
       },
       {
        "label": "Technology depot (demo)",
        "value": "b527896b-c5ed-40f4-992c-8a635b64566c"
       }
      ],
      "required": true
     },
     {
      "arg": "p_title",
      "kind": "text",
      "name": "p_title",
      "label": "What it needs",
      "required": true
     },
     {
      "arg": "p_kind",
      "kind": "choice",
      "name": "p_kind",
      "label": "Kind",
      "value": "Building condition",
      "options": [
       {
        "label": "Safety",
        "value": "Safety"
       },
       {
        "label": "Building condition",
        "value": "Building condition"
       },
       {
        "label": "Equipment past its life",
        "value": "Equipment past its life"
       },
       {
        "label": "Rooms and space",
        "value": "Rooms and space"
       },
       {
        "label": "Learning",
        "value": "Learning"
       },
       {
        "label": "Site",
        "value": "Site"
       },
       {
        "label": "Other",
        "value": "Other"
       }
      ],
      "required": true
     },
     {
      "arg": "p_detail",
      "kind": "long",
      "name": "p_detail",
      "label": "More about it",
      "required": false
     },
     {
      "as": "number",
      "arg": "p_cost",
      "help": "Or choose one of your unit costs below.",
      "kind": "number",
      "name": "p_cost",
      "label": "Cost today",
      "required": false
     },
     {
      "arg": "p_unit",
      "kind": "choice",
      "name": "p_unit",
      "none": "None",
      "label": "Or a unit cost",
      "options": [
       {
        "label": "Classroom addition, $410.00 for each square foot",
        "value": "096de08c-2805-44d7-a069-ccde9d1afbef"
       },
       {
        "label": "Fire alarm replacement, $5.75 for each square foot",
        "value": "b0e99897-30dd-40b5-8a66-b41970dfe62f"
       },
       {
        "label": "Roof replacement, $24.50 for each square foot",
        "value": "01301f30-8fd4-4240-92b8-a71f5e71863a"
       }
      ],
      "required": false
     },
     {
      "as": "number",
      "arg": "p_quantity",
      "kind": "number",
      "name": "p_quantity",
      "label": "How many units",
      "required": false
     },
     {
      "as": "int",
      "arg": "p_safety",
      "help": "5 is someone could be hurt.",
      "kind": "number",
      "name": "p_safety",
      "label": "Safety, 0 to 5",
      "value": "0",
      "required": false
     },
     {
      "as": "int",
      "arg": "p_condition",
      "help": "5 is failing now.",
      "kind": "number",
      "name": "p_condition",
      "label": "Condition, 0 to 5",
      "value": "0",
      "required": false
     },
     {
      "as": "int",
      "arg": "p_space",
      "help": "5 is no room for the students.",
      "kind": "number",
      "name": "p_space",
      "label": "Rooms, 0 to 5",
      "value": "0",
      "required": false
     },
     {
      "as": "int",
      "arg": "p_learning",
      "help": "5 is a program cannot run.",
      "kind": "number",
      "name": "p_learning",
      "label": "Learning, 0 to 5",
      "value": "0",
      "required": false
     }
    ]
   },
   {
    "id": "find",
    "args": {},
    "call": "find_facility_needs",
    "done": "{say}",
    "label": "Look for needs",
    "fields": [],
    "confirm": "Look through Maintenance's records for equipment past its life and campuses in poor condition? Each one it finds waits for you to confirm it."
   },
   {
    "id": "unit",
    "args": {},
    "call": "save_unit_cost",
    "done": "Saved.",
    "label": "Add a unit cost",
    "fields": [
     {
      "arg": "p_name",
      "help": "Like Roof replacement.",
      "kind": "text",
      "name": "p_name",
      "label": "What it is",
      "required": true
     },
     {
      "arg": "p_unit",
      "kind": "text",
      "name": "p_unit",
      "label": "Unit",
      "value": "square foot",
      "required": true
     },
     {
      "as": "number",
      "arg": "p_cost",
      "kind": "number",
      "name": "p_cost",
      "label": "Cost for each unit",
      "required": true
     },
     {
      "as": "int",
      "arg": "p_year",
      "kind": "number",
      "name": "p_year",
      "label": "The year it is from",
      "value": "2026",
      "required": true
     },
     {
      "arg": "p_source",
      "kind": "text",
      "name": "p_source",
      "label": "Where it is from",
      "required": true
     }
    ]
   },
   {
    "id": "plan",
    "args": {},
    "call": "save_capital_plan",
    "done": "Started. Enter what there is to spend next.",
    "label": "New plan",
    "fields": [
     {
      "arg": "p_name",
      "kind": "text",
      "name": "p_name",
      "label": "Name",
      "value": "",
      "required": true
     },
     {
      "as": "int",
      "arg": "p_first_year",
      "help": "The year it ends.",
      "kind": "number",
      "name": "p_first_year",
      "label": "First fiscal year",
      "value": "2028",
      "required": true
     },
     {
      "as": "int",
      "arg": "p_years",
      "kind": "number",
      "name": "p_years",
      "label": "How many years",
      "value": "5",
      "required": true
     },
     {
      "as": "number",
      "arg": "p_growth",
      "kind": "number",
      "name": "p_growth",
      "label": "Costs grow each year, percent",
      "value": "4.5",
      "required": true
     },
     {
      "arg": "p_growth_source",
      "kind": "text",
      "name": "p_growth_source",
      "label": "Where that is from",
      "value": "What the last three bids did (synthetic)",
      "required": false
     },
     {
      "as": "int",
      "arg": "p_safety",
      "help": "The four weights add up to 100.",
      "kind": "number",
      "name": "p_safety",
      "label": "Weight for safety",
      "value": "40",
      "required": true
     },
     {
      "as": "int",
      "arg": "p_condition",
      "kind": "number",
      "name": "p_condition",
      "label": "Weight for condition",
      "value": "30",
      "required": true
     },
     {
      "as": "int",
      "arg": "p_space",
      "kind": "number",
      "name": "p_space",
      "label": "Weight for rooms",
      "value": "15",
      "required": true
     },
     {
      "as": "int",
      "arg": "p_learning",
      "kind": "number",
      "name": "p_learning",
      "label": "Weight for learning",
      "value": "15",
      "required": true
     }
    ]
   },
   {
    "id": "edit",
    "args": {
     "p_id": "CAP-100"
    },
    "call": "save_capital_plan",
    "done": "Saved.",
    "label": "Change this plan",
    "fields": [
     {
      "arg": "p_name",
      "kind": "text",
      "name": "p_name",
      "label": "Name",
      "value": "Five years, no new bonds (synthetic)",
      "required": true
     },
     {
      "as": "int",
      "arg": "p_first_year",
      "help": "The year it ends.",
      "kind": "number",
      "name": "p_first_year",
      "label": "First fiscal year",
      "value": "2028",
      "required": true
     },
     {
      "as": "int",
      "arg": "p_years",
      "kind": "number",
      "name": "p_years",
      "label": "How many years",
      "value": "5",
      "required": true
     },
     {
      "as": "number",
      "arg": "p_growth",
      "kind": "number",
      "name": "p_growth",
      "label": "Costs grow each year, percent",
      "value": "4.5",
      "required": true
     },
     {
      "arg": "p_growth_source",
      "kind": "text",
      "name": "p_growth_source",
      "label": "Where that is from",
      "value": "What the last three bids did (synthetic)",
      "required": false
     },
     {
      "as": "int",
      "arg": "p_safety",
      "help": "The four weights add up to 100.",
      "kind": "number",
      "name": "p_safety",
      "label": "Weight for safety",
      "value": "40",
      "required": true
     },
     {
      "as": "int",
      "arg": "p_condition",
      "kind": "number",
      "name": "p_condition",
      "label": "Weight for condition",
      "value": "30",
      "required": true
     },
     {
      "as": "int",
      "arg": "p_space",
      "kind": "number",
      "name": "p_space",
      "label": "Weight for rooms",
      "value": "15",
      "required": true
     },
     {
      "as": "int",
      "arg": "p_learning",
      "kind": "number",
      "name": "p_learning",
      "label": "Weight for learning",
      "value": "15",
      "required": true
     }
    ]
   },
   {
    "id": "share",
    "args": {
     "p_id": "CAP-100"
    },
    "call": "share_capital_plan",
    "done": "Shared.",
    "label": "Share this plan",
    "fields": [],
    "confirm": "Share this plan with the offices that read Projects? A shared plan does not change."
   }
  ],
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "y2028",
      "lines": [
       {
        "title": "Bus and parent drives kept apart (synthetic)",
        "value": "$971,902",
        "detail": "Riverbend Elementary (demo) · Picked by hand: The Board asked for it before the new bell schedule"
       },
       {
        "title": "Secure front entry (synthetic)",
        "value": "$420,430",
        "detail": "Cypress Creek Elementary (demo)"
       },
       {
        "title": "Band hall sound panels (synthetic)",
        "value": "$103,742",
        "detail": "Lakeview Middle (demo)"
       }
      ],
      "title": "FY 2028",
      "value": "$1.5 million",
      "detail": "$1.5 million to spend, Transfer from the general fund, and interest (synthetic)",
      "actions": [
       {
        "id": "money",
        "args": {
         "p_plan": "CAP-100",
         "p_year": 2028
        },
        "call": "set_plan_money",
        "done": "Saved.",
        "label": "What there is to spend",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "kind": "number",
          "name": "p_amount",
          "label": "To spend",
          "value": "1500000.00",
          "required": true
         },
         {
          "arg": "p_source",
          "kind": "text",
          "name": "p_source",
          "label": "Where it comes from",
          "value": "Transfer from the general fund, and interest (synthetic)",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "y2029",
      "lines": [
       {
        "title": "Replace the fire alarm in the main building (synthetic)",
        "value": "$1.39 million",
        "detail": "Founders High (demo)"
       }
      ],
      "title": "FY 2029",
      "value": "$1.39 million",
      "detail": "$1.5 million to spend, Transfer from the general fund (synthetic)",
      "actions": [
       {
        "id": "money",
        "args": {
         "p_plan": "CAP-100",
         "p_year": 2029
        },
        "call": "set_plan_money",
        "done": "Saved.",
        "label": "What there is to spend",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "kind": "number",
          "name": "p_amount",
          "label": "To spend",
          "value": "1500000.00",
          "required": true
         },
         {
          "arg": "p_source",
          "kind": "text",
          "name": "p_source",
          "label": "Where it comes from",
          "value": "Transfer from the general fund (synthetic)",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "y2030",
      "lines": [
       {
        "title": "Roof over the gym and cafeteria (synthetic)",
        "value": "$1.47 million",
        "detail": "Oak Park Middle (demo)"
       },
       {
        "title": "Replace Boiler B-1",
        "value": "$143,102",
        "detail": "Lakeview Middle (demo)"
       }
      ],
      "title": "FY 2030",
      "value": "$1.61 million",
      "detail": "$1.8 million to spend, Transfer, and the tax note (synthetic)",
      "actions": [
       {
        "id": "money",
        "args": {
         "p_plan": "CAP-100",
         "p_year": 2030
        },
        "call": "set_plan_money",
        "done": "Saved.",
        "label": "What there is to spend",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "kind": "number",
          "name": "p_amount",
          "label": "To spend",
          "value": "1800000.00",
          "required": true
         },
         {
          "arg": "p_source",
          "kind": "text",
          "name": "p_source",
          "label": "Where it comes from",
          "value": "Transfer, and the tax note (synthetic)",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "y2031",
      "lines": [
       {
        "title": "Track resurfaced (synthetic)",
        "value": "$772,633",
        "detail": "Founders High (demo)"
       },
       {
        "title": "Replace Gym roof, modified bitumen",
        "value": "$523,396",
        "detail": "Cypress Creek Elementary (demo)"
       }
      ],
      "title": "FY 2031",
      "value": "$1.3 million",
      "detail": "$1.8 million to spend, Transfer, and the tax note (synthetic)",
      "actions": [
       {
        "id": "money",
        "args": {
         "p_plan": "CAP-100",
         "p_year": 2031
        },
        "call": "set_plan_money",
        "done": "Saved.",
        "label": "What there is to spend",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "kind": "number",
          "name": "p_amount",
          "label": "To spend",
          "value": "1800000.00",
          "required": true
         },
         {
          "arg": "p_source",
          "kind": "text",
          "name": "p_source",
          "label": "Where it comes from",
          "value": "Transfer, and the tax note (synthetic)",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "y2032",
      "lines": [
       {
        "title": "Science rooms brought up to date (synthetic)",
        "value": "$1.89 million",
        "detail": "Lakeview Middle (demo)"
       }
      ],
      "title": "FY 2032",
      "value": "$1.89 million",
      "detail": "$2 million to spend, Transfer, and the tax note (synthetic)",
      "actions": [
       {
        "id": "money",
        "args": {
         "p_plan": "CAP-100",
         "p_year": 2032
        },
        "call": "set_plan_money",
        "done": "Saved.",
        "label": "What there is to spend",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "kind": "number",
          "name": "p_amount",
          "label": "To spend",
          "value": "2000000.00",
          "required": true
         },
         {
          "arg": "p_source",
          "kind": "text",
          "name": "p_source",
          "label": "Where it comes from",
          "value": "Transfer, and the tax note (synthetic)",
          "required": true
         }
        ]
       }
      ]
     }
    ],
    "empty": "Nothing here.",
    "title": "Year by year"
   },
   {
    "rows": [
     {
      "id": "FN-105",
      "tone": "ok",
      "facts": [
       [
        "Safety, condition, rooms, learning",
        "5, 1, 0, 1"
       ],
       [
        "Cost",
        "An estimate entered by a person, 2026"
       ]
      ],
      "title": "Secure front entry (synthetic)",
      "value": "$420,430",
      "detail": "Cypress Creek Elementary (demo) · Safety · Score 49",
      "status": "FY 2028",
      "actions": [
       {
        "id": "pick",
        "args": {
         "p_need": "FN-105",
         "p_plan": "CAP-100"
        },
        "call": "pick_plan_need",
        "done": "Saved.",
        "label": "Choose its year by hand",
        "fields": [
         {
          "as": "int",
          "arg": "p_year",
          "kind": "choice",
          "name": "p_year",
          "none": "Leave it out",
          "label": "Year",
          "options": [
           {
            "label": "FY 2028",
            "value": "2028"
           },
           {
            "label": "FY 2029",
            "value": "2029"
           },
           {
            "label": "FY 2030",
            "value": "2030"
           },
           {
            "label": "FY 2031",
            "value": "2031"
           },
           {
            "label": "FY 2032",
            "value": "2032"
           }
          ],
          "required": false
         },
         {
          "arg": "p_reason",
          "kind": "text",
          "name": "p_reason",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "FN-104",
      "tone": "ok",
      "facts": [
       [
        "Safety, condition, rooms, learning",
        "4, 1, 0, 0"
       ],
       [
        "Cost",
        "An estimate entered by a person, 2026"
       ],
       [
        "Picked by hand",
        "The Board asked for it before the new bell schedule"
       ]
      ],
      "title": "Bus and parent drives kept apart (synthetic)",
      "value": "$971,902",
      "detail": "Riverbend Elementary (demo) · Site · Score 38",
      "status": "FY 2028",
      "actions": [
       {
        "id": "pick",
        "args": {
         "p_need": "FN-104",
         "p_plan": "CAP-100"
        },
        "call": "pick_plan_need",
        "done": "Saved.",
        "label": "Choose its year by hand",
        "fields": [
         {
          "as": "int",
          "arg": "p_year",
          "kind": "choice",
          "name": "p_year",
          "none": "Leave it out",
          "label": "Year",
          "options": [
           {
            "label": "FY 2028",
            "value": "2028"
           },
           {
            "label": "FY 2029",
            "value": "2029"
           },
           {
            "label": "FY 2030",
            "value": "2030"
           },
           {
            "label": "FY 2031",
            "value": "2031"
           },
           {
            "label": "FY 2032",
            "value": "2032"
           }
          ],
          "required": false
         },
         {
          "arg": "p_reason",
          "kind": "text",
          "name": "p_reason",
          "label": "Why",
          "required": true
         }
        ]
       },
       {
        "id": "auto",
        "args": {
         "p_need": "FN-104",
         "p_plan": "CAP-100",
         "p_clear": true
        },
        "call": "pick_plan_need",
        "done": "Saved.",
        "label": "Let its score decide",
        "fields": []
       }
      ]
     },
     {
      "id": "FN-107",
      "tone": "ok",
      "facts": [
       [
        "Safety, condition, rooms, learning",
        "0, 1, 1, 3"
       ],
       [
        "Cost",
        "An estimate entered by a person, 2026"
       ]
      ],
      "title": "Band hall sound panels (synthetic)",
      "value": "$103,742",
      "detail": "Lakeview Middle (demo) · Learning · Score 18",
      "status": "FY 2028",
      "actions": [
       {
        "id": "pick",
        "args": {
         "p_need": "FN-107",
         "p_plan": "CAP-100"
        },
        "call": "pick_plan_need",
        "done": "Saved.",
        "label": "Choose its year by hand",
        "fields": [
         {
          "as": "int",
          "arg": "p_year",
          "kind": "choice",
          "name": "p_year",
          "none": "Leave it out",
          "label": "Year",
          "options": [
           {
            "label": "FY 2028",
            "value": "2028"
           },
           {
            "label": "FY 2029",
            "value": "2029"
           },
           {
            "label": "FY 2030",
            "value": "2030"
           },
           {
            "label": "FY 2031",
            "value": "2031"
           },
           {
            "label": "FY 2032",
            "value": "2032"
           }
          ],
          "required": false
         },
         {
          "arg": "p_reason",
          "kind": "text",
          "name": "p_reason",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "FN-100",
      "tone": "ok",
      "facts": [
       [
        "Safety, condition, rooms, learning",
        "5, 4, 0, 1"
       ],
       [
        "Cost",
        "212000 square foot at $5.75, from District estimate (synthetic), 2026"
       ]
      ],
      "title": "Replace the fire alarm in the main building (synthetic)",
      "value": "$1.39 million",
      "detail": "Founders High (demo) · Safety · Score 67",
      "status": "FY 2029",
      "actions": [
       {
        "id": "pick",
        "args": {
         "p_need": "FN-100",
         "p_plan": "CAP-100"
        },
        "call": "pick_plan_need",
        "done": "Saved.",
        "label": "Choose its year by hand",
        "fields": [
         {
          "as": "int",
          "arg": "p_year",
          "kind": "choice",
          "name": "p_year",
          "none": "Leave it out",
          "label": "Year",
          "options": [
           {
            "label": "FY 2028",
            "value": "2028"
           },
           {
            "label": "FY 2029",
            "value": "2029"
           },
           {
            "label": "FY 2030",
            "value": "2030"
           },
           {
            "label": "FY 2031",
            "value": "2031"
           },
           {
            "label": "FY 2032",
            "value": "2032"
           }
          ],
          "required": false
         },
         {
          "arg": "p_reason",
          "kind": "text",
          "name": "p_reason",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "FN-101",
      "tone": "ok",
      "facts": [
       [
        "Safety, condition, rooms, learning",
        "2, 5, 0, 2"
       ],
       [
        "Cost",
        "48000 square foot at $24.50, from Bid opened for Cypress Creek (synthetic), 2025"
       ]
      ],
      "title": "Roof over the gym and cafeteria (synthetic)",
      "value": "$1.47 million",
      "detail": "Oak Park Middle (demo) · Building condition · Score 52",
      "status": "FY 2030",
      "actions": [
       {
        "id": "pick",
        "args": {
         "p_need": "FN-101",
         "p_plan": "CAP-100"
        },
        "call": "pick_plan_need",
        "done": "Saved.",
        "label": "Choose its year by hand",
        "fields": [
         {
          "as": "int",
          "arg": "p_year",
          "kind": "choice",
          "name": "p_year",
          "none": "Leave it out",
          "label": "Year",
          "options": [
           {
            "label": "FY 2028",
            "value": "2028"
           },
           {
            "label": "FY 2029",
            "value": "2029"
           },
           {
            "label": "FY 2030",
            "value": "2030"
           },
           {
            "label": "FY 2031",
            "value": "2031"
           },
           {
            "label": "FY 2032",
            "value": "2032"
           }
          ],
          "required": false
         },
         {
          "arg": "p_reason",
          "kind": "text",
          "name": "p_reason",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "FN-109",
      "tone": "ok",
      "facts": [
       [
        "Safety, condition, rooms, learning",
        "0, 3, 0, 0"
       ],
       [
        "Cost",
        "What Maintenance has on file for replacing it, 2026"
       ]
      ],
      "title": "Replace Boiler B-1",
      "value": "$143,102",
      "detail": "Lakeview Middle (demo) · Equipment past its life · Score 18",
      "status": "FY 2030",
      "actions": [
       {
        "id": "pick",
        "args": {
         "p_need": "FN-109",
         "p_plan": "CAP-100"
        },
        "call": "pick_plan_need",
        "done": "Saved.",
        "label": "Choose its year by hand",
        "fields": [
         {
          "as": "int",
          "arg": "p_year",
          "kind": "choice",
          "name": "p_year",
          "none": "Leave it out",
          "label": "Year",
          "options": [
           {
            "label": "FY 2028",
            "value": "2028"
           },
           {
            "label": "FY 2029",
            "value": "2029"
           },
           {
            "label": "FY 2030",
            "value": "2030"
           },
           {
            "label": "FY 2031",
            "value": "2031"
           },
           {
            "label": "FY 2032",
            "value": "2032"
           }
          ],
          "required": false
         },
         {
          "arg": "p_reason",
          "kind": "text",
          "name": "p_reason",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "FN-106",
      "tone": "ok",
      "facts": [
       [
        "Safety, condition, rooms, learning",
        "1, 3, 0, 2"
       ],
       [
        "Cost",
        "An estimate entered by a person, 2026"
       ]
      ],
      "title": "Track resurfaced (synthetic)",
      "value": "$772,633",
      "detail": "Founders High (demo) · Site · Score 32",
      "status": "FY 2031",
      "actions": [
       {
        "id": "pick",
        "args": {
         "p_need": "FN-106",
         "p_plan": "CAP-100"
        },
        "call": "pick_plan_need",
        "done": "Saved.",
        "label": "Choose its year by hand",
        "fields": [
         {
          "as": "int",
          "arg": "p_year",
          "kind": "choice",
          "name": "p_year",
          "none": "Leave it out",
          "label": "Year",
          "options": [
           {
            "label": "FY 2028",
            "value": "2028"
           },
           {
            "label": "FY 2029",
            "value": "2029"
           },
           {
            "label": "FY 2030",
            "value": "2030"
           },
           {
            "label": "FY 2031",
            "value": "2031"
           },
           {
            "label": "FY 2032",
            "value": "2032"
           }
          ],
          "required": false
         },
         {
          "arg": "p_reason",
          "kind": "text",
          "name": "p_reason",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "FN-112",
      "tone": "ok",
      "facts": [
       [
        "Safety, condition, rooms, learning",
        "0, 3, 0, 0"
       ],
       [
        "Cost",
        "What Maintenance has on file for replacing it, 2026"
       ]
      ],
      "title": "Replace Gym roof, modified bitumen",
      "value": "$523,396",
      "detail": "Cypress Creek Elementary (demo) · Equipment past its life · Score 18",
      "status": "FY 2031",
      "actions": [
       {
        "id": "pick",
        "args": {
         "p_need": "FN-112",
         "p_plan": "CAP-100"
        },
        "call": "pick_plan_need",
        "done": "Saved.",
        "label": "Choose its year by hand",
        "fields": [
         {
          "as": "int",
          "arg": "p_year",
          "kind": "choice",
          "name": "p_year",
          "none": "Leave it out",
          "label": "Year",
          "options": [
           {
            "label": "FY 2028",
            "value": "2028"
           },
           {
            "label": "FY 2029",
            "value": "2029"
           },
           {
            "label": "FY 2030",
            "value": "2030"
           },
           {
            "label": "FY 2031",
            "value": "2031"
           },
           {
            "label": "FY 2032",
            "value": "2032"
           }
          ],
          "required": false
         },
         {
          "arg": "p_reason",
          "kind": "text",
          "name": "p_reason",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "FN-103",
      "tone": "ok",
      "facts": [
       [
        "Safety, condition, rooms, learning",
        "1, 2, 1, 5"
       ],
       [
        "Cost",
        "An estimate entered by a person, 2026"
       ]
      ],
      "title": "Science rooms brought up to date (synthetic)",
      "value": "$1.89 million",
      "detail": "Lakeview Middle (demo) · Learning · Score 38",
      "status": "FY 2032",
      "actions": [
       {
        "id": "pick",
        "args": {
         "p_need": "FN-103",
         "p_plan": "CAP-100"
        },
        "call": "pick_plan_need",
        "done": "Saved.",
        "label": "Choose its year by hand",
        "fields": [
         {
          "as": "int",
          "arg": "p_year",
          "kind": "choice",
          "name": "p_year",
          "none": "Leave it out",
          "label": "Year",
          "options": [
           {
            "label": "FY 2028",
            "value": "2028"
           },
           {
            "label": "FY 2029",
            "value": "2029"
           },
           {
            "label": "FY 2030",
            "value": "2030"
           },
           {
            "label": "FY 2031",
            "value": "2031"
           },
           {
            "label": "FY 2032",
            "value": "2032"
           }
          ],
          "required": false
         },
         {
          "arg": "p_reason",
          "kind": "text",
          "name": "p_reason",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     }
    ],
    "empty": "Nothing is funded yet. Enter what there is to spend.",
    "title": "Funded"
   },
   {
    "rows": [
     {
      "id": "FN-102",
      "tone": "warn",
      "facts": [
       [
        "Safety, condition, rooms, learning",
        "2, 1, 5, 4"
       ],
       [
        "Cost",
        "8400 square foot at $410.00, from Architect's estimate for Lakeview (synthetic), 2026"
       ]
      ],
      "title": "Six classrooms to take the place of portables (synthetic)",
      "value": "$3.76 million",
      "detail": "Pecan Grove Elementary (demo) · Rooms and space · Score 49",
      "status": "It does not fit the money",
      "actions": [
       {
        "id": "pick",
        "args": {
         "p_need": "FN-102",
         "p_plan": "CAP-100"
        },
        "call": "pick_plan_need",
        "done": "Saved.",
        "label": "Choose its year by hand",
        "fields": [
         {
          "as": "int",
          "arg": "p_year",
          "kind": "choice",
          "name": "p_year",
          "none": "Leave it out",
          "label": "Year",
          "options": [
           {
            "label": "FY 2028",
            "value": "2028"
           },
           {
            "label": "FY 2029",
            "value": "2029"
           },
           {
            "label": "FY 2030",
            "value": "2030"
           },
           {
            "label": "FY 2031",
            "value": "2031"
           },
           {
            "label": "FY 2032",
            "value": "2032"
           }
          ],
          "required": false
         },
         {
          "arg": "p_reason",
          "kind": "text",
          "name": "p_reason",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "FN-108",
      "tone": "warn",
      "facts": [
       [
        "Safety, condition, rooms, learning",
        "0, 3, 0, 0"
       ],
       [
        "Cost",
        "What Maintenance has on file for replacing it, 2026"
       ]
      ],
      "title": "Replace Chiller CH-1, 300 ton",
      "value": "$491,411",
      "detail": "Lakeview Middle (demo) · Equipment past its life · Score 18",
      "status": "It does not fit the money",
      "actions": [
       {
        "id": "pick",
        "args": {
         "p_need": "FN-108",
         "p_plan": "CAP-100"
        },
        "call": "pick_plan_need",
        "done": "Saved.",
        "label": "Choose its year by hand",
        "fields": [
         {
          "as": "int",
          "arg": "p_year",
          "kind": "choice",
          "name": "p_year",
          "none": "Leave it out",
          "label": "Year",
          "options": [
           {
            "label": "FY 2028",
            "value": "2028"
           },
           {
            "label": "FY 2029",
            "value": "2029"
           },
           {
            "label": "FY 2030",
            "value": "2030"
           },
           {
            "label": "FY 2031",
            "value": "2031"
           },
           {
            "label": "FY 2032",
            "value": "2032"
           }
          ],
          "required": false
         },
         {
          "arg": "p_reason",
          "kind": "text",
          "name": "p_reason",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     }
    ],
    "empty": "Nothing is left out.",
    "title": "Left out",
    "footer": "The highest scores first. These are real needs that this plan does not pay for."
   },
   {
    "rows": [
     {
      "id": "FN-115",
      "tone": "warn",
      "title": "Look at the condition of Lakeview Middle (demo)",
      "detail": "Lakeview Middle (demo) · Its condition score is 34 of 100, with 2 urgent work orders open and 1 inspection failing.",
      "status": "Found by K12 Stack",
      "actions": [
       {
        "id": "ok",
        "args": {
         "p_id": "FN-115"
        },
        "call": "save_facility_need",
        "done": "Confirmed.",
        "label": "Check it and confirm",
        "style": "primary",
        "fields": [
         {
          "arg": "p_location",
          "kind": "choice",
          "name": "p_location",
          "label": "Building",
          "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "1c0962e5-88b2-4ba8-88df-13351043088f"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a"
           },
           {
            "label": "Founders High (demo)",
            "value": "99fec84f-2cb4-4784-8138-863c17516717"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "64fcc9a9-bf61-4880-886c-83eaecac53fb"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "62748a1d-f082-4455-9524-eb3210312f08"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
           },
           {
            "label": "Technology depot (demo)",
            "value": "b527896b-c5ed-40f4-992c-8a635b64566c"
           }
          ],
          "required": true
         },
         {
          "arg": "p_title",
          "kind": "text",
          "name": "p_title",
          "label": "What it needs",
          "value": "Look at the condition of Lakeview Middle (demo)",
          "required": true
         },
         {
          "arg": "p_kind",
          "kind": "choice",
          "name": "p_kind",
          "label": "Kind",
          "value": "Building condition",
          "options": [
           {
            "label": "Safety",
            "value": "Safety"
           },
           {
            "label": "Building condition",
            "value": "Building condition"
           },
           {
            "label": "Equipment past its life",
            "value": "Equipment past its life"
           },
           {
            "label": "Rooms and space",
            "value": "Rooms and space"
           },
           {
            "label": "Learning",
            "value": "Learning"
           },
           {
            "label": "Site",
            "value": "Site"
           },
           {
            "label": "Other",
            "value": "Other"
           }
          ],
          "required": true
         },
         {
          "arg": "p_detail",
          "kind": "long",
          "name": "p_detail",
          "label": "More about it",
          "required": false
         },
         {
          "as": "number",
          "arg": "p_cost",
          "help": "Or choose one of your unit costs below.",
          "kind": "number",
          "name": "p_cost",
          "label": "Cost today",
          "required": false
         },
         {
          "arg": "p_unit",
          "kind": "choice",
          "name": "p_unit",
          "none": "None",
          "label": "Or a unit cost",
          "options": [
           {
            "label": "Classroom addition, $410.00 for each square foot",
            "value": "096de08c-2805-44d7-a069-ccde9d1afbef"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "b0e99897-30dd-40b5-8a66-b41970dfe62f"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "01301f30-8fd4-4240-92b8-a71f5e71863a"
           }
          ],
          "required": false
         },
         {
          "as": "number",
          "arg": "p_quantity",
          "kind": "number",
          "name": "p_quantity",
          "label": "How many units",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_safety",
          "help": "5 is someone could be hurt.",
          "kind": "number",
          "name": "p_safety",
          "label": "Safety, 0 to 5",
          "value": "3",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_condition",
          "help": "5 is failing now.",
          "kind": "number",
          "name": "p_condition",
          "label": "Condition, 0 to 5",
          "value": "5",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_space",
          "help": "5 is no room for the students.",
          "kind": "number",
          "name": "p_space",
          "label": "Rooms, 0 to 5",
          "value": "0",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_learning",
          "help": "5 is a program cannot run.",
          "kind": "number",
          "name": "p_learning",
          "label": "Learning, 0 to 5",
          "value": "0",
          "required": false
         }
        ]
       },
       {
        "id": "no",
        "args": {
         "p_id": "FN-115",
         "p_how": "Set aside"
        },
        "call": "close_facility_need",
        "done": "Set aside.",
        "label": "Set it aside",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "FN-114",
      "tone": "warn",
      "title": "Look at the condition of Founders High (demo)",
      "detail": "Founders High (demo) · Its condition score is 47 of 100, with 4 urgent work orders open and 1 inspection failing.",
      "status": "Found by K12 Stack",
      "actions": [
       {
        "id": "ok",
        "args": {
         "p_id": "FN-114"
        },
        "call": "save_facility_need",
        "done": "Confirmed.",
        "label": "Check it and confirm",
        "style": "primary",
        "fields": [
         {
          "arg": "p_location",
          "kind": "choice",
          "name": "p_location",
          "label": "Building",
          "value": "99fec84f-2cb4-4784-8138-863c17516717",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "1c0962e5-88b2-4ba8-88df-13351043088f"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a"
           },
           {
            "label": "Founders High (demo)",
            "value": "99fec84f-2cb4-4784-8138-863c17516717"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "64fcc9a9-bf61-4880-886c-83eaecac53fb"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "62748a1d-f082-4455-9524-eb3210312f08"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
           },
           {
            "label": "Technology depot (demo)",
            "value": "b527896b-c5ed-40f4-992c-8a635b64566c"
           }
          ],
          "required": true
         },
         {
          "arg": "p_title",
          "kind": "text",
          "name": "p_title",
          "label": "What it needs",
          "value": "Look at the condition of Founders High (demo)",
          "required": true
         },
         {
          "arg": "p_kind",
          "kind": "choice",
          "name": "p_kind",
          "label": "Kind",
          "value": "Building condition",
          "options": [
           {
            "label": "Safety",
            "value": "Safety"
           },
           {
            "label": "Building condition",
            "value": "Building condition"
           },
           {
            "label": "Equipment past its life",
            "value": "Equipment past its life"
           },
           {
            "label": "Rooms and space",
            "value": "Rooms and space"
           },
           {
            "label": "Learning",
            "value": "Learning"
           },
           {
            "label": "Site",
            "value": "Site"
           },
           {
            "label": "Other",
            "value": "Other"
           }
          ],
          "required": true
         },
         {
          "arg": "p_detail",
          "kind": "long",
          "name": "p_detail",
          "label": "More about it",
          "required": false
         },
         {
          "as": "number",
          "arg": "p_cost",
          "help": "Or choose one of your unit costs below.",
          "kind": "number",
          "name": "p_cost",
          "label": "Cost today",
          "required": false
         },
         {
          "arg": "p_unit",
          "kind": "choice",
          "name": "p_unit",
          "none": "None",
          "label": "Or a unit cost",
          "options": [
           {
            "label": "Classroom addition, $410.00 for each square foot",
            "value": "096de08c-2805-44d7-a069-ccde9d1afbef"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "b0e99897-30dd-40b5-8a66-b41970dfe62f"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "01301f30-8fd4-4240-92b8-a71f5e71863a"
           }
          ],
          "required": false
         },
         {
          "as": "number",
          "arg": "p_quantity",
          "kind": "number",
          "name": "p_quantity",
          "label": "How many units",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_safety",
          "help": "5 is someone could be hurt.",
          "kind": "number",
          "name": "p_safety",
          "label": "Safety, 0 to 5",
          "value": "3",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_condition",
          "help": "5 is failing now.",
          "kind": "number",
          "name": "p_condition",
          "label": "Condition, 0 to 5",
          "value": "4",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_space",
          "help": "5 is no room for the students.",
          "kind": "number",
          "name": "p_space",
          "label": "Rooms, 0 to 5",
          "value": "0",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_learning",
          "help": "5 is a program cannot run.",
          "kind": "number",
          "name": "p_learning",
          "label": "Learning, 0 to 5",
          "value": "0",
          "required": false
         }
        ]
       },
       {
        "id": "no",
        "args": {
         "p_id": "FN-114",
         "p_how": "Set aside"
        },
        "call": "close_facility_need",
        "done": "Set aside.",
        "label": "Set it aside",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "FN-110",
      "tone": "warn",
      "title": "Replace RTU-7 rooftop unit, 10 ton",
      "value": "$38,000",
      "detail": "Cypress Creek Elementary (demo) · Its life on file ended in 2023.",
      "status": "Found by K12 Stack",
      "actions": [
       {
        "id": "ok",
        "args": {
         "p_id": "FN-110"
        },
        "call": "save_facility_need",
        "done": "Confirmed.",
        "label": "Check it and confirm",
        "style": "primary",
        "fields": [
         {
          "arg": "p_location",
          "kind": "choice",
          "name": "p_location",
          "label": "Building",
          "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "1c0962e5-88b2-4ba8-88df-13351043088f"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a"
           },
           {
            "label": "Founders High (demo)",
            "value": "99fec84f-2cb4-4784-8138-863c17516717"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "64fcc9a9-bf61-4880-886c-83eaecac53fb"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "62748a1d-f082-4455-9524-eb3210312f08"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
           },
           {
            "label": "Technology depot (demo)",
            "value": "b527896b-c5ed-40f4-992c-8a635b64566c"
           }
          ],
          "required": true
         },
         {
          "arg": "p_title",
          "kind": "text",
          "name": "p_title",
          "label": "What it needs",
          "value": "Replace RTU-7 rooftop unit, 10 ton",
          "required": true
         },
         {
          "arg": "p_kind",
          "kind": "choice",
          "name": "p_kind",
          "label": "Kind",
          "value": "Equipment past its life",
          "options": [
           {
            "label": "Safety",
            "value": "Safety"
           },
           {
            "label": "Building condition",
            "value": "Building condition"
           },
           {
            "label": "Equipment past its life",
            "value": "Equipment past its life"
           },
           {
            "label": "Rooms and space",
            "value": "Rooms and space"
           },
           {
            "label": "Learning",
            "value": "Learning"
           },
           {
            "label": "Site",
            "value": "Site"
           },
           {
            "label": "Other",
            "value": "Other"
           }
          ],
          "required": true
         },
         {
          "arg": "p_detail",
          "kind": "long",
          "name": "p_detail",
          "label": "More about it",
          "required": false
         },
         {
          "as": "number",
          "arg": "p_cost",
          "help": "Or choose one of your unit costs below.",
          "kind": "number",
          "name": "p_cost",
          "label": "Cost today",
          "value": "38000",
          "required": false
         },
         {
          "arg": "p_unit",
          "kind": "choice",
          "name": "p_unit",
          "none": "None",
          "label": "Or a unit cost",
          "options": [
           {
            "label": "Classroom addition, $410.00 for each square foot",
            "value": "096de08c-2805-44d7-a069-ccde9d1afbef"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "b0e99897-30dd-40b5-8a66-b41970dfe62f"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "01301f30-8fd4-4240-92b8-a71f5e71863a"
           }
          ],
          "required": false
         },
         {
          "as": "number",
          "arg": "p_quantity",
          "kind": "number",
          "name": "p_quantity",
          "label": "How many units",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_safety",
          "help": "5 is someone could be hurt.",
          "kind": "number",
          "name": "p_safety",
          "label": "Safety, 0 to 5",
          "value": "0",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_condition",
          "help": "5 is failing now.",
          "kind": "number",
          "name": "p_condition",
          "label": "Condition, 0 to 5",
          "value": "4",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_space",
          "help": "5 is no room for the students.",
          "kind": "number",
          "name": "p_space",
          "label": "Rooms, 0 to 5",
          "value": "0",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_learning",
          "help": "5 is a program cannot run.",
          "kind": "number",
          "name": "p_learning",
          "label": "Learning, 0 to 5",
          "value": "0",
          "required": false
         }
        ]
       },
       {
        "id": "no",
        "args": {
         "p_id": "FN-110",
         "p_how": "Set aside"
        },
        "call": "close_facility_need",
        "done": "Set aside.",
        "label": "Set it aside",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "FN-113",
      "tone": "warn",
      "title": "Look at the condition of Cypress Creek Elementary (demo)",
      "detail": "Cypress Creek Elementary (demo) · Its condition score is 51 of 100, with 1 urgent work order open and 0 inspections failing.",
      "status": "Found by K12 Stack",
      "actions": [
       {
        "id": "ok",
        "args": {
         "p_id": "FN-113"
        },
        "call": "save_facility_need",
        "done": "Confirmed.",
        "label": "Check it and confirm",
        "style": "primary",
        "fields": [
         {
          "arg": "p_location",
          "kind": "choice",
          "name": "p_location",
          "label": "Building",
          "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "1c0962e5-88b2-4ba8-88df-13351043088f"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a"
           },
           {
            "label": "Founders High (demo)",
            "value": "99fec84f-2cb4-4784-8138-863c17516717"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "64fcc9a9-bf61-4880-886c-83eaecac53fb"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "62748a1d-f082-4455-9524-eb3210312f08"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
           },
           {
            "label": "Technology depot (demo)",
            "value": "b527896b-c5ed-40f4-992c-8a635b64566c"
           }
          ],
          "required": true
         },
         {
          "arg": "p_title",
          "kind": "text",
          "name": "p_title",
          "label": "What it needs",
          "value": "Look at the condition of Cypress Creek Elementary (demo)",
          "required": true
         },
         {
          "arg": "p_kind",
          "kind": "choice",
          "name": "p_kind",
          "label": "Kind",
          "value": "Building condition",
          "options": [
           {
            "label": "Safety",
            "value": "Safety"
           },
           {
            "label": "Building condition",
            "value": "Building condition"
           },
           {
            "label": "Equipment past its life",
            "value": "Equipment past its life"
           },
           {
            "label": "Rooms and space",
            "value": "Rooms and space"
           },
           {
            "label": "Learning",
            "value": "Learning"
           },
           {
            "label": "Site",
            "value": "Site"
           },
           {
            "label": "Other",
            "value": "Other"
           }
          ],
          "required": true
         },
         {
          "arg": "p_detail",
          "kind": "long",
          "name": "p_detail",
          "label": "More about it",
          "required": false
         },
         {
          "as": "number",
          "arg": "p_cost",
          "help": "Or choose one of your unit costs below.",
          "kind": "number",
          "name": "p_cost",
          "label": "Cost today",
          "required": false
         },
         {
          "arg": "p_unit",
          "kind": "choice",
          "name": "p_unit",
          "none": "None",
          "label": "Or a unit cost",
          "options": [
           {
            "label": "Classroom addition, $410.00 for each square foot",
            "value": "096de08c-2805-44d7-a069-ccde9d1afbef"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "b0e99897-30dd-40b5-8a66-b41970dfe62f"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "01301f30-8fd4-4240-92b8-a71f5e71863a"
           }
          ],
          "required": false
         },
         {
          "as": "number",
          "arg": "p_quantity",
          "kind": "number",
          "name": "p_quantity",
          "label": "How many units",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_safety",
          "help": "5 is someone could be hurt.",
          "kind": "number",
          "name": "p_safety",
          "label": "Safety, 0 to 5",
          "value": "0",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_condition",
          "help": "5 is failing now.",
          "kind": "number",
          "name": "p_condition",
          "label": "Condition, 0 to 5",
          "value": "4",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_space",
          "help": "5 is no room for the students.",
          "kind": "number",
          "name": "p_space",
          "label": "Rooms, 0 to 5",
          "value": "0",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_learning",
          "help": "5 is a program cannot run.",
          "kind": "number",
          "name": "p_learning",
          "label": "Learning, 0 to 5",
          "value": "0",
          "required": false
         }
        ]
       },
       {
        "id": "no",
        "args": {
         "p_id": "FN-113",
         "p_how": "Set aside"
        },
        "call": "close_facility_need",
        "done": "Set aside.",
        "label": "Set it aside",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "FN-111",
      "tone": "warn",
      "title": "Replace Water heater, 100 gal",
      "value": "$8,500",
      "detail": "Pecan Grove Elementary (demo) · Its life on file ends in 2027.",
      "status": "Found by K12 Stack",
      "actions": [
       {
        "id": "ok",
        "args": {
         "p_id": "FN-111"
        },
        "call": "save_facility_need",
        "done": "Confirmed.",
        "label": "Check it and confirm",
        "style": "primary",
        "fields": [
         {
          "arg": "p_location",
          "kind": "choice",
          "name": "p_location",
          "label": "Building",
          "value": "62748a1d-f082-4455-9524-eb3210312f08",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "1c0962e5-88b2-4ba8-88df-13351043088f"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a"
           },
           {
            "label": "Founders High (demo)",
            "value": "99fec84f-2cb4-4784-8138-863c17516717"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "64fcc9a9-bf61-4880-886c-83eaecac53fb"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "62748a1d-f082-4455-9524-eb3210312f08"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
           },
           {
            "label": "Technology depot (demo)",
            "value": "b527896b-c5ed-40f4-992c-8a635b64566c"
           }
          ],
          "required": true
         },
         {
          "arg": "p_title",
          "kind": "text",
          "name": "p_title",
          "label": "What it needs",
          "value": "Replace Water heater, 100 gal",
          "required": true
         },
         {
          "arg": "p_kind",
          "kind": "choice",
          "name": "p_kind",
          "label": "Kind",
          "value": "Equipment past its life",
          "options": [
           {
            "label": "Safety",
            "value": "Safety"
           },
           {
            "label": "Building condition",
            "value": "Building condition"
           },
           {
            "label": "Equipment past its life",
            "value": "Equipment past its life"
           },
           {
            "label": "Rooms and space",
            "value": "Rooms and space"
           },
           {
            "label": "Learning",
            "value": "Learning"
           },
           {
            "label": "Site",
            "value": "Site"
           },
           {
            "label": "Other",
            "value": "Other"
           }
          ],
          "required": true
         },
         {
          "arg": "p_detail",
          "kind": "long",
          "name": "p_detail",
          "label": "More about it",
          "required": false
         },
         {
          "as": "number",
          "arg": "p_cost",
          "help": "Or choose one of your unit costs below.",
          "kind": "number",
          "name": "p_cost",
          "label": "Cost today",
          "value": "8500",
          "required": false
         },
         {
          "arg": "p_unit",
          "kind": "choice",
          "name": "p_unit",
          "none": "None",
          "label": "Or a unit cost",
          "options": [
           {
            "label": "Classroom addition, $410.00 for each square foot",
            "value": "096de08c-2805-44d7-a069-ccde9d1afbef"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "b0e99897-30dd-40b5-8a66-b41970dfe62f"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "01301f30-8fd4-4240-92b8-a71f5e71863a"
           }
          ],
          "required": false
         },
         {
          "as": "number",
          "arg": "p_quantity",
          "kind": "number",
          "name": "p_quantity",
          "label": "How many units",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_safety",
          "help": "5 is someone could be hurt.",
          "kind": "number",
          "name": "p_safety",
          "label": "Safety, 0 to 5",
          "value": "0",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_condition",
          "help": "5 is failing now.",
          "kind": "number",
          "name": "p_condition",
          "label": "Condition, 0 to 5",
          "value": "3",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_space",
          "help": "5 is no room for the students.",
          "kind": "number",
          "name": "p_space",
          "label": "Rooms, 0 to 5",
          "value": "0",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_learning",
          "help": "5 is a program cannot run.",
          "kind": "number",
          "name": "p_learning",
          "label": "Learning, 0 to 5",
          "value": "0",
          "required": false
         }
        ]
       },
       {
        "id": "no",
        "args": {
         "p_id": "FN-111",
         "p_how": "Set aside"
        },
        "call": "close_facility_need",
        "done": "Set aside.",
        "label": "Set it aside",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "FN-116",
      "tone": "warn",
      "title": "Look at the condition of Riverbend Elementary (demo)",
      "detail": "Riverbend Elementary (demo) · Its condition score is 55 of 100, with 4 urgent work orders open and 0 inspections failing.",
      "status": "Found by K12 Stack",
      "actions": [
       {
        "id": "ok",
        "args": {
         "p_id": "FN-116"
        },
        "call": "save_facility_need",
        "done": "Confirmed.",
        "label": "Check it and confirm",
        "style": "primary",
        "fields": [
         {
          "arg": "p_location",
          "kind": "choice",
          "name": "p_location",
          "label": "Building",
          "value": "03c57036-50b7-4809-885e-6fb75251d2f3",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "1c0962e5-88b2-4ba8-88df-13351043088f"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a"
           },
           {
            "label": "Founders High (demo)",
            "value": "99fec84f-2cb4-4784-8138-863c17516717"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "64fcc9a9-bf61-4880-886c-83eaecac53fb"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "62748a1d-f082-4455-9524-eb3210312f08"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
           },
           {
            "label": "Technology depot (demo)",
            "value": "b527896b-c5ed-40f4-992c-8a635b64566c"
           }
          ],
          "required": true
         },
         {
          "arg": "p_title",
          "kind": "text",
          "name": "p_title",
          "label": "What it needs",
          "value": "Look at the condition of Riverbend Elementary (demo)",
          "required": true
         },
         {
          "arg": "p_kind",
          "kind": "choice",
          "name": "p_kind",
          "label": "Kind",
          "value": "Building condition",
          "options": [
           {
            "label": "Safety",
            "value": "Safety"
           },
           {
            "label": "Building condition",
            "value": "Building condition"
           },
           {
            "label": "Equipment past its life",
            "value": "Equipment past its life"
           },
           {
            "label": "Rooms and space",
            "value": "Rooms and space"
           },
           {
            "label": "Learning",
            "value": "Learning"
           },
           {
            "label": "Site",
            "value": "Site"
           },
           {
            "label": "Other",
            "value": "Other"
           }
          ],
          "required": true
         },
         {
          "arg": "p_detail",
          "kind": "long",
          "name": "p_detail",
          "label": "More about it",
          "required": false
         },
         {
          "as": "number",
          "arg": "p_cost",
          "help": "Or choose one of your unit costs below.",
          "kind": "number",
          "name": "p_cost",
          "label": "Cost today",
          "required": false
         },
         {
          "arg": "p_unit",
          "kind": "choice",
          "name": "p_unit",
          "none": "None",
          "label": "Or a unit cost",
          "options": [
           {
            "label": "Classroom addition, $410.00 for each square foot",
            "value": "096de08c-2805-44d7-a069-ccde9d1afbef"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "b0e99897-30dd-40b5-8a66-b41970dfe62f"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "01301f30-8fd4-4240-92b8-a71f5e71863a"
           }
          ],
          "required": false
         },
         {
          "as": "number",
          "arg": "p_quantity",
          "kind": "number",
          "name": "p_quantity",
          "label": "How many units",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_safety",
          "help": "5 is someone could be hurt.",
          "kind": "number",
          "name": "p_safety",
          "label": "Safety, 0 to 5",
          "value": "0",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_condition",
          "help": "5 is failing now.",
          "kind": "number",
          "name": "p_condition",
          "label": "Condition, 0 to 5",
          "value": "3",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_space",
          "help": "5 is no room for the students.",
          "kind": "number",
          "name": "p_space",
          "label": "Rooms, 0 to 5",
          "value": "0",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_learning",
          "help": "5 is a program cannot run.",
          "kind": "number",
          "name": "p_learning",
          "label": "Learning, 0 to 5",
          "value": "0",
          "required": false
         }
        ]
       },
       {
        "id": "no",
        "args": {
         "p_id": "FN-116",
         "p_how": "Set aside"
        },
        "call": "close_facility_need",
        "done": "Set aside.",
        "label": "Set it aside",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     }
    ],
    "empty": "Nothing is waiting.",
    "title": "Waiting to be confirmed"
   },
   {
    "rows": [
     {
      "id": "allFN-112",
      "facts": [
       [
        "Safety, condition, rooms, learning",
        "0, 3, 0, 0"
       ],
       [
        "Cost",
        "What Maintenance has on file for replacing it, 2026"
       ],
       [
        "Confirmed",
        "Demo Construction Director, Dec 23, 2026, 4:17 PM"
       ]
      ],
      "title": "Replace Gym roof, modified bitumen",
      "value": "$420,000",
      "detail": "Cypress Creek Elementary (demo) · Equipment past its life",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "FN-112"
        },
        "call": "save_facility_need",
        "done": "Saved.",
        "label": "Change it",
        "fields": [
         {
          "arg": "p_location",
          "kind": "choice",
          "name": "p_location",
          "label": "Building",
          "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "1c0962e5-88b2-4ba8-88df-13351043088f"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a"
           },
           {
            "label": "Founders High (demo)",
            "value": "99fec84f-2cb4-4784-8138-863c17516717"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "64fcc9a9-bf61-4880-886c-83eaecac53fb"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "62748a1d-f082-4455-9524-eb3210312f08"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
           },
           {
            "label": "Technology depot (demo)",
            "value": "b527896b-c5ed-40f4-992c-8a635b64566c"
           }
          ],
          "required": true
         },
         {
          "arg": "p_title",
          "kind": "text",
          "name": "p_title",
          "label": "What it needs",
          "value": "Replace Gym roof, modified bitumen",
          "required": true
         },
         {
          "arg": "p_kind",
          "kind": "choice",
          "name": "p_kind",
          "label": "Kind",
          "value": "Equipment past its life",
          "options": [
           {
            "label": "Safety",
            "value": "Safety"
           },
           {
            "label": "Building condition",
            "value": "Building condition"
           },
           {
            "label": "Equipment past its life",
            "value": "Equipment past its life"
           },
           {
            "label": "Rooms and space",
            "value": "Rooms and space"
           },
           {
            "label": "Learning",
            "value": "Learning"
           },
           {
            "label": "Site",
            "value": "Site"
           },
           {
            "label": "Other",
            "value": "Other"
           }
          ],
          "required": true
         },
         {
          "arg": "p_detail",
          "kind": "long",
          "name": "p_detail",
          "label": "More about it",
          "required": false
         },
         {
          "as": "number",
          "arg": "p_cost",
          "help": "Or choose one of your unit costs below.",
          "kind": "number",
          "name": "p_cost",
          "label": "Cost today",
          "value": "420000",
          "required": false
         },
         {
          "arg": "p_unit",
          "kind": "choice",
          "name": "p_unit",
          "none": "None",
          "label": "Or a unit cost",
          "options": [
           {
            "label": "Classroom addition, $410.00 for each square foot",
            "value": "096de08c-2805-44d7-a069-ccde9d1afbef"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "b0e99897-30dd-40b5-8a66-b41970dfe62f"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "01301f30-8fd4-4240-92b8-a71f5e71863a"
           }
          ],
          "required": false
         },
         {
          "as": "number",
          "arg": "p_quantity",
          "kind": "number",
          "name": "p_quantity",
          "label": "How many units",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_safety",
          "help": "5 is someone could be hurt.",
          "kind": "number",
          "name": "p_safety",
          "label": "Safety, 0 to 5",
          "value": "0",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_condition",
          "help": "5 is failing now.",
          "kind": "number",
          "name": "p_condition",
          "label": "Condition, 0 to 5",
          "value": "3",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_space",
          "help": "5 is no room for the students.",
          "kind": "number",
          "name": "p_space",
          "label": "Rooms, 0 to 5",
          "value": "0",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_learning",
          "help": "5 is a program cannot run.",
          "kind": "number",
          "name": "p_learning",
          "label": "Learning, 0 to 5",
          "value": "0",
          "required": false
         }
        ]
       },
       {
        "id": "done",
        "args": {
         "p_id": "FN-112",
         "p_how": "Done"
        },
        "call": "close_facility_need",
        "done": "Marked done.",
        "label": "It is done",
        "fields": [
         {
          "arg": "p_project",
          "kind": "choice",
          "name": "p_project",
          "none": "None",
          "label": "The project that did it",
          "options": [
           {
            "label": "Cypress Creek roof replacement",
            "value": "CP-DEMO3"
           },
           {
            "label": "District-wide camera upgrade",
            "value": "CP-DEMO4"
           },
           {
            "label": "Lakeview Middle classroom addition",
            "value": "CP-DEMO2"
           },
           {
            "label": "Riverbend Elementary renovation",
            "value": "CP-DEMO1"
           }
          ],
          "required": false
         },
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Note",
          "required": false
         }
        ]
       },
       {
        "id": "no",
        "args": {
         "p_id": "FN-112",
         "p_how": "Set aside"
        },
        "call": "close_facility_need",
        "done": "Set aside.",
        "label": "Set it aside",
        "style": "destructive",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "allFN-105",
      "facts": [
       [
        "More",
        "Visitors reach the hall before the office sees them."
       ],
       [
        "Safety, condition, rooms, learning",
        "5, 1, 0, 1"
       ],
       [
        "Cost",
        "An estimate entered by a person, 2026"
       ],
       [
        "Confirmed",
        "Demo Construction Director, Dec 23, 2026, 4:17 PM"
       ]
      ],
      "title": "Secure front entry (synthetic)",
      "value": "$385,000",
      "detail": "Cypress Creek Elementary (demo) · Safety",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "FN-105"
        },
        "call": "save_facility_need",
        "done": "Saved.",
        "label": "Change it",
        "fields": [
         {
          "arg": "p_location",
          "kind": "choice",
          "name": "p_location",
          "label": "Building",
          "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "1c0962e5-88b2-4ba8-88df-13351043088f"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a"
           },
           {
            "label": "Founders High (demo)",
            "value": "99fec84f-2cb4-4784-8138-863c17516717"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "64fcc9a9-bf61-4880-886c-83eaecac53fb"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "62748a1d-f082-4455-9524-eb3210312f08"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
           },
           {
            "label": "Technology depot (demo)",
            "value": "b527896b-c5ed-40f4-992c-8a635b64566c"
           }
          ],
          "required": true
         },
         {
          "arg": "p_title",
          "kind": "text",
          "name": "p_title",
          "label": "What it needs",
          "value": "Secure front entry (synthetic)",
          "required": true
         },
         {
          "arg": "p_kind",
          "kind": "choice",
          "name": "p_kind",
          "label": "Kind",
          "value": "Safety",
          "options": [
           {
            "label": "Safety",
            "value": "Safety"
           },
           {
            "label": "Building condition",
            "value": "Building condition"
           },
           {
            "label": "Equipment past its life",
            "value": "Equipment past its life"
           },
           {
            "label": "Rooms and space",
            "value": "Rooms and space"
           },
           {
            "label": "Learning",
            "value": "Learning"
           },
           {
            "label": "Site",
            "value": "Site"
           },
           {
            "label": "Other",
            "value": "Other"
           }
          ],
          "required": true
         },
         {
          "arg": "p_detail",
          "kind": "long",
          "name": "p_detail",
          "label": "More about it",
          "value": "Visitors reach the hall before the office sees them.",
          "required": false
         },
         {
          "as": "number",
          "arg": "p_cost",
          "help": "Or choose one of your unit costs below.",
          "kind": "number",
          "name": "p_cost",
          "label": "Cost today",
          "value": "385000",
          "required": false
         },
         {
          "arg": "p_unit",
          "kind": "choice",
          "name": "p_unit",
          "none": "None",
          "label": "Or a unit cost",
          "options": [
           {
            "label": "Classroom addition, $410.00 for each square foot",
            "value": "096de08c-2805-44d7-a069-ccde9d1afbef"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "b0e99897-30dd-40b5-8a66-b41970dfe62f"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "01301f30-8fd4-4240-92b8-a71f5e71863a"
           }
          ],
          "required": false
         },
         {
          "as": "number",
          "arg": "p_quantity",
          "kind": "number",
          "name": "p_quantity",
          "label": "How many units",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_safety",
          "help": "5 is someone could be hurt.",
          "kind": "number",
          "name": "p_safety",
          "label": "Safety, 0 to 5",
          "value": "5",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_condition",
          "help": "5 is failing now.",
          "kind": "number",
          "name": "p_condition",
          "label": "Condition, 0 to 5",
          "value": "1",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_space",
          "help": "5 is no room for the students.",
          "kind": "number",
          "name": "p_space",
          "label": "Rooms, 0 to 5",
          "value": "0",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_learning",
          "help": "5 is a program cannot run.",
          "kind": "number",
          "name": "p_learning",
          "label": "Learning, 0 to 5",
          "value": "1",
          "required": false
         }
        ]
       },
       {
        "id": "done",
        "args": {
         "p_id": "FN-105",
         "p_how": "Done"
        },
        "call": "close_facility_need",
        "done": "Marked done.",
        "label": "It is done",
        "fields": [
         {
          "arg": "p_project",
          "kind": "choice",
          "name": "p_project",
          "none": "None",
          "label": "The project that did it",
          "options": [
           {
            "label": "Cypress Creek roof replacement",
            "value": "CP-DEMO3"
           },
           {
            "label": "District-wide camera upgrade",
            "value": "CP-DEMO4"
           },
           {
            "label": "Lakeview Middle classroom addition",
            "value": "CP-DEMO2"
           },
           {
            "label": "Riverbend Elementary renovation",
            "value": "CP-DEMO1"
           }
          ],
          "required": false
         },
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Note",
          "required": false
         }
        ]
       },
       {
        "id": "no",
        "args": {
         "p_id": "FN-105",
         "p_how": "Set aside"
        },
        "call": "close_facility_need",
        "done": "Set aside.",
        "label": "Set it aside",
        "style": "destructive",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "allFN-100",
      "facts": [
       [
        "More",
        "Parts are no longer made for the panel."
       ],
       [
        "Safety, condition, rooms, learning",
        "5, 4, 0, 1"
       ],
       [
        "Cost",
        "212000 square foot at $5.75, from District estimate (synthetic), 2026"
       ],
       [
        "Confirmed",
        "Demo Construction Director, Dec 23, 2026, 4:17 PM"
       ]
      ],
      "title": "Replace the fire alarm in the main building (synthetic)",
      "value": "$1.22 million",
      "detail": "Founders High (demo) · Safety",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "FN-100"
        },
        "call": "save_facility_need",
        "done": "Saved.",
        "label": "Change it",
        "fields": [
         {
          "arg": "p_location",
          "kind": "choice",
          "name": "p_location",
          "label": "Building",
          "value": "99fec84f-2cb4-4784-8138-863c17516717",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "1c0962e5-88b2-4ba8-88df-13351043088f"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a"
           },
           {
            "label": "Founders High (demo)",
            "value": "99fec84f-2cb4-4784-8138-863c17516717"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "64fcc9a9-bf61-4880-886c-83eaecac53fb"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "62748a1d-f082-4455-9524-eb3210312f08"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
           },
           {
            "label": "Technology depot (demo)",
            "value": "b527896b-c5ed-40f4-992c-8a635b64566c"
           }
          ],
          "required": true
         },
         {
          "arg": "p_title",
          "kind": "text",
          "name": "p_title",
          "label": "What it needs",
          "value": "Replace the fire alarm in the main building (synthetic)",
          "required": true
         },
         {
          "arg": "p_kind",
          "kind": "choice",
          "name": "p_kind",
          "label": "Kind",
          "value": "Safety",
          "options": [
           {
            "label": "Safety",
            "value": "Safety"
           },
           {
            "label": "Building condition",
            "value": "Building condition"
           },
           {
            "label": "Equipment past its life",
            "value": "Equipment past its life"
           },
           {
            "label": "Rooms and space",
            "value": "Rooms and space"
           },
           {
            "label": "Learning",
            "value": "Learning"
           },
           {
            "label": "Site",
            "value": "Site"
           },
           {
            "label": "Other",
            "value": "Other"
           }
          ],
          "required": true
         },
         {
          "arg": "p_detail",
          "kind": "long",
          "name": "p_detail",
          "label": "More about it",
          "value": "Parts are no longer made for the panel.",
          "required": false
         },
         {
          "as": "number",
          "arg": "p_cost",
          "help": "Or choose one of your unit costs below.",
          "kind": "number",
          "name": "p_cost",
          "label": "Cost today",
          "required": false
         },
         {
          "arg": "p_unit",
          "kind": "choice",
          "name": "p_unit",
          "none": "None",
          "label": "Or a unit cost",
          "value": "b0e99897-30dd-40b5-8a66-b41970dfe62f",
          "options": [
           {
            "label": "Classroom addition, $410.00 for each square foot",
            "value": "096de08c-2805-44d7-a069-ccde9d1afbef"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "b0e99897-30dd-40b5-8a66-b41970dfe62f"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "01301f30-8fd4-4240-92b8-a71f5e71863a"
           }
          ],
          "required": false
         },
         {
          "as": "number",
          "arg": "p_quantity",
          "kind": "number",
          "name": "p_quantity",
          "label": "How many units",
          "value": "212000",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_safety",
          "help": "5 is someone could be hurt.",
          "kind": "number",
          "name": "p_safety",
          "label": "Safety, 0 to 5",
          "value": "5",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_condition",
          "help": "5 is failing now.",
          "kind": "number",
          "name": "p_condition",
          "label": "Condition, 0 to 5",
          "value": "4",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_space",
          "help": "5 is no room for the students.",
          "kind": "number",
          "name": "p_space",
          "label": "Rooms, 0 to 5",
          "value": "0",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_learning",
          "help": "5 is a program cannot run.",
          "kind": "number",
          "name": "p_learning",
          "label": "Learning, 0 to 5",
          "value": "1",
          "required": false
         }
        ]
       },
       {
        "id": "done",
        "args": {
         "p_id": "FN-100",
         "p_how": "Done"
        },
        "call": "close_facility_need",
        "done": "Marked done.",
        "label": "It is done",
        "fields": [
         {
          "arg": "p_project",
          "kind": "choice",
          "name": "p_project",
          "none": "None",
          "label": "The project that did it",
          "options": [
           {
            "label": "Cypress Creek roof replacement",
            "value": "CP-DEMO3"
           },
           {
            "label": "District-wide camera upgrade",
            "value": "CP-DEMO4"
           },
           {
            "label": "Lakeview Middle classroom addition",
            "value": "CP-DEMO2"
           },
           {
            "label": "Riverbend Elementary renovation",
            "value": "CP-DEMO1"
           }
          ],
          "required": false
         },
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Note",
          "required": false
         }
        ]
       },
       {
        "id": "no",
        "args": {
         "p_id": "FN-100",
         "p_how": "Set aside"
        },
        "call": "close_facility_need",
        "done": "Set aside.",
        "label": "Set it aside",
        "style": "destructive",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "allFN-106",
      "facts": [
       [
        "Safety, condition, rooms, learning",
        "1, 3, 0, 2"
       ],
       [
        "Cost",
        "An estimate entered by a person, 2026"
       ],
       [
        "Confirmed",
        "Demo Construction Director, Dec 23, 2026, 4:17 PM"
       ]
      ],
      "title": "Track resurfaced (synthetic)",
      "value": "$620,000",
      "detail": "Founders High (demo) · Site",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "FN-106"
        },
        "call": "save_facility_need",
        "done": "Saved.",
        "label": "Change it",
        "fields": [
         {
          "arg": "p_location",
          "kind": "choice",
          "name": "p_location",
          "label": "Building",
          "value": "99fec84f-2cb4-4784-8138-863c17516717",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "1c0962e5-88b2-4ba8-88df-13351043088f"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a"
           },
           {
            "label": "Founders High (demo)",
            "value": "99fec84f-2cb4-4784-8138-863c17516717"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "64fcc9a9-bf61-4880-886c-83eaecac53fb"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "62748a1d-f082-4455-9524-eb3210312f08"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
           },
           {
            "label": "Technology depot (demo)",
            "value": "b527896b-c5ed-40f4-992c-8a635b64566c"
           }
          ],
          "required": true
         },
         {
          "arg": "p_title",
          "kind": "text",
          "name": "p_title",
          "label": "What it needs",
          "value": "Track resurfaced (synthetic)",
          "required": true
         },
         {
          "arg": "p_kind",
          "kind": "choice",
          "name": "p_kind",
          "label": "Kind",
          "value": "Site",
          "options": [
           {
            "label": "Safety",
            "value": "Safety"
           },
           {
            "label": "Building condition",
            "value": "Building condition"
           },
           {
            "label": "Equipment past its life",
            "value": "Equipment past its life"
           },
           {
            "label": "Rooms and space",
            "value": "Rooms and space"
           },
           {
            "label": "Learning",
            "value": "Learning"
           },
           {
            "label": "Site",
            "value": "Site"
           },
           {
            "label": "Other",
            "value": "Other"
           }
          ],
          "required": true
         },
         {
          "arg": "p_detail",
          "kind": "long",
          "name": "p_detail",
          "label": "More about it",
          "required": false
         },
         {
          "as": "number",
          "arg": "p_cost",
          "help": "Or choose one of your unit costs below.",
          "kind": "number",
          "name": "p_cost",
          "label": "Cost today",
          "value": "620000",
          "required": false
         },
         {
          "arg": "p_unit",
          "kind": "choice",
          "name": "p_unit",
          "none": "None",
          "label": "Or a unit cost",
          "options": [
           {
            "label": "Classroom addition, $410.00 for each square foot",
            "value": "096de08c-2805-44d7-a069-ccde9d1afbef"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "b0e99897-30dd-40b5-8a66-b41970dfe62f"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "01301f30-8fd4-4240-92b8-a71f5e71863a"
           }
          ],
          "required": false
         },
         {
          "as": "number",
          "arg": "p_quantity",
          "kind": "number",
          "name": "p_quantity",
          "label": "How many units",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_safety",
          "help": "5 is someone could be hurt.",
          "kind": "number",
          "name": "p_safety",
          "label": "Safety, 0 to 5",
          "value": "1",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_condition",
          "help": "5 is failing now.",
          "kind": "number",
          "name": "p_condition",
          "label": "Condition, 0 to 5",
          "value": "3",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_space",
          "help": "5 is no room for the students.",
          "kind": "number",
          "name": "p_space",
          "label": "Rooms, 0 to 5",
          "value": "0",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_learning",
          "help": "5 is a program cannot run.",
          "kind": "number",
          "name": "p_learning",
          "label": "Learning, 0 to 5",
          "value": "2",
          "required": false
         }
        ]
       },
       {
        "id": "done",
        "args": {
         "p_id": "FN-106",
         "p_how": "Done"
        },
        "call": "close_facility_need",
        "done": "Marked done.",
        "label": "It is done",
        "fields": [
         {
          "arg": "p_project",
          "kind": "choice",
          "name": "p_project",
          "none": "None",
          "label": "The project that did it",
          "options": [
           {
            "label": "Cypress Creek roof replacement",
            "value": "CP-DEMO3"
           },
           {
            "label": "District-wide camera upgrade",
            "value": "CP-DEMO4"
           },
           {
            "label": "Lakeview Middle classroom addition",
            "value": "CP-DEMO2"
           },
           {
            "label": "Riverbend Elementary renovation",
            "value": "CP-DEMO1"
           }
          ],
          "required": false
         },
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Note",
          "required": false
         }
        ]
       },
       {
        "id": "no",
        "args": {
         "p_id": "FN-106",
         "p_how": "Set aside"
        },
        "call": "close_facility_need",
        "done": "Set aside.",
        "label": "Set it aside",
        "style": "destructive",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "allFN-107",
      "facts": [
       [
        "Safety, condition, rooms, learning",
        "0, 1, 1, 3"
       ],
       [
        "Cost",
        "An estimate entered by a person, 2026"
       ],
       [
        "Confirmed",
        "Demo Construction Director, Dec 23, 2026, 4:17 PM"
       ]
      ],
      "title": "Band hall sound panels (synthetic)",
      "value": "$95,000",
      "detail": "Lakeview Middle (demo) · Learning",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "FN-107"
        },
        "call": "save_facility_need",
        "done": "Saved.",
        "label": "Change it",
        "fields": [
         {
          "arg": "p_location",
          "kind": "choice",
          "name": "p_location",
          "label": "Building",
          "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "1c0962e5-88b2-4ba8-88df-13351043088f"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a"
           },
           {
            "label": "Founders High (demo)",
            "value": "99fec84f-2cb4-4784-8138-863c17516717"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "64fcc9a9-bf61-4880-886c-83eaecac53fb"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "62748a1d-f082-4455-9524-eb3210312f08"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
           },
           {
            "label": "Technology depot (demo)",
            "value": "b527896b-c5ed-40f4-992c-8a635b64566c"
           }
          ],
          "required": true
         },
         {
          "arg": "p_title",
          "kind": "text",
          "name": "p_title",
          "label": "What it needs",
          "value": "Band hall sound panels (synthetic)",
          "required": true
         },
         {
          "arg": "p_kind",
          "kind": "choice",
          "name": "p_kind",
          "label": "Kind",
          "value": "Learning",
          "options": [
           {
            "label": "Safety",
            "value": "Safety"
           },
           {
            "label": "Building condition",
            "value": "Building condition"
           },
           {
            "label": "Equipment past its life",
            "value": "Equipment past its life"
           },
           {
            "label": "Rooms and space",
            "value": "Rooms and space"
           },
           {
            "label": "Learning",
            "value": "Learning"
           },
           {
            "label": "Site",
            "value": "Site"
           },
           {
            "label": "Other",
            "value": "Other"
           }
          ],
          "required": true
         },
         {
          "arg": "p_detail",
          "kind": "long",
          "name": "p_detail",
          "label": "More about it",
          "required": false
         },
         {
          "as": "number",
          "arg": "p_cost",
          "help": "Or choose one of your unit costs below.",
          "kind": "number",
          "name": "p_cost",
          "label": "Cost today",
          "value": "95000",
          "required": false
         },
         {
          "arg": "p_unit",
          "kind": "choice",
          "name": "p_unit",
          "none": "None",
          "label": "Or a unit cost",
          "options": [
           {
            "label": "Classroom addition, $410.00 for each square foot",
            "value": "096de08c-2805-44d7-a069-ccde9d1afbef"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "b0e99897-30dd-40b5-8a66-b41970dfe62f"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "01301f30-8fd4-4240-92b8-a71f5e71863a"
           }
          ],
          "required": false
         },
         {
          "as": "number",
          "arg": "p_quantity",
          "kind": "number",
          "name": "p_quantity",
          "label": "How many units",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_safety",
          "help": "5 is someone could be hurt.",
          "kind": "number",
          "name": "p_safety",
          "label": "Safety, 0 to 5",
          "value": "0",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_condition",
          "help": "5 is failing now.",
          "kind": "number",
          "name": "p_condition",
          "label": "Condition, 0 to 5",
          "value": "1",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_space",
          "help": "5 is no room for the students.",
          "kind": "number",
          "name": "p_space",
          "label": "Rooms, 0 to 5",
          "value": "1",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_learning",
          "help": "5 is a program cannot run.",
          "kind": "number",
          "name": "p_learning",
          "label": "Learning, 0 to 5",
          "value": "3",
          "required": false
         }
        ]
       },
       {
        "id": "done",
        "args": {
         "p_id": "FN-107",
         "p_how": "Done"
        },
        "call": "close_facility_need",
        "done": "Marked done.",
        "label": "It is done",
        "fields": [
         {
          "arg": "p_project",
          "kind": "choice",
          "name": "p_project",
          "none": "None",
          "label": "The project that did it",
          "options": [
           {
            "label": "Cypress Creek roof replacement",
            "value": "CP-DEMO3"
           },
           {
            "label": "District-wide camera upgrade",
            "value": "CP-DEMO4"
           },
           {
            "label": "Lakeview Middle classroom addition",
            "value": "CP-DEMO2"
           },
           {
            "label": "Riverbend Elementary renovation",
            "value": "CP-DEMO1"
           }
          ],
          "required": false
         },
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Note",
          "required": false
         }
        ]
       },
       {
        "id": "no",
        "args": {
         "p_id": "FN-107",
         "p_how": "Set aside"
        },
        "call": "close_facility_need",
        "done": "Set aside.",
        "label": "Set it aside",
        "style": "destructive",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "allFN-109",
      "facts": [
       [
        "Safety, condition, rooms, learning",
        "0, 3, 0, 0"
       ],
       [
        "Cost",
        "What Maintenance has on file for replacing it, 2026"
       ],
       [
        "Confirmed",
        "Demo Construction Director, Dec 23, 2026, 4:17 PM"
       ]
      ],
      "title": "Replace Boiler B-1",
      "value": "$120,000",
      "detail": "Lakeview Middle (demo) · Equipment past its life",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "FN-109"
        },
        "call": "save_facility_need",
        "done": "Saved.",
        "label": "Change it",
        "fields": [
         {
          "arg": "p_location",
          "kind": "choice",
          "name": "p_location",
          "label": "Building",
          "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "1c0962e5-88b2-4ba8-88df-13351043088f"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a"
           },
           {
            "label": "Founders High (demo)",
            "value": "99fec84f-2cb4-4784-8138-863c17516717"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "64fcc9a9-bf61-4880-886c-83eaecac53fb"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "62748a1d-f082-4455-9524-eb3210312f08"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
           },
           {
            "label": "Technology depot (demo)",
            "value": "b527896b-c5ed-40f4-992c-8a635b64566c"
           }
          ],
          "required": true
         },
         {
          "arg": "p_title",
          "kind": "text",
          "name": "p_title",
          "label": "What it needs",
          "value": "Replace Boiler B-1",
          "required": true
         },
         {
          "arg": "p_kind",
          "kind": "choice",
          "name": "p_kind",
          "label": "Kind",
          "value": "Equipment past its life",
          "options": [
           {
            "label": "Safety",
            "value": "Safety"
           },
           {
            "label": "Building condition",
            "value": "Building condition"
           },
           {
            "label": "Equipment past its life",
            "value": "Equipment past its life"
           },
           {
            "label": "Rooms and space",
            "value": "Rooms and space"
           },
           {
            "label": "Learning",
            "value": "Learning"
           },
           {
            "label": "Site",
            "value": "Site"
           },
           {
            "label": "Other",
            "value": "Other"
           }
          ],
          "required": true
         },
         {
          "arg": "p_detail",
          "kind": "long",
          "name": "p_detail",
          "label": "More about it",
          "required": false
         },
         {
          "as": "number",
          "arg": "p_cost",
          "help": "Or choose one of your unit costs below.",
          "kind": "number",
          "name": "p_cost",
          "label": "Cost today",
          "value": "120000",
          "required": false
         },
         {
          "arg": "p_unit",
          "kind": "choice",
          "name": "p_unit",
          "none": "None",
          "label": "Or a unit cost",
          "options": [
           {
            "label": "Classroom addition, $410.00 for each square foot",
            "value": "096de08c-2805-44d7-a069-ccde9d1afbef"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "b0e99897-30dd-40b5-8a66-b41970dfe62f"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "01301f30-8fd4-4240-92b8-a71f5e71863a"
           }
          ],
          "required": false
         },
         {
          "as": "number",
          "arg": "p_quantity",
          "kind": "number",
          "name": "p_quantity",
          "label": "How many units",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_safety",
          "help": "5 is someone could be hurt.",
          "kind": "number",
          "name": "p_safety",
          "label": "Safety, 0 to 5",
          "value": "0",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_condition",
          "help": "5 is failing now.",
          "kind": "number",
          "name": "p_condition",
          "label": "Condition, 0 to 5",
          "value": "3",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_space",
          "help": "5 is no room for the students.",
          "kind": "number",
          "name": "p_space",
          "label": "Rooms, 0 to 5",
          "value": "0",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_learning",
          "help": "5 is a program cannot run.",
          "kind": "number",
          "name": "p_learning",
          "label": "Learning, 0 to 5",
          "value": "0",
          "required": false
         }
        ]
       },
       {
        "id": "done",
        "args": {
         "p_id": "FN-109",
         "p_how": "Done"
        },
        "call": "close_facility_need",
        "done": "Marked done.",
        "label": "It is done",
        "fields": [
         {
          "arg": "p_project",
          "kind": "choice",
          "name": "p_project",
          "none": "None",
          "label": "The project that did it",
          "options": [
           {
            "label": "Cypress Creek roof replacement",
            "value": "CP-DEMO3"
           },
           {
            "label": "District-wide camera upgrade",
            "value": "CP-DEMO4"
           },
           {
            "label": "Lakeview Middle classroom addition",
            "value": "CP-DEMO2"
           },
           {
            "label": "Riverbend Elementary renovation",
            "value": "CP-DEMO1"
           }
          ],
          "required": false
         },
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Note",
          "required": false
         }
        ]
       },
       {
        "id": "no",
        "args": {
         "p_id": "FN-109",
         "p_how": "Set aside"
        },
        "call": "close_facility_need",
        "done": "Set aside.",
        "label": "Set it aside",
        "style": "destructive",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "allFN-108",
      "facts": [
       [
        "Safety, condition, rooms, learning",
        "0, 3, 0, 0"
       ],
       [
        "Cost",
        "What Maintenance has on file for replacing it, 2026"
       ],
       [
        "Confirmed",
        "Demo Construction Director, Dec 23, 2026, 4:17 PM"
       ]
      ],
      "title": "Replace Chiller CH-1, 300 ton",
      "value": "$450,000",
      "detail": "Lakeview Middle (demo) · Equipment past its life",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "FN-108"
        },
        "call": "save_facility_need",
        "done": "Saved.",
        "label": "Change it",
        "fields": [
         {
          "arg": "p_location",
          "kind": "choice",
          "name": "p_location",
          "label": "Building",
          "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "1c0962e5-88b2-4ba8-88df-13351043088f"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a"
           },
           {
            "label": "Founders High (demo)",
            "value": "99fec84f-2cb4-4784-8138-863c17516717"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "64fcc9a9-bf61-4880-886c-83eaecac53fb"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "62748a1d-f082-4455-9524-eb3210312f08"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
           },
           {
            "label": "Technology depot (demo)",
            "value": "b527896b-c5ed-40f4-992c-8a635b64566c"
           }
          ],
          "required": true
         },
         {
          "arg": "p_title",
          "kind": "text",
          "name": "p_title",
          "label": "What it needs",
          "value": "Replace Chiller CH-1, 300 ton",
          "required": true
         },
         {
          "arg": "p_kind",
          "kind": "choice",
          "name": "p_kind",
          "label": "Kind",
          "value": "Equipment past its life",
          "options": [
           {
            "label": "Safety",
            "value": "Safety"
           },
           {
            "label": "Building condition",
            "value": "Building condition"
           },
           {
            "label": "Equipment past its life",
            "value": "Equipment past its life"
           },
           {
            "label": "Rooms and space",
            "value": "Rooms and space"
           },
           {
            "label": "Learning",
            "value": "Learning"
           },
           {
            "label": "Site",
            "value": "Site"
           },
           {
            "label": "Other",
            "value": "Other"
           }
          ],
          "required": true
         },
         {
          "arg": "p_detail",
          "kind": "long",
          "name": "p_detail",
          "label": "More about it",
          "required": false
         },
         {
          "as": "number",
          "arg": "p_cost",
          "help": "Or choose one of your unit costs below.",
          "kind": "number",
          "name": "p_cost",
          "label": "Cost today",
          "value": "450000",
          "required": false
         },
         {
          "arg": "p_unit",
          "kind": "choice",
          "name": "p_unit",
          "none": "None",
          "label": "Or a unit cost",
          "options": [
           {
            "label": "Classroom addition, $410.00 for each square foot",
            "value": "096de08c-2805-44d7-a069-ccde9d1afbef"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "b0e99897-30dd-40b5-8a66-b41970dfe62f"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "01301f30-8fd4-4240-92b8-a71f5e71863a"
           }
          ],
          "required": false
         },
         {
          "as": "number",
          "arg": "p_quantity",
          "kind": "number",
          "name": "p_quantity",
          "label": "How many units",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_safety",
          "help": "5 is someone could be hurt.",
          "kind": "number",
          "name": "p_safety",
          "label": "Safety, 0 to 5",
          "value": "0",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_condition",
          "help": "5 is failing now.",
          "kind": "number",
          "name": "p_condition",
          "label": "Condition, 0 to 5",
          "value": "3",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_space",
          "help": "5 is no room for the students.",
          "kind": "number",
          "name": "p_space",
          "label": "Rooms, 0 to 5",
          "value": "0",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_learning",
          "help": "5 is a program cannot run.",
          "kind": "number",
          "name": "p_learning",
          "label": "Learning, 0 to 5",
          "value": "0",
          "required": false
         }
        ]
       },
       {
        "id": "done",
        "args": {
         "p_id": "FN-108",
         "p_how": "Done"
        },
        "call": "close_facility_need",
        "done": "Marked done.",
        "label": "It is done",
        "fields": [
         {
          "arg": "p_project",
          "kind": "choice",
          "name": "p_project",
          "none": "None",
          "label": "The project that did it",
          "options": [
           {
            "label": "Cypress Creek roof replacement",
            "value": "CP-DEMO3"
           },
           {
            "label": "District-wide camera upgrade",
            "value": "CP-DEMO4"
           },
           {
            "label": "Lakeview Middle classroom addition",
            "value": "CP-DEMO2"
           },
           {
            "label": "Riverbend Elementary renovation",
            "value": "CP-DEMO1"
           }
          ],
          "required": false
         },
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Note",
          "required": false
         }
        ]
       },
       {
        "id": "no",
        "args": {
         "p_id": "FN-108",
         "p_how": "Set aside"
        },
        "call": "close_facility_need",
        "done": "Set aside.",
        "label": "Set it aside",
        "style": "destructive",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "allFN-103",
      "facts": [
       [
        "More",
        "Two rooms have no working gas or fume hoods."
       ],
       [
        "Safety, condition, rooms, learning",
        "1, 2, 1, 5"
       ],
       [
        "Cost",
        "An estimate entered by a person, 2026"
       ],
       [
        "Confirmed",
        "Demo Construction Director, Dec 23, 2026, 4:17 PM"
       ]
      ],
      "title": "Science rooms brought up to date (synthetic)",
      "value": "$1.45 million",
      "detail": "Lakeview Middle (demo) · Learning",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "FN-103"
        },
        "call": "save_facility_need",
        "done": "Saved.",
        "label": "Change it",
        "fields": [
         {
          "arg": "p_location",
          "kind": "choice",
          "name": "p_location",
          "label": "Building",
          "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "1c0962e5-88b2-4ba8-88df-13351043088f"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a"
           },
           {
            "label": "Founders High (demo)",
            "value": "99fec84f-2cb4-4784-8138-863c17516717"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "64fcc9a9-bf61-4880-886c-83eaecac53fb"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "62748a1d-f082-4455-9524-eb3210312f08"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
           },
           {
            "label": "Technology depot (demo)",
            "value": "b527896b-c5ed-40f4-992c-8a635b64566c"
           }
          ],
          "required": true
         },
         {
          "arg": "p_title",
          "kind": "text",
          "name": "p_title",
          "label": "What it needs",
          "value": "Science rooms brought up to date (synthetic)",
          "required": true
         },
         {
          "arg": "p_kind",
          "kind": "choice",
          "name": "p_kind",
          "label": "Kind",
          "value": "Learning",
          "options": [
           {
            "label": "Safety",
            "value": "Safety"
           },
           {
            "label": "Building condition",
            "value": "Building condition"
           },
           {
            "label": "Equipment past its life",
            "value": "Equipment past its life"
           },
           {
            "label": "Rooms and space",
            "value": "Rooms and space"
           },
           {
            "label": "Learning",
            "value": "Learning"
           },
           {
            "label": "Site",
            "value": "Site"
           },
           {
            "label": "Other",
            "value": "Other"
           }
          ],
          "required": true
         },
         {
          "arg": "p_detail",
          "kind": "long",
          "name": "p_detail",
          "label": "More about it",
          "value": "Two rooms have no working gas or fume hoods.",
          "required": false
         },
         {
          "as": "number",
          "arg": "p_cost",
          "help": "Or choose one of your unit costs below.",
          "kind": "number",
          "name": "p_cost",
          "label": "Cost today",
          "value": "1450000",
          "required": false
         },
         {
          "arg": "p_unit",
          "kind": "choice",
          "name": "p_unit",
          "none": "None",
          "label": "Or a unit cost",
          "options": [
           {
            "label": "Classroom addition, $410.00 for each square foot",
            "value": "096de08c-2805-44d7-a069-ccde9d1afbef"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "b0e99897-30dd-40b5-8a66-b41970dfe62f"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "01301f30-8fd4-4240-92b8-a71f5e71863a"
           }
          ],
          "required": false
         },
         {
          "as": "number",
          "arg": "p_quantity",
          "kind": "number",
          "name": "p_quantity",
          "label": "How many units",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_safety",
          "help": "5 is someone could be hurt.",
          "kind": "number",
          "name": "p_safety",
          "label": "Safety, 0 to 5",
          "value": "1",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_condition",
          "help": "5 is failing now.",
          "kind": "number",
          "name": "p_condition",
          "label": "Condition, 0 to 5",
          "value": "2",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_space",
          "help": "5 is no room for the students.",
          "kind": "number",
          "name": "p_space",
          "label": "Rooms, 0 to 5",
          "value": "1",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_learning",
          "help": "5 is a program cannot run.",
          "kind": "number",
          "name": "p_learning",
          "label": "Learning, 0 to 5",
          "value": "5",
          "required": false
         }
        ]
       },
       {
        "id": "done",
        "args": {
         "p_id": "FN-103",
         "p_how": "Done"
        },
        "call": "close_facility_need",
        "done": "Marked done.",
        "label": "It is done",
        "fields": [
         {
          "arg": "p_project",
          "kind": "choice",
          "name": "p_project",
          "none": "None",
          "label": "The project that did it",
          "options": [
           {
            "label": "Cypress Creek roof replacement",
            "value": "CP-DEMO3"
           },
           {
            "label": "District-wide camera upgrade",
            "value": "CP-DEMO4"
           },
           {
            "label": "Lakeview Middle classroom addition",
            "value": "CP-DEMO2"
           },
           {
            "label": "Riverbend Elementary renovation",
            "value": "CP-DEMO1"
           }
          ],
          "required": false
         },
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Note",
          "required": false
         }
        ]
       },
       {
        "id": "no",
        "args": {
         "p_id": "FN-103",
         "p_how": "Set aside"
        },
        "call": "close_facility_need",
        "done": "Set aside.",
        "label": "Set it aside",
        "style": "destructive",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "allFN-101",
      "facts": [
       [
        "More",
        "It leaks in three places after a hard rain."
       ],
       [
        "Safety, condition, rooms, learning",
        "2, 5, 0, 2"
       ],
       [
        "Cost",
        "48000 square foot at $24.50, from Bid opened for Cypress Creek (synthetic), 2025"
       ],
       [
        "Confirmed",
        "Demo Construction Director, Dec 23, 2026, 4:17 PM"
       ]
      ],
      "title": "Roof over the gym and cafeteria (synthetic)",
      "value": "$1.18 million",
      "detail": "Oak Park Middle (demo) · Building condition",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "FN-101"
        },
        "call": "save_facility_need",
        "done": "Saved.",
        "label": "Change it",
        "fields": [
         {
          "arg": "p_location",
          "kind": "choice",
          "name": "p_location",
          "label": "Building",
          "value": "64fcc9a9-bf61-4880-886c-83eaecac53fb",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "1c0962e5-88b2-4ba8-88df-13351043088f"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a"
           },
           {
            "label": "Founders High (demo)",
            "value": "99fec84f-2cb4-4784-8138-863c17516717"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "64fcc9a9-bf61-4880-886c-83eaecac53fb"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "62748a1d-f082-4455-9524-eb3210312f08"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
           },
           {
            "label": "Technology depot (demo)",
            "value": "b527896b-c5ed-40f4-992c-8a635b64566c"
           }
          ],
          "required": true
         },
         {
          "arg": "p_title",
          "kind": "text",
          "name": "p_title",
          "label": "What it needs",
          "value": "Roof over the gym and cafeteria (synthetic)",
          "required": true
         },
         {
          "arg": "p_kind",
          "kind": "choice",
          "name": "p_kind",
          "label": "Kind",
          "value": "Building condition",
          "options": [
           {
            "label": "Safety",
            "value": "Safety"
           },
           {
            "label": "Building condition",
            "value": "Building condition"
           },
           {
            "label": "Equipment past its life",
            "value": "Equipment past its life"
           },
           {
            "label": "Rooms and space",
            "value": "Rooms and space"
           },
           {
            "label": "Learning",
            "value": "Learning"
           },
           {
            "label": "Site",
            "value": "Site"
           },
           {
            "label": "Other",
            "value": "Other"
           }
          ],
          "required": true
         },
         {
          "arg": "p_detail",
          "kind": "long",
          "name": "p_detail",
          "label": "More about it",
          "value": "It leaks in three places after a hard rain.",
          "required": false
         },
         {
          "as": "number",
          "arg": "p_cost",
          "help": "Or choose one of your unit costs below.",
          "kind": "number",
          "name": "p_cost",
          "label": "Cost today",
          "required": false
         },
         {
          "arg": "p_unit",
          "kind": "choice",
          "name": "p_unit",
          "none": "None",
          "label": "Or a unit cost",
          "value": "01301f30-8fd4-4240-92b8-a71f5e71863a",
          "options": [
           {
            "label": "Classroom addition, $410.00 for each square foot",
            "value": "096de08c-2805-44d7-a069-ccde9d1afbef"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "b0e99897-30dd-40b5-8a66-b41970dfe62f"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "01301f30-8fd4-4240-92b8-a71f5e71863a"
           }
          ],
          "required": false
         },
         {
          "as": "number",
          "arg": "p_quantity",
          "kind": "number",
          "name": "p_quantity",
          "label": "How many units",
          "value": "48000",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_safety",
          "help": "5 is someone could be hurt.",
          "kind": "number",
          "name": "p_safety",
          "label": "Safety, 0 to 5",
          "value": "2",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_condition",
          "help": "5 is failing now.",
          "kind": "number",
          "name": "p_condition",
          "label": "Condition, 0 to 5",
          "value": "5",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_space",
          "help": "5 is no room for the students.",
          "kind": "number",
          "name": "p_space",
          "label": "Rooms, 0 to 5",
          "value": "0",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_learning",
          "help": "5 is a program cannot run.",
          "kind": "number",
          "name": "p_learning",
          "label": "Learning, 0 to 5",
          "value": "2",
          "required": false
         }
        ]
       },
       {
        "id": "done",
        "args": {
         "p_id": "FN-101",
         "p_how": "Done"
        },
        "call": "close_facility_need",
        "done": "Marked done.",
        "label": "It is done",
        "fields": [
         {
          "arg": "p_project",
          "kind": "choice",
          "name": "p_project",
          "none": "None",
          "label": "The project that did it",
          "options": [
           {
            "label": "Cypress Creek roof replacement",
            "value": "CP-DEMO3"
           },
           {
            "label": "District-wide camera upgrade",
            "value": "CP-DEMO4"
           },
           {
            "label": "Lakeview Middle classroom addition",
            "value": "CP-DEMO2"
           },
           {
            "label": "Riverbend Elementary renovation",
            "value": "CP-DEMO1"
           }
          ],
          "required": false
         },
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Note",
          "required": false
         }
        ]
       },
       {
        "id": "no",
        "args": {
         "p_id": "FN-101",
         "p_how": "Set aside"
        },
        "call": "close_facility_need",
        "done": "Set aside.",
        "label": "Set it aside",
        "style": "destructive",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "allFN-102",
      "facts": [
       [
        "More",
        "Twelve classes meet in portables."
       ],
       [
        "Safety, condition, rooms, learning",
        "2, 1, 5, 4"
       ],
       [
        "Cost",
        "8400 square foot at $410.00, from Architect's estimate for Lakeview (synthetic), 2026"
       ],
       [
        "Confirmed",
        "Demo Construction Director, Dec 23, 2026, 4:17 PM"
       ]
      ],
      "title": "Six classrooms to take the place of portables (synthetic)",
      "value": "$3.44 million",
      "detail": "Pecan Grove Elementary (demo) · Rooms and space",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "FN-102"
        },
        "call": "save_facility_need",
        "done": "Saved.",
        "label": "Change it",
        "fields": [
         {
          "arg": "p_location",
          "kind": "choice",
          "name": "p_location",
          "label": "Building",
          "value": "62748a1d-f082-4455-9524-eb3210312f08",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "1c0962e5-88b2-4ba8-88df-13351043088f"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a"
           },
           {
            "label": "Founders High (demo)",
            "value": "99fec84f-2cb4-4784-8138-863c17516717"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "64fcc9a9-bf61-4880-886c-83eaecac53fb"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "62748a1d-f082-4455-9524-eb3210312f08"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
           },
           {
            "label": "Technology depot (demo)",
            "value": "b527896b-c5ed-40f4-992c-8a635b64566c"
           }
          ],
          "required": true
         },
         {
          "arg": "p_title",
          "kind": "text",
          "name": "p_title",
          "label": "What it needs",
          "value": "Six classrooms to take the place of portables (synthetic)",
          "required": true
         },
         {
          "arg": "p_kind",
          "kind": "choice",
          "name": "p_kind",
          "label": "Kind",
          "value": "Rooms and space",
          "options": [
           {
            "label": "Safety",
            "value": "Safety"
           },
           {
            "label": "Building condition",
            "value": "Building condition"
           },
           {
            "label": "Equipment past its life",
            "value": "Equipment past its life"
           },
           {
            "label": "Rooms and space",
            "value": "Rooms and space"
           },
           {
            "label": "Learning",
            "value": "Learning"
           },
           {
            "label": "Site",
            "value": "Site"
           },
           {
            "label": "Other",
            "value": "Other"
           }
          ],
          "required": true
         },
         {
          "arg": "p_detail",
          "kind": "long",
          "name": "p_detail",
          "label": "More about it",
          "value": "Twelve classes meet in portables.",
          "required": false
         },
         {
          "as": "number",
          "arg": "p_cost",
          "help": "Or choose one of your unit costs below.",
          "kind": "number",
          "name": "p_cost",
          "label": "Cost today",
          "required": false
         },
         {
          "arg": "p_unit",
          "kind": "choice",
          "name": "p_unit",
          "none": "None",
          "label": "Or a unit cost",
          "value": "096de08c-2805-44d7-a069-ccde9d1afbef",
          "options": [
           {
            "label": "Classroom addition, $410.00 for each square foot",
            "value": "096de08c-2805-44d7-a069-ccde9d1afbef"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "b0e99897-30dd-40b5-8a66-b41970dfe62f"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "01301f30-8fd4-4240-92b8-a71f5e71863a"
           }
          ],
          "required": false
         },
         {
          "as": "number",
          "arg": "p_quantity",
          "kind": "number",
          "name": "p_quantity",
          "label": "How many units",
          "value": "8400",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_safety",
          "help": "5 is someone could be hurt.",
          "kind": "number",
          "name": "p_safety",
          "label": "Safety, 0 to 5",
          "value": "2",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_condition",
          "help": "5 is failing now.",
          "kind": "number",
          "name": "p_condition",
          "label": "Condition, 0 to 5",
          "value": "1",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_space",
          "help": "5 is no room for the students.",
          "kind": "number",
          "name": "p_space",
          "label": "Rooms, 0 to 5",
          "value": "5",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_learning",
          "help": "5 is a program cannot run.",
          "kind": "number",
          "name": "p_learning",
          "label": "Learning, 0 to 5",
          "value": "4",
          "required": false
         }
        ]
       },
       {
        "id": "done",
        "args": {
         "p_id": "FN-102",
         "p_how": "Done"
        },
        "call": "close_facility_need",
        "done": "Marked done.",
        "label": "It is done",
        "fields": [
         {
          "arg": "p_project",
          "kind": "choice",
          "name": "p_project",
          "none": "None",
          "label": "The project that did it",
          "options": [
           {
            "label": "Cypress Creek roof replacement",
            "value": "CP-DEMO3"
           },
           {
            "label": "District-wide camera upgrade",
            "value": "CP-DEMO4"
           },
           {
            "label": "Lakeview Middle classroom addition",
            "value": "CP-DEMO2"
           },
           {
            "label": "Riverbend Elementary renovation",
            "value": "CP-DEMO1"
           }
          ],
          "required": false
         },
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Note",
          "required": false
         }
        ]
       },
       {
        "id": "no",
        "args": {
         "p_id": "FN-102",
         "p_how": "Set aside"
        },
        "call": "close_facility_need",
        "done": "Set aside.",
        "label": "Set it aside",
        "style": "destructive",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "allFN-104",
      "facts": [
       [
        "More",
        "Buses and cars share one drive at arrival."
       ],
       [
        "Safety, condition, rooms, learning",
        "4, 1, 0, 0"
       ],
       [
        "Cost",
        "An estimate entered by a person, 2026"
       ],
       [
        "Confirmed",
        "Demo Construction Director, Dec 23, 2026, 4:17 PM"
       ]
      ],
      "title": "Bus and parent drives kept apart (synthetic)",
      "value": "$890,000",
      "detail": "Riverbend Elementary (demo) · Site",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "FN-104"
        },
        "call": "save_facility_need",
        "done": "Saved.",
        "label": "Change it",
        "fields": [
         {
          "arg": "p_location",
          "kind": "choice",
          "name": "p_location",
          "label": "Building",
          "value": "03c57036-50b7-4809-885e-6fb75251d2f3",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "1c0962e5-88b2-4ba8-88df-13351043088f"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a"
           },
           {
            "label": "Founders High (demo)",
            "value": "99fec84f-2cb4-4784-8138-863c17516717"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "64fcc9a9-bf61-4880-886c-83eaecac53fb"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "62748a1d-f082-4455-9524-eb3210312f08"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
           },
           {
            "label": "Technology depot (demo)",
            "value": "b527896b-c5ed-40f4-992c-8a635b64566c"
           }
          ],
          "required": true
         },
         {
          "arg": "p_title",
          "kind": "text",
          "name": "p_title",
          "label": "What it needs",
          "value": "Bus and parent drives kept apart (synthetic)",
          "required": true
         },
         {
          "arg": "p_kind",
          "kind": "choice",
          "name": "p_kind",
          "label": "Kind",
          "value": "Site",
          "options": [
           {
            "label": "Safety",
            "value": "Safety"
           },
           {
            "label": "Building condition",
            "value": "Building condition"
           },
           {
            "label": "Equipment past its life",
            "value": "Equipment past its life"
           },
           {
            "label": "Rooms and space",
            "value": "Rooms and space"
           },
           {
            "label": "Learning",
            "value": "Learning"
           },
           {
            "label": "Site",
            "value": "Site"
           },
           {
            "label": "Other",
            "value": "Other"
           }
          ],
          "required": true
         },
         {
          "arg": "p_detail",
          "kind": "long",
          "name": "p_detail",
          "label": "More about it",
          "value": "Buses and cars share one drive at arrival.",
          "required": false
         },
         {
          "as": "number",
          "arg": "p_cost",
          "help": "Or choose one of your unit costs below.",
          "kind": "number",
          "name": "p_cost",
          "label": "Cost today",
          "value": "890000",
          "required": false
         },
         {
          "arg": "p_unit",
          "kind": "choice",
          "name": "p_unit",
          "none": "None",
          "label": "Or a unit cost",
          "options": [
           {
            "label": "Classroom addition, $410.00 for each square foot",
            "value": "096de08c-2805-44d7-a069-ccde9d1afbef"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "b0e99897-30dd-40b5-8a66-b41970dfe62f"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "01301f30-8fd4-4240-92b8-a71f5e71863a"
           }
          ],
          "required": false
         },
         {
          "as": "number",
          "arg": "p_quantity",
          "kind": "number",
          "name": "p_quantity",
          "label": "How many units",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_safety",
          "help": "5 is someone could be hurt.",
          "kind": "number",
          "name": "p_safety",
          "label": "Safety, 0 to 5",
          "value": "4",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_condition",
          "help": "5 is failing now.",
          "kind": "number",
          "name": "p_condition",
          "label": "Condition, 0 to 5",
          "value": "1",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_space",
          "help": "5 is no room for the students.",
          "kind": "number",
          "name": "p_space",
          "label": "Rooms, 0 to 5",
          "value": "0",
          "required": false
         },
         {
          "as": "int",
          "arg": "p_learning",
          "help": "5 is a program cannot run.",
          "kind": "number",
          "name": "p_learning",
          "label": "Learning, 0 to 5",
          "value": "0",
          "required": false
         }
        ]
       },
       {
        "id": "done",
        "args": {
         "p_id": "FN-104",
         "p_how": "Done"
        },
        "call": "close_facility_need",
        "done": "Marked done.",
        "label": "It is done",
        "fields": [
         {
          "arg": "p_project",
          "kind": "choice",
          "name": "p_project",
          "none": "None",
          "label": "The project that did it",
          "options": [
           {
            "label": "Cypress Creek roof replacement",
            "value": "CP-DEMO3"
           },
           {
            "label": "District-wide camera upgrade",
            "value": "CP-DEMO4"
           },
           {
            "label": "Lakeview Middle classroom addition",
            "value": "CP-DEMO2"
           },
           {
            "label": "Riverbend Elementary renovation",
            "value": "CP-DEMO1"
           }
          ],
          "required": false
         },
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Note",
          "required": false
         }
        ]
       },
       {
        "id": "no",
        "args": {
         "p_id": "FN-104",
         "p_how": "Set aside"
        },
        "call": "close_facility_need",
        "done": "Set aside.",
        "label": "Set it aside",
        "style": "destructive",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     }
    ],
    "empty": "No needs are confirmed yet.",
    "title": "Every confirmed need"
   },
   {
    "rows": [
     {
      "id": "096de08c-2805-44d7-a069-ccde9d1afbef",
      "title": "Classroom addition",
      "value": "$410.00",
      "detail": "For each square foot, 2026, Architect's estimate for Lakeview (synthetic)"
     },
     {
      "id": "b0e99897-30dd-40b5-8a66-b41970dfe62f",
      "title": "Fire alarm replacement",
      "value": "$5.75",
      "detail": "For each square foot, 2026, District estimate (synthetic)"
     },
     {
      "id": "01301f30-8fd4-4240-92b8-a71f5e71863a",
      "title": "Roof replacement",
      "value": "$24.50",
      "detail": "For each square foot, 2025, Bid opened for Cypress Creek (synthetic)"
     }
    ],
    "empty": "None yet. Add one, or load them from Import.",
    "title": "Your unit costs"
   }
  ]
 },
 "projects/Closeout": {
  "ref": "CP-DEMO4",
  "pick": {
   "ref": "CP-DEMO4",
   "label": "Project",
   "options": [
    {
     "label": "Cypress Creek roof replacement",
     "value": "CP-DEMO3"
    },
    {
     "label": "District-wide camera upgrade",
     "value": "CP-DEMO4"
    },
    {
     "label": "Lakeview Middle classroom addition",
     "value": "CP-DEMO2"
    },
    {
     "label": "Riverbend Elementary renovation",
     "value": "CP-DEMO1"
    }
   ]
  },
  "intro": "District-wide camera upgrade: closeout, done Dec 3, 2026. What the building still owes the district.",
  "stack": "projects",
  "tiles": [
   {
    "label": "Accepted",
    "value": "4 of 11"
   },
   {
    "tone": "warn",
    "label": "Still waiting",
    "value": "6"
   },
   {
    "tone": "warn",
    "label": "To hand to Maintenance",
    "value": "3",
    "detail": "Pieces of equipment"
   }
  ],
  "screen": "Closeout",
  "actions": [
   {
    "id": "add",
    "args": {
     "p_project": "CP-DEMO4"
    },
    "call": "save_closeout_item",
    "done": "Added.",
    "label": "Add to the list",
    "fields": [
     {
      "arg": "p_title",
      "kind": "text",
      "name": "p_title",
      "label": "What is owed",
      "required": true
     },
     {
      "arg": "p_kind",
      "kind": "choice",
      "name": "p_kind",
      "label": "Kind",
      "value": "Papers",
      "options": [
       {
        "label": "Papers",
        "value": "Papers"
       },
       {
        "label": "Drawings",
        "value": "Drawings"
       },
       {
        "label": "Warranty",
        "value": "Warranty"
       },
       {
        "label": "Training",
        "value": "Training"
       },
       {
        "label": "Inspection",
        "value": "Inspection"
       },
       {
        "label": "Equipment",
        "value": "Equipment"
       },
       {
        "label": "Payment",
        "value": "Payment"
       },
       {
        "label": "Other",
        "value": "Other"
       }
      ],
      "required": true
     },
     {
      "arg": "p_due_on",
      "kind": "date",
      "name": "p_due_on",
      "label": "Due",
      "required": false
     },
     {
      "arg": "p_cc",
      "kind": "choice",
      "name": "p_cc",
      "none": "The district",
      "label": "Who owes it",
      "options": [],
      "required": false
     }
    ]
   },
   {
    "id": "equip",
    "args": {
     "p_project": "CP-DEMO4"
    },
    "call": "save_handover_equipment",
    "done": "Listed.",
    "label": "List a piece of equipment",
    "fields": [
     {
      "arg": "p_tag",
      "help": "The number on the equipment.",
      "kind": "text",
      "name": "p_tag",
      "label": "Tag",
      "required": true
     },
     {
      "arg": "p_name",
      "kind": "text",
      "name": "p_name",
      "label": "What it is",
      "required": true
     },
     {
      "arg": "p_location",
      "kind": "choice",
      "name": "p_location",
      "none": "The project's building",
      "label": "Building",
      "value": "99fec84f-2cb4-4784-8138-863c17516717",
      "options": [
       {
        "label": "Central warehouse (demo)",
        "value": "1c0962e5-88b2-4ba8-88df-13351043088f"
       },
       {
        "label": "Cypress Creek Elementary (demo)",
        "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a"
       },
       {
        "label": "Founders High (demo)",
        "value": "99fec84f-2cb4-4784-8138-863c17516717"
       },
       {
        "label": "Lakeview Middle (demo)",
        "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3"
       },
       {
        "label": "Oak Park Middle (demo)",
        "value": "64fcc9a9-bf61-4880-886c-83eaecac53fb"
       },
       {
        "label": "Pecan Grove Elementary (demo)",
        "value": "62748a1d-f082-4455-9524-eb3210312f08"
       },
       {
        "label": "Riverbend Elementary (demo)",
        "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
       },
       {
        "label": "Technology depot (demo)",
        "value": "b527896b-c5ed-40f4-992c-8a635b64566c"
       }
      ],
      "required": false
     },
     {
      "arg": "p_category",
      "help": "Like HVAC or Electrical.",
      "kind": "text",
      "name": "p_category",
      "label": "Kind",
      "required": false
     },
     {
      "arg": "p_make",
      "kind": "text",
      "name": "p_make",
      "label": "Maker",
      "required": false
     },
     {
      "arg": "p_model",
      "kind": "text",
      "name": "p_model",
      "label": "Model",
      "required": false
     },
     {
      "arg": "p_serial",
      "kind": "text",
      "name": "p_serial",
      "label": "Serial number",
      "required": false
     },
     {
      "arg": "p_installed_on",
      "kind": "date",
      "name": "p_installed_on",
      "label": "Went in on",
      "required": false
     },
     {
      "as": "int",
      "arg": "p_life_years",
      "kind": "number",
      "name": "p_life_years",
      "label": "Should last, in years",
      "required": false
     },
     {
      "as": "number",
      "arg": "p_cost",
      "kind": "number",
      "name": "p_cost",
      "label": "Cost",
      "required": false
     },
     {
      "as": "int",
      "arg": "p_pm_every_days",
      "kind": "number",
      "name": "p_pm_every_days",
      "label": "Preventive work every, in days",
      "required": false
     },
     {
      "arg": "p_warranty_ends",
      "kind": "date",
      "name": "p_warranty_ends",
      "label": "Warranty ends",
      "required": false
     }
    ]
   },
   {
    "id": "hand",
    "args": {
     "p_project": "CP-DEMO4"
    },
    "call": "hand_over_equipment",
    "done": "{say}",
    "label": "Hand the equipment to Maintenance",
    "fields": [],
    "confirm": "Hand 3 pieces to Maintenance, with the preventive work listed? After this, Maintenance keeps the records."
   }
  ],
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "6a004325-bd18-47c0-9cef-7db6f3db7f89",
      "body": "Every piece Maintenance will look after. Load it on this screen.",
      "tone": "warn",
      "facts": [],
      "title": "Equipment list for Maintenance",
      "detail": "Equipment · The district · Due Jan 2, 2027",
      "status": "Waiting",
      "actions": [
       {
        "id": "ok",
        "args": {
         "p_id": "6a004325-bd18-47c0-9cef-7db6f3db7f89",
         "p_how": "Accepted"
        },
        "call": "decide_closeout_item",
        "done": "Accepted.",
        "label": "Accept it",
        "style": "primary",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Note",
          "required": false
         }
        ]
       },
       {
        "id": "file",
        "args": {
         "p_ref": "6a004325-bd18-47c0-9cef-7db6f3db7f89",
         "p_about": "closeout"
        },
        "call": "add_project_file",
        "done": "Added.",
        "kind": "attach",
        "label": "Attach a file",
        "fields": [
         {
          "arg": "p_caption",
          "kind": "text",
          "name": "p_caption",
          "label": "What it is",
          "required": false
         }
        ],
        "document_kind": "closeout"
       },
       {
        "id": "skip",
        "args": {
         "p_id": "6a004325-bd18-47c0-9cef-7db6f3db7f89",
         "p_how": "Not needed"
        },
        "call": "decide_closeout_item",
        "done": "Marked.",
        "label": "Not needed",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "dbc7e7c6-66ce-4a1e-b899-9d110c54cbf9",
      "body": "From the city or county.",
      "tone": "warn",
      "facts": [],
      "title": "Certificate of occupancy or final inspection",
      "detail": "Inspection · The district · Due Jan 2, 2027",
      "status": "Waiting",
      "actions": [
       {
        "id": "ok",
        "args": {
         "p_id": "dbc7e7c6-66ce-4a1e-b899-9d110c54cbf9",
         "p_how": "Accepted"
        },
        "call": "decide_closeout_item",
        "done": "Accepted.",
        "label": "Accept it",
        "style": "primary",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Note",
          "required": false
         }
        ]
       },
       {
        "id": "file",
        "args": {
         "p_ref": "dbc7e7c6-66ce-4a1e-b899-9d110c54cbf9",
         "p_about": "closeout"
        },
        "call": "add_project_file",
        "done": "Added.",
        "kind": "attach",
        "label": "Attach a file",
        "fields": [
         {
          "arg": "p_caption",
          "kind": "text",
          "name": "p_caption",
          "label": "What it is",
          "required": false
         }
        ],
        "document_kind": "closeout"
       },
       {
        "id": "skip",
        "args": {
         "p_id": "dbc7e7c6-66ce-4a1e-b899-9d110c54cbf9",
         "p_how": "Not needed"
        },
        "call": "decide_closeout_item",
        "done": "Marked.",
        "label": "Not needed",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "ba1ceaba-7426-48b7-9fc7-feb371d81b56",
      "body": "What the contract asks the contractor to leave.",
      "tone": "warn",
      "facts": [],
      "title": "Spare parts and extra materials",
      "detail": "Papers · The district · Due Jan 2, 2027",
      "status": "Waiting",
      "actions": [
       {
        "id": "ok",
        "args": {
         "p_id": "ba1ceaba-7426-48b7-9fc7-feb371d81b56",
         "p_how": "Accepted"
        },
        "call": "decide_closeout_item",
        "done": "Accepted.",
        "label": "Accept it",
        "style": "primary",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Note",
          "required": false
         }
        ]
       },
       {
        "id": "file",
        "args": {
         "p_ref": "ba1ceaba-7426-48b7-9fc7-feb371d81b56",
         "p_about": "closeout"
        },
        "call": "add_project_file",
        "done": "Added.",
        "kind": "attach",
        "label": "Attach a file",
        "fields": [
         {
          "arg": "p_caption",
          "kind": "text",
          "name": "p_caption",
          "label": "What it is",
          "required": false
         }
        ],
        "document_kind": "closeout"
       },
       {
        "id": "skip",
        "args": {
         "p_id": "ba1ceaba-7426-48b7-9fc7-feb371d81b56",
         "p_how": "Not needed"
        },
        "call": "decide_closeout_item",
        "done": "Marked.",
        "label": "Not needed",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "c7723ba6-7b65-4b06-92e7-00e6c520d055",
      "body": "From every subcontractor and supplier.",
      "tone": "warn",
      "facts": [],
      "title": "Subcontractors' lien releases",
      "detail": "Payment · The district · Due Jan 2, 2027",
      "status": "Waiting",
      "actions": [
       {
        "id": "ok",
        "args": {
         "p_id": "c7723ba6-7b65-4b06-92e7-00e6c520d055",
         "p_how": "Accepted"
        },
        "call": "decide_closeout_item",
        "done": "Accepted.",
        "label": "Accept it",
        "style": "primary",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Note",
          "required": false
         }
        ]
       },
       {
        "id": "file",
        "args": {
         "p_ref": "c7723ba6-7b65-4b06-92e7-00e6c520d055",
         "p_about": "closeout"
        },
        "call": "add_project_file",
        "done": "Added.",
        "kind": "attach",
        "label": "Attach a file",
        "fields": [
         {
          "arg": "p_caption",
          "kind": "text",
          "name": "p_caption",
          "label": "What it is",
          "required": false
         }
        ],
        "document_kind": "closeout"
       },
       {
        "id": "skip",
        "args": {
         "p_id": "c7723ba6-7b65-4b06-92e7-00e6c520d055",
         "p_how": "Not needed"
        },
        "call": "decide_closeout_item",
        "done": "Marked.",
        "label": "Not needed",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "b32bfedc-7516-4af3-a238-cfb50c01e612",
      "body": "Before retainage is let go.",
      "tone": "warn",
      "facts": [],
      "title": "The surety's consent to final payment",
      "detail": "Payment · The district · Due Jan 2, 2027",
      "status": "Waiting",
      "actions": [
       {
        "id": "ok",
        "args": {
         "p_id": "b32bfedc-7516-4af3-a238-cfb50c01e612",
         "p_how": "Accepted"
        },
        "call": "decide_closeout_item",
        "done": "Accepted.",
        "label": "Accept it",
        "style": "primary",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Note",
          "required": false
         }
        ]
       },
       {
        "id": "file",
        "args": {
         "p_ref": "b32bfedc-7516-4af3-a238-cfb50c01e612",
         "p_about": "closeout"
        },
        "call": "add_project_file",
        "done": "Added.",
        "kind": "attach",
        "label": "Attach a file",
        "fields": [
         {
          "arg": "p_caption",
          "kind": "text",
          "name": "p_caption",
          "label": "What it is",
          "required": false
         }
        ],
        "document_kind": "closeout"
       },
       {
        "id": "skip",
        "args": {
         "p_id": "b32bfedc-7516-4af3-a238-cfb50c01e612",
         "p_how": "Not needed"
        },
        "call": "decide_closeout_item",
        "done": "Marked.",
        "label": "Not needed",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "1f74d286-de2b-4ea1-b711-c59c51d0d00f",
      "body": "From each maker.",
      "tone": "warn",
      "facts": [],
      "title": "Equipment warranties",
      "detail": "Warranty · The district · Due Jan 2, 2027",
      "status": "Waiting",
      "actions": [
       {
        "id": "ok",
        "args": {
         "p_id": "1f74d286-de2b-4ea1-b711-c59c51d0d00f",
         "p_how": "Accepted"
        },
        "call": "decide_closeout_item",
        "done": "Accepted.",
        "label": "Accept it",
        "style": "primary",
        "fields": [
         {
          "arg": "p_starts",
          "kind": "date",
          "name": "p_starts",
          "label": "Starts",
          "required": true
         },
         {
          "arg": "p_ends",
          "kind": "date",
          "name": "p_ends",
          "label": "Ends",
          "required": true
         },
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Note",
          "required": false
         }
        ]
       },
       {
        "id": "file",
        "args": {
         "p_ref": "1f74d286-de2b-4ea1-b711-c59c51d0d00f",
         "p_about": "closeout"
        },
        "call": "add_project_file",
        "done": "Added.",
        "kind": "attach",
        "label": "Attach a file",
        "fields": [
         {
          "arg": "p_caption",
          "kind": "text",
          "name": "p_caption",
          "label": "What it is",
          "required": false
         }
        ],
        "document_kind": "closeout"
       },
       {
        "id": "skip",
        "args": {
         "p_id": "1f74d286-de2b-4ea1-b711-c59c51d0d00f",
         "p_how": "Not needed"
        },
        "call": "decide_closeout_item",
        "done": "Marked.",
        "label": "Not needed",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     }
    ],
    "empty": "Nothing is waiting.",
    "title": "Waiting"
   },
   {
    "rows": [
     {
      "id": "26164e51-4999-4dc0-8c4a-3df1986ee377",
      "body": "One set for each system.",
      "tone": "warn",
      "facts": [
       [
        "Decided by",
        "Demo Project Manager"
       ]
      ],
      "title": "Operation and maintenance manuals",
      "detail": "Papers · The district · Due Jan 2, 2027",
      "status": "Received",
      "actions": [
       {
        "id": "ok",
        "args": {
         "p_id": "26164e51-4999-4dc0-8c4a-3df1986ee377",
         "p_how": "Accepted"
        },
        "call": "decide_closeout_item",
        "done": "Accepted.",
        "label": "Accept it",
        "style": "primary",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Note",
          "required": false
         }
        ]
       },
       {
        "id": "file",
        "args": {
         "p_ref": "26164e51-4999-4dc0-8c4a-3df1986ee377",
         "p_about": "closeout"
        },
        "call": "add_project_file",
        "done": "Added.",
        "kind": "attach",
        "label": "Attach a file",
        "fields": [
         {
          "arg": "p_caption",
          "kind": "text",
          "name": "p_caption",
          "label": "What it is",
          "required": false
         }
        ],
        "document_kind": "closeout"
       },
       {
        "id": "back",
        "args": {
         "p_id": "26164e51-4999-4dc0-8c4a-3df1986ee377",
         "p_how": "Waiting"
        },
        "call": "decide_closeout_item",
        "done": "Sent back.",
        "label": "Send it back",
        "fields": [
         {
          "arg": "p_note",
          "kind": "long",
          "name": "p_note",
          "label": "What is missing",
          "required": true
         }
        ]
       },
       {
        "id": "skip",
        "args": {
         "p_id": "26164e51-4999-4dc0-8c4a-3df1986ee377",
         "p_how": "Not needed"
        },
        "call": "decide_closeout_item",
        "done": "Marked.",
        "label": "Not needed",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     }
    ],
    "empty": "Nothing is waiting for a check.",
    "title": "Received, to check"
   },
   {
    "rows": [
     {
      "id": "wc96a8976-e2c8-4cff-8ed0-cc727a18bd6b",
      "tone": "bad",
      "title": "General warranty",
      "detail": "From Feb 6, 2026 to Feb 6, 2027",
      "status": "Ends soon"
     }
    ],
    "empty": "No warranty is on file yet.",
    "title": "Warranties",
    "footer": "Construction gets a task 60 days before one ends, in time to walk the building and claim what is wrong."
   },
   {
    "rows": [
     {
      "id": "90dbcd3f-9768-4b75-8af8-5ec15349968d",
      "tone": "warn",
      "facts": [
       [
        "Serial number",
        "SN-18500"
       ],
       [
        "Went in",
        "Feb 6, 2026"
       ],
       [
        "Should last",
        "7 years"
       ],
       [
        "Preventive work",
        "Every 180 days"
       ],
       [
        "Warranty ends",
        "Feb 6, 2027"
       ]
      ],
      "title": "CAM-SRV-1 Camera recorder, main (synthetic)",
      "detail": "Riverbend Elementary (demo) · Sample maker · Model 7",
      "status": "Ready to hand over"
     },
     {
      "id": "f32db66b-dd34-4611-ab14-9c4152ca053b",
      "tone": "warn",
      "facts": [
       [
        "Serial number",
        "SN-6200"
       ],
       [
        "Went in",
        "Feb 6, 2026"
       ],
       [
        "Should last",
        "6 years"
       ],
       [
        "Preventive work",
        "Every 365 days"
       ],
       [
        "Warranty ends",
        "Feb 6, 2027"
       ]
      ],
      "title": "CAM-SW-1 Camera network switch (synthetic)",
      "detail": "Riverbend Elementary (demo) · Sample maker · Model 6",
      "status": "Ready to hand over"
     },
     {
      "id": "0d972a1b-e5b5-4cdb-bc20-f5df9249b8fe",
      "tone": "bad",
      "facts": [
       [
        "Serial number",
        "SN-2100"
       ],
       [
        "Should last",
        "5 years"
       ],
       [
        "Preventive work",
        "Every 180 days"
       ],
       [
        "Warranty ends",
        "Feb 6, 2027"
       ]
      ],
      "title": "CAM-UPS-1 Battery backup for the recorder (synthetic)",
      "detail": "Riverbend Elementary (demo) · Sample maker · Model 5",
      "status": "Needs its dates"
     }
    ],
    "empty": "None listed. Add one here, or load the contractor's list from Import.",
    "title": "Equipment"
   },
   {
    "rows": [
     {
      "id": "fdb5eb8e-d391-4a34-bd0a-4178acb63afa",
      "body": "The drawings as the building was built.",
      "tone": "ok",
      "facts": [
       [
        "Decided by",
        "Demo Project Manager"
       ]
      ],
      "title": "Record drawings",
      "detail": "Drawings · The district · Due Jan 2, 2027",
      "status": "Accepted",
      "actions": [
       {
        "id": "undo",
        "args": {
         "p_id": "fdb5eb8e-d391-4a34-bd0a-4178acb63afa",
         "p_how": "Waiting"
        },
        "call": "decide_closeout_item",
        "done": "Opened again.",
        "label": "Open it again",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "6d410867-0ab6-4656-963b-9c7361f812f8",
      "body": "Signed by the firm that tested them.",
      "facts": [
       [
        "Note",
        "Not part of a camera project"
       ],
       [
        "Decided by",
        "Demo Project Manager"
       ]
      ],
      "title": "Fire alarm and sprinkler tests",
      "detail": "Inspection · The district · Due Jan 2, 2027",
      "status": "Not needed",
      "actions": [
       {
        "id": "undo",
        "args": {
         "p_id": "6d410867-0ab6-4656-963b-9c7361f812f8",
         "p_how": "Waiting"
        },
        "call": "decide_closeout_item",
        "done": "Opened again.",
        "label": "Open it again",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "75b4309c-e9b9-4799-a3a6-9bb9d876caf7",
      "body": "What was put in, with colors and models.",
      "facts": [
       [
        "Note",
        "Not part of a camera project"
       ],
       [
        "Decided by",
        "Demo Project Manager"
       ]
      ],
      "title": "Approved submittals and finish schedule",
      "detail": "Papers · The district · Due Jan 2, 2027",
      "status": "Not needed",
      "actions": [
       {
        "id": "undo",
        "args": {
         "p_id": "75b4309c-e9b9-4799-a3a6-9bb9d876caf7",
         "p_how": "Waiting"
        },
        "call": "decide_closeout_item",
        "done": "Opened again.",
        "label": "Open it again",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "dd2196ee-f399-4ddf-a8c2-e2d933193f00",
      "body": "Counted and signed for.",
      "tone": "ok",
      "facts": [
       [
        "Decided by",
        "Demo Project Manager"
       ]
      ],
      "title": "Keys and access cards",
      "detail": "Papers · The district · Due Jan 2, 2027",
      "status": "Accepted",
      "actions": [
       {
        "id": "undo",
        "args": {
         "p_id": "dd2196ee-f399-4ddf-a8c2-e2d933193f00",
         "p_how": "Waiting"
        },
        "call": "decide_closeout_item",
        "done": "Opened again.",
        "label": "Open it again",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "967aecab-e6b6-4b41-96ac-e7a4d3bd5429",
      "body": "Heating and cooling, signed by the firm that tested it.",
      "facts": [
       [
        "Note",
        "Not part of a camera project"
       ],
       [
        "Decided by",
        "Demo Project Manager"
       ]
      ],
      "title": "Test and balance report",
      "detail": "Papers · The district · Due Jan 2, 2027",
      "status": "Not needed",
      "actions": [
       {
        "id": "undo",
        "args": {
         "p_id": "967aecab-e6b6-4b41-96ac-e7a4d3bd5429",
         "p_how": "Waiting"
        },
        "call": "decide_closeout_item",
        "done": "Opened again.",
        "label": "Open it again",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "b2a90981-b476-4102-b548-821f971f7f37",
      "body": "Who came, the day, and the recording if there is one.",
      "tone": "ok",
      "facts": [
       [
        "Decided by",
        "Demo Project Manager"
       ]
      ],
      "title": "Train the building's staff",
      "detail": "Training · The district · Due Jan 2, 2027",
      "status": "Accepted",
      "actions": [
       {
        "id": "undo",
        "args": {
         "p_id": "b2a90981-b476-4102-b548-821f971f7f37",
         "p_how": "Waiting"
        },
        "call": "decide_closeout_item",
        "done": "Opened again.",
        "label": "Open it again",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "c96a8976-e2c8-4cff-8ed0-cc727a18bd6b",
      "body": "From the contractor, for all the work.",
      "tone": "ok",
      "facts": [
       [
        "Decided by",
        "Demo Project Manager"
       ]
      ],
      "title": "General warranty",
      "detail": "Warranty · The district · Due Jan 2, 2027",
      "status": "Accepted",
      "actions": [
       {
        "id": "undo",
        "args": {
         "p_id": "c96a8976-e2c8-4cff-8ed0-cc727a18bd6b",
         "p_how": "Waiting"
        },
        "call": "decide_closeout_item",
        "done": "Opened again.",
        "label": "Open it again",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "a3efb632-6a2a-4001-8572-9859c110aaae",
      "body": "From the maker, when there is roof work.",
      "facts": [
       [
        "Note",
        "Not part of a camera project"
       ],
       [
        "Decided by",
        "Demo Project Manager"
       ]
      ],
      "title": "Roof warranty",
      "detail": "Warranty · The district · Due Jan 2, 2027",
      "status": "Not needed",
      "actions": [
       {
        "id": "undo",
        "args": {
         "p_id": "a3efb632-6a2a-4001-8572-9859c110aaae",
         "p_how": "Waiting"
        },
        "call": "decide_closeout_item",
        "done": "Opened again.",
        "label": "Open it again",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     }
    ],
    "empty": "None yet.",
    "title": "Accepted or not needed"
   }
  ]
 },
 "projects/Contractors": {
  "ref": "CP-DEMO1",
  "note": null,
  "pick": {
   "ref": "CP-DEMO1",
   "label": "Project",
   "options": [
    {
     "label": "Cypress Creek roof replacement",
     "value": "CP-DEMO3"
    },
    {
     "label": "District-wide camera upgrade",
     "value": "CP-DEMO4"
    },
    {
     "label": "Lakeview Middle classroom addition",
     "value": "CP-DEMO2"
    },
    {
     "label": "Riverbend Elementary renovation",
     "value": "CP-DEMO1"
    }
   ]
  },
  "empty": "No contracts on this project yet.",
  "intro": "Who from each firm can sign in, to their own contract only, and what each firm has paid its subcontractors.",
  "stack": "projects",
  "tiles": [
   {
    "label": "People with a sign-in",
    "value": "2"
   },
   {
    "label": "Paid to subcontractors",
    "value": "$9.67 million"
   },
   {
    "label": "To certified small businesses",
    "value": "$5.96 million",
    "detail": "51.4% of what was billed"
   },
   {
    "tone": "ok",
    "label": "Goal",
    "value": "30%"
   }
  ],
  "screen": "Contractors",
  "actions": [],
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "6a0e77f2-ff33-40aa-b3b4-66a7b5b617e4",
      "tone": "ok",
      "facts": [
       [
        "Invited",
        "Demo Construction Director, Dec 23, 2026"
       ],
       [
        "First signed in",
        "Dec 3, 2026, 4:17 PM"
       ],
       [
        "Accepted the terms",
        "Dec 3, 2026, 4:17 PM"
       ]
      ],
      "title": "Marisol Trent (demo)",
      "detail": "marisol.trent@gulfcoastbuilders.example",
      "status": "Through Aug 20, 2027",
      "actions": [
       {
        "id": "until",
        "args": {
         "p_id": "6a0e77f2-ff33-40aa-b3b4-66a7b5b617e4"
        },
        "call": "change_contractor_access",
        "done": "Saved.",
        "label": "Change the last day",
        "fields": [
         {
          "arg": "p_ends_on",
          "kind": "date",
          "name": "p_ends_on",
          "label": "Last day",
          "value": "2027-08-20",
          "required": true
         }
        ]
       },
       {
        "id": "again",
        "args": {
         "p_id": "6a0e77f2-ff33-40aa-b3b4-66a7b5b617e4"
        },
        "call": "resend_contractor_invite",
        "done": "Sent.",
        "label": "Send the invitation again",
        "fields": [],
        "confirm": "Email marisol.trent@gulfcoastbuilders.example another invitation?"
       },
       {
        "id": "end",
        "args": {
         "p_id": "6a0e77f2-ff33-40aa-b3b4-66a7b5b617e4",
         "p_end": true
        },
        "call": "change_contractor_access",
        "done": "Ended.",
        "label": "End their access",
        "style": "destructive",
        "fields": [],
        "confirm": "End this person's access now? What they sent stays on file."
       }
      ]
     },
     {
      "id": "9e1852d4-2fce-4194-87ad-07c45deede7e",
      "tone": "warn",
      "facts": [
       [
        "Invited",
        "Demo Construction Director, Dec 23, 2026"
       ]
      ],
      "title": "Owen Pike (demo)",
      "detail": "owen.pike@gulfcoastbuilders.example",
      "status": "Invited, not signed in yet",
      "actions": [
       {
        "id": "until",
        "args": {
         "p_id": "9e1852d4-2fce-4194-87ad-07c45deede7e"
        },
        "call": "change_contractor_access",
        "done": "Saved.",
        "label": "Change the last day",
        "fields": [
         {
          "arg": "p_ends_on",
          "kind": "date",
          "name": "p_ends_on",
          "label": "Last day",
          "value": "2027-04-22",
          "required": true
         }
        ]
       },
       {
        "id": "again",
        "args": {
         "p_id": "9e1852d4-2fce-4194-87ad-07c45deede7e"
        },
        "call": "resend_contractor_invite",
        "done": "Sent.",
        "label": "Send the invitation again",
        "fields": [],
        "confirm": "Email owen.pike@gulfcoastbuilders.example another invitation?"
       },
       {
        "id": "end",
        "args": {
         "p_id": "9e1852d4-2fce-4194-87ad-07c45deede7e",
         "p_end": true
        },
        "call": "change_contractor_access",
        "done": "Ended.",
        "label": "End their access",
        "style": "destructive",
        "fields": [],
        "confirm": "End this person's access now? What they sent stays on file."
       }
      ]
     }
    ],
    "empty": "Nobody from this firm has a sign-in.",
    "title": "Gulf Coast Builders (demo)",
    "footer": "CC-100 · Construction · $28,000,000.00 · Active",
    "actions": [
     {
      "id": "invite-CC-100",
      "args": {
       "p_cc": "CC-100"
      },
      "call": "invite_contractor",
      "done": "Invited.",
      "label": "Invite someone",
      "title": "Invite someone from Gulf Coast Builders (demo)",
      "fields": [
       {
        "arg": "p_name",
        "kind": "text",
        "name": "p_name",
        "label": "Name",
        "required": true
       },
       {
        "arg": "p_email",
        "kind": "email",
        "name": "p_email",
        "label": "Their own work email",
        "required": true
       },
       {
        "arg": "p_ends_on",
        "kind": "date",
        "name": "p_ends_on",
        "label": "Last day",
        "value": "2028-06-15",
        "required": true
       }
      ],
      "confirm": "Email {=p_email} an invitation? They will see only this contract."
     }
    ]
   },
   {
    "rows": [
     {
      "id": "CC-100Coastal Mechanical (demo)",
      "facts": [],
      "lines": [
       {
        "title": "November 2026",
        "value": "$1,121,000.00"
       },
       {
        "title": "October 2026",
        "value": "$1,239,000.00"
       },
       {
        "title": "September 2026",
        "value": "$1,357,000.00"
       }
      ],
      "title": "Coastal Mechanical (demo)",
      "value": "$3,717,000.00",
      "detail": "Heating and cooling · Last in November 2026"
     },
     {
      "id": "CC-100Lone Pine Drywall (demo)",
      "tone": "ok",
      "facts": [
       [
        "Certificate",
        "Regional certification agency, SB-2093 (made up)"
       ]
      ],
      "lines": [
       {
        "title": "November 2026",
        "value": "$675,000.00"
       },
       {
        "title": "October 2026",
        "value": "$746,000.00"
       },
       {
        "title": "September 2026",
        "value": "$817,000.00"
       }
      ],
      "title": "Lone Pine Drywall (demo)",
      "value": "$2,238,000.00",
      "detail": "Drywall and ceilings · Last in November 2026",
      "status": "Certified small business"
     },
     {
      "id": "CC-100Bayou Electric (demo)",
      "tone": "ok",
      "facts": [
       [
        "Certificate",
        "Regional certification agency, SB-4471 (made up)"
       ]
      ],
      "lines": [
       {
        "title": "November 2026",
        "value": "$608,000.00"
       },
       {
        "title": "October 2026",
        "value": "$672,000.00"
       },
       {
        "title": "September 2026",
        "value": "$736,000.00"
       }
      ],
      "title": "Bayou Electric (demo)",
      "value": "$2,016,000.00",
      "detail": "Electrical · Last in November 2026",
      "status": "Certified small business"
     },
     {
      "id": "CC-100Prairie Concrete (demo)",
      "tone": "ok",
      "facts": [
       [
        "Certificate",
        "Regional certification agency, SB-3315 (made up)"
       ]
      ],
      "lines": [
       {
        "title": "November 2026",
        "value": "$513,000.00"
       },
       {
        "title": "October 2026",
        "value": "$567,000.00"
       },
       {
        "title": "September 2026",
        "value": "$621,000.00"
       }
      ],
      "title": "Prairie Concrete (demo)",
      "value": "$1,701,000.00",
      "detail": "Concrete · Last in November 2026",
      "status": "Certified small business"
     }
    ],
    "empty": "Nothing reported yet.",
    "title": "Paid to subcontractors",
    "footer": "51.4% of the $11.58 million billed so far went to certified small businesses. The goal is 30%.",
    "actions": [
     {
      "id": "sub-CC-100",
      "args": {
       "p_cc": "CC-100"
      },
      "call": "save_sub_payment",
      "done": "Saved.",
      "label": "Enter a payment",
      "title": "Paid by Gulf Coast Builders (demo)",
      "fields": [
       {
        "arg": "p_month",
        "help": "Any day in the month.",
        "kind": "date",
        "name": "p_month",
        "label": "Month",
        "value": "2026-11-01",
        "required": true
       },
       {
        "arg": "p_firm",
        "kind": "text",
        "name": "p_firm",
        "label": "Subcontractor",
        "required": true
       },
       {
        "as": "number",
        "arg": "p_amount",
        "kind": "number",
        "name": "p_amount",
        "label": "Paid that month",
        "required": true
       },
       {
        "arg": "p_work",
        "kind": "text",
        "name": "p_work",
        "label": "Work",
        "required": false
       },
       {
        "as": "bool",
        "arg": "p_small",
        "kind": "yesno",
        "name": "p_small",
        "label": "Certified small business?",
        "value": "No",
        "required": false
       },
       {
        "arg": "p_certificate",
        "kind": "text",
        "name": "p_certificate",
        "when": {
         "is": "Yes",
         "field": "p_small"
        },
        "label": "Who certified it, and the number",
        "required": false
       }
      ]
     }
    ]
   }
  ]
 },
 "projects/Daily reports": {
  "ref": "CP-DEMO1",
  "pick": {
   "ref": "CP-DEMO1",
   "label": "Project",
   "options": [
    {
     "label": "Cypress Creek roof replacement",
     "value": "CP-DEMO3"
    },
    {
     "label": "District-wide camera upgrade",
     "value": "CP-DEMO4"
    },
    {
     "label": "Lakeview Middle classroom addition",
     "value": "CP-DEMO2"
    },
    {
     "label": "Riverbend Elementary renovation",
     "value": "CP-DEMO1"
    }
   ]
  },
  "intro": "One report a day for each firm. Once it is signed it never changes; what someone learns later goes under it as a note.",
  "stack": "projects",
  "tiles": [
   {
    "label": "People on site",
    "value": "24",
    "detail": "On Dec 22, 2026"
   },
   {
    "label": "Hours worked, 30 days",
    "value": "1,728"
   },
   {
    "tone": "warn",
    "label": "Hours lost, 30 days",
    "value": "9"
   },
   {
    "tone": "warn",
    "label": "Not signed yet",
    "value": "1"
   }
  ],
  "screen": "Daily reports",
  "actions": [
   {
    "id": "new",
    "args": {
     "p_client": "{new}",
     "p_project": "CP-DEMO1"
    },
    "call": "save_field_report",
    "done": "Saved. Sign it when it is finished.",
    "label": "Write today's report",
    "style": "primary",
    "fields": [
     {
      "arg": "p_day",
      "kind": "date",
      "name": "p_day",
      "label": "Day",
      "value": "2026-12-24",
      "required": true
     },
     {
      "arg": "p_cc",
      "kind": "choice",
      "name": "p_cc",
      "none": "The district's own report",
      "label": "Firm",
      "options": [
       {
        "label": "Gulf Coast Builders (demo)",
        "value": "CC-100"
       }
      ],
      "required": false
     },
     {
      "arg": "p_fields.weather",
      "kind": "text",
      "name": "weather",
      "label": "Weather",
      "required": false
     },
     {
      "arg": "p_fields.high",
      "kind": "number",
      "name": "high",
      "label": "High, degrees",
      "required": false
     },
     {
      "arg": "p_fields.low",
      "kind": "number",
      "name": "low",
      "label": "Low, degrees",
      "required": false
     },
     {
      "arg": "p_fields.work",
      "kind": "long",
      "name": "work",
      "label": "Work done",
      "required": true
     },
     {
      "arg": "p_fields.crews",
      "help": "One a line: trade, people, hours. For example: Concrete, 12, 96",
      "kind": "long",
      "name": "crews",
      "label": "Crews",
      "required": false
     },
     {
      "arg": "p_fields.equipment",
      "help": "One a line: what, how many. For example: Crane, 1",
      "kind": "long",
      "name": "equipment",
      "label": "Equipment",
      "required": false
     },
     {
      "arg": "p_fields.deliveries",
      "help": "One a line: what, how many.",
      "kind": "long",
      "name": "deliveries",
      "label": "Deliveries",
      "required": false
     },
     {
      "arg": "p_fields.delays",
      "kind": "long",
      "name": "delays",
      "label": "Delays",
      "required": false
     },
     {
      "arg": "p_fields.delay_hours",
      "kind": "number",
      "name": "delay_hours",
      "label": "Hours lost",
      "required": false
     },
     {
      "arg": "p_fields.safety",
      "help": "Anything unsafe, or a near miss.",
      "kind": "long",
      "name": "safety",
      "label": "Safety",
      "required": false
     },
     {
      "arg": "p_fields.visitors",
      "kind": "text",
      "name": "visitors",
      "label": "Visitors",
      "required": false
     }
    ],
    "offline": true
   }
  ],
  "allowed": true,
  "offline": true,
  "sections": [
   {
    "rows": [
     {
      "id": "DR-108",
      "body": "Poured the ramp at the bus loop. Primed the east classrooms.",
      "tone": "warn",
      "facts": [
       [
        "High and low",
        "68 and 46 degrees"
       ],
       [
        "Delays",
        "Rain kept the crew off the bus loop until noon."
       ],
       [
        "Hours lost",
        "3"
       ],
       [
        "Written by",
        "Demo Construction Director"
       ]
      ],
      "lines": [
       {
        "title": "Drywall",
        "value": "11 people, 88 hours",
        "detail": "Crew"
       },
       {
        "title": "Electrical",
        "value": "6 people, 48 hours",
        "detail": "Crew"
       },
       {
        "title": "Carpentry",
        "value": "4 people, 32 hours",
        "detail": "Crew"
       },
       {
        "title": "Plumbing",
        "value": "3 people, 24 hours",
        "detail": "Crew"
       },
       {
        "title": "Scissor lift",
        "value": "3",
        "detail": "Equipment"
       },
       {
        "title": "Forklift",
        "value": "1",
        "detail": "Equipment"
       }
      ],
      "title": "Dec 22, 2026",
      "detail": "Gulf Coast Builders (demo) · 24 people · Rain in the morning",
      "status": "Not signed yet",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_cc": "CC-100",
         "p_day": "2026-12-22",
         "p_project": "CP-DEMO1"
        },
        "call": "save_field_report",
        "done": "Saved.",
        "label": "Change it",
        "fields": [
         {
          "arg": "p_fields.weather",
          "kind": "text",
          "name": "weather",
          "label": "Weather",
          "value": "Rain in the morning",
          "required": false
         },
         {
          "arg": "p_fields.high",
          "kind": "number",
          "name": "high",
          "label": "High, degrees",
          "value": "68",
          "required": false
         },
         {
          "arg": "p_fields.low",
          "kind": "number",
          "name": "low",
          "label": "Low, degrees",
          "value": "46",
          "required": false
         },
         {
          "arg": "p_fields.work",
          "kind": "long",
          "name": "work",
          "label": "Work done",
          "value": "Poured the ramp at the bus loop. Primed the east classrooms.",
          "required": true
         },
         {
          "arg": "p_fields.crews",
          "help": "One a line: trade, people, hours. For example: Concrete, 12, 96",
          "kind": "long",
          "name": "crews",
          "label": "Crews",
          "value": "Drywall, 11, 88\nElectrical, 6, 48\nCarpentry, 4, 32\nPlumbing, 3, 24",
          "required": false
         },
         {
          "arg": "p_fields.equipment",
          "help": "One a line: what, how many. For example: Crane, 1",
          "kind": "long",
          "name": "equipment",
          "label": "Equipment",
          "value": "Scissor lift, 3\nForklift, 1",
          "required": false
         },
         {
          "arg": "p_fields.deliveries",
          "help": "One a line: what, how many.",
          "kind": "long",
          "name": "deliveries",
          "label": "Deliveries",
          "required": false
         },
         {
          "arg": "p_fields.delays",
          "kind": "long",
          "name": "delays",
          "label": "Delays",
          "value": "Rain kept the crew off the bus loop until noon.",
          "required": false
         },
         {
          "arg": "p_fields.delay_hours",
          "kind": "number",
          "name": "delay_hours",
          "label": "Hours lost",
          "value": "3",
          "required": false
         },
         {
          "arg": "p_fields.safety",
          "help": "Anything unsafe, or a near miss.",
          "kind": "long",
          "name": "safety",
          "label": "Safety",
          "required": false
         },
         {
          "arg": "p_fields.visitors",
          "kind": "text",
          "name": "visitors",
          "label": "Visitors",
          "required": false
         }
        ]
       },
       {
        "id": "photo",
        "args": {
         "p_ref": "DR-108",
         "p_about": "report"
        },
        "call": "add_project_file",
        "done": "Added.",
        "kind": "attach",
        "label": "Add a photo or file",
        "fields": [
         {
          "arg": "p_caption",
          "kind": "text",
          "name": "p_caption",
          "label": "What it shows",
          "required": false
         }
        ],
        "document_kind": "site_photo"
       },
       {
        "id": "sign",
        "args": {
         "p_id": "DR-108"
        },
        "call": "sign_field_report",
        "done": "Signed.",
        "label": "Sign it",
        "style": "primary",
        "fields": [],
        "confirm": "Sign this report? After that it never changes."
       }
      ]
     },
     {
      "id": "DR-107",
      "body": "Ran conduit above the ceiling grid in the library. Taped drywall in rooms 104 to 108.",
      "tone": "ok",
      "facts": [
       [
        "High and low",
        "61 and 41 degrees"
       ],
       [
        "Written by",
        "Demo Construction Director"
       ],
       [
        "Signed",
        "Demo Construction Director, Dec 23, 2026, 4:17 PM"
       ]
      ],
      "lines": [
       {
        "title": "Drywall",
        "value": "10 people, 80 hours",
        "detail": "Crew"
       },
       {
        "title": "Electrical",
        "value": "6 people, 48 hours",
        "detail": "Crew"
       },
       {
        "title": "Carpentry",
        "value": "4 people, 32 hours",
        "detail": "Crew"
       },
       {
        "title": "Plumbing",
        "value": "3 people, 24 hours",
        "detail": "Crew"
       },
       {
        "title": "Scissor lift",
        "value": "3",
        "detail": "Equipment"
       },
       {
        "title": "Forklift",
        "value": "1",
        "detail": "Equipment"
       },
       {
        "title": "Ceiling grid",
        "value": "40",
        "detail": "Delivery"
       }
      ],
      "title": "Dec 21, 2026",
      "detail": "Gulf Coast Builders (demo) · 23 people · Cloudy",
      "status": "Signed",
      "actions": [
       {
        "id": "note",
        "args": {
         "p_id": "DR-107"
        },
        "call": "add_field_report_note",
        "done": "Added.",
        "label": "Add a note",
        "fields": [
         {
          "arg": "p_note",
          "kind": "long",
          "name": "p_note",
          "label": "Note",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "DR-106",
      "body": "Hung drywall in the east classrooms. Set door frames in the main corridor.",
      "tone": "ok",
      "facts": [
       [
        "High and low",
        "69 and 45 degrees"
       ],
       [
        "Written by",
        "Demo Construction Director"
       ],
       [
        "Signed",
        "Demo Construction Director, Dec 23, 2026, 4:17 PM"
       ]
      ],
      "lines": [
       {
        "title": "Drywall",
        "value": "12 people, 96 hours",
        "detail": "Crew"
       },
       {
        "title": "Electrical",
        "value": "6 people, 48 hours",
        "detail": "Crew"
       },
       {
        "title": "Carpentry",
        "value": "4 people, 32 hours",
        "detail": "Crew"
       },
       {
        "title": "Plumbing",
        "value": "3 people, 24 hours",
        "detail": "Crew"
       },
       {
        "title": "Scissor lift",
        "value": "3",
        "detail": "Equipment"
       },
       {
        "title": "Forklift",
        "value": "1",
        "detail": "Equipment"
       }
      ],
      "title": "Dec 18, 2026",
      "detail": "Gulf Coast Builders (demo) · 25 people · Clear",
      "status": "Signed",
      "actions": [
       {
        "id": "note",
        "args": {
         "p_id": "DR-106"
        },
        "call": "add_field_report_note",
        "done": "Added.",
        "label": "Add a note",
        "fields": [
         {
          "arg": "p_note",
          "kind": "long",
          "name": "p_note",
          "label": "Note",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "DR-105",
      "body": "Set the rooftop unit curbs. Started ceiling grid in rooms 101 to 103.",
      "tone": "ok",
      "facts": [
       [
        "High and low",
        "62 and 49 degrees"
       ],
       [
        "Written by",
        "Demo Construction Director"
       ],
       [
        "Signed",
        "Demo Construction Director, Dec 23, 2026, 4:17 PM"
       ]
      ],
      "lines": [
       {
        "title": "Drywall",
        "value": "11 people, 88 hours",
        "detail": "Crew"
       },
       {
        "title": "Electrical",
        "value": "6 people, 48 hours",
        "detail": "Crew"
       },
       {
        "title": "Carpentry",
        "value": "4 people, 32 hours",
        "detail": "Crew"
       },
       {
        "title": "Plumbing",
        "value": "3 people, 24 hours",
        "detail": "Crew"
       },
       {
        "title": "Scissor lift",
        "value": "3",
        "detail": "Equipment"
       },
       {
        "title": "Forklift",
        "value": "1",
        "detail": "Equipment"
       }
      ],
      "title": "Dec 17, 2026",
      "detail": "Gulf Coast Builders (demo) · 24 people · Clear and cold",
      "status": "Signed",
      "actions": [
       {
        "id": "note",
        "args": {
         "p_id": "DR-105"
        },
        "call": "add_field_report_note",
        "done": "Added.",
        "label": "Add a note",
        "fields": [
         {
          "arg": "p_note",
          "kind": "long",
          "name": "p_note",
          "label": "Note",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "DR-104",
      "body": "Poured the ramp at the bus loop. Primed the east classrooms.",
      "tone": "warn",
      "facts": [
       [
        "High and low",
        "70 and 44 degrees"
       ],
       [
        "Delays",
        "Rain kept the crew off the bus loop until noon."
       ],
       [
        "Hours lost",
        "3"
       ],
       [
        "Visitors",
        "City inspector"
       ],
       [
        "Written by",
        "Demo Construction Director"
       ],
       [
        "Signed",
        "Demo Construction Director, Dec 23, 2026, 4:17 PM"
       ]
      ],
      "lines": [
       {
        "title": "Drywall",
        "value": "10 people, 80 hours",
        "detail": "Crew"
       },
       {
        "title": "Electrical",
        "value": "6 people, 48 hours",
        "detail": "Crew"
       },
       {
        "title": "Carpentry",
        "value": "4 people, 32 hours",
        "detail": "Crew"
       },
       {
        "title": "Plumbing",
        "value": "3 people, 24 hours",
        "detail": "Crew"
       },
       {
        "title": "Scissor lift",
        "value": "3",
        "detail": "Equipment"
       },
       {
        "title": "Forklift",
        "value": "1",
        "detail": "Equipment"
       },
       {
        "title": "Ceiling grid",
        "value": "40",
        "detail": "Delivery"
       }
      ],
      "title": "Dec 16, 2026",
      "detail": "Gulf Coast Builders (demo) · 23 people · Rain in the morning",
      "status": "3 hours lost",
      "actions": [
       {
        "id": "note",
        "args": {
         "p_id": "DR-104"
        },
        "call": "add_field_report_note",
        "done": "Added.",
        "label": "Add a note",
        "fields": [
         {
          "arg": "p_note",
          "kind": "long",
          "name": "p_note",
          "label": "Note",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "DR-103",
      "body": "Ran conduit above the ceiling grid in the library. Taped drywall in rooms 104 to 108.",
      "tone": "ok",
      "facts": [
       [
        "High and low",
        "63 and 48 degrees"
       ],
       [
        "Written by",
        "Demo Construction Director"
       ],
       [
        "Signed",
        "Demo Construction Director, Dec 23, 2026, 4:17 PM"
       ]
      ],
      "lines": [
       {
        "title": "Drywall",
        "value": "12 people, 96 hours",
        "detail": "Crew"
       },
       {
        "title": "Electrical",
        "value": "6 people, 48 hours",
        "detail": "Crew"
       },
       {
        "title": "Carpentry",
        "value": "4 people, 32 hours",
        "detail": "Crew"
       },
       {
        "title": "Plumbing",
        "value": "3 people, 24 hours",
        "detail": "Crew"
       },
       {
        "title": "Scissor lift",
        "value": "3",
        "detail": "Equipment"
       },
       {
        "title": "Forklift",
        "value": "1",
        "detail": "Equipment"
       }
      ],
      "title": "Dec 15, 2026",
      "detail": "Gulf Coast Builders (demo) · 25 people · Cloudy",
      "status": "Signed",
      "actions": [
       {
        "id": "note",
        "args": {
         "p_id": "DR-103"
        },
        "call": "add_field_report_note",
        "done": "Added.",
        "label": "Add a note",
        "fields": [
         {
          "arg": "p_note",
          "kind": "long",
          "name": "p_note",
          "label": "Note",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "DR-102",
      "body": "Set the rooftop unit curbs. Started ceiling grid in rooms 101 to 103.",
      "tone": "ok",
      "facts": [
       [
        "High and low",
        "64 and 47 degrees"
       ],
       [
        "Written by",
        "Demo Construction Director"
       ],
       [
        "Signed",
        "Demo Construction Director, Dec 23, 2026, 4:17 PM"
       ]
      ],
      "lines": [
       {
        "title": "Drywall",
        "value": "10 people, 80 hours",
        "detail": "Crew"
       },
       {
        "title": "Electrical",
        "value": "6 people, 48 hours",
        "detail": "Crew"
       },
       {
        "title": "Carpentry",
        "value": "4 people, 32 hours",
        "detail": "Crew"
       },
       {
        "title": "Plumbing",
        "value": "3 people, 24 hours",
        "detail": "Crew"
       },
       {
        "title": "Scissor lift",
        "value": "3",
        "detail": "Equipment"
       },
       {
        "title": "Forklift",
        "value": "1",
        "detail": "Equipment"
       },
       {
        "title": "Ceiling grid",
        "value": "40",
        "detail": "Delivery"
       }
      ],
      "title": "Dec 11, 2026",
      "detail": "Gulf Coast Builders (demo) · 23 people · Clear and cold",
      "status": "Signed",
      "actions": [
       {
        "id": "note",
        "args": {
         "p_id": "DR-102"
        },
        "call": "add_field_report_note",
        "done": "Added.",
        "label": "Add a note",
        "fields": [
         {
          "arg": "p_note",
          "kind": "long",
          "name": "p_note",
          "label": "Note",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "DR-101",
      "body": "Poured the ramp at the bus loop. Primed the east classrooms.",
      "tone": "warn",
      "facts": [
       [
        "High and low",
        "72 and 42 degrees"
       ],
       [
        "Delays",
        "Rain kept the crew off the bus loop until noon."
       ],
       [
        "Hours lost",
        "3"
       ],
       [
        "Written by",
        "Demo Construction Director"
       ],
       [
        "Signed",
        "Demo Construction Director, Dec 23, 2026, 4:17 PM"
       ]
      ],
      "lines": [
       {
        "title": "Drywall",
        "value": "12 people, 96 hours",
        "detail": "Crew"
       },
       {
        "title": "Electrical",
        "value": "6 people, 48 hours",
        "detail": "Crew"
       },
       {
        "title": "Carpentry",
        "value": "4 people, 32 hours",
        "detail": "Crew"
       },
       {
        "title": "Plumbing",
        "value": "3 people, 24 hours",
        "detail": "Crew"
       },
       {
        "title": "Scissor lift",
        "value": "3",
        "detail": "Equipment"
       },
       {
        "title": "Forklift",
        "value": "1",
        "detail": "Equipment"
       }
      ],
      "title": "Dec 10, 2026",
      "detail": "Gulf Coast Builders (demo) · 25 people · Rain in the morning",
      "status": "3 hours lost",
      "actions": [
       {
        "id": "note",
        "args": {
         "p_id": "DR-101"
        },
        "call": "add_field_report_note",
        "done": "Added.",
        "label": "Add a note",
        "fields": [
         {
          "arg": "p_note",
          "kind": "long",
          "name": "p_note",
          "label": "Note",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "DR-100",
      "body": "Ran conduit above the ceiling grid in the library. Taped drywall in rooms 104 to 108.",
      "tone": "ok",
      "facts": [
       [
        "High and low",
        "65 and 46 degrees"
       ],
       [
        "Visitors",
        "City inspector"
       ],
       [
        "Written by",
        "Demo Construction Director"
       ],
       [
        "Signed",
        "Demo Construction Director, Dec 23, 2026, 4:17 PM"
       ]
      ],
      "lines": [
       {
        "title": "Drywall",
        "value": "11 people, 88 hours",
        "detail": "Crew"
       },
       {
        "title": "Electrical",
        "value": "6 people, 48 hours",
        "detail": "Crew"
       },
       {
        "title": "Carpentry",
        "value": "4 people, 32 hours",
        "detail": "Crew"
       },
       {
        "title": "Plumbing",
        "value": "3 people, 24 hours",
        "detail": "Crew"
       },
       {
        "title": "Scissor lift",
        "value": "3",
        "detail": "Equipment"
       },
       {
        "title": "Forklift",
        "value": "1",
        "detail": "Equipment"
       }
      ],
      "title": "Dec 9, 2026",
      "detail": "Gulf Coast Builders (demo) · 24 people · Cloudy",
      "status": "Signed",
      "actions": [
       {
        "id": "note",
        "args": {
         "p_id": "DR-100"
        },
        "call": "add_field_report_note",
        "done": "Added.",
        "label": "Add a note",
        "fields": [
         {
          "arg": "p_note",
          "kind": "long",
          "name": "p_note",
          "label": "Note",
          "required": true
         }
        ]
       }
      ]
     }
    ],
    "empty": "No reports yet.",
    "title": "Reports"
   },
   {
    "rows": [
     {
      "id": "m2026-12-23CC-100",
      "title": "Dec 23, 2026",
      "detail": "Gulf Coast Builders (demo)"
     },
     {
      "id": "m2026-12-14CC-100",
      "title": "Dec 14, 2026",
      "detail": "Gulf Coast Builders (demo)"
     }
    ],
    "empty": "Every work day of the last two weeks has a report.",
    "title": "Work days with no report",
    "footer": "The last two weeks, Monday to Friday, after a firm's first report."
   }
  ]
 },
 "projects/Drawings": {
  "ref": "CP-DEMO1",
  "pick": {
   "ref": "CP-DEMO1",
   "label": "Project",
   "options": [
    {
     "label": "Cypress Creek roof replacement",
     "value": "CP-DEMO3"
    },
    {
     "label": "District-wide camera upgrade",
     "value": "CP-DEMO4"
    },
    {
     "label": "Lakeview Middle classroom addition",
     "value": "CP-DEMO2"
    },
    {
     "label": "Riverbend Elementary renovation",
     "value": "CP-DEMO1"
    }
   ]
  },
  "intro": "The newest issue of every sheet. Open one to read it, mark it, or pin a question or a punch item to a place on it.",
  "stack": "projects",
  "tiles": [
   {
    "label": "Sheets",
    "value": "3"
   },
   {
    "label": "Newest issue",
    "value": "Dec 3, 2026"
   },
   {
    "label": "Open questions and items pinned",
    "value": "2"
   }
  ],
  "screen": "Drawings",
  "search": {
   "q": null,
   "prompt": "Find a sheet by number or title"
  },
  "actions": [
   {
    "id": "new",
    "args": {
     "p_project": "CP-DEMO1"
    },
    "call": "add_drawing_sheet",
    "done": "{say}",
    "kind": "attach",
    "intro": "One PDF for each sheet, up to 10 MB.",
    "label": "Add a sheet",
    "style": "primary",
    "fields": [
     {
      "arg": "p_number",
      "help": "As printed on the sheet, like A-101.",
      "kind": "text",
      "name": "p_number",
      "label": "Sheet number",
      "required": true
     },
     {
      "arg": "p_title",
      "kind": "text",
      "name": "p_title",
      "label": "Title",
      "required": true
     },
     {
      "arg": "p_discipline",
      "kind": "choice",
      "name": "p_discipline",
      "label": "Discipline",
      "value": "Architectural",
      "options": [
       {
        "label": "General",
        "value": "General"
       },
       {
        "label": "Civil",
        "value": "Civil"
       },
       {
        "label": "Landscape",
        "value": "Landscape"
       },
       {
        "label": "Structural",
        "value": "Structural"
       },
       {
        "label": "Architectural",
        "value": "Architectural"
       },
       {
        "label": "Interiors",
        "value": "Interiors"
       },
       {
        "label": "Equipment",
        "value": "Equipment"
       },
       {
        "label": "Fire protection",
        "value": "Fire protection"
       },
       {
        "label": "Plumbing",
        "value": "Plumbing"
       },
       {
        "label": "Mechanical",
        "value": "Mechanical"
       },
       {
        "label": "Electrical",
        "value": "Electrical"
       },
       {
        "label": "Technology",
        "value": "Technology"
       },
       {
        "label": "Other",
        "value": "Other"
       }
      ],
      "required": true
     },
     {
      "arg": "p_issue",
      "help": "Like Issued for construction, or Addendum 2.",
      "kind": "text",
      "name": "p_issue",
      "label": "Issue",
      "required": true
     },
     {
      "arg": "p_issued_on",
      "kind": "date",
      "name": "p_issued_on",
      "label": "Issued on",
      "required": true
     },
     {
      "as": "bool",
      "arg": "p_shared",
      "kind": "yesno",
      "name": "p_shared",
      "label": "Let the project's contractors see it?",
      "value": "Yes",
      "required": false
     }
    ],
    "document_kind": "drawing"
   },
   {
    "id": "model",
    "args": {
     "p_project": "CP-DEMO1"
    },
    "call": "save_model_link",
    "done": "Added.",
    "label": "Add a model link",
    "fields": [
     {
      "arg": "p_title",
      "kind": "text",
      "name": "p_title",
      "label": "Name",
      "required": true
     },
     {
      "arg": "p_link",
      "kind": "url",
      "name": "p_link",
      "label": "Web address",
      "required": true
     }
    ]
   }
  ],
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "c762c722-72a7-44e1-88fd-f018483eeda7",
      "open": {
       "ref": "sheet:c762c722-72a7-44e1-88fd-f018483eeda7"
      },
      "title": "C-100 Site and paving plan",
      "detail": "Issued for construction, Aug 25, 2026"
     }
    ],
    "empty": "Nothing here.",
    "title": "Civil"
   },
   {
    "rows": [
     {
      "id": "7c0c2175-4f01-49ab-9021-7c50684695a2",
      "open": {
       "ref": "sheet:7c0c2175-4f01-49ab-9021-7c50684695a2"
      },
      "tone": "warn",
      "title": "A-101 First floor plan, east wing",
      "detail": "Addendum 2, Dec 3, 2026",
      "status": "2 open pins"
     }
    ],
    "empty": "Nothing here.",
    "title": "Architectural"
   },
   {
    "rows": [
     {
      "id": "c918b646-5e87-44df-9ad3-89788920e2d6",
      "open": {
       "ref": "sheet:c918b646-5e87-44df-9ad3-89788920e2d6"
      },
      "title": "E-101 First floor power plan",
      "detail": "Issued for construction, Aug 25, 2026"
     }
    ],
    "empty": "Nothing here.",
    "title": "Electrical"
   },
   {
    "rows": [
     {
      "id": "3d6eb71c-1ec0-4c8c-a515-ce71cd567832",
      "link": "https://k12stack.org",
      "title": "East wing model (demo)",
      "actions": [
       {
        "id": "drop",
        "args": {
         "p_id": "3d6eb71c-1ec0-4c8c-a515-ce71cd567832"
        },
        "call": "remove_model_link",
        "done": "Taken out.",
        "label": "Take it out",
        "fields": [],
        "confirm": "Take this link out?"
       }
      ],
      "link_label": "Open the model"
     }
    ],
    "empty": "Nothing here.",
    "title": "Models"
   }
  ]
 },
 "projects/Facility plan": {
  "ref": null,
  "note": "The parts follow the State's rule on long-range facility plans, as read in a published copy in December 2026. Check the rule itself, with your attorney, before you rely on this list. K12 Stack does not say whether a plan meets the rule.",
  "intro": "The parts of a long-range facility plan, what is on file for each, and what is missing.",
  "stack": "projects",
  "tiles": [
   {
    "tone": "warn",
    "label": "Parts on file",
    "value": "4 of 7"
   },
   {
    "label": "Last taken to the Board",
    "value": "Nov 18, 2025"
   },
   {
    "label": "Five years from then",
    "value": "Nov 18, 2030",
    "detail": "How long the copy of the rule says a plan lasts"
   }
  ],
  "title": "Facility plan",
  "screen": "Facility plan",
  "actions": [
   {
    "id": "add",
    "args": {},
    "call": "save_facility_plan_part",
    "done": "Saved.",
    "label": "Write a part",
    "style": "primary",
    "fields": [
     {
      "arg": "p_part",
      "kind": "choice",
      "name": "p_part",
      "label": "Part",
      "options": [
       {
        "label": "Instructional programs, now and planned",
        "value": "programs"
       },
       {
        "label": "Age and condition of buildings and systems",
        "value": "condition"
       },
       {
        "label": "Completed capital projects",
        "value": "history"
       },
       {
        "label": "Site evaluation",
        "value": "site"
       },
       {
        "label": "Educational specifications",
        "value": "specifications"
       },
       {
        "label": "Enrollment projections and how many students each campus holds",
        "value": "enrollment"
       },
       {
        "label": "Where each campus stands on the safety standards",
        "value": "safety"
       }
      ],
      "required": true
     },
     {
      "arg": "p_location",
      "kind": "choice",
      "name": "p_location",
      "none": "The whole district",
      "label": "Campus",
      "options": [
       {
        "label": "Cypress Creek Elementary (demo)",
        "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a"
       },
       {
        "label": "Founders High (demo)",
        "value": "99fec84f-2cb4-4784-8138-863c17516717"
       },
       {
        "label": "Lakeview Middle (demo)",
        "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3"
       },
       {
        "label": "Oak Park Middle (demo)",
        "value": "64fcc9a9-bf61-4880-886c-83eaecac53fb"
       },
       {
        "label": "Pecan Grove Elementary (demo)",
        "value": "62748a1d-f082-4455-9524-eb3210312f08"
       },
       {
        "label": "Riverbend Elementary (demo)",
        "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
       }
      ],
      "required": false
     },
     {
      "arg": "p_words",
      "kind": "long",
      "name": "p_words",
      "label": "What the plan says",
      "required": true
     },
     {
      "arg": "p_as_of",
      "kind": "date",
      "name": "p_as_of",
      "label": "As of",
      "required": true
     }
    ]
   },
   {
    "id": "attach",
    "args": {
     "p_words": null
    },
    "call": "save_facility_plan_part",
    "done": "Filed.",
    "kind": "attach",
    "label": "Attach a document",
    "fields": [
     {
      "arg": "p_part",
      "kind": "choice",
      "name": "p_part",
      "label": "Part",
      "options": [
       {
        "label": "Instructional programs, now and planned",
        "value": "programs"
       },
       {
        "label": "Age and condition of buildings and systems",
        "value": "condition"
       },
       {
        "label": "Completed capital projects",
        "value": "history"
       },
       {
        "label": "Site evaluation",
        "value": "site"
       },
       {
        "label": "Educational specifications",
        "value": "specifications"
       },
       {
        "label": "Enrollment projections and how many students each campus holds",
        "value": "enrollment"
       },
       {
        "label": "Where each campus stands on the safety standards",
        "value": "safety"
       }
      ],
      "required": true
     },
     {
      "arg": "p_location",
      "kind": "choice",
      "name": "p_location",
      "none": "The whole district",
      "label": "Campus",
      "options": [
       {
        "label": "Cypress Creek Elementary (demo)",
        "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a"
       },
       {
        "label": "Founders High (demo)",
        "value": "99fec84f-2cb4-4784-8138-863c17516717"
       },
       {
        "label": "Lakeview Middle (demo)",
        "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3"
       },
       {
        "label": "Oak Park Middle (demo)",
        "value": "64fcc9a9-bf61-4880-886c-83eaecac53fb"
       },
       {
        "label": "Pecan Grove Elementary (demo)",
        "value": "62748a1d-f082-4455-9524-eb3210312f08"
       },
       {
        "label": "Riverbend Elementary (demo)",
        "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
       }
      ],
      "required": false
     },
     {
      "arg": "p_as_of",
      "kind": "date",
      "name": "p_as_of",
      "label": "As of",
      "required": true
     }
    ],
    "document_kind": "facility_plan"
   },
   {
    "id": "capacity",
    "args": {},
    "call": "save_campus_capacity",
    "done": "Saved.",
    "label": "Enter how many students a campus holds",
    "fields": [
     {
      "arg": "p_campus",
      "kind": "choice",
      "name": "p_campus",
      "label": "Campus",
      "options": [
       {
        "label": "Cypress Creek Elementary (demo)",
        "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a"
       },
       {
        "label": "Founders High (demo)",
        "value": "99fec84f-2cb4-4784-8138-863c17516717"
       },
       {
        "label": "Lakeview Middle (demo)",
        "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3"
       },
       {
        "label": "Oak Park Middle (demo)",
        "value": "64fcc9a9-bf61-4880-886c-83eaecac53fb"
       },
       {
        "label": "Pecan Grove Elementary (demo)",
        "value": "62748a1d-f082-4455-9524-eb3210312f08"
       },
       {
        "label": "Riverbend Elementary (demo)",
        "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
       }
      ],
      "required": true
     },
     {
      "as": "int",
      "arg": "p_students",
      "kind": "number",
      "name": "p_students",
      "label": "Students",
      "required": true
     },
     {
      "arg": "p_counted_on",
      "kind": "date",
      "name": "p_counted_on",
      "label": "Worked out on",
      "required": true
     },
     {
      "arg": "p_source",
      "kind": "text",
      "name": "p_source",
      "label": "Where the figure is from",
      "required": true
     }
    ]
   },
   {
    "id": "board",
    "args": {},
    "call": "record_plan_presentation",
    "done": "Recorded, with what was missing that day.",
    "label": "Record that the Board saw it",
    "fields": [
     {
      "arg": "p_on",
      "kind": "date",
      "name": "p_on",
      "label": "Day",
      "required": true
     },
     {
      "arg": "p_note",
      "kind": "text",
      "name": "p_note",
      "label": "Note",
      "required": false
     }
    ]
   }
  ],
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "mhistory",
      "tone": "bad",
      "title": "Completed capital projects",
      "detail": "K12 Stack fills this from Projects. Add earlier work.",
      "status": "Missing"
     },
     {
      "id": "mspecifications",
      "tone": "bad",
      "title": "Educational specifications",
      "detail": "The district's own, by kind of campus.",
      "status": "Missing"
     },
     {
      "id": "msafety",
      "tone": "bad",
      "title": "Where each campus stands on the safety standards",
      "detail": "Which standards are met and which are not, for each campus.",
      "status": "Missing"
     }
    ],
    "empty": "Every part has something on file.",
    "title": "Missing"
   },
   {
    "rows": [
     {
      "id": "5735e08d-ce07-487f-ac59-76970b4d9967",
      "body": "Every elementary campus teaches prekindergarten to grade 5, with dual language at two. Career and technical programs are at the high school, with health science to be added in two years. Made up for the demo.",
      "title": "The whole district",
      "detail": "As of Sep 24, 2026",
      "actions": [
       {
        "id": "drop",
        "args": {
         "p_id": "5735e08d-ce07-487f-ac59-76970b4d9967"
        },
        "call": "remove_facility_plan_part",
        "done": "Taken out.",
        "label": "Take it out",
        "style": "destructive",
        "fields": [],
        "confirm": "Take this out of the plan?"
       }
      ]
     }
    ],
    "empty": "What is taught in each building and what is coming.",
    "title": "Instructional programs, now and planned"
   },
   {
    "rows": [
     {
      "id": "cc4338554-2c0d-4107-8969-d8a1cc5107d3",
      "tone": "bad",
      "title": "Lakeview Middle (demo)",
      "value": "34 of 100",
      "detail": "1 inspection failing · 1 piece of equipment past its life",
      "status": "From Maintenance, today"
     },
     {
      "id": "c99fec84f-2cb4-4784-8138-863c17516717",
      "tone": "bad",
      "title": "Founders High (demo)",
      "value": "42 of 100",
      "detail": "1 inspection failing · 0 pieces of equipment past their life",
      "status": "From Maintenance, today"
     },
     {
      "id": "c3283ff05-984b-4b2c-88f0-7b6ea8765e6a",
      "tone": "bad",
      "title": "Cypress Creek Elementary (demo)",
      "value": "46 of 100",
      "detail": "0 inspections failing · 1 piece of equipment past its life",
      "status": "From Maintenance, today"
     },
     {
      "id": "c03c57036-50b7-4809-885e-6fb75251d2f3",
      "tone": "warn",
      "title": "Riverbend Elementary (demo)",
      "value": "50 of 100",
      "detail": "0 inspections failing · 0 pieces of equipment past their life",
      "status": "From Maintenance, today"
     },
     {
      "id": "c64fcc9a9-bf61-4880-886c-83eaecac53fb",
      "tone": "ok",
      "title": "Oak Park Middle (demo)",
      "value": "73 of 100",
      "detail": "0 inspections failing · 0 pieces of equipment past their life",
      "status": "From Maintenance, today"
     },
     {
      "id": "c62748a1d-f082-4455-9524-eb3210312f08",
      "tone": "ok",
      "title": "Pecan Grove Elementary (demo)",
      "value": "82 of 100",
      "detail": "0 inspections failing · 0 pieces of equipment past their life",
      "status": "From Maintenance, today"
     }
    ],
    "empty": "K12 Stack fills this from Maintenance. Add what an assessment found.",
    "title": "Age and condition of buildings and systems"
   },
   {
    "rows": [],
    "empty": "K12 Stack fills this from Projects. Add earlier work.",
    "title": "Completed capital projects"
   },
   {
    "rows": [
     {
      "id": "bc25fce0-7d94-4925-b6a0-9f3fbd1ad57d",
      "body": "Riverbend sits on 12 acres with one shared drive. Drainage is good. The north lot floods in a hard rain. Made up for the demo.",
      "title": "Riverbend Elementary (demo)",
      "detail": "As of Aug 25, 2026",
      "actions": [
       {
        "id": "drop",
        "args": {
         "p_id": "bc25fce0-7d94-4925-b6a0-9f3fbd1ad57d"
        },
        "call": "remove_facility_plan_part",
        "done": "Taken out.",
        "label": "Take it out",
        "style": "destructive",
        "fields": [],
        "confirm": "Take this out of the plan?"
       }
      ]
     }
    ],
    "empty": "Each site: size, drainage, access, traffic and utilities.",
    "title": "Site evaluation"
   },
   {
    "rows": [],
    "empty": "The district's own, by kind of campus.",
    "title": "Educational specifications"
   },
   {
    "rows": [
     {
      "id": "k62748a1d-f082-4455-9524-eb3210312f08",
      "tone": "bad",
      "title": "Pecan Grove Elementary (demo)",
      "value": "431 of 420",
      "detail": "Holds 420, Architect's count of rooms (synthetic)",
      "status": "103% full"
     },
     {
      "id": "k3283ff05-984b-4b2c-88f0-7b6ea8765e6a",
      "tone": "warn",
      "title": "Cypress Creek Elementary (demo)",
      "value": "459 of 480",
      "detail": "Holds 480, Architect's count of rooms (synthetic)",
      "status": "96% full"
     },
     {
      "id": "k03c57036-50b7-4809-885e-6fb75251d2f3",
      "tone": "ok",
      "title": "Riverbend Elementary (demo)",
      "value": "499 of 560",
      "detail": "Holds 560, Architect's count of rooms (synthetic)",
      "status": "89% full"
     },
     {
      "id": "k99fec84f-2cb4-4784-8138-863c17516717",
      "tone": "ok",
      "title": "Founders High (demo)",
      "value": "936 of 1100",
      "detail": "Holds 1,100, Architect's count of rooms (synthetic)",
      "status": "85% full"
     },
     {
      "id": "kc4338554-2c0d-4107-8969-d8a1cc5107d3",
      "tone": "ok",
      "title": "Lakeview Middle (demo)",
      "value": "349 of 420",
      "detail": "Holds 420, Architect's count of rooms (synthetic)",
      "status": "83% full"
     },
     {
      "id": "k64fcc9a9-bf61-4880-886c-83eaecac53fb",
      "tone": "ok",
      "title": "Oak Park Middle (demo)",
      "value": "311 of 400",
      "detail": "Holds 400, Architect's count of rooms (synthetic)",
      "status": "78% full"
     },
     {
      "id": "o2027",
      "title": "Fall 2027",
      "value": "2,969 students",
      "detail": "Between 2,963 and 2,978",
      "status": "Expected"
     },
     {
      "id": "o2028",
      "title": "Fall 2028",
      "value": "2,974 students",
      "detail": "Between 2,963 and 2,993",
      "status": "Expected"
     },
     {
      "id": "o2029",
      "title": "Fall 2029",
      "value": "2,942 students",
      "detail": "Between 2,925 and 2,972",
      "status": "Expected"
     },
     {
      "id": "o2030",
      "title": "Fall 2030",
      "value": "2,907 students",
      "detail": "Between 2,885 and 2,946",
      "status": "Expected"
     },
     {
      "id": "o2031",
      "title": "Fall 2031",
      "value": "2,863 students",
      "detail": "Between 2,836 and 2,911",
      "status": "Expected"
     }
    ],
    "empty": "K12 Stack fills this from the enrollment outlook that Student Records shares and the capacities you enter.",
    "title": "Enrollment projections and how many students each campus holds"
   },
   {
    "rows": [],
    "empty": "Which standards are met and which are not, for each campus.",
    "title": "Where each campus stands on the safety standards"
   }
  ]
 },
 "projects/Materials": {
  "ref": "CP-DEMO1",
  "pick": {
   "ref": "CP-DEMO1",
   "label": "Project",
   "options": [
    {
     "label": "Cypress Creek roof replacement",
     "value": "CP-DEMO3"
    },
    {
     "label": "District-wide camera upgrade",
     "value": "CP-DEMO4"
    },
    {
     "label": "Lakeview Middle classroom addition",
     "value": "CP-DEMO2"
    },
    {
     "label": "Riverbend Elementary renovation",
     "value": "CP-DEMO1"
    }
   ]
  },
  "intro": "Materials that take time to arrive, and the last day each can be ordered.",
  "stack": "projects",
  "tiles": [
   {
    "label": "Being tracked",
    "value": "4"
   },
   {
    "tone": "bad",
    "label": "Need attention",
    "value": "1"
   },
   {
    "label": "Next to order",
    "value": "Dec 28, 2026"
   }
  ],
  "screen": "Materials",
  "actions": [
   {
    "id": "new",
    "args": {
     "p_project": "CP-DEMO1"
    },
    "call": "save_site_material",
    "done": "Added.",
    "label": "Add a material",
    "style": "primary",
    "fields": [
     {
      "arg": "p_item",
      "kind": "text",
      "name": "p_item",
      "label": "Material",
      "required": true
     },
     {
      "arg": "p_submittal",
      "kind": "choice",
      "name": "p_submittal",
      "none": "None",
      "label": "Submittal",
      "options": [
       {
        "label": "SUB-100, Cast-in-place concrete mix designs",
        "value": "SUB-100"
       },
       {
        "label": "SUB-101, Structural steel shop drawings",
        "value": "SUB-101"
       },
       {
        "label": "SUB-102, TPO roofing system and warranty",
        "value": "SUB-102"
       },
       {
        "label": "SUB-103, Door hardware schedule",
        "value": "SUB-103"
       },
       {
        "label": "SUB-104, Packaged rooftop units",
        "value": "SUB-104"
       },
       {
        "label": "SUB-105, Luxury vinyl tile",
        "value": "SUB-105"
       }
      ],
      "required": false
     },
     {
      "arg": "p_cc",
      "kind": "choice",
      "name": "p_cc",
      "none": "The district buys it",
      "label": "Firm",
      "options": [
       {
        "label": "Gulf Coast Builders (demo)",
        "value": "CC-100"
       }
      ],
      "required": false
     },
     {
      "arg": "p_needed_on",
      "kind": "date",
      "name": "p_needed_on",
      "label": "Needed on site",
      "required": false
     },
     {
      "as": "number",
      "arg": "p_lead_weeks",
      "kind": "number",
      "name": "p_lead_weeks",
      "label": "Weeks from order to delivery",
      "required": false
     },
     {
      "arg": "p_ordered_on",
      "kind": "date",
      "name": "p_ordered_on",
      "label": "Ordered",
      "required": false
     },
     {
      "arg": "p_expected_on",
      "kind": "date",
      "name": "p_expected_on",
      "label": "Expected",
      "required": false
     },
     {
      "arg": "p_delivered_on",
      "kind": "date",
      "name": "p_delivered_on",
      "label": "Delivered",
      "required": false
     },
     {
      "arg": "p_note",
      "kind": "long",
      "name": "p_note",
      "label": "Note",
      "required": false
     }
    ]
   }
  ],
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "686693f1-7038-4085-94c9-634832ffbd52",
      "tone": "bad",
      "facts": [
       [
        "Weeks from order to delivery",
        "18"
       ],
       [
        "Ordered",
        "Nov 3, 2026"
       ],
       [
        "Expected",
        "Mar 7, 2027"
       ],
       [
        "Note",
        "The maker moved the ship date by two weeks."
       ]
      ],
      "title": "Packaged rooftop units",
      "detail": "Gulf Coast Builders (demo) · Needed Feb 21, 2027 · SUB-104, submitted",
      "status": "Comes after it is needed",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "686693f1-7038-4085-94c9-634832ffbd52",
         "p_project": "CP-DEMO1"
        },
        "call": "save_site_material",
        "done": "Saved.",
        "label": "Change it",
        "fields": [
         {
          "arg": "p_item",
          "kind": "text",
          "name": "p_item",
          "label": "Material",
          "value": "Packaged rooftop units",
          "required": true
         },
         {
          "arg": "p_submittal",
          "kind": "choice",
          "name": "p_submittal",
          "none": "None",
          "label": "Submittal",
          "value": "SUB-104",
          "options": [
           {
            "label": "SUB-100, Cast-in-place concrete mix designs",
            "value": "SUB-100"
           },
           {
            "label": "SUB-101, Structural steel shop drawings",
            "value": "SUB-101"
           },
           {
            "label": "SUB-102, TPO roofing system and warranty",
            "value": "SUB-102"
           },
           {
            "label": "SUB-103, Door hardware schedule",
            "value": "SUB-103"
           },
           {
            "label": "SUB-104, Packaged rooftop units",
            "value": "SUB-104"
           },
           {
            "label": "SUB-105, Luxury vinyl tile",
            "value": "SUB-105"
           }
          ],
          "required": false
         },
         {
          "arg": "p_cc",
          "kind": "choice",
          "name": "p_cc",
          "none": "The district buys it",
          "label": "Firm",
          "value": "CC-100",
          "options": [
           {
            "label": "Gulf Coast Builders (demo)",
            "value": "CC-100"
           }
          ],
          "required": false
         },
         {
          "arg": "p_needed_on",
          "kind": "date",
          "name": "p_needed_on",
          "label": "Needed on site",
          "value": "2027-02-21",
          "required": false
         },
         {
          "as": "number",
          "arg": "p_lead_weeks",
          "kind": "number",
          "name": "p_lead_weeks",
          "label": "Weeks from order to delivery",
          "value": "18",
          "required": false
         },
         {
          "arg": "p_ordered_on",
          "kind": "date",
          "name": "p_ordered_on",
          "label": "Ordered",
          "value": "2026-11-03",
          "required": false
         },
         {
          "arg": "p_expected_on",
          "kind": "date",
          "name": "p_expected_on",
          "label": "Expected",
          "value": "2027-03-07",
          "required": false
         },
         {
          "arg": "p_delivered_on",
          "kind": "date",
          "name": "p_delivered_on",
          "label": "Delivered",
          "required": false
         },
         {
          "arg": "p_note",
          "kind": "long",
          "name": "p_note",
          "label": "Note",
          "value": "The maker moved the ship date by two weeks.",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "e3e5246e-abd5-4107-a904-49b4895cb4fc",
      "tone": "warn",
      "facts": [
       [
        "Order by",
        "Dec 28, 2026"
       ],
       [
        "Weeks from order to delivery",
        "10"
       ]
      ],
      "title": "Door hardware for the secure vestibule",
      "detail": "Gulf Coast Builders (demo) · Needed Mar 8, 2027 · SUB-103, submitted",
      "status": "Order within two weeks",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "e3e5246e-abd5-4107-a904-49b4895cb4fc",
         "p_project": "CP-DEMO1"
        },
        "call": "save_site_material",
        "done": "Saved.",
        "label": "Change it",
        "fields": [
         {
          "arg": "p_item",
          "kind": "text",
          "name": "p_item",
          "label": "Material",
          "value": "Door hardware for the secure vestibule",
          "required": true
         },
         {
          "arg": "p_submittal",
          "kind": "choice",
          "name": "p_submittal",
          "none": "None",
          "label": "Submittal",
          "value": "SUB-103",
          "options": [
           {
            "label": "SUB-100, Cast-in-place concrete mix designs",
            "value": "SUB-100"
           },
           {
            "label": "SUB-101, Structural steel shop drawings",
            "value": "SUB-101"
           },
           {
            "label": "SUB-102, TPO roofing system and warranty",
            "value": "SUB-102"
           },
           {
            "label": "SUB-103, Door hardware schedule",
            "value": "SUB-103"
           },
           {
            "label": "SUB-104, Packaged rooftop units",
            "value": "SUB-104"
           },
           {
            "label": "SUB-105, Luxury vinyl tile",
            "value": "SUB-105"
           }
          ],
          "required": false
         },
         {
          "arg": "p_cc",
          "kind": "choice",
          "name": "p_cc",
          "none": "The district buys it",
          "label": "Firm",
          "value": "CC-100",
          "options": [
           {
            "label": "Gulf Coast Builders (demo)",
            "value": "CC-100"
           }
          ],
          "required": false
         },
         {
          "arg": "p_needed_on",
          "kind": "date",
          "name": "p_needed_on",
          "label": "Needed on site",
          "value": "2027-03-08",
          "required": false
         },
         {
          "as": "number",
          "arg": "p_lead_weeks",
          "kind": "number",
          "name": "p_lead_weeks",
          "label": "Weeks from order to delivery",
          "value": "10",
          "required": false
         },
         {
          "arg": "p_ordered_on",
          "kind": "date",
          "name": "p_ordered_on",
          "label": "Ordered",
          "required": false
         },
         {
          "arg": "p_expected_on",
          "kind": "date",
          "name": "p_expected_on",
          "label": "Expected",
          "required": false
         },
         {
          "arg": "p_delivered_on",
          "kind": "date",
          "name": "p_delivered_on",
          "label": "Delivered",
          "required": false
         },
         {
          "arg": "p_note",
          "kind": "long",
          "name": "p_note",
          "label": "Note",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "fc78604c-644a-4570-9784-210703143aa5",
      "tone": "",
      "facts": [
       [
        "Weeks from order to delivery",
        "5"
       ],
       [
        "Ordered",
        "Dec 13, 2026"
       ],
       [
        "Expected",
        "Jan 16, 2027"
       ]
      ],
      "title": "Luxury vinyl tile",
      "detail": "Gulf Coast Builders (demo) · Needed Feb 1, 2027 · SUB-105, approved",
      "status": "Ordered",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "fc78604c-644a-4570-9784-210703143aa5",
         "p_project": "CP-DEMO1"
        },
        "call": "save_site_material",
        "done": "Saved.",
        "label": "Change it",
        "fields": [
         {
          "arg": "p_item",
          "kind": "text",
          "name": "p_item",
          "label": "Material",
          "value": "Luxury vinyl tile",
          "required": true
         },
         {
          "arg": "p_submittal",
          "kind": "choice",
          "name": "p_submittal",
          "none": "None",
          "label": "Submittal",
          "value": "SUB-105",
          "options": [
           {
            "label": "SUB-100, Cast-in-place concrete mix designs",
            "value": "SUB-100"
           },
           {
            "label": "SUB-101, Structural steel shop drawings",
            "value": "SUB-101"
           },
           {
            "label": "SUB-102, TPO roofing system and warranty",
            "value": "SUB-102"
           },
           {
            "label": "SUB-103, Door hardware schedule",
            "value": "SUB-103"
           },
           {
            "label": "SUB-104, Packaged rooftop units",
            "value": "SUB-104"
           },
           {
            "label": "SUB-105, Luxury vinyl tile",
            "value": "SUB-105"
           }
          ],
          "required": false
         },
         {
          "arg": "p_cc",
          "kind": "choice",
          "name": "p_cc",
          "none": "The district buys it",
          "label": "Firm",
          "value": "CC-100",
          "options": [
           {
            "label": "Gulf Coast Builders (demo)",
            "value": "CC-100"
           }
          ],
          "required": false
         },
         {
          "arg": "p_needed_on",
          "kind": "date",
          "name": "p_needed_on",
          "label": "Needed on site",
          "value": "2027-02-01",
          "required": false
         },
         {
          "as": "number",
          "arg": "p_lead_weeks",
          "kind": "number",
          "name": "p_lead_weeks",
          "label": "Weeks from order to delivery",
          "value": "5",
          "required": false
         },
         {
          "arg": "p_ordered_on",
          "kind": "date",
          "name": "p_ordered_on",
          "label": "Ordered",
          "value": "2026-12-13",
          "required": false
         },
         {
          "arg": "p_expected_on",
          "kind": "date",
          "name": "p_expected_on",
          "label": "Expected",
          "value": "2027-01-16",
          "required": false
         },
         {
          "arg": "p_delivered_on",
          "kind": "date",
          "name": "p_delivered_on",
          "label": "Delivered",
          "required": false
         },
         {
          "arg": "p_note",
          "kind": "long",
          "name": "p_note",
          "label": "Note",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "900536ca-41b9-46e2-9f34-6d46b06146a6",
      "tone": "ok",
      "facts": [
       [
        "Weeks from order to delivery",
        "12"
       ],
       [
        "Ordered",
        "Aug 15, 2026"
       ],
       [
        "Expected",
        "Nov 19, 2026"
       ],
       [
        "Delivered",
        "Nov 18, 2026"
       ]
      ],
      "title": "Structural steel",
      "detail": "Gulf Coast Builders (demo) · Needed Nov 23, 2026 · SUB-101, approved as noted",
      "status": "Delivered",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "900536ca-41b9-46e2-9f34-6d46b06146a6",
         "p_project": "CP-DEMO1"
        },
        "call": "save_site_material",
        "done": "Saved.",
        "label": "Change it",
        "fields": [
         {
          "arg": "p_item",
          "kind": "text",
          "name": "p_item",
          "label": "Material",
          "value": "Structural steel",
          "required": true
         },
         {
          "arg": "p_submittal",
          "kind": "choice",
          "name": "p_submittal",
          "none": "None",
          "label": "Submittal",
          "value": "SUB-101",
          "options": [
           {
            "label": "SUB-100, Cast-in-place concrete mix designs",
            "value": "SUB-100"
           },
           {
            "label": "SUB-101, Structural steel shop drawings",
            "value": "SUB-101"
           },
           {
            "label": "SUB-102, TPO roofing system and warranty",
            "value": "SUB-102"
           },
           {
            "label": "SUB-103, Door hardware schedule",
            "value": "SUB-103"
           },
           {
            "label": "SUB-104, Packaged rooftop units",
            "value": "SUB-104"
           },
           {
            "label": "SUB-105, Luxury vinyl tile",
            "value": "SUB-105"
           }
          ],
          "required": false
         },
         {
          "arg": "p_cc",
          "kind": "choice",
          "name": "p_cc",
          "none": "The district buys it",
          "label": "Firm",
          "value": "CC-100",
          "options": [
           {
            "label": "Gulf Coast Builders (demo)",
            "value": "CC-100"
           }
          ],
          "required": false
         },
         {
          "arg": "p_needed_on",
          "kind": "date",
          "name": "p_needed_on",
          "label": "Needed on site",
          "value": "2026-11-23",
          "required": false
         },
         {
          "as": "number",
          "arg": "p_lead_weeks",
          "kind": "number",
          "name": "p_lead_weeks",
          "label": "Weeks from order to delivery",
          "value": "12",
          "required": false
         },
         {
          "arg": "p_ordered_on",
          "kind": "date",
          "name": "p_ordered_on",
          "label": "Ordered",
          "value": "2026-08-15",
          "required": false
         },
         {
          "arg": "p_expected_on",
          "kind": "date",
          "name": "p_expected_on",
          "label": "Expected",
          "value": "2026-11-19",
          "required": false
         },
         {
          "arg": "p_delivered_on",
          "kind": "date",
          "name": "p_delivered_on",
          "label": "Delivered",
          "value": "2026-11-18",
          "required": false
         },
         {
          "arg": "p_note",
          "kind": "long",
          "name": "p_note",
          "label": "Note",
          "required": false
         }
        ]
       }
      ]
     }
    ],
    "empty": "No materials yet.",
    "title": "Materials"
   }
  ]
 },
 "projects/Project cash": {
  "ref": null,
  "note": "Bonds not sold yet are not counted. This is not in the general fund's cash flow.",
  "chart": {
   "x": [
    "Dec 26",
    "Jan 27",
    "Feb 27",
    "Mar 27",
    "Apr 27",
    "May 27",
    "Jun 27",
    "Jul 27",
    "Aug 27",
    "Sep 27",
    "Oct 27",
    "Nov 27",
    "Dec 27",
    "Jan 28"
   ],
   "kind": "bar",
   "unit": "money",
   "title": "Expected each month, every open project",
   "series": [
    {
     "name": "Expected",
     "values": [
      418093,
      1007794,
      1446292,
      1948591,
      2380663,
      2730422,
      2990796,
      3159883,
      3240687,
      3240442,
      3237679,
      3238292,
      3174896,
      3049536
     ]
    }
   ]
  },
  "intro": "What the open projects expect to spend each month, beside the bond money sold so far. Budgets that are not spent yet are spread to a month past completion; type a month to replace its share.",
  "stack": "projects",
  "tiles": [
   {
    "label": "Bond money sold",
    "value": "$79 million"
   },
   {
    "label": "Spent so far",
    "value": "$12.63 million"
   },
   {
    "label": "Expected, next 12 months",
    "value": "$29.04 million"
   },
   {
    "label": "Money sold so far lasts until",
    "value": "Past every open project"
   }
  ],
  "screen": "Project cash",
  "actions": [],
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "CP-DEMO42026-12-01",
      "title": "December 2026",
      "value": "$117,500",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2026-12-01",
         "p_project": "CP-DEMO4"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "117500",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO42027-01-01",
      "title": "January 2027",
      "value": "$117,500",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-01-01",
         "p_project": "CP-DEMO4"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "117500",
          "required": false
         }
        ]
       }
      ]
     }
    ],
    "empty": "Nothing is left to spend.",
    "title": "District-wide camera upgrade",
    "footer": "Closeout · Done Dec 3, 2026"
   },
   {
    "rows": [
     {
      "id": "CP-DEMO32026-12-01",
      "title": "December 2026",
      "value": "$68,031",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2026-12-01",
         "p_project": "CP-DEMO3"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "68031",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO32027-01-01",
      "title": "January 2027",
      "value": "$197,435",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-01-01",
         "p_project": "CP-DEMO3"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "197435",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO32027-02-01",
      "title": "February 2027",
      "value": "$307,512",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-02-01",
         "p_project": "CP-DEMO3"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "307512",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO32027-03-01",
      "title": "March 2027",
      "value": "$387,488",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-03-01",
         "p_project": "CP-DEMO3"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "387488",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO32027-04-01",
      "title": "April 2027",
      "value": "$429,534",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-04-01",
         "p_project": "CP-DEMO3"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "429534",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO32027-05-01",
      "title": "May 2027",
      "value": "$429,534",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-05-01",
         "p_project": "CP-DEMO3"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "429534",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO32027-06-01",
      "title": "June 2027",
      "value": "$387,488",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-06-01",
         "p_project": "CP-DEMO3"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "387488",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO32027-07-01",
      "title": "July 2027",
      "value": "$307,512",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-07-01",
         "p_project": "CP-DEMO3"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "307512",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO32027-08-01",
      "title": "August 2027",
      "value": "$197,435",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-08-01",
         "p_project": "CP-DEMO3"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "197435",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO32027-09-01",
      "title": "September 2027",
      "value": "$68,031",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-09-01",
         "p_project": "CP-DEMO3"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "68031",
          "required": false
         }
        ]
       }
      ]
     }
    ],
    "empty": "Nothing is left to spend.",
    "title": "Cypress Creek roof replacement",
    "footer": "Procurement · Done Aug 30, 2027"
   },
   {
    "rows": [
     {
      "id": "CP-DEMO12026-12-01",
      "title": "December 2026",
      "value": "$162,892",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2026-12-01",
         "p_project": "CP-DEMO1"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "162892",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO12027-01-01",
      "title": "January 2027",
      "value": "$484,665",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-01-01",
         "p_project": "CP-DEMO1"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "484665",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO12027-02-01",
      "title": "February 2027",
      "value": "$794,503",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-02-01",
         "p_project": "CP-DEMO1"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "794503",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO12027-03-01",
      "title": "March 2027",
      "value": "$1.08 million",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-03-01",
         "p_project": "CP-DEMO1"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "1084779",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO12027-04-01",
      "title": "April 2027",
      "value": "$1.35 million",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-04-01",
         "p_project": "CP-DEMO1"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "1348343",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO12027-05-01",
      "title": "May 2027",
      "value": "$1.58 million",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-05-01",
         "p_project": "CP-DEMO1"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "1578707",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO12027-06-01",
      "title": "June 2027",
      "value": "$1.77 million",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-06-01",
         "p_project": "CP-DEMO1"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "1770198",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO12027-07-01",
      "title": "July 2027",
      "value": "$1.92 million",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-07-01",
         "p_project": "CP-DEMO1"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "1918101",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO12027-08-01",
      "title": "August 2027",
      "value": "$2.02 million",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-08-01",
         "p_project": "CP-DEMO1"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "2018774",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO12027-09-01",
      "title": "September 2027",
      "value": "$2.07 million",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-09-01",
         "p_project": "CP-DEMO1"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "2069737",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO12027-10-01",
      "title": "October 2027",
      "value": "$2.07 million",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-10-01",
         "p_project": "CP-DEMO1"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "2069737",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO12027-11-01",
      "title": "November 2027",
      "value": "$2.02 million",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-11-01",
         "p_project": "CP-DEMO1"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "2018774",
          "required": false
         }
        ]
       }
      ]
     }
    ],
    "empty": "Nothing is left to spend.",
    "title": "Riverbend Elementary renovation",
    "footer": "Construction · Done Jun 15, 2028"
   },
   {
    "rows": [
     {
      "id": "CP-DEMO22026-12-01",
      "title": "December 2026",
      "value": "$69,670",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2026-12-01",
         "p_project": "CP-DEMO2"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "69670",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO22027-01-01",
      "title": "January 2027",
      "value": "$208,194",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-01-01",
         "p_project": "CP-DEMO2"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "208194",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO22027-02-01",
      "title": "February 2027",
      "value": "$344,277",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-02-01",
         "p_project": "CP-DEMO2"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "344277",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO22027-03-01",
      "title": "March 2027",
      "value": "$476,324",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-03-01",
         "p_project": "CP-DEMO2"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "476324",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO22027-04-01",
      "title": "April 2027",
      "value": "$602,786",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-04-01",
         "p_project": "CP-DEMO2"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "602786",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO22027-05-01",
      "title": "May 2027",
      "value": "$722,181",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-05-01",
         "p_project": "CP-DEMO2"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "722181",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO22027-06-01",
      "title": "June 2027",
      "value": "$833,110",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-06-01",
         "p_project": "CP-DEMO2"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "833110",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO22027-07-01",
      "title": "July 2027",
      "value": "$934,270",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-07-01",
         "p_project": "CP-DEMO2"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "934270",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO22027-08-01",
      "title": "August 2027",
      "value": "$1.02 million",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-08-01",
         "p_project": "CP-DEMO2"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "1024478",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO22027-09-01",
      "title": "September 2027",
      "value": "$1.1 million",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-09-01",
         "p_project": "CP-DEMO2"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "1102674",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO22027-10-01",
      "title": "October 2027",
      "value": "$1.17 million",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-10-01",
         "p_project": "CP-DEMO2"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "1167942",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "CP-DEMO22027-11-01",
      "title": "November 2027",
      "value": "$1.22 million",
      "actions": [
       {
        "id": "set",
        "args": {
         "p_month": "2027-11-01",
         "p_project": "CP-DEMO2"
        },
        "call": "save_project_cash",
        "done": "Saved.",
        "label": "Type this month",
        "fields": [
         {
          "as": "number",
          "arg": "p_amount",
          "help": "Leave it blank to spread it again.",
          "kind": "number",
          "name": "p_amount",
          "label": "Expected that month",
          "value": "1219518",
          "required": false
         }
        ]
       }
      ]
     }
    ],
    "empty": "Nothing is left to spend.",
    "title": "Lakeview Middle classroom addition",
    "footer": "Design · Done Mar 2, 2029"
   }
  ]
 },
 "projects/Schedule": {
  "ref": "CP-DEMO1",
  "pick": {
   "ref": "CP-DEMO1",
   "label": "Project",
   "options": [
    {
     "label": "Cypress Creek roof replacement",
     "value": "CP-DEMO3"
    },
    {
     "label": "District-wide camera upgrade",
     "value": "CP-DEMO4"
    },
    {
     "label": "Lakeview Middle classroom addition",
     "value": "CP-DEMO2"
    },
    {
     "label": "Riverbend Elementary renovation",
     "value": "CP-DEMO1"
    }
   ]
  },
  "chart": {
   "to": "2028-07-24",
   "bars": [
    {
     "to": "2026-06-06",
     "was": "2026-06-06",
     "done": 100,
     "from": "2026-06-06",
     "tone": "ok",
     "label": "Notice to proceed",
     "point": true
    },
    {
     "to": "2026-07-21",
     "was": "2026-07-21",
     "done": 100,
     "from": "2026-06-13",
     "tone": "ok",
     "label": "Remove hazardous materials, wing A",
     "point": false
    },
    {
     "to": "2026-08-30",
     "was": "2026-08-30",
     "done": 100,
     "from": "2026-07-16",
     "tone": "ok",
     "label": "Demolition, wing A",
     "point": false
    },
    {
     "to": "2026-10-04",
     "was": "2026-10-04",
     "done": 100,
     "from": "2026-08-25",
     "tone": "ok",
     "label": "Underslab plumbing",
     "point": false
    },
    {
     "to": "2026-11-18",
     "was": "2026-11-18",
     "done": 100,
     "from": "2026-09-24",
     "tone": "ok",
     "label": "Metal studs and framing",
     "point": false
    },
    {
     "to": "2027-01-12",
     "was": "2026-12-19",
     "done": 0,
     "from": "2027-01-12",
     "tone": "warn",
     "label": "Rooftop air handlers delivered",
     "point": true
    },
    {
     "to": "2027-01-31",
     "was": "2027-01-07",
     "done": 52,
     "from": "2026-11-03",
     "tone": "warn",
     "label": "Ductwork and overhead rough-in",
     "point": false
    },
    {
     "to": "2027-02-09",
     "was": "2027-01-16",
     "done": 0,
     "from": "2027-02-09",
     "tone": "warn",
     "label": "Electrical gear energized",
     "point": true
    },
    {
     "to": "2027-03-19",
     "was": "2027-02-23",
     "done": 0,
     "from": "2027-01-21",
     "tone": "warn",
     "label": "Drywall and paint, wing A",
     "point": false
    },
    {
     "to": "2027-04-18",
     "was": "2027-03-25",
     "done": 0,
     "from": "2027-03-07",
     "tone": "warn",
     "label": "Flooring and casework, wing A",
     "point": false
    },
    {
     "to": "2027-04-26",
     "was": "2027-04-02",
     "done": 0,
     "from": "2027-04-26",
     "tone": "warn",
     "label": "Students move into wing A",
     "point": true
    },
    {
     "to": "2027-06-15",
     "was": "2027-05-22",
     "done": 0,
     "from": "2027-05-01",
     "tone": "warn",
     "label": "Demolition, wing B",
     "point": false
    },
    {
     "to": "2027-09-28",
     "was": "2027-09-04",
     "done": 0,
     "from": "2027-06-10",
     "tone": "warn",
     "label": "Framing and rough-in, wing B",
     "point": false
    },
    {
     "to": "2028-01-26",
     "was": "2028-01-02",
     "done": 0,
     "from": "2027-09-23",
     "tone": "warn",
     "label": "Finishes, wing B",
     "point": false
    }
   ],
   "from": "2026-06-06",
   "kind": "timeline",
   "title": "Key dates and the work around them",
   "today": "2026-12-24"
  },
  "intro": "Riverbend schedule, update 2 (synthetic).xml, as of Dec 19, 2026, from Microsoft Project. 20 tasks.",
  "stack": "projects",
  "tiles": [
   {
    "tone": "bad",
    "label": "The schedule finishes",
    "value": "Jul 24, 2028"
   },
   {
    "label": "Completion on the project",
    "value": "Jun 15, 2028",
    "detail": "39 days past it"
   },
   {
    "tone": "ok",
    "label": "Late today",
    "value": "0",
    "detail": "Past their finish and not done"
   },
   {
    "label": "Next key date",
    "value": "Jan 12, 2027",
    "detail": "Rooftop air handlers delivered"
   }
  ],
  "screen": "Schedule",
  "search": {
   "prompt": "Find a task"
  },
  "actions": [
   {
    "id": "load",
    "args": {
     "p_project": "CP-DEMO1"
    },
    "call": "load_schedule",
    "done": "{say}",
    "kind": "textfile",
    "label": "Load a newer schedule",
    "style": "primary",
    "accept": ".xml,.xer",
    "fields": [
     {
      "arg": "p_as_of",
      "kind": "date",
      "name": "p_as_of",
      "label": "The day it was drawn up",
      "required": true
     }
    ],
    "file_label": "Schedule file"
   }
  ],
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "2",
      "tone": "ok",
      "facts": [
       [
        "First date",
        "Jun 6, 2026"
       ],
       [
        "Moved",
        "On its first date"
       ],
       [
        "On the critical path",
        "Yes"
       ]
      ],
      "title": "Notice to proceed",
      "value": "Jun 6, 2026",
      "detail": "1.1 · 100% done",
      "status": "Done",
      "actions": [
       {
        "id": "key",
        "args": {
         "p_ref": "2",
         "p_project": "CP-DEMO1"
        },
        "call": "mark_key_date",
        "done": "Marked.",
        "label": "Mark as a key date",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why it matters",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "7",
      "tone": "warn",
      "facts": [
       [
        "First date",
        "Dec 19, 2026"
       ],
       [
        "Moved",
        "24 days later"
       ],
       [
        "On the critical path",
        "Yes"
       ]
      ],
      "title": "Rooftop air handlers delivered",
      "value": "Jan 12, 2027",
      "detail": "1.6 · 0% done",
      "status": "24 days later",
      "actions": [
       {
        "id": "key",
        "args": {
         "p_ref": "7",
         "p_project": "CP-DEMO1"
        },
        "call": "mark_key_date",
        "done": "Marked.",
        "label": "Mark as a key date",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why it matters",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "9",
      "tone": "warn",
      "facts": [
       [
        "First date",
        "Jan 16, 2027"
       ],
       [
        "Moved",
        "24 days later"
       ],
       [
        "On the critical path",
        "Yes"
       ]
      ],
      "title": "Electrical gear energized",
      "value": "Feb 9, 2027",
      "detail": "1.8 · 0% done",
      "status": "24 days later",
      "actions": [
       {
        "id": "key",
        "args": {
         "p_ref": "9",
         "p_project": "CP-DEMO1"
        },
        "call": "mark_key_date",
        "done": "Marked.",
        "label": "Mark as a key date",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why it matters",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "12",
      "tone": "warn",
      "facts": [
       [
        "First date",
        "Apr 2, 2027"
       ],
       [
        "Moved",
        "24 days later"
       ],
       [
        "On the critical path",
        "Yes"
       ]
      ],
      "title": "Students move into wing A",
      "value": "Apr 26, 2027",
      "detail": "1.11 · 0% done · The bell schedule and buses change this day",
      "status": "24 days later",
      "actions": [
       {
        "id": "off",
        "args": {
         "p_off": true,
         "p_ref": "12",
         "p_project": "CP-DEMO1"
        },
        "call": "mark_key_date",
        "done": "Taken off.",
        "label": "Take off key dates",
        "fields": []
       }
      ]
     },
     {
      "id": "18",
      "tone": "warn",
      "facts": [
       [
        "First date",
        "Jan 17, 2028"
       ],
       [
        "Moved",
        "24 days later"
       ],
       [
        "On the critical path",
        "Yes"
       ]
      ],
      "title": "Fire marshal's inspection",
      "value": "Feb 10, 2028",
      "detail": "2.5 · 0% done",
      "status": "24 days later",
      "actions": [
       {
        "id": "key",
        "args": {
         "p_ref": "18",
         "p_project": "CP-DEMO1"
        },
        "call": "mark_key_date",
        "done": "Marked.",
        "label": "Mark as a key date",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why it matters",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "19",
      "tone": "warn",
      "facts": [
       [
        "First date",
        "May 31, 2028"
       ],
       [
        "Moved",
        "24 days later"
       ],
       [
        "On the critical path",
        "Yes"
       ]
      ],
      "title": "Substantial completion",
      "value": "Jun 24, 2028",
      "detail": "2.6 · 0% done",
      "status": "24 days later",
      "actions": [
       {
        "id": "key",
        "args": {
         "p_ref": "19",
         "p_project": "CP-DEMO1"
        },
        "call": "mark_key_date",
        "done": "Marked.",
        "label": "Mark as a key date",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why it matters",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "20",
      "tone": "warn",
      "facts": [
       [
        "First date",
        "Jun 30, 2028"
       ],
       [
        "Moved",
        "24 days later"
       ]
      ],
      "title": "Final completion",
      "value": "Jul 24, 2028",
      "detail": "2.7 · 0% done",
      "status": "24 days later",
      "actions": [
       {
        "id": "key",
        "args": {
         "p_ref": "20",
         "p_project": "CP-DEMO1"
        },
        "call": "mark_key_date",
        "done": "Marked.",
        "label": "Mark as a key date",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why it matters",
          "required": false
         }
        ]
       }
      ]
     }
    ],
    "empty": "None yet. Find a task and mark it as a key date.",
    "title": "Key dates"
   },
   {
    "rows": [],
    "empty": "Nothing is late.",
    "title": "Late today"
   },
   {
    "rows": [
     {
      "id": "7",
      "tone": "warn",
      "facts": [
       [
        "First date",
        "Dec 19, 2026"
       ],
       [
        "Moved",
        "24 days later"
       ],
       [
        "On the critical path",
        "Yes"
       ]
      ],
      "title": "Rooftop air handlers delivered",
      "value": "Jan 12, 2027",
      "detail": "1.6 · 0% done",
      "status": "24 days later",
      "actions": [
       {
        "id": "key",
        "args": {
         "p_ref": "7",
         "p_project": "CP-DEMO1"
        },
        "call": "mark_key_date",
        "done": "Marked.",
        "label": "Mark as a key date",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why it matters",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "8",
      "tone": "warn",
      "facts": [
       [
        "First date",
        "Jan 7, 2027"
       ],
       [
        "Moved",
        "24 days later"
       ],
       [
        "On the critical path",
        "Yes"
       ]
      ],
      "title": "Ductwork and overhead rough-in",
      "value": "Jan 31, 2027",
      "detail": "1.7 · Starts Nov 3, 2026 · 52% done",
      "status": "24 days later",
      "actions": [
       {
        "id": "key",
        "args": {
         "p_ref": "8",
         "p_project": "CP-DEMO1"
        },
        "call": "mark_key_date",
        "done": "Marked.",
        "label": "Mark as a key date",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why it matters",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "9",
      "tone": "warn",
      "facts": [
       [
        "First date",
        "Jan 16, 2027"
       ],
       [
        "Moved",
        "24 days later"
       ],
       [
        "On the critical path",
        "Yes"
       ]
      ],
      "title": "Electrical gear energized",
      "value": "Feb 9, 2027",
      "detail": "1.8 · 0% done",
      "status": "24 days later",
      "actions": [
       {
        "id": "key",
        "args": {
         "p_ref": "9",
         "p_project": "CP-DEMO1"
        },
        "call": "mark_key_date",
        "done": "Marked.",
        "label": "Mark as a key date",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why it matters",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "10",
      "tone": "warn",
      "facts": [
       [
        "First date",
        "Feb 23, 2027"
       ],
       [
        "Moved",
        "24 days later"
       ],
       [
        "On the critical path",
        "Yes"
       ]
      ],
      "title": "Drywall and paint, wing A",
      "value": "Mar 19, 2027",
      "detail": "1.9 · Starts Jan 21, 2027 · 0% done",
      "status": "24 days later",
      "actions": [
       {
        "id": "key",
        "args": {
         "p_ref": "10",
         "p_project": "CP-DEMO1"
        },
        "call": "mark_key_date",
        "done": "Marked.",
        "label": "Mark as a key date",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why it matters",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "11",
      "tone": "warn",
      "facts": [
       [
        "First date",
        "Mar 25, 2027"
       ],
       [
        "Moved",
        "24 days later"
       ],
       [
        "On the critical path",
        "Yes"
       ]
      ],
      "title": "Flooring and casework, wing A",
      "value": "Apr 18, 2027",
      "detail": "1.10 · Starts Mar 7, 2027 · 0% done",
      "status": "24 days later",
      "actions": [
       {
        "id": "key",
        "args": {
         "p_ref": "11",
         "p_project": "CP-DEMO1"
        },
        "call": "mark_key_date",
        "done": "Marked.",
        "label": "Mark as a key date",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why it matters",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "12",
      "tone": "warn",
      "facts": [
       [
        "First date",
        "Apr 2, 2027"
       ],
       [
        "Moved",
        "24 days later"
       ],
       [
        "On the critical path",
        "Yes"
       ]
      ],
      "title": "Students move into wing A",
      "value": "Apr 26, 2027",
      "detail": "1.11 · 0% done · The bell schedule and buses change this day",
      "status": "24 days later",
      "actions": [
       {
        "id": "off",
        "args": {
         "p_off": true,
         "p_ref": "12",
         "p_project": "CP-DEMO1"
        },
        "call": "mark_key_date",
        "done": "Taken off.",
        "label": "Take off key dates",
        "fields": []
       }
      ]
     },
     {
      "id": "14",
      "tone": "warn",
      "facts": [
       [
        "First date",
        "May 22, 2027"
       ],
       [
        "Moved",
        "24 days later"
       ],
       [
        "On the critical path",
        "Yes"
       ]
      ],
      "title": "Demolition, wing B",
      "value": "Jun 15, 2027",
      "detail": "2.1 · Starts May 1, 2027 · 0% done",
      "status": "24 days later",
      "actions": [
       {
        "id": "key",
        "args": {
         "p_ref": "14",
         "p_project": "CP-DEMO1"
        },
        "call": "mark_key_date",
        "done": "Marked.",
        "label": "Mark as a key date",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why it matters",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "15",
      "tone": "warn",
      "facts": [
       [
        "First date",
        "Sep 4, 2027"
       ],
       [
        "Moved",
        "24 days later"
       ],
       [
        "On the critical path",
        "Yes"
       ]
      ],
      "title": "Framing and rough-in, wing B",
      "value": "Sep 28, 2027",
      "detail": "2.2 · Starts Jun 10, 2027 · 0% done",
      "status": "24 days later",
      "actions": [
       {
        "id": "key",
        "args": {
         "p_ref": "15",
         "p_project": "CP-DEMO1"
        },
        "call": "mark_key_date",
        "done": "Marked.",
        "label": "Mark as a key date",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why it matters",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "16",
      "tone": "warn",
      "facts": [
       [
        "First date",
        "Oct 19, 2027"
       ],
       [
        "Moved",
        "24 days later"
       ]
      ],
      "title": "Kitchen equipment set",
      "value": "Nov 12, 2027",
      "detail": "2.3 · Starts Oct 13, 2027 · 0% done",
      "status": "24 days later",
      "actions": [
       {
        "id": "key",
        "args": {
         "p_ref": "16",
         "p_project": "CP-DEMO1"
        },
        "call": "mark_key_date",
        "done": "Marked.",
        "label": "Mark as a key date",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why it matters",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "17",
      "tone": "warn",
      "facts": [
       [
        "First date",
        "Jan 2, 2028"
       ],
       [
        "Moved",
        "24 days later"
       ],
       [
        "On the critical path",
        "Yes"
       ]
      ],
      "title": "Finishes, wing B",
      "value": "Jan 26, 2028",
      "detail": "2.4 · Starts Sep 23, 2027 · 0% done",
      "status": "24 days later",
      "actions": [
       {
        "id": "key",
        "args": {
         "p_ref": "17",
         "p_project": "CP-DEMO1"
        },
        "call": "mark_key_date",
        "done": "Marked.",
        "label": "Mark as a key date",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why it matters",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "18",
      "tone": "warn",
      "facts": [
       [
        "First date",
        "Jan 17, 2028"
       ],
       [
        "Moved",
        "24 days later"
       ],
       [
        "On the critical path",
        "Yes"
       ]
      ],
      "title": "Fire marshal's inspection",
      "value": "Feb 10, 2028",
      "detail": "2.5 · 0% done",
      "status": "24 days later",
      "actions": [
       {
        "id": "key",
        "args": {
         "p_ref": "18",
         "p_project": "CP-DEMO1"
        },
        "call": "mark_key_date",
        "done": "Marked.",
        "label": "Mark as a key date",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why it matters",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "19",
      "tone": "warn",
      "facts": [
       [
        "First date",
        "May 31, 2028"
       ],
       [
        "Moved",
        "24 days later"
       ],
       [
        "On the critical path",
        "Yes"
       ]
      ],
      "title": "Substantial completion",
      "value": "Jun 24, 2028",
      "detail": "2.6 · 0% done",
      "status": "24 days later",
      "actions": [
       {
        "id": "key",
        "args": {
         "p_ref": "19",
         "p_project": "CP-DEMO1"
        },
        "call": "mark_key_date",
        "done": "Marked.",
        "label": "Mark as a key date",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why it matters",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "20",
      "tone": "warn",
      "facts": [
       [
        "First date",
        "Jun 30, 2028"
       ],
       [
        "Moved",
        "24 days later"
       ]
      ],
      "title": "Final completion",
      "value": "Jul 24, 2028",
      "detail": "2.7 · 0% done",
      "status": "24 days later",
      "actions": [
       {
        "id": "key",
        "args": {
         "p_ref": "20",
         "p_project": "CP-DEMO1"
        },
        "call": "mark_key_date",
        "done": "Marked.",
        "label": "Mark as a key date",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why it matters",
          "required": false
         }
        ]
       }
      ]
     }
    ],
    "empty": "Nothing has moved later.",
    "title": "Moved the most",
    "footer": "Beside the baseline in the file, or the first schedule loaded when the file has none."
   },
   {
    "rows": [
     {
      "id": "7",
      "tone": "warn",
      "facts": [
       [
        "First date",
        "Dec 19, 2026"
       ],
       [
        "Moved",
        "24 days later"
       ],
       [
        "On the critical path",
        "Yes"
       ]
      ],
      "title": "Rooftop air handlers delivered",
      "value": "Jan 12, 2027",
      "detail": "1.6 · 0% done",
      "status": "24 days later",
      "actions": [
       {
        "id": "key",
        "args": {
         "p_ref": "7",
         "p_project": "CP-DEMO1"
        },
        "call": "mark_key_date",
        "done": "Marked.",
        "label": "Mark as a key date",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why it matters",
          "required": false
         }
        ]
       }
      ]
     },
     {
      "id": "10",
      "tone": "warn",
      "facts": [
       [
        "First date",
        "Feb 23, 2027"
       ],
       [
        "Moved",
        "24 days later"
       ],
       [
        "On the critical path",
        "Yes"
       ]
      ],
      "title": "Drywall and paint, wing A",
      "value": "Mar 19, 2027",
      "detail": "1.9 · Starts Jan 21, 2027 · 0% done",
      "status": "24 days later",
      "actions": [
       {
        "id": "key",
        "args": {
         "p_ref": "10",
         "p_project": "CP-DEMO1"
        },
        "call": "mark_key_date",
        "done": "Marked.",
        "label": "Mark as a key date",
        "fields": [
         {
          "arg": "p_note",
          "kind": "text",
          "name": "p_note",
          "label": "Why it matters",
          "required": false
         }
        ]
       }
      ]
     }
    ],
    "empty": "Nothing starts in the next six weeks.",
    "title": "Coming up in six weeks"
   },
   {
    "rows": [
     {
      "id": "893ba54b-5ff5-41e4-86f7-252969f4d542",
      "title": "Riverbend schedule, update 2 (synthetic).xml",
      "value": "Finishes Jul 24, 2028",
      "detail": "As of Dec 19, 2026 · Microsoft Project · Demo Project Manager",
      "status": "Newest"
     },
     {
      "id": "8ab4bc9e-898d-4092-bbbb-3e9a5c61a77b",
      "title": "Riverbend schedule, first (synthetic).xml",
      "value": "Finishes Jun 30, 2028",
      "detail": "As of Nov 8, 2026 · Microsoft Project · Demo Project Manager"
     }
    ],
    "empty": "Nothing here.",
    "title": "Schedules loaded"
   }
  ]
 },
 "projects/Site items": {
  "ref": "CP-DEMO1",
  "pick": {
   "ref": "CP-DEMO1",
   "label": "Project",
   "options": [
    {
     "label": "Cypress Creek roof replacement",
     "value": "CP-DEMO3"
    },
    {
     "label": "District-wide camera upgrade",
     "value": "CP-DEMO4"
    },
    {
     "label": "Lakeview Middle classroom addition",
     "value": "CP-DEMO2"
    },
    {
     "label": "Riverbend Elementary renovation",
     "value": "CP-DEMO1"
    }
   ]
  },
  "intro": "What people found on the job: an observation, an issue or a punch item. One person marks it fixed and another closes it.",
  "stack": "projects",
  "tiles": [
   {
    "label": "Open",
    "value": "6"
   },
   {
    "tone": "bad",
    "label": "Late",
    "value": "2"
   },
   {
    "tone": "warn",
    "label": "Waiting for a check",
    "value": "2"
   },
   {
    "label": "Days to close, on average",
    "value": "4"
   }
  ],
  "screen": "Site items",
  "search": {
   "q": null,
   "prompt": "Find by words, room or firm"
  },
  "actions": [
   {
    "id": "new",
    "args": {
     "p_client": "{new}",
     "p_project": "CP-DEMO1"
    },
    "call": "save_field_item",
    "done": "Added.",
    "label": "Add an item",
    "style": "primary",
    "fields": [
     {
      "arg": "p_kind",
      "kind": "choice",
      "name": "p_kind",
      "label": "What is it?",
      "value": "Punch item",
      "options": [
       {
        "label": "Observation",
        "value": "Observation"
       },
       {
        "label": "Issue",
        "value": "Issue"
       },
       {
        "label": "Punch item",
        "value": "Punch item"
       }
      ],
      "required": true
     },
     {
      "arg": "p_title",
      "kind": "text",
      "name": "p_title",
      "label": "In a few words",
      "required": true
     },
     {
      "arg": "p_place",
      "help": "Building, room or area.",
      "kind": "text",
      "name": "p_place",
      "label": "Where",
      "required": false
     },
     {
      "arg": "p_detail",
      "kind": "long",
      "name": "p_detail",
      "label": "More about it",
      "required": false
     },
     {
      "arg": "p_cc",
      "kind": "choice",
      "name": "p_cc",
      "none": "The district",
      "label": "Who fixes it",
      "options": [
       {
        "label": "Gulf Coast Builders (demo)",
        "value": "CC-100"
       }
      ],
      "required": false
     },
     {
      "arg": "p_due_on",
      "kind": "date",
      "name": "p_due_on",
      "label": "Due",
      "required": false
     },
     {
      "as": "bool",
      "arg": "p_safety",
      "kind": "yesno",
      "name": "p_safety",
      "label": "Is it unsafe right now?",
      "value": "No",
      "required": false
     }
    ],
    "offline": true
   }
  ],
  "allowed": true,
  "offline": true,
  "sections": [
   {
    "rows": [
     {
      "id": "FI-104",
      "tone": "warn",
      "facts": [
       [
        "Latest note",
        "Done and cleaned up."
       ],
       [
        "Found by",
        "Demo Construction Director, Dec 17, 2026"
       ],
       [
        "Fixed by",
        "Demo Project Manager, Dec 23, 2026"
       ]
      ],
      "title": "Outlet cover is missing",
      "detail": "Punch item · Room 108, by the sink · Gulf Coast Builders (demo)",
      "status": "Fixed, needs a check",
      "actions": [
       {
        "id": "ok",
        "args": {
         "p_id": "FI-104",
         "p_ok": true
        },
        "call": "close_field_item",
        "done": "Closed.",
        "label": "It is fixed, close it",
        "style": "primary",
        "fields": [],
        "confirm": "Close this item?"
       },
       {
        "id": "back",
        "args": {
         "p_id": "FI-104",
         "p_ok": false
        },
        "call": "close_field_item",
        "done": "Sent back.",
        "label": "Send it back",
        "fields": [
         {
          "arg": "p_note",
          "kind": "long",
          "name": "p_note",
          "label": "What is still wrong",
          "required": true
         }
        ]
       },
       {
        "id": "photo",
        "args": {
         "p_ref": "FI-104",
         "p_about": "item"
        },
        "call": "add_project_file",
        "done": "Added.",
        "kind": "attach",
        "label": "Add a photo or file",
        "fields": [
         {
          "arg": "p_caption",
          "kind": "text",
          "name": "p_caption",
          "label": "What it shows",
          "required": false
         }
        ],
        "document_kind": "site_photo"
       },
       {
        "id": "drop",
        "args": {
         "p_id": "FI-104"
        },
        "call": "withdraw_field_item",
        "done": "Taken back.",
        "label": "Take it back",
        "style": "destructive",
        "fields": [
         {
          "arg": "p_reason",
          "kind": "text",
          "name": "p_reason",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "FI-103",
      "tone": "warn",
      "facts": [
       [
        "Latest note",
        "Done and cleaned up."
       ],
       [
        "Found by",
        "Demo Construction Director, Dec 17, 2026"
       ],
       [
        "Fixed by",
        "Demo Project Manager, Dec 23, 2026"
       ]
      ],
      "title": "Ceiling tile is chipped",
      "detail": "Punch item · Room 102 · Gulf Coast Builders (demo)",
      "status": "Fixed, needs a check",
      "actions": [
       {
        "id": "ok",
        "args": {
         "p_id": "FI-103",
         "p_ok": true
        },
        "call": "close_field_item",
        "done": "Closed.",
        "label": "It is fixed, close it",
        "style": "primary",
        "fields": [],
        "confirm": "Close this item?"
       },
       {
        "id": "back",
        "args": {
         "p_id": "FI-103",
         "p_ok": false
        },
        "call": "close_field_item",
        "done": "Sent back.",
        "label": "Send it back",
        "fields": [
         {
          "arg": "p_note",
          "kind": "long",
          "name": "p_note",
          "label": "What is still wrong",
          "required": true
         }
        ]
       },
       {
        "id": "photo",
        "args": {
         "p_ref": "FI-103",
         "p_about": "item"
        },
        "call": "add_project_file",
        "done": "Added.",
        "kind": "attach",
        "label": "Add a photo or file",
        "fields": [
         {
          "arg": "p_caption",
          "kind": "text",
          "name": "p_caption",
          "label": "What it shows",
          "required": false
         }
        ],
        "document_kind": "site_photo"
       },
       {
        "id": "drop",
        "args": {
         "p_id": "FI-103"
        },
        "call": "withdraw_field_item",
        "done": "Taken back.",
        "label": "Take it back",
        "style": "destructive",
        "fields": [
         {
          "arg": "p_reason",
          "kind": "text",
          "name": "p_reason",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     }
    ],
    "empty": "Nothing is waiting for a check.",
    "title": "Waiting for a check"
   },
   {
    "rows": [
     {
      "id": "FI-102",
      "tone": "bad",
      "facts": [
       [
        "Safety",
        "Yes"
       ],
       [
        "Found by",
        "Demo Construction Director, Dec 17, 2026"
       ]
      ],
      "title": "Extension cord across the open corridor",
      "detail": "Issue · East corridor by the library · Gulf Coast Builders (demo)",
      "status": "Late, due Dec 23, 2026",
      "actions": [
       {
        "id": "fix",
        "args": {
         "p_id": "FI-102"
        },
        "call": "fix_field_item",
        "done": "Marked. Someone else checks it.",
        "label": "Mark it fixed",
        "fields": [
         {
          "arg": "p_note",
          "kind": "long",
          "name": "p_note",
          "label": "What was done",
          "required": false
         }
        ]
       },
       {
        "id": "photo",
        "args": {
         "p_ref": "FI-102",
         "p_about": "item"
        },
        "call": "add_project_file",
        "done": "Added.",
        "kind": "attach",
        "label": "Add a photo or file",
        "fields": [
         {
          "arg": "p_caption",
          "kind": "text",
          "name": "p_caption",
          "label": "What it shows",
          "required": false
         }
        ],
        "document_kind": "site_photo"
       },
       {
        "id": "drop",
        "args": {
         "p_id": "FI-102"
        },
        "call": "withdraw_field_item",
        "done": "Taken back.",
        "label": "Take it back",
        "style": "destructive",
        "fields": [
         {
          "arg": "p_reason",
          "kind": "text",
          "name": "p_reason",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "FI-101",
      "tone": "bad",
      "facts": [
       [
        "Found by",
        "Demo Construction Director, Dec 17, 2026"
       ]
      ],
      "title": "Door does not latch",
      "detail": "Punch item · Room 106 · Gulf Coast Builders (demo)",
      "status": "Late, due Dec 21, 2026",
      "actions": [
       {
        "id": "fix",
        "args": {
         "p_id": "FI-101"
        },
        "call": "fix_field_item",
        "done": "Marked. Someone else checks it.",
        "label": "Mark it fixed",
        "fields": [
         {
          "arg": "p_note",
          "kind": "long",
          "name": "p_note",
          "label": "What was done",
          "required": false
         }
        ]
       },
       {
        "id": "photo",
        "args": {
         "p_ref": "FI-101",
         "p_about": "item"
        },
        "call": "add_project_file",
        "done": "Added.",
        "kind": "attach",
        "label": "Add a photo or file",
        "fields": [
         {
          "arg": "p_caption",
          "kind": "text",
          "name": "p_caption",
          "label": "What it shows",
          "required": false
         }
        ],
        "document_kind": "site_photo"
       },
       {
        "id": "drop",
        "args": {
         "p_id": "FI-101"
        },
        "call": "withdraw_field_item",
        "done": "Taken back.",
        "label": "Take it back",
        "style": "destructive",
        "fields": [
         {
          "arg": "p_reason",
          "kind": "text",
          "name": "p_reason",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "FI-108",
      "facts": [
       [
        "Found by",
        "Demo Construction Director, Dec 17, 2026"
       ]
      ],
      "title": "Handrail bracket is loose",
      "detail": "Issue · Bus loop ramp · Gulf Coast Builders (demo)",
      "status": "Due Dec 28, 2026",
      "actions": [
       {
        "id": "fix",
        "args": {
         "p_id": "FI-108"
        },
        "call": "fix_field_item",
        "done": "Marked. Someone else checks it.",
        "label": "Mark it fixed",
        "fields": [
         {
          "arg": "p_note",
          "kind": "long",
          "name": "p_note",
          "label": "What was done",
          "required": false
         }
        ]
       },
       {
        "id": "photo",
        "args": {
         "p_ref": "FI-108",
         "p_about": "item"
        },
        "call": "add_project_file",
        "done": "Added.",
        "kind": "attach",
        "label": "Add a photo or file",
        "fields": [
         {
          "arg": "p_caption",
          "kind": "text",
          "name": "p_caption",
          "label": "What it shows",
          "required": false
         }
        ],
        "document_kind": "site_photo"
       },
       {
        "id": "drop",
        "args": {
         "p_id": "FI-108"
        },
        "call": "withdraw_field_item",
        "done": "Taken back.",
        "label": "Take it back",
        "style": "destructive",
        "fields": [
         {
          "arg": "p_reason",
          "kind": "text",
          "name": "p_reason",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "FI-100",
      "facts": [
       [
        "Found by",
        "Demo Construction Director, Dec 17, 2026"
       ]
      ],
      "title": "Paint is thin above the chalk rail",
      "detail": "Punch item · Room 104, north wall · Gulf Coast Builders (demo)",
      "status": "Due Dec 29, 2026",
      "actions": [
       {
        "id": "fix",
        "args": {
         "p_id": "FI-100"
        },
        "call": "fix_field_item",
        "done": "Marked. Someone else checks it.",
        "label": "Mark it fixed",
        "fields": [
         {
          "arg": "p_note",
          "kind": "long",
          "name": "p_note",
          "label": "What was done",
          "required": false
         }
        ]
       },
       {
        "id": "photo",
        "args": {
         "p_ref": "FI-100",
         "p_about": "item"
        },
        "call": "add_project_file",
        "done": "Added.",
        "kind": "attach",
        "label": "Add a photo or file",
        "fields": [
         {
          "arg": "p_caption",
          "kind": "text",
          "name": "p_caption",
          "label": "What it shows",
          "required": false
         }
        ],
        "document_kind": "site_photo"
       },
       {
        "id": "drop",
        "args": {
         "p_id": "FI-100"
        },
        "call": "withdraw_field_item",
        "done": "Taken back.",
        "label": "Take it back",
        "style": "destructive",
        "fields": [
         {
          "arg": "p_reason",
          "kind": "text",
          "name": "p_reason",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "FI-109",
      "facts": [
       [
        "Found by",
        "Demo Construction Director, Dec 23, 2026"
       ]
      ],
      "title": "Patch the wall at the old thermostat",
      "detail": "Punch item · Sheet A-101, Issued for construction · Gulf Coast Builders (demo)",
      "status": "Due Dec 30, 2026",
      "actions": [
       {
        "id": "fix",
        "args": {
         "p_id": "FI-109"
        },
        "call": "fix_field_item",
        "done": "Marked. Someone else checks it.",
        "label": "Mark it fixed",
        "fields": [
         {
          "arg": "p_note",
          "kind": "long",
          "name": "p_note",
          "label": "What was done",
          "required": false
         }
        ]
       },
       {
        "id": "photo",
        "args": {
         "p_ref": "FI-109",
         "p_about": "item"
        },
        "call": "add_project_file",
        "done": "Added.",
        "kind": "attach",
        "label": "Add a photo or file",
        "fields": [
         {
          "arg": "p_caption",
          "kind": "text",
          "name": "p_caption",
          "label": "What it shows",
          "required": false
         }
        ],
        "document_kind": "site_photo"
       },
       {
        "id": "drop",
        "args": {
         "p_id": "FI-109"
        },
        "call": "withdraw_field_item",
        "done": "Taken back.",
        "label": "Take it back",
        "style": "destructive",
        "fields": [
         {
          "arg": "p_reason",
          "kind": "text",
          "name": "p_reason",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "FI-107",
      "facts": [
       [
        "Found by",
        "Demo Construction Director, Dec 17, 2026"
       ]
      ],
      "title": "Threshold sits high at the door",
      "detail": "Punch item · Main entry · Gulf Coast Builders (demo)",
      "status": "Due Jan 1, 2027",
      "actions": [
       {
        "id": "fix",
        "args": {
         "p_id": "FI-107"
        },
        "call": "fix_field_item",
        "done": "Marked. Someone else checks it.",
        "label": "Mark it fixed",
        "fields": [
         {
          "arg": "p_note",
          "kind": "long",
          "name": "p_note",
          "label": "What was done",
          "required": false
         }
        ]
       },
       {
        "id": "photo",
        "args": {
         "p_ref": "FI-107",
         "p_about": "item"
        },
        "call": "add_project_file",
        "done": "Added.",
        "kind": "attach",
        "label": "Add a photo or file",
        "fields": [
         {
          "arg": "p_caption",
          "kind": "text",
          "name": "p_caption",
          "label": "What it shows",
          "required": false
         }
        ],
        "document_kind": "site_photo"
       },
       {
        "id": "drop",
        "args": {
         "p_id": "FI-107"
        },
        "call": "withdraw_field_item",
        "done": "Taken back.",
        "label": "Take it back",
        "style": "destructive",
        "fields": [
         {
          "arg": "p_reason",
          "kind": "text",
          "name": "p_reason",
          "label": "Why",
          "required": true
         }
        ]
       }
      ]
     }
    ],
    "empty": "Nothing is open.",
    "title": "Open"
   },
   {
    "rows": [
     {
      "id": "FI-105",
      "tone": "ok",
      "facts": [
       [
        "Safety",
        "Yes"
       ],
       [
        "Latest note",
        "Done and cleaned up."
       ],
       [
        "Found by",
        "Demo Construction Director, Dec 17, 2026"
       ],
       [
        "Fixed by",
        "Demo Project Manager, Dec 23, 2026"
       ],
       [
        "Closed by",
        "Demo Construction Director, Dec 21, 2026"
       ]
      ],
      "title": "Material is stacked in front of the fire extinguisher",
      "detail": "Observation · East corridor · Gulf Coast Builders (demo)",
      "status": "Closed",
      "actions": []
     },
     {
      "id": "FI-106",
      "tone": "ok",
      "facts": [
       [
        "Latest note",
        "Done and cleaned up."
       ],
       [
        "Found by",
        "Demo Construction Director, Dec 17, 2026"
       ],
       [
        "Fixed by",
        "Demo Project Manager, Dec 23, 2026"
       ],
       [
        "Closed by",
        "Demo Construction Director, Dec 21, 2026"
       ]
      ],
      "title": "Caulk is missing at the window",
      "detail": "Punch item · Room 101 · Gulf Coast Builders (demo)",
      "status": "Closed",
      "actions": []
     }
    ],
    "empty": "Nothing is closed yet.",
    "title": "Closed"
   }
  ]
 },
 "projects/Site meetings": {
  "ref": "CP-DEMO1",
  "pick": {
   "ref": "CP-DEMO1",
   "label": "Project",
   "options": [
    {
     "label": "Cypress Creek roof replacement",
     "value": "CP-DEMO3"
    },
    {
     "label": "District-wide camera upgrade",
     "value": "CP-DEMO4"
    },
    {
     "label": "Lakeview Middle classroom addition",
     "value": "CP-DEMO2"
    },
    {
     "label": "Riverbend Elementary renovation",
     "value": "CP-DEMO1"
    }
   ]
  },
  "intro": "Site meetings, what was said, and who does what next. An action item for someone at the district is on their own to-do list until it is done.",
  "stack": "projects",
  "tiles": [
   {
    "label": "Open action items",
    "value": "2"
   },
   {
    "tone": "bad",
    "label": "Late",
    "value": "1"
   }
  ],
  "screen": "Site meetings",
  "actions": [
   {
    "id": "new",
    "args": {
     "p_project": "CP-DEMO1"
    },
    "call": "save_site_meeting",
    "done": "Saved.",
    "label": "New meeting",
    "style": "primary",
    "fields": [
     {
      "arg": "p_title",
      "kind": "text",
      "name": "p_title",
      "label": "Meeting",
      "value": "Weekly site meeting",
      "required": true
     },
     {
      "arg": "p_held_on",
      "kind": "date",
      "name": "p_held_on",
      "label": "Day",
      "required": true
     },
     {
      "arg": "p_starts",
      "kind": "text",
      "name": "p_starts",
      "label": "Time",
      "required": false
     },
     {
      "arg": "p_place",
      "kind": "text",
      "name": "p_place",
      "label": "Where",
      "required": false
     },
     {
      "arg": "p_people",
      "kind": "long",
      "name": "p_people",
      "label": "Who was there",
      "required": false
     },
     {
      "arg": "p_notes",
      "kind": "long",
      "name": "p_notes",
      "label": "Notes",
      "required": false
     },
     {
      "as": "bool",
      "arg": "p_shared",
      "kind": "yesno",
      "name": "p_shared",
      "label": "Let the project's contractors read it?",
      "value": "No",
      "required": false
     }
    ]
   }
  ],
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "6cf0391b-a653-41e9-b08f-9b4a26cdce07",
      "tone": "bad",
      "title": "Send the revised schedule for the west wing",
      "detail": "Gulf Coast Builders · Weekly site meeting, Dec 16, 2026",
      "status": "Late, due Dec 22, 2026",
      "actions": [
       {
        "id": "done",
        "args": {
         "p_id": "6cf0391b-a653-41e9-b08f-9b4a26cdce07"
        },
        "call": "finish_site_action",
        "done": "Done.",
        "label": "It is done",
        "fields": []
       }
      ]
     },
     {
      "id": "58f391d6-1e0a-46bd-a0aa-8f141a4d73f7",
      "title": "Confirm the move dates with the campus",
      "detail": "Demo Project Manager · Weekly site meeting, Dec 16, 2026",
      "status": "Due Dec 26, 2026",
      "actions": [
       {
        "id": "done",
        "args": {
         "p_id": "58f391d6-1e0a-46bd-a0aa-8f141a4d73f7"
        },
        "call": "finish_site_action",
        "done": "Done.",
        "label": "It is done",
        "fields": []
       }
      ]
     }
    ],
    "empty": "Nothing is open.",
    "title": "Open action items"
   },
   {
    "rows": [
     {
      "id": "MT-101",
      "facts": [
       [
        "Who was there",
        "District, city inspector, mechanical, electrical"
       ],
       [
        "Contractors can read it",
        "Yes"
       ]
      ],
      "title": "Above-ceiling walk",
      "detail": "Dec 25, 2026 · 1:30 PM · East wing",
      "status": "Coming up",
      "actions": [
       {
        "id": "act",
        "args": {
         "p_meeting": "MT-101"
        },
        "call": "save_site_action",
        "done": "Added.",
        "label": "Add an action item",
        "style": "primary",
        "fields": [
         {
          "arg": "p_what",
          "kind": "text",
          "name": "p_what",
          "label": "What has to be done",
          "required": true
         },
         {
          "arg": "p_owner",
          "kind": "choice",
          "name": "p_owner",
          "none": "Someone else",
          "label": "Someone at the district",
          "options": [
           {
            "label": "Demo Construction Director",
            "value": "d0000000-0000-0000-0000-000000000008"
           },
           {
            "label": "Demo Project Manager",
            "value": "d0000000-0000-0000-0000-00000000000d"
           },
           {
            "label": "Felix Moreno (synthetic)",
            "value": "e4000000-0000-0000-0000-000000000001"
           }
          ],
          "required": false
         },
         {
          "arg": "p_owner_name",
          "kind": "text",
          "name": "p_owner_name",
          "label": "Or a name outside the district",
          "required": false
         },
         {
          "arg": "p_due_on",
          "kind": "date",
          "name": "p_due_on",
          "label": "Due",
          "required": false
         }
        ]
       },
       {
        "id": "edit",
        "args": {
         "p_id": "MT-101",
         "p_project": "CP-DEMO1"
        },
        "call": "save_site_meeting",
        "done": "Saved.",
        "label": "Change the notes",
        "fields": [
         {
          "arg": "p_title",
          "kind": "text",
          "name": "p_title",
          "label": "Meeting",
          "value": "Above-ceiling walk",
          "required": true
         },
         {
          "arg": "p_held_on",
          "kind": "date",
          "name": "p_held_on",
          "label": "Day",
          "value": "2026-12-25",
          "required": true
         },
         {
          "arg": "p_starts",
          "kind": "text",
          "name": "p_starts",
          "label": "Time",
          "value": "1:30 PM",
          "required": false
         },
         {
          "arg": "p_place",
          "kind": "text",
          "name": "p_place",
          "label": "Where",
          "value": "East wing",
          "required": false
         },
         {
          "arg": "p_people",
          "kind": "long",
          "name": "p_people",
          "label": "Who was there",
          "value": "District, city inspector, mechanical, electrical",
          "required": false
         },
         {
          "arg": "p_notes",
          "kind": "long",
          "name": "p_notes",
          "label": "Notes",
          "required": false
         },
         {
          "as": "bool",
          "arg": "p_shared",
          "kind": "yesno",
          "name": "p_shared",
          "label": "Let the project's contractors read it?",
          "value": "Yes",
          "required": false
         }
        ]
       },
       {
        "id": "file",
        "args": {
         "p_ref": "MT-101",
         "p_about": "meeting"
        },
        "call": "add_project_file",
        "done": "Added.",
        "kind": "attach",
        "label": "Add a file",
        "fields": [
         {
          "arg": "p_caption",
          "kind": "text",
          "name": "p_caption",
          "label": "What it is",
          "required": false
         }
        ],
        "document_kind": "site_meeting"
       }
      ]
     },
     {
      "id": "MT-100",
      "body": "Drywall is two days behind in the west wing.\nThe architect will answer the flooring question this week.\nThe next inspection is the above-ceiling walk.",
      "facts": [
       [
        "Who was there",
        "District, architect, general contractor, electrical"
       ],
       [
        "Contractors can read it",
        "Yes"
       ]
      ],
      "lines": [
       {
        "title": "Confirm the move dates with the campus",
        "value": "Due Dec 26, 2026",
        "detail": "Demo Project Manager"
       },
       {
        "title": "Send the revised schedule for the west wing",
        "value": "Due Dec 22, 2026",
        "detail": "Gulf Coast Builders"
       }
      ],
      "title": "Weekly site meeting",
      "detail": "Dec 16, 2026 · 9:00 AM · Site trailer",
      "actions": [
       {
        "id": "act",
        "args": {
         "p_meeting": "MT-100"
        },
        "call": "save_site_action",
        "done": "Added.",
        "label": "Add an action item",
        "style": "primary",
        "fields": [
         {
          "arg": "p_what",
          "kind": "text",
          "name": "p_what",
          "label": "What has to be done",
          "required": true
         },
         {
          "arg": "p_owner",
          "kind": "choice",
          "name": "p_owner",
          "none": "Someone else",
          "label": "Someone at the district",
          "options": [
           {
            "label": "Demo Construction Director",
            "value": "d0000000-0000-0000-0000-000000000008"
           },
           {
            "label": "Demo Project Manager",
            "value": "d0000000-0000-0000-0000-00000000000d"
           },
           {
            "label": "Felix Moreno (synthetic)",
            "value": "e4000000-0000-0000-0000-000000000001"
           }
          ],
          "required": false
         },
         {
          "arg": "p_owner_name",
          "kind": "text",
          "name": "p_owner_name",
          "label": "Or a name outside the district",
          "required": false
         },
         {
          "arg": "p_due_on",
          "kind": "date",
          "name": "p_due_on",
          "label": "Due",
          "required": false
         }
        ]
       },
       {
        "id": "edit",
        "args": {
         "p_id": "MT-100",
         "p_project": "CP-DEMO1"
        },
        "call": "save_site_meeting",
        "done": "Saved.",
        "label": "Change the notes",
        "fields": [
         {
          "arg": "p_title",
          "kind": "text",
          "name": "p_title",
          "label": "Meeting",
          "value": "Weekly site meeting",
          "required": true
         },
         {
          "arg": "p_held_on",
          "kind": "date",
          "name": "p_held_on",
          "label": "Day",
          "value": "2026-12-16",
          "required": true
         },
         {
          "arg": "p_starts",
          "kind": "text",
          "name": "p_starts",
          "label": "Time",
          "value": "9:00 AM",
          "required": false
         },
         {
          "arg": "p_place",
          "kind": "text",
          "name": "p_place",
          "label": "Where",
          "value": "Site trailer",
          "required": false
         },
         {
          "arg": "p_people",
          "kind": "long",
          "name": "p_people",
          "label": "Who was there",
          "value": "District, architect, general contractor, electrical",
          "required": false
         },
         {
          "arg": "p_notes",
          "kind": "long",
          "name": "p_notes",
          "label": "Notes",
          "value": "Drywall is two days behind in the west wing.\nThe architect will answer the flooring question this week.\nThe next inspection is the above-ceiling walk.",
          "required": false
         },
         {
          "as": "bool",
          "arg": "p_shared",
          "kind": "yesno",
          "name": "p_shared",
          "label": "Let the project's contractors read it?",
          "value": "Yes",
          "required": false
         }
        ]
       },
       {
        "id": "file",
        "args": {
         "p_ref": "MT-100",
         "p_about": "meeting"
        },
        "call": "add_project_file",
        "done": "Added.",
        "kind": "attach",
        "label": "Add a file",
        "fields": [
         {
          "arg": "p_caption",
          "kind": "text",
          "name": "p_caption",
          "label": "What it is",
          "required": false
         }
        ],
        "document_kind": "site_meeting"
       }
      ]
     }
    ],
    "empty": "No meetings yet.",
    "title": "Meetings"
   }
  ]
 },
 "student_records/Attendance areas": {
  "map": {
   "key": "AM-100Elementary",
   "areas": [
    {
     "id": "b3c5e87b-440e-424e-82c3-4327e498464e",
     "name": "Cypress Creek Elementary (demo)",
     "color": 1,
     "shape": [
      [
       30.966,
       -97.06
      ],
      [
       30.966,
       -97.018
      ],
      [
       31.002,
       -97.018
      ],
      [
       31.002,
       -97.06
      ]
     ]
    },
    {
     "id": "e238620e-ba95-4895-8ecf-7a49225a7931",
     "name": "Pecan Grove Elementary (demo)",
     "color": 2,
     "shape": [
      [
       30.93,
       -97.06
      ],
      [
       30.93,
       -97.018
      ],
      [
       30.966,
       -97.018
      ],
      [
       30.966,
       -97.06
      ]
     ]
    },
    {
     "id": "22741da7-7a8f-48aa-a9d9-f84eb6607dfa",
     "name": "Riverbend Elementary (demo)",
     "color": 0,
     "shape": [
      [
       30.93,
       -97.018
      ],
      [
       30.93,
       -96.988
      ],
      [
       31.002,
       -96.988
      ],
      [
       31.002,
       -97.018
      ]
     ]
    }
   ],
   "tiles": {},
   "campuses": [
    {
     "id": "03c57036-50b7-4809-885e-6fb75251d2f3",
     "lat": 30.97,
     "lng": -97.002,
     "name": "Riverbend Elementary (demo)"
    },
    {
     "id": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a",
     "lat": 30.99,
     "lng": -97.03,
     "name": "Cypress Creek Elementary (demo)"
    },
    {
     "id": "62748a1d-f082-4455-9524-eb3210312f08",
     "lat": 30.952,
     "lng": -97.04,
     "name": "Pecan Grove Elementary (demo)"
    }
   ]
  },
  "ref": "AM-100:Elementary",
  "pick": {
   "ref": "AM-100:Elementary",
   "label": "Map",
   "options": [
    {
     "label": "Areas in use (synthetic), current: elementary",
     "value": "AM-100:Elementary"
    },
    {
     "label": "Areas in use (synthetic), current: middle",
     "value": "AM-100:Middle"
    },
    {
     "label": "Areas in use (synthetic), current: high",
     "value": "AM-100:High"
    },
    {
     "label": "Move the north strip to Cypress Creek (synthetic), what if: elementary",
     "value": "AM-101:Elementary"
    },
    {
     "label": "Move the north strip to Cypress Creek (synthetic), what if: middle",
     "value": "AM-101:Middle"
    },
    {
     "label": "Move the north strip to Cypress Creek (synthetic), what if: high",
     "value": "AM-101:High"
    }
   ]
  },
  "intro": "Areas in use (synthetic), from fall 2025. Adopted Aug 10, 2025.",
  "stack": "student_records",
  "tiles": [
   {
    "label": "Elementary students on the map",
    "value": "1,350"
   },
   {
    "tone": "ok",
    "label": "In no area",
    "value": "0"
   },
   {
    "tone": "bad",
    "label": "Campuses over their room",
    "value": "1"
   },
   {
    "label": "Two miles or more away",
    "value": "290",
    "detail": "An estimate, not a bus decision"
   }
  ],
  "screen": "Attendance areas",
  "actions": [
   {
    "id": "start",
    "args": {
     "p_from": "AM-100"
    },
    "call": "start_attendance_map",
    "done": "Copied. Choose it above and move a line.",
    "label": "Try a what-if",
    "style": "primary",
    "fields": [
     {
      "arg": "p_name",
      "kind": "text",
      "name": "p_name",
      "label": "Name",
      "required": true
     },
     {
      "as": "int",
      "arg": "p_first_fall",
      "kind": "number",
      "name": "p_first_fall",
      "label": "The fall it would start",
      "value": "2027",
      "required": true
     },
     {
      "arg": "p_note",
      "kind": "long",
      "name": "p_note",
      "label": "What it tries",
      "required": false
     }
    ]
   },
   {
    "id": "homes",
    "args": {},
    "call": "count_homes_into_blocks",
    "done": "{say}",
    "label": "Count the homes on file",
    "fields": [],
    "confirm": "Count the home points Transportation keeps into blocks about half a mile across? Only the counts are kept here."
   }
  ],
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "62748a1d-f082-4455-9524-eb3210312f08",
      "tone": "bad",
      "facts": [
       [
        "Expected later, of room",
        "133%"
       ]
      ],
      "title": "Pecan Grove Elementary (demo)",
      "value": "550",
      "detail": "Holds 420 · 560 expected later · 20 live two miles or more away",
      "status": "131% full"
     },
     {
      "id": "03c57036-50b7-4809-885e-6fb75251d2f3",
      "tone": "ok",
      "facts": [
       [
        "Expected later, of room",
        "86%"
       ]
      ],
      "title": "Riverbend Elementary (demo)",
      "value": "480",
      "detail": "Holds 560 · 480 expected later · 200 live two miles or more away",
      "status": "86% full"
     },
     {
      "id": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a",
      "tone": "ok",
      "facts": [
       [
        "Expected later, of room",
        "88%"
       ]
      ],
      "title": "Cypress Creek Elementary (demo)",
      "value": "320",
      "detail": "Holds 480 · 420 expected later · 70 live two miles or more away",
      "status": "67% full"
     }
    ],
    "empty": "No elementary areas on this map yet.",
    "title": "Campuses",
    "footer": "Students are counted where they live, not where they go now. Transfers and programs are not in these counts. Counts are to the nearest ten."
   },
   {
    "rows": [
     {
      "id": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a64fcc9a9-bf61-4880-886c-83eaecac53fb",
      "title": "Cypress Creek Elementary (demo) to Oak Park Middle (demo)",
      "value": "100%",
      "detail": "320 students"
     },
     {
      "id": "62748a1d-f082-4455-9524-eb3210312f08c4338554-2c0d-4107-8969-d8a1cc5107d3",
      "title": "Pecan Grove Elementary (demo) to Lakeview Middle (demo)",
      "value": "100%",
      "detail": "550 students"
     },
     {
      "id": "03c57036-50b7-4809-885e-6fb75251d2f364fcc9a9-bf61-4880-886c-83eaecac53fb",
      "title": "Riverbend Elementary (demo) to Oak Park Middle (demo)",
      "value": "50%",
      "detail": "240 students"
     },
     {
      "id": "03c57036-50b7-4809-885e-6fb75251d2f3c4338554-2c0d-4107-8969-d8a1cc5107d3",
      "title": "Riverbend Elementary (demo) to Lakeview Middle (demo)",
      "value": "50%",
      "detail": "240 students"
     }
    ],
    "empty": "Draw the next level's areas to see this.",
    "title": "Where they go next"
   },
   {
    "rows": [
     {
      "id": "b3c5e87b-440e-424e-82c3-4327e498464e",
      "title": "Cypress Creek Elementary (demo)",
      "detail": "Elementary · 4 corners"
     },
     {
      "id": "e238620e-ba95-4895-8ecf-7a49225a7931",
      "title": "Pecan Grove Elementary (demo)",
      "detail": "Elementary · 4 corners"
     },
     {
      "id": "22741da7-7a8f-48aa-a9d9-f84eb6607dfa",
      "title": "Riverbend Elementary (demo)",
      "detail": "Elementary · 4 corners"
     }
    ],
    "empty": "None yet.",
    "title": "Areas on this map"
   }
  ]
 },
 "student_records/Enrollment outlook": {
  "ref": null,
  "note": "Run a year ago, this would have said 2,975 students for 2026-27. 2,985 came.",
  "chart": {
   "x": [
    "2022-23",
    "2023-24",
    "2024-25",
    "2025-26",
    "2026-27",
    "2027-28",
    "2028-29",
    "2029-30",
    "2030-31",
    "2031-32"
   ],
   "kind": "line",
   "title": "Students by fall",
   "series": [
    {
     "name": "Counted",
     "values": [
      2957,
      2973,
      2983,
      2980,
      2985,
      null,
      null,
      null,
      null,
      null
     ]
    },
    {
     "name": "Middle",
     "values": [
      null,
      null,
      null,
      null,
      2985,
      2969,
      2974,
      2942,
      2907,
      2863
     ]
    },
    {
     "name": "Low",
     "quiet": true,
     "values": [
      null,
      null,
      null,
      null,
      2985,
      2963,
      2963,
      2925,
      2885,
      2836
     ]
    },
    {
     "name": "High",
     "quiet": true,
     "values": [
      null,
      null,
      null,
      null,
      2985,
      2978,
      2993,
      2972,
      2946,
      2911
     ]
    }
   ]
  },
  "intro": "How many students to plan for, from 5 falls of your own counts. It is a projection, not a promise.",
  "stack": "student_records",
  "tiles": [
   {
    "label": "Students, 2026-27",
    "value": "2,985"
   },
   {
    "tone": "warn",
    "label": "Next fall",
    "value": "2,969",
    "detail": "Between 2,963 and 2,978"
   },
   {
    "tone": "warn",
    "label": "In 5 years",
    "value": "2,863",
    "detail": "Between 2,836 and 2,911"
   },
   {
    "label": "Shared with Finance",
    "value": "Dec 23, 2026"
   }
  ],
  "screen": "Enrollment outlook",
  "actions": [
   {
    "id": "change",
    "args": {},
    "call": "change_enrollment_figure",
    "done": "{say}",
    "intro": "The figure it replaces stays on file with your name and reason.",
    "label": "Change a number",
    "fields": [
     {
      "as": "int",
      "arg": "p_fall",
      "kind": "choice",
      "name": "p_fall",
      "label": "School year",
      "options": [
       {
        "label": "2027-28",
        "value": "2027"
       },
       {
        "label": "2028-29",
        "value": "2028"
       },
       {
        "label": "2029-30",
        "value": "2029"
       },
       {
        "label": "2030-31",
        "value": "2030"
       },
       {
        "label": "2031-32",
        "value": "2031"
       }
      ],
      "required": true
     },
     {
      "arg": "p_grade",
      "kind": "choice",
      "name": "p_grade",
      "label": "Grade",
      "options": [
       {
        "label": "EE",
        "value": "EE"
       },
       {
        "label": "PK",
        "value": "PK"
       },
       {
        "label": "Kindergarten",
        "value": "K"
       },
       {
        "label": "Grade 1",
        "value": "1"
       },
       {
        "label": "Grade 2",
        "value": "2"
       },
       {
        "label": "Grade 3",
        "value": "3"
       },
       {
        "label": "Grade 4",
        "value": "4"
       },
       {
        "label": "Grade 5",
        "value": "5"
       },
       {
        "label": "Grade 6",
        "value": "6"
       },
       {
        "label": "Grade 7",
        "value": "7"
       },
       {
        "label": "Grade 8",
        "value": "8"
       },
       {
        "label": "Grade 9",
        "value": "9"
       },
       {
        "label": "Grade 10",
        "value": "10"
       },
       {
        "label": "Grade 11",
        "value": "11"
       }
      ],
      "required": true
     },
     {
      "as": "int",
      "arg": "p_students",
      "help": "Leave it blank to go back to the projection.",
      "kind": "number",
      "name": "p_students",
      "label": "Students",
      "required": false
     },
     {
      "arg": "p_reason",
      "help": "A new campus, a housing development, a program that opens or closes.",
      "kind": "long",
      "name": "p_reason",
      "label": "Why this number is better",
      "required": false
     }
    ]
   },
   {
    "id": "births",
    "args": {},
    "call": "save_enrollment_births",
    "done": "Saved.",
    "intro": "Used only for kindergarten. With no births on file, kindergarten is held at the average of the last three falls.",
    "label": "Enter births",
    "fields": [
     {
      "as": "int",
      "arg": "p_fall",
      "help": "The year of birth plus five or six.",
      "kind": "number",
      "name": "p_fall",
      "label": "Fall they reach kindergarten",
      "required": true
     },
     {
      "as": "int",
      "arg": "p_births",
      "kind": "number",
      "name": "p_births",
      "label": "Births",
      "required": true
     },
     {
      "arg": "p_source",
      "kind": "text",
      "name": "p_source",
      "label": "Where the number is from",
      "required": true
     }
    ]
   },
   {
    "id": "start",
    "args": {},
    "call": "start_enrollment_outlook",
    "done": "The outlook is worked out again.",
    "label": "Change how it is worked out",
    "style": "primary",
    "fields": [
     {
      "as": "int",
      "arg": "p_years",
      "help": "From 1 to 10.",
      "kind": "number",
      "name": "p_years",
      "label": "Years ahead",
      "value": "5",
      "required": true
     },
     {
      "as": "int",
      "arg": "p_back",
      "help": "From 2 to 5. Four is usual.",
      "kind": "number",
      "name": "p_back",
      "label": "Yearly changes to average",
      "value": "4",
      "required": true
     },
     {
      "arg": "p_note",
      "kind": "long",
      "name": "p_note",
      "label": "Note",
      "required": false
     }
    ]
   },
   {
    "id": "share",
    "args": {},
    "call": "share_enrollment_outlook",
    "done": "Shared with Finance.",
    "label": "Share totals with Finance",
    "fields": [],
    "confirm": "Finance will see the district's total for each year, low, middle and high. No campus, grade or student is sent. Share it?"
   }
  ],
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "2027",
      "title": "2027-28",
      "value": "2,969",
      "detail": "Between 2,963 and 2,978"
     },
     {
      "id": "2028",
      "title": "2028-29",
      "value": "2,974",
      "detail": "Between 2,963 and 2,993"
     },
     {
      "id": "2029",
      "title": "2029-30",
      "value": "2,942",
      "detail": "Between 2,925 and 2,972"
     },
     {
      "id": "2030",
      "title": "2030-31",
      "value": "2,907",
      "detail": "Between 2,885 and 2,946"
     },
     {
      "id": "2031",
      "title": "2031-32",
      "value": "2,863",
      "detail": "Between 2,836 and 2,911"
     }
    ],
    "title": "District total",
    "footer": "The middle figure averages the last 4 yearly changes in each grade. The low and the high use the lowest and highest of them, year after year, so they are far apart on purpose."
   },
   {
    "rows": [
     {
      "id": "gPK",
      "facts": [
       [
        "2027-28",
        "128"
       ],
       [
        "2028-29",
        "128"
       ],
       [
        "2029-30",
        "128"
       ],
       [
        "2030-31",
        "128"
       ],
       [
        "2031-32",
        "128"
       ]
      ],
      "title": "PK",
      "value": "128",
      "detail": "128 now"
     },
     {
      "id": "gK",
      "tone": "warn",
      "facts": [
       [
        "2027-28",
        "191"
       ],
       [
        "2028-29",
        "215"
       ],
       [
        "2029-30",
        "184"
       ],
       [
        "2030-31",
        "181"
       ],
       [
        "2031-32",
        "178"
       ]
      ],
      "title": "Kindergarten",
      "value": "191",
      "detail": "197 now",
      "status": "Changed by hand"
     },
     {
      "id": "g1",
      "facts": [
       [
        "2027-28",
        "199"
       ],
       [
        "2028-29",
        "193"
       ],
       [
        "2029-30",
        "218"
       ],
       [
        "2030-31",
        "187"
       ],
       [
        "2031-32",
        "183"
       ]
      ],
      "title": "Grade 1",
      "value": "199",
      "detail": "214 now"
     },
     {
      "id": "g2",
      "facts": [
       [
        "2027-28",
        "215"
       ],
       [
        "2028-29",
        "200"
       ],
       [
        "2029-30",
        "194"
       ],
       [
        "2030-31",
        "219"
       ],
       [
        "2031-32",
        "188"
       ]
      ],
      "title": "Grade 2",
      "value": "215",
      "detail": "209 now"
     },
     {
      "id": "g3",
      "facts": [
       [
        "2027-28",
        "210"
       ],
       [
        "2028-29",
        "216"
       ],
       [
        "2029-30",
        "201"
       ],
       [
        "2030-31",
        "195"
       ],
       [
        "2031-32",
        "220"
       ]
      ],
      "title": "Grade 3",
      "value": "210",
      "detail": "211 now"
     },
     {
      "id": "g4",
      "facts": [
       [
        "2027-28",
        "212"
       ],
       [
        "2028-29",
        "211"
       ],
       [
        "2029-30",
        "217"
       ],
       [
        "2030-31",
        "202"
       ],
       [
        "2031-32",
        "196"
       ]
      ],
      "title": "Grade 4",
      "value": "212",
      "detail": "215 now"
     },
     {
      "id": "g5",
      "facts": [
       [
        "2027-28",
        "216"
       ],
       [
        "2028-29",
        "213"
       ],
       [
        "2029-30",
        "212"
       ],
       [
        "2030-31",
        "218"
       ],
       [
        "2031-32",
        "203"
       ]
      ],
      "title": "Grade 5",
      "value": "216",
      "detail": "215 now"
     },
     {
      "id": "g6",
      "facts": [
       [
        "2027-28",
        "216"
       ],
       [
        "2028-29",
        "217"
       ],
       [
        "2029-30",
        "214"
       ],
       [
        "2030-31",
        "213"
       ],
       [
        "2031-32",
        "219"
       ]
      ],
      "title": "Grade 6",
      "value": "216",
      "detail": "214 now"
     },
     {
      "id": "g7",
      "facts": [
       [
        "2027-28",
        "215"
       ],
       [
        "2028-29",
        "217"
       ],
       [
        "2029-30",
        "218"
       ],
       [
        "2030-31",
        "215"
       ],
       [
        "2031-32",
        "214"
       ]
      ],
      "title": "Grade 7",
      "value": "215",
      "detail": "216 now"
     },
     {
      "id": "g8",
      "facts": [
       [
        "2027-28",
        "217"
       ],
       [
        "2028-29",
        "216"
       ],
       [
        "2029-30",
        "218"
       ],
       [
        "2030-31",
        "219"
       ],
       [
        "2031-32",
        "216"
       ]
      ],
      "title": "Grade 8",
      "value": "217",
      "detail": "230 now"
     },
     {
      "id": "g9",
      "facts": [
       [
        "2027-28",
        "241"
       ],
       [
        "2028-29",
        "228"
       ],
       [
        "2029-30",
        "227"
       ],
       [
        "2030-31",
        "229"
       ],
       [
        "2031-32",
        "230"
       ]
      ],
      "title": "Grade 9",
      "value": "241",
      "detail": "236 now"
     },
     {
      "id": "g10",
      "facts": [
       [
        "2027-28",
        "237"
       ],
       [
        "2028-29",
        "242"
       ],
       [
        "2029-30",
        "229"
       ],
       [
        "2030-31",
        "228"
       ],
       [
        "2031-32",
        "230"
       ]
      ],
      "title": "Grade 10",
      "value": "237",
      "detail": "237 now"
     },
     {
      "id": "g11",
      "facts": [
       [
        "2027-28",
        "238"
       ],
       [
        "2028-29",
        "238"
       ],
       [
        "2029-30",
        "244"
       ],
       [
        "2030-31",
        "230"
       ],
       [
        "2031-32",
        "229"
       ]
      ],
      "title": "Grade 11",
      "value": "238",
      "detail": "232 now"
     },
     {
      "id": "g12",
      "facts": [
       [
        "2027-28",
        "233"
       ],
       [
        "2028-29",
        "239"
       ],
       [
        "2029-30",
        "239"
       ],
       [
        "2030-31",
        "245"
       ],
       [
        "2031-32",
        "231"
       ]
      ],
      "title": "Grade 12",
      "value": "233",
      "detail": "231 now"
     }
    ],
    "table": {
     "cols": [
      "Grade",
      "2026-27",
      "2027-28",
      "2028-29",
      "2029-30",
      "2030-31",
      "2031-32"
     ],
     "rows": [
      [
       "PK",
       "128",
       "128",
       "128",
       "128",
       "128",
       "128"
      ],
      [
       "Kindergarten",
       "197",
       "191",
       "215 *",
       "184",
       "181",
       "178"
      ],
      [
       "Grade 1",
       "214",
       "199",
       "193",
       "218",
       "187",
       "183"
      ],
      [
       "Grade 2",
       "209",
       "215",
       "200",
       "194",
       "219",
       "188"
      ],
      [
       "Grade 3",
       "211",
       "210",
       "216",
       "201",
       "195",
       "220"
      ],
      [
       "Grade 4",
       "215",
       "212",
       "211",
       "217",
       "202",
       "196"
      ],
      [
       "Grade 5",
       "215",
       "216",
       "213",
       "212",
       "218",
       "203"
      ],
      [
       "Grade 6",
       "214",
       "216",
       "217",
       "214",
       "213",
       "219"
      ],
      [
       "Grade 7",
       "216",
       "215",
       "217",
       "218",
       "215",
       "214"
      ],
      [
       "Grade 8",
       "230",
       "217",
       "216",
       "218",
       "219",
       "216"
      ],
      [
       "Grade 9",
       "236",
       "241",
       "228",
       "227",
       "229",
       "230"
      ],
      [
       "Grade 10",
       "237",
       "237",
       "242",
       "229",
       "228",
       "230"
      ],
      [
       "Grade 11",
       "232",
       "238",
       "238",
       "244",
       "230",
       "229"
      ],
      [
       "Grade 12",
       "231",
       "233",
       "239",
       "239",
       "245",
       "231"
      ]
     ]
    },
    "title": "By grade"
   },
   {
    "rows": [
     {
      "id": "cCCE",
      "facts": [
       [
        "2027-28",
        "453"
       ],
       [
        "2028-29",
        "455"
       ],
       [
        "2029-30",
        "448"
       ],
       [
        "2030-31",
        "439"
       ],
       [
        "2031-32",
        "428"
       ]
      ],
      "title": "Cypress Creek Elementary (demo)",
      "value": "453",
      "detail": "459 now"
     },
     {
      "id": "cFHS",
      "facts": [
       [
        "2027-28",
        "950"
       ],
       [
        "2028-29",
        "947"
       ],
       [
        "2029-30",
        "938"
       ],
       [
        "2030-31",
        "931"
       ],
       [
        "2031-32",
        "919"
       ]
      ],
      "title": "Founders High (demo)",
      "value": "950",
      "detail": "936 now"
     },
     {
      "id": "cLMS",
      "facts": [
       [
        "2027-28",
        "343"
       ],
       [
        "2028-29",
        "344"
       ],
       [
        "2029-30",
        "344"
       ],
       [
        "2030-31",
        "342"
       ],
       [
        "2031-32",
        "343"
       ]
      ],
      "title": "Lakeview Middle (demo)",
      "value": "343",
      "detail": "349 now"
     },
     {
      "id": "cOPM",
      "facts": [
       [
        "2027-28",
        "305"
       ],
       [
        "2028-29",
        "306"
       ],
       [
        "2029-30",
        "306"
       ],
       [
        "2030-31",
        "305"
       ],
       [
        "2031-32",
        "306"
       ]
      ],
      "title": "Oak Park Middle (demo)",
      "value": "305",
      "detail": "311 now"
     },
     {
      "id": "cPGE",
      "facts": [
       [
        "2027-28",
        "426"
       ],
       [
        "2028-29",
        "427"
       ],
       [
        "2029-30",
        "420"
       ],
       [
        "2030-31",
        "413"
       ],
       [
        "2031-32",
        "402"
       ]
      ],
      "title": "Pecan Grove Elementary (demo)",
      "value": "426",
      "detail": "431 now"
     },
     {
      "id": "cRBE",
      "facts": [
       [
        "2027-28",
        "493"
       ],
       [
        "2028-29",
        "495"
       ],
       [
        "2029-30",
        "487"
       ],
       [
        "2030-31",
        "478"
       ],
       [
        "2031-32",
        "465"
       ]
      ],
      "title": "Riverbend Elementary (demo)",
      "value": "493",
      "detail": "499 now"
     }
    ],
    "title": "By campus",
    "footer": "Each campus keeps the share of a grade it has today. A new campus or a new boundary is a change you make."
   },
   {
    "rows": [
     {
      "id": "h2028K",
      "facts": [
       [
        "The projection said",
        "188"
       ],
       [
        "Changed by",
        "Demo Director of Student Services"
       ],
       [
        "On",
        "Dec 23, 2026, 4:17 PM"
       ]
      ],
      "title": "Kindergarten, 2028-29",
      "value": "215",
      "detail": "120 new homes open on the west side that summer (made up)",
      "actions": [
       {
        "id": "undo",
        "args": {
         "p_fall": 2028,
         "p_grade": "K",
         "p_reason": null,
         "p_students": null
        },
        "call": "change_enrollment_figure",
        "done": "{say}",
        "label": "Go back to the projection",
        "fields": []
       }
      ]
     }
    ],
    "empty": "Nothing here.",
    "title": "Changed by hand"
   }
  ]
 },
 "student_records/Fees and lunch": {
  "ref": null,
  "note": "Payments in this district are practice. No real money moves.",
  "intro": "What students at your campuses owe, and their lunch accounts. Families see their own on their phone.",
  "stack": "student_records",
  "tiles": [
   {
    "label": "Owed at your campuses",
    "value": "$119"
   },
   {
    "open": {
     "ref": "below-zero",
     "screen": "Fees and lunch"
    },
    "label": "Lunch accounts below zero",
    "value": "1",
    "detail": "See the list"
   }
  ],
  "screen": "Fees and lunch",
  "search": {
   "q": null,
   "prompt": "Find a student by name or number"
  },
  "allowed": true,
  "private": true,
  "sections": [
   {
    "rows": [
     {
      "id": "d5100000-0000-0000-0000-000000000087",
      "open": {
       "ref": "d5100000-0000-0000-0000-000000000087",
       "screen": "Fees and lunch"
      },
      "tone": "warn",
      "title": "Bennett, Rhys",
      "value": "$22",
      "detail": "Grade 3 · Riverbend Elementary (demo)",
      "status": "Past due"
     },
     {
      "id": "d5100000-0000-0000-0000-000000000066",
      "open": {
       "ref": "d5100000-0000-0000-0000-000000000066",
       "screen": "Fees and lunch"
      },
      "tone": "warn",
      "title": "Brooks, Cole",
      "value": "$22",
      "detail": "Grade K · Riverbend Elementary (demo)",
      "status": "Past due"
     },
     {
      "id": "d5100000-0000-0000-0000-000000000068",
      "open": {
       "ref": "d5100000-0000-0000-0000-000000000068",
       "screen": "Fees and lunch"
      },
      "title": "Ellis, Tariq",
      "value": "$3.25",
      "detail": "Grade K · Riverbend Elementary (demo)"
     },
     {
      "id": "d5100000-0000-0000-0000-000000000088",
      "open": {
       "ref": "d5100000-0000-0000-0000-000000000088",
       "screen": "Fees and lunch"
      },
      "title": "Foster, Talia",
      "value": "$22",
      "detail": "Grade 3 · Riverbend Elementary (demo)"
     },
     {
      "id": "d5100000-0000-0000-0000-000000000067",
      "open": {
       "ref": "d5100000-0000-0000-0000-000000000067",
       "screen": "Fees and lunch"
      },
      "title": "Harper, Esme",
      "value": "$22",
      "detail": "Grade K · Riverbend Elementary (demo)"
     },
     {
      "id": "d5100000-0000-0000-0000-000000000082",
      "open": {
       "ref": "d5100000-0000-0000-0000-000000000082",
       "screen": "Fees and lunch"
      },
      "title": "Ibarra, Lena",
      "value": "$3.25",
      "detail": "Grade 3 · Riverbend Elementary (demo)"
     },
     {
      "id": "d5000000-0000-0000-0000-000000000002",
      "open": {
       "ref": "d5000000-0000-0000-0000-000000000002",
       "screen": "Fees and lunch"
      },
      "tone": "warn",
      "title": "Rivera, Eli",
      "value": "$8",
      "detail": "Grade K · Riverbend Elementary (demo)",
      "status": "Past due"
     },
     {
      "id": "d5000000-0000-0000-0000-000000000001",
      "open": {
       "ref": "d5000000-0000-0000-0000-000000000001",
       "screen": "Fees and lunch"
      },
      "title": "Rivera, Mia",
      "value": "$16.50",
      "detail": "Grade 3 · Riverbend Elementary (demo)"
     }
    ],
    "empty": "No one owes anything.",
    "title": "Students who owe something"
   }
  ]
 },
 "student_records/School events": {
  "ref": null,
  "intro": "What students and families see on their calendar, beside holidays, grading periods and games.",
  "stack": "student_records",
  "tiles": [],
  "screen": "School events",
  "actions": [
   {
    "id": "add",
    "args": {
     "p_id": null
    },
    "call": "save_school_event",
    "done": "Added. Families can see it.",
    "label": "Add an event",
    "style": "primary",
    "fields": [
     {
      "arg": "p_title",
      "kind": "text",
      "name": "p_title",
      "label": "Name",
      "required": true
     },
     {
      "arg": "p_campus",
      "kind": "choice",
      "name": "p_campus",
      "label": "Campus",
      "value": "03c57036-50b7-4809-885e-6fb75251d2f3",
      "options": [
       {
        "label": "Riverbend Elementary (demo)",
        "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
       }
      ],
      "required": true
     },
     {
      "arg": "p_starts_on",
      "kind": "date",
      "name": "p_starts_on",
      "label": "Day",
      "required": true
     },
     {
      "arg": "p_starts_at",
      "kind": "time",
      "name": "p_starts_at",
      "label": "Time",
      "required": false
     },
     {
      "arg": "p_ends_on",
      "kind": "date",
      "name": "p_ends_on",
      "label": "Last day, if it runs longer",
      "required": false
     },
     {
      "arg": "p_place",
      "kind": "text",
      "name": "p_place",
      "label": "Place",
      "required": false
     },
     {
      "arg": "p_note",
      "help": "Every family at the campus reads this. Don't name a student.",
      "kind": "long",
      "name": "p_note",
      "label": "What families should know",
      "required": false
     }
    ]
   }
  ],
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "2704d8ad-1c6e-4ac6-b934-2018c3ed9166",
      "body": "Buses run on their usual times.",
      "title": "Classes start again",
      "detail": "Tue, Jan 5 · Every campus"
     },
     {
      "id": "c65ced06-d296-4b08-9617-c65cc36057f1",
      "body": "Bring a favorite book. Dinner is at 5:30 PM.",
      "title": "Family reading night",
      "detail": "Tue, Jan 12 · 6:00 PM · Library · Riverbend Elementary (demo)",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "c65ced06-d296-4b08-9617-c65cc36057f1"
        },
        "call": "save_school_event",
        "done": "Saved.",
        "label": "Change it",
        "fields": [
         {
          "arg": "p_title",
          "kind": "text",
          "name": "p_title",
          "label": "Name",
          "value": "Family reading night",
          "required": true
         },
         {
          "arg": "p_campus",
          "kind": "choice",
          "name": "p_campus",
          "label": "Campus",
          "value": "03c57036-50b7-4809-885e-6fb75251d2f3",
          "options": [
           {
            "label": "Riverbend Elementary (demo)",
            "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
           }
          ],
          "required": true
         },
         {
          "arg": "p_starts_on",
          "kind": "date",
          "name": "p_starts_on",
          "label": "Day",
          "value": "2027-01-12",
          "required": true
         },
         {
          "arg": "p_starts_at",
          "kind": "time",
          "name": "p_starts_at",
          "label": "Time",
          "value": "18:00",
          "required": false
         },
         {
          "arg": "p_ends_on",
          "kind": "date",
          "name": "p_ends_on",
          "label": "Last day, if it runs longer",
          "required": false
         },
         {
          "arg": "p_place",
          "kind": "text",
          "name": "p_place",
          "label": "Place",
          "value": "Library",
          "required": false
         },
         {
          "arg": "p_note",
          "kind": "long",
          "name": "p_note",
          "label": "What families should know",
          "value": "Bring a favorite book. Dinner is at 5:30 PM.",
          "required": false
         }
        ]
       },
       {
        "id": "off",
        "args": {
         "p_id": "c65ced06-d296-4b08-9617-c65cc36057f1"
        },
        "call": "cancel_school_event",
        "done": "Cancelled.",
        "label": "Cancel it",
        "style": "destructive",
        "fields": [],
        "confirm": "Take this event off every family's calendar?"
       }
      ]
     },
     {
      "id": "1a239c0a-e480-4161-b4ac-7b3f0cad9a19",
      "body": "Order forms go home the week before.",
      "title": "Picture day",
      "detail": "Tue, Jan 19 · Gym · Riverbend Elementary (demo)",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "1a239c0a-e480-4161-b4ac-7b3f0cad9a19"
        },
        "call": "save_school_event",
        "done": "Saved.",
        "label": "Change it",
        "fields": [
         {
          "arg": "p_title",
          "kind": "text",
          "name": "p_title",
          "label": "Name",
          "value": "Picture day",
          "required": true
         },
         {
          "arg": "p_campus",
          "kind": "choice",
          "name": "p_campus",
          "label": "Campus",
          "value": "03c57036-50b7-4809-885e-6fb75251d2f3",
          "options": [
           {
            "label": "Riverbend Elementary (demo)",
            "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
           }
          ],
          "required": true
         },
         {
          "arg": "p_starts_on",
          "kind": "date",
          "name": "p_starts_on",
          "label": "Day",
          "value": "2027-01-19",
          "required": true
         },
         {
          "arg": "p_starts_at",
          "kind": "time",
          "name": "p_starts_at",
          "label": "Time",
          "required": false
         },
         {
          "arg": "p_ends_on",
          "kind": "date",
          "name": "p_ends_on",
          "label": "Last day, if it runs longer",
          "required": false
         },
         {
          "arg": "p_place",
          "kind": "text",
          "name": "p_place",
          "label": "Place",
          "value": "Gym",
          "required": false
         },
         {
          "arg": "p_note",
          "kind": "long",
          "name": "p_note",
          "label": "What families should know",
          "value": "Order forms go home the week before.",
          "required": false
         }
        ]
       },
       {
        "id": "off",
        "args": {
         "p_id": "1a239c0a-e480-4161-b4ac-7b3f0cad9a19"
        },
        "call": "cancel_school_event",
        "done": "Cancelled.",
        "label": "Cancel it",
        "style": "destructive",
        "fields": [],
        "confirm": "Take this event off every family's calendar?"
       }
      ]
     },
     {
      "id": "abcbd79c-89cf-4023-a585-7b78fcb80cae",
      "title": "Grade 3 science museum trip",
      "detail": "Tue, Jan 26 · 8:15 AM · Leaves from the front door · Riverbend Elementary (demo)",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "abcbd79c-89cf-4023-a585-7b78fcb80cae"
        },
        "call": "save_school_event",
        "done": "Saved.",
        "label": "Change it",
        "fields": [
         {
          "arg": "p_title",
          "kind": "text",
          "name": "p_title",
          "label": "Name",
          "value": "Grade 3 science museum trip",
          "required": true
         },
         {
          "arg": "p_campus",
          "kind": "choice",
          "name": "p_campus",
          "label": "Campus",
          "value": "03c57036-50b7-4809-885e-6fb75251d2f3",
          "options": [
           {
            "label": "Riverbend Elementary (demo)",
            "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
           }
          ],
          "required": true
         },
         {
          "arg": "p_starts_on",
          "kind": "date",
          "name": "p_starts_on",
          "label": "Day",
          "value": "2027-01-26",
          "required": true
         },
         {
          "arg": "p_starts_at",
          "kind": "time",
          "name": "p_starts_at",
          "label": "Time",
          "value": "08:15",
          "required": false
         },
         {
          "arg": "p_ends_on",
          "kind": "date",
          "name": "p_ends_on",
          "label": "Last day, if it runs longer",
          "required": false
         },
         {
          "arg": "p_place",
          "kind": "text",
          "name": "p_place",
          "label": "Place",
          "value": "Leaves from the front door",
          "required": false
         },
         {
          "arg": "p_note",
          "kind": "long",
          "name": "p_note",
          "label": "What families should know",
          "required": false
         }
        ]
       },
       {
        "id": "off",
        "args": {
         "p_id": "abcbd79c-89cf-4023-a585-7b78fcb80cae"
        },
        "call": "cancel_school_event",
        "done": "Cancelled.",
        "label": "Cancel it",
        "style": "destructive",
        "fields": [],
        "confirm": "Take this event off every family's calendar?"
       }
      ]
     },
     {
      "id": "8e53fc6d-4688-4f2e-a047-a9b1792b3b18",
      "title": "Spring music program",
      "detail": "Tue, Feb 23 · 6:30 PM · Cafeteria · Riverbend Elementary (demo)",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "8e53fc6d-4688-4f2e-a047-a9b1792b3b18"
        },
        "call": "save_school_event",
        "done": "Saved.",
        "label": "Change it",
        "fields": [
         {
          "arg": "p_title",
          "kind": "text",
          "name": "p_title",
          "label": "Name",
          "value": "Spring music program",
          "required": true
         },
         {
          "arg": "p_campus",
          "kind": "choice",
          "name": "p_campus",
          "label": "Campus",
          "value": "03c57036-50b7-4809-885e-6fb75251d2f3",
          "options": [
           {
            "label": "Riverbend Elementary (demo)",
            "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
           }
          ],
          "required": true
         },
         {
          "arg": "p_starts_on",
          "kind": "date",
          "name": "p_starts_on",
          "label": "Day",
          "value": "2027-02-23",
          "required": true
         },
         {
          "arg": "p_starts_at",
          "kind": "time",
          "name": "p_starts_at",
          "label": "Time",
          "value": "18:30",
          "required": false
         },
         {
          "arg": "p_ends_on",
          "kind": "date",
          "name": "p_ends_on",
          "label": "Last day, if it runs longer",
          "required": false
         },
         {
          "arg": "p_place",
          "kind": "text",
          "name": "p_place",
          "label": "Place",
          "value": "Cafeteria",
          "required": false
         },
         {
          "arg": "p_note",
          "kind": "long",
          "name": "p_note",
          "label": "What families should know",
          "required": false
         }
        ]
       },
       {
        "id": "off",
        "args": {
         "p_id": "8e53fc6d-4688-4f2e-a047-a9b1792b3b18"
        },
        "call": "cancel_school_event",
        "done": "Cancelled.",
        "label": "Cancel it",
        "style": "destructive",
        "fields": [],
        "confirm": "Take this event off every family's calendar?"
       }
      ]
     }
    ],
    "empty": "No events yet.",
    "title": "Coming up"
   }
  ]
 },
 "technology/Loaners": {
  "ref": null,
  "intro": "Devices lent while someone's own is repaired. Hand one out from its ticket.",
  "stack": "technology",
  "tiles": [
   {
    "label": "Out now",
    "value": "2"
   },
   {
    "tone": "bad",
    "label": "Past due",
    "value": "1"
   }
  ],
  "title": "Loaners",
  "screen": "Loaners",
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "6ecbad78-ca06-4772-ba3b-b4eaf96e9205",
      "open": {
       "ref": "IT-1006",
       "screen": "Loaners"
      },
      "tone": "bad",
      "title": "CB-FHS-2201 · Room 214 teacher",
      "value": "Due Dec 27, 2026",
      "detail": "IT-1006, Teacher laptop won't charge · out since Dec 20, 2026",
      "status": "2 days late",
      "actions": [
       {
        "id": "back",
        "args": {
         "p_id": "6ecbad78-ca06-4772-ba3b-b4eaf96e9205"
        },
        "call": "take_back_loaner",
        "done": "Off the list.",
        "label": "It is back",
        "fields": [
         {
          "arg": "p_condition",
          "kind": "choice",
          "name": "p_condition",
          "label": "Condition",
          "value": "Good",
          "options": [
           {
            "label": "Good",
            "value": "Good"
           },
           {
            "label": "Worn",
            "value": "Worn"
           },
           {
            "label": "Damaged",
            "value": "Damaged"
           },
           {
            "label": "Lost",
            "value": "Lost"
           }
          ],
          "required": true
         }
        ],
        "submit": "Save"
       }
      ]
     }
    ],
    "empty": "Nothing is late.",
    "title": "Past due"
   },
   {
    "rows": [
     {
      "id": "c47fe15d-100a-4ad7-82c9-c2840b3b235f",
      "open": {
       "ref": "IT-1003",
       "screen": "Loaners"
      },
      "title": "CB-RBE-0512 · Ms. Alvarez, Grade 4",
      "value": "Due Jan 3, 2027",
      "detail": "IT-1003, Chromebook screen cracked · out since Dec 27, 2026",
      "actions": [
       {
        "id": "back",
        "args": {
         "p_id": "c47fe15d-100a-4ad7-82c9-c2840b3b235f"
        },
        "call": "take_back_loaner",
        "done": "Off the list.",
        "label": "It is back",
        "fields": [
         {
          "arg": "p_condition",
          "kind": "choice",
          "name": "p_condition",
          "label": "Condition",
          "value": "Good",
          "options": [
           {
            "label": "Good",
            "value": "Good"
           },
           {
            "label": "Worn",
            "value": "Worn"
           },
           {
            "label": "Damaged",
            "value": "Damaged"
           },
           {
            "label": "Lost",
            "value": "Lost"
           }
          ],
          "required": true
         }
        ],
        "submit": "Save"
       }
      ]
     }
    ],
    "empty": "No other loaner is out.",
    "title": "Out"
   },
   {
    "rows": [],
    "empty": "None.",
    "title": "Back in the last 30 days"
   },
   {
    "rows": [
     {
      "id": "dd65bf3c-0922-4599-93eb-9279e42bcc84",
      "title": "Chromebook 0503 (CB-RBE-0503)",
      "detail": "Screen, Chromebook · recorded Dec 29, 2026",
      "actions": [
       {
        "id": "repair",
        "args": {
         "p_loss": "dd65bf3c-0922-4599-93eb-9279e42bcc84"
        },
        "call": "open_repair_ticket",
        "done": "A repair ticket is open with Technology.",
        "label": "Open a repair ticket",
        "fields": []
       }
      ]
     }
    ],
    "empty": "Every damaged device has a ticket.",
    "title": "Damaged devices with no repair ticket"
   }
  ]
 },
 "technology/Procedures": {
  "ref": null,
  "intro": "How your district does each job, safely. Technicians are read the safety reminders and then the steps.",
  "stack": "technology",
  "title": "Procedures",
  "screen": "Procedures",
  "search": {
   "q": null,
   "prompt": "Find a procedure"
  },
  "actions": [
   {
    "id": "add",
    "args": {
     "p_app": "technology"
    },
    "call": "save_work_procedure",
    "done": "Saved.",
    "label": "Write a procedure",
    "style": "primary",
    "fields": [
     {
      "arg": "p_title",
      "help": "Such as Change rooftop unit filters.",
      "kind": "text",
      "name": "p_title",
      "label": "Job",
      "required": true
     },
     {
      "arg": "p_steps",
      "kind": "long",
      "name": "p_steps",
      "label": "Steps, one on each line",
      "required": true
     },
     {
      "arg": "p_safety",
      "help": "Read first, before the steps.",
      "kind": "long",
      "name": "p_safety",
      "label": "Safety reminders, one on each line",
      "required": false
     },
     {
      "arg": "p_keywords",
      "help": "Separated by commas, so asking for it finds it.",
      "kind": "text",
      "name": "p_keywords",
      "label": "Words people use for it",
      "required": false
     }
    ],
    "submit": "Save"
   }
  ],
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "7c081df5-1bbc-45f9-bd59-60c93c531e96",
      "open": {
       "ref": "7c081df5-1bbc-45f9-bd59-60c93c531e96",
       "screen": "Procedures"
      },
      "tone": "warn",
      "title": "Projector or display not showing",
      "detail": "4 steps · 2 safety reminders",
      "status": "Sample"
     },
     {
      "id": "f5c42699-3c95-4a92-921f-1d0371c3278a",
      "open": {
       "ref": "f5c42699-3c95-4a92-921f-1d0371c3278a",
       "screen": "Procedures"
      },
      "tone": "warn",
      "title": "Work in a network closet",
      "detail": "4 steps · 2 safety reminders",
      "status": "Sample"
     }
    ],
    "empty": "None yet. Write the first one, or load a sheet of them in Import.",
    "title": "In use"
   }
  ]
 },
 "technology/Ticket rules": {
  "ref": null,
  "note": "The closest rule wins: kind and campus, then kind, then campus, then a rule for every other ticket. A rule never moves a ticket that is already open.",
  "intro": "Who a new ticket goes to on its own. With no rule for it, a ticket waits until a person gives it to someone.",
  "stack": "technology",
  "title": "Ticket rules",
  "screen": "Ticket rules",
  "actions": [
   {
    "id": "add",
    "args": {},
    "call": "save_ticket_rule",
    "done": "Saved. New tickets follow it.",
    "label": "Add a rule",
    "style": "primary",
    "fields": [
     {
      "arg": "p_category",
      "kind": "choice",
      "name": "p_category",
      "blank": "omit",
      "label": "Kind of problem",
      "value": "",
      "options": [
       {
        "label": "Any kind",
        "value": ""
       },
       {
        "label": "Device",
        "value": "Device"
       },
       {
        "label": "Network",
        "value": "Network"
       },
       {
        "label": "Account and access",
        "value": "Account and access"
       },
       {
        "label": "Software",
        "value": "Software"
       },
       {
        "label": "Classroom AV",
        "value": "Classroom AV"
       },
       {
        "label": "Printing",
        "value": "Printing"
       }
      ],
      "required": false
     },
     {
      "arg": "p_location",
      "kind": "choice",
      "name": "p_location",
      "blank": "omit",
      "label": "Campus",
      "value": "",
      "options": [
       {
        "label": "Any campus",
        "value": ""
       },
       {
        "label": "Central warehouse",
        "value": "WH-MAIN"
       },
       {
        "label": "Cypress Creek Elementary",
        "value": "CCE"
       },
       {
        "label": "Founders High",
        "value": "FHS"
       },
       {
        "label": "Lakeview Middle",
        "value": "LMS"
       },
       {
        "label": "Oak Park Middle",
        "value": "OPM"
       },
       {
        "label": "Pecan Grove Elementary",
        "value": "PGE"
       },
       {
        "label": "Riverbend Elementary",
        "value": "RBE"
       },
       {
        "label": "Technology depot",
        "value": "IT-DEPOT"
       }
      ],
      "required": false
     },
     {
      "arg": "p_to",
      "help": "For more than one person, it goes to whoever has the fewest open tickets.",
      "kind": "choice",
      "name": "p_to",
      "label": "Goes to",
      "value": "anyone",
      "options": [
       {
        "label": "Anyone who works tickets",
        "value": "anyone"
       },
       {
        "label": "Any Director",
        "value": "role:Director"
       },
       {
        "label": "Any Network Administrator",
        "value": "role:Network Administrator"
       },
       {
        "label": "Any Specialist",
        "value": "role:Specialist"
       },
       {
        "label": "Demo Field Technician",
        "value": "person:d0000000-0000-0000-0000-000000000016"
       },
       {
        "label": "Demo IT Director",
        "value": "person:d0000000-0000-0000-0000-000000000014"
       },
       {
        "label": "Demo IT Purchaser",
        "value": "person:d0000000-0000-0000-0000-000000000017"
       },
       {
        "label": "Demo Network Administrator",
        "value": "person:d0000000-0000-0000-0000-000000000015"
       }
      ],
      "required": true
     }
    ],
    "submit": "Save"
   }
  ],
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "9dc3db03-9c88-4afe-9a38-2d0a6a207490",
      "title": "Network, any campus",
      "value": "Demo Network Administrator",
      "actions": [
       {
        "id": "remove",
        "args": {
         "p_id": "9dc3db03-9c88-4afe-9a38-2d0a6a207490"
        },
        "call": "remove_ticket_rule",
        "done": "Removed.",
        "label": "Remove",
        "style": "destructive",
        "fields": [],
        "confirm": "Remove this rule? Tickets it already sent stay where they are."
       }
      ]
     }
    ],
    "empty": "No rules, so a person gives out every ticket.",
    "title": "Rules"
   }
  ]
 },
 "work_orders/Assets and PM": {
  "ref": null,
  "intro": "Equipment by campus. Open one for its upkeep, its history and what it has cost.",
  "stack": "work_orders",
  "title": "Assets",
  "screen": "Assets and PM",
  "search": {
   "q": null,
   "prompt": "Find by name, tag, serial or campus"
  },
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "RTU-7",
      "open": {
       "ref": "RTU-7",
       "screen": "Assets and PM"
      },
      "tone": "bad",
      "title": "RTU-7 rooftop unit, 10 ton",
      "value": "Dec 18, 2026",
      "detail": "RTU-7 · Cypress Creek Elementary · HVAC",
      "status": "PM overdue"
     },
     {
      "id": "CH-1",
      "open": {
       "ref": "CH-1",
       "screen": "Assets and PM"
      },
      "tone": "bad",
      "title": "Chiller CH-1, 300 ton",
      "value": "Dec 26, 2026",
      "detail": "CH-1 · Lakeview Middle · HVAC",
      "status": "PM overdue"
     },
     {
      "id": "ELEV-1",
      "open": {
       "ref": "ELEV-1",
       "screen": "Assets and PM"
      },
      "tone": "bad",
      "title": "Hydraulic elevator",
      "value": "Dec 28, 2026",
      "detail": "ELEV-1 · Founders High · Elevator",
      "status": "PM overdue"
     },
     {
      "id": "GEN-1",
      "open": {
       "ref": "GEN-1",
       "screen": "Assets and PM"
      },
      "tone": "warn",
      "title": "Emergency generator, 150 kW",
      "value": "Dec 31, 2026",
      "detail": "GEN-1 · Founders High · Electrical",
      "status": "PM due soon"
     },
     {
      "id": "RTU-3",
      "open": {
       "ref": "RTU-3",
       "screen": "Assets and PM"
      },
      "tone": "warn",
      "title": "RTU-3 rooftop unit, 15 ton",
      "value": "Jan 3, 2027",
      "detail": "RTU-3 · Riverbend Elementary · HVAC",
      "status": "PM due soon"
     },
     {
      "id": "CT-1",
      "open": {
       "ref": "CT-1",
       "screen": "Assets and PM"
      },
      "tone": "warn",
      "title": "Cooling tower CT-1",
      "value": "Jan 4, 2027",
      "detail": "CT-1 · Lakeview Middle · HVAC",
      "status": "PM due soon"
     },
     {
      "id": "AHU-2",
      "open": {
       "ref": "AHU-2",
       "screen": "Assets and PM"
      },
      "tone": "warn",
      "title": "AHU-2, gym",
      "value": "Jan 10, 2027",
      "detail": "AHU-2 · Riverbend Elementary · HVAC",
      "status": "PM due soon"
     },
     {
      "id": "ROOF-G",
      "open": {
       "ref": "ROOF-G",
       "screen": "Assets and PM"
      },
      "tone": "ok",
      "title": "Gym roof, modified bitumen",
      "value": "Jan 18, 2027",
      "detail": "ROOF-G · Cypress Creek Elementary · Roofing",
      "status": "Current"
     },
     {
      "id": "RTU-12",
      "open": {
       "ref": "RTU-12",
       "screen": "Assets and PM"
      },
      "tone": "ok",
      "title": "RTU-12 rooftop unit, 7.5 ton",
      "value": "Jan 28, 2027",
      "detail": "RTU-12 · Oak Park Middle · HVAC",
      "status": "Current"
     },
     {
      "id": "BLR-1",
      "open": {
       "ref": "BLR-1",
       "screen": "Assets and PM"
      },
      "tone": "ok",
      "title": "Boiler B-1",
      "value": "Feb 7, 2027",
      "detail": "BLR-1 · Lakeview Middle · HVAC",
      "status": "Current"
     },
     {
      "id": "WH-2",
      "open": {
       "ref": "WH-2",
       "screen": "Assets and PM"
      },
      "tone": "ok",
      "title": "Water heater, 100 gal",
      "value": "Mar 9, 2027",
      "detail": "WH-2 · Pecan Grove Elementary · Plumbing",
      "status": "Current"
     },
     {
      "id": "FA-PNL",
      "open": {
       "ref": "FA-PNL",
       "screen": "Assets and PM"
      },
      "tone": "ok",
      "title": "Fire alarm panel",
      "value": "Mar 29, 2027",
      "detail": "FA-PNL · Oak Park Middle · Life safety",
      "status": "Current"
     },
     {
      "id": "FA-DEMO-0005",
      "open": {
       "ref": "FA-DEMO-0005",
       "screen": "Assets and PM"
      },
      "title": "Walk-in freezer (demo)",
      "detail": "FA-DEMO-0005 · Riverbend Elementary",
      "status": "No schedule"
     },
     {
      "id": "FA-DEMO-0006",
      "open": {
       "ref": "FA-DEMO-0006",
       "screen": "Assets and PM"
      },
      "title": "Core switch, spare (demo)",
      "detail": "FA-DEMO-0006 · ",
      "status": "No schedule"
     }
    ],
    "empty": "No asset matches.",
    "title": "In use",
    "footer": "Up to 200, the next upkeep first. Search to find another."
   },
   {
    "rows": [],
    "empty": "None.",
    "title": "Retired"
   }
  ]
 },
 "work_orders/Calendar": {
  "ref": "week:2026-12-29:all",
  "grid": {
   "to": "2027-01-02",
   "now": "week:2026-12-29:all",
   "who": "all",
   "from": "2026-12-27",
   "kind": "week",
   "after": "week:2027-01-03:all",
   "items": [
    {
     "day": "2026-12-27",
     "ref": "WO-1074",
     "who": null,
     "open": true,
     "time": null,
     "tone": "warn",
     "what": "job",
     "place": "Lakeview Middle, Hall C",
     "title": "Replace the hallway light panel",
     "person": null,
     "status": "Due, no time set"
    },
    {
     "day": "2026-12-28",
     "ref": "WO-1043",
     "who": "Demo HVAC Technician",
     "open": true,
     "time": null,
     "tone": "bad",
     "what": "job",
     "place": "Lakeview Middle, Mechanical room",
     "title": "Chiller tripping on high head pressure",
     "person": "d0000000-0000-0000-0000-000000000009",
     "status": "Due, no time set"
    },
    {
     "day": "2026-12-28",
     "ref": "WO-1042",
     "who": "Demo HVAC Technician",
     "open": true,
     "time": null,
     "tone": "warn",
     "what": "job",
     "place": "Founders High, Gym",
     "title": "Gym lights flickering",
     "person": "d0000000-0000-0000-0000-000000000009",
     "status": "Due, no time set"
    },
    {
     "day": "2026-12-28",
     "ref": "ELEV-1",
     "who": null,
     "open": false,
     "time": null,
     "tone": null,
     "what": "upkeep",
     "place": "Founders High",
     "title": "Hydraulic elevator: Preventive maintenance",
     "person": null,
     "status": "Upkeep coming"
    },
    {
     "day": "2026-12-28",
     "ref": "WO-1045",
     "who": "Demo HVAC Technician",
     "open": true,
     "time": null,
     "tone": "warn",
     "what": "job",
     "place": "Pecan Grove Elementary, Kitchen",
     "title": "No hot water in kitchen",
     "person": "d0000000-0000-0000-0000-000000000009",
     "status": "Due, no time set"
    },
    {
     "day": "2026-12-29",
     "ref": "WO-1077",
     "who": "Demo HVAC Technician",
     "open": true,
     "time": "9:00 AM",
     "tone": null,
     "what": "job",
     "place": "",
     "title": "Upkeep: RTU-3 rooftop unit, 15 ton",
     "person": "d0000000-0000-0000-0000-000000000009",
     "status": "Dispatched"
    },
    {
     "day": "2026-12-29",
     "ref": "WO-1046",
     "who": "Demo HVAC Technician",
     "open": true,
     "time": null,
     "tone": "warn",
     "what": "job",
     "place": "Cypress Creek Elementary, Front entry",
     "title": "Door closer broken",
     "person": "d0000000-0000-0000-0000-000000000009",
     "status": "Due, no time set"
    },
    {
     "day": "2026-12-29",
     "ref": "WO-1050",
     "who": "Demo HVAC Technician",
     "open": true,
     "time": null,
     "tone": "bad",
     "what": "job",
     "place": "Founders High, Generator yard",
     "title": "Generator failed weekly test",
     "person": "d0000000-0000-0000-0000-000000000009",
     "status": "Due, no time set"
    },
    {
     "day": "2026-12-29",
     "ref": "playground",
     "who": null,
     "open": false,
     "time": null,
     "tone": null,
     "what": "inspection",
     "place": "Cypress Creek Elementary",
     "title": "Playground equipment, Pre-K playground",
     "person": null,
     "status": "Inspection due"
    },
    {
     "day": "2026-12-29",
     "ref": "WO-1072",
     "who": "Demo HVAC Technician",
     "open": true,
     "time": null,
     "tone": "bad",
     "what": "job",
     "place": "Riverbend Elementary, Kitchen",
     "title": "Smell of gas by the kitchen door",
     "person": "d0000000-0000-0000-0000-000000000009",
     "status": "Due, no time set"
    },
    {
     "day": "2026-12-29",
     "ref": "WO-1041",
     "who": "Demo HVAC Technician",
     "open": true,
     "time": null,
     "tone": "warn",
     "what": "job",
     "place": "Founders High, B-wing restroom",
     "title": "Water leak under sink",
     "person": "d0000000-0000-0000-0000-000000000009",
     "status": "Due, no time set"
    },
    {
     "day": "2026-12-30",
     "ref": "WO-1044",
     "who": "Demo HVAC Technician",
     "open": true,
     "time": null,
     "tone": "warn",
     "what": "job",
     "place": "Oak Park Middle, Library",
     "title": "Ceiling tiles stained",
     "person": "d0000000-0000-0000-0000-000000000009",
     "status": "Due, no time set"
    },
    {
     "day": "2026-12-30",
     "ref": "WO-1048",
     "who": "Demo HVAC Technician",
     "open": true,
     "time": null,
     "tone": "warn",
     "what": "job",
     "place": "Oak Park Middle, Auditorium",
     "title": "Exit sign out",
     "person": "d0000000-0000-0000-0000-000000000009",
     "status": "Due, no time set"
    },
    {
     "day": "2026-12-30",
     "ref": "WO-1066",
     "who": null,
     "open": true,
     "time": null,
     "tone": "warn",
     "what": "job",
     "place": "Founders High",
     "title": "Founders High (demo): Door 4, does not latch",
     "person": null,
     "status": "Due, no time set"
    }
   ],
   "other": "month:2026-12-27:all",
   "today": "2026-12-29",
   "before": "week:2026-12-20:all",
   "people": [
    {
     "id": "dc000000-0000-0000-0000-000000000001",
     "name": "Demo Custodial Supervisor",
     "title": "Custodial Supervisor"
    },
    {
     "id": "d0000000-0000-0000-0000-000000000009",
     "name": "Demo HVAC Technician",
     "title": "HVAC Technician"
    },
    {
     "id": "d0000000-0000-0000-0000-000000000006",
     "name": "Demo Maintenance Director",
     "title": "Director of Maintenance"
    }
   ]
  },
  "pick": {
   "ref": "week:2026-12-29:all",
   "label": "Who",
   "options": [
    {
     "label": "Everyone",
     "value": "week:2026-12-29:all"
    },
    {
     "label": "Nobody has it yet",
     "value": "week:2026-12-29:none"
    },
    {
     "label": "Demo Custodial Supervisor",
     "value": "week:2026-12-29:dc000000-0000-0000-0000-000000000001"
    },
    {
     "label": "Demo HVAC Technician",
     "value": "week:2026-12-29:d0000000-0000-0000-0000-000000000009"
    },
    {
     "label": "Demo Maintenance Director",
     "value": "week:2026-12-29:d0000000-0000-0000-0000-000000000006"
    }
   ]
  },
  "intro": "December 27 to January 2, 2027. Planned jobs, jobs due, upkeep coming and inspections.",
  "stack": "work_orders",
  "title": "Calendar",
  "screen": "Calendar",
  "allowed": true,
  "offline": true,
  "sections": [
   {
    "rows": [
     {
      "id": "WO-1047",
      "open": {
       "ref": "WO-1047",
       "screen": "Work orders"
      },
      "tone": "warn",
      "title": "WO-1047 Roof leak in gym",
      "value": "due Dec 25, 2026",
      "detail": "Cypress Creek Elementary · Gym · Demo HVAC Technician",
      "status": "High",
      "actions": [
       {
        "id": "plan",
        "args": {
         "p_id": "WO-1047"
        },
        "call": "plan_work_order",
        "done": "Planned. The person who asked has been told.",
        "label": "Set a time",
        "fields": [
         {
          "as": "iso",
          "arg": "p_scheduled_for",
          "kind": "datetime",
          "name": "p_scheduled_for",
          "label": "When",
          "required": true
         }
        ],
        "submit": "Save"
       },
       {
        "id": "give",
        "args": {
         "p_id": "WO-1047"
        },
        "call": "update_work_order",
        "done": "{=p_assign_to} has it now.",
        "label": "Move to",
        "fields": [
         {
          "arg": "p_assign_to",
          "kind": "choice",
          "name": "p_assign_to",
          "label": "Who",
          "value": "d0000000-0000-0000-0000-000000000009",
          "options": [
           {
            "label": "Demo Custodial Supervisor",
            "value": "dc000000-0000-0000-0000-000000000001"
           },
           {
            "label": "Demo HVAC Technician",
            "value": "d0000000-0000-0000-0000-000000000009"
           },
           {
            "label": "Demo Maintenance Director",
            "value": "d0000000-0000-0000-0000-000000000006"
           }
          ],
          "required": true
         }
        ],
        "submit": "Save"
       }
      ]
     },
     {
      "id": "WO-1040",
      "open": {
       "ref": "WO-1040",
       "screen": "Work orders"
      },
      "tone": "warn",
      "title": "WO-1040 Room too warm",
      "value": "due Dec 26, 2026",
      "detail": "Riverbend Elementary · Room 118 · Demo HVAC Technician",
      "status": "High",
      "actions": [
       {
        "id": "plan",
        "args": {
         "p_id": "WO-1040"
        },
        "call": "plan_work_order",
        "done": "Planned. The person who asked has been told.",
        "label": "Set a time",
        "fields": [
         {
          "as": "iso",
          "arg": "p_scheduled_for",
          "kind": "datetime",
          "name": "p_scheduled_for",
          "label": "When",
          "required": true
         }
        ],
        "submit": "Save"
       },
       {
        "id": "give",
        "args": {
         "p_id": "WO-1040"
        },
        "call": "update_work_order",
        "done": "{=p_assign_to} has it now.",
        "label": "Move to",
        "fields": [
         {
          "arg": "p_assign_to",
          "kind": "choice",
          "name": "p_assign_to",
          "label": "Who",
          "value": "d0000000-0000-0000-0000-000000000009",
          "options": [
           {
            "label": "Demo Custodial Supervisor",
            "value": "dc000000-0000-0000-0000-000000000001"
           },
           {
            "label": "Demo HVAC Technician",
            "value": "d0000000-0000-0000-0000-000000000009"
           },
           {
            "label": "Demo Maintenance Director",
            "value": "d0000000-0000-0000-0000-000000000006"
           }
          ],
          "required": true
         }
        ],
        "submit": "Save"
       }
      ]
     },
     {
      "id": "WO-1074",
      "open": {
       "ref": "WO-1074",
       "screen": "Work orders"
      },
      "tone": "warn",
      "title": "WO-1074 Replace the hallway light panel",
      "value": "due Dec 27, 2026",
      "detail": "Lakeview Middle · Hall C · nobody has it",
      "status": "High",
      "actions": [
       {
        "id": "plan",
        "args": {
         "p_id": "WO-1074"
        },
        "call": "plan_work_order",
        "done": "Planned. The person who asked has been told.",
        "label": "Set a time",
        "fields": [
         {
          "as": "iso",
          "arg": "p_scheduled_for",
          "kind": "datetime",
          "name": "p_scheduled_for",
          "label": "When",
          "required": true
         }
        ],
        "submit": "Save"
       },
       {
        "id": "give",
        "args": {
         "p_id": "WO-1074"
        },
        "call": "update_work_order",
        "done": "{=p_assign_to} has it now.",
        "label": "Give it to",
        "fields": [
         {
          "arg": "p_assign_to",
          "kind": "choice",
          "name": "p_assign_to",
          "label": "Who",
          "options": [
           {
            "label": "Demo Custodial Supervisor",
            "value": "dc000000-0000-0000-0000-000000000001"
           },
           {
            "label": "Demo HVAC Technician",
            "value": "d0000000-0000-0000-0000-000000000009"
           },
           {
            "label": "Demo Maintenance Director",
            "value": "d0000000-0000-0000-0000-000000000006"
           }
          ],
          "required": true
         }
        ],
        "submit": "Save"
       }
      ]
     },
     {
      "id": "WO-1042",
      "open": {
       "ref": "WO-1042",
       "screen": "Work orders"
      },
      "title": "WO-1042 Gym lights flickering",
      "value": "due Dec 28, 2026",
      "detail": "Founders High · Gym · Demo HVAC Technician",
      "status": "Low",
      "actions": [
       {
        "id": "plan",
        "args": {
         "p_id": "WO-1042"
        },
        "call": "plan_work_order",
        "done": "Planned. The person who asked has been told.",
        "label": "Set a time",
        "fields": [
         {
          "as": "iso",
          "arg": "p_scheduled_for",
          "kind": "datetime",
          "name": "p_scheduled_for",
          "label": "When",
          "required": true
         }
        ],
        "submit": "Save"
       },
       {
        "id": "give",
        "args": {
         "p_id": "WO-1042"
        },
        "call": "update_work_order",
        "done": "{=p_assign_to} has it now.",
        "label": "Move to",
        "fields": [
         {
          "arg": "p_assign_to",
          "kind": "choice",
          "name": "p_assign_to",
          "label": "Who",
          "value": "d0000000-0000-0000-0000-000000000009",
          "options": [
           {
            "label": "Demo Custodial Supervisor",
            "value": "dc000000-0000-0000-0000-000000000001"
           },
           {
            "label": "Demo HVAC Technician",
            "value": "d0000000-0000-0000-0000-000000000009"
           },
           {
            "label": "Demo Maintenance Director",
            "value": "d0000000-0000-0000-0000-000000000006"
           }
          ],
          "required": true
         }
        ],
        "submit": "Save"
       }
      ]
     },
     {
      "id": "WO-1045",
      "open": {
       "ref": "WO-1045",
       "screen": "Work orders"
      },
      "tone": "warn",
      "title": "WO-1045 No hot water in kitchen",
      "value": "due Dec 28, 2026",
      "detail": "Pecan Grove Elementary · Kitchen · Demo HVAC Technician",
      "status": "High",
      "actions": [
       {
        "id": "plan",
        "args": {
         "p_id": "WO-1045"
        },
        "call": "plan_work_order",
        "done": "Planned. The person who asked has been told.",
        "label": "Set a time",
        "fields": [
         {
          "as": "iso",
          "arg": "p_scheduled_for",
          "kind": "datetime",
          "name": "p_scheduled_for",
          "label": "When",
          "required": true
         }
        ],
        "submit": "Save"
       },
       {
        "id": "give",
        "args": {
         "p_id": "WO-1045"
        },
        "call": "update_work_order",
        "done": "{=p_assign_to} has it now.",
        "label": "Move to",
        "fields": [
         {
          "arg": "p_assign_to",
          "kind": "choice",
          "name": "p_assign_to",
          "label": "Who",
          "value": "d0000000-0000-0000-0000-000000000009",
          "options": [
           {
            "label": "Demo Custodial Supervisor",
            "value": "dc000000-0000-0000-0000-000000000001"
           },
           {
            "label": "Demo HVAC Technician",
            "value": "d0000000-0000-0000-0000-000000000009"
           },
           {
            "label": "Demo Maintenance Director",
            "value": "d0000000-0000-0000-0000-000000000006"
           }
          ],
          "required": true
         }
        ],
        "submit": "Save"
       }
      ]
     },
     {
      "id": "WO-1043",
      "open": {
       "ref": "WO-1043",
       "screen": "Work orders"
      },
      "tone": "bad",
      "title": "WO-1043 Chiller tripping on high head pressure",
      "value": "due Dec 28, 2026",
      "detail": "Lakeview Middle · Mechanical room · Demo HVAC Technician",
      "status": "Emergency",
      "actions": [
       {
        "id": "plan",
        "args": {
         "p_id": "WO-1043"
        },
        "call": "plan_work_order",
        "done": "Planned. The person who asked has been told.",
        "label": "Set a time",
        "fields": [
         {
          "as": "iso",
          "arg": "p_scheduled_for",
          "kind": "datetime",
          "name": "p_scheduled_for",
          "label": "When",
          "required": true
         }
        ],
        "submit": "Save"
       },
       {
        "id": "give",
        "args": {
         "p_id": "WO-1043"
        },
        "call": "update_work_order",
        "done": "{=p_assign_to} has it now.",
        "label": "Move to",
        "fields": [
         {
          "arg": "p_assign_to",
          "kind": "choice",
          "name": "p_assign_to",
          "label": "Who",
          "value": "d0000000-0000-0000-0000-000000000009",
          "options": [
           {
            "label": "Demo Custodial Supervisor",
            "value": "dc000000-0000-0000-0000-000000000001"
           },
           {
            "label": "Demo HVAC Technician",
            "value": "d0000000-0000-0000-0000-000000000009"
           },
           {
            "label": "Demo Maintenance Director",
            "value": "d0000000-0000-0000-0000-000000000006"
           }
          ],
          "required": true
         }
        ],
        "submit": "Save"
       }
      ]
     },
     {
      "id": "WO-1041",
      "open": {
       "ref": "WO-1041",
       "screen": "Work orders"
      },
      "tone": "warn",
      "title": "WO-1041 Water leak under sink",
      "value": "due Dec 29, 2026",
      "detail": "Founders High · B-wing restroom · Demo HVAC Technician",
      "status": "High",
      "actions": [
       {
        "id": "plan",
        "args": {
         "p_id": "WO-1041"
        },
        "call": "plan_work_order",
        "done": "Planned. The person who asked has been told.",
        "label": "Set a time",
        "fields": [
         {
          "as": "iso",
          "arg": "p_scheduled_for",
          "kind": "datetime",
          "name": "p_scheduled_for",
          "label": "When",
          "required": true
         }
        ],
        "submit": "Save"
       },
       {
        "id": "give",
        "args": {
         "p_id": "WO-1041"
        },
        "call": "update_work_order",
        "done": "{=p_assign_to} has it now.",
        "label": "Move to",
        "fields": [
         {
          "arg": "p_assign_to",
          "kind": "choice",
          "name": "p_assign_to",
          "label": "Who",
          "value": "d0000000-0000-0000-0000-000000000009",
          "options": [
           {
            "label": "Demo Custodial Supervisor",
            "value": "dc000000-0000-0000-0000-000000000001"
           },
           {
            "label": "Demo HVAC Technician",
            "value": "d0000000-0000-0000-0000-000000000009"
           },
           {
            "label": "Demo Maintenance Director",
            "value": "d0000000-0000-0000-0000-000000000006"
           }
          ],
          "required": true
         }
        ],
        "submit": "Save"
       }
      ]
     },
     {
      "id": "WO-1046",
      "open": {
       "ref": "WO-1046",
       "screen": "Work orders"
      },
      "title": "WO-1046 Door closer broken",
      "value": "due Dec 29, 2026",
      "detail": "Cypress Creek Elementary · Front entry · Demo HVAC Technician",
      "status": "Medium",
      "actions": [
       {
        "id": "plan",
        "args": {
         "p_id": "WO-1046"
        },
        "call": "plan_work_order",
        "done": "Planned. The person who asked has been told.",
        "label": "Set a time",
        "fields": [
         {
          "as": "iso",
          "arg": "p_scheduled_for",
          "kind": "datetime",
          "name": "p_scheduled_for",
          "label": "When",
          "required": true
         }
        ],
        "submit": "Save"
       },
       {
        "id": "give",
        "args": {
         "p_id": "WO-1046"
        },
        "call": "update_work_order",
        "done": "{=p_assign_to} has it now.",
        "label": "Move to",
        "fields": [
         {
          "arg": "p_assign_to",
          "kind": "choice",
          "name": "p_assign_to",
          "label": "Who",
          "value": "d0000000-0000-0000-0000-000000000009",
          "options": [
           {
            "label": "Demo Custodial Supervisor",
            "value": "dc000000-0000-0000-0000-000000000001"
           },
           {
            "label": "Demo HVAC Technician",
            "value": "d0000000-0000-0000-0000-000000000009"
           },
           {
            "label": "Demo Maintenance Director",
            "value": "d0000000-0000-0000-0000-000000000006"
           }
          ],
          "required": true
         }
        ],
        "submit": "Save"
       }
      ]
     },
     {
      "id": "WO-1050",
      "open": {
       "ref": "WO-1050",
       "screen": "Work orders"
      },
      "tone": "bad",
      "title": "WO-1050 Generator failed weekly test",
      "value": "due Dec 29, 2026",
      "detail": "Founders High · Generator yard · Demo HVAC Technician",
      "status": "Emergency",
      "actions": [
       {
        "id": "plan",
        "args": {
         "p_id": "WO-1050"
        },
        "call": "plan_work_order",
        "done": "Planned. The person who asked has been told.",
        "label": "Set a time",
        "fields": [
         {
          "as": "iso",
          "arg": "p_scheduled_for",
          "kind": "datetime",
          "name": "p_scheduled_for",
          "label": "When",
          "required": true
         }
        ],
        "submit": "Save"
       },
       {
        "id": "give",
        "args": {
         "p_id": "WO-1050"
        },
        "call": "update_work_order",
        "done": "{=p_assign_to} has it now.",
        "label": "Move to",
        "fields": [
         {
          "arg": "p_assign_to",
          "kind": "choice",
          "name": "p_assign_to",
          "label": "Who",
          "value": "d0000000-0000-0000-0000-000000000009",
          "options": [
           {
            "label": "Demo Custodial Supervisor",
            "value": "dc000000-0000-0000-0000-000000000001"
           },
           {
            "label": "Demo HVAC Technician",
            "value": "d0000000-0000-0000-0000-000000000009"
           },
           {
            "label": "Demo Maintenance Director",
            "value": "d0000000-0000-0000-0000-000000000006"
           }
          ],
          "required": true
         }
        ],
        "submit": "Save"
       }
      ]
     },
     {
      "id": "WO-1072",
      "open": {
       "ref": "WO-1072",
       "screen": "Work orders"
      },
      "tone": "bad",
      "title": "WO-1072 Smell of gas by the kitchen door",
      "value": "due Dec 29, 2026",
      "detail": "Riverbend Elementary · Kitchen · Demo HVAC Technician",
      "status": "Emergency",
      "actions": [
       {
        "id": "plan",
        "args": {
         "p_id": "WO-1072"
        },
        "call": "plan_work_order",
        "done": "Planned. The person who asked has been told.",
        "label": "Set a time",
        "fields": [
         {
          "as": "iso",
          "arg": "p_scheduled_for",
          "kind": "datetime",
          "name": "p_scheduled_for",
          "label": "When",
          "required": true
         }
        ],
        "submit": "Save"
       },
       {
        "id": "give",
        "args": {
         "p_id": "WO-1072"
        },
        "call": "update_work_order",
        "done": "{=p_assign_to} has it now.",
        "label": "Move to",
        "fields": [
         {
          "arg": "p_assign_to",
          "kind": "choice",
          "name": "p_assign_to",
          "label": "Who",
          "value": "d0000000-0000-0000-0000-000000000009",
          "options": [
           {
            "label": "Demo Custodial Supervisor",
            "value": "dc000000-0000-0000-0000-000000000001"
           },
           {
            "label": "Demo HVAC Technician",
            "value": "d0000000-0000-0000-0000-000000000009"
           },
           {
            "label": "Demo Maintenance Director",
            "value": "d0000000-0000-0000-0000-000000000006"
           }
          ],
          "required": true
         }
        ],
        "submit": "Save"
       }
      ]
     }
    ],
    "title": "Past due with no time set"
   }
  ]
 },
 "work_orders/Checklists": {
  "ref": null,
  "intro": "What gets inspected, how often, and where. What is due today is on Inspections.",
  "stack": "work_orders",
  "title": "Checklists",
  "screen": "Checklists",
  "actions": [
   {
    "id": "add",
    "args": {},
    "call": "save_inspection_checklist",
    "done": "Saved. Open it to add the places to inspect.",
    "label": "Write a checklist",
    "style": "primary",
    "fields": [
     {
      "arg": "p_name",
      "help": "Such as Boiler room, weekly.",
      "kind": "text",
      "name": "p_name",
      "label": "Name",
      "required": true
     },
     {
      "as": "int",
      "arg": "p_frequency_days",
      "kind": "number",
      "name": "p_frequency_days",
      "label": "Days between inspections",
      "required": true
     },
     {
      "arg": "p_category",
      "kind": "choice",
      "name": "p_category",
      "label": "Kind of work a failed item opens",
      "options": [
       "HVAC",
       "Electrical",
       "Plumbing",
       "Roofing",
       "Life safety",
       "Security",
       "Grounds",
       "Custodial",
       "Technology",
       "General"
      ],
      "required": true
     },
     {
      "arg": "p_checks",
      "kind": "long",
      "name": "p_checks",
      "label": "Items to pass or fail, one on each line",
      "required": true
     },
     {
      "arg": "p_written",
      "kind": "long",
      "name": "p_written",
      "label": "Items answered in words, one on each line",
      "required": false
     },
     {
      "arg": "p_basis",
      "help": "Shown to whoever does the inspection.",
      "kind": "long",
      "name": "p_basis",
      "label": "The rule or practice it follows",
      "required": false
     }
    ],
    "submit": "Save"
   }
  ],
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "aed",
      "open": {
       "ref": "aed",
       "screen": "Checklists"
      },
      "tone": "bad",
      "title": "AED",
      "detail": "every month · 7 items · 3 places",
      "status": "1 due"
     },
     {
      "id": "custodial_walkthrough",
      "open": {
       "ref": "custodial_walkthrough",
       "screen": "Checklists"
      },
      "tone": "bad",
      "title": "Custodial walkthrough",
      "detail": "every week · 5 items · 4 places",
      "status": "2 due"
     },
     {
      "id": "exit_lighting",
      "open": {
       "ref": "exit_lighting",
       "screen": "Checklists"
      },
      "tone": "ok",
      "title": "Exit sign / emergency lighting",
      "detail": "every month · 5 items · 1 place",
      "status": "Current"
     },
     {
      "id": "fire_extinguisher",
      "open": {
       "ref": "fire_extinguisher",
       "screen": "Checklists"
      },
      "tone": "bad",
      "title": "Fire extinguisher",
      "detail": "every month · 7 items · 4 places",
      "status": "1 due"
     },
     {
      "id": "hvac_filter",
      "open": {
       "ref": "hvac_filter",
       "screen": "Checklists"
      },
      "tone": "ok",
      "title": "HVAC filter",
      "detail": "every 90 days · 6 items · 1 place",
      "status": "Current"
     },
     {
      "id": "playground",
      "open": {
       "ref": "playground",
       "screen": "Checklists"
      },
      "tone": "bad",
      "title": "Playground equipment",
      "detail": "every week · 7 items · 2 places",
      "status": "2 due"
     },
     {
      "id": "roof",
      "open": {
       "ref": "roof",
       "screen": "Checklists"
      },
      "tone": "ok",
      "title": "Roof / gutters",
      "detail": "every 180 days · 6 items · 1 place",
      "status": "Current"
     }
    ],
    "empty": "None yet. Write the first one.",
    "title": "In use"
   }
  ]
 },
 "work_orders/Procedures": {
  "ref": null,
  "intro": "How your district does each job, safely. Put one on an asset's schedule and every job opens with its steps to tick.",
  "stack": "work_orders",
  "title": "Procedures",
  "screen": "Procedures",
  "search": {
   "q": null,
   "prompt": "Find a procedure"
  },
  "actions": [
   {
    "id": "add",
    "args": {
     "p_app": "work_orders"
    },
    "call": "save_work_procedure",
    "done": "Saved.",
    "label": "Write a procedure",
    "style": "primary",
    "fields": [
     {
      "arg": "p_title",
      "help": "Such as Change rooftop unit filters.",
      "kind": "text",
      "name": "p_title",
      "label": "Job",
      "required": true
     },
     {
      "arg": "p_steps",
      "kind": "long",
      "name": "p_steps",
      "label": "Steps, one on each line",
      "required": true
     },
     {
      "arg": "p_safety",
      "help": "Read first, before the steps.",
      "kind": "long",
      "name": "p_safety",
      "label": "Safety reminders, one on each line",
      "required": false
     },
     {
      "arg": "p_keywords",
      "help": "Separated by commas, so asking for it finds it.",
      "kind": "text",
      "name": "p_keywords",
      "label": "Words people use for it",
      "required": false
     }
    ],
    "submit": "Save"
   }
  ],
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "ea910a06-b48f-4733-9998-0e30f0e22599",
      "open": {
       "ref": "ea910a06-b48f-4733-9998-0e30f0e22599",
       "screen": "Procedures"
      },
      "tone": "warn",
      "title": "Reset a tripped breaker",
      "detail": "4 steps · 2 safety reminders",
      "status": "Sample"
     },
     {
      "id": "93bb763c-f3fb-42c4-9f3e-3cdae7779e5c",
      "open": {
       "ref": "93bb763c-f3fb-42c4-9f3e-3cdae7779e5c",
       "screen": "Procedures"
      },
      "tone": "warn",
      "title": "Roof access",
      "detail": "4 steps · 4 safety reminders",
      "status": "Sample"
     },
     {
      "id": "869220af-d169-423d-94b4-6e2060b80aca",
      "open": {
       "ref": "869220af-d169-423d-94b4-6e2060b80aca",
       "screen": "Procedures"
      },
      "tone": "warn",
      "title": "Rooftop unit not cooling",
      "detail": "5 steps · 2 safety reminders",
      "status": "Sample"
     }
    ],
    "empty": "None yet. Write the first one, or load a sheet of them in Import.",
    "title": "In use"
   }
  ]
 },
 "projects/Drawings#": {
  "ref": "sheet:7c0c2175-4f01-49ab-9021-7c50684695a2",
  "note": null,
  "intro": "Riverbend Elementary renovation · Architectural · Addendum 2, Dec 3, 2026",
  "stack": "projects",
  "tiles": [],
  "title": "A-101 First floor plan, east wing",
  "screen": "Drawings",
  "actions": [
   {
    "id": "share",
    "args": {
     "p_id": "7c0c2175-4f01-49ab-9021-7c50684695a2",
     "p_shared": false
    },
    "call": "share_drawing_sheet",
    "done": "Saved.",
    "label": "Stop sharing with contractors",
    "fields": []
   }
  ],
  "allowed": true,
  "drawing": {
   "id": "7c0c2175-4f01-49ab-9021-7c50684695a2",
   "pin": {
    "id": "pin",
    "args": {
     "p_sheet": "7c0c2175-4f01-49ab-9021-7c50684695a2"
    },
    "call": "add_drawing_mark",
    "done": "Pinned.",
    "label": "Pin something here",
    "fields": [
     {
      "arg": "p_note",
      "kind": "long",
      "name": "p_note",
      "label": "What is it about?",
      "required": true
     },
     {
      "arg": "p_opens",
      "kind": "choice",
      "name": "p_opens",
      "none": "Just a note",
      "label": "What should it be?",
      "options": [
       {
        "label": "A question",
        "value": "question"
       },
       {
        "label": "A punch item",
        "value": "item"
       }
      ],
      "required": false
     },
     {
      "arg": "p_cc",
      "kind": "choice",
      "name": "p_cc",
      "none": "The district",
      "label": "Which firm is it for?",
      "options": [
       {
        "label": "Gulf Coast Builders (demo)",
        "value": "CC-100"
       }
      ],
      "required": false
     }
    ]
   },
   "draw": {
    "id": "draw",
    "args": {
     "p_sheet": "7c0c2175-4f01-49ab-9021-7c50684695a2"
    },
    "call": "add_drawing_mark",
    "done": "Kept.",
    "label": "Keep this drawing",
    "fields": [
     {
      "arg": "p_note",
      "kind": "text",
      "name": "p_note",
      "label": "A note about it",
      "required": false
     }
    ]
   },
   "path": "sample/a-101-2.pdf",
   "marks": [
    {
     "by": "Demo Construction Director",
     "id": "58e84d8c-0974-4ee3-89cb-b9061e062de3",
     "kind": "pin",
     "note": "Patch the wall at the old thermostat",
     "page": 1,
     "tone": "bad",
     "about": "FI-109",
     "points": [
      [
       0.49,
       0.35
      ]
     ],
     "status": "Open"
    },
    {
     "by": "Demo Construction Director",
     "id": "802fb257-a13d-4c54-8424-ff3da91085f8",
     "kind": "pin",
     "note": "Which way does the vestibule door swing?",
     "page": 1,
     "tone": "warn",
     "about": "RFI-105",
     "points": [
      [
       0.735,
       0.43
      ]
     ],
     "status": "Open"
    }
   ],
   "title": "A-101 First floor plan, east wing"
  },
  "sections": [
   {
    "rows": [
     {
      "id": "58e84d8c-0974-4ee3-89cb-b9061e062de3",
      "tone": "bad",
      "title": "Patch the wall at the old thermostat",
      "detail": "FI-109 · Demo Construction Director",
      "status": "Open",
      "actions": [
       {
        "id": "off",
        "args": {
         "p_id": "58e84d8c-0974-4ee3-89cb-b9061e062de3"
        },
        "call": "remove_drawing_mark",
        "done": "Taken off.",
        "label": "Take the mark off",
        "fields": [],
        "confirm": "Take this mark off the sheet? A question or an item it opened stays."
       }
      ]
     },
     {
      "id": "802fb257-a13d-4c54-8424-ff3da91085f8",
      "tone": "warn",
      "title": "Which way does the vestibule door swing?",
      "detail": "RFI-105 · Demo Construction Director",
      "status": "Open",
      "actions": [
       {
        "id": "off",
        "args": {
         "p_id": "802fb257-a13d-4c54-8424-ff3da91085f8"
        },
        "call": "remove_drawing_mark",
        "done": "Taken off.",
        "label": "Take the mark off",
        "fields": [],
        "confirm": "Take this mark off the sheet? A question or an item it opened stays."
       }
      ]
     }
    ],
    "empty": "No marks yet. Press the drawing to add one.",
    "title": "Marks on this sheet"
   },
   {
    "rows": [
     {
      "id": "7c0c2175-4f01-49ab-9021-7c50684695a2",
      "tone": "ok",
      "title": "Addendum 2",
      "detail": "Dec 3, 2026",
      "status": "Newest"
     },
     {
      "id": "4fdbbe9a-1274-41b7-99fa-6f53ea1e69e5",
      "open": {
       "ref": "sheet:4fdbbe9a-1274-41b7-99fa-6f53ea1e69e5"
      },
      "title": "Issued for construction",
      "detail": "Aug 25, 2026",
      "status": "Older"
     }
    ],
    "empty": "Nothing here.",
    "title": "Issues of this sheet"
   }
  ]
 },
 "business_office/Sealed bids#": {
  "ref": "SOL-DEMO-4",
  "note": null,
  "intro": "Fabric shade over the playgrounds at three elementary campuses, with footings.",
  "stack": "business_office",
  "tiles": [
   {
    "label": "Bids due",
    "value": "Dec 22, 2026, 2:00 PM"
   },
   {
    "label": "Firms with the package",
    "value": "4"
   },
   {
    "label": "Bids",
    "value": "4",
    "detail": "Opened Dec 23, 2026, 4:17 PM"
   }
  ],
  "title": "Playground shade at three campuses (demo)",
  "screen": "Sealed bids",
  "actions": [],
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "7a9f6906-f026-4ad2-911c-628a5ca177e5",
      "body": "Fabric is guaranteed for ten years.",
      "tone": "warn",
      "facts": [
       [
        "Receipt",
        "H8F2N6VD1W"
       ],
       [
        "Contact",
        "Ines Calder (demo), bids@canopyworks.example, 555-0100"
       ]
      ],
      "files": [
       {
        "path": "sample/sample-quote.pdf",
        "title": "Bid form"
       }
      ],
      "title": "Canopy Works (demo)",
      "value": "$88,750.00",
      "detail": "Signed by Ines Calder (demo) · Sent Dec 19, 2026, 4:17 PM",
      "status": "Match to a vendor",
      "actions": [
       {
        "id": "match",
        "args": {
         "p_firm": "59c841bc-125e-4a3c-93e8-562f89f1a831"
        },
        "call": "match_bid_firm",
        "done": "Matched. The bid is on the procurement.",
        "label": "Match to a vendor",
        "fields": [
         {
          "arg": "p_vendor_key",
          "kind": "choice",
          "name": "p_vendor_key",
          "label": "Vendor",
          "options": [
           {
            "label": "Bayou Janitorial Products (demo)",
            "value": "V-CLEANCO"
           },
           {
            "label": "Brazos Design Group (demo)",
            "value": "V-ARCH"
           },
           {
            "label": "Brightline Electrical (demo)",
            "value": "V-BRIGHT"
           },
           {
            "label": "Coastal HVAC Supply (demo)",
            "value": "V-COASTAL"
           },
           {
            "label": "Gulf Coast Builders (demo)",
            "value": "V-BUILDCO"
           },
           {
            "label": "Gulf Coast Print Supply (demo)",
            "value": "V-PRINT"
           },
           {
            "label": "Lone Star School Supply (demo)",
            "value": "V-LONESTAR"
           },
           {
            "label": "Lone Star Technology Supply (demo)",
            "value": "V-TECH"
           },
           {
            "label": "Prairie Roofing (demo)",
            "value": "V-ROOF"
           },
           {
            "label": "Texas Gridline Energy (demo)",
            "value": "V-POWER"
           }
          ],
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "116e4c2f-274e-4353-8e58-45a38a05f8d9",
      "tone": "warn",
      "facts": [
       [
        "Receipt",
        "P5K9X3BL7J"
       ],
       [
        "Contact",
        "Marisol Trent (demo), bids@gulfcoastbuilders.example, 555-0100"
       ],
       [
        "Vendor",
        "Gulf Coast Builders (demo)"
       ]
      ],
      "files": [
       {
        "path": "sample/sample-quote.pdf",
        "title": "Bid form"
       }
      ],
      "title": "Gulf Coast Builders (demo)",
      "value": "$94,300.00",
      "detail": "Signed by Marisol Trent (demo) · Sent Dec 19, 2026, 4:17 PM"
     },
     {
      "id": "97429d56-6697-4fa2-9669-992ed6e8bf15",
      "body": "Ninety days from order to finish.",
      "tone": "warn",
      "facts": [
       [
        "Receipt",
        "W3R6Y2HJ9S"
       ],
       [
        "Contact",
        "Lee Abbott (demo), bids@prairieroofing.example, 555-0100"
       ],
       [
        "Vendor",
        "Prairie Roofing (demo)"
       ]
      ],
      "files": [
       {
        "path": "sample/sample-quote.pdf",
        "title": "Bid form"
       }
      ],
      "title": "Prairie Roofing (demo)",
      "value": "$97,600.00",
      "detail": "Signed by Lee Abbott (demo) · Sent Dec 20, 2026, 4:17 PM"
     },
     {
      "id": "1e2f811f-80ee-4b51-93f3-b3f578cd5a98",
      "tone": "warn",
      "facts": [
       [
        "Receipt",
        "Z1G4T8MC5Q"
       ],
       [
        "Contact",
        "Dana Whitlock (demo), bids@brightline.example, 555-0100"
       ],
       [
        "Vendor",
        "Brightline Electrical (demo)"
       ]
      ],
      "files": [
       {
        "path": "sample/sample-quote.pdf",
        "title": "Bid form"
       }
      ],
      "title": "Brightline Electrical (demo)",
      "value": "$101,875.00",
      "detail": "Signed by Dana Whitlock (demo) · Sent Dec 20, 2026, 4:17 PM"
     }
    ],
    "empty": "No bids came in.",
    "title": "Bids, lowest first",
    "footer": "The lowest amount is not always the award. Score and award on Procurements."
   },
   {
    "rows": [],
    "text": "The bid form with one total amount.\nThe fabric maker's warranty.\nDays from order to finish.",
    "title": "What each firm sends"
   },
   {
    "rows": [],
    "empty": "None yet.",
    "title": "Questions",
    "footer": "The firm that asked is not shown."
   },
   {
    "rows": [
     {
      "id": "99237fe7-1545-4b9a-9b1e-69d5b0c999bc",
      "files": [
       {
        "path": "sample/c-100.pdf",
        "title": "Open it"
       }
      ],
      "title": "Bid form and site plan",
      "detail": "Package · Dec 23, 2026, 4:17 PM · Taken by 4 firms"
     }
    ],
    "empty": "Add the package. Firms cannot bid without one.",
    "title": "Files"
   }
  ]
 },
 "learning/Master courses#": {
  "ref": "a5a63ae7-83a1-4650-9f7f-02fc2caf3885",
  "back": {
   "label": "All master courses",
   "screen": "Master courses"
  },
  "intro": "Math, Grade 3 · Last sent Dec 24, 2026, 10:35 AM",
  "stack": "learning",
  "tiles": [
   {
    "label": "Classes that follow",
    "value": "2"
   },
   {
    "tone": "warn",
    "label": "Classes the next Send changes",
    "value": "2"
   }
  ],
  "title": "Math, Grade 3: district master (demo)",
  "screen": "Master courses",
  "actions": [
   {
    "id": "send",
    "args": {
     "p_master": "a5a63ae7-83a1-4650-9f7f-02fc2caf3885"
    },
    "call": "send_master_changes",
    "done": "{say}",
    "label": "Send the changes",
    "style": "primary",
    "fields": [],
    "confirm": "Send the changes to 2 classes? New things arrive as drafts. What a teacher changed, and what a student has started, stays as it is."
   },
   {
    "id": "add",
    "args": {
     "p_master": "a5a63ae7-83a1-4650-9f7f-02fc2caf3885"
    },
    "call": "add_master_followers",
    "done": "{say}",
    "label": "Have classes follow it",
    "fields": [
     {
      "arg": "p_campus",
      "help": "Each class of this course that follows no master course yet.",
      "kind": "choice",
      "name": "p_campus",
      "none": "Every campus",
      "label": "Campus",
      "options": [],
      "required": false
     }
    ]
   },
   {
    "id": "away",
    "args": {
     "p_master": "a5a63ae7-83a1-4650-9f7f-02fc2caf3885"
    },
    "call": "put_away_master_course",
    "done": "Put away.",
    "label": "Put it away",
    "style": "destructive",
    "fields": [],
    "confirm": "Take this master course off the list? Its classes keep everything they have and stop following."
   }
  ],
  "allowed": true,
  "private": true,
  "sections": [
   {
    "rows": [
     {
      "id": "page",
      "open": {
       "ref": "a5a63ae7-83a1-4650-9f7f-02fc2caf3885",
       "screen": "Course pages"
      },
      "title": "Open the course page",
      "detail": "1 unit, 4 things on it"
     }
    ],
    "title": "The course",
    "footer": "What is on its page is what classes get. Its assignments start in the Gradebook and its quizzes in Quizzes, as for any class."
   },
   {
    "rows": [
     {
      "id": "97669246-500f-4e71-95ad-11d54d102d03",
      "tone": "ok",
      "title": "How long did it take?",
      "detail": "Page · new to 2 classes",
      "status": "New"
     }
    ],
    "empty": "Every class has everything it can get.",
    "title": "What Send will do"
   },
   {
    "rows": [
     {
      "id": "e9809512-b6a4-48ab-adc5-9f4407152177",
      "title": "Math, Grade 3 (period 2) (demo)",
      "detail": "Cypress Creek Elementary (demo) · Wren Castellano (synthetic)",
      "actions": [
       {
        "id": "stop",
        "args": {
         "p_class": "e9809512-b6a4-48ab-adc5-9f4407152177"
        },
        "call": "stop_following",
        "done": "It stopped following.",
        "label": "Stop following",
        "style": "destructive",
        "fields": [],
        "confirm": "This class keeps what it has and gets nothing more. Its teacher can follow again."
       }
      ]
     },
     {
      "id": "ce02dea9-01ba-4fd3-acac-eb25836e1beb",
      "title": "Math, Grade 3 (period 1)",
      "detail": "Riverbend Elementary (demo) · Demo Teacher",
      "actions": [
       {
        "id": "stop",
        "args": {
         "p_class": "ce02dea9-01ba-4fd3-acac-eb25836e1beb"
        },
        "call": "stop_following",
        "done": "It stopped following.",
        "label": "Stop following",
        "style": "destructive",
        "fields": [],
        "confirm": "This class keeps what it has and gets nothing more. Its teacher can follow again."
       }
      ]
     }
    ],
    "empty": "None yet.",
    "title": "Classes that follow"
   }
  ]
 },
 "learning/District tests#": {
  "ref": "c31241b9-5447-402d-a458-e2a265cda096",
  "back": {
   "label": "All district tests",
   "screen": "District tests"
  },
  "note": "No student is named here. This opening is logged.",
  "intro": "Closed · Dec 15, 2026, 8:00 AM to Dec 21, 2026, 3:30 PM",
  "stack": "learning",
  "tiles": [
   {
    "label": "Turned in",
    "value": "18 of 20"
   },
   {
    "label": "Average",
    "value": "73%"
   },
   {
    "tone": "warn",
    "label": "Waiting for a mark",
    "value": "2"
   }
  ],
  "title": "Fall math check, Grade 3 (demo)",
  "screen": "District tests",
  "actions": [
   {
    "id": "release",
    "args": {
     "p_test": "c31241b9-5447-402d-a458-e2a265cda096"
    },
    "call": "release_district_results",
    "done": "{say}",
    "label": "Release results to students",
    "style": "primary",
    "fields": [],
    "confirm": "Students and their families see their own results now. This can't be taken back. 2 papers are still waiting for a mark."
   },
   {
    "id": "days",
    "args": {
     "p_test": "c31241b9-5447-402d-a458-e2a265cda096"
    },
    "call": "save_district_test_days",
    "done": "Saved.",
    "label": "Change the days",
    "title": "Days and scores",
    "fields": [
     {
      "arg": "p_first",
      "kind": "date",
      "name": "p_first",
      "label": "First day",
      "value": "2026-12-15",
      "required": true
     },
     {
      "arg": "p_opens",
      "kind": "time",
      "name": "p_opens",
      "label": "Opens at",
      "value": "08:00",
      "required": true
     },
     {
      "arg": "p_last",
      "kind": "date",
      "name": "p_last",
      "label": "Last day",
      "value": "2026-12-21",
      "required": true
     },
     {
      "arg": "p_closes",
      "kind": "time",
      "name": "p_closes",
      "label": "Closes at",
      "value": "15:30",
      "required": true
     },
     {
      "as": "bool",
      "arg": "p_posted",
      "help": "No leaves it as a draft for each teacher to post.",
      "kind": "yesno",
      "name": "p_posted",
      "label": "Post it for the teachers",
      "value": "Yes",
      "required": true
     },
     {
      "as": "bool",
      "arg": "p_counts",
      "kind": "yesno",
      "name": "p_counts",
      "label": "Count it in class averages",
      "value": "No",
      "required": true
     },
     {
      "arg": "p_category",
      "help": "Like Assessments. A teacher whose class has no category by this name chooses one of theirs.",
      "kind": "text",
      "name": "p_category",
      "when": {
       "is": "Yes",
       "field": "p_counts"
      },
      "label": "Category it goes in",
      "required": false
     }
    ],
    "submit": "Save"
   }
  ],
  "allowed": true,
  "private": true,
  "sections": [
   {
    "rows": [
     {
      "id": "questions",
      "open": {
       "ref": "7f9fe395-e701-47c4-a121-658f2a8b4c9c|edit",
       "screen": "Quizzes"
      },
      "title": "Questions and rules",
      "detail": "5 questions · 6 points · 40 minutes · 1 try · Start word: maple"
     },
     {
      "id": "days",
      "title": "Days",
      "detail": "Dec 15, 2026, 8:00 AM to Dec 21, 2026, 3:30 PM"
     },
     {
      "id": "counts",
      "title": "In class averages",
      "detail": "No"
     },
     {
      "id": "results",
      "title": "Results for students",
      "detail": "Held until you release them"
     }
    ],
    "empty": "Nothing here.",
    "title": "The test"
   },
   {
    "rows": [
     {
      "id": "99d19007-f491-456e-ac3c-ced760f25504",
      "title": "Math, Grade 3",
      "detail": "DEMO-MATH3"
     }
    ],
    "empty": "Choose a course.",
    "title": "Courses",
    "actions": [
     {
      "id": "course",
      "args": {
       "p_test": "c31241b9-5447-402d-a458-e2a265cda096"
      },
      "call": "change_district_test_places",
      "done": "Added.",
      "label": "Add a course",
      "fields": [
       {
        "arg": "p_course",
        "kind": "choice",
        "name": "p_course",
        "label": "Course",
        "options": [
         {
          "label": "Algebra II",
          "value": "67ba56ce-2ac1-4ca3-81d4-d5f305d359a4"
         },
         {
          "label": "Art I",
          "value": "f395202c-bc65-4546-b6e9-92946418ecd4"
         },
         {
          "label": "Biology",
          "value": "04ed9506-894c-41ea-9391-215e848420eb"
         },
         {
          "label": "Chemistry",
          "value": "1afaf98a-f816-444c-91bb-6714138ec004"
         },
         {
          "label": "English III",
          "value": "ea702b58-36ab-4e37-a23a-7cccbfb67a6c"
         },
         {
          "label": "English, Grade 6",
          "value": "34fcea2e-84a0-4e6b-844e-691748869c73"
         },
         {
          "label": "Health",
          "value": "4555b6b0-52bd-4380-9900-e22b69ae26cf"
         },
         {
          "label": "Kindergarten",
          "value": "f05d2d51-fef3-4c99-932e-09be55d985d8"
         },
         {
          "label": "Math, Grade 7",
          "value": "2066b13f-8eec-4c60-8d9a-4e138bd0bc77"
         },
         {
          "label": "Reading, Grade 3",
          "value": "aedf6c72-4a60-4a66-987b-51528acd423f"
         },
         {
          "label": "Spanish II",
          "value": "b0aac78e-1bf4-4393-9ea8-99e1d5b659ca"
         },
         {
          "label": "Speech",
          "value": "3fe62b09-8496-4b75-923b-87653d18b947"
         },
         {
          "label": "Story and number time, Kindergarten",
          "value": "82da83a6-c85e-4a4b-a97f-407a7bf90277"
         },
         {
          "label": "U.S. History",
          "value": "5fcea57f-d2c8-4a8e-9810-e648ea03be92"
         }
        ],
        "required": true
       }
      ]
     }
    ]
   },
   {
    "rows": [],
    "empty": "Every campus. Add one to give it only there.",
    "title": "Campuses",
    "actions": [
     {
      "id": "campus",
      "args": {
       "p_test": "c31241b9-5447-402d-a458-e2a265cda096"
      },
      "call": "change_district_test_places",
      "done": "Added.",
      "label": "Add a campus",
      "fields": [
       {
        "arg": "p_campus",
        "kind": "choice",
        "name": "p_campus",
        "label": "Campus",
        "options": [
         {
          "label": "Cypress Creek Elementary",
          "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a"
         },
         {
          "label": "Founders High",
          "value": "99fec84f-2cb4-4784-8138-863c17516717"
         },
         {
          "label": "Lakeview Middle",
          "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3"
         },
         {
          "label": "Riverbend Elementary",
          "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
         }
        ],
        "required": true
       }
      ]
     }
    ]
   },
   {
    "rows": [
     {
      "id": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a",
      "open": {
       "ref": "c31241b9-5447-402d-a458-e2a265cda096|3283ff05-984b-4b2c-88f0-7b6ea8765e6a",
       "screen": "District tests"
      },
      "title": "Cypress Creek Elementary (demo)",
      "value": "74%",
      "detail": "7 of 8 turned in · 1 class"
     },
     {
      "id": "03c57036-50b7-4809-885e-6fb75251d2f3",
      "open": {
       "ref": "c31241b9-5447-402d-a458-e2a265cda096|03c57036-50b7-4809-885e-6fb75251d2f3",
       "screen": "District tests"
      },
      "title": "Riverbend Elementary (demo)",
      "value": "72%",
      "detail": "11 of 12 turned in, 2 to mark · 1 class"
     }
    ],
    "empty": "No class has it yet.",
    "title": "By campus",
    "footer": "A group with fewer than 5 marked papers is hidden, so nobody can be picked out. When only one is that small, the next smallest is hidden too."
   },
   {
    "rows": [
     {
      "id": "DM3.1",
      "tone": "warn",
      "title": "DM3.1",
      "value": "63%",
      "detail": "Demo: adds and subtracts within 1,000 (synthetic) · 2 questions",
      "status": "Look again"
     },
     {
      "id": "DM3.2",
      "title": "DM3.2",
      "value": "78%",
      "detail": "Demo: represents fractions on a number line (synthetic) · 3 questions"
     }
    ],
    "empty": "Nothing to show yet.",
    "title": "By TEKS"
   },
   {
    "rows": [
     {
      "id": "q1",
      "lines": [
       {
        "title": "1/3",
        "value": "0"
       },
       {
        "title": "2/4 (right)",
        "value": "13"
       },
       {
        "title": "2/3",
        "value": "3"
       },
       {
        "title": "1/4",
        "value": "0"
       }
      ],
      "title": "1. Which fraction names the same amount as 1/2?",
      "value": "81%",
      "detail": "16 students · DM3.2"
     },
     {
      "id": "q2",
      "lines": [
       {
        "title": "3/8",
        "value": "3"
       },
       {
        "title": "5/8 (right)",
        "value": "13"
       },
       {
        "title": "They are the same",
        "value": "0"
       }
      ],
      "title": "2. Which is greater?",
      "value": "81%",
      "detail": "16 students · DM3.2"
     },
     {
      "id": "q3",
      "title": "3. What is 356 + 278?",
      "value": "69%",
      "detail": "16 students · DM3.1"
     },
     {
      "id": "q4",
      "tone": "warn",
      "lines": [
       {
        "title": "True",
        "value": "7"
       },
       {
        "title": "False (right)",
        "value": "9"
       }
      ],
      "title": "4. 500 - 125 is 385.",
      "value": "56%",
      "detail": "16 students · DM3.1",
      "status": "Look again"
     },
     {
      "id": "q5",
      "title": "5. Mara cut a ribbon in 4 equal parts and used 3. What fraction is left? Tell how you know.",
      "value": "75%",
      "detail": "16 students · DM3.2"
     }
    ],
    "empty": "Nothing to show yet.",
    "title": "By question"
   }
  ]
 },
 "student_records/Attendance areas#": {
  "map": {
   "key": "AM-101Elementary",
   "draw": {
    "id": "draw",
    "args": {
     "p_map": "AM-101"
    },
    "call": "save_attendance_area",
    "done": "Added.",
    "label": "Draw an area",
    "fields": [
     {
      "arg": "p_campus",
      "kind": "choice",
      "name": "p_campus",
      "label": "Campus",
      "options": [
       {
        "label": "Central warehouse (demo)",
        "value": "1c0962e5-88b2-4ba8-88df-13351043088f"
       },
       {
        "label": "Cypress Creek Elementary (demo)",
        "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a"
       },
       {
        "label": "Founders High (demo)",
        "value": "99fec84f-2cb4-4784-8138-863c17516717"
       },
       {
        "label": "Lakeview Middle (demo)",
        "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3"
       },
       {
        "label": "Oak Park Middle (demo)",
        "value": "64fcc9a9-bf61-4880-886c-83eaecac53fb"
       },
       {
        "label": "Pecan Grove Elementary (demo)",
        "value": "62748a1d-f082-4455-9524-eb3210312f08"
       },
       {
        "label": "Riverbend Elementary (demo)",
        "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
       },
       {
        "label": "Technology depot (demo)",
        "value": "b527896b-c5ed-40f4-992c-8a635b64566c"
       }
      ],
      "required": true
     },
     {
      "arg": "p_level",
      "kind": "choice",
      "name": "p_level",
      "label": "Level",
      "value": "Elementary",
      "options": [
       {
        "label": "Elementary",
        "value": "Elementary"
       },
       {
        "label": "Middle",
        "value": "Middle"
       },
       {
        "label": "High",
        "value": "High"
       }
      ],
      "required": true
     }
    ]
   },
   "areas": [
    {
     "id": "fe11ac71-148e-4fae-8c46-89492a2f16b9",
     "name": "Cypress Creek Elementary (demo)",
     "color": 1,
     "shape": [
      [
       30.954,
       -97.06
      ],
      [
       30.954,
       -97.018
      ],
      [
       31.002,
       -97.018
      ],
      [
       31.002,
       -97.06
      ]
     ]
    },
    {
     "id": "3687e304-a912-401f-b437-ae58b697f620",
     "name": "Pecan Grove Elementary (demo)",
     "color": 2,
     "shape": [
      [
       30.93,
       -97.06
      ],
      [
       30.93,
       -97.018
      ],
      [
       30.954,
       -97.018
      ],
      [
       30.954,
       -97.06
      ]
     ]
    },
    {
     "id": "9ee1fc25-59f1-43db-988c-b348854a926d",
     "name": "Riverbend Elementary (demo)",
     "color": 0,
     "shape": [
      [
       30.93,
       -97.018
      ],
      [
       30.93,
       -96.988
      ],
      [
       31.002,
       -96.988
      ],
      [
       31.002,
       -97.018
      ]
     ]
    }
   ],
   "tiles": {},
   "campuses": [
    {
     "id": "03c57036-50b7-4809-885e-6fb75251d2f3",
     "lat": 30.97,
     "lng": -97.002,
     "name": "Riverbend Elementary (demo)"
    },
    {
     "id": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a",
     "lat": 30.99,
     "lng": -97.03,
     "name": "Cypress Creek Elementary (demo)"
    },
    {
     "id": "62748a1d-f082-4455-9524-eb3210312f08",
     "lat": 30.952,
     "lng": -97.04,
     "name": "Pecan Grove Elementary (demo)"
    }
   ]
  },
  "ref": "AM-101",
  "note": "This is a what-if. It moves no student.",
  "pick": {
   "ref": "AM-101:Elementary",
   "label": "Map",
   "options": [
    {
     "label": "Areas in use (synthetic), current: elementary",
     "value": "AM-100:Elementary"
    },
    {
     "label": "Areas in use (synthetic), current: middle",
     "value": "AM-100:Middle"
    },
    {
     "label": "Areas in use (synthetic), current: high",
     "value": "AM-100:High"
    },
    {
     "label": "Move the north strip to Cypress Creek (synthetic), what if: elementary",
     "value": "AM-101:Elementary"
    },
    {
     "label": "Move the north strip to Cypress Creek (synthetic), what if: middle",
     "value": "AM-101:Middle"
    },
    {
     "label": "Move the north strip to Cypress Creek (synthetic), what if: high",
     "value": "AM-101:High"
    }
   ]
  },
  "intro": "Move the north strip to Cypress Creek (synthetic), from fall 2027. Pecan Grove is over its room.",
  "stack": "student_records",
  "tiles": [
   {
    "label": "Elementary students on the map",
    "value": "1,350"
   },
   {
    "tone": "ok",
    "label": "In no area",
    "value": "0"
   },
   {
    "tone": "ok",
    "label": "Campuses over their room",
    "value": "0"
   },
   {
    "label": "Would change campus",
    "value": "150",
    "detail": "Beside the current map"
   }
  ],
  "screen": "Attendance areas",
  "actions": [
   {
    "id": "start",
    "args": {
     "p_from": "AM-101"
    },
    "call": "start_attendance_map",
    "done": "Copied. Choose it above and move a line.",
    "label": "Try a what-if",
    "style": "primary",
    "fields": [
     {
      "arg": "p_name",
      "kind": "text",
      "name": "p_name",
      "label": "Name",
      "required": true
     },
     {
      "as": "int",
      "arg": "p_first_fall",
      "kind": "number",
      "name": "p_first_fall",
      "label": "The fall it would start",
      "value": "2027",
      "required": true
     },
     {
      "arg": "p_note",
      "kind": "long",
      "name": "p_note",
      "label": "What it tries",
      "required": false
     }
    ]
   },
   {
    "id": "load",
    "args": {
     "p_map": "AM-101"
    },
    "call": "load_attendance_areas",
    "done": "{say}",
    "kind": "textfile",
    "intro": "From the map office, in latitude and longitude. An area is matched to a campus by its code or name, and takes the place of the areas of that level on this map.",
    "label": "Load areas from a file",
    "accept": ".geojson,.json,.kml",
    "fields": [
     {
      "arg": "p_level",
      "kind": "choice",
      "name": "p_level",
      "label": "Level",
      "value": "Elementary",
      "options": [
       {
        "label": "Elementary",
        "value": "Elementary"
       },
       {
        "label": "Middle",
        "value": "Middle"
       },
       {
        "label": "High",
        "value": "High"
       }
      ],
      "required": true
     }
    ],
    "file_label": "GeoJSON or KML file"
   },
   {
    "id": "type",
    "args": {
     "p_map": "AM-101"
    },
    "call": "save_attendance_area",
    "done": "Added.",
    "label": "Type an area's corners",
    "fields": [
     {
      "arg": "p_campus",
      "kind": "choice",
      "name": "p_campus",
      "label": "Campus",
      "options": [
       {
        "label": "Central warehouse (demo)",
        "value": "1c0962e5-88b2-4ba8-88df-13351043088f"
       },
       {
        "label": "Cypress Creek Elementary (demo)",
        "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a"
       },
       {
        "label": "Founders High (demo)",
        "value": "99fec84f-2cb4-4784-8138-863c17516717"
       },
       {
        "label": "Lakeview Middle (demo)",
        "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3"
       },
       {
        "label": "Oak Park Middle (demo)",
        "value": "64fcc9a9-bf61-4880-886c-83eaecac53fb"
       },
       {
        "label": "Pecan Grove Elementary (demo)",
        "value": "62748a1d-f082-4455-9524-eb3210312f08"
       },
       {
        "label": "Riverbend Elementary (demo)",
        "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
       },
       {
        "label": "Technology depot (demo)",
        "value": "b527896b-c5ed-40f4-992c-8a635b64566c"
       }
      ],
      "required": true
     },
     {
      "arg": "p_level",
      "kind": "choice",
      "name": "p_level",
      "label": "Level",
      "value": "Elementary",
      "options": [
       {
        "label": "Elementary",
        "value": "Elementary"
       },
       {
        "label": "Middle",
        "value": "Middle"
       },
       {
        "label": "High",
        "value": "High"
       }
      ],
      "required": true
     },
     {
      "arg": "p_corners",
      "help": "One to a line, latitude then longitude, going around the edge.",
      "kind": "long",
      "name": "p_corners",
      "label": "Corners",
      "required": true
     }
    ]
   },
   {
    "id": "away",
    "args": {
     "p_id": "AM-101"
    },
    "call": "put_away_attendance_map",
    "done": "Put away.",
    "label": "Put this map away",
    "style": "destructive",
    "fields": [],
    "confirm": "Put this what-if away?"
   },
   {
    "id": "adopt",
    "args": {
     "p_id": "AM-101"
    },
    "call": "adopt_attendance_map",
    "done": "This is the current map.",
    "label": "The Board adopted this map",
    "fields": [
     {
      "arg": "p_on",
      "kind": "date",
      "name": "p_on",
      "label": "Day",
      "required": true
     }
    ],
    "confirm": "Make this the current map? The one before it is kept as past. No student's campus changes."
   },
   {
    "id": "homes",
    "args": {},
    "call": "count_homes_into_blocks",
    "done": "{say}",
    "label": "Count the homes on file",
    "fields": [],
    "confirm": "Count the home points Transportation keeps into blocks about half a mile across? Only the counts are kept here."
   }
  ],
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a",
      "tone": "warn",
      "facts": [
       [
        "On the current map",
        "320"
       ],
       [
        "Expected later, of room",
        "121%"
       ]
      ],
      "title": "Cypress Creek Elementary (demo)",
      "value": "480",
      "detail": "Holds 480 · 580 expected later · 220 live two miles or more away",
      "status": "100% full"
     },
     {
      "id": "62748a1d-f082-4455-9524-eb3210312f08",
      "tone": "warn",
      "facts": [
       [
        "On the current map",
        "550"
       ],
       [
        "Expected later, of room",
        "95%"
       ]
      ],
      "title": "Pecan Grove Elementary (demo)",
      "value": "390",
      "detail": "Holds 420 · 400 expected later · 20 live two miles or more away",
      "status": "93% full"
     },
     {
      "id": "03c57036-50b7-4809-885e-6fb75251d2f3",
      "tone": "ok",
      "facts": [
       [
        "On the current map",
        "480"
       ],
       [
        "Expected later, of room",
        "86%"
       ]
      ],
      "title": "Riverbend Elementary (demo)",
      "value": "480",
      "detail": "Holds 560 · 480 expected later · 200 live two miles or more away",
      "status": "86% full"
     }
    ],
    "empty": "No elementary areas on this map yet.",
    "title": "Campuses",
    "footer": "Students are counted where they live, not where they go now. Transfers and programs are not in these counts. Counts are to the nearest ten."
   },
   {
    "rows": [
     {
      "id": "1",
      "title": "Pecan Grove Elementary (demo) to Cypress Creek Elementary (demo)",
      "value": "150"
     }
    ],
    "empty": "No one, at this level.",
    "title": "Who would change campus",
    "footer": "Students living where a line moved, beside the current map."
   },
   {
    "rows": [
     {
      "id": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a64fcc9a9-bf61-4880-886c-83eaecac53fb",
      "title": "Cypress Creek Elementary (demo) to Oak Park Middle (demo)",
      "value": "67%",
      "detail": "320 students"
     },
     {
      "id": "3283ff05-984b-4b2c-88f0-7b6ea8765e6ac4338554-2c0d-4107-8969-d8a1cc5107d3",
      "title": "Cypress Creek Elementary (demo) to Lakeview Middle (demo)",
      "value": "31%",
      "detail": "150 students"
     },
     {
      "id": "62748a1d-f082-4455-9524-eb3210312f08c4338554-2c0d-4107-8969-d8a1cc5107d3",
      "title": "Pecan Grove Elementary (demo) to Lakeview Middle (demo)",
      "value": "100%",
      "detail": "390 students"
     },
     {
      "id": "03c57036-50b7-4809-885e-6fb75251d2f364fcc9a9-bf61-4880-886c-83eaecac53fb",
      "title": "Riverbend Elementary (demo) to Oak Park Middle (demo)",
      "value": "50%",
      "detail": "240 students"
     },
     {
      "id": "03c57036-50b7-4809-885e-6fb75251d2f3c4338554-2c0d-4107-8969-d8a1cc5107d3",
      "title": "Riverbend Elementary (demo) to Lakeview Middle (demo)",
      "value": "50%",
      "detail": "240 students"
     }
    ],
    "empty": "Draw the next level's areas to see this.",
    "title": "Where they go next"
   },
   {
    "rows": [
     {
      "id": "fe11ac71-148e-4fae-8c46-89492a2f16b9",
      "title": "Cypress Creek Elementary (demo)",
      "detail": "Elementary · 4 corners",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "fe11ac71-148e-4fae-8c46-89492a2f16b9",
         "p_map": "AM-101"
        },
        "call": "save_attendance_area",
        "done": "Saved.",
        "label": "Change it",
        "fields": [
         {
          "arg": "p_campus",
          "kind": "choice",
          "name": "p_campus",
          "label": "Campus",
          "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "1c0962e5-88b2-4ba8-88df-13351043088f"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a"
           },
           {
            "label": "Founders High (demo)",
            "value": "99fec84f-2cb4-4784-8138-863c17516717"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "64fcc9a9-bf61-4880-886c-83eaecac53fb"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "62748a1d-f082-4455-9524-eb3210312f08"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
           },
           {
            "label": "Technology depot (demo)",
            "value": "b527896b-c5ed-40f4-992c-8a635b64566c"
           }
          ],
          "required": true
         },
         {
          "arg": "p_level",
          "kind": "choice",
          "name": "p_level",
          "label": "Level",
          "value": "Elementary",
          "options": [
           {
            "label": "Elementary",
            "value": "Elementary"
           },
           {
            "label": "Middle",
            "value": "Middle"
           },
           {
            "label": "High",
            "value": "High"
           }
          ],
          "required": true
         },
         {
          "arg": "p_corners",
          "help": "One to a line, latitude then longitude. Blank keeps the line as it is.",
          "kind": "long",
          "name": "p_corners",
          "label": "Corners",
          "value": "30.954, -97.060\n30.954, -97.018\n31.002, -97.018\n31.002, -97.060",
          "required": false
         }
        ]
       },
       {
        "id": "drop",
        "args": {
         "p_id": "fe11ac71-148e-4fae-8c46-89492a2f16b9",
         "p_map": "AM-101"
        },
        "call": "remove_attendance_area",
        "done": "Taken off.",
        "label": "Take it off",
        "style": "destructive",
        "fields": [],
        "confirm": "Take this area off the map?"
       }
      ]
     },
     {
      "id": "3687e304-a912-401f-b437-ae58b697f620",
      "title": "Pecan Grove Elementary (demo)",
      "detail": "Elementary · 4 corners",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "3687e304-a912-401f-b437-ae58b697f620",
         "p_map": "AM-101"
        },
        "call": "save_attendance_area",
        "done": "Saved.",
        "label": "Change it",
        "fields": [
         {
          "arg": "p_campus",
          "kind": "choice",
          "name": "p_campus",
          "label": "Campus",
          "value": "62748a1d-f082-4455-9524-eb3210312f08",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "1c0962e5-88b2-4ba8-88df-13351043088f"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a"
           },
           {
            "label": "Founders High (demo)",
            "value": "99fec84f-2cb4-4784-8138-863c17516717"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "64fcc9a9-bf61-4880-886c-83eaecac53fb"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "62748a1d-f082-4455-9524-eb3210312f08"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
           },
           {
            "label": "Technology depot (demo)",
            "value": "b527896b-c5ed-40f4-992c-8a635b64566c"
           }
          ],
          "required": true
         },
         {
          "arg": "p_level",
          "kind": "choice",
          "name": "p_level",
          "label": "Level",
          "value": "Elementary",
          "options": [
           {
            "label": "Elementary",
            "value": "Elementary"
           },
           {
            "label": "Middle",
            "value": "Middle"
           },
           {
            "label": "High",
            "value": "High"
           }
          ],
          "required": true
         },
         {
          "arg": "p_corners",
          "help": "One to a line, latitude then longitude. Blank keeps the line as it is.",
          "kind": "long",
          "name": "p_corners",
          "label": "Corners",
          "value": "30.930, -97.060\n30.930, -97.018\n30.954, -97.018\n30.954, -97.060",
          "required": false
         }
        ]
       },
       {
        "id": "drop",
        "args": {
         "p_id": "3687e304-a912-401f-b437-ae58b697f620",
         "p_map": "AM-101"
        },
        "call": "remove_attendance_area",
        "done": "Taken off.",
        "label": "Take it off",
        "style": "destructive",
        "fields": [],
        "confirm": "Take this area off the map?"
       }
      ]
     },
     {
      "id": "9ee1fc25-59f1-43db-988c-b348854a926d",
      "title": "Riverbend Elementary (demo)",
      "detail": "Elementary · 4 corners",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "9ee1fc25-59f1-43db-988c-b348854a926d",
         "p_map": "AM-101"
        },
        "call": "save_attendance_area",
        "done": "Saved.",
        "label": "Change it",
        "fields": [
         {
          "arg": "p_campus",
          "kind": "choice",
          "name": "p_campus",
          "label": "Campus",
          "value": "03c57036-50b7-4809-885e-6fb75251d2f3",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "1c0962e5-88b2-4ba8-88df-13351043088f"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a"
           },
           {
            "label": "Founders High (demo)",
            "value": "99fec84f-2cb4-4784-8138-863c17516717"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "64fcc9a9-bf61-4880-886c-83eaecac53fb"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "62748a1d-f082-4455-9524-eb3210312f08"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
           },
           {
            "label": "Technology depot (demo)",
            "value": "b527896b-c5ed-40f4-992c-8a635b64566c"
           }
          ],
          "required": true
         },
         {
          "arg": "p_level",
          "kind": "choice",
          "name": "p_level",
          "label": "Level",
          "value": "Elementary",
          "options": [
           {
            "label": "Elementary",
            "value": "Elementary"
           },
           {
            "label": "Middle",
            "value": "Middle"
           },
           {
            "label": "High",
            "value": "High"
           }
          ],
          "required": true
         },
         {
          "arg": "p_corners",
          "help": "One to a line, latitude then longitude. Blank keeps the line as it is.",
          "kind": "long",
          "name": "p_corners",
          "label": "Corners",
          "value": "30.930, -97.018\n30.930, -96.988\n31.002, -96.988\n31.002, -97.018",
          "required": false
         }
        ]
       },
       {
        "id": "drop",
        "args": {
         "p_id": "9ee1fc25-59f1-43db-988c-b348854a926d",
         "p_map": "AM-101"
        },
        "call": "remove_attendance_area",
        "done": "Taken off.",
        "label": "Take it off",
        "style": "destructive",
        "fields": [],
        "confirm": "Take this area off the map?"
       }
      ]
     }
    ],
    "empty": "None yet.",
    "title": "Areas on this map"
   }
  ]
 },
 "learning/Class lists and grades#": {
  "ref": "ce02dea9-01ba-4fd3-acac-eb25836e1beb:d61d3e83-db5c-41a7-bfbb-cd95f44f2f31",
  "back": {
   "label": "Class lists and grades",
   "screen": "Class lists and grades"
  },
  "note": "Not connected in this demo. The file still works, on made-up grades.",
  "pick": {
   "ref": "ce02dea9-01ba-4fd3-acac-eb25836e1beb:d61d3e83-db5c-41a7-bfbb-cd95f44f2f31",
   "label": "Grading period",
   "options": [
    {
     "label": "Six weeks 1",
     "value": "ce02dea9-01ba-4fd3-acac-eb25836e1beb:7d09b4e5-9b91-4ad1-b7ce-c80f669eda34"
    },
    {
     "label": "Six weeks 2",
     "value": "ce02dea9-01ba-4fd3-acac-eb25836e1beb:2a50dfc4-1f55-4a41-a082-b2340b14091a"
    },
    {
     "label": "Six weeks 3",
     "value": "ce02dea9-01ba-4fd3-acac-eb25836e1beb:d61d3e83-db5c-41a7-bfbb-cd95f44f2f31"
    },
    {
     "label": "Six weeks 4",
     "value": "ce02dea9-01ba-4fd3-acac-eb25836e1beb:d9b63bb2-4351-40ad-98b1-1e48800df83b"
    }
   ]
  },
  "intro": "November 4 to December 15.",
  "stack": "learning",
  "tiles": [
   {
    "label": "Not sent",
    "value": "1"
   },
   {
    "tone": "warn",
    "label": "Changed since",
    "value": "1"
   },
   {
    "tone": "ok",
    "label": "In the file",
    "value": "10"
   }
  ],
  "title": "Math, Grade 3 (period 1), Six weeks 3",
  "screen": "Class lists and grades",
  "actions": [
   {
    "id": "send",
    "args": {
     "p_mark": "1b308634443499241414638c06fad7f5",
     "p_class": "ce02dea9-01ba-4fd3-acac-eb25836e1beb",
     "p_period": "d61d3e83-db5c-41a7-bfbb-cd95f44f2f31"
    },
    "call": "send_grades",
    "done": "{said}",
    "label": "Make the file",
    "style": "primary",
    "fields": []
   }
  ],
  "allowed": true,
  "private": true,
  "sections": [
   {
    "rows": [
     {
      "id": "grades",
      "title": "The averages",
      "detail": "Student number, class, grading period and average. Most student systems can load this.",
      "actions": [
       {
        "id": "get-grades",
        "args": {
         "p_part": "grades",
         "p_send": "e0ca6a6b-4d82-47d8-a8c1-30ba9464c06a"
        },
        "call": "grade_file",
        "done": "The file is ready.",
        "kind": "savefile",
        "label": "Get the file",
        "fields": []
       }
      ]
     }
    ],
    "empty": "No file yet.",
    "title": "The file for the student system",
    "footer": "Made Dec 19, 10:35 AM. It holds student numbers and grades. Load it, then delete it. Each time someone gets it is logged."
   },
   {
    "rows": [
     {
      "id": "d5100000-0000-0000-0000-000000000087",
      "title": "Bennett, Rhys",
      "value": "62.2 F",
      "detail": "From 2 pieces of work. 1 waiting to be graded, so left out.",
      "status": "Not sent"
     },
     {
      "id": "d5100000-0000-0000-0000-000000000088",
      "tone": "warn",
      "title": "Foster, Talia",
      "value": "83.2 B",
      "detail": "From 2 pieces of work. 1 waiting to be graded, so left out. It was 79.2 when sent.",
      "status": "Changed"
     },
     {
      "id": "d5100000-0000-0000-0000-000000000082",
      "tone": "ok",
      "title": "Ibarra, Lena",
      "value": "81 B",
      "detail": "From 2 pieces of work. 1 waiting to be graded, so left out.",
      "status": "In the file"
     },
     {
      "id": "d5100000-0000-0000-0000-000000000085",
      "tone": "ok",
      "title": "Kim, Dean",
      "value": "86.6 B",
      "detail": "From 2 pieces of work. 1 waiting to be graded, so left out.",
      "status": "In the file"
     },
     {
      "id": "d5100000-0000-0000-0000-000000000090",
      "tone": "ok",
      "title": "Mensah, Mina",
      "value": "86.6 B",
      "detail": "From 2 pieces of work. 1 waiting to be graded, so left out.",
      "status": "In the file"
     },
     {
      "id": "d5100000-0000-0000-0000-000000000083",
      "tone": "ok",
      "title": "Meyer, Abel",
      "value": "88.2 B",
      "detail": "From 2 pieces of work. 1 waiting to be graded, so left out.",
      "status": "In the file"
     },
     {
      "id": "d5100000-0000-0000-0000-000000000086",
      "tone": "ok",
      "title": "Morales, Opal",
      "value": "83.8 B",
      "detail": "From 2 pieces of work. 1 waiting to be graded, so left out.",
      "status": "In the file"
     },
     {
      "id": "d5100000-0000-0000-0000-000000000084",
      "tone": "ok",
      "title": "Nguyen, Kira",
      "value": "80.4 B",
      "detail": "From 2 pieces of work. 1 waiting to be graded, so left out.",
      "status": "In the file"
     },
     {
      "id": "d5100000-0000-0000-0000-000000000081",
      "tone": "ok",
      "title": "Novak, Wyatt",
      "value": "83.8 B",
      "detail": "From 2 pieces of work. 1 waiting to be graded, so left out.",
      "status": "In the file"
     },
     {
      "id": "d5100000-0000-0000-0000-000000000091",
      "tone": "ok",
      "title": "Pham, Seth",
      "value": "93.8 A",
      "detail": "From 2 pieces of work. 1 waiting to be graded, so left out.",
      "status": "In the file"
     },
     {
      "id": "d5000000-0000-0000-0000-000000000001",
      "tone": "ok",
      "title": "Rivera, Mia",
      "value": "83.2 B",
      "detail": "From 2 pieces of work. 1 waiting to be graded, so left out.",
      "status": "In the file"
     },
     {
      "id": "d5100000-0000-0000-0000-000000000089",
      "tone": "ok",
      "title": "Wright, Hugo",
      "value": "80.4 B",
      "detail": "From 2 pieces of work. 1 waiting to be graded, so left out.",
      "status": "In the file"
     }
    ],
    "empty": "No one is in this class today.",
    "title": "What goes in the file",
    "footer": "The average families see for the work due in this period, by the same rules: late points, lowest scores left out and letters. Work with no score never counts as a zero. The file has student numbers and no names."
   },
   {
    "rows": [
     {
      "id": "e0ca6a6b-4d82-47d8-a8c1-30ba9464c06a",
      "tone": "ok",
      "title": "Dec 19, 10:35 AM",
      "detail": "11 averages for a file. From Demo Teacher.",
      "status": "File made"
     }
    ],
    "empty": "Nothing has been sent for this period.",
    "title": "Earlier"
   }
  ]
 },
 "learning/Easy for everyone#": {
  "ref": "9a00619e-f533-460f-9107-fad57d34f8f0",
  "note": "This finds only what a machine can tell. It can't say whether the words are good, or that a page works for everyone.",
  "pick": {
   "ref": "9a00619e-f533-460f-9107-fad57d34f8f0",
   "label": "Class",
   "options": [
    {
     "label": "Math, Grade 3 (period 1)",
     "value": "ce02dea9-01ba-4fd3-acac-eb25836e1beb"
    },
    {
     "label": "Reading, Grade 3 (period 2)",
     "value": "9a00619e-f533-460f-9107-fad57d34f8f0"
    },
    {
     "label": "Story and number time, Kindergarten (demo)",
     "value": "176989be-cb3f-4e40-8b79-772d19eb1d43"
    }
   ]
  },
  "intro": "What would help someone who listens to this class instead of seeing it, or reads it on a small screen.",
  "stack": "learning",
  "tiles": [
   {
    "tone": "warn",
    "label": "To fix in this class",
    "value": "4"
   }
  ],
  "screen": "Easy for everyone",
  "actions": [],
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "pdf4",
      "body": "\"Poem of the week.pdf\" is a picture of a page. It can't be read aloud or searched. Attach the document it was made from, or write what it says.",
      "files": [
       {
        "path": "sample/class-poem-scan.pdf",
        "title": "Poem of the week.pdf"
       }
      ],
      "title": "Poem of the week.pdf",
      "detail": "On the page \"Poem of the week (made up)\"",
      "actions": [
       {
        "id": "words",
        "args": {
         "p_id": "0b00f8bf-60da-4abf-9583-a0e938d45f87"
        },
        "call": "save_file_words",
        "done": "Saved. Students and families get these words too.",
        "label": "Add words",
        "style": "primary",
        "fields": [
         {
          "arg": "p_words",
          "help": "Write what is on the page, or attach the document it was made from instead.",
          "kind": "long",
          "name": "p_words",
          "label": "What does it say?",
          "required": true
         }
        ],
        "submit": "Save the words"
       }
      ],
      "link_label": "Open the video"
     }
    ],
    "title": "PDFs that can't be read aloud"
   },
   {
    "rows": [
     {
      "id": "link1",
      "body": "The link \"here\" doesn't say where it goes. Name what it opens, like \"Fractions practice\".",
      "title": "here",
      "detail": "On the page \"Poem of the week (made up)\"",
      "link_label": "Open the video"
     }
    ],
    "title": "Links to reword",
    "footer": "Open the page or the directions in Course pages to change the words of a link."
   },
   {
    "rows": [
     {
      "id": "writing2",
      "body": "The heading \"Talk about it\" skips a level. Someone listening finds their way by headings in order.",
      "title": "Talk about it",
      "detail": "On the page \"Poem of the week (made up)\"",
      "actions": [
       {
        "id": "fix",
        "args": {
         "p_id": "bb002580-4ecf-44f6-8a8c-a17a3d4a7493",
         "p_kind": "page"
        },
        "call": "fix_class_words",
        "done": "Fixed. Read it over.",
        "label": "Fix it",
        "fields": [],
        "confirm": "Put the headings in order and turn long capitals into sentences here? Read it over after, because a name may lose its capital."
       }
      ],
      "link_label": "Open the video"
     },
     {
      "id": "writing3",
      "body": "\"BRING YOUR SIGNED READING LOG BACK TO CLASS ON FRIDAY.\" is a long run of capitals. Capitals are slower to read, and may be read out one letter at a time.",
      "title": "BRING YOUR SIGNED READING LOG BACK TO CLASS ON FRIDAY.",
      "detail": "On the page \"Poem of the week (made up)\"",
      "actions": [
       {
        "id": "fix",
        "args": {
         "p_id": "bb002580-4ecf-44f6-8a8c-a17a3d4a7493",
         "p_kind": "page"
        },
        "call": "fix_class_words",
        "done": "Fixed. Read it over.",
        "label": "Fix it",
        "fields": [],
        "confirm": "Put the headings in order and turn long capitals into sentences here? Read it over after, because a name may lose its capital."
       }
      ],
      "link_label": "Open the video"
     }
    ],
    "title": "Headings and capitals"
   }
  ]
 },
 "work_orders/Assets and PM#": {
  "ref": "RTU-3",
  "back": {
   "label": "Assets",
   "screen": "Assets and PM"
  },
  "note": null,
  "intro": "RTU-3 · Riverbend Elementary · Trane Voyager",
  "stack": "work_orders",
  "tiles": [
   {
    "label": "Cost to date",
    "value": "$22",
    "detail": "2 jobs"
   },
   {
    "tone": "warn",
    "label": "Open work",
    "value": "2"
   },
   {
    "tone": "warn",
    "label": "Next upkeep",
    "value": "Jan 3, 2027"
   },
   {
    "label": "Life used",
    "value": "41%",
    "detail": "of 20 years"
   }
  ],
  "title": "RTU-3 rooftop unit, 15 ton",
  "screen": "Assets and PM",
  "actions": [
   {
    "id": "job",
    "args": {
     "p_channel": "Web form",
     "p_asset_key": "RTU-3",
     "p_client_ref": "{new}",
     "p_location_key": "RBE"
    },
    "call": "create_work_order",
    "done": "{id} created.",
    "label": "New work order",
    "style": "primary",
    "fields": [
     {
      "arg": "p_title",
      "kind": "text",
      "name": "p_title",
      "label": "Problem",
      "required": true
     },
     {
      "arg": "p_detail",
      "kind": "long",
      "name": "p_detail",
      "label": "Details",
      "required": false
     },
     {
      "arg": "p_priority",
      "kind": "choice",
      "name": "p_priority",
      "label": "How urgent",
      "value": "Medium",
      "options": [
       "Low",
       "Medium",
       "High",
       "Emergency"
      ],
      "required": true
     }
    ],
    "submit": "Create work order"
   },
   {
    "id": "edit",
    "args": {
     "p_key": "RTU-3"
    },
    "call": "change_asset",
    "done": "Saved.",
    "label": "Change it",
    "fields": [
     {
      "arg": "p_changes.name",
      "kind": "text",
      "name": "name",
      "label": "Name",
      "value": "RTU-3 rooftop unit, 15 ton",
      "required": true
     },
     {
      "arg": "p_changes.location",
      "kind": "choice",
      "name": "location",
      "label": "Campus",
      "value": "RBE",
      "options": [
       {
        "label": "Central warehouse",
        "value": "WH-MAIN"
       },
       {
        "label": "Cypress Creek Elementary",
        "value": "CCE"
       },
       {
        "label": "Founders High",
        "value": "FHS"
       },
       {
        "label": "Lakeview Middle",
        "value": "LMS"
       },
       {
        "label": "Oak Park Middle",
        "value": "OPM"
       },
       {
        "label": "Pecan Grove Elementary",
        "value": "PGE"
       },
       {
        "label": "Riverbend Elementary",
        "value": "RBE"
       },
       {
        "label": "Technology depot",
        "value": "IT-DEPOT"
       }
      ],
      "required": true
     },
     {
      "arg": "p_changes.category",
      "kind": "choice",
      "name": "category",
      "blank": "empty",
      "label": "Kind of work",
      "value": "HVAC",
      "options": [
       "HVAC",
       "Electrical",
       "Plumbing",
       "Roofing",
       "Life safety",
       "Security",
       "Grounds",
       "Custodial",
       "Technology",
       "General"
      ],
      "required": false
     },
     {
      "arg": "p_changes.make",
      "kind": "text",
      "name": "make",
      "blank": "empty",
      "label": "Make",
      "value": "Trane",
      "required": false
     },
     {
      "arg": "p_changes.model",
      "kind": "text",
      "name": "model",
      "blank": "empty",
      "label": "Model",
      "value": "Voyager",
      "required": false
     },
     {
      "arg": "p_changes.serial",
      "kind": "text",
      "name": "serial",
      "blank": "empty",
      "label": "Serial number",
      "required": false
     },
     {
      "arg": "p_changes.acquired",
      "kind": "date",
      "name": "acquired",
      "blank": "empty",
      "label": "Acquired",
      "value": "2018-10-12",
      "required": false
     },
     {
      "arg": "p_changes.warranty_ends",
      "kind": "date",
      "name": "warranty_ends",
      "blank": "empty",
      "label": "Warranty ends",
      "required": false
     },
     {
      "arg": "p_changes.cost",
      "kind": "number",
      "name": "cost",
      "blank": "empty",
      "label": "Cost",
      "value": "38500.00",
      "required": false
     },
     {
      "arg": "p_changes.replacement_cost",
      "kind": "number",
      "name": "replacement_cost",
      "blank": "empty",
      "label": "Replacement cost",
      "value": "45000.00",
      "required": false
     },
     {
      "arg": "p_changes.life_years",
      "kind": "number",
      "name": "life_years",
      "blank": "empty",
      "label": "Expected life in years",
      "value": "20",
      "required": false
     }
    ],
    "submit": "Save"
   },
   {
    "id": "schedule",
    "args": {
     "p_asset_key": "RTU-3"
    },
    "call": "save_asset_schedule",
    "done": "Saved. Its job opens by itself ahead of the day it is due.",
    "label": "Add upkeep",
    "fields": [
     {
      "arg": "p_name",
      "help": "Such as Change the filters.",
      "kind": "text",
      "name": "p_name",
      "label": "The work",
      "required": true
     },
     {
      "as": "int",
      "arg": "p_every_days",
      "help": "30 for each month, 365 for each year. Blank for once.",
      "kind": "number",
      "name": "p_every_days",
      "label": "Days between jobs",
      "required": false
     },
     {
      "arg": "p_next_on",
      "help": "Blank counts from today.",
      "kind": "date",
      "name": "p_next_on",
      "label": "Next due",
      "required": false
     },
     {
      "arg": "p_procedure",
      "kind": "choice",
      "name": "p_procedure",
      "label": "Steps from a procedure",
      "options": [
       {
        "label": "Reset a tripped breaker",
        "value": "ea910a06-b48f-4733-9998-0e30f0e22599"
       },
       {
        "label": "Roof access",
        "value": "93bb763c-f3fb-42c4-9f3e-3cdae7779e5c"
       },
       {
        "label": "Rooftop unit not cooling",
        "value": "869220af-d169-423d-94b4-6e2060b80aca"
       }
      ],
      "required": false
     },
     {
      "arg": "p_steps",
      "kind": "long",
      "name": "p_steps",
      "label": "Or write the steps here, one on each line",
      "required": false
     }
    ],
    "submit": "Save"
   },
   {
    "id": "retire",
    "args": {
     "p_key": "RTU-3"
    },
    "call": "retire_asset",
    "done": "{said}",
    "intro": "Its upkeep and inspections stop, and it leaves every count. Its history stays. Finance's own record of it does not change.",
    "label": "Retire",
    "style": "destructive",
    "fields": [
     {
      "arg": "p_why",
      "help": "Replaced, broken, sold.",
      "kind": "text",
      "name": "p_why",
      "label": "Why",
      "required": true
     }
    ],
    "submit": "Retire it"
   }
  ],
  "allowed": true,
  "offline": true,
  "sections": [
   {
    "rows": [
     {
      "id": "81997401-4ba6-465a-bed4-3485cd5b0e9e",
      "tone": "warn",
      "lines": [
       {
        "title": "1. Turn the unit off and lock it out."
       },
       {
        "title": "2. Change all eight filters, 20 by 25 by 2."
       },
       {
        "title": "3. Wipe the drain pan and check that it drains."
       },
       {
        "title": "4. Turn it on and listen for two minutes."
       }
      ],
      "title": "Preventive maintenance",
      "value": "Jan 3, 2027",
      "detail": "every 90 days · 4 steps · last never",
      "status": "Due soon",
      "actions": [
       {
        "id": "change",
        "args": {
         "p_id": "81997401-4ba6-465a-bed4-3485cd5b0e9e",
         "p_asset_key": "RTU-3"
        },
        "call": "save_asset_schedule",
        "done": "Saved.",
        "label": "Change",
        "title": "Change this upkeep",
        "fields": [
         {
          "arg": "p_name",
          "help": "Such as Change the filters.",
          "kind": "text",
          "name": "p_name",
          "label": "The work",
          "value": "Preventive maintenance",
          "required": true
         },
         {
          "as": "int",
          "arg": "p_every_days",
          "help": "30 for each month, 365 for each year. Blank for once.",
          "kind": "number",
          "name": "p_every_days",
          "label": "Days between jobs",
          "value": "90",
          "required": false
         },
         {
          "arg": "p_next_on",
          "help": "Blank counts from today.",
          "kind": "date",
          "name": "p_next_on",
          "label": "Next due",
          "value": "2027-01-03",
          "required": false
         },
         {
          "arg": "p_procedure",
          "kind": "choice",
          "name": "p_procedure",
          "label": "Steps from a procedure",
          "options": [
           {
            "label": "Reset a tripped breaker",
            "value": "ea910a06-b48f-4733-9998-0e30f0e22599"
           },
           {
            "label": "Roof access",
            "value": "93bb763c-f3fb-42c4-9f3e-3cdae7779e5c"
           },
           {
            "label": "Rooftop unit not cooling",
            "value": "869220af-d169-423d-94b4-6e2060b80aca"
           }
          ],
          "required": false
         },
         {
          "arg": "p_steps",
          "kind": "long",
          "name": "p_steps",
          "label": "Or write the steps here, one on each line",
          "value": "Turn the unit off and lock it out.\nChange all eight filters, 20 by 25 by 2.\nWipe the drain pan and check that it drains.\nTurn it on and listen for two minutes.",
          "required": false
         }
        ],
        "submit": "Save"
       },
       {
        "id": "end",
        "args": {
         "p_id": "81997401-4ba6-465a-bed4-3485cd5b0e9e"
        },
        "call": "end_asset_schedule",
        "done": "Stopped.",
        "label": "Stop",
        "style": "destructive",
        "fields": [],
        "confirm": "Stop Preventive maintenance? No more jobs open for it. One already open stays."
       }
      ]
     },
     {
      "id": "326b00bf-daf9-44df-b0c6-5705077d3530",
      "tone": "ok",
      "lines": [
       {
        "title": "1. Turn the unit off and lock it out."
       },
       {
        "title": "2. Clean both coils."
       },
       {
        "title": "3. Check the belts and bearings."
       },
       {
        "title": "4. Test the smoke detector in the duct."
       },
       {
        "title": "5. Record the refrigerant pressures."
       }
      ],
      "title": "Yearly check",
      "value": "Apr 28, 2027",
      "detail": "every year · 5 steps · last never",
      "status": "Current",
      "actions": [
       {
        "id": "change",
        "args": {
         "p_id": "326b00bf-daf9-44df-b0c6-5705077d3530",
         "p_asset_key": "RTU-3"
        },
        "call": "save_asset_schedule",
        "done": "Saved.",
        "label": "Change",
        "title": "Change this upkeep",
        "fields": [
         {
          "arg": "p_name",
          "help": "Such as Change the filters.",
          "kind": "text",
          "name": "p_name",
          "label": "The work",
          "value": "Yearly check",
          "required": true
         },
         {
          "as": "int",
          "arg": "p_every_days",
          "help": "30 for each month, 365 for each year. Blank for once.",
          "kind": "number",
          "name": "p_every_days",
          "label": "Days between jobs",
          "value": "365",
          "required": false
         },
         {
          "arg": "p_next_on",
          "help": "Blank counts from today.",
          "kind": "date",
          "name": "p_next_on",
          "label": "Next due",
          "value": "2027-04-28",
          "required": false
         },
         {
          "arg": "p_procedure",
          "kind": "choice",
          "name": "p_procedure",
          "label": "Steps from a procedure",
          "options": [
           {
            "label": "Reset a tripped breaker",
            "value": "ea910a06-b48f-4733-9998-0e30f0e22599"
           },
           {
            "label": "Roof access",
            "value": "93bb763c-f3fb-42c4-9f3e-3cdae7779e5c"
           },
           {
            "label": "Rooftop unit not cooling",
            "value": "869220af-d169-423d-94b4-6e2060b80aca"
           }
          ],
          "required": false
         },
         {
          "arg": "p_steps",
          "kind": "long",
          "name": "p_steps",
          "label": "Or write the steps here, one on each line",
          "value": "Turn the unit off and lock it out.\nClean both coils.\nCheck the belts and bearings.\nTest the smoke detector in the duct.\nRecord the refrigerant pressures.",
          "required": false
         }
        ],
        "submit": "Save"
       },
       {
        "id": "end",
        "args": {
         "p_id": "326b00bf-daf9-44df-b0c6-5705077d3530"
        },
        "call": "end_asset_schedule",
        "done": "Stopped.",
        "label": "Stop",
        "style": "destructive",
        "fields": [],
        "confirm": "Stop Yearly check? No more jobs open for it. One already open stays."
       }
      ]
     }
    ],
    "empty": "No upkeep is set for it.",
    "title": "Upkeep"
   },
   {
    "rows": [
     {
      "id": "WO-1077",
      "open": {
       "ref": "WO-1077",
       "screen": "Work orders"
      },
      "tone": "warn",
      "title": "WO-1077 Upkeep: RTU-3 rooftop unit, 15 ton",
      "detail": "Preventive · Dec 29, 2026 · Demo HVAC Technician",
      "status": "Dispatched"
     },
     {
      "id": "WO-1040",
      "open": {
       "ref": "WO-1040",
       "screen": "Work orders"
      },
      "tone": "warn",
      "title": "WO-1040 Room too warm",
      "value": "$22",
      "detail": "Corrective · Dec 25, 2026 · Demo HVAC Technician",
      "status": "In progress"
     }
    ],
    "empty": "No work order yet.",
    "title": "Work done and open"
   },
   {
    "rows": [
     {
      "id": 2026,
      "title": "2026",
      "value": "$22",
      "detail": "2 jobs"
     }
    ],
    "title": "Cost by year",
    "footer": "Labor at the trade's rate, parts, and vendor invoices Finance approved."
   },
   {
    "rows": [
     {
      "id": "f1",
      "title": "Asset tag",
      "value": "RTU-3"
     },
     {
      "id": "f2",
      "title": "Kind of work",
      "value": "HVAC"
     },
     {
      "id": "f4",
      "title": "Acquired",
      "value": "Oct 12, 2018"
     },
     {
      "id": "f6",
      "title": "Cost",
      "value": "$38,500"
     },
     {
      "id": "f7",
      "title": "Replacement cost",
      "value": "$45,000"
     },
     {
      "id": "f8",
      "title": "Expected life",
      "value": "20 years"
     },
     {
      "id": "f9",
      "title": "Where it came from",
      "value": "Demo"
     }
    ],
    "empty": "Nothing here.",
    "title": "About it"
   }
  ]
 },
 "technology/Loaners#": {
  "ref": "IT-1003",
  "back": {
   "label": "Loaners",
   "screen": "Loaners"
  },
  "note": null,
  "intro": "Chromebook screen cracked",
  "stack": "technology",
  "title": "Loaner for IT-1003",
  "screen": "Loaners",
  "actions": [],
  "allowed": true,
  "sections": [
   {
    "rows": [
     {
      "id": "c47fe15d-100a-4ad7-82c9-c2840b3b235f",
      "tone": "warn",
      "title": "CB-RBE-0512 is out to Ms. Alvarez, Grade 4, due back Jan 3, 2027.",
      "detail": "Handed out Dec 27, 2026 · by Demo Field Technician",
      "status": "Out",
      "actions": [
       {
        "id": "back",
        "args": {
         "p_id": "c47fe15d-100a-4ad7-82c9-c2840b3b235f"
        },
        "call": "take_back_loaner",
        "done": "Off the list.",
        "label": "It is back",
        "fields": [
         {
          "arg": "p_condition",
          "kind": "choice",
          "name": "p_condition",
          "label": "Condition",
          "value": "Good",
          "options": [
           {
            "label": "Good",
            "value": "Good"
           },
           {
            "label": "Worn",
            "value": "Worn"
           },
           {
            "label": "Damaged",
            "value": "Damaged"
           },
           {
            "label": "Lost",
            "value": "Lost"
           }
          ],
          "required": true
         }
        ],
        "submit": "Save"
       }
      ]
     }
    ],
    "empty": "No loaner has gone out on this ticket.",
    "title": "On this ticket"
   }
  ]
 }
};
export const CONTRACTOR = {
 "home": {
  "name": "Marisol Trent (demo)",
  "found": true,
  "terms": null,
  "contracts": [
   {
    "cc": "CC-100",
    "firm": "Gulf Coast Builders (demo)",
    "ends_on": "2027-08-20",
    "project": "Riverbend Elementary renovation"
   }
  ],
  "terms_due": false,
  "contractor": true
 },
 "tabs": {
  "Contract": {
   "ref": null,
   "tab": "Contract",
   "intro": "Riverbend Elementary renovation for Demo ISD. Your access lasts through Aug 20, 2027.",
   "tiles": [
    {
     "label": "Contract",
     "value": "$28,000,000.00"
    },
    {
     "label": "Paid so far",
     "value": "$7,778,600.00"
    },
    {
     "open": {
      "screen": "Site items"
     },
     "label": "Site items to fix",
     "value": "6"
    },
    {
     "open": {
      "screen": "Submittals"
     },
     "label": "Submittals to send again",
     "value": "1"
    },
    {
     "open": {
      "screen": "Questions"
     },
     "label": "Open questions",
     "value": "4"
    }
   ],
   "actions": [],
   "allowed": true,
   "sections": [
    {
     "rows": [
      {
       "id": "MT-101",
       "title": "Above-ceiling walk",
       "detail": "Dec 25, 2026 · 1:30 PM · East wing"
      },
      {
       "id": "MT-100",
       "body": "Drywall is two days behind in the west wing.\nThe architect will answer the flooring question this week.\nThe next inspection is the above-ceiling walk.",
       "lines": [
        {
         "title": "Send the revised schedule for the west wing",
         "value": "Due Dec 22, 2026",
         "detail": "Gulf Coast Builders"
        },
        {
         "title": "Confirm the move dates with the campus",
         "value": "Due Dec 26, 2026",
         "detail": "Demo Project Manager"
        }
       ],
       "title": "Weekly site meeting",
       "detail": "Dec 16, 2026 · 9:00 AM · Site trailer"
      }
     ],
     "empty": "None yet.",
     "title": "Site meetings shared with you"
    }
   ]
  },
  "Pay applications": {
   "ref": null,
   "tab": "Pay applications",
   "note": null,
   "intro": "The district holds back 5% of each payment as retainage until the work is done. The district checks each line against the schedule of values.",
   "tiles": [],
   "actions": [
    {
     "id": "new",
     "args": {
      "p_cc": "CC-100",
      "p_district": "demo"
     },
     "call": "contractor_send_pay_app",
     "done": "{say}",
     "intro": "Enter what you did this period on each line. Leave a line blank if there was nothing.",
     "label": "Send pay application 4",
     "style": "primary",
     "fields": [
      {
       "arg": "p_period_to",
       "kind": "date",
       "name": "p_period_to",
       "label": "Work through",
       "value": "2026-11-30",
       "required": true
      },
      {
       "as": "push",
       "arg": "p_lines",
       "key": "this_period",
       "help": "$1,050,000.00 of $2,100,000.00 billed so far",
       "item": {
        "sov_line": 1
       },
       "kind": "number",
       "name": "w1",
       "label": "1 General conditions : this period",
       "required": false
      },
      {
       "as": "push",
       "arg": "p_lines",
       "key": "stored",
       "help": null,
       "item": {
        "sov_line": 1
       },
       "kind": "number",
       "name": "s1",
       "label": "1 General conditions : stored on site",
       "required": false
      },
      {
       "as": "push",
       "arg": "p_lines",
       "key": "this_period",
       "help": "$4,000,000.00 of $4,500,000.00 billed so far",
       "item": {
        "sov_line": 3
       },
       "kind": "number",
       "name": "w3",
       "label": "3 Concrete : this period",
       "required": false
      },
      {
       "as": "push",
       "arg": "p_lines",
       "key": "stored",
       "help": null,
       "item": {
        "sov_line": 3
       },
       "kind": "number",
       "name": "s3",
       "label": "3 Concrete : stored on site",
       "required": false
      },
      {
       "as": "push",
       "arg": "p_lines",
       "key": "this_period",
       "help": "$2,700,000.00 of $3,800,000.00 billed so far",
       "item": {
        "sov_line": 4
       },
       "kind": "number",
       "name": "w4",
       "label": "4 Structural steel : this period",
       "required": false
      },
      {
       "as": "push",
       "arg": "p_lines",
       "key": "stored",
       "help": null,
       "item": {
        "sov_line": 4
       },
       "kind": "number",
       "name": "s4",
       "label": "4 Structural steel : stored on site",
       "required": false
      },
      {
       "as": "push",
       "arg": "p_lines",
       "key": "this_period",
       "help": "$400,000.00 of $2,400,000.00 billed so far",
       "item": {
        "sov_line": 5
       },
       "kind": "number",
       "name": "w5",
       "label": "5 Roofing : this period",
       "required": false
      },
      {
       "as": "push",
       "arg": "p_lines",
       "key": "stored",
       "help": null,
       "item": {
        "sov_line": 5
       },
       "kind": "number",
       "name": "s5",
       "label": "5 Roofing : stored on site",
       "required": false
      },
      {
       "as": "push",
       "arg": "p_lines",
       "key": "this_period",
       "help": "$900,000.00 of $7,600,000.00 billed so far",
       "item": {
        "sov_line": 6
       },
       "kind": "number",
       "name": "w6",
       "label": "6 Mechanical, electrical, plumbing : this period",
       "required": false
      },
      {
       "as": "push",
       "arg": "p_lines",
       "key": "stored",
       "help": null,
       "item": {
        "sov_line": 6
       },
       "kind": "number",
       "name": "s6",
       "label": "6 Mechanical, electrical, plumbing : stored on site",
       "required": false
      },
      {
       "as": "push",
       "arg": "p_lines",
       "key": "this_period",
       "help": "$0.00 of $3,000,000.00 billed so far",
       "item": {
        "sov_line": 7
       },
       "kind": "number",
       "name": "w7",
       "label": "7 Finishes : this period",
       "required": false
      },
      {
       "as": "push",
       "arg": "p_lines",
       "key": "stored",
       "help": null,
       "item": {
        "sov_line": 7
       },
       "kind": "number",
       "name": "s7",
       "label": "7 Finishes : stored on site",
       "required": false
      },
      {
       "as": "push",
       "arg": "p_lines",
       "key": "this_period",
       "help": "$0.00 of $1,400,000.00 billed so far",
       "item": {
        "sov_line": 8
       },
       "kind": "number",
       "name": "w8",
       "label": "8 Fee, bonds and insurance : this period",
       "required": false
      }
     ]
    }
   ],
   "allowed": true,
   "sections": [
    {
     "rows": [
      {
       "id": "PA-502",
       "facts": [
        [
         "Work to date",
         "$12,188,000.00"
        ],
        [
         "Retainage held",
         "$609,400.00"
        ],
        [
         "Sent",
         "Dec 17, 2026, 12:00 AM"
        ]
       ],
       "title": "Pay application 3",
       "value": "$3,800,000.00",
       "detail": "Progress · Through Dec 13, 2026",
       "status": "Approved, waiting to be paid"
      },
      {
       "id": "PA-501",
       "tone": "ok",
       "facts": [
        [
         "Work to date",
         "$7,938,000.00"
        ],
        [
         "Retainage held",
         "$409,400.00"
        ],
        [
         "Sent",
         "Nov 17, 2026, 12:00 AM"
        ]
       ],
       "title": "Pay application 2",
       "value": "$4,085,000.00",
       "detail": "Progress · Through Nov 13, 2026",
       "status": "Paid"
      },
      {
       "id": "PA-500",
       "tone": "ok",
       "facts": [
        [
         "Work to date",
         "$3,888,000.00"
        ],
        [
         "Retainage held",
         "$194,400.00"
        ],
        [
         "Sent",
         "Oct 18, 2026, 12:00 AM"
        ]
       ],
       "title": "Pay application 1",
       "value": "$3,693,600.00",
       "detail": "Progress · Through Oct 14, 2026",
       "status": "Paid"
      }
     ],
     "empty": "None yet.",
     "title": "Pay applications"
    }
   ]
  },
  "Questions": {
   "ref": null,
   "tab": "Questions",
   "tiles": [],
   "actions": [
    {
     "id": "new",
     "args": {
      "p_cc": "CC-100",
      "p_district": "demo"
     },
     "call": "contractor_ask",
     "done": "Sent.",
     "label": "Ask a question",
     "style": "primary",
     "fields": [
      {
       "arg": "p_subject",
       "kind": "text",
       "name": "p_subject",
       "label": "Subject",
       "required": true
      },
      {
       "arg": "p_question",
       "kind": "long",
       "name": "p_question",
       "label": "Question",
       "required": true
      },
      {
       "as": "bool",
       "arg": "p_cost",
       "kind": "yesno",
       "name": "p_cost",
       "label": "Could it change the cost?",
       "value": "No",
       "required": false
      },
      {
       "as": "bool",
       "arg": "p_schedule",
       "kind": "yesno",
       "name": "p_schedule",
       "label": "Could it change the schedule?",
       "value": "No",
       "required": false
      }
     ]
    }
   ],
   "allowed": true,
   "sections": [
    {
     "rows": [
      {
       "id": "RFI-105",
       "body": "Which way does the vestibule door swing?\nSheet A-101, Issued for construction",
       "tone": "warn",
       "facts": [
        [
         "Due",
         "Dec 30, 2026"
        ]
       ],
       "title": "Which way does the vestibule door swing?",
       "detail": "RFI-105 · Asked Dec 23, 2026",
       "status": "With the architect",
       "actions": [
        {
         "id": "file",
         "args": {
          "p_cc": "CC-100",
          "p_ref": "RFI-105",
          "p_about": "question",
          "p_district": "demo"
         },
         "call": "contractor_add_file",
         "done": "Added.",
         "kind": "attach",
         "label": "Add a photo or file",
         "fields": [
          {
           "arg": "p_caption",
           "kind": "text",
           "name": "p_caption",
           "label": "What it shows",
           "required": false
          }
         ]
        }
       ]
      },
      {
       "id": "RFI-104",
       "body": "Mechanical drawings show 14 in. curbs; roofing details show 18 in. Which governs?",
       "tone": "warn",
       "facts": [
        [
         "Due",
         "Dec 29, 2026"
        ]
       ],
       "title": "Rooftop unit curb heights",
       "detail": "RFI-104 · Asked Dec 13, 2026",
       "status": "With the architect",
       "actions": [
        {
         "id": "file",
         "args": {
          "p_cc": "CC-100",
          "p_ref": "RFI-104",
          "p_about": "question",
          "p_district": "demo"
         },
         "call": "contractor_add_file",
         "done": "Added.",
         "kind": "attach",
         "label": "Add a photo or file",
         "fields": [
          {
           "arg": "p_caption",
           "kind": "text",
           "name": "p_caption",
           "label": "What it shows",
           "required": false
          }
         ]
        }
       ]
      },
      {
       "id": "RFI-103",
       "body": "Confirm access control hardware set for the added vestibule doors.",
       "tone": "warn",
       "facts": [
        [
         "Due",
         "Dec 27, 2026"
        ]
       ],
       "title": "Door hardware at secure vestibule",
       "detail": "RFI-103 · Asked Dec 9, 2026",
       "status": "With the district",
       "actions": [
        {
         "id": "file",
         "args": {
          "p_cc": "CC-100",
          "p_ref": "RFI-103",
          "p_about": "question",
          "p_district": "demo"
         },
         "call": "contractor_add_file",
         "done": "Added.",
         "kind": "attach",
         "label": "Add a photo or file",
         "fields": [
          {
           "arg": "p_caption",
           "kind": "text",
           "name": "p_caption",
           "label": "What it shows",
           "required": false
          }
         ]
        }
       ]
      },
      {
       "id": "RFI-102",
       "body": "Detail for LVT to sealed concrete transition at classroom doors?",
       "tone": "warn",
       "facts": [
        [
         "Due",
         "Dec 17, 2026"
        ]
       ],
       "title": "Corridor flooring transition",
       "detail": "RFI-102 · Asked Dec 5, 2026",
       "status": "With the architect",
       "actions": [
        {
         "id": "file",
         "args": {
          "p_cc": "CC-100",
          "p_ref": "RFI-102",
          "p_about": "question",
          "p_district": "demo"
         },
         "call": "contractor_add_file",
         "done": "Added.",
         "kind": "attach",
         "label": "Add a photo or file",
         "fields": [
          {
           "arg": "p_caption",
           "kind": "text",
           "name": "p_caption",
           "label": "What it shows",
           "required": false
          }
         ]
        }
       ]
      },
      {
       "id": "RFI-101",
       "body": "New 18 in. storm line crosses the 8 in. water main at 3 ft cover. Lower storm or relocate water?",
       "tone": "ok",
       "facts": [
        [
         "Answer",
         "Lower storm line per revised C-401; see change order."
        ],
        [
         "Due",
         "Dec 11, 2026"
        ]
       ],
       "title": "Storm drain conflict with existing water line",
       "detail": "RFI-101 · Asked Dec 1, 2026",
       "status": "Answered"
      },
      {
       "id": "RFI-100",
       "body": "Geotech report shows clay at 6 ft. Confirm footing depth at C-4 through C-7.",
       "tone": "ok",
       "facts": [
        [
         "Answer",
         "Extend footings to 8 ft per S-201 rev 2."
        ],
        [
         "Due",
         "Dec 3, 2026"
        ]
       ],
       "title": "Footing depth at grid C-4",
       "detail": "RFI-100 · Asked Nov 27, 2026",
       "status": "Closed"
      }
     ],
     "empty": "None yet.",
     "title": "Questions"
    }
   ]
  },
  "Submittals": {
   "ref": null,
   "tab": "Submittals",
   "tiles": [],
   "actions": [
    {
     "id": "new",
     "args": {
      "p_cc": "CC-100",
      "p_district": "demo"
     },
     "call": "contractor_send_submittal",
     "done": "Sent. Open it to add the file.",
     "label": "Send a submittal",
     "style": "primary",
     "fields": [
      {
       "arg": "p_title",
       "kind": "text",
       "name": "p_title",
       "label": "Title",
       "required": true
      },
      {
       "arg": "p_spec",
       "kind": "text",
       "name": "p_spec",
       "label": "Specification section",
       "required": true
      },
      {
       "arg": "p_note",
       "kind": "long",
       "name": "p_note",
       "label": "Note",
       "required": false
      }
     ]
    }
   ],
   "allowed": true,
   "sections": [
    {
     "rows": [
      {
       "id": "SUB-102",
       "tone": "bad",
       "facts": [
        [
         "Reviewer's note",
         "Submit 20-year NDL warranty, not 15."
        ]
       ],
       "title": "TPO roofing system and warranty",
       "detail": "SUB-102 · 07 54 00",
       "status": "Revise and resubmit",
       "actions": [
        {
         "id": "again",
         "args": {
          "p_cc": "CC-100",
          "p_id": "SUB-102",
          "p_district": "demo"
         },
         "call": "contractor_send_submittal",
         "done": "Sent.",
         "label": "Send it again",
         "style": "primary",
         "fields": [
          {
           "arg": "p_note",
           "kind": "long",
           "name": "p_note",
           "label": "What changed",
           "required": true
          }
         ]
        },
        {
         "id": "file",
         "args": {
          "p_cc": "CC-100",
          "p_ref": "SUB-102",
          "p_about": "submittal",
          "p_district": "demo"
         },
         "call": "contractor_add_file",
         "done": "Added.",
         "kind": "attach",
         "label": "Add a file",
         "fields": [
          {
           "arg": "p_caption",
           "kind": "text",
           "name": "p_caption",
           "label": "What it is",
           "required": false
          }
         ]
        }
       ]
      },
      {
       "id": "SUB-100",
       "tone": "ok",
       "facts": [],
       "title": "Cast-in-place concrete mix designs",
       "detail": "SUB-100 · 03 30 00",
       "status": "Approved",
       "actions": []
      },
      {
       "id": "SUB-101",
       "tone": "ok",
       "facts": [
        [
         "Reviewer's note",
         "Revise connection at grid D-2 as marked."
        ]
       ],
       "title": "Structural steel shop drawings",
       "detail": "SUB-101 · 05 12 00",
       "status": "Approved as noted",
       "actions": []
      },
      {
       "id": "SUB-103",
       "tone": "warn",
       "facts": [],
       "title": "Door hardware schedule",
       "detail": "SUB-103 · 08 71 00",
       "status": "Being reviewed",
       "actions": [
        {
         "id": "file",
         "args": {
          "p_cc": "CC-100",
          "p_ref": "SUB-103",
          "p_about": "submittal",
          "p_district": "demo"
         },
         "call": "contractor_add_file",
         "done": "Added.",
         "kind": "attach",
         "label": "Add a file",
         "fields": [
          {
           "arg": "p_caption",
           "kind": "text",
           "name": "p_caption",
           "label": "What it is",
           "required": false
          }
         ]
        }
       ]
      },
      {
       "id": "SUB-104",
       "tone": "warn",
       "facts": [],
       "title": "Packaged rooftop units",
       "detail": "SUB-104 · 23 74 00",
       "status": "Being reviewed",
       "actions": [
        {
         "id": "file",
         "args": {
          "p_cc": "CC-100",
          "p_ref": "SUB-104",
          "p_about": "submittal",
          "p_district": "demo"
         },
         "call": "contractor_add_file",
         "done": "Added.",
         "kind": "attach",
         "label": "Add a file",
         "fields": [
          {
           "arg": "p_caption",
           "kind": "text",
           "name": "p_caption",
           "label": "What it is",
           "required": false
          }
         ]
        }
       ]
      },
      {
       "id": "SUB-105",
       "tone": "ok",
       "facts": [],
       "title": "Luxury vinyl tile",
       "detail": "SUB-105 · 09 65 19",
       "status": "Approved",
       "actions": []
      }
     ],
     "empty": "None yet.",
     "title": "Submittals"
    }
   ]
  },
  "Daily reports": {
   "ref": null,
   "tab": "Daily reports",
   "intro": "One report a day for your firm. Once you sign it, it never changes.",
   "tiles": [],
   "actions": [
    {
     "id": "new",
     "args": {
      "p_cc": "CC-100",
      "p_fields": {
       "is_new": "true"
      },
      "p_district": "demo"
     },
     "call": "contractor_save_report",
     "done": "Saved. Sign it when it is finished.",
     "label": "Write a report",
     "style": "primary",
     "fields": [
      {
       "arg": "p_day",
       "kind": "date",
       "name": "p_day",
       "label": "Day",
       "value": "2026-12-24",
       "required": true
      },
      {
       "arg": "p_fields.weather",
       "kind": "text",
       "name": "weather",
       "label": "Weather",
       "required": false
      },
      {
       "arg": "p_fields.high",
       "kind": "number",
       "name": "high",
       "label": "High, degrees",
       "required": false
      },
      {
       "arg": "p_fields.low",
       "kind": "number",
       "name": "low",
       "label": "Low, degrees",
       "required": false
      },
      {
       "arg": "p_fields.work",
       "kind": "long",
       "name": "work",
       "label": "Work done",
       "required": true
      },
      {
       "arg": "p_fields.crews",
       "help": "One a line: trade, people, hours. For example: Concrete, 12, 96",
       "kind": "long",
       "name": "crews",
       "label": "Crews",
       "required": false
      },
      {
       "arg": "p_fields.equipment",
       "help": "One a line: what, how many. For example: Crane, 1",
       "kind": "long",
       "name": "equipment",
       "label": "Equipment",
       "required": false
      },
      {
       "arg": "p_fields.deliveries",
       "help": "One a line: what, how many.",
       "kind": "long",
       "name": "deliveries",
       "label": "Deliveries",
       "required": false
      },
      {
       "arg": "p_fields.delays",
       "kind": "long",
       "name": "delays",
       "label": "Delays",
       "required": false
      },
      {
       "arg": "p_fields.delay_hours",
       "kind": "number",
       "name": "delay_hours",
       "label": "Hours lost",
       "required": false
      },
      {
       "arg": "p_fields.safety",
       "help": "Anything unsafe, or a near miss.",
       "kind": "long",
       "name": "safety",
       "label": "Safety",
       "required": false
      },
      {
       "arg": "p_fields.visitors",
       "kind": "text",
       "name": "visitors",
       "label": "Visitors",
       "required": false
      }
     ]
    }
   ],
   "allowed": true,
   "sections": [
    {
     "rows": [
      {
       "id": "DR-108",
       "body": "Poured the ramp at the bus loop. Primed the east classrooms.",
       "tone": "warn",
       "facts": [
        [
         "High and low",
         "68 and 46 degrees"
        ],
        [
         "Delays",
         "Rain kept the crew off the bus loop until noon."
        ],
        [
         "Hours lost",
         "3"
        ],
        [
         "Written by",
         "Demo Construction Director"
        ]
       ],
       "lines": [
        {
         "title": "Drywall",
         "value": "11 people, 88 hours",
         "detail": "Crew"
        },
        {
         "title": "Electrical",
         "value": "6 people, 48 hours",
         "detail": "Crew"
        },
        {
         "title": "Carpentry",
         "value": "4 people, 32 hours",
         "detail": "Crew"
        },
        {
         "title": "Plumbing",
         "value": "3 people, 24 hours",
         "detail": "Crew"
        },
        {
         "title": "Scissor lift",
         "value": "3",
         "detail": "Equipment"
        },
        {
         "title": "Forklift",
         "value": "1",
         "detail": "Equipment"
        }
       ],
       "title": "Dec 22, 2026",
       "detail": "Gulf Coast Builders (demo) · 24 people · Rain in the morning",
       "status": "Not signed yet",
       "actions": []
      },
      {
       "id": "DR-107",
       "body": "Ran conduit above the ceiling grid in the library. Taped drywall in rooms 104 to 108.",
       "tone": "ok",
       "facts": [
        [
         "High and low",
         "61 and 41 degrees"
        ],
        [
         "Written by",
         "Demo Construction Director"
        ],
        [
         "Signed",
         "Demo Construction Director, Dec 23, 2026, 4:17 PM"
        ]
       ],
       "lines": [
        {
         "title": "Drywall",
         "value": "10 people, 80 hours",
         "detail": "Crew"
        },
        {
         "title": "Electrical",
         "value": "6 people, 48 hours",
         "detail": "Crew"
        },
        {
         "title": "Carpentry",
         "value": "4 people, 32 hours",
         "detail": "Crew"
        },
        {
         "title": "Plumbing",
         "value": "3 people, 24 hours",
         "detail": "Crew"
        },
        {
         "title": "Scissor lift",
         "value": "3",
         "detail": "Equipment"
        },
        {
         "title": "Forklift",
         "value": "1",
         "detail": "Equipment"
        },
        {
         "title": "Ceiling grid",
         "value": "40",
         "detail": "Delivery"
        }
       ],
       "title": "Dec 21, 2026",
       "detail": "Gulf Coast Builders (demo) · 23 people · Cloudy",
       "status": "Signed",
       "actions": []
      },
      {
       "id": "DR-106",
       "body": "Hung drywall in the east classrooms. Set door frames in the main corridor.",
       "tone": "ok",
       "facts": [
        [
         "High and low",
         "69 and 45 degrees"
        ],
        [
         "Written by",
         "Demo Construction Director"
        ],
        [
         "Signed",
         "Demo Construction Director, Dec 23, 2026, 4:17 PM"
        ]
       ],
       "lines": [
        {
         "title": "Drywall",
         "value": "12 people, 96 hours",
         "detail": "Crew"
        },
        {
         "title": "Electrical",
         "value": "6 people, 48 hours",
         "detail": "Crew"
        },
        {
         "title": "Carpentry",
         "value": "4 people, 32 hours",
         "detail": "Crew"
        },
        {
         "title": "Plumbing",
         "value": "3 people, 24 hours",
         "detail": "Crew"
        },
        {
         "title": "Scissor lift",
         "value": "3",
         "detail": "Equipment"
        },
        {
         "title": "Forklift",
         "value": "1",
         "detail": "Equipment"
        }
       ],
       "title": "Dec 18, 2026",
       "detail": "Gulf Coast Builders (demo) · 25 people · Clear",
       "status": "Signed",
       "actions": []
      },
      {
       "id": "DR-105",
       "body": "Set the rooftop unit curbs. Started ceiling grid in rooms 101 to 103.",
       "tone": "ok",
       "facts": [
        [
         "High and low",
         "62 and 49 degrees"
        ],
        [
         "Written by",
         "Demo Construction Director"
        ],
        [
         "Signed",
         "Demo Construction Director, Dec 23, 2026, 4:17 PM"
        ]
       ],
       "lines": [
        {
         "title": "Drywall",
         "value": "11 people, 88 hours",
         "detail": "Crew"
        },
        {
         "title": "Electrical",
         "value": "6 people, 48 hours",
         "detail": "Crew"
        },
        {
         "title": "Carpentry",
         "value": "4 people, 32 hours",
         "detail": "Crew"
        },
        {
         "title": "Plumbing",
         "value": "3 people, 24 hours",
         "detail": "Crew"
        },
        {
         "title": "Scissor lift",
         "value": "3",
         "detail": "Equipment"
        },
        {
         "title": "Forklift",
         "value": "1",
         "detail": "Equipment"
        }
       ],
       "title": "Dec 17, 2026",
       "detail": "Gulf Coast Builders (demo) · 24 people · Clear and cold",
       "status": "Signed",
       "actions": []
      },
      {
       "id": "DR-104",
       "body": "Poured the ramp at the bus loop. Primed the east classrooms.",
       "tone": "warn",
       "facts": [
        [
         "High and low",
         "70 and 44 degrees"
        ],
        [
         "Delays",
         "Rain kept the crew off the bus loop until noon."
        ],
        [
         "Hours lost",
         "3"
        ],
        [
         "Visitors",
         "City inspector"
        ],
        [
         "Written by",
         "Demo Construction Director"
        ],
        [
         "Signed",
         "Demo Construction Director, Dec 23, 2026, 4:17 PM"
        ]
       ],
       "lines": [
        {
         "title": "Drywall",
         "value": "10 people, 80 hours",
         "detail": "Crew"
        },
        {
         "title": "Electrical",
         "value": "6 people, 48 hours",
         "detail": "Crew"
        },
        {
         "title": "Carpentry",
         "value": "4 people, 32 hours",
         "detail": "Crew"
        },
        {
         "title": "Plumbing",
         "value": "3 people, 24 hours",
         "detail": "Crew"
        },
        {
         "title": "Scissor lift",
         "value": "3",
         "detail": "Equipment"
        },
        {
         "title": "Forklift",
         "value": "1",
         "detail": "Equipment"
        },
        {
         "title": "Ceiling grid",
         "value": "40",
         "detail": "Delivery"
        }
       ],
       "title": "Dec 16, 2026",
       "detail": "Gulf Coast Builders (demo) · 23 people · Rain in the morning",
       "status": "3 hours lost",
       "actions": []
      },
      {
       "id": "DR-103",
       "body": "Ran conduit above the ceiling grid in the library. Taped drywall in rooms 104 to 108.",
       "tone": "ok",
       "facts": [
        [
         "High and low",
         "63 and 48 degrees"
        ],
        [
         "Written by",
         "Demo Construction Director"
        ],
        [
         "Signed",
         "Demo Construction Director, Dec 23, 2026, 4:17 PM"
        ]
       ],
       "lines": [
        {
         "title": "Drywall",
         "value": "12 people, 96 hours",
         "detail": "Crew"
        },
        {
         "title": "Electrical",
         "value": "6 people, 48 hours",
         "detail": "Crew"
        },
        {
         "title": "Carpentry",
         "value": "4 people, 32 hours",
         "detail": "Crew"
        },
        {
         "title": "Plumbing",
         "value": "3 people, 24 hours",
         "detail": "Crew"
        },
        {
         "title": "Scissor lift",
         "value": "3",
         "detail": "Equipment"
        },
        {
         "title": "Forklift",
         "value": "1",
         "detail": "Equipment"
        }
       ],
       "title": "Dec 15, 2026",
       "detail": "Gulf Coast Builders (demo) · 25 people · Cloudy",
       "status": "Signed",
       "actions": []
      },
      {
       "id": "DR-102",
       "body": "Set the rooftop unit curbs. Started ceiling grid in rooms 101 to 103.",
       "tone": "ok",
       "facts": [
        [
         "High and low",
         "64 and 47 degrees"
        ],
        [
         "Written by",
         "Demo Construction Director"
        ],
        [
         "Signed",
         "Demo Construction Director, Dec 23, 2026, 4:17 PM"
        ]
       ],
       "lines": [
        {
         "title": "Drywall",
         "value": "10 people, 80 hours",
         "detail": "Crew"
        },
        {
         "title": "Electrical",
         "value": "6 people, 48 hours",
         "detail": "Crew"
        },
        {
         "title": "Carpentry",
         "value": "4 people, 32 hours",
         "detail": "Crew"
        },
        {
         "title": "Plumbing",
         "value": "3 people, 24 hours",
         "detail": "Crew"
        },
        {
         "title": "Scissor lift",
         "value": "3",
         "detail": "Equipment"
        },
        {
         "title": "Forklift",
         "value": "1",
         "detail": "Equipment"
        },
        {
         "title": "Ceiling grid",
         "value": "40",
         "detail": "Delivery"
        }
       ],
       "title": "Dec 11, 2026",
       "detail": "Gulf Coast Builders (demo) · 23 people · Clear and cold",
       "status": "Signed",
       "actions": []
      },
      {
       "id": "DR-101",
       "body": "Poured the ramp at the bus loop. Primed the east classrooms.",
       "tone": "warn",
       "facts": [
        [
         "High and low",
         "72 and 42 degrees"
        ],
        [
         "Delays",
         "Rain kept the crew off the bus loop until noon."
        ],
        [
         "Hours lost",
         "3"
        ],
        [
         "Written by",
         "Demo Construction Director"
        ],
        [
         "Signed",
         "Demo Construction Director, Dec 23, 2026, 4:17 PM"
        ]
       ],
       "lines": [
        {
         "title": "Drywall",
         "value": "12 people, 96 hours",
         "detail": "Crew"
        },
        {
         "title": "Electrical",
         "value": "6 people, 48 hours",
         "detail": "Crew"
        },
        {
         "title": "Carpentry",
         "value": "4 people, 32 hours",
         "detail": "Crew"
        },
        {
         "title": "Plumbing",
         "value": "3 people, 24 hours",
         "detail": "Crew"
        },
        {
         "title": "Scissor lift",
         "value": "3",
         "detail": "Equipment"
        },
        {
         "title": "Forklift",
         "value": "1",
         "detail": "Equipment"
        }
       ],
       "title": "Dec 10, 2026",
       "detail": "Gulf Coast Builders (demo) · 25 people · Rain in the morning",
       "status": "3 hours lost",
       "actions": []
      },
      {
       "id": "DR-100",
       "body": "Ran conduit above the ceiling grid in the library. Taped drywall in rooms 104 to 108.",
       "tone": "ok",
       "facts": [
        [
         "High and low",
         "65 and 46 degrees"
        ],
        [
         "Visitors",
         "City inspector"
        ],
        [
         "Written by",
         "Demo Construction Director"
        ],
        [
         "Signed",
         "Demo Construction Director, Dec 23, 2026, 4:17 PM"
        ]
       ],
       "lines": [
        {
         "title": "Drywall",
         "value": "11 people, 88 hours",
         "detail": "Crew"
        },
        {
         "title": "Electrical",
         "value": "6 people, 48 hours",
         "detail": "Crew"
        },
        {
         "title": "Carpentry",
         "value": "4 people, 32 hours",
         "detail": "Crew"
        },
        {
         "title": "Plumbing",
         "value": "3 people, 24 hours",
         "detail": "Crew"
        },
        {
         "title": "Scissor lift",
         "value": "3",
         "detail": "Equipment"
        },
        {
         "title": "Forklift",
         "value": "1",
         "detail": "Equipment"
        }
       ],
       "title": "Dec 9, 2026",
       "detail": "Gulf Coast Builders (demo) · 24 people · Cloudy",
       "status": "Signed",
       "actions": []
      }
     ],
     "empty": "None yet.",
     "title": "Your firm's reports"
    }
   ]
  },
  "Site items": {
   "ref": null,
   "tab": "Site items",
   "intro": "What the district found that is yours to fix. Say what was done, add a photo, and the district checks it.",
   "tiles": [],
   "actions": [],
   "allowed": true,
   "sections": [
    {
     "rows": [
      {
       "id": "FI-102",
       "tone": "bad",
       "facts": [
        [
         "Safety",
         "Yes"
        ],
        [
         "Found by",
         "Demo Construction Director, Dec 17, 2026"
        ]
       ],
       "title": "Extension cord across the open corridor",
       "detail": "Issue · East corridor by the library · Gulf Coast Builders (demo)",
       "status": "Late, due Dec 23, 2026",
       "actions": [
        {
         "id": "fix",
         "args": {
          "p_cc": "CC-100",
          "p_id": "FI-102",
          "p_district": "demo"
         },
         "call": "contractor_fix_item",
         "done": "Marked. The district checks it.",
         "label": "It is fixed",
         "style": "primary",
         "fields": [
          {
           "arg": "p_note",
           "kind": "long",
           "name": "p_note",
           "label": "What was done",
           "required": true
          }
         ]
        },
        {
         "id": "photo",
         "args": {
          "p_cc": "CC-100",
          "p_ref": "FI-102",
          "p_about": "item",
          "p_district": "demo"
         },
         "call": "contractor_add_file",
         "done": "Added.",
         "kind": "attach",
         "label": "Add a photo",
         "fields": [
          {
           "arg": "p_caption",
           "kind": "text",
           "name": "p_caption",
           "label": "What it shows",
           "required": false
          }
         ]
        }
       ]
      },
      {
       "id": "FI-101",
       "tone": "bad",
       "facts": [
        [
         "Found by",
         "Demo Construction Director, Dec 17, 2026"
        ]
       ],
       "title": "Door does not latch",
       "detail": "Punch item · Room 106 · Gulf Coast Builders (demo)",
       "status": "Late, due Dec 21, 2026",
       "actions": [
        {
         "id": "fix",
         "args": {
          "p_cc": "CC-100",
          "p_id": "FI-101",
          "p_district": "demo"
         },
         "call": "contractor_fix_item",
         "done": "Marked. The district checks it.",
         "label": "It is fixed",
         "style": "primary",
         "fields": [
          {
           "arg": "p_note",
           "kind": "long",
           "name": "p_note",
           "label": "What was done",
           "required": true
          }
         ]
        },
        {
         "id": "photo",
         "args": {
          "p_cc": "CC-100",
          "p_ref": "FI-101",
          "p_about": "item",
          "p_district": "demo"
         },
         "call": "contractor_add_file",
         "done": "Added.",
         "kind": "attach",
         "label": "Add a photo",
         "fields": [
          {
           "arg": "p_caption",
           "kind": "text",
           "name": "p_caption",
           "label": "What it shows",
           "required": false
          }
         ]
        }
       ]
      },
      {
       "id": "FI-108",
       "facts": [
        [
         "Found by",
         "Demo Construction Director, Dec 17, 2026"
        ]
       ],
       "title": "Handrail bracket is loose",
       "detail": "Issue · Bus loop ramp · Gulf Coast Builders (demo)",
       "status": "Due Dec 28, 2026",
       "actions": [
        {
         "id": "fix",
         "args": {
          "p_cc": "CC-100",
          "p_id": "FI-108",
          "p_district": "demo"
         },
         "call": "contractor_fix_item",
         "done": "Marked. The district checks it.",
         "label": "It is fixed",
         "style": "primary",
         "fields": [
          {
           "arg": "p_note",
           "kind": "long",
           "name": "p_note",
           "label": "What was done",
           "required": true
          }
         ]
        },
        {
         "id": "photo",
         "args": {
          "p_cc": "CC-100",
          "p_ref": "FI-108",
          "p_about": "item",
          "p_district": "demo"
         },
         "call": "contractor_add_file",
         "done": "Added.",
         "kind": "attach",
         "label": "Add a photo",
         "fields": [
          {
           "arg": "p_caption",
           "kind": "text",
           "name": "p_caption",
           "label": "What it shows",
           "required": false
          }
         ]
        }
       ]
      },
      {
       "id": "FI-100",
       "facts": [
        [
         "Found by",
         "Demo Construction Director, Dec 17, 2026"
        ]
       ],
       "title": "Paint is thin above the chalk rail",
       "detail": "Punch item · Room 104, north wall · Gulf Coast Builders (demo)",
       "status": "Due Dec 29, 2026",
       "actions": [
        {
         "id": "fix",
         "args": {
          "p_cc": "CC-100",
          "p_id": "FI-100",
          "p_district": "demo"
         },
         "call": "contractor_fix_item",
         "done": "Marked. The district checks it.",
         "label": "It is fixed",
         "style": "primary",
         "fields": [
          {
           "arg": "p_note",
           "kind": "long",
           "name": "p_note",
           "label": "What was done",
           "required": true
          }
         ]
        },
        {
         "id": "photo",
         "args": {
          "p_cc": "CC-100",
          "p_ref": "FI-100",
          "p_about": "item",
          "p_district": "demo"
         },
         "call": "contractor_add_file",
         "done": "Added.",
         "kind": "attach",
         "label": "Add a photo",
         "fields": [
          {
           "arg": "p_caption",
           "kind": "text",
           "name": "p_caption",
           "label": "What it shows",
           "required": false
          }
         ]
        }
       ]
      },
      {
       "id": "FI-109",
       "facts": [
        [
         "Found by",
         "Demo Construction Director, Dec 23, 2026"
        ]
       ],
       "title": "Patch the wall at the old thermostat",
       "detail": "Punch item · Sheet A-101, Issued for construction · Gulf Coast Builders (demo)",
       "status": "Due Dec 30, 2026",
       "actions": [
        {
         "id": "fix",
         "args": {
          "p_cc": "CC-100",
          "p_id": "FI-109",
          "p_district": "demo"
         },
         "call": "contractor_fix_item",
         "done": "Marked. The district checks it.",
         "label": "It is fixed",
         "style": "primary",
         "fields": [
          {
           "arg": "p_note",
           "kind": "long",
           "name": "p_note",
           "label": "What was done",
           "required": true
          }
         ]
        },
        {
         "id": "photo",
         "args": {
          "p_cc": "CC-100",
          "p_ref": "FI-109",
          "p_about": "item",
          "p_district": "demo"
         },
         "call": "contractor_add_file",
         "done": "Added.",
         "kind": "attach",
         "label": "Add a photo",
         "fields": [
          {
           "arg": "p_caption",
           "kind": "text",
           "name": "p_caption",
           "label": "What it shows",
           "required": false
          }
         ]
        }
       ]
      },
      {
       "id": "FI-107",
       "facts": [
        [
         "Found by",
         "Demo Construction Director, Dec 17, 2026"
        ]
       ],
       "title": "Threshold sits high at the door",
       "detail": "Punch item · Main entry · Gulf Coast Builders (demo)",
       "status": "Due Jan 1, 2027",
       "actions": [
        {
         "id": "fix",
         "args": {
          "p_cc": "CC-100",
          "p_id": "FI-107",
          "p_district": "demo"
         },
         "call": "contractor_fix_item",
         "done": "Marked. The district checks it.",
         "label": "It is fixed",
         "style": "primary",
         "fields": [
          {
           "arg": "p_note",
           "kind": "long",
           "name": "p_note",
           "label": "What was done",
           "required": true
          }
         ]
        },
        {
         "id": "photo",
         "args": {
          "p_cc": "CC-100",
          "p_ref": "FI-107",
          "p_about": "item",
          "p_district": "demo"
         },
         "call": "contractor_add_file",
         "done": "Added.",
         "kind": "attach",
         "label": "Add a photo",
         "fields": [
          {
           "arg": "p_caption",
           "kind": "text",
           "name": "p_caption",
           "label": "What it shows",
           "required": false
          }
         ]
        }
       ]
      }
     ],
     "empty": "Nothing is open.",
     "title": "Open"
    },
    {
     "rows": [
      {
       "id": "FI-103",
       "tone": "warn",
       "facts": [
        [
         "Latest note",
         "Done and cleaned up."
        ],
        [
         "Found by",
         "Demo Construction Director, Dec 17, 2026"
        ],
        [
         "Fixed by",
         "Demo Project Manager, Dec 23, 2026"
        ]
       ],
       "title": "Ceiling tile is chipped",
       "detail": "Punch item · Room 102 · Gulf Coast Builders (demo)",
       "status": "Fixed, needs a check",
       "actions": []
      },
      {
       "id": "FI-104",
       "tone": "warn",
       "facts": [
        [
         "Latest note",
         "Done and cleaned up."
        ],
        [
         "Found by",
         "Demo Construction Director, Dec 17, 2026"
        ],
        [
         "Fixed by",
         "Demo Project Manager, Dec 23, 2026"
        ]
       ],
       "title": "Outlet cover is missing",
       "detail": "Punch item · Room 108, by the sink · Gulf Coast Builders (demo)",
       "status": "Fixed, needs a check",
       "actions": []
      },
      {
       "id": "FI-105",
       "tone": "ok",
       "facts": [
        [
         "Safety",
         "Yes"
        ],
        [
         "Latest note",
         "Done and cleaned up."
        ],
        [
         "Found by",
         "Demo Construction Director, Dec 17, 2026"
        ],
        [
         "Fixed by",
         "Demo Project Manager, Dec 23, 2026"
        ],
        [
         "Closed by",
         "Demo Construction Director, Dec 21, 2026"
        ]
       ],
       "title": "Material is stacked in front of the fire extinguisher",
       "detail": "Observation · East corridor · Gulf Coast Builders (demo)",
       "status": "Closed",
       "actions": []
      },
      {
       "id": "FI-106",
       "tone": "ok",
       "facts": [
        [
         "Latest note",
         "Done and cleaned up."
        ],
        [
         "Found by",
         "Demo Construction Director, Dec 17, 2026"
        ],
        [
         "Fixed by",
         "Demo Project Manager, Dec 23, 2026"
        ],
        [
         "Closed by",
         "Demo Construction Director, Dec 21, 2026"
        ]
       ],
       "title": "Caulk is missing at the window",
       "detail": "Punch item · Room 101 · Gulf Coast Builders (demo)",
       "status": "Closed",
       "actions": []
      }
     ],
     "empty": "Nothing here.",
     "title": "Waiting for the district, and closed"
    }
   ]
  },
  "Drawings": {
   "ref": null,
   "tab": "Drawings",
   "intro": "The newest issue of every sheet the district shares. Open one to read it or to pin a question to a place on it.",
   "tiles": [],
   "actions": [],
   "allowed": true,
   "sections": [
    {
     "rows": [
      {
       "id": "c762c722-72a7-44e1-88fd-f018483eeda7",
       "open": {
        "ref": "sheet:c762c722-72a7-44e1-88fd-f018483eeda7"
       },
       "title": "C-100 Site and paving plan",
       "detail": "Civil · Issued for construction, Aug 25, 2026"
      },
      {
       "id": "7c0c2175-4f01-49ab-9021-7c50684695a2",
       "open": {
        "ref": "sheet:7c0c2175-4f01-49ab-9021-7c50684695a2"
       },
       "title": "A-101 First floor plan, east wing",
       "detail": "Architectural · Addendum 2, Dec 3, 2026"
      },
      {
       "id": "c918b646-5e87-44df-9ad3-89788920e2d6",
       "open": {
        "ref": "sheet:c918b646-5e87-44df-9ad3-89788920e2d6"
       },
       "title": "E-101 First floor power plan",
       "detail": "Electrical · Issued for construction, Aug 25, 2026"
      }
     ],
     "empty": "No sheets are shared yet.",
     "title": "Sheets"
    }
   ]
  },
  "Subcontractors": {
   "ref": null,
   "tab": "Subcontractors",
   "intro": "What your firm paid each subcontractor, by month.",
   "tiles": [
    {
     "label": "Paid to subcontractors",
     "value": "$9.67 million"
    },
    {
     "label": "To certified small businesses",
     "value": "$5.96 million",
     "detail": "51.4% of what you billed"
    },
    {
     "label": "Goal in your contract",
     "value": "30%"
    }
   ],
   "actions": [
    {
     "id": "new",
     "args": {
      "p_cc": "CC-100",
      "p_district": "demo"
     },
     "call": "contractor_save_sub_payment",
     "done": "Saved.",
     "label": "Report a payment",
     "style": "primary",
     "fields": [
      {
       "arg": "p_month",
       "help": "Any day in the month.",
       "kind": "date",
       "name": "p_month",
       "label": "Month",
       "value": "2026-11-01",
       "required": true
      },
      {
       "arg": "p_firm",
       "kind": "text",
       "name": "p_firm",
       "label": "Subcontractor",
       "required": true
      },
      {
       "as": "number",
       "arg": "p_amount",
       "kind": "number",
       "name": "p_amount",
       "label": "Paid that month",
       "required": true
      },
      {
       "arg": "p_work",
       "kind": "text",
       "name": "p_work",
       "label": "Work",
       "required": false
      },
      {
       "as": "bool",
       "arg": "p_small",
       "kind": "yesno",
       "name": "p_small",
       "label": "Certified small business?",
       "value": "No",
       "required": false
      },
      {
       "arg": "p_certificate",
       "kind": "text",
       "name": "p_certificate",
       "when": {
        "is": "Yes",
        "field": "p_small"
       },
       "label": "Who certified it, and the number",
       "required": false
      }
     ]
    }
   ],
   "allowed": true,
   "sections": [
    {
     "rows": [
      {
       "id": "4c1e0761-078b-4543-92d9-9f4e8d73ad25",
       "tone": "ok",
       "title": "Bayou Electric (demo)",
       "value": "$608,000.00",
       "detail": "November 2026 · Electrical",
       "status": "Certified small business"
      },
      {
       "id": "bd8f6e9b-22d7-40c3-a96c-58c4b05b5904",
       "title": "Coastal Mechanical (demo)",
       "value": "$1,121,000.00",
       "detail": "November 2026 · Heating and cooling"
      },
      {
       "id": "bf42ef84-7b51-4ae3-a048-ec3192649ac8",
       "tone": "ok",
       "title": "Lone Pine Drywall (demo)",
       "value": "$675,000.00",
       "detail": "November 2026 · Drywall and ceilings",
       "status": "Certified small business"
      },
      {
       "id": "4f2ad358-2d98-45d4-bf20-ec3faaecf4c6",
       "tone": "ok",
       "title": "Prairie Concrete (demo)",
       "value": "$513,000.00",
       "detail": "November 2026 · Concrete",
       "status": "Certified small business"
      },
      {
       "id": "78ca4709-6b6d-4e0d-b3fa-d58602343cdd",
       "tone": "ok",
       "title": "Bayou Electric (demo)",
       "value": "$672,000.00",
       "detail": "October 2026 · Electrical",
       "status": "Certified small business"
      },
      {
       "id": "8793b897-a61a-46bd-846a-120ba9a1eeab",
       "title": "Coastal Mechanical (demo)",
       "value": "$1,239,000.00",
       "detail": "October 2026 · Heating and cooling"
      },
      {
       "id": "de70b7a4-fd63-4ad6-9a3c-14bfaf44e98d",
       "tone": "ok",
       "title": "Lone Pine Drywall (demo)",
       "value": "$746,000.00",
       "detail": "October 2026 · Drywall and ceilings",
       "status": "Certified small business"
      },
      {
       "id": "b9558086-9b59-4f9d-b1d7-de82f2ad328d",
       "tone": "ok",
       "title": "Prairie Concrete (demo)",
       "value": "$567,000.00",
       "detail": "October 2026 · Concrete",
       "status": "Certified small business"
      },
      {
       "id": "6ab154d9-2477-4604-b5ac-3d798f6e9251",
       "tone": "ok",
       "title": "Bayou Electric (demo)",
       "value": "$736,000.00",
       "detail": "September 2026 · Electrical",
       "status": "Certified small business"
      },
      {
       "id": "76a9a4e6-0808-4b2f-ad73-52aa3b038100",
       "title": "Coastal Mechanical (demo)",
       "value": "$1,357,000.00",
       "detail": "September 2026 · Heating and cooling"
      },
      {
       "id": "9e5bca22-59e3-4b81-b946-0a20d59ec6db",
       "tone": "ok",
       "title": "Lone Pine Drywall (demo)",
       "value": "$817,000.00",
       "detail": "September 2026 · Drywall and ceilings",
       "status": "Certified small business"
      },
      {
       "id": "e80da1ab-2e89-45cf-8c82-d85662dc0172",
       "tone": "ok",
       "title": "Prairie Concrete (demo)",
       "value": "$621,000.00",
       "detail": "September 2026 · Concrete",
       "status": "Certified small business"
      }
     ],
     "empty": "Nothing reported yet.",
     "title": "Payments"
    }
   ]
  },
  "Closeout": {
   "ref": null,
   "tab": "Closeout",
   "intro": "What your firm still owes the district before the last payment. Attach each paper and the district checks it.",
   "tiles": [],
   "actions": [],
   "allowed": true,
   "sections": [
    {
     "rows": [
      {
       "id": "7167f988-a59c-45da-bd4f-d157a24c272c",
       "body": "What was put in, with colors and models.",
       "tone": "warn",
       "facts": [],
       "title": "Approved submittals and finish schedule",
       "detail": "Papers · Due Jul 15, 2028",
       "status": "Waiting",
       "actions": [
        {
         "id": "file",
         "args": {
          "p_cc": "CC-100",
          "p_ref": "7167f988-a59c-45da-bd4f-d157a24c272c",
          "p_about": "closeout",
          "p_district": "demo"
         },
         "call": "contractor_add_file",
         "done": "Sent to the district.",
         "kind": "attach",
         "label": "Attach a file",
         "fields": [
          {
           "arg": "p_caption",
           "kind": "text",
           "name": "p_caption",
           "label": "What it is",
           "required": false
          }
         ]
        }
       ]
      },
      {
       "id": "14ed4cc9-9d11-4516-8ec5-2bea1ca2bd6e",
       "body": "From the city or county.",
       "tone": "warn",
       "facts": [],
       "title": "Certificate of occupancy or final inspection",
       "detail": "Inspection · Due Jul 15, 2028",
       "status": "Waiting",
       "actions": [
        {
         "id": "file",
         "args": {
          "p_cc": "CC-100",
          "p_ref": "14ed4cc9-9d11-4516-8ec5-2bea1ca2bd6e",
          "p_about": "closeout",
          "p_district": "demo"
         },
         "call": "contractor_add_file",
         "done": "Sent to the district.",
         "kind": "attach",
         "label": "Attach a file",
         "fields": [
          {
           "arg": "p_caption",
           "kind": "text",
           "name": "p_caption",
           "label": "What it is",
           "required": false
          }
         ]
        }
       ]
      },
      {
       "id": "6e789d35-3099-4df1-a7f0-15c200691721",
       "body": "Every piece Maintenance will look after. Load it on this screen.",
       "tone": "warn",
       "facts": [],
       "title": "Equipment list for Maintenance",
       "detail": "Equipment · Due Jul 15, 2028",
       "status": "Waiting",
       "actions": [
        {
         "id": "file",
         "args": {
          "p_cc": "CC-100",
          "p_ref": "6e789d35-3099-4df1-a7f0-15c200691721",
          "p_about": "closeout",
          "p_district": "demo"
         },
         "call": "contractor_add_file",
         "done": "Sent to the district.",
         "kind": "attach",
         "label": "Attach a file",
         "fields": [
          {
           "arg": "p_caption",
           "kind": "text",
           "name": "p_caption",
           "label": "What it is",
           "required": false
          }
         ]
        }
       ]
      },
      {
       "id": "6e9df438-9c8d-4f44-ac19-5d18e051e5df",
       "body": "From each maker.",
       "tone": "warn",
       "facts": [],
       "title": "Equipment warranties",
       "detail": "Warranty · Due Jul 15, 2028",
       "status": "Waiting",
       "actions": [
        {
         "id": "file",
         "args": {
          "p_cc": "CC-100",
          "p_ref": "6e9df438-9c8d-4f44-ac19-5d18e051e5df",
          "p_about": "closeout",
          "p_district": "demo"
         },
         "call": "contractor_add_file",
         "done": "Sent to the district.",
         "kind": "attach",
         "label": "Attach a file",
         "fields": [
          {
           "arg": "p_caption",
           "kind": "text",
           "name": "p_caption",
           "label": "What it is",
           "required": false
          }
         ]
        }
       ]
      },
      {
       "id": "bb2207d3-c2d6-4e8a-a988-f422566b25a8",
       "body": "Signed by the firm that tested them.",
       "tone": "warn",
       "facts": [],
       "title": "Fire alarm and sprinkler tests",
       "detail": "Inspection · Due Jul 15, 2028",
       "status": "Waiting",
       "actions": [
        {
         "id": "file",
         "args": {
          "p_cc": "CC-100",
          "p_ref": "bb2207d3-c2d6-4e8a-a988-f422566b25a8",
          "p_about": "closeout",
          "p_district": "demo"
         },
         "call": "contractor_add_file",
         "done": "Sent to the district.",
         "kind": "attach",
         "label": "Attach a file",
         "fields": [
          {
           "arg": "p_caption",
           "kind": "text",
           "name": "p_caption",
           "label": "What it is",
           "required": false
          }
         ]
        }
       ]
      },
      {
       "id": "f4bd4a73-e4ae-4f60-b2a1-5e253ad34965",
       "body": "From the contractor, for all the work.",
       "tone": "warn",
       "facts": [],
       "title": "General warranty",
       "detail": "Warranty · Due Jul 15, 2028",
       "status": "Waiting",
       "actions": [
        {
         "id": "file",
         "args": {
          "p_cc": "CC-100",
          "p_ref": "f4bd4a73-e4ae-4f60-b2a1-5e253ad34965",
          "p_about": "closeout",
          "p_district": "demo"
         },
         "call": "contractor_add_file",
         "done": "Sent to the district.",
         "kind": "attach",
         "label": "Attach a file",
         "fields": [
          {
           "arg": "p_caption",
           "kind": "text",
           "name": "p_caption",
           "label": "What it is",
           "required": false
          }
         ]
        }
       ]
      },
      {
       "id": "08d32e88-5f6e-417f-bc56-2c6a4709d5d8",
       "body": "Counted and signed for.",
       "tone": "warn",
       "facts": [],
       "title": "Keys and access cards",
       "detail": "Papers · Due Jul 15, 2028",
       "status": "Waiting",
       "actions": [
        {
         "id": "file",
         "args": {
          "p_cc": "CC-100",
          "p_ref": "08d32e88-5f6e-417f-bc56-2c6a4709d5d8",
          "p_about": "closeout",
          "p_district": "demo"
         },
         "call": "contractor_add_file",
         "done": "Sent to the district.",
         "kind": "attach",
         "label": "Attach a file",
         "fields": [
          {
           "arg": "p_caption",
           "kind": "text",
           "name": "p_caption",
           "label": "What it is",
           "required": false
          }
         ]
        }
       ]
      },
      {
       "id": "bf2b2ddb-93fc-406a-9718-78eaf4f479ca",
       "body": "One set for each system.",
       "tone": "warn",
       "facts": [],
       "title": "Operation and maintenance manuals",
       "detail": "Papers · Due Jul 15, 2028",
       "status": "Waiting",
       "actions": [
        {
         "id": "file",
         "args": {
          "p_cc": "CC-100",
          "p_ref": "bf2b2ddb-93fc-406a-9718-78eaf4f479ca",
          "p_about": "closeout",
          "p_district": "demo"
         },
         "call": "contractor_add_file",
         "done": "Sent to the district.",
         "kind": "attach",
         "label": "Attach a file",
         "fields": [
          {
           "arg": "p_caption",
           "kind": "text",
           "name": "p_caption",
           "label": "What it is",
           "required": false
          }
         ]
        }
       ]
      },
      {
       "id": "05fd0298-e9c5-431f-aa01-4b83cc0ec2ce",
       "body": "The drawings as the building was built.",
       "tone": "warn",
       "facts": [],
       "title": "Record drawings",
       "detail": "Drawings · Due Jul 15, 2028",
       "status": "Waiting",
       "actions": [
        {
         "id": "file",
         "args": {
          "p_cc": "CC-100",
          "p_ref": "05fd0298-e9c5-431f-aa01-4b83cc0ec2ce",
          "p_about": "closeout",
          "p_district": "demo"
         },
         "call": "contractor_add_file",
         "done": "Sent to the district.",
         "kind": "attach",
         "label": "Attach a file",
         "fields": [
          {
           "arg": "p_caption",
           "kind": "text",
           "name": "p_caption",
           "label": "What it is",
           "required": false
          }
         ]
        }
       ]
      },
      {
       "id": "4776c551-2cbc-48fd-bb81-9bbe94bccb06",
       "body": "From the maker, when there is roof work.",
       "tone": "warn",
       "facts": [],
       "title": "Roof warranty",
       "detail": "Warranty · Due Jul 15, 2028",
       "status": "Waiting",
       "actions": [
        {
         "id": "file",
         "args": {
          "p_cc": "CC-100",
          "p_ref": "4776c551-2cbc-48fd-bb81-9bbe94bccb06",
          "p_about": "closeout",
          "p_district": "demo"
         },
         "call": "contractor_add_file",
         "done": "Sent to the district.",
         "kind": "attach",
         "label": "Attach a file",
         "fields": [
          {
           "arg": "p_caption",
           "kind": "text",
           "name": "p_caption",
           "label": "What it is",
           "required": false
          }
         ]
        }
       ]
      },
      {
       "id": "42d37e91-c702-4fd6-af25-a0a9c779382d",
       "body": "What the contract asks the contractor to leave.",
       "tone": "warn",
       "facts": [],
       "title": "Spare parts and extra materials",
       "detail": "Papers · Due Jul 15, 2028",
       "status": "Waiting",
       "actions": [
        {
         "id": "file",
         "args": {
          "p_cc": "CC-100",
          "p_ref": "42d37e91-c702-4fd6-af25-a0a9c779382d",
          "p_about": "closeout",
          "p_district": "demo"
         },
         "call": "contractor_add_file",
         "done": "Sent to the district.",
         "kind": "attach",
         "label": "Attach a file",
         "fields": [
          {
           "arg": "p_caption",
           "kind": "text",
           "name": "p_caption",
           "label": "What it is",
           "required": false
          }
         ]
        }
       ]
      },
      {
       "id": "6af1cfac-6531-49dd-b563-9ca98ed12c75",
       "body": "From every subcontractor and supplier.",
       "tone": "warn",
       "facts": [],
       "title": "Subcontractors' lien releases",
       "detail": "Payment · Due Jul 15, 2028",
       "status": "Waiting",
       "actions": [
        {
         "id": "file",
         "args": {
          "p_cc": "CC-100",
          "p_ref": "6af1cfac-6531-49dd-b563-9ca98ed12c75",
          "p_about": "closeout",
          "p_district": "demo"
         },
         "call": "contractor_add_file",
         "done": "Sent to the district.",
         "kind": "attach",
         "label": "Attach a file",
         "fields": [
          {
           "arg": "p_caption",
           "kind": "text",
           "name": "p_caption",
           "label": "What it is",
           "required": false
          }
         ]
        }
       ]
      },
      {
       "id": "6b907748-9444-4d37-abe9-f3682f65cff2",
       "body": "Heating and cooling, signed by the firm that tested it.",
       "tone": "warn",
       "facts": [],
       "title": "Test and balance report",
       "detail": "Papers · Due Jul 15, 2028",
       "status": "Waiting",
       "actions": [
        {
         "id": "file",
         "args": {
          "p_cc": "CC-100",
          "p_ref": "6b907748-9444-4d37-abe9-f3682f65cff2",
          "p_about": "closeout",
          "p_district": "demo"
         },
         "call": "contractor_add_file",
         "done": "Sent to the district.",
         "kind": "attach",
         "label": "Attach a file",
         "fields": [
          {
           "arg": "p_caption",
           "kind": "text",
           "name": "p_caption",
           "label": "What it is",
           "required": false
          }
         ]
        }
       ]
      },
      {
       "id": "ac7e2b4d-dc83-431f-87b7-c62d6ae9fe6f",
       "body": "Before retainage is let go.",
       "tone": "warn",
       "facts": [],
       "title": "The surety's consent to final payment",
       "detail": "Payment · Due Jul 15, 2028",
       "status": "Waiting",
       "actions": [
        {
         "id": "file",
         "args": {
          "p_cc": "CC-100",
          "p_ref": "ac7e2b4d-dc83-431f-87b7-c62d6ae9fe6f",
          "p_about": "closeout",
          "p_district": "demo"
         },
         "call": "contractor_add_file",
         "done": "Sent to the district.",
         "kind": "attach",
         "label": "Attach a file",
         "fields": [
          {
           "arg": "p_caption",
           "kind": "text",
           "name": "p_caption",
           "label": "What it is",
           "required": false
          }
         ]
        }
       ]
      }
     ],
     "empty": "Closeout has not started on your contract.",
     "title": "Closeout"
    }
   ]
  }
 }
};
export const VENDOR = {
 "home": {
  "name": "Renata Solis (demo)",
  "found": true,
  "terms": null,
  "vendor": true,
  "vendors": [
   {
    "id": "f30d3489-c8d5-4fbe-9120-3ad9a7c7b6e1",
    "name": "Coastal HVAC Supply (demo)"
   }
  ],
  "terms_due": false
 },
 "tabs": {
  "Orders": {
   "intro": "Purchase orders the district has sent you. Ship nothing without one.",
   "title": "Orders",
   "actions": [
    {
     "id": "invoice",
     "args": {
      "p_vendor": "f30d3489-c8d5-4fbe-9120-3ad9a7c7b6e1",
      "p_district": "demo"
     },
     "call": "vendor_send_invoice",
     "done": "{say}",
     "kind": "attach",
     "label": "Send an invoice",
     "style": "primary",
     "accept": ".pdf,image/*",
     "fields": [
      {
       "arg": "p_invoice_no",
       "kind": "text",
       "name": "p_invoice_no",
       "label": "Invoice number",
       "required": true
      },
      {
       "arg": "p_invoice_date",
       "kind": "date",
       "name": "p_invoice_date",
       "label": "Invoice date",
       "required": true
      },
      {
       "as": "number",
       "arg": "p_amount",
       "kind": "number",
       "name": "p_amount",
       "label": "Total",
       "required": true
      },
      {
       "arg": "p_po",
       "kind": "choice",
       "name": "p_po",
       "none": "No order number",
       "label": "Order it is for",
       "options": [
        {
         "label": "PO-2303, $3,800.00",
         "value": "PO-2303"
        },
        {
         "label": "PO-2304, $41,000.00",
         "value": "PO-2304"
        },
        {
         "label": "PO-2301, $5,120.00",
         "value": "PO-2301"
        }
       ],
       "required": false
      }
     ],
     "file_label": "The invoice, a PDF or a photo"
    }
   ],
   "allowed": true,
   "sections": [
    {
     "rows": [
      {
       "id": "PO-2303",
       "facts": [
        [
         "Billed so far",
         "$3,800.00"
        ],
        [
         "Left on it",
         "$0.00"
        ]
       ],
       "title": "PO-2303",
       "value": "$3,800.00",
       "detail": "Dec 23, 2026",
       "status": "Open"
      },
      {
       "id": "PO-2304",
       "facts": [
        [
         "Billed so far",
         "$0.00"
        ],
        [
         "Left on it",
         "$41,000.00"
        ]
       ],
       "title": "PO-2304",
       "value": "$41,000.00",
       "detail": "Dec 23, 2026",
       "status": "Open"
      },
      {
       "id": "PO-2301",
       "tone": "ok",
       "facts": [
        [
         "Billed so far",
         "$5,480.00"
        ],
        [
         "Left on it",
         "$0.00"
        ]
       ],
       "title": "PO-2301",
       "value": "$5,120.00",
       "detail": "Dec 23, 2026",
       "status": "Received"
      },
      {
       "id": "PO-2300",
       "facts": [
        [
         "Billed so far",
         "$2,500.00"
        ]
       ],
       "title": "PO-2300",
       "value": "$2,500.00",
       "detail": "Dec 23, 2026",
       "status": "Closed"
      }
     ],
     "empty": "No order yet.",
     "title": "Purchase orders"
    }
   ]
  },
  "Invoices and payments": {
   "intro": "Every invoice the district has from you, and when each one was paid.",
   "tiles": [
    {
     "label": "Waiting to be paid",
     "value": "$11,780"
    },
    {
     "label": "Paid this year",
     "value": "$3,680"
    }
   ],
   "title": "Invoices and payments",
   "actions": [
    {
     "id": "invoice",
     "args": {
      "p_vendor": "f30d3489-c8d5-4fbe-9120-3ad9a7c7b6e1",
      "p_district": "demo"
     },
     "call": "vendor_send_invoice",
     "done": "{say}",
     "kind": "attach",
     "label": "Send an invoice",
     "style": "primary",
     "accept": ".pdf,image/*",
     "fields": [
      {
       "arg": "p_invoice_no",
       "kind": "text",
       "name": "p_invoice_no",
       "label": "Invoice number",
       "required": true
      },
      {
       "arg": "p_invoice_date",
       "kind": "date",
       "name": "p_invoice_date",
       "label": "Invoice date",
       "required": true
      },
      {
       "as": "number",
       "arg": "p_amount",
       "kind": "number",
       "name": "p_amount",
       "label": "Total",
       "required": true
      },
      {
       "arg": "p_po",
       "kind": "choice",
       "name": "p_po",
       "none": "No order number",
       "label": "Order it is for",
       "options": [
        {
         "label": "PO-2303, $3,800.00",
         "value": "PO-2303"
        },
        {
         "label": "PO-2304, $41,000.00",
         "value": "PO-2304"
        },
        {
         "label": "PO-2301, $5,120.00",
         "value": "PO-2301"
        }
       ],
       "required": false
      }
     ],
     "file_label": "The invoice, a PDF or a photo"
    }
   ],
   "allowed": true,
   "sections": [
    {
     "rows": [
      {
       "id": "IN-1",
       "tone": "warn",
       "title": "Invoice CH-20418",
       "value": "$1,140.00",
       "detail": "Dec 23, 2026 · PO-2303 · sent Dec 23, 2026",
       "status": "With Accounts Payable"
      }
     ],
     "empty": "Nothing is waiting to be entered.",
     "title": "Sent, not entered yet"
    },
    {
     "rows": [
      {
       "id": "AP-7104",
       "tone": "warn",
       "title": "Invoice CH88213",
       "value": "$2,500.00",
       "detail": "Dec 22, 2026 · PO-2300",
       "status": "The district has a question about it"
      },
      {
       "id": "AP-7103",
       "title": "Invoice CH-88401",
       "value": "$3,800.00",
       "detail": "Dec 21, 2026 · PO-2303",
       "status": "Waiting for the school to say it arrived"
      },
      {
       "id": "AP-7101",
       "tone": "warn",
       "title": "Invoice CH-88347",
       "value": "$5,480.00",
       "detail": "Dec 19, 2026 · PO-2301",
       "status": "The district has a question about it"
      },
      {
       "id": "AP-7100",
       "tone": "ok",
       "title": "Invoice CH-88213",
       "value": "$2,500.00",
       "detail": "Dec 17, 2026 · PO-2300 · deposit, Dec 23, 2026",
       "status": "Paid"
      },
      {
       "id": "AP-DEMO-OLD2",
       "tone": "ok",
       "title": "Invoice OLD-4402",
       "value": "$1,180.00",
       "detail": "Apr 26, 2026 · check 910402, May 16, 2026",
       "status": "Paid"
      }
     ],
     "empty": "No invoice yet.",
     "title": "Invoices"
    }
   ]
  },
  "Your details": {
   "intro": "What the district has on file for you, and anything you have asked it to change.",
   "title": "Your details",
   "actions": [
    {
     "id": "ask",
     "args": {
      "p_vendor": "f30d3489-c8d5-4fbe-9120-3ad9a7c7b6e1",
      "p_district": "demo"
     },
     "call": "vendor_ask",
     "done": "{say}",
     "label": "Ask for a change",
     "style": "primary",
     "fields": [
      {
       "arg": "p_kind",
       "kind": "choice",
       "name": "p_kind",
       "label": "What is it about",
       "options": [
        "Contact or address",
        "Bank account",
        "W-9",
        "A question"
       ],
       "required": true
      },
      {
       "arg": "p_words",
       "help": "Never put a bank account or tax number here. For those, the district calls you at the number it already has.",
       "kind": "long",
       "name": "p_words",
       "label": "Say what changed",
       "required": true
      }
     ]
    }
   ],
   "allowed": true,
   "sections": [
    {
     "rows": [
      {
       "id": "file",
       "facts": [
        [
         "Paid by",
         "Deposit"
        ],
        [
         "Bank account",
         "Ends in 7731"
        ],
        [
         "Payment notices go to",
         "ap@coastalhvac.example"
        ],
        [
         "W-9",
         "On file"
        ]
       ],
       "title": "Coastal HVAC Supply (demo)",
       "detail": "V-COASTAL"
      }
     ],
     "title": "On file"
    },
    {
     "rows": [
      {
       "id": "bd3d1978-ea17-46a5-84ef-d2c76c9ec6bb",
       "body": "We changed banks this month. Please call our office before the next payment.",
       "tone": "warn",
       "facts": [],
       "title": "Bank account",
       "detail": "Sent Dec 23, 2026",
       "status": "Waiting"
      },
      {
       "id": "e6d5e9a3-2c40-4f0f-9afa-6c429c87f165",
       "body": "Which address do you want on our invoices?",
       "tone": "ok",
       "facts": [
        [
         "Answer",
         "The one at the top of each order."
        ]
       ],
       "title": "A question",
       "detail": "Sent Dec 4, 2026",
       "status": "Done"
      }
     ],
     "empty": "Nothing yet.",
     "title": "What you asked"
    }
   ]
  }
 }
};
export const BIDDER = {
 "home": {
  "firm": "Brightline Electrical (demo)",
  "open": true,
  "found": true,
  "terms": null,
  "bidder": true,
  "contact": "Dana Whitlock (demo)",
  "terms_due": false
 },
 "board": {
  "bids": [
   {
    "id": "SOL-DEMO-2",
    "due": "Jan 3, 2027, 2:00 PM",
    "title": "Stadium lighting at Founders High (demo)",
    "method": "Invitation for bids",
    "summary": "New LED lights on the four existing poles at the stadium, with controls and one year of service."
   }
  ],
  "open": true,
  "found": true
 },
 "screens": {
  "Out for bid": {
   "ref": null,
   "tab": "Out for bid",
   "intro": "What Demo ISD is buying. Open one to get its package, ask a question or send a sealed bid.",
   "tiles": [],
   "actions": [],
   "allowed": true,
   "sections": [
    {
     "rows": [
      {
       "id": "SOL-DEMO-2",
       "open": {
        "ref": "SOL-DEMO-2"
       },
       "tone": "ok",
       "title": "Stadium lighting at Founders High (demo)",
       "detail": "SOL-DEMO-2 · Invitation for bids · Due Jan 3, 2027, 2:00 PM"
      }
     ],
     "empty": "Nothing is out for bid right now.",
     "title": "Out for bid"
    }
   ]
  },
  "My bids": {
   "ref": null,
   "tab": "My bids",
   "tiles": [],
   "actions": [],
   "allowed": true,
   "sections": [
    {
     "rows": [
      {
       "id": "1e2f811f-80ee-4b51-93f3-b3f578cd5a98",
       "open": {
        "ref": "SOL-DEMO-4"
       },
       "tone": "ok",
       "title": "Playground shade at three campuses (demo)",
       "detail": "SOL-DEMO-4 · Sent Dec 20, 2026, 4:17 PM · Receipt Z1G4T8MC5Q",
       "status": "Opened"
      }
     ],
     "empty": "Your firm has not sent a bid here.",
     "title": "My bids"
    }
   ]
  },
  "Out for bid#": {
   "ref": "SOL-DEMO-2",
   "tab": "Out for bid",
   "note": "There is an addendum you have not taken. Get it before you send your bid.",
   "intro": "New LED lights on the four existing poles at the stadium, with controls and one year of service.",
   "tiles": [
    {
     "label": "Bids due",
     "value": "Jan 3, 2027, 2:00 PM",
     "detail": "By the district's clock. It is now Dec 24, 2026, 10:35 AM"
    },
    {
     "label": "Questions until",
     "value": "Dec 29, 2026, 5:00 PM"
    },
    {
     "label": "Your bid",
     "value": "Not started"
    }
   ],
   "title": "Stadium lighting at Founders High (demo)",
   "actions": [
    {
     "id": "get",
     "args": {
      "p_id": "SOL-DEMO-2",
      "p_district": "demo"
     },
     "call": "bidder_get_files",
     "done": "The files are below.",
     "label": "Get the addendum",
     "style": "primary",
     "fields": []
    }
   ],
   "allowed": true,
   "sections": [
    {
     "rows": [],
     "text": "The bid form with one total amount.\nA bid bond.\nThree stadium jobs you finished in the last five years.",
     "title": "What to send"
    },
    {
     "rows": [],
     "empty": "Add each file here, then seal and send.",
     "title": "Your bid",
     "actions": [
      {
       "id": "file",
       "args": {
        "p_id": "SOL-DEMO-2",
        "p_district": "demo"
       },
       "call": "bidder_add_file",
       "done": "Added. It is not sent until you seal your bid.",
       "kind": "attach",
       "label": "Add a file",
       "accept": ".pdf,.xlsx,.docx,.png,.jpg,.jpeg",
       "fields": [
        {
         "arg": "p_caption",
         "kind": "text",
         "name": "p_caption",
         "label": "What it is",
         "required": false
        }
       ]
      }
     ]
    },
    {
     "rows": [
      {
       "id": "f0a0bbca-e19a-43fa-900f-f6ad8c621934",
       "tone": "warn",
       "files": [
        {
         "path": "sample/e-101.pdf",
         "title": "Open it"
        }
       ],
       "title": "Bid form and electrical plan",
       "detail": "Package · Dec 23, 2026, 4:17 PM"
      },
      {
       "id": "c5663cf8-b91f-4af3-87e9-008f529193c9",
       "tone": "warn",
       "title": "Addendum 1, pole footings",
       "detail": "Addendum · Dec 23, 2026, 4:17 PM",
       "status": "Not taken yet"
      }
     ],
     "empty": "None yet.",
     "title": "Files from the district"
    },
    {
     "rows": [
      {
       "id": "93625b8d-faa8-47ae-b8cb-8022794a5a2e",
       "body": "No. An engineer checked them in October. The letter is in the addendum.",
       "tone": "ok",
       "title": "Do the existing poles need a new footing?",
       "status": "Answered"
      },
      {
       "id": "0a6efa08-12ed-4f3d-bd85-1af44c15974a",
       "tone": "warn",
       "title": "Can the work start before the last home game?",
       "detail": "Your question",
       "status": "Waiting for the district"
      }
     ],
     "empty": "None yet.",
     "title": "Questions and answers",
     "footer": "Every firm sees every answer. No firm is named.",
     "actions": [
      {
       "id": "ask",
       "args": {
        "p_id": "SOL-DEMO-2",
        "p_district": "demo"
       },
       "call": "bidder_ask",
       "done": "Sent to Purchasing.",
       "label": "Ask a question",
       "fields": [
        {
         "arg": "p_question",
         "kind": "long",
         "name": "p_question",
         "label": "Question",
         "required": true
        }
       ]
      }
     ]
    }
   ]
  }
 }
};
export const FAMILY = {
 "app": {
  "pay": "practice",
  "name": "Maria Rivera",
  "allowed": true,
  "general": [
   {
    "screen": "School news",
    "symbol": "megaphone"
   },
   {
    "screen": "Class notices",
    "symbol": "bell"
   }
  ],
  "district": "Demo ISD",
  "language": "en",
  "students": [
   {
    "id": "d5000000-0000-0000-0000-000000000002",
    "tie": "parent",
    "name": "Eli Rivera",
    "first": "Eli",
    "grade": "K",
    "campus": "Riverbend Elementary (demo)",
    "unread": 0,
    "screens": [
     {
      "screen": "Home",
      "symbol": "house"
     },
     {
      "screen": "Grades",
      "symbol": "graduationcap"
     },
     {
      "screen": "Messages",
      "symbol": "bubble.left.and.bubble.right"
     },
     {
      "screen": "Calendar",
      "symbol": "calendar"
     },
     {
      "screen": "Fees and lunch",
      "symbol": "fork.knife"
     },
     {
      "screen": "Books and devices",
      "symbol": "books.vertical"
     },
     {
      "screen": "Attendance",
      "symbol": "checklist"
     },
     {
      "screen": "Report cards",
      "symbol": "doc.text"
     },
     {
      "screen": "Notices",
      "symbol": "envelope.badge"
     },
     {
      "screen": "Forms",
      "symbol": "square.and.pencil"
     },
     {
      "screen": "Bus",
      "symbol": "bus"
     },
     {
      "screen": "Discipline",
      "symbol": "exclamationmark.bubble"
     },
     {
      "screen": "Teaching materials",
      "symbol": "book"
     },
     {
      "screen": "Registration",
      "symbol": "person.crop.circle.badge.plus"
     },
     {
      "screen": "Family",
      "symbol": "figure.2.and.child.holdinghands"
     }
    ]
   },
   {
    "id": "d5000000-0000-0000-0000-000000000001",
    "tie": "parent",
    "name": "Mia Rivera",
    "first": "Mia",
    "grade": "3",
    "campus": "Riverbend Elementary (demo)",
    "unread": 1,
    "screens": [
     {
      "screen": "Home",
      "symbol": "house"
     },
     {
      "screen": "Grades",
      "symbol": "graduationcap"
     },
     {
      "screen": "Messages",
      "symbol": "bubble.left.and.bubble.right"
     },
     {
      "screen": "Calendar",
      "symbol": "calendar"
     },
     {
      "screen": "Fees and lunch",
      "symbol": "fork.knife"
     },
     {
      "screen": "Books and devices",
      "symbol": "books.vertical"
     },
     {
      "screen": "Attendance",
      "symbol": "checklist"
     },
     {
      "screen": "Report cards",
      "symbol": "doc.text"
     },
     {
      "screen": "Notices",
      "symbol": "envelope.badge"
     },
     {
      "screen": "Forms",
      "symbol": "square.and.pencil"
     },
     {
      "screen": "Bus",
      "symbol": "bus"
     },
     {
      "screen": "Discipline",
      "symbol": "exclamationmark.bubble"
     },
     {
      "screen": "Teaching materials",
      "symbol": "book"
     },
     {
      "screen": "Registration",
      "symbol": "person.crop.circle.badge.plus"
     },
     {
      "screen": "Family",
      "symbol": "figure.2.and.child.holdinghands"
     }
    ]
   }
  ],
  "registered": true
 },
 "screens": {
  "d5000000-0000-0000-0000-000000000002/Home": {
   "intro": "Grade K at Riverbend Elementary (demo).",
   "tiles": [
    {
     "open": {
      "screen": "Messages"
     },
     "label": "New messages",
     "value": "0"
    },
    {
     "open": {
      "screen": "Grades"
     },
     "tone": "bad",
     "label": "Missing work",
     "value": "1"
    },
    {
     "open": {
      "screen": "Fees and lunch"
     },
     "tone": "warn",
     "label": "Owed",
     "value": "$8"
    },
    {
     "open": {
      "screen": "Fees and lunch"
     },
     "label": "Lunch account",
     "value": "$3.25"
    }
   ],
   "title": "Eli",
   "screen": "Home",
   "allowed": true,
   "private": true,
   "student": "Eli",
   "sections": [
    {
     "rows": [
      {
       "id": "missing",
       "open": {
        "screen": "Grades"
       },
       "tone": "warn",
       "title": "One assignment is missing",
       "detail": "See which under Grades",
       "status": "Needs you"
      },
      {
       "id": "4c4b87e2-1f08-4d0c-8b1d-5296f8c8a38f",
       "open": {
        "screen": "Fees and lunch"
       },
       "tone": "warn",
       "title": "Pay for: Kindergarten art kit",
       "value": "$8",
       "detail": "Was due Mon, Dec 21",
       "status": "Past due"
      }
     ],
     "empty": "Nothing needs you right now.",
     "title": "Needs you"
    },
    {
     "rows": [
      {
       "id": "day-2026-12-21",
       "title": "Winter break",
       "detail": "Mon, Dec 21 to Fri, Jan 1",
       "status": "No school"
      },
      {
       "id": "b7613f3d-e4ae-4e6c-8e9c-bda67466ecfe",
       "open": {
        "ref": "b7613f3d-e4ae-4e6c-8e9c-bda67466ecfe",
        "screen": "Work"
       },
       "title": "Project check-in",
       "detail": "Kindergarten (period AM) · Due Mon, Dec 28, 4:00 PM",
       "status": "Turned in"
      },
      {
       "id": "gp-9621cb28-6f03-4041-b0e0-feb6ceca3910",
       "title": "Second nine weeks ends",
       "detail": "Wed, Dec 30",
       "status": "Grades"
      },
      {
       "id": "3b208b7e-9130-4ea2-801d-3e866711f711",
       "title": "Winter band concert",
       "detail": "Wed, Dec 30, 6:30 PM · Auditorium",
       "status": "Fine arts"
      },
      {
       "id": "2704d8ad-1c6e-4ac6-b934-2018c3ed9166",
       "body": "Buses run on their usual times.",
       "title": "Classes start again",
       "detail": "Tue, Jan 5",
       "status": "Event"
      }
     ],
     "empty": "Nothing on the calendar.",
     "title": "Next two weeks",
     "footer": "The whole calendar is under Calendar."
    }
   ]
  },
  "d5000000-0000-0000-0000-000000000002/Grades": {
   "note": "The school keeps the last day a student opened each class here. It never keeps what was opened or for how long. Teachers and campus leaders can see the day. It is deleted when the term ends.",
   "intro": "Eli's classes. Open one to see the work. 1 piece of work is missing.",
   "screen": "Grades",
   "allowed": true,
   "private": true,
   "student": "Eli",
   "sections": [
    {
     "rows": [
      {
       "id": "84c7f37f-9fe6-4403-8bba-46133d87105c",
       "open": {
        "ref": "84c7f37f-9fe6-4403-8bba-46133d87105c",
        "screen": "Class"
       },
       "title": "Kindergarten (period AM)",
       "value": "83.2 B",
       "detail": "Lena Ortiz (synthetic) · 2 pieces waiting to be graded"
      }
     ],
     "empty": "No classes yet.",
     "title": "Classes",
     "footer": "Teachers have 7 days to grade work after it is due."
    },
    {
     "rows": [
      {
       "id": "befb94d9-fe02-4cc6-b514-2edd80c2eee3",
       "open": {
        "ref": "befb94d9-fe02-4cc6-b514-2edd80c2eee3",
        "screen": "Work"
       },
       "tone": "bad",
       "title": "Practice set 2",
       "detail": "Kindergarten (period AM) · Due Sat, Dec 19, 4:00 PM",
       "status": "Missing"
      }
     ],
     "empty": "Nothing is missing.",
     "title": "Not turned in"
    }
   ]
  },
  "d5000000-0000-0000-0000-000000000002/Messages": {
   "intro": "Write to the people who teach Eli, and read what they send you.",
   "screen": "Messages",
   "actions": [
    {
     "id": "write",
     "args": {
      "p_mark": "{new}",
      "p_student": "d5000000-0000-0000-0000-000000000002"
     },
     "call": "write_to_teacher",
     "done": "Sent.",
     "intro": "For something urgent, such as who picks up your child today, call the campus office.",
     "label": "Write to a teacher",
     "style": "primary",
     "fields": [
      {
       "arg": "p_person",
       "kind": "choice",
       "name": "p_person",
       "label": "Teacher",
       "value": "d1000000-0000-0000-0000-000000000005",
       "options": [
        {
         "label": "Lena Ortiz (synthetic), Kindergarten (period AM)",
         "value": "d1000000-0000-0000-0000-000000000005"
        }
       ],
       "required": true
      },
      {
       "arg": "p_body",
       "kind": "long",
       "name": "p_body",
       "label": "Message",
       "required": true
      }
     ],
     "submit": "Send"
    }
   ],
   "allowed": true,
   "private": true,
   "student": "Eli",
   "sections": [
    {
     "rows": [
      {
       "id": "8a88cd14-6fea-4766-803c-b523d371eb5a",
       "open": {
        "ref": "8a88cd14-6fea-4766-803c-b523d371eb5a",
        "screen": "Messages"
       },
       "title": "Lena Ortiz (synthetic)",
       "detail": "Tue, Dec 15, 4:17 PM"
      }
     ],
     "empty": "No messages yet.",
     "title": "Conversations",
     "footer": "Only you and the teacher see your conversation, and campus leaders if they need to. Another parent can't see it."
    }
   ]
  },
  "d5000000-0000-0000-0000-000000000002/Calendar": {
   "ref": "2026-12",
   "pick": {
    "ref": "2026-12",
    "label": "Month",
    "options": [
     {
      "label": "December 2026",
      "value": "2026-12"
     },
     {
      "label": "January 2027",
      "value": "2027-01"
     },
     {
      "label": "February 2027",
      "value": "2027-02"
     },
     {
      "label": "March 2027",
      "value": "2027-03"
     },
     {
      "label": "April 2027",
      "value": "2027-04"
     },
     {
      "label": "May 2027",
      "value": "2027-05"
     },
     {
      "label": "June 2027",
      "value": "2027-06"
     },
     {
      "label": "July 2027",
      "value": "2027-07"
     },
     {
      "label": "August 2027",
      "value": "2027-08"
     },
     {
      "label": "September 2027",
      "value": "2027-09"
     }
    ]
   },
   "intro": "Days off, events, games and work that is due.",
   "screen": "Calendar",
   "allowed": true,
   "private": true,
   "student": "Eli",
   "sections": [
    {
     "rows": [
      {
       "id": "day-2026-12-21",
       "title": "Winter break",
       "detail": "Mon, Dec 21 to Fri, Jan 1",
       "status": "No school"
      },
      {
       "id": "b7613f3d-e4ae-4e6c-8e9c-bda67466ecfe",
       "open": {
        "ref": "b7613f3d-e4ae-4e6c-8e9c-bda67466ecfe",
        "screen": "Work"
       },
       "title": "Project check-in",
       "detail": "Kindergarten (period AM) · Due Mon, Dec 28, 4:00 PM",
       "status": "Turned in"
      },
      {
       "id": "gp-9621cb28-6f03-4041-b0e0-feb6ceca3910",
       "title": "Second nine weeks ends",
       "detail": "Wed, Dec 30",
       "status": "Grades"
      },
      {
       "id": "3b208b7e-9130-4ea2-801d-3e866711f711",
       "title": "Winter band concert",
       "detail": "Wed, Dec 30, 6:30 PM · Auditorium",
       "status": "Fine arts"
      }
     ],
     "empty": "Nothing on the calendar yet.",
     "title": "Today and the rest of December"
    }
   ]
  },
  "d5000000-0000-0000-0000-000000000002/Fees and lunch": {
   "note": "Payments here are practice. No card is asked for and no real money moves.",
   "intro": "What is owed, and what is in the lunch account.",
   "tiles": [
    {
     "tone": "warn",
     "label": "Owed",
     "value": "$8"
    },
    {
     "label": "Lunch account",
     "value": "$3.25",
     "detail": "As of Wed, Dec 23, 4:17 PM"
    }
   ],
   "screen": "Fees and lunch",
   "actions": [
    {
     "id": "lunch",
     "args": {
      "p_mark": "{new}",
      "p_charges": [],
      "p_student": "d5000000-0000-0000-0000-000000000002"
     },
     "call": "start_family_payment",
     "done": "Check it, then pay.",
     "label": "Add lunch money",
     "fields": [
      {
       "as": "number",
       "arg": "p_lunch",
       "help": "In dollars. You check it before you pay.",
       "kind": "number",
       "name": "p_lunch",
       "label": "How much",
       "value": "25",
       "required": true
      }
     ],
     "submit": "Next"
    }
   ],
   "allowed": true,
   "private": true,
   "student": "Eli",
   "sections": [
    {
     "rows": [
      {
       "id": "4c4b87e2-1f08-4d0c-8b1d-5296f8c8a38f",
       "tone": "warn",
       "title": "Kindergarten art kit",
       "value": "$8",
       "detail": "Fee · Due Mon, Dec 21",
       "status": "Past due",
       "actions": [
        {
         "id": "pay",
         "args": {
          "p_mark": "{new}",
          "p_charges": [
           "4c4b87e2-1f08-4d0c-8b1d-5296f8c8a38f"
          ],
          "p_student": "d5000000-0000-0000-0000-000000000002"
         },
         "call": "start_family_payment",
         "done": "Check it, then pay.",
         "label": "Pay $8",
         "fields": []
        }
       ]
      }
     ],
     "empty": "Nothing is owed.",
     "title": "Owed now"
    },
    {
     "rows": [
      {
       "id": "b1641137-ac55-4f61-89e3-7fe2c5cc0d97",
       "facts": [
        [
         "Balance after",
         "$3.25"
        ]
       ],
       "title": "Balance from the lunch system",
       "value": "$3.25",
       "detail": "Wed, Dec 23, 4:17 PM"
      }
     ],
     "empty": "Nothing here yet.",
     "title": "Lunch account",
     "footer": "What was eaten each day isn't shown here."
    },
    {
     "rows": [],
     "empty": "Nothing yet.",
     "title": "Paid or let go"
    }
   ]
  },
  "d5000000-0000-0000-0000-000000000002/Books and devices": {
   "intro": "What Eli has from school, and when it is due back.",
   "screen": "Books and devices",
   "allowed": true,
   "private": true,
   "student": "Eli",
   "sections": [
    {
     "rows": [],
     "empty": "Nothing is checked out.",
     "title": "Checked out"
    }
   ]
  },
  "d5000000-0000-0000-0000-000000000002/Attendance": {
   "intro": "Absences and tardies from the last four months.",
   "screen": "Attendance",
   "actions": [
    {
     "id": "note",
     "args": {
      "p_student": "d5000000-0000-0000-0000-000000000002"
     },
     "call": "report_absence",
     "done": "Sent to the campus.",
     "label": "Report an absence",
     "style": "primary",
     "fields": [
      {
       "arg": "p_from",
       "kind": "date",
       "name": "p_from",
       "label": "First day",
       "value": "2026-12-24",
       "required": true
      },
      {
       "arg": "p_to",
       "kind": "date",
       "name": "p_to",
       "label": "Last day, if more than one",
       "required": false
      },
      {
       "arg": "p_reason",
       "kind": "long",
       "name": "p_reason",
       "label": "Why",
       "required": true
      }
     ],
     "submit": "Send the note"
    }
   ],
   "allowed": true,
   "private": true,
   "student": "Eli",
   "sections": [
    {
     "rows": [
      {
       "id": "d1",
       "tone": "warn",
       "title": "Fri, Dec 11",
       "detail": "Absent, unexcused"
      },
      {
       "id": "d2",
       "title": "Thu, Oct 15",
       "detail": "Absent, excused",
       "status": "Excused"
      }
     ],
     "empty": "No absences or tardies.",
     "title": "Days"
    },
    {
     "rows": [
      {
       "id": "n1",
       "tone": "ok",
       "title": "Fri, Dec 11",
       "status": "Accepted"
      }
     ],
     "empty": "None yet.",
     "title": "Notes you sent"
    }
   ]
  },
  "d5000000-0000-0000-0000-000000000002/Report cards": {
   "empty": "No report cards yet.",
   "intro": "Grades as they were posted at the end of each grading period.",
   "screen": "Report cards",
   "allowed": true,
   "private": true,
   "student": "Eli",
   "sections": [
    {
     "rows": [
      {
       "id": "eaad28d4-64bb-4074-89d3-3405516c87aa",
       "title": "Kindergarten",
       "value": "83",
       "detail": "Lena Ortiz (synthetic)"
      }
     ],
     "empty": "No grades posted.",
     "title": "First nine weeks",
     "footer": "1 absence, 0 tardies."
    }
   ]
  },
  "d5000000-0000-0000-0000-000000000002/Notices": {
   "intro": "Notices about progress. Sign each one to say you received it.",
   "screen": "Notices",
   "allowed": true,
   "private": true,
   "student": "Eli",
   "sections": [
    {
     "read": true,
     "rows": [],
     "empty": "No notices.",
     "title": "Notices",
     "footer": "You can sign here, or sign a paper copy from the campus. Both count."
    }
   ]
  },
  "d5000000-0000-0000-0000-000000000002/Forms": {
   "intro": "Forms the school sent about this student.",
   "screen": "Forms",
   "allowed": true,
   "private": true,
   "student": "Eli",
   "sections": [
    {
     "read": true,
     "rows": [],
     "empty": "No forms right now.",
     "title": "Forms to read and answer",
     "footer": "Your answer is a record, not a signature. If you change your mind, answer again. The school keeps both, with the dates. A form that asks for a file is answered at the campus office."
    }
   ]
  },
  "d5000000-0000-0000-0000-000000000002/Bus": {
   "intro": "Eli's bus today.",
   "screen": "Bus",
   "allowed": true,
   "private": true,
   "student": "Eli",
   "sections": [
    {
     "rows": [],
     "empty": "No bus is planned for this student today.",
     "title": "Today"
    }
   ]
  },
  "d5000000-0000-0000-0000-000000000002/Discipline": {
   "intro": "Anything from the last year. The campus can talk with you about any of it.",
   "screen": "Discipline",
   "allowed": true,
   "private": true,
   "student": "Eli",
   "sections": [
    {
     "rows": [],
     "empty": "Nothing on record.",
     "title": "Records"
    }
   ]
  },
  "d5000000-0000-0000-0000-000000000002/Teaching materials": {
   "intro": "TEC §26.006: you may review your student's teaching materials, in person and here. Tests not yet given and graded work aren't included. In person: During regular office hours, by appointment with the campus office",
   "screen": "Teaching materials",
   "search": {
    "q": null,
    "prompt": "Search the materials"
   },
   "actions": [
    {
     "id": "ask",
     "args": {
      "p_student": "d5000000-0000-0000-0000-000000000002"
     },
     "call": "request_material_review",
     "done": "Sent. Your request is number {request_no}.",
     "label": "Ask for a review",
     "fields": [
      {
       "arg": "p_subject",
       "kind": "choice",
       "name": "p_subject",
       "label": "Subject",
       "options": [
        {
         "label": "Self-contained",
         "value": "Self-contained"
        }
       ],
       "required": true
      },
      {
       "arg": "p_reason",
       "kind": "long",
       "name": "p_reason",
       "label": "What concerns you",
       "required": false
      }
     ],
     "submit": "Send the request"
    }
   ],
   "allowed": true,
   "student": "Eli",
   "sections": [
    {
     "rows": [],
     "empty": "Nothing to show for this class.",
     "title": "Kindergarten (period AM)"
    }
   ]
  },
  "d5000000-0000-0000-0000-000000000002/Registration": {
   "intro": "Register a child, or ask for another campus.",
   "screen": "Registration",
   "actions": [
    {
     "id": "move",
     "args": {
      "p_student": "d5000000-0000-0000-0000-000000000002"
     },
     "call": "ask_transfer",
     "done": "Sent. The answer comes back here.",
     "intro": "Nothing changes until you say yes to an offer. The district's rules are on this screen.",
     "label": "Ask for another campus",
     "fields": [
      {
       "arg": "p_year",
       "kind": "choice",
       "name": "p_year",
       "label": "School year",
       "options": [
        {
         "label": "2026-27",
         "value": "da000000-0000-0000-0000-000000000001"
        },
        {
         "label": "2027-28",
         "value": "da000000-0000-0000-0000-000000000002"
        }
       ],
       "required": true
      },
      {
       "arg": "p_campus",
       "kind": "choice",
       "name": "p_campus",
       "label": "Campus you are asking for",
       "options": [
        {
         "label": "Cypress Creek Elementary",
         "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a"
        },
        {
         "label": "Founders High",
         "value": "99fec84f-2cb4-4784-8138-863c17516717"
        },
        {
         "label": "Lakeview Middle",
         "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3"
        },
        {
         "label": "Riverbend Elementary",
         "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
        }
       ],
       "required": true
      },
      {
       "arg": "p_reason",
       "help": "Only the people who decide can open what you write, and each opening is recorded.",
       "kind": "long",
       "name": "p_reason",
       "label": "Why you are asking",
       "required": true
      }
     ],
     "submit": "Send the request"
    }
   ],
   "allowed": true,
   "private": true,
   "student": "Eli",
   "sections": [
    {
     "rows": [],
     "empty": "Nothing here. Online registration isn't open right now.",
     "title": "Registration"
    },
    {
     "rows": [],
     "empty": "You haven't asked for another campus.",
     "title": "Another campus"
    },
    {
     "text": "Demo rules, written for this sample district. A family may ask once a year for another campus. Seats go to the campus's own families first. A transfer lasts one school year.",
     "title": "The district's rules for transfers"
    }
   ]
  },
  "d5000000-0000-0000-0000-000000000002/Family": {
   "intro": "The adults on file for this student, and family you invited.",
   "screen": "Family",
   "actions": [
    {
     "id": "invite",
     "args": {
      "p_scopes": [],
      "p_student": "d5000000-0000-0000-0000-000000000002"
     },
     "call": "invite_family",
     "done": "Invited. The link is good for {expires_in_days} days.",
     "intro": "Choose what they can see. You can change or remove this any time. It never changes a parent's own rights.",
     "label": "Invite family",
     "fields": [
      {
       "arg": "p_email",
       "kind": "email",
       "name": "p_email",
       "label": "Their email",
       "required": true
      },
      {
       "arg": "p_relationship",
       "help": "Grandparent, sitter, tutor and so on",
       "kind": "text",
       "name": "p_relationship",
       "label": "How they are related",
       "required": true
      },
      {
       "as": "flag",
       "arg": "p_scopes",
       "item": "grades",
       "kind": "yesno",
       "name": "grades",
       "label": "Grades",
       "value": "No",
       "required": false
      },
      {
       "as": "flag",
       "arg": "p_scopes",
       "item": "attendance",
       "kind": "yesno",
       "name": "attendance",
       "label": "Attendance",
       "value": "No",
       "required": false
      },
      {
       "as": "flag",
       "arg": "p_scopes",
       "item": "fees_view",
       "kind": "yesno",
       "name": "fees_view",
       "label": "See fees and lunch",
       "value": "No",
       "required": false
      },
      {
       "as": "flag",
       "arg": "p_scopes",
       "item": "fees_pay",
       "kind": "yesno",
       "name": "fees_pay",
       "label": "Pay fees and lunch",
       "value": "No",
       "required": false
      },
      {
       "as": "flag",
       "arg": "p_scopes",
       "item": "discipline",
       "kind": "yesno",
       "name": "discipline",
       "label": "Discipline",
       "value": "No",
       "required": false
      },
      {
       "as": "flag",
       "arg": "p_scopes",
       "item": "messages",
       "kind": "yesno",
       "name": "messages",
       "label": "Messages with teachers",
       "value": "No",
       "required": false
      },
      {
       "as": "flag",
       "arg": "p_scopes",
       "item": "transportation",
       "kind": "yesno",
       "name": "transportation",
       "label": "Bus",
       "value": "No",
       "required": false
      }
     ],
     "submit": "Send the invitation"
    }
   ],
   "allowed": true,
   "private": true,
   "student": "Eli",
   "sections": [
    {
     "rows": [
      {
       "id": "d6000000-0000-0000-0000-000000000001",
       "facts": [
        [
         "Email",
         "maria.rivera@demo.example"
        ],
        [
         "Phone",
         "281-555-0101"
        ],
        [
         "Address",
         "410 Demo Lane"
        ]
       ],
       "title": "Maria Rivera",
       "detail": "Parent · Primary"
      },
      {
       "id": "d6000000-0000-0000-0000-000000000002",
       "facts": [],
       "title": "Daniel Rivera",
       "detail": "Parent"
      }
     ],
     "title": "On file",
     "footer": "The campus office keeps this list. Ask them to change it."
    },
    {
     "rows": [],
     "empty": "No one yet.",
     "title": "Family you invited"
    },
    {
     "rows": [],
     "empty": "No invitations are waiting.",
     "title": "Waiting for an answer"
    }
   ]
  },
  "d5000000-0000-0000-0000-000000000001/Home": {
   "intro": "Grade 3 at Riverbend Elementary (demo).",
   "tiles": [
    {
     "open": {
      "screen": "Messages"
     },
     "tone": "warn",
     "label": "New messages",
     "value": "1"
    },
    {
     "open": {
      "screen": "Grades"
     },
     "tone": "bad",
     "label": "Missing work",
     "value": "2"
    },
    {
     "open": {
      "screen": "Fees and lunch"
     },
     "tone": "warn",
     "label": "Owed",
     "value": "$16.50"
    },
    {
     "open": {
      "screen": "Fees and lunch"
     },
     "label": "Lunch account",
     "value": "$18.50"
    }
   ],
   "title": "Mia",
   "screen": "Home",
   "allowed": true,
   "private": true,
   "student": "Mia",
   "sections": [
    {
     "rows": [
      {
       "id": "missing",
       "open": {
        "screen": "Grades"
       },
       "tone": "warn",
       "title": "2 assignments are missing",
       "detail": "See which under Grades",
       "status": "Needs you"
      },
      {
       "id": "f7600000-0000-0000-0000-000000000001",
       "open": {
        "screen": "Forms"
       },
       "tone": "warn",
       "title": "Answer: Grade 3 science museum trip",
       "detail": "Riverbend Elementary · By Fri, Jan 1",
       "status": "Needs you"
      },
      {
       "id": "70ebfae5-593b-4d38-b61e-06792d292b5d",
       "open": {
        "screen": "Books and devices"
       },
       "tone": "warn",
       "title": "Bring back: Library book: Rivers of the Gulf Coast (demo)",
       "detail": "Was due Mon, Dec 14",
       "status": "Past due"
      }
     ],
     "empty": "Nothing needs you right now.",
     "title": "Needs you"
    },
    {
     "rows": [
      {
       "id": "day-2026-12-21",
       "title": "Winter break",
       "detail": "Mon, Dec 21 to Fri, Jan 1",
       "status": "No school"
      },
      {
       "id": "7c969f37-7843-49ae-8243-26c9e47100ee",
       "open": {
        "ref": "7c969f37-7843-49ae-8243-26c9e47100ee",
        "screen": "Work"
       },
       "title": "Fractions check",
       "detail": "Math, Grade 3 (period 1) · Due Sat, Dec 26, 4:00 PM",
       "status": "Not started"
      },
      {
       "id": "61337ad3-6676-4abf-8b2c-41e0020b0f5c",
       "open": {
        "ref": "61337ad3-6676-4abf-8b2c-41e0020b0f5c",
        "screen": "Work"
       },
       "title": "Project check-in",
       "detail": "Math, Grade 3 (period 1) · Due Mon, Dec 28, 4:00 PM",
       "status": "Turned in"
      },
      {
       "id": "caab43bb-701e-446e-8d31-710a54e95838",
       "open": {
        "ref": "caab43bb-701e-446e-8d31-710a54e95838",
        "screen": "Work"
       },
       "title": "Project check-in",
       "detail": "Reading, Grade 3 (period 2) · Due Mon, Dec 28, 4:00 PM",
       "status": "Turned in"
      },
      {
       "id": "26df129a-cb5b-4771-b737-0f05d49a0429",
       "open": {
        "ref": "26df129a-cb5b-4771-b737-0f05d49a0429",
        "screen": "Work"
       },
       "title": "Extra practice: number lines",
       "detail": "Math, Grade 3 (period 1) · Due Mon, Dec 28, 4:00 PM",
       "status": "Not started"
      },
      {
       "id": "gp-9621cb28-6f03-4041-b0e0-feb6ceca3910",
       "title": "Second nine weeks ends",
       "detail": "Wed, Dec 30",
       "status": "Grades"
      },
      {
       "id": "3feb817a-7f1f-42a0-a30e-18f1bb17cd8e",
       "open": {
        "ref": "3feb817a-7f1f-42a0-a30e-18f1bb17cd8e",
        "screen": "Work"
       },
       "title": "Fraction poster",
       "detail": "Math, Grade 3 (period 1) · Due Wed, Dec 30, 4:00 PM",
       "status": "Turned in"
      },
      {
       "id": "3b208b7e-9130-4ea2-801d-3e866711f711",
       "title": "Winter band concert",
       "detail": "Wed, Dec 30, 6:30 PM · Auditorium",
       "status": "Fine arts"
      }
     ],
     "empty": "Nothing on the calendar.",
     "title": "Next two weeks",
     "footer": "The whole calendar is under Calendar."
    }
   ]
  },
  "d5000000-0000-0000-0000-000000000001/Grades": {
   "note": "The school keeps the last day a student opened each class here. It never keeps what was opened or for how long. Teachers and campus leaders can see the day. It is deleted when the term ends.",
   "intro": "Mia's classes. Open one to see the work. 2 pieces of work are missing.",
   "screen": "Grades",
   "allowed": true,
   "private": true,
   "student": "Mia",
   "sections": [
    {
     "rows": [
      {
       "id": "ce02dea9-01ba-4fd3-acac-eb25836e1beb",
       "open": {
        "ref": "ce02dea9-01ba-4fd3-acac-eb25836e1beb",
        "screen": "Class"
       },
       "title": "Math, Grade 3 (period 1)",
       "value": "83.2 B",
       "detail": "Demo Teacher · 4 pieces waiting to be graded"
      },
      {
       "id": "9a00619e-f533-460f-9107-fad57d34f8f0",
       "open": {
        "ref": "9a00619e-f533-460f-9107-fad57d34f8f0",
        "screen": "Class"
       },
       "title": "Reading, Grade 3 (period 2)",
       "value": "83.2 B",
       "detail": "Demo Teacher · 3 pieces waiting to be graded"
      }
     ],
     "empty": "No classes yet.",
     "title": "Classes",
     "footer": "Teachers have 7 days to grade work after it is due."
    },
    {
     "rows": [
      {
       "id": "2958de49-5709-463e-8372-97bfe30f571e",
       "open": {
        "ref": "2958de49-5709-463e-8372-97bfe30f571e",
        "screen": "Work"
       },
       "tone": "bad",
       "title": "Practice set 2",
       "detail": "Math, Grade 3 (period 1) · Due Sat, Dec 19, 4:00 PM",
       "status": "Missing"
      },
      {
       "id": "fb52b65f-83f8-448e-ac5f-f3f2038a7cac",
       "open": {
        "ref": "fb52b65f-83f8-448e-ac5f-f3f2038a7cac",
        "screen": "Work"
       },
       "tone": "bad",
       "title": "Practice set 2",
       "detail": "Reading, Grade 3 (period 2) · Due Sat, Dec 19, 4:00 PM",
       "status": "Missing"
      }
     ],
     "empty": "Nothing is missing.",
     "title": "Not turned in"
    }
   ]
  },
  "d5000000-0000-0000-0000-000000000001/Messages": {
   "intro": "Write to the people who teach Mia, and read what they send you.",
   "screen": "Messages",
   "actions": [
    {
     "id": "write",
     "args": {
      "p_mark": "{new}",
      "p_student": "d5000000-0000-0000-0000-000000000001"
     },
     "call": "write_to_teacher",
     "done": "Sent.",
     "intro": "For something urgent, such as who picks up your child today, call the campus office.",
     "label": "Write to a teacher",
     "style": "primary",
     "fields": [
      {
       "arg": "p_person",
       "kind": "choice",
       "name": "p_person",
       "label": "Teacher",
       "value": "d0000000-0000-0000-0000-000000000012",
       "options": [
        {
         "label": "Demo Teacher, Math, Grade 3 (period 1), Reading, Grade 3 (period 2)",
         "value": "d0000000-0000-0000-0000-000000000012"
        }
       ],
       "required": true
      },
      {
       "arg": "p_body",
       "kind": "long",
       "name": "p_body",
       "label": "Message",
       "required": true
      }
     ],
     "submit": "Send"
    }
   ],
   "allowed": true,
   "private": true,
   "student": "Mia",
   "sections": [
    {
     "rows": [
      {
       "id": "03b7df28-c59e-42fa-85e4-d42ac12eb9b5",
       "open": {
        "ref": "03b7df28-c59e-42fa-85e4-d42ac12eb9b5",
        "screen": "Messages"
       },
       "tone": "warn",
       "title": "Demo Teacher",
       "detail": "Tue, Dec 22, 8:17 PM",
       "status": "1 new"
      }
     ],
     "empty": "No messages yet.",
     "title": "Conversations",
     "footer": "Only you and the teacher see your conversation, and campus leaders if they need to. Another parent can't see it."
    }
   ]
  },
  "d5000000-0000-0000-0000-000000000001/Calendar": {
   "ref": "2026-12",
   "pick": {
    "ref": "2026-12",
    "label": "Month",
    "options": [
     {
      "label": "December 2026",
      "value": "2026-12"
     },
     {
      "label": "January 2027",
      "value": "2027-01"
     },
     {
      "label": "February 2027",
      "value": "2027-02"
     },
     {
      "label": "March 2027",
      "value": "2027-03"
     },
     {
      "label": "April 2027",
      "value": "2027-04"
     },
     {
      "label": "May 2027",
      "value": "2027-05"
     },
     {
      "label": "June 2027",
      "value": "2027-06"
     },
     {
      "label": "July 2027",
      "value": "2027-07"
     },
     {
      "label": "August 2027",
      "value": "2027-08"
     },
     {
      "label": "September 2027",
      "value": "2027-09"
     }
    ]
   },
   "intro": "Days off, events, games and work that is due.",
   "screen": "Calendar",
   "allowed": true,
   "private": true,
   "student": "Mia",
   "sections": [
    {
     "rows": [
      {
       "id": "day-2026-12-21",
       "title": "Winter break",
       "detail": "Mon, Dec 21 to Fri, Jan 1",
       "status": "No school"
      },
      {
       "id": "7c969f37-7843-49ae-8243-26c9e47100ee",
       "open": {
        "ref": "7c969f37-7843-49ae-8243-26c9e47100ee",
        "screen": "Work"
       },
       "title": "Fractions check",
       "detail": "Math, Grade 3 (period 1) · Due Sat, Dec 26, 4:00 PM",
       "status": "Not started"
      },
      {
       "id": "26df129a-cb5b-4771-b737-0f05d49a0429",
       "open": {
        "ref": "26df129a-cb5b-4771-b737-0f05d49a0429",
        "screen": "Work"
       },
       "title": "Extra practice: number lines",
       "detail": "Math, Grade 3 (period 1) · Due Mon, Dec 28, 4:00 PM",
       "status": "Not started"
      },
      {
       "id": "caab43bb-701e-446e-8d31-710a54e95838",
       "open": {
        "ref": "caab43bb-701e-446e-8d31-710a54e95838",
        "screen": "Work"
       },
       "title": "Project check-in",
       "detail": "Reading, Grade 3 (period 2) · Due Mon, Dec 28, 4:00 PM",
       "status": "Turned in"
      },
      {
       "id": "61337ad3-6676-4abf-8b2c-41e0020b0f5c",
       "open": {
        "ref": "61337ad3-6676-4abf-8b2c-41e0020b0f5c",
        "screen": "Work"
       },
       "title": "Project check-in",
       "detail": "Math, Grade 3 (period 1) · Due Mon, Dec 28, 4:00 PM",
       "status": "Turned in"
      },
      {
       "id": "gp-9621cb28-6f03-4041-b0e0-feb6ceca3910",
       "title": "Second nine weeks ends",
       "detail": "Wed, Dec 30",
       "status": "Grades"
      },
      {
       "id": "3feb817a-7f1f-42a0-a30e-18f1bb17cd8e",
       "open": {
        "ref": "3feb817a-7f1f-42a0-a30e-18f1bb17cd8e",
        "screen": "Work"
       },
       "title": "Fraction poster",
       "detail": "Math, Grade 3 (period 1) · Due Wed, Dec 30, 4:00 PM",
       "status": "Turned in"
      },
      {
       "id": "3b208b7e-9130-4ea2-801d-3e866711f711",
       "title": "Winter band concert",
       "detail": "Wed, Dec 30, 6:30 PM · Auditorium",
       "status": "Fine arts"
      }
     ],
     "empty": "Nothing on the calendar yet.",
     "title": "Today and the rest of December"
    }
   ]
  },
  "d5000000-0000-0000-0000-000000000001/Fees and lunch": {
   "note": "Payments here are practice. No card is asked for and no real money moves.",
   "intro": "What is owed, and what is in the lunch account.",
   "tiles": [
    {
     "tone": "warn",
     "label": "Owed",
     "value": "$16.50"
    },
    {
     "label": "Lunch account",
     "value": "$18.50",
     "detail": "As of Wed, Dec 23, 4:17 PM"
    }
   ],
   "screen": "Fees and lunch",
   "actions": [
    {
     "id": "all",
     "args": {
      "p_mark": "{new}",
      "p_charges": [
       "ec59282c-11ba-4486-b361-68ed03ff3ab8",
       "f7de1b72-51ce-4c9b-856c-4668f59090e9"
      ],
      "p_student": "d5000000-0000-0000-0000-000000000001"
     },
     "call": "start_family_payment",
     "done": "Check it, then pay.",
     "label": "Pay all of it, $16.50",
     "style": "primary",
     "fields": []
    },
    {
     "id": "lunch",
     "args": {
      "p_mark": "{new}",
      "p_charges": [],
      "p_student": "d5000000-0000-0000-0000-000000000001"
     },
     "call": "start_family_payment",
     "done": "Check it, then pay.",
     "label": "Add lunch money",
     "fields": [
      {
       "as": "number",
       "arg": "p_lunch",
       "help": "In dollars. You check it before you pay.",
       "kind": "number",
       "name": "p_lunch",
       "label": "How much",
       "value": "25",
       "required": true
      }
     ],
     "submit": "Next"
    }
   ],
   "allowed": true,
   "private": true,
   "student": "Mia",
   "sections": [
    {
     "rows": [
      {
       "id": "f7de1b72-51ce-4c9b-856c-4668f59090e9",
       "title": "Science museum trip",
       "value": "$12",
       "detail": "Fee · Due Thu, Dec 31",
       "actions": [
        {
         "id": "pay",
         "args": {
          "p_mark": "{new}",
          "p_charges": [
           "f7de1b72-51ce-4c9b-856c-4668f59090e9"
          ],
          "p_student": "d5000000-0000-0000-0000-000000000001"
         },
         "call": "start_family_payment",
         "done": "Check it, then pay.",
         "label": "Pay $12",
         "fields": []
        }
       ]
      },
      {
       "id": "ec59282c-11ba-4486-b361-68ed03ff3ab8",
       "title": "Library book, late",
       "value": "$4.50",
       "detail": "Fine · Due Mon, Jan 4",
       "actions": [
        {
         "id": "pay",
         "args": {
          "p_mark": "{new}",
          "p_charges": [
           "ec59282c-11ba-4486-b361-68ed03ff3ab8"
          ],
          "p_student": "d5000000-0000-0000-0000-000000000001"
         },
         "call": "start_family_payment",
         "done": "Check it, then pay.",
         "label": "Pay $4.50",
         "fields": []
        }
       ]
      }
     ],
     "empty": "Nothing is owed.",
     "title": "Owed now"
    },
    {
     "rows": [
      {
       "id": "6a832116-51f9-4ac8-8b09-18ac89983fb5",
       "facts": [
        [
         "Balance after",
         "$18.50"
        ]
       ],
       "title": "Balance from the lunch system",
       "value": "$18.50",
       "detail": "Wed, Dec 23, 4:17 PM"
      }
     ],
     "empty": "Nothing here yet.",
     "title": "Lunch account",
     "footer": "What was eaten each day isn't shown here."
    },
    {
     "rows": [
      {
       "id": "99c74034-57b8-4c37-bfdc-a4bbc2d8986e",
       "tone": "ok",
       "title": "Recorder for music",
       "value": "$6",
       "detail": "Mon, Nov 9 · Check at the campus",
       "status": "Paid"
      }
     ],
     "empty": "Nothing yet.",
     "title": "Paid or let go"
    }
   ]
  },
  "d5000000-0000-0000-0000-000000000001/Books and devices": {
   "intro": "What Mia has from school, and when it is due back.",
   "screen": "Books and devices",
   "allowed": true,
   "private": true,
   "student": "Mia",
   "sections": [
    {
     "rows": [
      {
       "id": "i2",
       "tone": "warn",
       "title": "Library book: Rivers of the Gulf Coast (demo)",
       "value": "Due Dec 14",
       "detail": "Book · LB-2204",
       "status": "Past due"
      },
      {
       "id": "i1",
       "title": "Grade 3 reader, volume 1 (demo)",
       "detail": "Book · BK-0302"
      }
     ],
     "empty": "Nothing is checked out.",
     "title": "Checked out"
    }
   ]
  },
  "d5000000-0000-0000-0000-000000000001/Attendance": {
   "intro": "Absences and tardies from the last four months.",
   "screen": "Attendance",
   "actions": [
    {
     "id": "note",
     "args": {
      "p_student": "d5000000-0000-0000-0000-000000000001"
     },
     "call": "report_absence",
     "done": "Sent to the campus.",
     "label": "Report an absence",
     "style": "primary",
     "fields": [
      {
       "arg": "p_from",
       "kind": "date",
       "name": "p_from",
       "label": "First day",
       "value": "2026-12-24",
       "required": true
      },
      {
       "arg": "p_to",
       "kind": "date",
       "name": "p_to",
       "label": "Last day, if more than one",
       "required": false
      },
      {
       "arg": "p_reason",
       "kind": "long",
       "name": "p_reason",
       "label": "Why",
       "required": true
      }
     ],
     "submit": "Send the note"
    }
   ],
   "allowed": true,
   "private": true,
   "student": "Mia",
   "sections": [
    {
     "rows": [
      {
       "id": "d1",
       "title": "Mon, Dec 7",
       "detail": "Tardy"
      },
      {
       "id": "d2",
       "title": "Wed, Oct 28",
       "detail": "Absent, excused",
       "status": "Excused"
      },
      {
       "id": "d3",
       "title": "Fri, Oct 16",
       "detail": "Absent, excused",
       "status": "Excused"
      }
     ],
     "empty": "No absences or tardies.",
     "title": "Days"
    },
    {
     "rows": [
      {
       "id": "n1",
       "title": "Fri, Dec 18",
       "status": "Received"
      },
      {
       "id": "n2",
       "tone": "ok",
       "title": "Thu, Dec 17",
       "status": "Accepted"
      }
     ],
     "empty": "None yet.",
     "title": "Notes you sent"
    }
   ]
  },
  "d5000000-0000-0000-0000-000000000001/Report cards": {
   "empty": "No report cards yet.",
   "intro": "Grades as they were posted at the end of each grading period.",
   "screen": "Report cards",
   "allowed": true,
   "private": true,
   "student": "Mia",
   "sections": [
    {
     "rows": [
      {
       "id": "31d83ba6-50f3-4a89-a76d-7e14e0361b44",
       "title": "Math, Grade 3",
       "value": "83",
       "detail": "Demo Teacher"
      },
      {
       "id": "db73d7a1-aecc-47a5-ad1f-ed79dbc29cc0",
       "title": "Reading, Grade 3",
       "value": "83",
       "detail": "Demo Teacher"
      }
     ],
     "empty": "No grades posted.",
     "title": "First nine weeks",
     "footer": "1 absence, 0 tardies."
    }
   ]
  },
  "d5000000-0000-0000-0000-000000000001/Notices": {
   "intro": "Notices about progress. Sign each one to say you received it.",
   "screen": "Notices",
   "allowed": true,
   "private": true,
   "student": "Mia",
   "sections": [
    {
     "read": true,
     "rows": [],
     "empty": "No notices.",
     "title": "Notices",
     "footer": "You can sign here, or sign a paper copy from the campus. Both count."
    }
   ]
  },
  "d5000000-0000-0000-0000-000000000001/Forms": {
   "intro": "Forms the school sent about this student.",
   "screen": "Forms",
   "allowed": true,
   "private": true,
   "student": "Mia",
   "sections": [
    {
     "read": true,
     "rows": [
      {
       "id": "f7600000-0000-0000-0000-000000000001",
       "body": "Our class is going to a science museum by school bus, and back before the end of the school day. (Demo)",
       "tone": "warn",
       "facts": [],
       "title": "Grade 3 science museum trip",
       "detail": "Riverbend Elementary · Answer by Fri, Jan 1",
       "status": "Needs you",
       "actions": [
        {
         "id": "yes",
         "args": {
          "p_form": "f7600000-0000-0000-0000-000000000001",
          "p_says": true,
          "p_answers": {},
          "p_student": "d5000000-0000-0000-0000-000000000001",
          "p_replaces": null
         },
         "call": "send_family_form",
         "done": "Sent. The school has your answer.",
         "intro": "My student may go on this trip. Some of these questions are private. Your answers are stored locked, and each time someone opens them it is recorded.",
         "label": "Say yes",
         "style": "primary",
         "fields": [
          {
           "arg": "p_answers.lunch",
           "kind": "choice",
           "name": "lunch",
           "blank": "omit",
           "label": "What will your student eat?",
           "options": [
            {
             "label": "School lunch",
             "value": "School lunch"
            },
            {
             "label": "Lunch from home",
             "value": "Lunch from home"
            }
           ],
           "required": true
          },
          {
           "arg": "p_answers.medicine",
           "kind": "yesno",
           "name": "medicine",
           "blank": "omit",
           "label": "Does your student need medicine during the trip?",
           "required": true
          },
          {
           "arg": "p_answers.medicine_what",
           "help": "The teacher and the principal read this.",
           "kind": "long",
           "name": "medicine_what",
           "when": {
            "is": "Yes",
            "field": "medicine"
           },
           "blank": "omit",
           "label": "What medicine, and when?",
           "required": true
          },
          {
           "arg": "p_answers.ride",
           "kind": "text",
           "name": "ride",
           "blank": "omit",
           "label": "A phone number for the day of the trip",
           "required": false
          }
         ],
         "submit": "Yes, send it"
        },
        {
         "id": "no",
         "args": {
          "p_form": "f7600000-0000-0000-0000-000000000001",
          "p_says": false,
          "p_answers": {},
          "p_student": "d5000000-0000-0000-0000-000000000001",
          "p_replaces": null
         },
         "call": "send_family_form",
         "done": "Sent. The school has your answer.",
         "label": "Say no",
         "fields": [],
         "confirm": "Send a no for this? \"My student may go on this trip.\""
        }
       ]
      }
     ],
     "empty": "No forms right now.",
     "title": "Forms to read and answer",
     "footer": "Your answer is a record, not a signature. If you change your mind, answer again. The school keeps both, with the dates. A form that asks for a file is answered at the campus office."
    }
   ]
  },
  "d5000000-0000-0000-0000-000000000001/Bus": {
   "intro": "Mia's bus today.",
   "screen": "Bus",
   "allowed": true,
   "private": true,
   "student": "Mia",
   "sections": [
    {
     "rows": [],
     "empty": "No bus is planned for this student today.",
     "title": "Today"
    }
   ]
  },
  "d5000000-0000-0000-0000-000000000001/Discipline": {
   "intro": "Anything from the last year. The campus can talk with you about any of it.",
   "screen": "Discipline",
   "allowed": true,
   "private": true,
   "student": "Mia",
   "sections": [
    {
     "rows": [],
     "empty": "Nothing on record.",
     "title": "Records"
    }
   ]
  },
  "d5000000-0000-0000-0000-000000000001/Teaching materials": {
   "intro": "TEC §26.006: you may review your student's teaching materials, in person and here. Tests not yet given and graded work aren't included. In person: During regular office hours, by appointment with the campus office",
   "screen": "Teaching materials",
   "search": {
    "q": null,
    "prompt": "Search the materials"
   },
   "actions": [
    {
     "id": "ask",
     "args": {
      "p_student": "d5000000-0000-0000-0000-000000000001"
     },
     "call": "request_material_review",
     "done": "Sent. Your request is number {request_no}.",
     "label": "Ask for a review",
     "fields": [
      {
       "arg": "p_subject",
       "kind": "choice",
       "name": "p_subject",
       "label": "Subject",
       "options": [
        {
         "label": "Mathematics",
         "value": "Mathematics"
        },
        {
         "label": "Reading",
         "value": "Reading"
        }
       ],
       "required": true
      },
      {
       "arg": "p_reason",
       "kind": "long",
       "name": "p_reason",
       "label": "What concerns you",
       "required": false
      }
     ],
     "submit": "Send the request"
    }
   ],
   "allowed": true,
   "student": "Mia",
   "sections": [
    {
     "rows": [
      {
       "id": "aace8de6-0730-4d5b-b5a9-f5a6d014bd82",
       "body": "Objective, materials, steps and checks for understanding. (Synthetic demo text.)",
       "link": "https://drive.demo.example/regrouping-with-base-ten-blocks",
       "title": "Regrouping with base-ten blocks",
       "detail": "A hands-on lesson on regrouping in addition and subtraction within 1,000 (synthetic).",
       "link_label": "Open the material"
      }
     ],
     "empty": "Nothing to show for this class.",
     "title": "Math, Grade 3 (period 1)"
    },
    {
     "rows": [],
     "empty": "Nothing to show for this class.",
     "title": "Reading, Grade 3 (period 2)"
    }
   ]
  },
  "d5000000-0000-0000-0000-000000000001/Registration": {
   "intro": "Register a child, or ask for another campus.",
   "screen": "Registration",
   "actions": [
    {
     "id": "move",
     "args": {
      "p_student": "d5000000-0000-0000-0000-000000000001"
     },
     "call": "ask_transfer",
     "done": "Sent. The answer comes back here.",
     "intro": "Nothing changes until you say yes to an offer. The district's rules are on this screen.",
     "label": "Ask for another campus",
     "fields": [
      {
       "arg": "p_year",
       "kind": "choice",
       "name": "p_year",
       "label": "School year",
       "options": [
        {
         "label": "2026-27",
         "value": "da000000-0000-0000-0000-000000000001"
        },
        {
         "label": "2027-28",
         "value": "da000000-0000-0000-0000-000000000002"
        }
       ],
       "required": true
      },
      {
       "arg": "p_campus",
       "kind": "choice",
       "name": "p_campus",
       "label": "Campus you are asking for",
       "options": [
        {
         "label": "Cypress Creek Elementary",
         "value": "3283ff05-984b-4b2c-88f0-7b6ea8765e6a"
        },
        {
         "label": "Founders High",
         "value": "99fec84f-2cb4-4784-8138-863c17516717"
        },
        {
         "label": "Lakeview Middle",
         "value": "c4338554-2c0d-4107-8969-d8a1cc5107d3"
        },
        {
         "label": "Riverbend Elementary",
         "value": "03c57036-50b7-4809-885e-6fb75251d2f3"
        }
       ],
       "required": true
      },
      {
       "arg": "p_reason",
       "help": "Only the people who decide can open what you write, and each opening is recorded.",
       "kind": "long",
       "name": "p_reason",
       "label": "Why you are asking",
       "required": true
      }
     ],
     "submit": "Send the request"
    }
   ],
   "allowed": true,
   "private": true,
   "student": "Mia",
   "sections": [
    {
     "rows": [],
     "empty": "Nothing here. Online registration isn't open right now.",
     "title": "Registration"
    },
    {
     "rows": [],
     "empty": "You haven't asked for another campus.",
     "title": "Another campus"
    },
    {
     "text": "Demo rules, written for this sample district. A family may ask once a year for another campus. Seats go to the campus's own families first. A transfer lasts one school year.",
     "title": "The district's rules for transfers"
    }
   ]
  },
  "d5000000-0000-0000-0000-000000000001/Family": {
   "intro": "The adults on file for this student, and family you invited.",
   "screen": "Family",
   "actions": [
    {
     "id": "invite",
     "args": {
      "p_scopes": [],
      "p_student": "d5000000-0000-0000-0000-000000000001"
     },
     "call": "invite_family",
     "done": "Invited. The link is good for {expires_in_days} days.",
     "intro": "Choose what they can see. You can change or remove this any time. It never changes a parent's own rights.",
     "label": "Invite family",
     "fields": [
      {
       "arg": "p_email",
       "kind": "email",
       "name": "p_email",
       "label": "Their email",
       "required": true
      },
      {
       "arg": "p_relationship",
       "help": "Grandparent, sitter, tutor and so on",
       "kind": "text",
       "name": "p_relationship",
       "label": "How they are related",
       "required": true
      },
      {
       "as": "flag",
       "arg": "p_scopes",
       "item": "grades",
       "kind": "yesno",
       "name": "grades",
       "label": "Grades",
       "value": "No",
       "required": false
      },
      {
       "as": "flag",
       "arg": "p_scopes",
       "item": "attendance",
       "kind": "yesno",
       "name": "attendance",
       "label": "Attendance",
       "value": "No",
       "required": false
      },
      {
       "as": "flag",
       "arg": "p_scopes",
       "item": "fees_view",
       "kind": "yesno",
       "name": "fees_view",
       "label": "See fees and lunch",
       "value": "No",
       "required": false
      },
      {
       "as": "flag",
       "arg": "p_scopes",
       "item": "fees_pay",
       "kind": "yesno",
       "name": "fees_pay",
       "label": "Pay fees and lunch",
       "value": "No",
       "required": false
      },
      {
       "as": "flag",
       "arg": "p_scopes",
       "item": "discipline",
       "kind": "yesno",
       "name": "discipline",
       "label": "Discipline",
       "value": "No",
       "required": false
      },
      {
       "as": "flag",
       "arg": "p_scopes",
       "item": "messages",
       "kind": "yesno",
       "name": "messages",
       "label": "Messages with teachers",
       "value": "No",
       "required": false
      },
      {
       "as": "flag",
       "arg": "p_scopes",
       "item": "transportation",
       "kind": "yesno",
       "name": "transportation",
       "label": "Bus",
       "value": "No",
       "required": false
      }
     ],
     "submit": "Send the invitation"
    }
   ],
   "allowed": true,
   "private": true,
   "student": "Mia",
   "sections": [
    {
     "rows": [
      {
       "id": "d6000000-0000-0000-0000-000000000001",
       "facts": [
        [
         "Email",
         "maria.rivera@demo.example"
        ],
        [
         "Phone",
         "281-555-0101"
        ],
        [
         "Address",
         "410 Demo Lane"
        ]
       ],
       "title": "Maria Rivera",
       "detail": "Parent · Primary"
      },
      {
       "id": "d6000000-0000-0000-0000-000000000002",
       "facts": [],
       "title": "Daniel Rivera",
       "detail": "Parent"
      }
     ],
     "title": "On file",
     "footer": "The campus office keeps this list. Ask them to change it."
    },
    {
     "rows": [
      {
       "id": "d8000000-0000-0000-0000-000000000002",
       "title": "Rosa Rivera",
       "detail": "Grades, Attendance",
       "actions": [
        {
         "id": "change",
         "args": {
          "p_grant": "d8000000-0000-0000-0000-000000000002",
          "p_scopes": []
         },
         "call": "change_family_access",
         "done": "Saved.",
         "intro": "With every answer on No, they can't see anything any more.",
         "label": "Change what they see",
         "fields": [
          {
           "as": "flag",
           "arg": "p_scopes",
           "item": "grades",
           "kind": "yesno",
           "name": "grades",
           "label": "Grades",
           "value": "Yes",
           "required": false
          },
          {
           "as": "flag",
           "arg": "p_scopes",
           "item": "attendance",
           "kind": "yesno",
           "name": "attendance",
           "label": "Attendance",
           "value": "Yes",
           "required": false
          },
          {
           "as": "flag",
           "arg": "p_scopes",
           "item": "fees_view",
           "kind": "yesno",
           "name": "fees_view",
           "label": "See fees and lunch",
           "value": "No",
           "required": false
          },
          {
           "as": "flag",
           "arg": "p_scopes",
           "item": "fees_pay",
           "kind": "yesno",
           "name": "fees_pay",
           "label": "Pay fees and lunch",
           "value": "No",
           "required": false
          },
          {
           "as": "flag",
           "arg": "p_scopes",
           "item": "discipline",
           "kind": "yesno",
           "name": "discipline",
           "label": "Discipline",
           "value": "No",
           "required": false
          },
          {
           "as": "flag",
           "arg": "p_scopes",
           "item": "messages",
           "kind": "yesno",
           "name": "messages",
           "label": "Messages with teachers",
           "value": "No",
           "required": false
          },
          {
           "as": "flag",
           "arg": "p_scopes",
           "item": "transportation",
           "kind": "yesno",
           "name": "transportation",
           "label": "Bus",
           "value": "No",
           "required": false
          }
         ]
        },
        {
         "id": "remove",
         "args": {
          "p_grant": "d8000000-0000-0000-0000-000000000002",
          "p_scopes": []
         },
         "call": "change_family_access",
         "done": "Removed.",
         "label": "Remove them",
         "style": "destructive",
         "fields": [],
         "confirm": "Remove this person? They stop seeing anything at once."
        }
       ]
      }
     ],
     "empty": "No one yet.",
     "title": "Family you invited"
    },
    {
     "rows": [],
     "empty": "No invitations are waiting.",
     "title": "Waiting for an answer"
    }
   ]
  },
  "School news": {
   "intro": "What the district and your campuses sent to every family.",
   "screen": "School news",
   "allowed": true,
   "sections": [
    {
     "read": true,
     "rows": [],
     "empty": "Nothing yet.",
     "title": "Newest first"
    }
   ]
  },
  "Class notices": {
   "intro": "What is new with your children's work, and what we tell you about.",
   "screen": "Class notices",
   "actions": [
    {
     "id": "choose",
     "args": {
      "p_as": "family"
     },
     "call": "save_class_notices",
     "done": "Saved.",
     "intro": "However much happens, you get one notice at a time.",
     "label": "Change what we tell you",
     "style": "primary",
     "fields": [
      {
       "arg": "p_missing",
       "help": "Something was due and not turned in.",
       "kind": "choice",
       "name": "p_missing",
       "label": "Missing work",
       "value": "weekly",
       "options": [
        {
         "label": "Don't tell me",
         "value": "off"
        },
        {
         "label": "Once a day, in the afternoon",
         "value": "daily"
        },
        {
         "label": "Once a week, on Friday",
         "value": "weekly"
        }
       ],
       "required": true
      },
      {
       "arg": "p_grade_in",
       "help": "A teacher graded something and you can see it.",
       "kind": "choice",
       "name": "p_grade_in",
       "label": "A grade is in",
       "value": "weekly",
       "options": [
        {
         "label": "Don't tell me",
         "value": "off"
        },
        {
         "label": "Soon after it happens",
         "value": "now"
        },
        {
         "label": "Once a day, in the afternoon",
         "value": "daily"
        },
        {
         "label": "Once a week, on Friday",
         "value": "weekly"
        }
       ],
       "required": true
      },
      {
       "as": "bool",
       "arg": "p_email",
       "kind": "yesno",
       "name": "p_email",
       "label": "By email",
       "value": "Yes",
       "required": false
      },
      {
       "as": "bool",
       "arg": "p_push",
       "kind": "yesno",
       "name": "p_push",
       "label": "On your phone or this browser",
       "value": "Yes",
       "required": false
      },
      {
       "arg": "p_quiet_from",
       "kind": "choice",
       "name": "p_quiet_from",
       "label": "Quiet hours start",
       "value": "21:00",
       "options": [
        {
         "label": "12:00 AM",
         "value": "00:00"
        },
        {
         "label": "1:00 AM",
         "value": "01:00"
        },
        {
         "label": "2:00 AM",
         "value": "02:00"
        },
        {
         "label": "3:00 AM",
         "value": "03:00"
        },
        {
         "label": "4:00 AM",
         "value": "04:00"
        },
        {
         "label": "5:00 AM",
         "value": "05:00"
        },
        {
         "label": "6:00 AM",
         "value": "06:00"
        },
        {
         "label": "7:00 AM",
         "value": "07:00"
        },
        {
         "label": "8:00 AM",
         "value": "08:00"
        },
        {
         "label": "9:00 AM",
         "value": "09:00"
        },
        {
         "label": "10:00 AM",
         "value": "10:00"
        },
        {
         "label": "11:00 AM",
         "value": "11:00"
        },
        {
         "label": "12:00 PM",
         "value": "12:00"
        },
        {
         "label": "1:00 PM",
         "value": "13:00"
        },
        {
         "label": "9:00 PM",
         "value": "21:00"
        }
       ],
       "required": false
      },
      {
       "arg": "p_quiet_to",
       "kind": "choice",
       "name": "p_quiet_to",
       "label": "Quiet hours end",
       "value": "06:00",
       "options": [
        {
         "label": "12:00 AM",
         "value": "00:00"
        },
        {
         "label": "1:00 AM",
         "value": "01:00"
        },
        {
         "label": "2:00 AM",
         "value": "02:00"
        },
        {
         "label": "3:00 AM",
         "value": "03:00"
        },
        {
         "label": "4:00 AM",
         "value": "04:00"
        },
        {
         "label": "5:00 AM",
         "value": "05:00"
        },
        {
         "label": "6:00 AM",
         "value": "06:00"
        },
        {
         "label": "7:00 AM",
         "value": "07:00"
        },
        {
         "label": "8:00 AM",
         "value": "08:00"
        },
        {
         "label": "9:00 AM",
         "value": "09:00"
        },
        {
         "label": "10:00 AM",
         "value": "10:00"
        },
        {
         "label": "11:00 AM",
         "value": "11:00"
        },
        {
         "label": "12:00 PM",
         "value": "12:00"
        },
        {
         "label": "1:00 PM",
         "value": "13:00"
        }
       ],
       "required": false
      }
     ],
     "submit": "Save"
    }
   ],
   "allowed": true,
   "private": true,
   "sections": [
    {
     "rows": [
      {
       "id": "de680000-0000-0000-0000-000000000003",
       "tone": "warn",
       "title": "Missing work: 1. New grades: 3.",
       "detail": "Sun, Dec 20, 4:15 PM",
       "status": "New"
      },
      {
       "id": "de680000-0000-0000-0000-000000000004",
       "title": "New grades: 2.",
       "detail": "Sun, Dec 13, 4:15 PM"
      }
     ],
     "empty": "Nothing yet.",
     "title": "Lately"
    },
    {
     "rows": [
      {
       "id": "missing",
       "title": "Missing work",
       "value": "Once a week, on Friday",
       "detail": "Something was due and not turned in."
      },
      {
       "id": "grade_in",
       "title": "A grade is in",
       "value": "Once a week, on Friday",
       "detail": "A teacher graded something and you can see it."
      },
      {
       "id": "email",
       "title": "By email",
       "value": "Yes",
       "detail": "One short email. It says only that there is something new."
      },
      {
       "id": "quiet",
       "title": "Quiet hours",
       "value": "9:00 PM to 6:00 AM",
       "detail": "Nothing is sent then. What happens waits until they end."
      },
      {
       "id": "push",
       "title": "On your phone or this browser",
       "value": "Yes",
       "detail": "After you turn notices on there. The phone looks for news now and then, so it can come late."
      }
     ],
     "empty": "Nothing.",
     "title": "What we tell you",
     "footer": "An email or a notice on a phone never names a student, a grade or an amount."
    }
   ]
  },
  "d5000000-0000-0000-0000-000000000002/Class": {
   "ref": "84c7f37f-9fe6-4403-8bba-46133d87105c",
   "back": {
    "label": "Grades",
    "screen": "Grades"
   },
   "note": "The school keeps the last day a student opened this class here, now December 21. It never keeps what was opened or for how long. Teachers and campus leaders can see the day. It is deleted when the term ends.",
   "intro": "Taught by Lena Ortiz (synthetic). 1 piece of work is missing.",
   "tiles": [
    {
     "label": "Average",
     "value": "83.2 B"
    },
    {
     "label": "Waiting to be graded",
     "value": "2"
    }
   ],
   "title": "Kindergarten (period AM)",
   "screen": "Class",
   "allowed": true,
   "private": true,
   "student": "Eli",
   "sections": [
    {
     "rows": [
      {
       "id": "b7613f3d-e4ae-4e6c-8e9c-bda67466ecfe",
       "open": {
        "ref": "b7613f3d-e4ae-4e6c-8e9c-bda67466ecfe",
        "screen": "Work"
       },
       "title": "Project check-in",
       "detail": "Due Mon, Dec 28, 4:00 PM",
       "status": "Turned in"
      },
      {
       "id": "befb94d9-fe02-4cc6-b514-2edd80c2eee3",
       "open": {
        "ref": "befb94d9-fe02-4cc6-b514-2edd80c2eee3",
        "screen": "Work"
       },
       "tone": "bad",
       "title": "Practice set 2",
       "detail": "Due Sat, Dec 19, 4:00 PM",
       "status": "Missing"
      },
      {
       "id": "d0318d86-273a-4a54-bc1a-036f02607a5f",
       "open": {
        "ref": "d0318d86-273a-4a54-bc1a-036f02607a5f",
        "screen": "Work"
       },
       "title": "Paper quiz",
       "detail": "Due Mon, Dec 14, 4:00 PM",
       "status": "Not graded yet"
      },
      {
       "id": "b4165166-8e24-49dc-80a9-63e56a54360e",
       "open": {
        "ref": "b4165166-8e24-49dc-80a9-63e56a54360e",
        "screen": "Work"
       },
       "tone": "ok",
       "title": "Unit quiz",
       "value": "41 of 50",
       "detail": "Due Fri, Dec 11, 4:00 PM",
       "status": "Graded"
      },
      {
       "id": "ee42681e-7b3f-4a09-988b-db3a45f91e99",
       "open": {
        "ref": "ee42681e-7b3f-4a09-988b-db3a45f91e99",
        "screen": "Work"
       },
       "tone": "ok",
       "title": "Practice set 1",
       "value": "17 of 20",
       "detail": "Due Thu, Dec 3, 4:00 PM",
       "status": "Graded"
      }
     ],
     "empty": "No work yet.",
     "title": "Work"
    }
   ]
  },
  "d5000000-0000-0000-0000-000000000002/Work": {
   "ref": "b7613f3d-e4ae-4e6c-8e9c-bda67466ecfe",
   "back": {
    "label": "Grades",
    "screen": "Grades"
   },
   "intro": "Kindergarten (period AM). Due Mon, Dec 28, 4:00 PM.",
   "tiles": [
    {
     "label": "Where it stands",
     "value": "Turned in"
    },
    {
     "label": "Points",
     "value": "20"
    }
   ],
   "title": "Project check-in",
   "screen": "Work",
   "allowed": true,
   "private": true,
   "student": "Eli",
   "sections": [
    {
     "read": true,
     "rows": [
      {
       "id": "todo",
       "body": "Demo assignment (synthetic).",
       "title": "Project check-in"
      }
     ],
     "empty": "No directions were written.",
     "title": "What to do"
    },
    {
     "read": true,
     "rows": [
      {
       "id": "work",
       "body": "Demo work turned in early (synthetic).",
       "facts": [],
       "title": "Turned in Mon, Dec 21, 4:17 PM"
      }
     ],
     "title": "What was turned in"
    }
   ]
  }
 }
};
export const STUDENT = {
 "app": {
  "name": "Ben",
  "grade": "10",
  "campus": "Founders High (demo)",
  "allowed": true,
  "screens": [
   {
    "screen": "To do",
    "symbol": "checklist"
   },
   {
    "screen": "Classes",
    "symbol": "graduationcap"
   },
   {
    "screen": "Calendar",
    "symbol": "calendar"
   },
   {
    "screen": "Class notices",
    "symbol": "bell"
   },
   {
    "screen": "Books and devices",
    "symbol": "books.vertical"
   }
  ],
  "district": "Demo ISD",
  "registered": true
 },
 "screens": {
  "To do": {
   "intro": "What is due, and what is coming.",
   "tiles": [
    {
     "tone": "bad",
     "label": "Missing",
     "value": "1"
    },
    {
     "label": "Due this week",
     "value": "2"
    }
   ],
   "title": "Hello, Ben",
   "screen": "To do",
   "allowed": true,
   "private": true,
   "sections": [
    {
     "rows": [
      {
       "id": "085cc872-3696-42be-b828-a749bc9dceff",
       "open": {
        "ref": "085cc872-3696-42be-b828-a749bc9dceff",
        "screen": "Work"
       },
       "tone": "bad",
       "title": "Practice set 2",
       "detail": "Biology (period 4) · Due Sat, Dec 19, 4:00 PM",
       "status": "Missing"
      },
      {
       "id": "45059d27-3328-4600-b4be-d9734dfce2e2",
       "open": {
        "ref": "45059d27-3328-4600-b4be-d9734dfce2e2",
        "screen": "Work"
       },
       "title": "Project check-in",
       "detail": "U.S. History (period 1) · Due Mon, Dec 28, 4:00 PM",
       "status": "Not started"
      },
      {
       "id": "25408b21-e9c1-4497-8795-7d840ab53a8d",
       "open": {
        "ref": "25408b21-e9c1-4497-8795-7d840ab53a8d",
        "screen": "Work"
       },
       "title": "Cells: quick check",
       "detail": "Biology (period 4) · Due Tue, Dec 29, 4:00 PM",
       "status": "Not started"
      }
     ],
     "empty": "Nothing to turn in right now.",
     "title": "Do next"
    },
    {
     "rows": [
      {
       "id": "68f9ba12-d60f-4bc3-a73c-22470b31ff23",
       "open": {
        "screen": "Books and devices"
       },
       "tone": "warn",
       "title": "Library book: Rivers of the Gulf Coast (demo)",
       "detail": "Due Sun, Dec 20",
       "status": "Past due"
      },
      {
       "id": "19785ec8-36a3-45c1-b3f5-2b7b1a271010",
       "open": {
        "screen": "Books and devices"
       },
       "title": "Biology, student book (demo)",
       "detail": "Due Mon, Dec 28"
      }
     ],
     "empty": "Nothing here.",
     "title": "Bring back"
    },
    {
     "rows": [
      {
       "id": "4763c3e2-05d3-4ffe-af02-a9ad47284d39",
       "open": {
        "ref": "4763c3e2-05d3-4ffe-af02-a9ad47284d39",
        "screen": "Work"
       },
       "tone": "ok",
       "title": "Practice set 2",
       "value": "18 of 20",
       "detail": "U.S. History (period 1) · Due Sat, Dec 19, 4:00 PM",
       "status": "Graded"
      },
      {
       "id": "de2471e1-a503-4ab9-b835-525557091ec0",
       "open": {
        "ref": "de2471e1-a503-4ab9-b835-525557091ec0",
        "screen": "Work"
       },
       "tone": "ok",
       "title": "Unit quiz",
       "value": "22 of 50",
       "detail": "Biology (period 4) · Due Fri, Dec 11, 4:00 PM",
       "status": "Graded"
      },
      {
       "id": "a5329914-f482-4698-901e-167800fbd879",
       "open": {
        "ref": "a5329914-f482-4698-901e-167800fbd879",
        "screen": "Work"
       },
       "tone": "ok",
       "title": "Unit quiz",
       "value": "42 of 50",
       "detail": "U.S. History (period 1) · Due Fri, Dec 11, 4:00 PM",
       "status": "Graded"
      },
      {
       "id": "cbf55a7a-307a-422e-936f-5c17b8db9458",
       "open": {
        "ref": "cbf55a7a-307a-422e-936f-5c17b8db9458",
        "screen": "Work"
       },
       "tone": "ok",
       "title": "Practice set 1",
       "value": "10 of 20",
       "detail": "Biology (period 4) · Due Thu, Dec 3, 4:00 PM",
       "status": "Graded"
      },
      {
       "id": "60e76e42-c848-491c-abdb-4074f29dff0e",
       "open": {
        "ref": "60e76e42-c848-491c-abdb-4074f29dff0e",
        "screen": "Work"
       },
       "tone": "ok",
       "title": "Practice set 1",
       "value": "18 of 20",
       "detail": "U.S. History (period 1) · Due Thu, Dec 3, 4:00 PM",
       "status": "Graded"
      }
     ],
     "empty": "Nothing graded yet.",
     "title": "Graded lately"
    },
    {
     "rows": [
      {
       "id": "day-2026-12-21",
       "title": "Winter break",
       "detail": "Mon, Dec 21 to Fri, Jan 1",
       "status": "No school"
      },
      {
       "id": "gp-9621cb28-6f03-4041-b0e0-feb6ceca3910",
       "title": "Second nine weeks ends",
       "detail": "Wed, Dec 30",
       "status": "Grades"
      },
      {
       "id": "3b208b7e-9130-4ea2-801d-3e866711f711",
       "title": "Winter band concert",
       "detail": "Wed, Dec 30, 6:30 PM · Auditorium",
       "status": "Fine arts"
      },
      {
       "id": "2704d8ad-1c6e-4ac6-b934-2018c3ed9166",
       "body": "Buses run on their usual times.",
       "title": "Classes start again",
       "detail": "Tue, Jan 5",
       "status": "Event"
      }
     ],
     "empty": "Nothing on the calendar.",
     "title": "Next two weeks"
    }
   ]
  },
  "Classes": {
   "note": "The school keeps the last day a student opened each class here. It never keeps what was opened or for how long. Teachers and campus leaders can see the day. It is deleted when the term ends.",
   "intro": "Your classes and your average in each. 1 piece of work is missing.",
   "screen": "Classes",
   "allowed": true,
   "private": true,
   "sections": [
    {
     "rows": [
      {
       "id": "745bdebf-c632-4a1a-8249-7cb39c19aba2",
       "open": {
        "ref": "745bdebf-c632-4a1a-8249-7cb39c19aba2",
        "screen": "Class"
       },
       "title": "U.S. History (period 1)",
       "value": "86.4 B",
       "detail": "David Chen (synthetic) · 1 piece waiting to be graded"
      },
      {
       "id": "d32f786e-887b-4856-ac4c-88c7a2b0b7c2",
       "open": {
        "ref": "d32f786e-887b-4856-ac4c-88c7a2b0b7c2",
        "screen": "Class"
       },
       "tone": "bad",
       "title": "Biology (period 4)",
       "value": "46.4 F",
       "detail": "Hannah Lee (synthetic) · 2 pieces waiting to be graded",
       "status": "Below 70"
      }
     ],
     "empty": "No classes yet.",
     "title": "Classes"
    }
   ]
  },
  "Calendar": {
   "ref": "2026-12",
   "pick": {
    "ref": "2026-12",
    "label": "Month",
    "options": [
     {
      "label": "December 2026",
      "value": "2026-12"
     },
     {
      "label": "January 2027",
      "value": "2027-01"
     },
     {
      "label": "February 2027",
      "value": "2027-02"
     },
     {
      "label": "March 2027",
      "value": "2027-03"
     },
     {
      "label": "April 2027",
      "value": "2027-04"
     },
     {
      "label": "May 2027",
      "value": "2027-05"
     },
     {
      "label": "June 2027",
      "value": "2027-06"
     },
     {
      "label": "July 2027",
      "value": "2027-07"
     },
     {
      "label": "August 2027",
      "value": "2027-08"
     },
     {
      "label": "September 2027",
      "value": "2027-09"
     }
    ]
   },
   "intro": "Days off, events, games and work that is due.",
   "screen": "Calendar",
   "allowed": true,
   "private": true,
   "sections": [
    {
     "rows": [
      {
       "id": "day-2026-12-21",
       "title": "Winter break",
       "detail": "Mon, Dec 21 to Fri, Jan 1",
       "status": "No school"
      },
      {
       "id": "ec29cace-7598-459e-a4a3-95793cca0592",
       "open": {
        "ref": "ec29cace-7598-459e-a4a3-95793cca0592",
        "screen": "Work"
       },
       "title": "Project check-in",
       "detail": "Biology (period 4) · Due Mon, Dec 28, 4:00 PM",
       "status": "Turned in"
      },
      {
       "id": "45059d27-3328-4600-b4be-d9734dfce2e2",
       "open": {
        "ref": "45059d27-3328-4600-b4be-d9734dfce2e2",
        "screen": "Work"
       },
       "title": "Project check-in",
       "detail": "U.S. History (period 1) · Due Mon, Dec 28, 4:00 PM",
       "status": "Not started"
      },
      {
       "id": "25408b21-e9c1-4497-8795-7d840ab53a8d",
       "open": {
        "ref": "25408b21-e9c1-4497-8795-7d840ab53a8d",
        "screen": "Work"
       },
       "title": "Cells: quick check",
       "detail": "Biology (period 4) · Due Tue, Dec 29, 4:00 PM",
       "status": "Not started"
      },
      {
       "id": "gp-9621cb28-6f03-4041-b0e0-feb6ceca3910",
       "title": "Second nine weeks ends",
       "detail": "Wed, Dec 30",
       "status": "Grades"
      },
      {
       "id": "3b208b7e-9130-4ea2-801d-3e866711f711",
       "title": "Winter band concert",
       "detail": "Wed, Dec 30, 6:30 PM · Auditorium",
       "status": "Fine arts"
      }
     ],
     "empty": "Nothing on the calendar yet.",
     "title": "Today and the rest of December"
    }
   ]
  },
  "Class notices": {
   "intro": "What is new in your classes, and what we tell you about.",
   "screen": "Class notices",
   "actions": [
    {
     "id": "choose",
     "args": {
      "p_as": "student"
     },
     "call": "save_class_notices",
     "done": "Saved.",
     "intro": "However much happens, you get one notice at a time.",
     "label": "Change what we tell you",
     "style": "primary",
     "fields": [
      {
       "arg": "p_sent_back",
       "help": "Your teacher asks you to change something and turn it in again.",
       "kind": "choice",
       "name": "p_sent_back",
       "label": "Work sent back to fix",
       "value": "now",
       "options": [
        {
         "label": "Don't tell me",
         "value": "off"
        },
        {
         "label": "Soon after it happens",
         "value": "now"
        },
        {
         "label": "Once a day, in the afternoon",
         "value": "daily"
        }
       ],
       "required": true
      },
      {
       "arg": "p_due_tomorrow",
       "help": "Work you have not turned in, the afternoon before.",
       "kind": "choice",
       "name": "p_due_tomorrow",
       "label": "Due tomorrow",
       "value": "daily",
       "options": [
        {
         "label": "Don't tell me",
         "value": "off"
        },
        {
         "label": "Once a day, in the afternoon",
         "value": "daily"
        }
       ],
       "required": true
      },
      {
       "arg": "p_new_work",
       "help": "A teacher gives you something new to do.",
       "kind": "choice",
       "name": "p_new_work",
       "label": "New work",
       "value": "off",
       "options": [
        {
         "label": "Don't tell me",
         "value": "off"
        },
        {
         "label": "Soon after it happens",
         "value": "now"
        },
        {
         "label": "Once a day, in the afternoon",
         "value": "daily"
        },
        {
         "label": "Once a week, on Friday",
         "value": "weekly"
        }
       ],
       "required": true
      },
      {
       "arg": "p_graded",
       "help": "A grade you can see.",
       "kind": "choice",
       "name": "p_graded",
       "label": "Graded",
       "value": "off",
       "options": [
        {
         "label": "Don't tell me",
         "value": "off"
        },
        {
         "label": "Soon after it happens",
         "value": "now"
        },
        {
         "label": "Once a day, in the afternoon",
         "value": "daily"
        },
        {
         "label": "Once a week, on Friday",
         "value": "weekly"
        }
       ],
       "required": true
      },
      {
       "as": "bool",
       "arg": "p_email",
       "kind": "yesno",
       "name": "p_email",
       "label": "By email",
       "value": "No",
       "required": false
      },
      {
       "as": "bool",
       "arg": "p_push",
       "kind": "yesno",
       "name": "p_push",
       "label": "On your phone or this browser",
       "value": "Yes",
       "required": false
      },
      {
       "arg": "p_quiet_from",
       "kind": "choice",
       "name": "p_quiet_from",
       "label": "Quiet hours start",
       "value": "21:00",
       "options": [
        {
         "label": "12:00 AM",
         "value": "00:00"
        },
        {
         "label": "1:00 AM",
         "value": "01:00"
        },
        {
         "label": "2:00 AM",
         "value": "02:00"
        },
        {
         "label": "3:00 AM",
         "value": "03:00"
        },
        {
         "label": "4:00 AM",
         "value": "04:00"
        },
        {
         "label": "5:00 AM",
         "value": "05:00"
        },
        {
         "label": "6:00 AM",
         "value": "06:00"
        },
        {
         "label": "7:00 AM",
         "value": "07:00"
        },
        {
         "label": "8:00 AM",
         "value": "08:00"
        },
        {
         "label": "9:00 AM",
         "value": "09:00"
        },
        {
         "label": "10:00 AM",
         "value": "10:00"
        },
        {
         "label": "11:00 AM",
         "value": "11:00"
        },
        {
         "label": "12:00 PM",
         "value": "12:00"
        },
        {
         "label": "1:00 PM",
         "value": "13:00"
        },
        {
         "label": "9:00 PM",
         "value": "21:00"
        }
       ],
       "required": false
      },
      {
       "arg": "p_quiet_to",
       "kind": "choice",
       "name": "p_quiet_to",
       "label": "Quiet hours end",
       "value": "06:00",
       "options": [
        {
         "label": "12:00 AM",
         "value": "00:00"
        },
        {
         "label": "1:00 AM",
         "value": "01:00"
        },
        {
         "label": "2:00 AM",
         "value": "02:00"
        },
        {
         "label": "3:00 AM",
         "value": "03:00"
        },
        {
         "label": "4:00 AM",
         "value": "04:00"
        },
        {
         "label": "5:00 AM",
         "value": "05:00"
        },
        {
         "label": "6:00 AM",
         "value": "06:00"
        },
        {
         "label": "7:00 AM",
         "value": "07:00"
        },
        {
         "label": "8:00 AM",
         "value": "08:00"
        },
        {
         "label": "9:00 AM",
         "value": "09:00"
        },
        {
         "label": "10:00 AM",
         "value": "10:00"
        },
        {
         "label": "11:00 AM",
         "value": "11:00"
        },
        {
         "label": "12:00 PM",
         "value": "12:00"
        },
        {
         "label": "1:00 PM",
         "value": "13:00"
        }
       ],
       "required": false
      }
     ],
     "submit": "Save"
    }
   ],
   "allowed": true,
   "private": true,
   "sections": [
    {
     "rows": [
      {
       "id": "de680000-0000-0000-0000-000000000001",
       "open": {
        "screen": "To do"
       },
       "tone": "warn",
       "title": "Due tomorrow: 1.",
       "detail": "Wed, Dec 23, 4:15 PM",
       "status": "New"
      },
      {
       "id": "de680000-0000-0000-0000-000000000002",
       "open": {
        "screen": "To do"
       },
       "title": "Sent back to fix: 1.",
       "detail": "Sat, Dec 19, 4:15 PM"
      }
     ],
     "empty": "Nothing yet.",
     "title": "Lately"
    },
    {
     "rows": [
      {
       "id": "sent_back",
       "title": "Work sent back to fix",
       "value": "Soon after it happens",
       "detail": "Your teacher asks you to change something and turn it in again."
      },
      {
       "id": "due_tomorrow",
       "title": "Due tomorrow",
       "value": "Once a day, in the afternoon",
       "detail": "Work you have not turned in, the afternoon before."
      },
      {
       "id": "new_work",
       "title": "New work",
       "value": "Don't tell me",
       "detail": "A teacher gives you something new to do."
      },
      {
       "id": "graded",
       "title": "Graded",
       "value": "Don't tell me",
       "detail": "A grade you can see."
      },
      {
       "id": "email",
       "title": "By email",
       "value": "No",
       "detail": "One short email. It says only that there is something new."
      },
      {
       "id": "quiet",
       "title": "Quiet hours",
       "value": "9:00 PM to 6:00 AM",
       "detail": "Nothing is sent then. What happens waits until they end."
      },
      {
       "id": "push",
       "title": "On your phone or this browser",
       "value": "Yes",
       "detail": "After you turn notices on there. The phone looks for news now and then, so it can come late."
      }
     ],
     "empty": "Nothing.",
     "title": "What we tell you",
     "footer": "An email or a notice on a phone never names a student, a grade or an amount."
    }
   ]
  },
  "Books and devices": {
   "intro": "What you have from school, and when it is due back.",
   "screen": "Books and devices",
   "allowed": true,
   "private": true,
   "sections": [
    {
     "rows": [
      {
       "id": "i1",
       "tone": "warn",
       "title": "Library book: Rivers of the Gulf Coast (demo)",
       "value": "Due Dec 20",
       "detail": "Book · LB-2204",
       "status": "Past due"
      },
      {
       "id": "i2",
       "title": "Biology, student book (demo)",
       "value": "Due Dec 28",
       "detail": "Book · BK-0901-0001"
      }
     ],
     "empty": "Nothing is checked out.",
     "title": "Checked out"
    }
   ]
  },
  "Class": {
   "ref": "745bdebf-c632-4a1a-8249-7cb39c19aba2",
   "back": {
    "label": "Classes",
    "screen": "Classes"
   },
   "note": "The school keeps the last day a student opened this class here, now December 24. It never keeps what was opened or for how long. Teachers and campus leaders can see the day. It is deleted when the term ends.",
   "intro": "Taught by David Chen (synthetic).",
   "tiles": [
    {
     "label": "Average",
     "value": "86.4 B"
    },
    {
     "label": "Waiting to be graded",
     "value": "1"
    }
   ],
   "title": "U.S. History (period 1)",
   "screen": "Class",
   "allowed": true,
   "private": true,
   "sections": [
    {
     "rows": [
      {
       "id": "45059d27-3328-4600-b4be-d9734dfce2e2",
       "open": {
        "ref": "45059d27-3328-4600-b4be-d9734dfce2e2",
        "screen": "Work"
       },
       "title": "Project check-in",
       "detail": "Due Mon, Dec 28, 4:00 PM",
       "status": "Not started"
      },
      {
       "id": "4763c3e2-05d3-4ffe-af02-a9ad47284d39",
       "open": {
        "ref": "4763c3e2-05d3-4ffe-af02-a9ad47284d39",
        "screen": "Work"
       },
       "tone": "ok",
       "title": "Practice set 2",
       "value": "18 of 20",
       "detail": "Due Sat, Dec 19, 4:00 PM",
       "status": "Graded"
      },
      {
       "id": "703b25f7-585c-4e3b-8618-0041036c38a5",
       "open": {
        "ref": "703b25f7-585c-4e3b-8618-0041036c38a5",
        "screen": "Work"
       },
       "title": "Paper quiz",
       "detail": "Due Mon, Dec 14, 4:00 PM",
       "status": "Not graded yet"
      },
      {
       "id": "a5329914-f482-4698-901e-167800fbd879",
       "open": {
        "ref": "a5329914-f482-4698-901e-167800fbd879",
        "screen": "Work"
       },
       "tone": "ok",
       "title": "Unit quiz",
       "value": "42 of 50",
       "detail": "Due Fri, Dec 11, 4:00 PM",
       "status": "Graded"
      },
      {
       "id": "60e76e42-c848-491c-abdb-4074f29dff0e",
       "open": {
        "ref": "60e76e42-c848-491c-abdb-4074f29dff0e",
        "screen": "Work"
       },
       "tone": "ok",
       "title": "Practice set 1",
       "value": "18 of 20",
       "detail": "Due Thu, Dec 3, 4:00 PM",
       "status": "Graded"
      }
     ],
     "empty": "No work yet.",
     "title": "Work"
    }
   ]
  },
  "Work": {
   "ref": "085cc872-3696-42be-b828-a749bc9dceff",
   "back": {
    "label": "To do",
    "screen": "To do"
   },
   "intro": "Biology (period 4). Due Sat, Dec 19, 4:00 PM.",
   "tiles": [
    {
     "tone": "bad",
     "label": "Where it stands",
     "value": "Missing"
    },
    {
     "label": "Points",
     "value": "20"
    }
   ],
   "title": "Practice set 2",
   "screen": "Work",
   "allowed": true,
   "private": true,
   "sections": [
    {
     "read": true,
     "rows": [
      {
       "id": "todo",
       "body": "Demo assignment (synthetic).",
       "title": "Practice set 2"
      }
     ],
     "empty": "No directions were written.",
     "title": "What to do"
    }
   ]
  }
 }
};
