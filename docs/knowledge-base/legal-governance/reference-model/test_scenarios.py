"""Stage 5: test the configuration model against realistic district scenarios.

    python3 -m unittest discover -s docs/knowledge-base/legal-governance/reference-model -v

All data is synthetic. Each test names the spec section it exercises.
"""
import copy
import unittest
from datetime import date

from engine import (Baseline, District, apply_department_vs_hold, apply_lower_authority, ai_check, can_destroy,
                    check_extension, classify_device_item, disposition_plan, hold_applies, impact_preview,
                    parent_permissions, release_hold, retention_for, validate_ai_recommendation)

B = Baseline()
TODAY = date(2030, 6, 1)
V = lambda v, by="records_management_officer": {"value": v, "decided_by": by, "decision_reference": "test"}
CONFIG = {
    "values": {
        "records.schedule_sd.adopted": V("yes"), "records.schedule_gr.adopted": V("yes"),
        "ai.approved_vendors": V(["district-hosted-model", "approved-vendor"]),
    },
    "av_interpretations": {
        "GR1000-26c": {"interpretation": "fixed_period", "period_years": 1, "responsible_authority": "records_management_officer",
                       "rationale": "Routine correspondence", "departments": ["All"], "approval_date": "2027-01-01", "next_review_date": "2031-01-01"},
    },
    "local_extensions": {},
}
DIST = District(B, CONFIG)
REQUESTER = {"id": "clerk-1"}
APPROVALS = [{"by": "rmo-1", "role": "records_management_officer"}, {"by": "dir-1", "role": "department_head"}]
WORK_ORDER = {"id": "wo-1", "series": ["GR1075-19"], "module": "work_orders", "department": "Maintenance and Facilities",
              "triggers": {"created": "2026-01-10"}, "category": "routine_administrative", "created": "2026-01-10"}
LITIGATION_HOLD = {"hold_id": "H-1", "status": "active", "matter_type": "filed_litigation",
                   "scope": {"modules": ["transportation"], "date_from": "2029-01-01", "date_to": "2029-12-31"}}


class ConflictingRules(unittest.TestCase):
    """Spec §2 hierarchy and conflict resolution."""

    def test_district_cannot_shorten_retention(self):
        r = apply_lower_authority(B, "R-TX-REC-002", {"level": 5, "kind": "retention", "value_years": 1, "baseline_years": 2})
        self.assertFalse(r["allowed"])
        self.assertIn("lengthening", r["why"])

    def test_district_may_lengthen_retention(self):
        r = apply_lower_authority(B, "R-TX-REC-002", {"level": 5, "kind": "retention", "value_years": 5, "baseline_years": 2})
        self.assertTrue(r["allowed"])

    def test_extension_on_destroy_by_series_conflicts(self):
        c = check_extension(B, "SD3575-11", 2)
        self.assertEqual(c[0]["conflict"], "CF-002")

    def test_user_preference_never_overrides_confidentiality(self):
        r = apply_lower_authority(B, "R-TX-PIA-005", {"level": 8, "kind": "preference"})
        self.assertFalse(r["allowed"])

    def test_department_setting_cannot_override_hold(self):
        self.assertFalse(apply_department_vs_hold(True)["allowed"])

    def test_ferpa_vs_texas_parent_definition_is_escalated_not_resolved(self):
        self.assertEqual(B.conflicts["CF-001"]["resolution"], "escalate")


class LegalHolds(unittest.TestCase):
    """Spec §6."""

    def setUp(self):
        self.video = {"id": "vid-9", "series": ["SD3500-09b"], "module": "transportation", "created": "2029-03-02",
                      "triggers": {}, "category": "routine_administrative"}

    def test_hold_blocks_destruction_in_scope(self):
        r = can_destroy(DIST, self.video, [LITIGATION_HOLD], APPROVALS, TODAY, REQUESTER)
        self.assertFalse(r["gates"]["no_hold"]["passed"])

    def test_hold_does_not_reach_unrelated_records(self):
        self.assertFalse(hold_applies(LITIGATION_HOLD, WORK_ORDER))
        r = can_destroy(DIST, WORK_ORDER, [LITIGATION_HOLD], APPROVALS, TODAY, REQUESTER)
        self.assertTrue(r["gates"]["no_hold"]["passed"])

    def test_release_recalculates_and_destroys_nothing(self):
        r = release_hold(LITIGATION_HOLD, [self.video, WORK_ORDER], [], "counsel-1", "legal_counsel", DIST)
        self.assertTrue(r["released"])
        self.assertEqual(r["recalculate"], ["vid-9"])
        self.assertEqual(r["destroyed"], [])

    def test_overlapping_hold_keeps_record_held(self):
        other = {"hold_id": "H-2", "status": "active", "scope": {"record_series": ["SD3500-09b"]}}
        r = release_hold(LITIGATION_HOLD, [self.video], [other], "counsel-1", "legal_counsel", DIST)
        self.assertEqual(r["still_held_by_other_holds"], ["vid-9"])

    def test_ai_cannot_release_hold(self):
        self.assertFalse(release_hold(LITIGATION_HOLD, [], [], "bot", "ai", DIST)["released"])

    def test_mandatory_triggers_cannot_be_turned_off(self):
        new = dict(B.settings["holds.triggers"]["default_value"], filed_litigation="none")
        p = impact_preview(DIST, "holds.triggers", new, [], [], [])
        self.assertTrue(p["blocked"])


class AVDisposition(unittest.TestCase):
    """Spec §4C."""

    def test_unconfigured_av_blocks(self):
        r = retention_for(B, "GR1000-50", CONFIG)
        self.assertEqual(r.state, "av_unconfigured")
        rec = dict(WORK_ORDER, id="t-1", series=["GR1000-50"])
        self.assertFalse(can_destroy(DIST, rec, [], APPROVALS, TODAY, REQUESTER)["allowed"])

    def test_configured_av_with_approvals_allows(self):
        rec = dict(WORK_ORDER, id="c-1", series=["GR1000-26c"], triggers={"created": "2027-02-01"})
        r = can_destroy(DIST, rec, [], APPROVALS, TODAY, REQUESTER)
        self.assertTrue(r["allowed"], r["reasons"])

    def test_av_interpretation_needs_full_documentation(self):
        cfg = copy.deepcopy(CONFIG)
        cfg["av_interpretations"]["GR1000-26c"].pop("rationale")
        self.assertEqual(retention_for(B, "GR1000-26c", cfg).state, "av_unconfigured")


class DestructionGates(unittest.TestCase):
    """Spec §5 mandatory gates."""

    def test_expired_work_order_with_approvals_is_allowed(self):
        self.assertTrue(can_destroy(DIST, WORK_ORDER, [], APPROVALS, TODAY, REQUESTER)["allowed"])

    def test_unclassified_record_blocked(self):
        r = can_destroy(DIST, dict(WORK_ORDER, series=[]), [], APPROVALS, TODAY, REQUESTER)
        self.assertFalse(r["gates"]["classified"]["passed"])

    def test_unadopted_schedule_blocked(self):
        cfg = copy.deepcopy(CONFIG)
        cfg["values"]["records.schedule_gr.adopted"] = V("needs_verification")
        self.assertFalse(can_destroy(District(B, cfg), WORK_ORDER, [], APPROVALS, TODAY, REQUESTER)["allowed"])

    def test_compound_period_needs_a_person(self):
        self.assertEqual(retention_for(B, "SD3325-02", CONFIG).state, "needs_human_rule")

    def test_permanent_never_destroyed(self):
        rec = dict(WORK_ORDER, series=["GR1000-03a"])
        self.assertFalse(can_destroy(DIST, rec, [], APPROVALS, TODAY, REQUESTER)["allowed"])

    def test_ai_actor_blocked(self):
        r = can_destroy(DIST, WORK_ORDER, [], APPROVALS, TODAY, {"id": "bot", "is_ai": True})
        self.assertFalse(r["allowed"])

    def test_ai_approval_is_void(self):
        r = can_destroy(DIST, WORK_ORDER, [], APPROVALS + [{"by": "bot", "role": "records_management_officer", "is_ai": True}], TODAY, REQUESTER)
        self.assertFalse(r["allowed"])

    def test_single_approver_fails_dual_approval(self):
        self.assertFalse(can_destroy(DIST, WORK_ORDER, [], APPROVALS[:1], TODAY, REQUESTER)["allowed"])

    def test_special_education_needs_parent_notice(self):
        rec = {"id": "sped-1", "series": ["SD3250-02"], "module": "sis", "triggers": {}, "category": "special_education"}
        r = can_destroy(DIST, rec, [], APPROVALS, TODAY, REQUESTER)
        self.assertIn("Special education", " ".join(r["reasons"]))

    def test_multi_classified_collection_waits_for_longest_series(self):
        rec = dict(WORK_ORDER, series=["GR1075-19", "GR1075-15"], triggers={"created": "2027-09-01"})
        r = can_destroy(DIST, rec, [], APPROVALS, TODAY, REQUESTER)
        self.assertFalse(r["gates"]["expired"]["passed"])


class ElectronicDestruction(unittest.TestCase):
    """Spec §7."""

    def test_plain_delete_is_not_secure(self):
        p = disposition_plan(DIST, {"confidentiality": "ferpa", "system": "documents"},
                             [{"system": "search-index", "kind": "derived", "method": "delete"}], TODAY)
        self.assertTrue(any("not secure" in x for x in p["problems"]))

    def test_backups_age_out_and_log_is_permanent(self):
        p = disposition_plan(DIST, {"confidentiality": "ferpa", "system": "documents"},
                             [{"system": "nightly-backup", "kind": "backup", "immutable": True}], TODAY)
        self.assertEqual(p["steps"][-1]["action"], "age_out")
        self.assertEqual(p["problems"], [])
        self.assertIn("PERMANENT", p["log_series"])


class PersonalDevices(unittest.TestCase):
    """Spec §8."""

    def test_official_business_on_personal_email(self):
        r = classify_device_item(DIST, {"official_business": True, "account_type": "personal_email", "contains_confidential": True})
        self.assertTrue(r["is_record"] and r["prohibited_practice"] and r["must_preserve"] and r["transfer_required"])
        self.assertTrue(r["security_or_privacy_violation"])

    def test_personal_content_is_not_a_record(self):
        r = classify_device_item(DIST, {"official_business": False, "account_type": "personal_device"})
        self.assertFalse(r["is_record"])
        self.assertFalse(r["must_preserve"])


class AIRestrictions(unittest.TestCase):
    """Spec §9."""

    def test_forbidden_actions(self):
        for a in ("authorize_destruction", "release_hold", "alter_parent_access", "approve_disclosure"):
            self.assertFalse(ai_check(DIST, {"action": a, "vendor": "district-hosted-model"})["allowed"], a)

    def test_prohibited_data_blocked(self):
        r = ai_check(DIST, {"action": "summarize", "vendor": "approved-vendor", "data_categories": ["special_education"]})
        self.assertFalse(r["allowed"])

    def test_student_data_only_to_district_hosted(self):
        self.assertFalse(ai_check(DIST, {"action": "summarize", "vendor": "approved-vendor", "data_categories": ["student_pii"]})["allowed"])
        self.assertTrue(ai_check(DIST, {"action": "summarize", "vendor": "district-hosted-model", "data_categories": ["student_pii"], "district_hosted": True})["allowed"])

    def test_unapproved_vendor_blocked(self):
        self.assertFalse(ai_check(DIST, {"action": "draft", "vendor": "random-ai"})["allowed"])

    def test_recommendation_must_cite(self):
        self.assertTrue(validate_ai_recommendation({"text": "GR1000-26c applies"}))
        self.assertFalse(validate_ai_recommendation({"rule_ids": ["R-TX-REC-014"], "source_citations": ["13 TAC §7.131"],
                                                     "confidence": "medium", "verified_or_interpretation": "interpretation"}))


class ParentPortal(unittest.TestCase):
    """Spec §10 under different court-order scenarios."""
    STUDENT = {"id": "stu-1", "age": 10}
    A = {"id": "parent-a", "identity_verified": True}
    PB = {"id": "parent-b", "identity_verified": True}
    DES = {"pickup": ["parent-a"], "emergency_contact": ["parent-a"]}

    def perms(self, g, orders, student=None):
        return parent_permissions(B, g, student or self.STUDENT, orders, self.DES, TODAY)

    def test_noncustodial_parent_keeps_records_access(self):
        p = self.perms(self.PB, [])["permissions"]
        self.assertEqual(p["view_education_records"]["state"], "allowed")
        self.assertEqual(p["authorized_pickup"]["state"], "denied")

    def test_pickup_restriction_does_not_remove_records_access(self):
        o = {"order_id": "O-1", "student": "stu-1", "review_status": "reviewed", "affects": [{"guardian": "parent-b", "permission": "authorized_pickup", "effect": "deny"}]}
        r = self.perms(self.PB, [o])
        self.assertEqual(r["permissions"]["view_education_records"]["state"], "allowed")
        self.assertEqual(r["permissions"]["authorized_pickup"]["state"], "denied")
        self.assertTrue(any("CF-001" in f for f in r["flags"]))

    def test_records_access_does_not_imply_pickup_or_decisions(self):
        p = self.perms(self.PB, [])["permissions"]
        self.assertNotEqual(p["educational_decisions"]["state"], "allowed")
        self.assertNotEqual(p["authorized_pickup"]["state"], "allowed")

    def test_unreviewed_order_changes_nothing_and_flags_review(self):
        o = {"order_id": "O-2", "student": "stu-1", "review_status": "uploaded", "affects": [{"guardian": "parent-b", "permission": "view_education_records", "effect": "deny"}]}
        self.assertEqual(self.perms(self.PB, [o])["permissions"]["view_education_records"]["state"], "LEGAL REVIEW REQUIRED")

    def test_reviewed_specific_revocation_applies_only_to_that_permission(self):
        o = {"order_id": "O-3", "student": "stu-1", "review_status": "reviewed", "affects": [{"guardian": "parent-b", "permission": "view_education_records", "effect": "deny"}]}
        p = self.perms(self.PB, [o])["permissions"]
        self.assertEqual(p["view_education_records"]["state"], "denied")
        self.assertEqual(p["attend_events"]["state"], "allowed")

    def test_parent_a_unaffected_by_order_about_parent_b(self):
        o = {"order_id": "O-4", "student": "stu-1", "review_status": "reviewed", "affects": [{"guardian": "parent-b", "permission": "contact_restrictions", "effect": "limit"}]}
        self.assertEqual(self.perms(self.A, [o])["permissions"]["contact_restrictions"]["state"], "allowed")

    def test_student_turns_18(self):
        p = self.perms(self.A, [], {"id": "stu-1", "age": 18})["permissions"]
        self.assertEqual(p["view_education_records"]["state"], "LEGAL REVIEW REQUIRED")

    def test_unverified_identity_gets_nothing(self):
        p = self.perms({"id": "x", "identity_verified": False}, [])["permissions"]
        self.assertTrue(all(v["state"] == "denied" for v in p.values()))


class ImpactWarnings(unittest.TestCase):
    """Spec §11: configuration changes generate accurate cross-module impact warnings."""
    RECORDS = [{"id": "health-1", "series": ["SD3300-04"], "modules": ["sis", "parent_portal"], "student": "stu-1"},
               {"id": "wo-1", "series": ["GR1075-19"], "modules": ["work_orders"]}]

    def test_student_record_retention_change(self):
        hold = {"hold_id": "H-9", "status": "active", "scope": {"students": ["stu-1"]}}
        p = impact_preview(DIST, "records.local_extensions", {"SD3300-04": {"extra_years": 2, "authority": "board"}},
                           self.RECORDS, [hold], ["health-1"])
        for m in ("sis", "parent_portal", "document_management", "search_analytics", "backups", "ai_assistant"):
            self.assertIn(m, p["affected_modules"])
        # Accuracy: an unrelated module is not flagged, and only records with the series count.
        self.assertNotIn("work_orders", p["affected_modules"])
        self.assertEqual(p["affected_records"]["count"], 1)
        self.assertIn("health-1", p["affected_records"]["scheduled_for_disposition"])
        self.assertIn("health-1", p["affected_records"]["under_active_hold"])
        self.assertFalse(p["blocked"])
        self.assertIn("R-TX-REC-002", p["authority"])

    def test_extension_on_destroy_by_series_is_blocked_in_preview(self):
        p = impact_preview(DIST, "records.local_extensions", {"SD3575-11": {"extra_years": 1, "authority": "x"}}, [], [], [])
        self.assertTrue(p["blocked"])

    def test_federal_default_cannot_be_changed(self):
        self.assertTrue(impact_preview(DIST, "parents.default_record_access", "deny", [], [], [])["blocked"])

    def test_schedule_edition_change_requires_migration_and_approvals(self):
        p = impact_preview(DIST, "records.schedule_editions", {"SD": "Fourth Edition"}, self.RECORDS, [], [])
        self.assertTrue(p["migration_needed"])
        self.assertIn("legal_counsel", p["additional_approvals"])
        self.assertIn("records.series_classification_map", p["related_settings"])

    def test_ai_restriction_change_touches_ai_and_integrations(self):
        p = impact_preview(DIST, "ai.prohibited_data", ["special_education"], [], [], [])
        self.assertIn("ai_assistant", p["affected_modules"])
        self.assertIn("integrations", p["affected_modules"])


if __name__ == "__main__":
    unittest.main()
