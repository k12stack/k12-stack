// Hiring at volume, contract season, pay plans, service records and job descriptions (0570 to 0575), raises, benefits and the
// 1095-C (0616 to 0618), required training and training sessions (0782, 0834, 0835), with the employee's own
// side (My job), the supervisor's (Staffing) and the business office's (Positions to fund). The server describes each screen
// once and the phone draws the same answer.
import { sharedPage } from '../shared-screen.js';

export default {
  'Hiring desk': sharedPage('hr', 'Hiring desk'),
  'Job descriptions': sharedPage('hr', 'Job descriptions'),
  Contracts: sharedPage('hr', 'Contracts'),
  'Pay plans': sharedPage('hr', 'Pay plans'),
  'Raise options': sharedPage('hr', 'Raise options'),
  Benefits: sharedPage('hr', 'Benefits'),
  'Health coverage forms': sharedPage('hr', 'Health coverage forms'),
  'Service records': sharedPage('hr', 'Service records'),
  'Required training': sharedPage('hr', 'Required training'),
  'My job': sharedPage('campus', 'My job'),
  'My benefits': sharedPage('campus', 'My benefits'),
  Training: sharedPage('campus', 'Training'),
  Staffing: sharedPage('campus', 'Staffing'),
  'Positions to fund': sharedPage('business_office', 'Positions to fund'),
  'Benefit deductions': sharedPage('business_office', 'Benefit deductions'),
};
