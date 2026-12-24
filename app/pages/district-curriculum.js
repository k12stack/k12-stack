// Teaching and Learning: what Curriculum and Instruction writes once for every class: district tests (0594) and
// master courses (0595). The server describes both screens for the website and the phone (app/shared-screen.js); questions are
// written in the editor every quiz uses (quizzes.js), and a master course is built on Course pages (classroom.js).
import { sharedPage } from '../shared-screen.js';

export default { 'District tests': sharedPage('learning', 'District tests'), 'Master courses': sharedPage('learning', 'Master courses') };
