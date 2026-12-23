// Project Management: Daily reports, Site items, Site meetings, Materials (0460), Drawings (0461), Contractors (0462),
// Capital plan, Facility plan, Project cash (0470), Schedule and Closeout (0471).
// The server describes each screen once, for the website and the phone (app/shared-screen.js).
import { sharedPage } from '../shared-screen.js';

export default {
  'Daily reports': sharedPage('projects', 'Daily reports'),
  'Site items': sharedPage('projects', 'Site items'),
  Drawings: sharedPage('projects', 'Drawings'),
  'Site meetings': sharedPage('projects', 'Site meetings'),
  Materials: sharedPage('projects', 'Materials'),
  Contractors: sharedPage('projects', 'Contractors'),
  Schedule: sharedPage('projects', 'Schedule'),
  Closeout: sharedPage('projects', 'Closeout'),
  'Project cash': sharedPage('projects', 'Project cash'),
  'Capital plan': sharedPage('projects', 'Capital plan'),
  'Facility plan': sharedPage('projects', 'Facility plan'),
};
