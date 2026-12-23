// Business and Finance: Forecast, Cash flow and Similar districts (0452 to 0454). Student Records: Enrollment outlook (0451)
// and Attendance areas (0480).
// The server describes each screen once, for the website and the phone (app/shared-screen.js).
import { sharedPage } from '../shared-screen.js';

export default {
  Forecast: sharedPage('business_office', 'Forecast'),
  'Cash flow': sharedPage('business_office', 'Cash flow'),
  'Similar districts': sharedPage('business_office', 'Similar districts'),
  'Sealed bids': sharedPage('business_office', 'Sealed bids'),
  'Enrollment outlook': sharedPage('student_records', 'Enrollment outlook'),
  'Attendance areas': sharedPage('student_records', 'Attendance areas'),
};
