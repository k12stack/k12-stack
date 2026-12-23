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
      3483496.34,
      7367740.1,
      11543047.86,
      11005433.97,
      10266627.56,
      9529427.59,
      8824437.05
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
      "Payroll and benefits",
      "Bills and contracts",
      "Debt payments",
      "Other money out",
      "Cash at the end"
     ],
     "rows": [
      [
       "Jul 2026 *",
       "$63,400",
       "$294,200",
       "$17,000",
       "$55,700",
       "$2.11 million",
       "$627,600",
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
       "$2.15 million",
       "$658,300",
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
       "$2.24 million",
       "$479,000",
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
       "$2.24 million",
       "$456,400",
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
       "$2.17 million",
       "$387,900",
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
       "$2.17 million",
       "$384,042",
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
       "$2.15 million",
       "$384,042",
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
       "$2.17 million",
       "$384,042",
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
       "$2.17 million",
       "$438,867",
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
       "$2.17 million",
       "$438,867",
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
       "$2.17 million",
       "$438,867",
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
       "$2.12 million",
       "$438,867",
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
      "id": "e9f00f28-2042-4775-ba25-c3beae741f23",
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
         "p_id": "e9f00f28-2042-4775-ba25-c3beae741f23"
        },
        "call": "remove_forecast_raise",
        "done": "Taken out.",
        "label": "Take this option out",
        "fields": []
       }
      ]
     },
     {
      "id": "988e7b54-2ffc-4327-97ff-754ca50167d0",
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
         "p_id": "988e7b54-2ffc-4327-97ff-754ca50167d0"
        },
        "call": "remove_forecast_raise",
        "done": "Taken out.",
        "label": "Take this option out",
        "fields": []
       }
      ]
     },
     {
      "id": "b6b533ef-8c61-43a9-81b3-06cb3f60caa0",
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
         "p_id": "b6b533ef-8c61-43a9-81b3-06cb3f60caa0"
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
      "id": "294135d5-bb27-42e1-9596-6d8c78e1bd5b",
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
         "p_id": "294135d5-bb27-42e1-9596-6d8c78e1bd5b",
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
 "business_office/Similar districts": {
  "ref": "51562416-1570-4a91-b40a-b1922fd9f790",
  "pick": {
   "ref": "51562416-1570-4a91-b40a-b1922fd9f790",
   "label": "Compare with",
   "options": [
    {
     "label": "About our size",
     "value": "51562416-1570-4a91-b40a-b1922fd9f790"
    },
    {
     "label": "Our region",
     "value": "433f06f3-b15b-41cd-bcee-40897718cade"
    },
    {
     "label": "Growing suburbs",
     "value": "098ca449-f929-4526-a6af-08c3fcc9fc95"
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
     "p_id": "51562416-1570-4a91-b40a-b1922fd9f790"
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
        "Dec 22, 2026, 11:03 PM"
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
 }
};
