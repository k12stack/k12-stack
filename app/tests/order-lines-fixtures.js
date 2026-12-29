// Answers of the server functions behind orders made of lines (0379), recorded from the demo district and given numbers no
// demo record has. core/tests/order_lines_demo.test.sql and stacks/procurement/tests/order-lines.test.sql check the server side.
export const ORDER_LINES = {
 // Sending an order to its vendor (0805), and the page the vendor's link opens
 order_sends: { allowed: true, may: true, contact: { name: 'Lee Tran', email: 'orders@coastal.example' }, sent: { 'PO-2304': { on: '2026-12-21', ok: true, opened: true, words: 'Sent to orders@coastal.example on Dec 21, 2026 by Demo Purchasing Specialist. Opened Dec 21, 2026' } },
  history: [{ on: '2026-12-21', ok: true, opened: true, words: 'Sent to orders@coastal.example on Dec 21, 2026 by Demo Purchasing Specialist. Opened Dec 21, 2026' }] },
 send_order_to_vendor: { allowed: true, sent: true, id: 'PO-2304', demo_link: 'https://app.k12stack.org/#/d/demo/vendor/order/a0000000-0000-0000-0000-000000000001.' + 'f'.repeat(64) },
 public_order_open: { allowed: true, district: 'Demo ISD', id: 'PO-9001', issued: '2026-12-18', issued_by: 'Demo Purchasing Manager', vendor: 'Coastal HVAC Supply (demo)', vendor_key: 'V-COASTAL', department: 'Maintenance', title: 'Filters and belts', amount: 192.5, state: 'open',
  changed: '2026-12-20', works_until: '2027-03-18', lines: [{ line_no: 1, name: 'Air filter 20 x 25 x 2', qty: 24, unit: 'each', unit_price: 6.25, amount: 150, deliver_to: 'Riverbend Elementary (demo)' }, { line_no: 2, name: 'Fan belt', qty: 10, unit: 'each', unit_price: 4.25, amount: 42.5 }] },
 "order_lines#PO-9001": {
  "id": "PO-9001",
  "can": {
   "receive": true,
   "return": true,
   "change": true,
   "close": false,
   "bill": true
  },
  "kind": "order",
  "lined": true,
  "lines": [
   {
    "qty": 4,
    "line": 4,
    "name": "Circulating pump, 1/6 hp",
    "unit": "each",
    "amount": 1540.0,
    "billed": 0,
    "line_no": 1,
    "to_come": 2,
    "accounts": [
     {
      "key": "HVACP",
      "name": "199-51-6319.01-999 HVAC repair parts (demo)",
      "amount": 1540.0
     }
    ],
    "received": 2,
    "returned": 2,
    "deliver_to": "Lakeview Middle (demo)",
    "unit_price": 385,
    "deliver_key": "LMS"
   },
   {
    "qty": 20,
    "line": 5,
    "name": "Floor finish, 5 gallon",
    "unit": "pail",
    "amount": 1250.0,
    "billed": 12,
    "line_no": 2,
    "to_come": 8,
    "accounts": [
     {
      "key": "CUST",
      "name": "199-51-6319.02-999 Custodial supplies (demo)",
      "amount": 1000.0
     },
     {
      "key": "SUP",
      "name": "199-51-6319.00-999 Maintenance supplies (demo)",
      "amount": 250.0
     }
    ],
    "received": 12,
    "returned": 0,
    "deliver_to": "Founders High (demo)",
    "unit_price": 62.5,
    "deliver_key": "FHS"
   },
   {
    "qty": 12,
    "line": 6,
    "name": "Mop heads, 24 oz",
    "unit": "box",
    "amount": 495.0,
    "billed": 0,
    "line_no": 3,
    "to_come": 12,
    "accounts": [
     {
      "key": "CUST",
      "name": "199-51-6319.02-999 Custodial supplies (demo)",
      "amount": 495.0
     }
    ],
    "received": 0,
    "returned": 0,
    "deliver_to": "Founders High (demo)",
    "unit_price": 41.25,
    "deliver_key": "FHS"
   }
  ],
  "title": "Pumps and closet supplies, winter break (demo)",
  "amount": 3285.0,
  "status": "Issued",
  "vendor": "Bayou Janitorial Products (demo)",
  "allowed": true,
  "request": "REQ-9000",
  "accounts": [
   {
    "key": "HVACP",
    "name": "199-51-6319.01-999 HVAC repair parts (demo)",
    "open": 1540.0,
    "amount": 1540.0
   },
   {
    "key": "CUST",
    "name": "199-51-6319.02-999 Custodial supplies (demo)",
    "open": 1495.0,
    "amount": 1495.0
   },
   {
    "key": "SUP",
    "name": "199-51-6319.00-999 Maintenance supplies (demo)",
    "open": 250.0,
    "amount": 250.0
   }
  ],
  "invoices": [
   {
    "id": "AP-7111",
    "note": "Matched by line: the order, what came in and the invoice agree.",
    "amount": 750.0,
    "status": "Ready for approval",
    "invoice_no": "BJ-3301"
   },
   {
    "id": "AP-7112",
    "note": "Line 1, Circulating pump, 1/6 hp: billed at $425.00 each and the order says $385.00, $80.00 more in all. Tolerance is $50 and 2%.",
    "amount": 850.0,
    "status": "Match exception",
    "invoice_no": "BJ-3302"
   }
  ],
  "deliveries": [
   {
    "by": "Demo HVAC Technician",
    "id": "DL-2",
    "on": "2026-12-23T10:40:19.318491+00:00",
    "kind": "return",
    "note": "Two pumps came with cracked housings",
    "lines": [
     {
      "qty": 2,
      "line": 4,
      "name": "Circulating pump, 1/6 hp",
      "unit": "each",
      "line_no": 1
     }
    ]
   },
   {
    "by": "Demo HVAC Technician",
    "id": "DL-1",
    "on": "2026-12-23T10:40:19.318491+00:00",
    "kind": "delivery",
    "note": "Eight pails are on the next truck",
    "lines": [
     {
      "qty": 4,
      "line": 4,
      "name": "Circulating pump, 1/6 hp",
      "unit": "each",
      "line_no": 1,
      "location": "Lakeview Middle (demo)"
     },
     {
      "qty": 12,
      "line": 5,
      "name": "Floor finish, 5 gallon",
      "unit": "pail",
      "line_no": 2,
      "location": "Founders High (demo)"
     }
    ]
   }
  ],
  "vendor_key": "V-CLEANCO"
 },
 "order_lines#REQ-9002": {
  "id": "REQ-9002",
  "can": {
   "bill": false,
   "close": false,
   "change": false,
   "return": false,
   "receive": false
  },
  "kind": "requisition",
  "lined": true,
  "lines": [
   {
    "qty": 3,
    "line": 8,
    "name": "Walk-behind floor scrubber",
    "unit": "each",
    "amount": 21300.0,
    "billed": 0,
    "line_no": 1,
    "to_come": 3,
    "accounts": [
     {
      "key": "CUST",
      "name": "199-51-6319.02-999 Custodial supplies (demo)",
      "amount": 21300.0
     }
    ],
    "received": 0,
    "returned": 0,
    "unit_price": 7100
   },
   {
    "qty": 6,
    "line": 9,
    "name": "Scrub brush, 20 inch",
    "unit": "each",
    "amount": 564.0,
    "billed": 0,
    "line_no": 2,
    "to_come": 6,
    "accounts": [
     {
      "key": "CUST",
      "name": "199-51-6319.02-999 Custodial supplies (demo)",
      "amount": 564.0
     }
    ],
    "received": 0,
    "returned": 0,
    "unit_price": 94
   }
  ],
  "title": "Floor machines for three campuses (demo)",
  "amount": 21864.0,
  "status": "Pending approval",
  "vendor": "Bayou Janitorial Products (demo)",
  "allowed": true,
  "request": "REQ-9002",
  "accounts": [
   {
    "key": "CUST",
    "name": "199-51-6319.02-999 Custodial supplies (demo)",
    "amount": 21864.0
   }
  ],
  "invoices": [],
  "deliveries": [],
  "vendor_key": "V-CLEANCO"
 },
 "order_lines#REQ-9003": {
  "id": "REQ-9003",
  "can": {
   "bill": false,
   "close": false,
   "change": false,
   "return": false,
   "receive": false
  },
  "kind": "requisition",
  "lined": true,
  "lines": [
   {
    "qty": 2,
    "line": 10,
    "name": "Shop vacuum, 16 gallon",
    "unit": "each",
    "amount": 378.0,
    "billed": 0,
    "line_no": 1,
    "to_come": 2,
    "accounts": [],
    "received": 0,
    "returned": 0,
    "unit_price": 189
   },
   {
    "qty": 10,
    "line": 11,
    "name": "Vacuum filter",
    "unit": "each",
    "amount": 145.0,
    "billed": 0,
    "line_no": 2,
    "to_come": 10,
    "accounts": [
     {
      "key": "SUP",
      "name": "199-51-6319.00-999 Maintenance supplies (demo)",
      "amount": 145.0
     }
    ],
    "received": 0,
    "returned": 0,
    "unit_price": 14.5
   }
  ],
  "title": "Shop vacuum and filters (demo)",
  "amount": 523.0,
  "status": "Needs coding",
  "vendor": "Lone Star School Supply (demo)",
  "allowed": true,
  "request": "REQ-9003",
  "accounts": [
   {
    "key": "SUP",
    "name": "199-51-6319.00-999 Maintenance supplies (demo)",
    "amount": 145.0
   }
  ],
  "invoices": [],
  "deliveries": [],
  "vendor_key": "V-LONESTAR"
 },
 "purchase_split_note~REQ-9002": {
  "say": "This request is $21,864.00. With the other orders and requests to this vendor in the last 90 days it is $33,769.00, past the manager approval limit of $25,000.00. There are ordinary reasons for that. Read the list, then decide.",
  "days": 90,
  "show": true,
  "limit": "Manager approval limit",
  "total": 33769.0,
  "amount": 21864.0,
  "orders": [
   {
    "id": "PO-9001",
    "on": "2026-12-23",
    "title": "Pumps and closet supplies, winter break (demo)",
    "amount": 3285.0,
    "status": "Issued",
    "department": "Maintenance"
   },
   {
    "id": "PO-2307",
    "on": "2026-12-23",
    "title": "Entry mats for four campuses (demo)",
    "amount": 2320.0,
    "status": "Received",
    "department": "Maintenance"
   },
   {
    "id": "REQ-1004",
    "on": "2026-12-23",
    "title": "Custodial chemicals, quarterly order (demo)",
    "amount": 6300.0,
    "status": "Pending approval",
    "department": "Maintenance"
   }
  ],
  "others": 11905.0,
  "limit_at": 25000
 },
 "purchase_split_note": {
  "show": false,
  "days": 90
 },
 "submit_requisition_lines": {
  "allowed": true,
  "id": "REQ-9004",
  "status": "Pending approval",
  "amount": 250,
  "lines": 2
 },
 "code_requisition_lines": {
  "allowed": true,
  "id": "REQ-9003",
  "status": "Pending approval"
 },
 "record_return": {
  "allowed": true,
  "id": "DL-9",
  "po": "PO-9001",
  "credit": 0,
  "say": "The return is recorded.",
  "next": "The order is open for a replacement. If none is coming, Purchasing takes it off the order."
 },
 "change_po_lines": {
  "allowed": true,
  "id": "CO-9",
  "po": "PO-9001",
  "difference": -62.5,
  "amount": 3222.5,
  "status": "Issued"
 },
 "enter_invoice_lines": {
  "allowed": true,
  "id": "AP-9009",
  "status": "Ready for approval",
  "amount": 500,
  "note": "Matched by line: the order, what came in and the invoice agree."
 }
};
