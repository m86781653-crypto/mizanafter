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
             "docker.errors.APIError: 429 toomanyrequests for private.registry/team/image")
        result=module.counts(raw)
        evidence=result["line_evidence"][-1]
        self.assertEqual(evidence["phase"],"image_pull")
        self.assertEqual(evidence["phase_basis"],"error_line")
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
            "Pulling image from registry\n"
            "docker.errors.APIError: 429 toomanyrequests for private.registry/team/image\n"
            "PermissionError: permission denied"
        )
        result=module.counts(raw)
        evidence=result["line_evidence"]
        self.assertEqual([item["line_number"] for item in evidence],[2,3])
        self.assertEqual([item["classification"] for item in evidence],
                         ["classified","classified"])
        registry,permission=evidence
        self.assertEqual(registry["phase"],"image_pull")
        self.assertEqual(registry["phase_basis"],"error_line")
        self.assertIn("registry_rate_limit",registry["error_families"])
        self.assertEqual(permission["phase"],"image_pull")
        self.assertEqual(permission["phase_basis"],"preceding_context")
        self.assertIn("permission_or_execution",permission["error_families"])

    def test_line_evidence_is_sanitized_per_record(self):
        raw=(
            "Pulling image from registry\n"
            "docker.errors.APIError: 429 toomanyrequests for private.registry/team/image\n"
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

    def test_sanitized_error_excerpt_is_bounded_and_secret_safe(self):
        raw=("failed pull https://user:password@private.example/path?token=secret "
             "Bearer abc.def.ghi eyJhbGciOiJIUzI1NiJ9.payload.signature "
             "sb_secret_abcdefghijklmnopqrstuvwxyz password=hunter2 "
             "tenant-private@example.com toomanyrequests")
        excerpt=module.sanitized_error_excerpt(raw,max_chars=80)
        self.assertLessEqual(len(excerpt),80)
        self.assertIn("failed",excerpt)
        self.assertIn("pull",excerpt)
        for forbidden in ("https","private.example","password","secret","abc.def.ghi","eyJ","sb_secret","hunter2","tenant-private"):
            self.assertNotIn(forbidden,excerpt)

    def test_error_reason_enum_identifies_known_failure_without_raw_text(self):
        cases = {
            "Cannot connect to the Docker daemon at unix:///private/docker.sock": "docker_daemon_socket",
            "Error response from daemon: toomanyrequests: rate limit": "registry_rate_limit",
            "failed to bind port: address already in use": "port_binding_conflict",
            "temporary failure in name resolution for private.registry": "network_dns_resolution",
            "database system was interrupted": "postgres_startup",
            "failed to parse config file /private/path/config.toml": "configuration_parse",
        }
        for raw, expected in cases.items():
            self.assertEqual(module.safe_error_reason(raw), expected)
            excerpt = module.sanitized_error_excerpt(raw)
            self.assertIn(expected.replace("_", " "), excerpt)
            self.assertNotIn("/private", excerpt)
            self.assertNotIn("private.registry", excerpt)
            self.assertNotIn("docker.sock", excerpt)

    def test_phase_evidence_distinguishes_direct_from_context_and_points_to_source(self):
        lines=["Starting local postgres service","opaque failure"]
        self.assertEqual(module.phase_evidence_detail(lines,1),("postgres_init","preceding_context",1))
        self.assertEqual(module.phase_evidence_detail(["postgres startup failed"],0),("postgres_init","error_line",1))
        result=module.counts("\n".join(lines))
        item=result["line_evidence"][0]
        self.assertEqual(item["phase_basis"],"preceding_context")
        self.assertEqual(item["phase_evidence_line_number"],1)
        self.assertIn("sanitized_error_excerpt",item)

    def test_docker_environment_and_listening_ports_are_read_only_and_sanitized(self):
        class Result:
            def __init__(self,code,out="",err=""):
                self.returncode=code; self.stdout=out; self.stderr=err
        with patch.object(module,"docker",side_effect=[
            Result(0,"27.5.1"),Result(0,"private-context-name"),
            Result(0,"LISTEN 0 4096 127.0.0.1:5432 0.0.0.0:*\nLISTEN 0 4096 0.0.0.0:6543 0.0.0.0:*\n")
        ]) as mocked:
            environment=module.docker_environment()
            ports=module.listening_ports()
        self.assertEqual(environment["server_version"],"27.5.1")
        self.assertEqual(environment["context_class"],"custom_context")
        self.assertEqual(ports["listener_count"],2)
        self.assertEqual({x["port"] for x in ports["listeners"]},{5432,6543})
        self.assertNotIn("private-context-name",json.dumps(environment))
        self.assertEqual(mocked.call_count,3)
        self.assertTrue(all(call.args[0][0] in {"docker","ss"} for call in mocked.call_args_list))

    def test_docker_environment_and_ports_report_unavailable_without_leaking_stderr(self):
        class Result:
            def __init__(self,code,out="",err=""):
                self.returncode=code; self.stdout=out; self.stderr=err
        with patch.object(module,"docker",side_effect=[
            Result(1,"","token=secret"),Result(1,"","private context"),Result(127,"","private host")
        ]):
            environment=module.docker_environment()
            ports=module.listening_ports()
        self.assertFalse(environment["docker_info_succeeded"])
        self.assertIsNone(environment["server_version"])
        self.assertEqual(environment["context_class"],"unknown")
        self.assertFalse(ports["collection_succeeded"])
        rendered=json.dumps({"environment":environment,"ports":ports})
        self.assertNotIn("secret",rendered)
        self.assertNotIn("private",rendered)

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
            Result(0,"27.5.1"),Result(0,"default"),Result(0,"LISTEN 0 4096 127.0.0.1:5432 0.0.0.0:*\n"),Result(0,"container-id\n"),Result(0,json.dumps(item)),Result(0,"fatal error")
        ]):
            snapshot=module.snapshot()
        rendered=json.dumps(snapshot)
        self.assertEqual(snapshot["services"][0]["service"],"auth")
        self.assertEqual(snapshot["services"][0]["state"],"exited")
        for forbidden in ("container-id","SECRET","hidden","private/image:tag"):
            self.assertNotIn(forbidden,rendered)


    def test_registry_evidence_captures_allowlisted_class_and_rate_limit(self):
        raw=("Pulling image from ghcr.io/supabase/auth:v1\n"
             "docker.errors.APIError: 429 toomanyrequests Retry-After: 30")
        with patch.object(module,"registry_auth_effective",return_value=True):
            evidence=module.registry_pull_evidence(raw,4)
        self.assertEqual(len(evidence),1)
        item=evidence[0]
        self.assertEqual(item["registry_class"],"github_container_registry")
        self.assertEqual(item["http_response_code"],429)
        self.assertTrue(item["retry_after_present"])
        self.assertEqual(item["retry_after_value"],30)
        self.assertTrue(item["auth_effective"])
        self.assertEqual(item["pull_result"],"rate-limited")
        self.assertEqual(item["attempt_id"],4)
        self.assertRegex(item["error_fingerprint"],r"^[0-9a-f]{64}$")

    def test_registry_evidence_classifies_docker_hub_without_exposing_host(self):
        raw=("Pulling image docker.io/library/postgres:16\n"
             "failed to pull image from registry-1.docker.io: manifest unknown")
        evidence=module.registry_pull_evidence(raw,2)
        self.assertEqual(len(evidence),1)
        self.assertEqual(evidence[0]["registry_class"],"docker_hub")
        self.assertEqual(evidence[0]["pull_result"],"not-found")
        self.assertNotIn("docker.io",json.dumps(evidence))
        self.assertNotIn("postgres",json.dumps(evidence))

    def test_registry_evidence_keeps_unknown_registry_and_auth_boolean(self):
        raw=("Pulling image from private.registry.example/team/image\n"
             "unauthorized: authentication required")
        evidence=module.registry_pull_evidence(raw,1)
        self.assertEqual(len(evidence),1)
        self.assertEqual(evidence[0]["registry_class"],"unknown")
        self.assertFalse(evidence[0]["auth_effective"])
        self.assertEqual(evidence[0]["pull_result"],"auth-denied")
        self.assertNotIn("private.registry.example",json.dumps(evidence))
        self.assertNotIn("team/image",json.dumps(evidence))

    def test_registry_auth_effective_reads_only_configured_auth_metadata(self):
        import tempfile
        from pathlib import Path
        with tempfile.TemporaryDirectory() as directory:
            config=Path(directory)/"config.json"
            config.write_text(json.dumps({
                "auths":{"ghcr.io":{"auth":"synthetic-secret"}},
                "credHelpers":{"docker.io":"synthetic-helper"}
            }),encoding="utf-8")
            self.assertTrue(module.registry_auth_effective("github_container_registry",config))
            self.assertTrue(module.registry_auth_effective("docker_hub",config))
            self.assertFalse(module.registry_auth_effective("aws_public_ecr",config))
            rendered=json.dumps(module.registry_pull_evidence(
                "Pulling image from ghcr.io/org/image\nfailed to pull image",1,config
            ))
            self.assertNotIn("synthetic-secret",rendered)
            self.assertNotIn("synthetic-helper",rendered)

    def test_registry_evidence_covers_transport_failure_and_safe_retry_value(self):
        raw=("Pulling image from public.ecr.aws/supabase/studio\n"
             "HTTP/1.1 503 Service Unavailable Retry-After: 120\n"
             "TLS handshake timeout")
        evidence=module.registry_pull_evidence(raw,3)
        self.assertEqual(len(evidence),1)
        self.assertEqual(evidence[0]["registry_class"],"aws_public_ecr")
        self.assertEqual(evidence[0]["http_response_code"],503)
        self.assertTrue(evidence[0]["retry_after_present"])
        self.assertEqual(evidence[0]["retry_after_value"],120)
        self.assertEqual(evidence[0]["pull_result"],"transport-failure")


    def test_registry_pull_result_enum_includes_success_and_unknown(self):
        success=module.registry_pull_evidence(
            "Downloaded newer image for ghcr.io/supabase/auth:v1",5
        )
        unknown=module.registry_pull_evidence(
            "failed to pull image from ghcr.io/supabase/auth:v1",6
        )
        self.assertEqual(success[0]["pull_result"],"success")
        self.assertEqual(unknown[0]["pull_result"],"unknown")
        self.assertEqual(success[0]["registry_class"],"github_container_registry")
        self.assertEqual(unknown[0]["registry_class"],"github_container_registry")

if __name__=="__main__":
    unittest.main()
