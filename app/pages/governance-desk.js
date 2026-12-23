// Board and Governance Stack, 0362 to 0364: closed-session papers, grievances, records and retention, and legal holds. The
// server answers each screen in one shape, drawn here (app/gov-screens.js) and on the iPhone.
import { staffScreen } from '../gov-screens.js';

export default {
  'Closed papers': staffScreen('Closed papers'),
  'Grievances': staffScreen('Grievances'),
  'Records': staffScreen('Records'),
  'Legal holds': staffScreen('Legal holds'),
};
