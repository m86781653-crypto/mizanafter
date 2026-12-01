#!/usr/bin/env python3
import importlib.util
import json
import unittest
from pathlib import Path
from unittest.mock import patch

source=Path(__file__).with_name("diagnose-supabase-startup.py")
spec=importlib.util.spec_from_file_location("startup_diag",source)
module=importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)

class DiagnosticTests(unittest.TestCase):
    def test_known_signatures_and_unclassified_line_evidence(self):
        raw="Pulling image from registry\nfailed to pull image\ncontext deadline exceeded\nfatal opaque failure"
        result=module.counts(raw)
        self.assertEqual(result["category_counts"]["image_pull_or_registry"],1)
        self.assertEqual(result["category_counts"]["network_or_dns"],1)
        self.assertEqual(result["signature_counts"]["context_deadline_exceeded"],1)
        self.assertEqual(result["unclassified_error_line_count"],1)
        unknown=result["line_evidence"][-1]
        self.assertEqual(unknown["classification"],"unclassified")
        self.assertEqual(unknown["phase"],"image_pull")
        self.assertIn("fatal",unknown["safe_terms"])
        self.assertNotIn("fatal opaque failure",json.dumps(result))

    def test_exception_family_and_image_pull_context_are_allowlisted(self):
        raw=("Pulling image from registry\n"
             "docker.errors.APIError: 429 Too Many Requests for private.registry/team/image")
        result=module.counts(raw)
        evidence=result["line_evidence"][-1]
        self.assertEqual(evidence["phase"],"image_pull")
        self.assertEqual(evidence["phase_basis"],"preceding_context")
        self.assertIn("registry_rate_limit",evidence["error_families"])
        self.assertEqual(evidence["image_pull_signal"],"registry_response")
        self.assertIn("APIError",evidence["exception_types"])
        rendered=json.dumps(result)
        self.assertNotIn("private.registry",rendered)
        self.assertNotIn("team/image",rendered)
        self.assertNotIn("Too Many Requests for",rendered)

    def test_transport_and_permission_error_families(self):
        result=module.counts(
            "SSLError: certificate verify failed\n"
            "PermissionError: permission denied"
        )
        tls,permission=result["line_evidence"]
        self.assertIn("tls_or_certificate",tls["error_families"])
        self.assertEqual(tls["image_pull_signal"],"transport_failure")
        self.assertIn("SSLError",tls["exception_types"])
        self.assertIn("permission_or_execution",permission["error_families"])
        self.assertIn("PermissionError",permission["exception_types"])
        self.assertEqual(permission["phase"],"unknown")
        self.assertEqual(permission["phase_basis"],"unknown")

    def test_each_error_line_has_independent_evidence(self):
        raw=(
            "Pulling image from registry\\n"
            "docker.errors.APIError: 429 Too Many Requests for private.registry/team/image\\n"
            "PermissionError: permission denied"
        )
        result=module.counts(raw)
        evidence=result["line_evidence"]
        self.assertEqual([item["line_number"] for item in evidence],[2,3])
        self.assertEqual([item["classification"] for item in evidence],
                         ["classified","classified"])
        registry,permission=evidence
        self.assertEqual(registry["phase"],"image_pull")
        self.assertEqual(registry["phase_basis"],"preceding_context")
        self.assertIn("registry_rate_limit",registry["error_families"])
        self.assertEqual(permission["phase"],"unknown")
        self.assertEqual(permission["phase_basis"],"unknown")
        self.assertIn("permission_or_execution",permission["error_families"])

    def test_line_evidence_is_sanitized_per_record(self):
        raw=(
            "Pulling image from registry\\n"
            "docker.errors.APIError: 429 Too Many Requests for private.registry/team/image\\n"
            "failed request for tenant-acme 123e4567-e89b-12d3-a456-426614174000 "
            "https://private.example/path?token=secret user@example.com bearer abc.def.ghi"
        )
        result=module.counts(raw)
        rendered=json.dumps(result)
        self.assertEqual(len(result["line_evidence"]),2)
        for forbidden in (
            "private.registry","team/image","tenant-acme","123e4567",
            "https://","private.example","user@example.com","secret","abc.def.ghi"
        ):
            self.assertNotIn(forbidden,rendered)
        for item in result["line_evidence"]:
            self.assertNotIn("raw_line",item)
            self.assertNotIn("message",item)

    def test_sensitive_values_never_enter_line_evidence(self):
        raw=("failed request for tenant-acme 123e4567-e89b-12d3-a456-426614174000 "
             "https://private.example/path?token=secret user@example.com bearer abc.def.ghi")
        rendered=json.dumps(module.counts(raw))
        self.assertNotIn("tenant-acme",rendered)
        self.assertNotIn("123e4567",rendered)
        self.assertNotIn("https://",rendered)
        self.assertNotIn("private.example",rendered)
        self.assertNotIn("user@example.com",rendered)
        self.assertNotIn("secret",rendered)
        self.assertNotIn("abc.def.ghi",rendered)

    def test_service_correlation_is_allowlisted_and_contextual(self):
        result=module.counts("Error: toomanyrequests while pulling kong image")
        self.assertEqual(result["service_signature_counts"]["registry_rate_limited"]["kong"],1)
        self.assertNotIn("tenant-alpha",str(result))

    def test_service_allowlist(self):
        self.assertEqual(module.service_name({"com.docker.compose.service":"db"}),"db")
        self.assertEqual(module.service_name({"com.docker.compose.service":"tenant-alpha"}),"unknown_service")

    def test_snapshot_excludes_ids_images_and_environment(self):
        item=[{"Config":{"Labels":{"com.docker.compose.service":"auth"},"Env":["SECRET=hidden"],
                         "Image":"private/image:tag"},
               "State":{"Status":"exited","ExitCode":1,"OOMKilled":False,"Error":""},
               "RestartCount":2}]
        class Result:
            def __init__(self,code,out="",err=""):
                self.returncode=code; self.stdout=out; self.stderr=err
        with patch.object(module,"docker",side_effect=[
            Result(0,"container-id\n"),Result(0,json.dumps(item)),Result(0,"fatal error")
        ]):
            snapshot=module.snapshot()
        rendered=json.dumps(snapshot)
        self.assertEqual(snapshot["services"][0]["service"],"auth")
        self.assertEqual(snapshot["services"][0]["state"],"exited")
        for forbidden in ("container-id","SECRET","hidden","private/image:tag"):
            self.assertNotIn(forbidden,rendered)

if __name__=="__main__":
    unittest.main()
