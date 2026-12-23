// Hiring at volume, contract season, pay plans, service records and job descriptions (0570 to 0575), with the employee's own
// side (My job), the supervisor's (Staffing) and the business office's (Positions to fund). The server describes each screen
// once and the phone draws the same answer.
import { sharedPage } from '../shared-screen.js';

export default {
  'Hiring desk': sharedPage('hr', 'Hiring desk'),
  'Job descriptions': sharedPage('hr', 'Job descriptions'),
  Contracts: sharedPage('hr', 'Contracts'),
  'Pay plans': sharedPage('hr', 'Pay plans'),
  'Service records': sharedPage('hr', 'Service records'),
  'My job': sharedPage('campus', 'My job'),
  Staffing: sharedPage('campus', 'Staffing'),
  'Positions to fund': sharedPage('business_office', 'Positions to fund'),
};
