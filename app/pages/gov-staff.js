// Employee Stack, 0362 to 0364: three Board screens any employee can meet: the policies the Board adopted, a grievance they
// were asked to hear, and a legal hold on records they keep. Drawn by app/gov-screens.js, as on the iPhone.
import { staffScreen } from '../gov-screens.js';

export default {
  'District policies': staffScreen('District policies', '#/campus/district-policies'),
  'Grievances': staffScreen('Grievances', '#/campus/grievances'),
  'Legal holds': staffScreen('Legal holds', '#/campus/legal-holds'),
};
