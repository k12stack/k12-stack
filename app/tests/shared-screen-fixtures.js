// Recorded by scripts/shared-screen-fixtures.mjs from the demo district. Do not edit by hand.
export const SCREENS = {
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
      "id": "ac941b54-6725-4240-9666-e47cd47c8c0a",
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
         "p_id": "ac941b54-6725-4240-9666-e47cd47c8c0a"
        },
        "call": "remove_forecast_raise",
        "done": "Taken out.",
        "label": "Take this option out",
        "fields": []
       }
      ]
     },
     {
      "id": "2a05e811-2692-4091-807b-c3838767da4a",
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
         "p_id": "2a05e811-2692-4091-807b-c3838767da4a"
        },
        "call": "remove_forecast_raise",
        "done": "Taken out.",
        "label": "Take this option out",
        "fields": []
       }
      ]
     },
     {
      "id": "c89319f3-5aaf-4338-9062-092c55cde94b",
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
         "p_id": "c89319f3-5aaf-4338-9062-092c55cde94b"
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
      "id": "179c9f81-23e3-4069-bd94-c0b1e16588ef",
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
         "p_id": "179c9f81-23e3-4069-bd94-c0b1e16588ef",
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
      "id": "28586541-7912-46c6-b5ba-09052888e401",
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
         "p_id": "28586541-7912-46c6-b5ba-09052888e401",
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
         "p_id": "28586541-7912-46c6-b5ba-09052888e401",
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
      "detail": "SOL-DEMO-4 · Opened Dec 23, 2026, 5:12 PM",
      "status": "Not awarded yet"
     }
    ],
    "empty": "None yet.",
    "title": "Opened"
   }
  ]
 },
 "business_office/Similar districts": {
  "ref": "9eae956e-ba9e-4d94-bb43-5d7aaea95d9b",
  "pick": {
   "ref": "9eae956e-ba9e-4d94-bb43-5d7aaea95d9b",
   "label": "Compare with",
   "options": [
    {
     "label": "About our size",
     "value": "9eae956e-ba9e-4d94-bb43-5d7aaea95d9b"
    },
    {
     "label": "Our region",
     "value": "2a6fe22f-dacb-4e24-aa1d-7f8508b0976a"
    },
    {
     "label": "Growing suburbs",
     "value": "3c92f88d-3242-414a-be30-f4ae2ee96d12"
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
     "p_id": "9eae956e-ba9e-4d94-bb43-5d7aaea95d9b"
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
     "p_id": "0e47e7d4-b0ab-4a4b-9361-46d71cd5880e"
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
     "p_id": "0e47e7d4-b0ab-4a4b-9361-46d71cd5880e"
    },
    "call": "contract_paper",
    "kind": "print",
    "label": "Print my contract",
    "fields": []
   },
   {
    "id": "decline",
    "args": {
     "p_id": "0e47e7d4-b0ab-4a4b-9361-46d71cd5880e"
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
     "p_version": "bc6bb52e-dd1e-4275-ad80-3a12c6860116"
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
      "id": "0e47e7d4-b0ab-4a4b-9361-46d71cd5880e",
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
      "id": "28f50347-f7a2-47cb-979f-944b9d1f7a88",
      "tone": "warn",
      "title": "2025-2026, Lakeside Charter Schools (synthetic)",
      "detail": "Teacher, Grade 2 · 100% of the day · 180 days",
      "status": "Being checked"
     },
     {
      "id": "0dc020d2-741d-4b04-a7e4-0741fb4389a8",
      "tone": "warn",
      "title": "2024-2025, Lakeside Charter Schools (synthetic)",
      "detail": "Teacher, Grade 2 · 100% of the day · 180 days",
      "status": "Being checked"
     },
     {
      "id": "43115649-aae2-4cb3-8458-489b61c87dc8",
      "tone": "warn",
      "title": "2023-2024, Lakeside Charter Schools (synthetic)",
      "detail": "Teacher, Grade 2 · 100% of the day · 180 days",
      "status": "Being checked"
     },
     {
      "id": "07e54e9d-5246-4f8e-9258-03f3917606b1",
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
      "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6",
      "options": [
       {
        "label": "Central warehouse (demo)",
        "value": "6113d3b0-83b8-45b6-be05-fcf585e4c358"
       },
       {
        "label": "Cypress Creek Elementary (demo)",
        "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb"
       },
       {
        "label": "Founders High (demo)",
        "value": "6670c865-1eaf-4d83-93e9-e46c89570262"
       },
       {
        "label": "Lakeview Middle (demo)",
        "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3"
       },
       {
        "label": "Oak Park Middle (demo)",
        "value": "96087082-d275-48a8-aba5-5fb854b9a3d1"
       },
       {
        "label": "Pecan Grove Elementary (demo)",
        "value": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a"
       },
       {
        "label": "Riverbend Elementary (demo)",
        "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
       },
       {
        "label": "Technology depot (demo)",
        "value": "f1f3714e-b618-4591-b4d9-af5abae655b9"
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
      "id": "0e47e7d4-b0ab-4a4b-9361-46d71cd5880e",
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
      "id": "e2bdfcc2-d699-4378-abf5-834be265cbf6",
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
      "id": "80495308-d3e8-4708-b620-de72f30387e0",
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
      "id": "28586541-7912-46c6-b5ba-09052888e401",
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
         "p_id": "28586541-7912-46c6-b5ba-09052888e401"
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
 "hr/Contracts": {
  "ref": "1bdb0d6d-e71e-40d6-97d1-09109273a04e",
  "note": null,
  "pick": {
   "ref": "1bdb0d6d-e71e-40d6-97d1-09109273a04e",
   "label": "Season",
   "options": [
    {
     "label": "2027-2028",
     "value": "1bdb0d6d-e71e-40d6-97d1-09109273a04e"
    }
   ]
  },
  "intro": "Who is renewed for next year, from each supervisor's recommendation to the signed contract.",
  "stack": "hr",
  "tiles": [
   {
    "open": {
     "ref": "1bdb0d6d-e71e-40d6-97d1-09109273a04e|To recommend",
     "screen": "Contracts"
    },
    "label": "To recommend",
    "value": "4",
    "detail": "Due Jan 13, 2027"
   },
   {
    "open": {
     "ref": "1bdb0d6d-e71e-40d6-97d1-09109273a04e|To review",
     "screen": "Contracts"
    },
    "label": "To review",
    "value": "1"
   },
   {
    "open": {
     "ref": "1bdb0d6d-e71e-40d6-97d1-09109273a04e|Waiting for a signature",
     "screen": "Contracts"
    },
    "label": "Waiting for a signature",
    "value": "2",
    "detail": "Due Mar 23, 2027"
   },
   {
    "open": {
     "ref": "1bdb0d6d-e71e-40d6-97d1-09109273a04e|Signed",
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
     "p_season": "1bdb0d6d-e71e-40d6-97d1-09109273a04e"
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
     "p_season": "1bdb0d6d-e71e-40d6-97d1-09109273a04e"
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
     "p_season": "1bdb0d6d-e71e-40d6-97d1-09109273a04e"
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
     "p_season": "1bdb0d6d-e71e-40d6-97d1-09109273a04e"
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
      "id": "d72a1547-33f4-4655-b3cf-f5d39a569cfa",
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
         "p_id": "d72a1547-33f4-4655-b3cf-f5d39a569cfa"
        },
        "call": "review_contracts",
        "done": "Ready for the Board.",
        "label": "Agree",
        "fields": []
       },
       {
        "id": "back",
        "args": {
         "p_id": "d72a1547-33f4-4655-b3cf-f5d39a569cfa"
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
      "id": "4f472fb9-4cca-406c-8770-fca2e76e176c",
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
         "p_id": "4f472fb9-4cca-406c-8770-fca2e76e176c",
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
         "p_id": "4f472fb9-4cca-406c-8770-fca2e76e176c",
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
      "id": "628665b3-8647-4599-ac6b-018443953700",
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
         "p_id": "628665b3-8647-4599-ac6b-018443953700",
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
         "p_id": "628665b3-8647-4599-ac6b-018443953700",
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
      "id": "28586541-7912-46c6-b5ba-09052888e401",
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
      "id": "15ceb593-35e5-43f5-9838-429349415d2e",
      "open": {
       "ref": "15ceb593-35e5-43f5-9838-429349415d2e",
       "screen": "Hiring desk"
      },
      "tone": "warn",
      "title": "Substitute Teacher (2026-27 pool)",
      "value": "1 applicant",
      "detail": "J-2026-0006 · Open 142 days",
      "status": "1 to screen"
     },
     {
      "id": "f3123bf5-6121-45a1-ab25-db5f1abd0abf",
      "open": {
       "ref": "f3123bf5-6121-45a1-ab25-db5f1abd0abf",
       "screen": "Hiring desk"
      },
      "tone": "warn",
      "title": "Teacher, Algebra I",
      "value": "6 applicants",
      "detail": "J-2026-0001 · Founders High (demo) · Open 51 days · Closes Dec 18, 2026",
      "status": "2 to screen"
     },
     {
      "id": "2d10131c-d976-4cc5-a744-f39d0090657c",
      "open": {
       "ref": "2d10131c-d976-4cc5-a744-f39d0090657c",
       "screen": "Hiring desk"
      },
      "tone": "warn",
      "title": "Teacher, Grade 5",
      "value": "1 applicant",
      "detail": "J-2026-0002 · Riverbend Elementary (demo) · Open 44 days",
      "status": "1 to screen"
     },
     {
      "id": "c7fc70b5-2d59-4ec5-b447-04143264e7de",
      "open": {
       "ref": "c7fc70b5-2d59-4ec5-b447-04143264e7de",
       "screen": "Hiring desk"
      },
      "tone": "warn",
      "title": "Special Education Teacher",
      "value": "1 applicant",
      "detail": "J-2026-0003 · Lakeview Middle (demo) · Open 41 days"
     },
     {
      "id": "1a1bf751-38a6-43cf-b4c4-996314d2640c",
      "open": {
       "ref": "1a1bf751-38a6-43cf-b4c4-996314d2640c",
       "screen": "Hiring desk"
      },
      "tone": "warn",
      "title": "Instructional Paraprofessional",
      "value": "0 applicants",
      "detail": "J-2026-0004 · Riverbend Elementary (demo) · Open 37 days",
      "status": "Nobody yet"
     },
     {
      "id": "7c31609b-fdce-4fdf-9fa2-2780fbb5c598",
      "open": {
       "ref": "7c31609b-fdce-4fdf-9fa2-2780fbb5c598",
       "screen": "Hiring desk"
      },
      "tone": "warn",
      "title": "Custodian (evening shift)",
      "value": "40 applicants",
      "detail": "J-2026-0005 · Founders High (demo) · Open 35 days",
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
      "id": "53957681-7e57-4a2d-afde-58cafead6336",
      "open": {
       "ref": "53957681-7e57-4a2d-afde-58cafead6336",
       "screen": "Job descriptions"
      },
      "tone": "warn",
      "title": "Custodian",
      "value": "3 positions",
      "detail": "JD-CUST · Auxiliary · Version 2",
      "status": "Draft"
     },
     {
      "id": "50e85425-9f02-4e43-8e06-24353b8c0fd7",
      "open": {
       "ref": "50e85425-9f02-4e43-8e06-24353b8c0fd7",
       "screen": "Job descriptions"
      },
      "tone": "ok",
      "title": "Instructional Paraprofessional",
      "value": "1 position",
      "detail": "JD-PARA · Paraprofessional · Version 1",
      "status": "Approved"
     },
     {
      "id": "abcfbe96-e1bb-4cba-8d93-6c301ea844af",
      "open": {
       "ref": "abcfbe96-e1bb-4cba-8d93-6c301ea844af",
       "screen": "Job descriptions"
      },
      "tone": "ok",
      "title": "Special Education Teacher",
      "value": "1 position",
      "detail": "JD-SPED · Special education · Version 1",
      "status": "Approved"
     },
     {
      "id": "9afe78cc-edb6-4cf6-bd24-3207cf27fee6",
      "open": {
       "ref": "9afe78cc-edb6-4cf6-bd24-3207cf27fee6",
       "screen": "Job descriptions"
      },
      "tone": "warn",
      "title": "Substitute Teacher",
      "value": "0 positions",
      "detail": "JD-SUB · Substitute · Version 1",
      "status": "Draft"
     },
     {
      "id": "b65ca90d-578c-497f-9e56-621f99037123",
      "open": {
       "ref": "b65ca90d-578c-497f-9e56-621f99037123",
       "screen": "Job descriptions"
      },
      "tone": "ok",
      "title": "Teacher, Elementary",
      "value": "3 positions",
      "detail": "JD-TCH-ELEM · Teaching · Version 1",
      "status": "Approved"
     },
     {
      "id": "d9273cfa-614f-4e80-9bf9-6371c0c4a0a9",
      "open": {
       "ref": "d9273cfa-614f-4e80-9bf9-6371c0c4a0a9",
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
  "ref": "cc4d14cd-7f9c-4602-bc28-2cd4e8d45078",
  "note": null,
  "pick": {
   "ref": "cc4d14cd-7f9c-4602-bc28-2cd4e8d45078",
   "label": "Plan",
   "options": [
    {
     "label": "Operations and support, 2027-2028 (draft)",
     "value": "cc4d14cd-7f9c-4602-bc28-2cd4e8d45078"
    },
    {
     "label": "Teachers, librarians, counselors and nurses, 2027-2028 (draft)",
     "value": "b1b1129b-b542-4cd8-973b-70464d3e90e5"
    },
    {
     "label": "Teachers, librarians, counselors and nurses, 2026-2027 (approved)",
     "value": "9beeb361-8c8c-49fe-bd3e-b194d33e1005"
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
     "p_id": "cc4d14cd-7f9c-4602-bc28-2cd4e8d45078"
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
     "p_plan": "cc4d14cd-7f9c-4602-bc28-2cd4e8d45078"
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
     "p_plan": "cc4d14cd-7f9c-4602-bc28-2cd4e8d45078"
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
     "p_plan": "cc4d14cd-7f9c-4602-bc28-2cd4e8d45078"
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
     "p_plan": "cc4d14cd-7f9c-4602-bc28-2cd4e8d45078"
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
     "p_plan": "cc4d14cd-7f9c-4602-bc28-2cd4e8d45078"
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
     "p_plan": "cc4d14cd-7f9c-4602-bc28-2cd4e8d45078"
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
      "id": "cc320060-2d8f-4771-b6f4-2620f4d7d82b",
      "open": {
       "ref": "d1000000-0000-0000-0000-000000000005",
       "screen": "Service records"
      },
      "tone": "warn",
      "title": "Lena Ortiz (synthetic)",
      "detail": "Asked Old Mill Schools (synthetic) · Nov 19, 2026 · records@oldmill.example · Two years, she says. Called on the second week.",
      "status": "34 days",
      "actions": [
       {
        "id": "done",
        "args": {
         "p_id": "cc320060-2d8f-4771-b6f4-2620f4d7d82b",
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
          "value": "2026-12-23",
          "required": true
         }
        ]
       }
      ]
     },
     {
      "id": "9dfac105-6d01-4f8a-bc27-0c49a6175e77",
      "open": {
       "ref": "e5000000-0000-0000-0000-000000000001",
       "screen": "Service records"
      },
      "title": "Nina Calder (synthetic)",
      "detail": "Cypress Bend ISD (synthetic) asked for it · Dec 20, 2026 · hr@cypressbend.example",
      "status": "3 days",
      "actions": [
       {
        "id": "done",
        "args": {
         "p_id": "9dfac105-6d01-4f8a-bc27-0c49a6175e77",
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
          "value": "2026-12-23",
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
        "value": "133cccc1-6085-47da-8ee9-42dd40d93457"
       },
       {
        "label": "Art I",
        "value": "068ad9b2-40bb-4144-9349-fa2016a9898c"
       },
       {
        "label": "Biology",
        "value": "f95e9e59-03c3-4929-9b1d-3dea7c743a02"
       },
       {
        "label": "Chemistry",
        "value": "5ef4c505-e36a-4768-9f96-1dd71b519a58"
       },
       {
        "label": "English III",
        "value": "87210cb5-19a0-4db9-8e27-3b33c5715501"
       },
       {
        "label": "English, Grade 6",
        "value": "cd101fc5-b2a9-454f-ad78-55fa1a0f3ac6"
       },
       {
        "label": "Health",
        "value": "ebb4290e-e3a0-4a6b-8600-8bf49facb8b6"
       },
       {
        "label": "Kindergarten",
        "value": "cae2213c-c633-452f-ac54-0c937da8ae6b"
       },
       {
        "label": "Math, Grade 3",
        "value": "47ba6bdc-f65a-4729-b193-1b722657806a"
       },
       {
        "label": "Math, Grade 7",
        "value": "ca1cce64-c246-4d17-ba7f-bd63e96295ed"
       },
       {
        "label": "Reading, Grade 3",
        "value": "194ced44-c41f-4cd4-9d8a-b3eaafd7c95e"
       },
       {
        "label": "Spanish II",
        "value": "5ccf3d38-08a1-4f94-9731-8e6dec316f53"
       },
       {
        "label": "Speech",
        "value": "8e1e19e7-9370-4991-b643-a2b5fb2d6f6d"
       },
       {
        "label": "U.S. History",
        "value": "d00a5c87-7ebf-44cb-97b3-8cf2863698af"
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
      "id": "48f3cbdd-f470-41fa-8273-3a60e45dd146",
      "open": {
       "ref": "48f3cbdd-f470-41fa-8273-3a60e45dd146",
       "screen": "District tests"
      },
      "title": "Fall math check, Grade 3 (demo)",
      "value": "2 classes",
      "detail": "Math, Grade 3 · Dec 15, 2026, 8:00 AM to Dec 21, 2026, 3:30 PM",
      "status": "Closed"
     },
     {
      "id": "7befd92f-60be-49e0-8624-4cfc2c7a388f",
      "open": {
       "ref": "7befd92f-60be-49e0-8624-4cfc2c7a388f",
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
 "learning/Family messages": {
  "ref": null,
  "note": null,
  "intro": "Write to the families of the students you teach, and read what they send you.",
  "stack": "learning",
  "tiles": [
   {
    "tone": "warn",
    "label": "Waiting for you",
    "value": "1"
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
        "label": "Caleb Foster, about Talia Foster",
        "value": "d5100000-0000-0000-0000-000000000088:d6100000-0000-0000-0000-000000000088"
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
        "label": "Lucy Pham, about Seth Pham",
        "value": "d5100000-0000-0000-0000-000000000091:d6100000-0000-0000-0000-000000000091"
       },
       {
        "label": "Daniel Rivera, about Mia Rivera",
        "value": "d5000000-0000-0000-0000-000000000001:d6000000-0000-0000-0000-000000000002"
       },
       {
        "label": "Maria Rivera, about Mia Rivera",
        "value": "d5000000-0000-0000-0000-000000000001:d6000000-0000-0000-0000-000000000001"
       },
       {
        "label": "Nina Wright, about Hugo Wright",
        "value": "d5100000-0000-0000-0000-000000000089:d6100000-0000-0000-0000-000000000089"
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
      "id": "2d45c1cc-ad01-4b42-b39d-be9078eebab9",
      "open": {
       "ref": "2d45c1cc-ad01-4b42-b39d-be9078eebab9",
       "screen": "Family messages"
      },
      "tone": "warn",
      "title": "Elena Bennett",
      "detail": "About Rhys Bennett · Dec 23, 2026, 12:12 PM",
      "status": "1 new"
     },
     {
      "id": "b7a3e6c5-363d-4dcb-b8de-dfa995535333",
      "open": {
       "ref": "b7a3e6c5-363d-4dcb-b8de-dfa995535333",
       "screen": "Family messages"
      },
      "title": "Maria Rivera",
      "detail": "About Mia Rivera · Dec 22, 2026, 9:12 PM"
     }
    ],
    "empty": "No family has written to you yet.",
    "title": "Your conversations"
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
        "value": "133cccc1-6085-47da-8ee9-42dd40d93457"
       },
       {
        "label": "Art I",
        "value": "068ad9b2-40bb-4144-9349-fa2016a9898c"
       },
       {
        "label": "Biology",
        "value": "f95e9e59-03c3-4929-9b1d-3dea7c743a02"
       },
       {
        "label": "Chemistry",
        "value": "5ef4c505-e36a-4768-9f96-1dd71b519a58"
       },
       {
        "label": "English III",
        "value": "87210cb5-19a0-4db9-8e27-3b33c5715501"
       },
       {
        "label": "English, Grade 6",
        "value": "cd101fc5-b2a9-454f-ad78-55fa1a0f3ac6"
       },
       {
        "label": "Health",
        "value": "ebb4290e-e3a0-4a6b-8600-8bf49facb8b6"
       },
       {
        "label": "Kindergarten",
        "value": "cae2213c-c633-452f-ac54-0c937da8ae6b"
       },
       {
        "label": "Math, Grade 3",
        "value": "47ba6bdc-f65a-4729-b193-1b722657806a"
       },
       {
        "label": "Math, Grade 7",
        "value": "ca1cce64-c246-4d17-ba7f-bd63e96295ed"
       },
       {
        "label": "Reading, Grade 3",
        "value": "194ced44-c41f-4cd4-9d8a-b3eaafd7c95e"
       },
       {
        "label": "Spanish II",
        "value": "5ccf3d38-08a1-4f94-9731-8e6dec316f53"
       },
       {
        "label": "Speech",
        "value": "8e1e19e7-9370-4991-b643-a2b5fb2d6f6d"
       },
       {
        "label": "U.S. History",
        "value": "d00a5c87-7ebf-44cb-97b3-8cf2863698af"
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
      "id": "86212533-66b3-4c2a-b999-a250ac0218a9",
      "open": {
       "ref": "86212533-66b3-4c2a-b999-a250ac0218a9",
       "screen": "Master courses"
      },
      "title": "Math, Grade 3: district master (demo)",
      "value": "2 classes",
      "detail": "Math, Grade 3 · Last sent Dec 23, 2026, 6:36 PM"
     }
    ],
    "empty": "No master course yet.",
    "title": "Master courses"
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
        "value": "6113d3b0-83b8-45b6-be05-fcf585e4c358"
       },
       {
        "label": "Cypress Creek Elementary (demo)",
        "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb"
       },
       {
        "label": "Founders High (demo)",
        "value": "6670c865-1eaf-4d83-93e9-e46c89570262"
       },
       {
        "label": "Lakeview Middle (demo)",
        "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3"
       },
       {
        "label": "Oak Park Middle (demo)",
        "value": "96087082-d275-48a8-aba5-5fb854b9a3d1"
       },
       {
        "label": "Pecan Grove Elementary (demo)",
        "value": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a"
       },
       {
        "label": "Riverbend Elementary (demo)",
        "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
       },
       {
        "label": "Technology depot (demo)",
        "value": "f1f3714e-b618-4591-b4d9-af5abae655b9"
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
        "value": "e6777800-7e2f-4546-970f-24f06a8fa11c"
       },
       {
        "label": "Fire alarm replacement, $5.75 for each square foot",
        "value": "f508910c-c49d-4ffd-85d1-f4d8c388f263"
       },
       {
        "label": "Roof replacement, $24.50 for each square foot",
        "value": "e2ff707c-e0a7-4c3a-8273-0e9d59e6e00a"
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
          "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "6113d3b0-83b8-45b6-be05-fcf585e4c358"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb"
           },
           {
            "label": "Founders High (demo)",
            "value": "6670c865-1eaf-4d83-93e9-e46c89570262"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "96087082-d275-48a8-aba5-5fb854b9a3d1"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
           },
           {
            "label": "Technology depot (demo)",
            "value": "f1f3714e-b618-4591-b4d9-af5abae655b9"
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
            "value": "e6777800-7e2f-4546-970f-24f06a8fa11c"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "f508910c-c49d-4ffd-85d1-f4d8c388f263"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "e2ff707c-e0a7-4c3a-8273-0e9d59e6e00a"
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
          "value": "6670c865-1eaf-4d83-93e9-e46c89570262",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "6113d3b0-83b8-45b6-be05-fcf585e4c358"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb"
           },
           {
            "label": "Founders High (demo)",
            "value": "6670c865-1eaf-4d83-93e9-e46c89570262"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "96087082-d275-48a8-aba5-5fb854b9a3d1"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
           },
           {
            "label": "Technology depot (demo)",
            "value": "f1f3714e-b618-4591-b4d9-af5abae655b9"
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
            "value": "e6777800-7e2f-4546-970f-24f06a8fa11c"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "f508910c-c49d-4ffd-85d1-f4d8c388f263"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "e2ff707c-e0a7-4c3a-8273-0e9d59e6e00a"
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
          "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "6113d3b0-83b8-45b6-be05-fcf585e4c358"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb"
           },
           {
            "label": "Founders High (demo)",
            "value": "6670c865-1eaf-4d83-93e9-e46c89570262"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "96087082-d275-48a8-aba5-5fb854b9a3d1"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
           },
           {
            "label": "Technology depot (demo)",
            "value": "f1f3714e-b618-4591-b4d9-af5abae655b9"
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
            "value": "e6777800-7e2f-4546-970f-24f06a8fa11c"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "f508910c-c49d-4ffd-85d1-f4d8c388f263"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "e2ff707c-e0a7-4c3a-8273-0e9d59e6e00a"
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
          "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "6113d3b0-83b8-45b6-be05-fcf585e4c358"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb"
           },
           {
            "label": "Founders High (demo)",
            "value": "6670c865-1eaf-4d83-93e9-e46c89570262"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "96087082-d275-48a8-aba5-5fb854b9a3d1"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
           },
           {
            "label": "Technology depot (demo)",
            "value": "f1f3714e-b618-4591-b4d9-af5abae655b9"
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
            "value": "e6777800-7e2f-4546-970f-24f06a8fa11c"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "f508910c-c49d-4ffd-85d1-f4d8c388f263"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "e2ff707c-e0a7-4c3a-8273-0e9d59e6e00a"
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
          "value": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "6113d3b0-83b8-45b6-be05-fcf585e4c358"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb"
           },
           {
            "label": "Founders High (demo)",
            "value": "6670c865-1eaf-4d83-93e9-e46c89570262"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "96087082-d275-48a8-aba5-5fb854b9a3d1"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
           },
           {
            "label": "Technology depot (demo)",
            "value": "f1f3714e-b618-4591-b4d9-af5abae655b9"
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
            "value": "e6777800-7e2f-4546-970f-24f06a8fa11c"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "f508910c-c49d-4ffd-85d1-f4d8c388f263"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "e2ff707c-e0a7-4c3a-8273-0e9d59e6e00a"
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
          "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "6113d3b0-83b8-45b6-be05-fcf585e4c358"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb"
           },
           {
            "label": "Founders High (demo)",
            "value": "6670c865-1eaf-4d83-93e9-e46c89570262"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "96087082-d275-48a8-aba5-5fb854b9a3d1"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
           },
           {
            "label": "Technology depot (demo)",
            "value": "f1f3714e-b618-4591-b4d9-af5abae655b9"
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
            "value": "e6777800-7e2f-4546-970f-24f06a8fa11c"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "f508910c-c49d-4ffd-85d1-f4d8c388f263"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "e2ff707c-e0a7-4c3a-8273-0e9d59e6e00a"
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
        "Demo Construction Director, Dec 23, 2026, 5:12 PM"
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
          "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "6113d3b0-83b8-45b6-be05-fcf585e4c358"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb"
           },
           {
            "label": "Founders High (demo)",
            "value": "6670c865-1eaf-4d83-93e9-e46c89570262"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "96087082-d275-48a8-aba5-5fb854b9a3d1"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
           },
           {
            "label": "Technology depot (demo)",
            "value": "f1f3714e-b618-4591-b4d9-af5abae655b9"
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
            "value": "e6777800-7e2f-4546-970f-24f06a8fa11c"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "f508910c-c49d-4ffd-85d1-f4d8c388f263"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "e2ff707c-e0a7-4c3a-8273-0e9d59e6e00a"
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
        "Demo Construction Director, Dec 23, 2026, 5:12 PM"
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
          "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "6113d3b0-83b8-45b6-be05-fcf585e4c358"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb"
           },
           {
            "label": "Founders High (demo)",
            "value": "6670c865-1eaf-4d83-93e9-e46c89570262"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "96087082-d275-48a8-aba5-5fb854b9a3d1"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
           },
           {
            "label": "Technology depot (demo)",
            "value": "f1f3714e-b618-4591-b4d9-af5abae655b9"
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
            "value": "e6777800-7e2f-4546-970f-24f06a8fa11c"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "f508910c-c49d-4ffd-85d1-f4d8c388f263"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "e2ff707c-e0a7-4c3a-8273-0e9d59e6e00a"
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
        "Demo Construction Director, Dec 23, 2026, 5:12 PM"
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
          "value": "6670c865-1eaf-4d83-93e9-e46c89570262",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "6113d3b0-83b8-45b6-be05-fcf585e4c358"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb"
           },
           {
            "label": "Founders High (demo)",
            "value": "6670c865-1eaf-4d83-93e9-e46c89570262"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "96087082-d275-48a8-aba5-5fb854b9a3d1"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
           },
           {
            "label": "Technology depot (demo)",
            "value": "f1f3714e-b618-4591-b4d9-af5abae655b9"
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
          "value": "f508910c-c49d-4ffd-85d1-f4d8c388f263",
          "options": [
           {
            "label": "Classroom addition, $410.00 for each square foot",
            "value": "e6777800-7e2f-4546-970f-24f06a8fa11c"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "f508910c-c49d-4ffd-85d1-f4d8c388f263"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "e2ff707c-e0a7-4c3a-8273-0e9d59e6e00a"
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
        "Demo Construction Director, Dec 23, 2026, 5:12 PM"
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
          "value": "6670c865-1eaf-4d83-93e9-e46c89570262",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "6113d3b0-83b8-45b6-be05-fcf585e4c358"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb"
           },
           {
            "label": "Founders High (demo)",
            "value": "6670c865-1eaf-4d83-93e9-e46c89570262"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "96087082-d275-48a8-aba5-5fb854b9a3d1"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
           },
           {
            "label": "Technology depot (demo)",
            "value": "f1f3714e-b618-4591-b4d9-af5abae655b9"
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
            "value": "e6777800-7e2f-4546-970f-24f06a8fa11c"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "f508910c-c49d-4ffd-85d1-f4d8c388f263"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "e2ff707c-e0a7-4c3a-8273-0e9d59e6e00a"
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
        "Demo Construction Director, Dec 23, 2026, 5:12 PM"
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
          "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "6113d3b0-83b8-45b6-be05-fcf585e4c358"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb"
           },
           {
            "label": "Founders High (demo)",
            "value": "6670c865-1eaf-4d83-93e9-e46c89570262"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "96087082-d275-48a8-aba5-5fb854b9a3d1"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
           },
           {
            "label": "Technology depot (demo)",
            "value": "f1f3714e-b618-4591-b4d9-af5abae655b9"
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
            "value": "e6777800-7e2f-4546-970f-24f06a8fa11c"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "f508910c-c49d-4ffd-85d1-f4d8c388f263"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "e2ff707c-e0a7-4c3a-8273-0e9d59e6e00a"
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
        "Demo Construction Director, Dec 23, 2026, 5:12 PM"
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
          "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "6113d3b0-83b8-45b6-be05-fcf585e4c358"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb"
           },
           {
            "label": "Founders High (demo)",
            "value": "6670c865-1eaf-4d83-93e9-e46c89570262"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "96087082-d275-48a8-aba5-5fb854b9a3d1"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
           },
           {
            "label": "Technology depot (demo)",
            "value": "f1f3714e-b618-4591-b4d9-af5abae655b9"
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
            "value": "e6777800-7e2f-4546-970f-24f06a8fa11c"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "f508910c-c49d-4ffd-85d1-f4d8c388f263"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "e2ff707c-e0a7-4c3a-8273-0e9d59e6e00a"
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
        "Demo Construction Director, Dec 23, 2026, 5:12 PM"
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
          "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "6113d3b0-83b8-45b6-be05-fcf585e4c358"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb"
           },
           {
            "label": "Founders High (demo)",
            "value": "6670c865-1eaf-4d83-93e9-e46c89570262"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "96087082-d275-48a8-aba5-5fb854b9a3d1"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
           },
           {
            "label": "Technology depot (demo)",
            "value": "f1f3714e-b618-4591-b4d9-af5abae655b9"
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
            "value": "e6777800-7e2f-4546-970f-24f06a8fa11c"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "f508910c-c49d-4ffd-85d1-f4d8c388f263"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "e2ff707c-e0a7-4c3a-8273-0e9d59e6e00a"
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
        "Demo Construction Director, Dec 23, 2026, 5:12 PM"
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
          "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "6113d3b0-83b8-45b6-be05-fcf585e4c358"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb"
           },
           {
            "label": "Founders High (demo)",
            "value": "6670c865-1eaf-4d83-93e9-e46c89570262"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "96087082-d275-48a8-aba5-5fb854b9a3d1"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
           },
           {
            "label": "Technology depot (demo)",
            "value": "f1f3714e-b618-4591-b4d9-af5abae655b9"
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
            "value": "e6777800-7e2f-4546-970f-24f06a8fa11c"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "f508910c-c49d-4ffd-85d1-f4d8c388f263"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "e2ff707c-e0a7-4c3a-8273-0e9d59e6e00a"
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
        "Demo Construction Director, Dec 23, 2026, 5:12 PM"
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
          "value": "96087082-d275-48a8-aba5-5fb854b9a3d1",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "6113d3b0-83b8-45b6-be05-fcf585e4c358"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb"
           },
           {
            "label": "Founders High (demo)",
            "value": "6670c865-1eaf-4d83-93e9-e46c89570262"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "96087082-d275-48a8-aba5-5fb854b9a3d1"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
           },
           {
            "label": "Technology depot (demo)",
            "value": "f1f3714e-b618-4591-b4d9-af5abae655b9"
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
          "value": "e2ff707c-e0a7-4c3a-8273-0e9d59e6e00a",
          "options": [
           {
            "label": "Classroom addition, $410.00 for each square foot",
            "value": "e6777800-7e2f-4546-970f-24f06a8fa11c"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "f508910c-c49d-4ffd-85d1-f4d8c388f263"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "e2ff707c-e0a7-4c3a-8273-0e9d59e6e00a"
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
        "Demo Construction Director, Dec 23, 2026, 5:12 PM"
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
          "value": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "6113d3b0-83b8-45b6-be05-fcf585e4c358"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb"
           },
           {
            "label": "Founders High (demo)",
            "value": "6670c865-1eaf-4d83-93e9-e46c89570262"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "96087082-d275-48a8-aba5-5fb854b9a3d1"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
           },
           {
            "label": "Technology depot (demo)",
            "value": "f1f3714e-b618-4591-b4d9-af5abae655b9"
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
          "value": "e6777800-7e2f-4546-970f-24f06a8fa11c",
          "options": [
           {
            "label": "Classroom addition, $410.00 for each square foot",
            "value": "e6777800-7e2f-4546-970f-24f06a8fa11c"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "f508910c-c49d-4ffd-85d1-f4d8c388f263"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "e2ff707c-e0a7-4c3a-8273-0e9d59e6e00a"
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
        "Demo Construction Director, Dec 23, 2026, 5:12 PM"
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
          "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "6113d3b0-83b8-45b6-be05-fcf585e4c358"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb"
           },
           {
            "label": "Founders High (demo)",
            "value": "6670c865-1eaf-4d83-93e9-e46c89570262"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "96087082-d275-48a8-aba5-5fb854b9a3d1"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
           },
           {
            "label": "Technology depot (demo)",
            "value": "f1f3714e-b618-4591-b4d9-af5abae655b9"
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
            "value": "e6777800-7e2f-4546-970f-24f06a8fa11c"
           },
           {
            "label": "Fire alarm replacement, $5.75 for each square foot",
            "value": "f508910c-c49d-4ffd-85d1-f4d8c388f263"
           },
           {
            "label": "Roof replacement, $24.50 for each square foot",
            "value": "e2ff707c-e0a7-4c3a-8273-0e9d59e6e00a"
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
      "id": "e6777800-7e2f-4546-970f-24f06a8fa11c",
      "title": "Classroom addition",
      "value": "$410.00",
      "detail": "For each square foot, 2026, Architect's estimate for Lakeview (synthetic)"
     },
     {
      "id": "f508910c-c49d-4ffd-85d1-f4d8c388f263",
      "title": "Fire alarm replacement",
      "value": "$5.75",
      "detail": "For each square foot, 2026, District estimate (synthetic)"
     },
     {
      "id": "e2ff707c-e0a7-4c3a-8273-0e9d59e6e00a",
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
      "value": "6670c865-1eaf-4d83-93e9-e46c89570262",
      "options": [
       {
        "label": "Central warehouse (demo)",
        "value": "6113d3b0-83b8-45b6-be05-fcf585e4c358"
       },
       {
        "label": "Cypress Creek Elementary (demo)",
        "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb"
       },
       {
        "label": "Founders High (demo)",
        "value": "6670c865-1eaf-4d83-93e9-e46c89570262"
       },
       {
        "label": "Lakeview Middle (demo)",
        "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3"
       },
       {
        "label": "Oak Park Middle (demo)",
        "value": "96087082-d275-48a8-aba5-5fb854b9a3d1"
       },
       {
        "label": "Pecan Grove Elementary (demo)",
        "value": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a"
       },
       {
        "label": "Riverbend Elementary (demo)",
        "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
       },
       {
        "label": "Technology depot (demo)",
        "value": "f1f3714e-b618-4591-b4d9-af5abae655b9"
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
      "id": "bee5fdbb-3972-4112-a062-aa55edc85fe4",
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
         "p_id": "bee5fdbb-3972-4112-a062-aa55edc85fe4",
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
         "p_ref": "bee5fdbb-3972-4112-a062-aa55edc85fe4",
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
         "p_id": "bee5fdbb-3972-4112-a062-aa55edc85fe4",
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
      "id": "56b2d809-4474-4ef6-982e-592cfc7eb423",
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
         "p_id": "56b2d809-4474-4ef6-982e-592cfc7eb423",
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
         "p_ref": "56b2d809-4474-4ef6-982e-592cfc7eb423",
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
         "p_id": "56b2d809-4474-4ef6-982e-592cfc7eb423",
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
      "id": "b4ac2450-42f8-44c0-8665-03d3f61bb2be",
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
         "p_id": "b4ac2450-42f8-44c0-8665-03d3f61bb2be",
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
         "p_ref": "b4ac2450-42f8-44c0-8665-03d3f61bb2be",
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
         "p_id": "b4ac2450-42f8-44c0-8665-03d3f61bb2be",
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
      "id": "dbd6feab-13ae-45aa-a4af-d97957e48b1e",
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
         "p_id": "dbd6feab-13ae-45aa-a4af-d97957e48b1e",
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
         "p_ref": "dbd6feab-13ae-45aa-a4af-d97957e48b1e",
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
         "p_id": "dbd6feab-13ae-45aa-a4af-d97957e48b1e",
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
      "id": "ab1e5014-bf2b-4a49-a82d-91a8a617681d",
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
         "p_id": "ab1e5014-bf2b-4a49-a82d-91a8a617681d",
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
         "p_ref": "ab1e5014-bf2b-4a49-a82d-91a8a617681d",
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
         "p_id": "ab1e5014-bf2b-4a49-a82d-91a8a617681d",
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
      "id": "079ce502-eedf-43f9-8863-c309b74c5b94",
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
         "p_id": "079ce502-eedf-43f9-8863-c309b74c5b94",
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
         "p_ref": "079ce502-eedf-43f9-8863-c309b74c5b94",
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
         "p_id": "079ce502-eedf-43f9-8863-c309b74c5b94",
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
      "id": "10b491aa-020b-498e-9821-3d3cad58d5d2",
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
         "p_id": "10b491aa-020b-498e-9821-3d3cad58d5d2",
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
         "p_ref": "10b491aa-020b-498e-9821-3d3cad58d5d2",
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
         "p_id": "10b491aa-020b-498e-9821-3d3cad58d5d2",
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
         "p_id": "10b491aa-020b-498e-9821-3d3cad58d5d2",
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
      "id": "w6864847f-31c9-4d19-ab67-d9a9a856536a",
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
      "id": "f564dab4-4efb-4208-923c-737b8a66cae6",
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
      "id": "21e5e6ea-d42f-4ec9-8c9c-bce076615545",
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
      "id": "025c589c-f8d9-4b51-b3a0-2e76b8943a63",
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
      "id": "e81e3fc1-5c45-4e13-b2bd-2366a7f8b773",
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
         "p_id": "e81e3fc1-5c45-4e13-b2bd-2366a7f8b773",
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
      "id": "3630adb9-0270-4b68-bf83-4d1a161f0b85",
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
         "p_id": "3630adb9-0270-4b68-bf83-4d1a161f0b85",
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
      "id": "055da1eb-e2ed-4953-9b84-8d3b1bb4f337",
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
         "p_id": "055da1eb-e2ed-4953-9b84-8d3b1bb4f337",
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
      "id": "6b17f862-591c-45da-95f2-aaac700ad812",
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
         "p_id": "6b17f862-591c-45da-95f2-aaac700ad812",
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
      "id": "4178c4e1-6d13-48bd-82dd-b65450611ee8",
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
         "p_id": "4178c4e1-6d13-48bd-82dd-b65450611ee8",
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
      "id": "aaea8dfd-9d85-42c4-ae48-d38ab74b3474",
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
         "p_id": "aaea8dfd-9d85-42c4-ae48-d38ab74b3474",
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
      "id": "6864847f-31c9-4d19-ab67-d9a9a856536a",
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
         "p_id": "6864847f-31c9-4d19-ab67-d9a9a856536a",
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
      "id": "dab129d0-5a06-45e3-9f6a-55858d6bd80c",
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
         "p_id": "dab129d0-5a06-45e3-9f6a-55858d6bd80c",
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
      "id": "459fcd39-413c-4685-9651-51aebd518bdc",
      "tone": "ok",
      "facts": [
       [
        "Invited",
        "Demo Construction Director, Dec 23, 2026"
       ],
       [
        "First signed in",
        "Dec 3, 2026, 5:12 PM"
       ],
       [
        "Accepted the terms",
        "Dec 3, 2026, 5:12 PM"
       ]
      ],
      "title": "Marisol Trent (demo)",
      "detail": "marisol.trent@gulfcoastbuilders.example",
      "status": "Through Aug 20, 2027",
      "actions": [
       {
        "id": "until",
        "args": {
         "p_id": "459fcd39-413c-4685-9651-51aebd518bdc"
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
         "p_id": "459fcd39-413c-4685-9651-51aebd518bdc"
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
         "p_id": "459fcd39-413c-4685-9651-51aebd518bdc",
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
      "id": "7bd41861-6ecc-4141-ad0a-022738a0b71b",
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
         "p_id": "7bd41861-6ecc-4141-ad0a-022738a0b71b"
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
         "p_id": "7bd41861-6ecc-4141-ad0a-022738a0b71b"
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
         "p_id": "7bd41861-6ecc-4141-ad0a-022738a0b71b",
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
      "value": "2026-12-23",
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
        "Demo Construction Director, Dec 23, 2026, 5:12 PM"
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
        "Demo Construction Director, Dec 23, 2026, 5:12 PM"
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
        "Demo Construction Director, Dec 23, 2026, 5:12 PM"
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
        "Demo Construction Director, Dec 23, 2026, 5:12 PM"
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
        "Demo Construction Director, Dec 23, 2026, 5:12 PM"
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
        "Demo Construction Director, Dec 23, 2026, 5:12 PM"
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
        "Demo Construction Director, Dec 23, 2026, 5:12 PM"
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
        "Demo Construction Director, Dec 23, 2026, 5:12 PM"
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
      "id": "ad7a7bda-d505-4dfc-b350-b03ff796f1d9",
      "open": {
       "ref": "sheet:ad7a7bda-d505-4dfc-b350-b03ff796f1d9"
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
      "id": "7422230a-3c27-4406-a67f-bfa613e5fb32",
      "open": {
       "ref": "sheet:7422230a-3c27-4406-a67f-bfa613e5fb32"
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
      "id": "bd06c83c-c671-41b8-8950-de16badf9c8e",
      "open": {
       "ref": "sheet:bd06c83c-c671-41b8-8950-de16badf9c8e"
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
      "id": "3dfd5069-8ac5-4bde-b94d-2789eebfe7c0",
      "link": "https://k12stack.org",
      "title": "East wing model (demo)",
      "actions": [
       {
        "id": "drop",
        "args": {
         "p_id": "3dfd5069-8ac5-4bde-b94d-2789eebfe7c0"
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
        "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb"
       },
       {
        "label": "Founders High (demo)",
        "value": "6670c865-1eaf-4d83-93e9-e46c89570262"
       },
       {
        "label": "Lakeview Middle (demo)",
        "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3"
       },
       {
        "label": "Oak Park Middle (demo)",
        "value": "96087082-d275-48a8-aba5-5fb854b9a3d1"
       },
       {
        "label": "Pecan Grove Elementary (demo)",
        "value": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a"
       },
       {
        "label": "Riverbend Elementary (demo)",
        "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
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
        "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb"
       },
       {
        "label": "Founders High (demo)",
        "value": "6670c865-1eaf-4d83-93e9-e46c89570262"
       },
       {
        "label": "Lakeview Middle (demo)",
        "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3"
       },
       {
        "label": "Oak Park Middle (demo)",
        "value": "96087082-d275-48a8-aba5-5fb854b9a3d1"
       },
       {
        "label": "Pecan Grove Elementary (demo)",
        "value": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a"
       },
       {
        "label": "Riverbend Elementary (demo)",
        "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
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
        "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb"
       },
       {
        "label": "Founders High (demo)",
        "value": "6670c865-1eaf-4d83-93e9-e46c89570262"
       },
       {
        "label": "Lakeview Middle (demo)",
        "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3"
       },
       {
        "label": "Oak Park Middle (demo)",
        "value": "96087082-d275-48a8-aba5-5fb854b9a3d1"
       },
       {
        "label": "Pecan Grove Elementary (demo)",
        "value": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a"
       },
       {
        "label": "Riverbend Elementary (demo)",
        "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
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
      "id": "9434554b-b895-4452-b91f-f30f0f9828ab",
      "body": "Every elementary campus teaches prekindergarten to grade 5, with dual language at two. Career and technical programs are at the high school, with health science to be added in two years. Made up for the demo.",
      "title": "The whole district",
      "detail": "As of Sep 24, 2026",
      "actions": [
       {
        "id": "drop",
        "args": {
         "p_id": "9434554b-b895-4452-b91f-f30f0f9828ab"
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
      "id": "cfa851f32-c3c8-4c32-a32f-8536eb86a5e3",
      "tone": "bad",
      "title": "Lakeview Middle (demo)",
      "value": "34 of 100",
      "detail": "1 inspection failing · 1 piece of equipment past its life",
      "status": "From Maintenance, today"
     },
     {
      "id": "c6670c865-1eaf-4d83-93e9-e46c89570262",
      "tone": "bad",
      "title": "Founders High (demo)",
      "value": "47 of 100",
      "detail": "1 inspection failing · 0 pieces of equipment past their life",
      "status": "From Maintenance, today"
     },
     {
      "id": "cb83e9099-76a9-4cc0-9f21-940bfde076eb",
      "tone": "warn",
      "title": "Cypress Creek Elementary (demo)",
      "value": "51 of 100",
      "detail": "0 inspections failing · 1 piece of equipment past its life",
      "status": "From Maintenance, today"
     },
     {
      "id": "c3fb0aa19-1df2-470f-a5f3-5f68461357f6",
      "tone": "warn",
      "title": "Riverbend Elementary (demo)",
      "value": "55 of 100",
      "detail": "0 inspections failing · 0 pieces of equipment past their life",
      "status": "From Maintenance, today"
     },
     {
      "id": "c96087082-d275-48a8-aba5-5fb854b9a3d1",
      "tone": "ok",
      "title": "Oak Park Middle (demo)",
      "value": "78 of 100",
      "detail": "0 inspections failing · 0 pieces of equipment past their life",
      "status": "From Maintenance, today"
     },
     {
      "id": "cc0d5a6c8-1d8c-42e0-b309-fe1e779dd11a",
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
      "id": "2159aa63-c92d-4488-a332-defb0698cb9c",
      "body": "Riverbend sits on 12 acres with one shared drive. Drainage is good. The north lot floods in a hard rain. Made up for the demo.",
      "title": "Riverbend Elementary (demo)",
      "detail": "As of Aug 25, 2026",
      "actions": [
       {
        "id": "drop",
        "args": {
         "p_id": "2159aa63-c92d-4488-a332-defb0698cb9c"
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
      "id": "kc0d5a6c8-1d8c-42e0-b309-fe1e779dd11a",
      "tone": "bad",
      "title": "Pecan Grove Elementary (demo)",
      "value": "431 of 420",
      "detail": "Holds 420, Architect's count of rooms (synthetic)",
      "status": "103% full"
     },
     {
      "id": "kb83e9099-76a9-4cc0-9f21-940bfde076eb",
      "tone": "warn",
      "title": "Cypress Creek Elementary (demo)",
      "value": "459 of 480",
      "detail": "Holds 480, Architect's count of rooms (synthetic)",
      "status": "96% full"
     },
     {
      "id": "k3fb0aa19-1df2-470f-a5f3-5f68461357f6",
      "tone": "ok",
      "title": "Riverbend Elementary (demo)",
      "value": "499 of 560",
      "detail": "Holds 560, Architect's count of rooms (synthetic)",
      "status": "89% full"
     },
     {
      "id": "k6670c865-1eaf-4d83-93e9-e46c89570262",
      "tone": "ok",
      "title": "Founders High (demo)",
      "value": "936 of 1100",
      "detail": "Holds 1,100, Architect's count of rooms (synthetic)",
      "status": "85% full"
     },
     {
      "id": "kfa851f32-c3c8-4c32-a32f-8536eb86a5e3",
      "tone": "ok",
      "title": "Lakeview Middle (demo)",
      "value": "349 of 420",
      "detail": "Holds 420, Architect's count of rooms (synthetic)",
      "status": "83% full"
     },
     {
      "id": "k96087082-d275-48a8-aba5-5fb854b9a3d1",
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
      "id": "644ccbee-70e3-44e0-a27f-5c68155e64c6",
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
         "p_id": "644ccbee-70e3-44e0-a27f-5c68155e64c6",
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
      "id": "01b90851-57a0-45df-94b7-ccc7daaaa3e5",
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
         "p_id": "01b90851-57a0-45df-94b7-ccc7daaaa3e5",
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
      "id": "fdc024b9-fb62-40fe-9a0c-15a1d7dbe8d2",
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
         "p_id": "fdc024b9-fb62-40fe-9a0c-15a1d7dbe8d2",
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
      "id": "e3fe0f39-0bff-4e3f-82c6-7cf590915198",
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
         "p_id": "e3fe0f39-0bff-4e3f-82c6-7cf590915198",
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
   "today": "2026-12-23"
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
      "id": "62470dd8-53cc-497c-a524-700ea630ee19",
      "title": "Riverbend schedule, update 2 (synthetic).xml",
      "value": "Finishes Jul 24, 2028",
      "detail": "As of Dec 19, 2026 · Microsoft Project · Demo Project Manager",
      "status": "Newest"
     },
     {
      "id": "ba3782f4-c8a4-42da-bfef-440afe3b694e",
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
    "value": "1"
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
      "status": "Due Dec 23, 2026",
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
      "id": "332916ed-8ac2-4d49-a1fb-432ac6c7d511",
      "tone": "bad",
      "title": "Send the revised schedule for the west wing",
      "detail": "Gulf Coast Builders · Weekly site meeting, Dec 16, 2026",
      "status": "Late, due Dec 22, 2026",
      "actions": [
       {
        "id": "done",
        "args": {
         "p_id": "332916ed-8ac2-4d49-a1fb-432ac6c7d511"
        },
        "call": "finish_site_action",
        "done": "Done.",
        "label": "It is done",
        "fields": []
       }
      ]
     },
     {
      "id": "fce77ccd-652e-4f9b-8c8f-893119e891ee",
      "title": "Confirm the move dates with the campus",
      "detail": "Demo Project Manager · Weekly site meeting, Dec 16, 2026",
      "status": "Due Dec 26, 2026",
      "actions": [
       {
        "id": "done",
        "args": {
         "p_id": "fce77ccd-652e-4f9b-8c8f-893119e891ee"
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
     "id": "f17a86a0-e106-412b-b440-7636d62a4fa6",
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
     "id": "6f88ed88-fca1-48b0-abff-9078f5c2fbfc",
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
     "id": "cd30cfd6-6e29-4120-a767-e3249f03b98d",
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
     "id": "3fb0aa19-1df2-470f-a5f3-5f68461357f6",
     "lat": 30.97,
     "lng": -97.002,
     "name": "Riverbend Elementary (demo)"
    },
    {
     "id": "b83e9099-76a9-4cc0-9f21-940bfde076eb",
     "lat": 30.99,
     "lng": -97.03,
     "name": "Cypress Creek Elementary (demo)"
    },
    {
     "id": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a",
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
      "id": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a",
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
      "id": "3fb0aa19-1df2-470f-a5f3-5f68461357f6",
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
      "id": "b83e9099-76a9-4cc0-9f21-940bfde076eb",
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
      "id": "b83e9099-76a9-4cc0-9f21-940bfde076eb96087082-d275-48a8-aba5-5fb854b9a3d1",
      "title": "Cypress Creek Elementary (demo) to Oak Park Middle (demo)",
      "value": "100%",
      "detail": "320 students"
     },
     {
      "id": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11afa851f32-c3c8-4c32-a32f-8536eb86a5e3",
      "title": "Pecan Grove Elementary (demo) to Lakeview Middle (demo)",
      "value": "100%",
      "detail": "550 students"
     },
     {
      "id": "3fb0aa19-1df2-470f-a5f3-5f68461357f696087082-d275-48a8-aba5-5fb854b9a3d1",
      "title": "Riverbend Elementary (demo) to Oak Park Middle (demo)",
      "value": "50%",
      "detail": "240 students"
     },
     {
      "id": "3fb0aa19-1df2-470f-a5f3-5f68461357f6fa851f32-c3c8-4c32-a32f-8536eb86a5e3",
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
      "id": "f17a86a0-e106-412b-b440-7636d62a4fa6",
      "title": "Cypress Creek Elementary (demo)",
      "detail": "Elementary · 4 corners"
     },
     {
      "id": "6f88ed88-fca1-48b0-abff-9078f5c2fbfc",
      "title": "Pecan Grove Elementary (demo)",
      "detail": "Elementary · 4 corners"
     },
     {
      "id": "cd30cfd6-6e29-4120-a767-e3249f03b98d",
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
        "Dec 23, 2026, 5:12 PM"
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
    "label": "Lunch accounts below zero",
    "value": "1",
    "detail": "Find the student to see one"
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
      "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6",
      "options": [
       {
        "label": "Riverbend Elementary (demo)",
        "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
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
      "id": "b0d41ea1-c382-4714-94ff-3db03fb3a457",
      "body": "Buses run on their usual times.",
      "title": "Classes start again",
      "detail": "Tue, Jan 5 · Every campus"
     },
     {
      "id": "d4456323-2dbc-43ec-ba29-b2375a261385",
      "body": "Bring a favorite book. Dinner is at 5:30 PM.",
      "title": "Family reading night",
      "detail": "Tue, Jan 12 · 6:00 PM · Library · Riverbend Elementary (demo)",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "d4456323-2dbc-43ec-ba29-b2375a261385"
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
          "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6",
          "options": [
           {
            "label": "Riverbend Elementary (demo)",
            "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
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
         "p_id": "d4456323-2dbc-43ec-ba29-b2375a261385"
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
      "id": "622b4b29-438e-4ada-ab93-3bce23d75a9a",
      "body": "Order forms go home the week before.",
      "title": "Picture day",
      "detail": "Tue, Jan 19 · Gym · Riverbend Elementary (demo)",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "622b4b29-438e-4ada-ab93-3bce23d75a9a"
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
          "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6",
          "options": [
           {
            "label": "Riverbend Elementary (demo)",
            "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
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
         "p_id": "622b4b29-438e-4ada-ab93-3bce23d75a9a"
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
      "id": "9aae5677-873f-48c9-8814-6c9a57d1fefc",
      "title": "Grade 3 science museum trip",
      "detail": "Tue, Jan 26 · 8:15 AM · Leaves from the front door · Riverbend Elementary (demo)",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "9aae5677-873f-48c9-8814-6c9a57d1fefc"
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
          "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6",
          "options": [
           {
            "label": "Riverbend Elementary (demo)",
            "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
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
         "p_id": "9aae5677-873f-48c9-8814-6c9a57d1fefc"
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
      "id": "0ccf0275-c694-42c3-980b-d274dd1b8232",
      "title": "Spring music program",
      "detail": "Tue, Feb 23 · 6:30 PM · Cafeteria · Riverbend Elementary (demo)",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "0ccf0275-c694-42c3-980b-d274dd1b8232"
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
          "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6",
          "options": [
           {
            "label": "Riverbend Elementary (demo)",
            "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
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
         "p_id": "0ccf0275-c694-42c3-980b-d274dd1b8232"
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
 "projects/Drawings#": {
  "ref": "sheet:7422230a-3c27-4406-a67f-bfa613e5fb32",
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
     "p_id": "7422230a-3c27-4406-a67f-bfa613e5fb32",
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
   "id": "7422230a-3c27-4406-a67f-bfa613e5fb32",
   "pin": {
    "id": "pin",
    "args": {
     "p_sheet": "7422230a-3c27-4406-a67f-bfa613e5fb32"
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
     "p_sheet": "7422230a-3c27-4406-a67f-bfa613e5fb32"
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
     "id": "3fc3d3a6-ef57-4c27-ac61-7cf4af7332a9",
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
     "id": "76fa0bf7-6c60-4662-9301-b62de029c5e4",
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
      "id": "3fc3d3a6-ef57-4c27-ac61-7cf4af7332a9",
      "tone": "bad",
      "title": "Patch the wall at the old thermostat",
      "detail": "FI-109 · Demo Construction Director",
      "status": "Open",
      "actions": [
       {
        "id": "off",
        "args": {
         "p_id": "3fc3d3a6-ef57-4c27-ac61-7cf4af7332a9"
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
      "id": "76fa0bf7-6c60-4662-9301-b62de029c5e4",
      "tone": "warn",
      "title": "Which way does the vestibule door swing?",
      "detail": "RFI-105 · Demo Construction Director",
      "status": "Open",
      "actions": [
       {
        "id": "off",
        "args": {
         "p_id": "76fa0bf7-6c60-4662-9301-b62de029c5e4"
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
      "id": "7422230a-3c27-4406-a67f-bfa613e5fb32",
      "tone": "ok",
      "title": "Addendum 2",
      "detail": "Dec 3, 2026",
      "status": "Newest"
     },
     {
      "id": "20b4f668-c96a-4d6a-ac14-fbc99928367f",
      "open": {
       "ref": "sheet:20b4f668-c96a-4d6a-ac14-fbc99928367f"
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
    "detail": "Opened Dec 23, 2026, 5:12 PM"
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
      "id": "8bf79386-4055-4909-a386-62b2d58bc3a3",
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
      "detail": "Signed by Ines Calder (demo) · Sent Dec 19, 2026, 5:12 PM",
      "status": "Match to a vendor",
      "actions": [
       {
        "id": "match",
        "args": {
         "p_firm": "1115f885-1e38-4e85-a133-0f866bf8c446"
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
      "id": "5f3763ce-0d68-48ec-a1c6-23a93366d47b",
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
      "detail": "Signed by Marisol Trent (demo) · Sent Dec 19, 2026, 5:12 PM"
     },
     {
      "id": "f373dc7e-26b3-46f7-a22a-6ea7c44e1957",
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
      "detail": "Signed by Lee Abbott (demo) · Sent Dec 20, 2026, 5:12 PM"
     },
     {
      "id": "66169447-e32c-4858-8c73-9f2898cd0c11",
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
      "detail": "Signed by Dana Whitlock (demo) · Sent Dec 20, 2026, 5:12 PM"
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
      "id": "ba33d6ef-8c03-4500-b1c6-4cad1726e2d5",
      "files": [
       {
        "path": "sample/c-100.pdf",
        "title": "Open it"
       }
      ],
      "title": "Bid form and site plan",
      "detail": "Package · Dec 23, 2026, 5:12 PM · Taken by 4 firms"
     }
    ],
    "empty": "Add the package. Firms cannot bid without one.",
    "title": "Files"
   }
  ]
 },
 "learning/Master courses#": {
  "ref": "86212533-66b3-4c2a-b999-a250ac0218a9",
  "back": {
   "label": "All master courses",
   "screen": "Master courses"
  },
  "intro": "Math, Grade 3 · Last sent Dec 23, 2026, 6:36 PM",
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
     "p_master": "86212533-66b3-4c2a-b999-a250ac0218a9"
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
     "p_master": "86212533-66b3-4c2a-b999-a250ac0218a9"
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
     "p_master": "86212533-66b3-4c2a-b999-a250ac0218a9"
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
       "ref": "86212533-66b3-4c2a-b999-a250ac0218a9",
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
      "id": "57340cbe-323c-472b-9b1e-03bfa7b024aa",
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
      "id": "241ba33a-805a-4202-84cb-406ca7df7e1c",
      "title": "Math, Grade 3 (period 2) (demo)",
      "detail": "Cypress Creek Elementary (demo) · Wren Castellano (synthetic)",
      "actions": [
       {
        "id": "stop",
        "args": {
         "p_class": "241ba33a-805a-4202-84cb-406ca7df7e1c"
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
      "id": "dac2721c-2474-4e6e-8117-c052a57104db",
      "title": "Math, Grade 3 (period 1)",
      "detail": "Riverbend Elementary (demo) · Demo Teacher",
      "actions": [
       {
        "id": "stop",
        "args": {
         "p_class": "dac2721c-2474-4e6e-8117-c052a57104db"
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
  "ref": "48f3cbdd-f470-41fa-8273-3a60e45dd146",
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
     "p_test": "48f3cbdd-f470-41fa-8273-3a60e45dd146"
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
     "p_test": "48f3cbdd-f470-41fa-8273-3a60e45dd146"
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
   },
   {
    "id": "away",
    "args": {
     "p_test": "48f3cbdd-f470-41fa-8273-3a60e45dd146"
    },
    "call": "put_away_district_test",
    "done": "Put away.",
    "label": "Put it away",
    "style": "destructive",
    "fields": [],
    "confirm": "Take this test off the list? Classes keep their copies and students keep their grades."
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
       "ref": "db2d5edd-f387-4a5d-9088-8d0fdc2cefe3|edit",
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
      "id": "47ba6bdc-f65a-4729-b193-1b722657806a",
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
       "p_test": "48f3cbdd-f470-41fa-8273-3a60e45dd146"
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
          "value": "133cccc1-6085-47da-8ee9-42dd40d93457"
         },
         {
          "label": "Art I",
          "value": "068ad9b2-40bb-4144-9349-fa2016a9898c"
         },
         {
          "label": "Biology",
          "value": "f95e9e59-03c3-4929-9b1d-3dea7c743a02"
         },
         {
          "label": "Chemistry",
          "value": "5ef4c505-e36a-4768-9f96-1dd71b519a58"
         },
         {
          "label": "English III",
          "value": "87210cb5-19a0-4db9-8e27-3b33c5715501"
         },
         {
          "label": "English, Grade 6",
          "value": "cd101fc5-b2a9-454f-ad78-55fa1a0f3ac6"
         },
         {
          "label": "Health",
          "value": "ebb4290e-e3a0-4a6b-8600-8bf49facb8b6"
         },
         {
          "label": "Kindergarten",
          "value": "cae2213c-c633-452f-ac54-0c937da8ae6b"
         },
         {
          "label": "Math, Grade 7",
          "value": "ca1cce64-c246-4d17-ba7f-bd63e96295ed"
         },
         {
          "label": "Reading, Grade 3",
          "value": "194ced44-c41f-4cd4-9d8a-b3eaafd7c95e"
         },
         {
          "label": "Spanish II",
          "value": "5ccf3d38-08a1-4f94-9731-8e6dec316f53"
         },
         {
          "label": "Speech",
          "value": "8e1e19e7-9370-4991-b643-a2b5fb2d6f6d"
         },
         {
          "label": "U.S. History",
          "value": "d00a5c87-7ebf-44cb-97b3-8cf2863698af"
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
       "p_test": "48f3cbdd-f470-41fa-8273-3a60e45dd146"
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
          "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb"
         },
         {
          "label": "Founders High",
          "value": "6670c865-1eaf-4d83-93e9-e46c89570262"
         },
         {
          "label": "Lakeview Middle",
          "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3"
         },
         {
          "label": "Riverbend Elementary",
          "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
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
      "id": "b83e9099-76a9-4cc0-9f21-940bfde076eb",
      "open": {
       "ref": "48f3cbdd-f470-41fa-8273-3a60e45dd146|b83e9099-76a9-4cc0-9f21-940bfde076eb",
       "screen": "District tests"
      },
      "title": "Cypress Creek Elementary (demo)",
      "value": "74%",
      "detail": "7 of 8 turned in · 1 class"
     },
     {
      "id": "3fb0aa19-1df2-470f-a5f3-5f68461357f6",
      "open": {
       "ref": "48f3cbdd-f470-41fa-8273-3a60e45dd146|3fb0aa19-1df2-470f-a5f3-5f68461357f6",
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
      "value": "64%",
      "detail": "Demo: adds and subtracts within 1,000 (synthetic) · 2 questions",
      "status": "Look again"
     },
     {
      "id": "DM3.2",
      "title": "DM3.2",
      "value": "79%",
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
        "value": "15"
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
      "value": "83%",
      "detail": "18 students · DM3.2"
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
        "value": "15"
       },
       {
        "title": "They are the same",
        "value": "0"
       }
      ],
      "title": "2. Which is greater?",
      "value": "83%",
      "detail": "18 students · DM3.2"
     },
     {
      "id": "q3",
      "title": "3. What is 356 + 278?",
      "value": "72%",
      "detail": "18 students · DM3.1"
     },
     {
      "id": "q4",
      "tone": "warn",
      "lines": [
       {
        "title": "True",
        "value": "8"
       },
       {
        "title": "False (right)",
        "value": "10"
       }
      ],
      "title": "4. 500 - 125 is 385.",
      "value": "56%",
      "detail": "18 students · DM3.1",
      "status": "Look again"
     },
     {
      "id": "q5",
      "title": "5. Mara cut a ribbon in 4 equal parts and used 3. What fraction is left? Tell how you know.",
      "value": "75%",
      "detail": "18 students · 2 to mark · DM3.2"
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
        "value": "6113d3b0-83b8-45b6-be05-fcf585e4c358"
       },
       {
        "label": "Cypress Creek Elementary (demo)",
        "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb"
       },
       {
        "label": "Founders High (demo)",
        "value": "6670c865-1eaf-4d83-93e9-e46c89570262"
       },
       {
        "label": "Lakeview Middle (demo)",
        "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3"
       },
       {
        "label": "Oak Park Middle (demo)",
        "value": "96087082-d275-48a8-aba5-5fb854b9a3d1"
       },
       {
        "label": "Pecan Grove Elementary (demo)",
        "value": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a"
       },
       {
        "label": "Riverbend Elementary (demo)",
        "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
       },
       {
        "label": "Technology depot (demo)",
        "value": "f1f3714e-b618-4591-b4d9-af5abae655b9"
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
     "id": "beb86ac1-a221-477c-a381-b37c4e07c2ae",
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
     "id": "f6f48e33-c0da-4bc4-a15f-104d3f11baeb",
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
     "id": "af788f27-26b9-4b68-bff8-f1d192141bab",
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
     "id": "3fb0aa19-1df2-470f-a5f3-5f68461357f6",
     "lat": 30.97,
     "lng": -97.002,
     "name": "Riverbend Elementary (demo)"
    },
    {
     "id": "b83e9099-76a9-4cc0-9f21-940bfde076eb",
     "lat": 30.99,
     "lng": -97.03,
     "name": "Cypress Creek Elementary (demo)"
    },
    {
     "id": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a",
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
        "value": "6113d3b0-83b8-45b6-be05-fcf585e4c358"
       },
       {
        "label": "Cypress Creek Elementary (demo)",
        "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb"
       },
       {
        "label": "Founders High (demo)",
        "value": "6670c865-1eaf-4d83-93e9-e46c89570262"
       },
       {
        "label": "Lakeview Middle (demo)",
        "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3"
       },
       {
        "label": "Oak Park Middle (demo)",
        "value": "96087082-d275-48a8-aba5-5fb854b9a3d1"
       },
       {
        "label": "Pecan Grove Elementary (demo)",
        "value": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a"
       },
       {
        "label": "Riverbend Elementary (demo)",
        "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
       },
       {
        "label": "Technology depot (demo)",
        "value": "f1f3714e-b618-4591-b4d9-af5abae655b9"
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
      "id": "b83e9099-76a9-4cc0-9f21-940bfde076eb",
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
      "id": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a",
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
      "id": "3fb0aa19-1df2-470f-a5f3-5f68461357f6",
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
      "id": "b83e9099-76a9-4cc0-9f21-940bfde076eb96087082-d275-48a8-aba5-5fb854b9a3d1",
      "title": "Cypress Creek Elementary (demo) to Oak Park Middle (demo)",
      "value": "67%",
      "detail": "320 students"
     },
     {
      "id": "b83e9099-76a9-4cc0-9f21-940bfde076ebfa851f32-c3c8-4c32-a32f-8536eb86a5e3",
      "title": "Cypress Creek Elementary (demo) to Lakeview Middle (demo)",
      "value": "31%",
      "detail": "150 students"
     },
     {
      "id": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11afa851f32-c3c8-4c32-a32f-8536eb86a5e3",
      "title": "Pecan Grove Elementary (demo) to Lakeview Middle (demo)",
      "value": "100%",
      "detail": "390 students"
     },
     {
      "id": "3fb0aa19-1df2-470f-a5f3-5f68461357f696087082-d275-48a8-aba5-5fb854b9a3d1",
      "title": "Riverbend Elementary (demo) to Oak Park Middle (demo)",
      "value": "50%",
      "detail": "240 students"
     },
     {
      "id": "3fb0aa19-1df2-470f-a5f3-5f68461357f6fa851f32-c3c8-4c32-a32f-8536eb86a5e3",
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
      "id": "beb86ac1-a221-477c-a381-b37c4e07c2ae",
      "title": "Cypress Creek Elementary (demo)",
      "detail": "Elementary · 4 corners",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "beb86ac1-a221-477c-a381-b37c4e07c2ae",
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
          "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "6113d3b0-83b8-45b6-be05-fcf585e4c358"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb"
           },
           {
            "label": "Founders High (demo)",
            "value": "6670c865-1eaf-4d83-93e9-e46c89570262"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "96087082-d275-48a8-aba5-5fb854b9a3d1"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
           },
           {
            "label": "Technology depot (demo)",
            "value": "f1f3714e-b618-4591-b4d9-af5abae655b9"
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
         "p_id": "beb86ac1-a221-477c-a381-b37c4e07c2ae",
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
      "id": "f6f48e33-c0da-4bc4-a15f-104d3f11baeb",
      "title": "Pecan Grove Elementary (demo)",
      "detail": "Elementary · 4 corners",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "f6f48e33-c0da-4bc4-a15f-104d3f11baeb",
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
          "value": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "6113d3b0-83b8-45b6-be05-fcf585e4c358"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb"
           },
           {
            "label": "Founders High (demo)",
            "value": "6670c865-1eaf-4d83-93e9-e46c89570262"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "96087082-d275-48a8-aba5-5fb854b9a3d1"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
           },
           {
            "label": "Technology depot (demo)",
            "value": "f1f3714e-b618-4591-b4d9-af5abae655b9"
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
         "p_id": "f6f48e33-c0da-4bc4-a15f-104d3f11baeb",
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
      "id": "af788f27-26b9-4b68-bff8-f1d192141bab",
      "title": "Riverbend Elementary (demo)",
      "detail": "Elementary · 4 corners",
      "actions": [
       {
        "id": "edit",
        "args": {
         "p_id": "af788f27-26b9-4b68-bff8-f1d192141bab",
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
          "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6",
          "options": [
           {
            "label": "Central warehouse (demo)",
            "value": "6113d3b0-83b8-45b6-be05-fcf585e4c358"
           },
           {
            "label": "Cypress Creek Elementary (demo)",
            "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb"
           },
           {
            "label": "Founders High (demo)",
            "value": "6670c865-1eaf-4d83-93e9-e46c89570262"
           },
           {
            "label": "Lakeview Middle (demo)",
            "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3"
           },
           {
            "label": "Oak Park Middle (demo)",
            "value": "96087082-d275-48a8-aba5-5fb854b9a3d1"
           },
           {
            "label": "Pecan Grove Elementary (demo)",
            "value": "c0d5a6c8-1d8c-42e0-b309-fe1e779dd11a"
           },
           {
            "label": "Riverbend Elementary (demo)",
            "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
           },
           {
            "label": "Technology depot (demo)",
            "value": "f1f3714e-b618-4591-b4d9-af5abae655b9"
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
         "p_id": "af788f27-26b9-4b68-bff8-f1d192141bab",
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
       "value": "2026-12-23",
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
         "Demo Construction Director, Dec 23, 2026, 5:12 PM"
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
         "Demo Construction Director, Dec 23, 2026, 5:12 PM"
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
         "Demo Construction Director, Dec 23, 2026, 5:12 PM"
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
         "Demo Construction Director, Dec 23, 2026, 5:12 PM"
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
         "Demo Construction Director, Dec 23, 2026, 5:12 PM"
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
         "Demo Construction Director, Dec 23, 2026, 5:12 PM"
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
         "Demo Construction Director, Dec 23, 2026, 5:12 PM"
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
         "Demo Construction Director, Dec 23, 2026, 5:12 PM"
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
       "status": "Due Dec 23, 2026",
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
       "id": "ad7a7bda-d505-4dfc-b350-b03ff796f1d9",
       "open": {
        "ref": "sheet:ad7a7bda-d505-4dfc-b350-b03ff796f1d9"
       },
       "title": "C-100 Site and paving plan",
       "detail": "Civil · Issued for construction, Aug 25, 2026"
      },
      {
       "id": "7422230a-3c27-4406-a67f-bfa613e5fb32",
       "open": {
        "ref": "sheet:7422230a-3c27-4406-a67f-bfa613e5fb32"
       },
       "title": "A-101 First floor plan, east wing",
       "detail": "Architectural · Addendum 2, Dec 3, 2026"
      },
      {
       "id": "bd06c83c-c671-41b8-8950-de16badf9c8e",
       "open": {
        "ref": "sheet:bd06c83c-c671-41b8-8950-de16badf9c8e"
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
       "id": "c4918c15-6223-4698-a785-f2e21511acfb",
       "tone": "ok",
       "title": "Bayou Electric (demo)",
       "value": "$608,000.00",
       "detail": "November 2026 · Electrical",
       "status": "Certified small business"
      },
      {
       "id": "116721af-fb11-491f-90cc-d81adfeb77f2",
       "title": "Coastal Mechanical (demo)",
       "value": "$1,121,000.00",
       "detail": "November 2026 · Heating and cooling"
      },
      {
       "id": "9d888438-4e09-475e-87ed-0fc84c96d386",
       "tone": "ok",
       "title": "Lone Pine Drywall (demo)",
       "value": "$675,000.00",
       "detail": "November 2026 · Drywall and ceilings",
       "status": "Certified small business"
      },
      {
       "id": "8f5fa6ff-9b21-4a85-9835-abdfdbed7848",
       "tone": "ok",
       "title": "Prairie Concrete (demo)",
       "value": "$513,000.00",
       "detail": "November 2026 · Concrete",
       "status": "Certified small business"
      },
      {
       "id": "671f7f15-b8f3-4613-95c5-085592fa4cf7",
       "tone": "ok",
       "title": "Bayou Electric (demo)",
       "value": "$672,000.00",
       "detail": "October 2026 · Electrical",
       "status": "Certified small business"
      },
      {
       "id": "d5466ff1-01d8-442f-b3f7-35d76d809475",
       "title": "Coastal Mechanical (demo)",
       "value": "$1,239,000.00",
       "detail": "October 2026 · Heating and cooling"
      },
      {
       "id": "6d2dca17-01b0-4093-872f-09508e670ff9",
       "tone": "ok",
       "title": "Lone Pine Drywall (demo)",
       "value": "$746,000.00",
       "detail": "October 2026 · Drywall and ceilings",
       "status": "Certified small business"
      },
      {
       "id": "87c6a909-bd33-4c66-8ae8-c38a4ab8e732",
       "tone": "ok",
       "title": "Prairie Concrete (demo)",
       "value": "$567,000.00",
       "detail": "October 2026 · Concrete",
       "status": "Certified small business"
      },
      {
       "id": "3776d6d2-7e95-472c-92d4-732eb5a4055a",
       "tone": "ok",
       "title": "Bayou Electric (demo)",
       "value": "$736,000.00",
       "detail": "September 2026 · Electrical",
       "status": "Certified small business"
      },
      {
       "id": "ebc3e2c7-2332-4714-956f-6139e2526d19",
       "title": "Coastal Mechanical (demo)",
       "value": "$1,357,000.00",
       "detail": "September 2026 · Heating and cooling"
      },
      {
       "id": "652b66f4-41d2-46fc-8b25-1696591fb714",
       "tone": "ok",
       "title": "Lone Pine Drywall (demo)",
       "value": "$817,000.00",
       "detail": "September 2026 · Drywall and ceilings",
       "status": "Certified small business"
      },
      {
       "id": "db31a6b0-5989-43a0-8f46-0918d808e3b1",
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
       "id": "ca7ff7a4-2327-4594-8813-d34a7821dd1f",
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
          "p_ref": "ca7ff7a4-2327-4594-8813-d34a7821dd1f",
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
       "id": "2e7733b6-fa8f-4262-9dcd-0f4eeb0d96f3",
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
          "p_ref": "2e7733b6-fa8f-4262-9dcd-0f4eeb0d96f3",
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
       "id": "ea3f4ce8-49c4-4fd7-8b3a-cbde2da5b130",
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
          "p_ref": "ea3f4ce8-49c4-4fd7-8b3a-cbde2da5b130",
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
       "id": "d2dec438-2b4d-4c31-90e4-9fe91d85ed50",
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
          "p_ref": "d2dec438-2b4d-4c31-90e4-9fe91d85ed50",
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
       "id": "36925b8e-bd3f-4646-bd7e-0a637c91e5f1",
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
          "p_ref": "36925b8e-bd3f-4646-bd7e-0a637c91e5f1",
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
       "id": "59301b29-b703-4720-91ea-483d288551ad",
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
          "p_ref": "59301b29-b703-4720-91ea-483d288551ad",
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
       "id": "715a4873-4fe7-4c06-8765-8bb5f2f9193c",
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
          "p_ref": "715a4873-4fe7-4c06-8765-8bb5f2f9193c",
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
       "id": "7a7054ac-fe98-4024-a3f6-b2e6cbf84bce",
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
          "p_ref": "7a7054ac-fe98-4024-a3f6-b2e6cbf84bce",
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
       "id": "99475a5d-22cf-4573-8c49-4b81669187c5",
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
          "p_ref": "99475a5d-22cf-4573-8c49-4b81669187c5",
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
       "id": "d509e6ab-b2ad-4bb7-9f94-f478437da9a5",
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
          "p_ref": "d509e6ab-b2ad-4bb7-9f94-f478437da9a5",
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
       "id": "c2f42cb4-8f26-40d7-a8c5-9e071306da83",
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
          "p_ref": "c2f42cb4-8f26-40d7-a8c5-9e071306da83",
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
       "id": "2e972dbf-83e2-4237-8cb9-acad0fee660a",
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
          "p_ref": "2e972dbf-83e2-4237-8cb9-acad0fee660a",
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
       "id": "0d3e0b27-b82d-4f8b-b36d-b95d6fef3ab0",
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
          "p_ref": "0d3e0b27-b82d-4f8b-b36d-b95d6fef3ab0",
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
       "id": "3f66e726-2a1d-482d-ae3b-141f63c8c6c7",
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
          "p_ref": "3f66e726-2a1d-482d-ae3b-141f63c8c6c7",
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
       "id": "66169447-e32c-4858-8c73-9f2898cd0c11",
       "open": {
        "ref": "SOL-DEMO-4"
       },
       "tone": "ok",
       "title": "Playground shade at three campuses (demo)",
       "detail": "SOL-DEMO-4 · Sent Dec 20, 2026, 5:12 PM · Receipt Z1G4T8MC5Q",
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
     "detail": "By the district's clock. It is now Dec 23, 2026, 6:36 PM"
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
       "id": "64914589-39ad-4709-9b13-c684485b49b2",
       "tone": "warn",
       "files": [
        {
         "path": "sample/e-101.pdf",
         "title": "Open it"
        }
       ],
       "title": "Bid form and electrical plan",
       "detail": "Package · Dec 23, 2026, 5:12 PM"
      },
      {
       "id": "6c7a8b6f-9d94-4c29-98c1-a3c2e1973b5a",
       "tone": "warn",
       "title": "Addendum 1, pole footings",
       "detail": "Addendum · Dec 23, 2026, 5:12 PM",
       "status": "Not taken yet"
      }
     ],
     "empty": "None yet.",
     "title": "Files from the district"
    },
    {
     "rows": [
      {
       "id": "8b8497e0-14ff-4ac3-b7a8-add8345a823c",
       "body": "No. An engineer checked them in October. The letter is in the addendum.",
       "tone": "ok",
       "title": "Do the existing poles need a new footing?",
       "status": "Answered"
      },
      {
       "id": "3c1dc845-4d2c-45a9-bb74-32c844033a32",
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
   }
  ],
  "district": "Demo ISD",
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
       "id": "fed59fe3-0fae-4523-aa08-5e2943f7b522",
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
       "id": "e7065796-68ec-4b96-bfcb-34a6ff5332d7",
       "title": "Varsity football vs. Riverside",
       "detail": "Wed, Dec 23, 7:00 PM · Stadium, home side",
       "status": "Athletics"
      },
      {
       "id": "e154af81-d970-438a-93ac-3667355a1e9f",
       "open": {
        "ref": "e154af81-d970-438a-93ac-3667355a1e9f",
        "screen": "Work"
       },
       "title": "Project check-in",
       "detail": "Kindergarten (period AM) · Due Mon, Dec 28, 4:00 PM",
       "status": "Turned in"
      },
      {
       "id": "gp-a48cca16-8269-4fb3-8ce1-92a0005a81e0",
       "title": "Second nine weeks ends",
       "detail": "Wed, Dec 30",
       "status": "Grades"
      },
      {
       "id": "a58e3aba-6a3c-48a7-a607-6f1767423288",
       "title": "Winter band concert",
       "detail": "Wed, Dec 30, 6:30 PM · Auditorium",
       "status": "Fine arts"
      },
      {
       "id": "b0d41ea1-c382-4714-94ff-3db03fb3a457",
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
   "intro": "Eli's classes. Open one to see the work.",
   "screen": "Grades",
   "allowed": true,
   "private": true,
   "student": "Eli",
   "sections": [
    {
     "rows": [
      {
       "id": "a45e8011-7bc3-4ee7-b241-e19c65cb6f7b",
       "open": {
        "ref": "a45e8011-7bc3-4ee7-b241-e19c65cb6f7b",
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
       "id": "b56e9fba-98ad-426e-aa97-330fa70b826f",
       "open": {
        "ref": "b56e9fba-98ad-426e-aa97-330fa70b826f",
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
       "id": "56db7ac9-4a17-4ac8-940c-5d526736947b",
       "open": {
        "ref": "56db7ac9-4a17-4ac8-940c-5d526736947b",
        "screen": "Messages"
       },
       "title": "Lena Ortiz (synthetic)",
       "detail": "Tue, Dec 15, 5:12 PM"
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
       "id": "e7065796-68ec-4b96-bfcb-34a6ff5332d7",
       "title": "Varsity football vs. Riverside",
       "detail": "Wed, Dec 23, 7:00 PM · Stadium, home side",
       "status": "Athletics"
      },
      {
       "id": "e154af81-d970-438a-93ac-3667355a1e9f",
       "open": {
        "ref": "e154af81-d970-438a-93ac-3667355a1e9f",
        "screen": "Work"
       },
       "title": "Project check-in",
       "detail": "Kindergarten (period AM) · Due Mon, Dec 28, 4:00 PM",
       "status": "Turned in"
      },
      {
       "id": "gp-a48cca16-8269-4fb3-8ce1-92a0005a81e0",
       "title": "Second nine weeks ends",
       "detail": "Wed, Dec 30",
       "status": "Grades"
      },
      {
       "id": "a58e3aba-6a3c-48a7-a607-6f1767423288",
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
     "detail": "As of Wed, Dec 23, 5:12 PM"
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
       "id": "fed59fe3-0fae-4523-aa08-5e2943f7b522",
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
           "fed59fe3-0fae-4523-aa08-5e2943f7b522"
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
       "id": "99c12905-ab82-4af6-be94-8c1237437183",
       "facts": [
        [
         "Balance after",
         "$3.25"
        ]
       ],
       "title": "Balance from the lunch system",
       "value": "$3.25",
       "detail": "Wed, Dec 23, 5:12 PM"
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
       "value": "2026-12-23",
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
       "id": "d7b8c276-ce9a-4b59-83ef-b11de09be69d",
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
         "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb"
        },
        {
         "label": "Founders High",
         "value": "6670c865-1eaf-4d83-93e9-e46c89570262"
        },
        {
         "label": "Lakeview Middle",
         "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3"
        },
        {
         "label": "Riverbend Elementary",
         "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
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
       "id": "b642fa72-98e5-41af-a8e2-ee39ce951c67",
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
       "id": "e7065796-68ec-4b96-bfcb-34a6ff5332d7",
       "title": "Varsity football vs. Riverside",
       "detail": "Wed, Dec 23, 7:00 PM · Stadium, home side",
       "status": "Athletics"
      },
      {
       "id": "a56c6b58-4f8f-4913-8b96-2721204bdff8",
       "open": {
        "ref": "a56c6b58-4f8f-4913-8b96-2721204bdff8",
        "screen": "Work"
       },
       "title": "Fractions check",
       "detail": "Math, Grade 3 (period 1) · Due Sat, Dec 26, 4:00 PM",
       "status": "Not started"
      },
      {
       "id": "eb50efaf-a2d2-4c0c-8273-eaeac83ce0d4",
       "open": {
        "ref": "eb50efaf-a2d2-4c0c-8273-eaeac83ce0d4",
        "screen": "Work"
       },
       "title": "Extra practice: number lines",
       "detail": "Math, Grade 3 (period 1) · Due Sun, Dec 27, 4:00 PM",
       "status": "Not started"
      },
      {
       "id": "56002545-6aea-49a3-888e-f03e5c319b44",
       "open": {
        "ref": "56002545-6aea-49a3-888e-f03e5c319b44",
        "screen": "Work"
       },
       "title": "Project check-in",
       "detail": "Reading, Grade 3 (period 2) · Due Mon, Dec 28, 4:00 PM",
       "status": "Turned in"
      },
      {
       "id": "02d2096d-90b4-4d18-85dc-2bd3d7540f91",
       "open": {
        "ref": "02d2096d-90b4-4d18-85dc-2bd3d7540f91",
        "screen": "Work"
       },
       "title": "Project check-in",
       "detail": "Math, Grade 3 (period 1) · Due Mon, Dec 28, 4:00 PM",
       "status": "Turned in"
      },
      {
       "id": "gp-a48cca16-8269-4fb3-8ce1-92a0005a81e0",
       "title": "Second nine weeks ends",
       "detail": "Wed, Dec 30",
       "status": "Grades"
      },
      {
       "id": "a58e3aba-6a3c-48a7-a607-6f1767423288",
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
   "intro": "Mia's classes. Open one to see the work.",
   "screen": "Grades",
   "allowed": true,
   "private": true,
   "student": "Mia",
   "sections": [
    {
     "rows": [
      {
       "id": "dac2721c-2474-4e6e-8117-c052a57104db",
       "open": {
        "ref": "dac2721c-2474-4e6e-8117-c052a57104db",
        "screen": "Class"
       },
       "title": "Math, Grade 3 (period 1)",
       "value": "83.2 B",
       "detail": "Demo Teacher · 3 pieces waiting to be graded"
      },
      {
       "id": "676d7064-28cd-48d6-9b20-d9e2bc42ece8",
       "open": {
        "ref": "676d7064-28cd-48d6-9b20-d9e2bc42ece8",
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
       "id": "630f1f11-434f-4557-a28c-3702e4590c3b",
       "open": {
        "ref": "630f1f11-434f-4557-a28c-3702e4590c3b",
        "screen": "Work"
       },
       "tone": "bad",
       "title": "Practice set 2",
       "detail": "Math, Grade 3 (period 1) · Due Sat, Dec 19, 4:00 PM",
       "status": "Missing"
      },
      {
       "id": "31e43f79-5805-48f7-b6e6-eccdc2fdc690",
       "open": {
        "ref": "31e43f79-5805-48f7-b6e6-eccdc2fdc690",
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
       "id": "b7a3e6c5-363d-4dcb-b8de-dfa995535333",
       "open": {
        "ref": "b7a3e6c5-363d-4dcb-b8de-dfa995535333",
        "screen": "Messages"
       },
       "tone": "warn",
       "title": "Demo Teacher",
       "detail": "Tue, Dec 22, 9:12 PM",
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
       "id": "e7065796-68ec-4b96-bfcb-34a6ff5332d7",
       "title": "Varsity football vs. Riverside",
       "detail": "Wed, Dec 23, 7:00 PM · Stadium, home side",
       "status": "Athletics"
      },
      {
       "id": "a56c6b58-4f8f-4913-8b96-2721204bdff8",
       "open": {
        "ref": "a56c6b58-4f8f-4913-8b96-2721204bdff8",
        "screen": "Work"
       },
       "title": "Fractions check",
       "detail": "Math, Grade 3 (period 1) · Due Sat, Dec 26, 4:00 PM",
       "status": "Not started"
      },
      {
       "id": "eb50efaf-a2d2-4c0c-8273-eaeac83ce0d4",
       "open": {
        "ref": "eb50efaf-a2d2-4c0c-8273-eaeac83ce0d4",
        "screen": "Work"
       },
       "title": "Extra practice: number lines",
       "detail": "Math, Grade 3 (period 1) · Due Sun, Dec 27, 4:00 PM",
       "status": "Not started"
      },
      {
       "id": "56002545-6aea-49a3-888e-f03e5c319b44",
       "open": {
        "ref": "56002545-6aea-49a3-888e-f03e5c319b44",
        "screen": "Work"
       },
       "title": "Project check-in",
       "detail": "Reading, Grade 3 (period 2) · Due Mon, Dec 28, 4:00 PM",
       "status": "Turned in"
      },
      {
       "id": "02d2096d-90b4-4d18-85dc-2bd3d7540f91",
       "open": {
        "ref": "02d2096d-90b4-4d18-85dc-2bd3d7540f91",
        "screen": "Work"
       },
       "title": "Project check-in",
       "detail": "Math, Grade 3 (period 1) · Due Mon, Dec 28, 4:00 PM",
       "status": "Turned in"
      },
      {
       "id": "gp-a48cca16-8269-4fb3-8ce1-92a0005a81e0",
       "title": "Second nine weeks ends",
       "detail": "Wed, Dec 30",
       "status": "Grades"
      },
      {
       "id": "a58e3aba-6a3c-48a7-a607-6f1767423288",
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
     "detail": "As of Wed, Dec 23, 5:12 PM"
    }
   ],
   "screen": "Fees and lunch",
   "actions": [
    {
     "id": "all",
     "args": {
      "p_mark": "{new}",
      "p_charges": [
       "94fcad92-536a-4f6d-91b7-cac0e38967d2",
       "67487a54-22b3-4000-84bb-03ecb737e286"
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
       "id": "67487a54-22b3-4000-84bb-03ecb737e286",
       "title": "Science museum trip",
       "value": "$12",
       "detail": "Fee · Due Thu, Dec 31",
       "actions": [
        {
         "id": "pay",
         "args": {
          "p_mark": "{new}",
          "p_charges": [
           "67487a54-22b3-4000-84bb-03ecb737e286"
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
       "id": "94fcad92-536a-4f6d-91b7-cac0e38967d2",
       "title": "Library book, late",
       "value": "$4.50",
       "detail": "Fine · Due Mon, Jan 4",
       "actions": [
        {
         "id": "pay",
         "args": {
          "p_mark": "{new}",
          "p_charges": [
           "94fcad92-536a-4f6d-91b7-cac0e38967d2"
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
       "id": "50e265fa-577c-4acf-93b7-5d3b71d6cd32",
       "facts": [
        [
         "Balance after",
         "$18.50"
        ]
       ],
       "title": "Balance from the lunch system",
       "value": "$18.50",
       "detail": "Wed, Dec 23, 5:12 PM"
      }
     ],
     "empty": "Nothing here yet.",
     "title": "Lunch account",
     "footer": "What was eaten each day isn't shown here."
    },
    {
     "rows": [
      {
       "id": "d733c4f1-d731-4cea-a7c9-b7abdc7cac8f",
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
       "value": "2026-12-23",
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
       "id": "148c1903-8a71-45c2-8a97-ef3391202e88",
       "title": "Math, Grade 3",
       "value": "83",
       "detail": "Demo Teacher"
      },
      {
       "id": "42b9b12d-df70-4dcc-ae3a-60c1ecf984b9",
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
       "id": "2e09d106-79a3-4dee-9eb6-6bf3012cd080",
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
         "value": "b83e9099-76a9-4cc0-9f21-940bfde076eb"
        },
        {
         "label": "Founders High",
         "value": "6670c865-1eaf-4d83-93e9-e46c89570262"
        },
        {
         "label": "Lakeview Middle",
         "value": "fa851f32-c3c8-4c32-a32f-8536eb86a5e3"
        },
        {
         "label": "Riverbend Elementary",
         "value": "3fb0aa19-1df2-470f-a5f3-5f68461357f6"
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
  "d5000000-0000-0000-0000-000000000002/Class": {
   "ref": "a45e8011-7bc3-4ee7-b241-e19c65cb6f7b",
   "back": {
    "label": "Grades",
    "screen": "Grades"
   },
   "intro": "Taught by Lena Ortiz (synthetic).",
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
       "id": "e154af81-d970-438a-93ac-3667355a1e9f",
       "open": {
        "ref": "e154af81-d970-438a-93ac-3667355a1e9f",
        "screen": "Work"
       },
       "title": "Project check-in",
       "detail": "Due Mon, Dec 28, 4:00 PM",
       "status": "Turned in"
      },
      {
       "id": "b56e9fba-98ad-426e-aa97-330fa70b826f",
       "open": {
        "ref": "b56e9fba-98ad-426e-aa97-330fa70b826f",
        "screen": "Work"
       },
       "tone": "bad",
       "title": "Practice set 2",
       "detail": "Due Sat, Dec 19, 4:00 PM",
       "status": "Missing"
      },
      {
       "id": "eeae868d-2865-4b4d-92cb-ad3550269a77",
       "open": {
        "ref": "eeae868d-2865-4b4d-92cb-ad3550269a77",
        "screen": "Work"
       },
       "title": "Paper quiz",
       "detail": "Due Mon, Dec 14, 4:00 PM",
       "status": "Not graded yet"
      },
      {
       "id": "e4ab85bd-32d3-4bae-aa45-24b5dc48b283",
       "open": {
        "ref": "e4ab85bd-32d3-4bae-aa45-24b5dc48b283",
        "screen": "Work"
       },
       "tone": "ok",
       "title": "Unit quiz",
       "value": "41 of 50",
       "detail": "Due Fri, Dec 11, 4:00 PM",
       "status": "Graded"
      },
      {
       "id": "05a27928-33ad-408f-ba31-2cc9782ba00d",
       "open": {
        "ref": "05a27928-33ad-408f-ba31-2cc9782ba00d",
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
   "ref": "e154af81-d970-438a-93ac-3667355a1e9f",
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
       "title": "Turned in Mon, Dec 21, 5:12 PM"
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
       "id": "3c359cfd-e9b1-473b-93f1-e6e9dab31ae7",
       "open": {
        "ref": "3c359cfd-e9b1-473b-93f1-e6e9dab31ae7",
        "screen": "Work"
       },
       "tone": "bad",
       "title": "Practice set 2",
       "detail": "Biology (period 4) · Due Sat, Dec 19, 4:00 PM",
       "status": "Missing"
      },
      {
       "id": "97276261-2f51-4c0d-88b3-f8f30387fcb8",
       "open": {
        "ref": "97276261-2f51-4c0d-88b3-f8f30387fcb8",
        "screen": "Work"
       },
       "title": "Project check-in",
       "detail": "U.S. History (period 1) · Due Mon, Dec 28, 4:00 PM",
       "status": "Not started"
      },
      {
       "id": "f0c02b74-3da0-4acd-a3dc-91d7ffb8c9de",
       "open": {
        "ref": "f0c02b74-3da0-4acd-a3dc-91d7ffb8c9de",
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
       "id": "d5d66e66-d547-4381-b0d8-17d55faa2d4d",
       "open": {
        "screen": "Books and devices"
       },
       "tone": "warn",
       "title": "Library book: Rivers of the Gulf Coast (demo)",
       "detail": "Due Sun, Dec 20",
       "status": "Past due"
      },
      {
       "id": "9c83bef0-9f8a-4467-8d13-f897f3757dfb",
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
       "id": "ba010ff4-763c-45d7-9421-fa8c1886e6af",
       "open": {
        "ref": "ba010ff4-763c-45d7-9421-fa8c1886e6af",
        "screen": "Work"
       },
       "tone": "ok",
       "title": "Practice set 2",
       "value": "18 of 20",
       "detail": "U.S. History (period 1) · Due Sat, Dec 19, 4:00 PM",
       "status": "Graded"
      },
      {
       "id": "943d5475-b858-4e00-87ff-e346f3ba33fe",
       "open": {
        "ref": "943d5475-b858-4e00-87ff-e346f3ba33fe",
        "screen": "Work"
       },
       "tone": "ok",
       "title": "Unit quiz",
       "value": "22 of 50",
       "detail": "Biology (period 4) · Due Fri, Dec 11, 4:00 PM",
       "status": "Graded"
      },
      {
       "id": "ca7c6081-2695-4ea0-9f5a-2301a13110ab",
       "open": {
        "ref": "ca7c6081-2695-4ea0-9f5a-2301a13110ab",
        "screen": "Work"
       },
       "tone": "ok",
       "title": "Unit quiz",
       "value": "42 of 50",
       "detail": "U.S. History (period 1) · Due Fri, Dec 11, 4:00 PM",
       "status": "Graded"
      },
      {
       "id": "77cc2104-18aa-488e-b5c2-9114757290f7",
       "open": {
        "ref": "77cc2104-18aa-488e-b5c2-9114757290f7",
        "screen": "Work"
       },
       "tone": "ok",
       "title": "Practice set 1",
       "value": "10 of 20",
       "detail": "Biology (period 4) · Due Thu, Dec 3, 4:00 PM",
       "status": "Graded"
      },
      {
       "id": "09e2c9c1-f932-4814-b796-6a53f618dd33",
       "open": {
        "ref": "09e2c9c1-f932-4814-b796-6a53f618dd33",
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
       "id": "e7065796-68ec-4b96-bfcb-34a6ff5332d7",
       "title": "Varsity football vs. Riverside",
       "detail": "Wed, Dec 23, 7:00 PM · Stadium, home side",
       "status": "Athletics"
      },
      {
       "id": "gp-a48cca16-8269-4fb3-8ce1-92a0005a81e0",
       "title": "Second nine weeks ends",
       "detail": "Wed, Dec 30",
       "status": "Grades"
      },
      {
       "id": "a58e3aba-6a3c-48a7-a607-6f1767423288",
       "title": "Winter band concert",
       "detail": "Wed, Dec 30, 6:30 PM · Auditorium",
       "status": "Fine arts"
      },
      {
       "id": "b0d41ea1-c382-4714-94ff-3db03fb3a457",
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
   "intro": "Your classes and your average in each.",
   "screen": "Classes",
   "allowed": true,
   "private": true,
   "sections": [
    {
     "rows": [
      {
       "id": "4c702d0f-7f1e-4ee4-a40a-6046e0ff6278",
       "open": {
        "ref": "4c702d0f-7f1e-4ee4-a40a-6046e0ff6278",
        "screen": "Class"
       },
       "title": "U.S. History (period 1)",
       "value": "86.4 B",
       "detail": "David Chen (synthetic) · 1 piece waiting to be graded"
      },
      {
       "id": "92577ae4-6177-4424-aa49-0b4528bac607",
       "open": {
        "ref": "92577ae4-6177-4424-aa49-0b4528bac607",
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
       "id": "e7065796-68ec-4b96-bfcb-34a6ff5332d7",
       "title": "Varsity football vs. Riverside",
       "detail": "Wed, Dec 23, 7:00 PM · Stadium, home side",
       "status": "Athletics"
      },
      {
       "id": "97276261-2f51-4c0d-88b3-f8f30387fcb8",
       "open": {
        "ref": "97276261-2f51-4c0d-88b3-f8f30387fcb8",
        "screen": "Work"
       },
       "title": "Project check-in",
       "detail": "U.S. History (period 1) · Due Mon, Dec 28, 4:00 PM",
       "status": "Not started"
      },
      {
       "id": "41c87fc0-0cfc-4a96-9127-7eb857bd5db9",
       "open": {
        "ref": "41c87fc0-0cfc-4a96-9127-7eb857bd5db9",
        "screen": "Work"
       },
       "title": "Project check-in",
       "detail": "Biology (period 4) · Due Mon, Dec 28, 4:00 PM",
       "status": "Turned in"
      },
      {
       "id": "f0c02b74-3da0-4acd-a3dc-91d7ffb8c9de",
       "open": {
        "ref": "f0c02b74-3da0-4acd-a3dc-91d7ffb8c9de",
        "screen": "Work"
       },
       "title": "Cells: quick check",
       "detail": "Biology (period 4) · Due Tue, Dec 29, 4:00 PM",
       "status": "Not started"
      },
      {
       "id": "gp-a48cca16-8269-4fb3-8ce1-92a0005a81e0",
       "title": "Second nine weeks ends",
       "detail": "Wed, Dec 30",
       "status": "Grades"
      },
      {
       "id": "a58e3aba-6a3c-48a7-a607-6f1767423288",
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
   "ref": "4c702d0f-7f1e-4ee4-a40a-6046e0ff6278",
   "back": {
    "label": "Classes",
    "screen": "Classes"
   },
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
       "id": "97276261-2f51-4c0d-88b3-f8f30387fcb8",
       "open": {
        "ref": "97276261-2f51-4c0d-88b3-f8f30387fcb8",
        "screen": "Work"
       },
       "title": "Project check-in",
       "detail": "Due Mon, Dec 28, 4:00 PM",
       "status": "Not started"
      },
      {
       "id": "ba010ff4-763c-45d7-9421-fa8c1886e6af",
       "open": {
        "ref": "ba010ff4-763c-45d7-9421-fa8c1886e6af",
        "screen": "Work"
       },
       "tone": "ok",
       "title": "Practice set 2",
       "value": "18 of 20",
       "detail": "Due Sat, Dec 19, 4:00 PM",
       "status": "Graded"
      },
      {
       "id": "de3d441c-3297-4a1d-b67e-5103ff53fa2c",
       "open": {
        "ref": "de3d441c-3297-4a1d-b67e-5103ff53fa2c",
        "screen": "Work"
       },
       "title": "Paper quiz",
       "detail": "Due Mon, Dec 14, 4:00 PM",
       "status": "Not graded yet"
      },
      {
       "id": "ca7c6081-2695-4ea0-9f5a-2301a13110ab",
       "open": {
        "ref": "ca7c6081-2695-4ea0-9f5a-2301a13110ab",
        "screen": "Work"
       },
       "tone": "ok",
       "title": "Unit quiz",
       "value": "42 of 50",
       "detail": "Due Fri, Dec 11, 4:00 PM",
       "status": "Graded"
      },
      {
       "id": "09e2c9c1-f932-4814-b796-6a53f618dd33",
       "open": {
        "ref": "09e2c9c1-f932-4814-b796-6a53f618dd33",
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
   "ref": "3c359cfd-e9b1-473b-93f1-e6e9dab31ae7",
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
