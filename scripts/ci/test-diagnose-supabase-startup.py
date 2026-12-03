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
    def test_healthcheck_diagnostics_keep_only_bounded_sanitized_fields(self):
        health={"Log":[
            {"ExitCode":0,"Start":"2026-12-02T10:00:00Z","End":"2026-12-02T10:00:00.125Z","Output":"healthy"},
            {"ExitCode":1,"Start":"2026-12-02T10:00:01Z","End":"2026-12-02T10:00:02Z",
             "Output":"FATAL no space left /srv/private/tenant-secret"}
        ]}
        result=module.healthcheck_diagnostics(health, service="db")
        self.assertEqual(result["service"],"db")
        self.assertEqual(result["phase"],"healthcheck")
        self.assertEqual(result["failure_stage_counts"],{"storage_or_permissions":1})
        self.assertEqual(result["last_failure_stage"],"storage_or_permissions")
        self.assertEqual(result["check_evidence"][-1]["stage"],"storage_or_permissions")
        self.assertEqual(result["check_count"],2)
        self.assertEqual(result["failed_check_count"],1)
        self.assertEqual(result["successful_check_count"],1)
        self.assertEqual(result["last_exit_code"],1)
        self.assertEqual(result["duration_ms_max"],1000)
        self.assertEqual(result["last_output_reason"],"filesystem_capacity")
        self.assertEqual(result["last_exit_reason"],"nonzero_exit_unclassified")
        self.assertEqual(result["exit_127_count"],0)
        rendered=json.dumps(result)
        self.assertNotIn("/srv/private",rendered)
        self.assertNotIn("tenant-secret",rendered)
        module.assert_safe_serialized_report(rendered)

    def test_postgres_init_phase_summary_marks_context_as_non_causal(self):
        raw=("Starting postgres initialization\n"
             "Exception failed check for tenant-private /private/config.yaml\n"
             "health check for realtime returned unhealthy\n")
        result=module.postgres_init_diagnostics(raw)
        self.assertEqual(result["error_line_count"],1)
        self.assertEqual(result["reason_counts"],{"unclassified":1})
        self.assertFalse(result["context_is_causal_proof"])
        rendered=json.dumps(result)
        self.assertNotIn("tenant-private",rendered)
        self.assertNotIn("/private/config.yaml",rendered)
        module.assert_safe_serialized_report(rendered)

    def test_healthcheck_exit_127_is_interpreted_only_with_safe_output_signature(self):
        matched=module.healthcheck_diagnostics({"Log":[
            {"ExitCode":127,"Output":"sh: private-command: command not found /srv/private/tenant-secret"}
        ]})
        self.assertEqual(matched["last_exit_reason"],"exit_127_command_not_found_signature")
        self.assertEqual(matched["last_output_shape"],"command_not_found_signature")
        self.assertEqual(matched["failure_stage_counts"],{"command_or_executable":1})
        opaque=module.healthcheck_diagnostics({"Log":[
            {"ExitCode":127,"Output":"opaque probe failure for tenant-private https://private.example/path"}
        ]})
        self.assertEqual(opaque["last_exit_reason"],"exit_127_unresolved")
        rendered=json.dumps({"matched":matched,"opaque":opaque})
        for forbidden in ("private-command","tenant-secret","tenant-private","private.example","/srv/private"):
            self.assertNotIn(forbidden,rendered)
        module.assert_safe_serialized_report(rendered)

    def test_healthcheck_exit_127_without_output_remains_unresolved(self):
        result=module.healthcheck_diagnostics({"Log":[{"ExitCode":127,"Output":""}]})
        self.assertEqual(result["last_exit_reason"],"exit_127_unresolved")
        self.assertEqual(result["last_output_shape"],"empty")
        self.assertFalse(result["raw_health_output_included"])
        self.assertFalse(result["healthcheck_command_included"])

    def test_postgres_init_stage_evidence_is_enum_only_and_non_causal(self):
        raw=("initdb: initializing database system\n"
             "database system was interrupted; recovery in progress\n"
             "FATAL could not write file /srv/private/tenant-secret\n"
             "migration failed for tenant-private https://private.example")
        result=module.postgres_init_diagnostics(raw)
        self.assertIn("init_stage_counts",result)
        self.assertGreaterEqual(result["init_stage_counts"].get("recovery",0),1)
        self.assertGreaterEqual(result["init_stage_counts"].get("migration",0),1)
        self.assertFalse(result["context_is_causal_proof"])
        rendered=json.dumps(result)
        for forbidden in ("tenant-secret","tenant-private","private.example","/srv/private"):
            self.assertNotIn(forbidden,rendered)
        module.assert_safe_serialized_report(rendered)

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
               "State":{"Status":"exited","ExitCode":125,"OOMKilled":False,
                        "Error":"OCI runtime create failed: failed to create shim task for private-container"},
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
        self.assertEqual(snapshot["services"][0]["exit_code"],125)
        self.assertFalse(snapshot["services"][0]["oom_killed"])
        self.assertEqual(snapshot["services"][0]["state_error_reason"],"oci_runtime_startup")
        self.assertIn("oci runtime startup",snapshot["services"][0]["state_error_excerpt"])
        for forbidden in ("container-id","SECRET","hidden","private/image:tag","private-container"):
            self.assertNotIn(forbidden,rendered)



    def test_container_state_error_is_classified_and_sanitized(self):
        raw=("OCI runtime create failed: failed to create shim task for "
             "private-project-auth-1 https://private.example/path "
             "Bearer abc.def.ghi password=secret")
        reason=module.safe_error_reason(raw)
        excerpt=module.sanitized_error_excerpt(raw)
        self.assertEqual(reason,"oci_runtime_startup")
        self.assertIn("oci runtime startup",excerpt)
        self.assertNotIn("private-project-auth-1",excerpt)
        self.assertNotIn("private.example",excerpt)
        self.assertNotIn("abc.def.ghi",excerpt)
        self.assertNotIn("secret",excerpt)
        module.assert_safe_serialized_report(json.dumps({
            "service":"auth","exit_code":125,"state_error_reason":reason,
            "state_error_excerpt":excerpt
        }))

    def test_container_mount_and_exec_failures_have_fixed_reason_codes(self):
        self.assertEqual(
            module.safe_error_reason("invalid mount config for type bind: source path missing"),
            "container_mount_failure"
        )
        self.assertEqual(
            module.safe_error_reason('exec: "/usr/local/bin/start": no such file or directory'),
            "container_exec_failure"
        )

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

    def test_diagnostic_schema_version_tracks_structural_evidence(self):
        self.assertEqual(module.SCHEMA_VERSION,14)

    def test_unknown_shapes_are_structural_safe_and_fingerprint_occurrences_are_counted(self):
        repeated="Exception failed check for tenant-private /srv/private/config.yaml"
        raw="\n".join((
            "ERROR failed check for https://private.example/path?token=secret",
            repeated,
            repeated,
            "Exception failed",
            "Error",
            "VendorPrivateError: failed to initialize /private/runtime",
        ))
        result=module.counts(raw)
        evidence=result["line_evidence"]
        self.assertEqual(result["unclassified_error_line_count"],6)
        self.assertEqual(
            [item["structural_error_shape"] for item in evidence],
            ["generic_error_failed_check","generic_exception_failed_check",
             "generic_exception_failed_check","generic_exception_failed",
             "generic_error_token","unknown_exception_prefix"]
        )
        self.assertEqual(evidence[1]["fingerprint_occurrence_count"],2)
        self.assertEqual(evidence[2]["fingerprint_occurrence_count"],2)
        for item in evidence:
            self.assertEqual(item["classification"],"unclassified")
            self.assertEqual(item["error_reason"],"unclassified")
            self.assertEqual(item["error_families"],[])
            self.assertRegex(item["line_fingerprint_sha256"],r"^[0-9a-f]{64}$")
        rendered=json.dumps(result)
        for forbidden in ("tenant-private","/srv/private","https://","private.example",
                          "token=secret","VendorPrivateError","/private/runtime"):
            self.assertNotIn(forbidden,rendered)

    def test_known_exception_type_reason_family_and_classification_are_consistent(self):
        result=module.counts("ConnectionError: failed to connect to upstream")
        item=result["line_evidence"][0]
        self.assertIn("ConnectionError",item["exception_types"])
        self.assertEqual(item["error_reason"],"known_exception_type")
        self.assertIn("known_exception_type",item["error_families"])
        self.assertEqual(item["classification"],"classified")
        self.assertEqual(item["structural_error_shape"],"known_exception_type")
        self.assertEqual(result["unclassified_error_line_count"],0)

    def test_specific_known_reason_keeps_family_and_reason_aligned(self):
        result=module.counts("Error response from daemon: toomanyrequests: rate limit")
        item=result["line_evidence"][0]
        self.assertEqual(item["error_reason"],"registry_rate_limit")
        self.assertIn("registry_rate_limit",item["error_families"])
        self.assertEqual(item["classification"],"classified")

    def test_output_guard_rejects_sensitive_values_across_serialized_paths(self):
        forbidden_values=(
            "https://private.example/path","operator@private.example",
            "Bearer synthetic-secret","eyJabcdefgh.payloadsegment.signaturepart",
            "sb_secret_syntheticcredential","password=hunter2","GITHUB_TOKEN=synthetic",
            "123e4567-e89b-12d3-a456-426614174000","abcdef123456",
            "private.example","/srv/private/config.yaml",
            "registry.example/team/image:tag",
        )
        for value in forbidden_values:
            with self.subTest(value=value):
                with self.assertRaises(SystemExit):
                    module.assert_safe_serialized_report(json.dumps({"nested":{"diagnostic_value":value}}))

    def test_all_diagnostic_output_surfaces_pass_recursive_secret_guard(self):
        raw=("Pulling image from private.registry.example/team/image:tag\n"
             "ConnectionError: failed to connect to https://private.example/path "
             "Bearer synthetic-secret 123e4567-e89b-12d3-a456-426614174000")
        combined={
            "startup":module.counts(raw),
            "registry_pull_evidence":module.registry_pull_evidence(raw,1),
            "docker":{"context_class":"unknown","services":[]},
        }
        module.assert_safe_serialized_report(json.dumps(combined))
        rendered=json.dumps(combined)
        for forbidden in ("private.registry.example","team/image:tag","https://",
                          "private.example","synthetic-secret","123e4567"):
            self.assertNotIn(forbidden,rendered)


    def test_resource_metrics_are_numeric_only_and_schema_safe(self):
        metrics=module.resource_metrics()
        self.assertEqual(set(metrics),{"memory","disk"})
        for section in metrics.values():
            for value in section.values():
                self.assertTrue(value is None or (isinstance(value,int) and value >= 0))
        module.assert_safe_serialized_report(json.dumps(metrics))

    def test_read_resource_snapshot_rejects_invalid_and_accepts_numeric_schema(self):
        import tempfile
        with tempfile.TemporaryDirectory() as directory:
            path=Path(directory)/"before.json"
            path.write_text(json.dumps({
                "memory":{"memory_total_kib":100,"memory_available_kib":50,
                          "swap_total_kib":0,"swap_free_kib":0},
                "disk":{"workspace_disk_total_bytes":1000,
                        "workspace_disk_free_bytes":500,"workspace_disk_used_bytes":500}
            }),encoding="utf-8")
            self.assertEqual(module.read_resource_snapshot(path)["memory"]["memory_available_kib"],50)
            path.write_text(json.dumps({"memory":{"path":"/private/runner"},"disk":{}}),encoding="utf-8")
            self.assertIsNone(module.read_resource_snapshot(path))

    def test_safe_image_identity_maps_only_allowlisted_image_families(self):
        self.assertEqual(
            module.safe_image_identity("public.ecr.aws/supabase/auth:v2"),
            {"registry_class":"aws_public_ecr","image_family":"supabase/auth","tag_present":True}
        )
        self.assertEqual(
            module.safe_image_identity("docker.io/library/postgres:16"),
            {"registry_class":"docker_hub","image_family":"postgres","tag_present":True}
        )
        unknown=module.safe_image_identity("private.registry.example/team/private-image:tag")
        self.assertEqual(unknown["registry_class"],"unknown")
        self.assertEqual(unknown["image_family"],"unknown")
        rendered=json.dumps(unknown)
        self.assertNotIn("private.registry",rendered)
        self.assertNotIn("team/private-image",rendered)

    def test_db_lifecycle_summary_detects_healthy_then_die_and_destroy_without_cause(self):
        events = {"events": [
            {"event_type":"container","service":"db","action":"create","health_status":"not_reported","exit_code":None},
            {"event_type":"container","service":"db","action":"health_status","health_status":"healthy","exit_code":None},
            {"event_type":"container","service":"db","action":"die","health_status":"not_reported","exit_code":1},
            {"event_type":"container","service":"db","action":"destroy","health_status":"not_reported","exit_code":None},
            {"event_type":"container","service":"realtime","action":"die","health_status":"not_reported","exit_code":1},
        ]}
        result = module.lifecycle_transition_diagnostics(events)
        self.assertEqual(result["db_event_count"],4)
        self.assertEqual(result["db_healthy_event_count"],1)
        self.assertEqual(result["db_healthy_then_die_count"],1)
        self.assertEqual(result["db_healthy_then_destroy_count"],1)
        self.assertTrue(result["healthy_to_exit_transition_observed"])
        self.assertFalse(result["causal_reason_established"])
        rendered = json.dumps(result)
        module.assert_safe_serialized_report(rendered)
        self.assertNotIn("realtime",rendered)

    def test_db_lifecycle_summary_does_not_infer_transition_without_healthy_event(self):
        result = module.lifecycle_transition_diagnostics({"events":[
            {"event_type":"container","service":"db","action":"die","health_status":"not_reported","exit_code":1}
        ]})
        self.assertFalse(result["healthy_to_exit_transition_observed"])
        self.assertEqual(result["db_healthy_then_die_count"],0)
        self.assertFalse(result["causal_reason_established"])

    def test_realtime_context_is_bounded_and_secret_safe_for_snapshot_and_watch(self):
        row = {
            "service":"realtime","state":"exited","health":"unhealthy","exit_code":1,
            "state_error_reason":"unclassified",
            "container_log_diagnostics":{
                "error_line_count":2,"reason_counts":{"unclassified":2},
                "structural_shape_counts":{"generic_error_token":2},
                "raw":"private-value-must-not-appear"
            },
            "healthcheck_diagnostics":{"check_count":2,"failed_check_count":1,
                                       "last_exit_code":1,"last_output_reason":"unclassified",
                                       "last_output_excerpt":"health check error"},
            "postgres_init_diagnostics":{"error_line_count":0,"context_is_causal_proof":False}
        }
        result = module.realtime_service_diagnostics([row],[row])
        self.assertEqual(result["snapshot"]["observation_count"],1)
        self.assertEqual(result["watch"]["observations"][0]["error_line_count"],2)
        self.assertIn("oom_killed",result["watch"]["observations"][0])
        self.assertIn("restart_count",result["watch"]["observations"][0])
        self.assertFalse(result["causal_reason_established"])
        rendered = json.dumps(result)
        module.assert_safe_serialized_report(rendered)
        self.assertNotIn("private-value",rendered)
        self.assertNotIn('"raw"',rendered)

    def test_docker_events_capture_service_image_relation_without_identifiers(self):
        class Result:
            def __init__(self,code,out="",err=""):
                self.returncode=code; self.stdout=out; self.stderr=err
        events=[
            {"Type":"container","Action":"create","Actor":{"ID":"container-secret-id","Attributes":{
                "com.docker.compose.service":"auth","image":"public.ecr.aws/supabase/auth:v2",
                "name":"private-project-auth-1"}}},
            {"Type":"container","Action":"die","Actor":{"ID":"container-secret-id","Attributes":{
                "com.docker.compose.service":"auth","image":"public.ecr.aws/supabase/auth:v2",
                "name":"private-project-auth-1"}}},
            {"Type":"image","Action":"pull","Actor":{"ID":"image-secret-id","Attributes":{
                "name":"public.ecr.aws/supabase/studio:v2"}}},
            {"Type":"container","Action":"start","Actor":{"ID":"another-id","Attributes":{
                "com.docker.compose.service":"tenant-private","image":"private.registry/team/app:tag"}}}
        ]
        with patch.object(module,"docker",return_value=Result(0,"\n".join(json.dumps(x) for x in events))):
            result=module.docker_event_evidence(123)
        self.assertTrue(result["collection_succeeded"])
        self.assertEqual(result["event_count"],4)
        auth=result["events"][0]
        self.assertEqual(auth["service"],"auth")
        self.assertEqual(auth["image_family"],"supabase/auth")
        self.assertEqual(auth["registry_class"],"aws_public_ecr")
        self.assertEqual(result["events"][1]["action"],"die")
        self.assertEqual(result["events"][2]["image_family"],"supabase/studio")
        self.assertEqual(result["events"][3]["service"],"unknown_service")
        rendered=json.dumps(result)
        for forbidden in ("container-secret-id","image-secret-id","private-project-auth-1",
                          "tenant-private","private.registry","team/app:tag","public.ecr.aws"):
            self.assertNotIn(forbidden,rendered)
        module.assert_safe_serialized_report(rendered)

    def test_docker_event_infers_allowlisted_service_and_captures_exit_health_state(self):
        class Result:
            returncode=0
            stderr=""
            def __init__(self,events):
                self.stdout="\n".join(json.dumps(item) for item in events)
        events=[
            {"Type":"container","Action":"die","Actor":{"ID":"private-id","Attributes":{
                "image":"public.ecr.aws/supabase/realtime:v2","exitCode":"137","name":"private-realtime-1"}}},
            {"Type":"container","Action":"health_status: unhealthy","Actor":{"ID":"private-id-2","Attributes":{
                "image":"public.ecr.aws/supabase/postgres:v2","name":"private-db-1"}}},
            {"Type":"container","Action":"die","Actor":{"ID":"private-id-3","Attributes":{
                "image":"private.registry/team/unknown:v2","exitCode":"999"}}},
        ]
        with patch.object(module,"docker",return_value=Result(events)):
            evidence=module.docker_event_evidence(123)
        rows=evidence["events"]
        self.assertEqual(rows[0]["service"],"realtime")
        self.assertEqual(rows[0]["exit_code"],137)
        self.assertFalse(rows[0]["oom_killed"])
        self.assertEqual(rows[1]["service"],"db")
        self.assertEqual(rows[1]["health_status"],"unhealthy")
        self.assertIsNone(rows[2]["exit_code"])
        rendered=json.dumps(evidence)
        for forbidden in ("private-id","private-realtime-1","private-db-1","private.registry","team/unknown","public.ecr.aws"):
            self.assertNotIn(forbidden,rendered)
        module.assert_safe_serialized_report(rendered)

    def test_nearby_failure_hints_are_fixed_enum_and_explicitly_contextual(self):
        raw=("Starting postgres initialization\n"
             "health check for realtime service returned unhealthy\n"
             "Exception failed check for tenant-private /private/config.yaml")
        item=module.counts(raw)["line_evidence"][-1]
        self.assertEqual(item["classification"],"unclassified")
        self.assertEqual(item["error_reason"],"unclassified")
        self.assertIn({"line_offset":-1,"reason":"container_healthcheck"},item["nearby_failure_reasons"])
        self.assertEqual(item["nearby_service_hints"],["realtime"])
        rendered=json.dumps(item)
        self.assertNotIn("tenant-private",rendered)
        self.assertNotIn("/private/config.yaml",rendered)

    def test_watch_merge_prefers_failure_and_retains_sanitized_container_logs(self):
        existing = {}
        first = {
            "service": "db", "state": "running", "health": "starting",
            "state_error_present": False, "exit_code": 0,
            "container_log_diagnostics": module.counts("postgres starting")
        }
        failed = {
            "service": "db", "state": "exited", "health": "not_configured",
            "state_error_present": True, "state_error_reason": "filesystem_capacity",
            "state_error_excerpt": "filesystem capacity no space left", "exit_code": 1,
            "container_log_diagnostics": module.counts(
                "FATAL no space left on device /var/private/tenant-secret"
            )
        }
        module.merge_watch_services(existing, [first], 1)
        module.merge_watch_services(existing, [failed], 2)
        record = existing["db"]["record"]
        self.assertEqual(record["state"], "exited")
        self.assertEqual(record["exit_code"], 1)
        self.assertEqual(record["container_log_diagnostics"]["error_line_count"], 1)
        rendered = json.dumps({"sample_count": 2, "services": [record]})
        module.assert_safe_serialized_report(rendered)
        self.assertNotIn("/var/private", rendered)
        self.assertNotIn("tenant-secret", rendered)

    def test_missing_optional_watch_report_does_not_hide_startup_diagnostics(self):
        self.assertIsNone(module.read_watch_report(None))
        self.assertIsNone(module.read_watch_report("/tmp/mizan-watch-report-that-does-not-exist.json"))

    def test_docker_event_collection_failure_is_safe(self):
        class Result:
            returncode=1
            stdout=""
            stderr="token=synthetic-secret private.registry"
        with patch.object(module,"docker",return_value=Result()):
            result=module.docker_event_evidence(123)
        self.assertEqual(result,{"collection_succeeded":False,"event_count":0,"events":[]})
        self.assertNotIn("synthetic-secret",json.dumps(result))

    def test_validation_and_extended_diagnostics_output_rejects_secrets(self):
        report={
            "config_validation":{"executed":True,"exit_code":0,"result":"passed"},
            "resources":{"before":module.resource_metrics(),"after":module.resource_metrics()},
            "docker_events":{"collection_succeeded":True,"event_count":0,"events":[]},
            "signing_keys_included":False,"internal_urls_included":False
        }
        module.assert_safe_serialized_report(json.dumps(report))
        forbidden=("https://internal.example/path","SUPABASE_DB_PASSWORD=secret",
                   "signing_keys.json private-jwk","Bearer synthetic-jwt",
                   "container-id-123456789012","registry.internal/team/image:tag")
        for value in forbidden:
            with self.subTest(value=value):
                with self.assertRaises(SystemExit):
                    module.assert_safe_serialized_report(json.dumps({"diagnostic":value}))



    def test_config_validation_diagnostics_are_sanitized_and_keep_only_fixed_evidence(self):
        raw=("ERROR invalid configuration auth signing_keys_path\n"
             "signing keys file is missing, unreadable or invalid\n"
             "password=synthetic-secret https://private.example/config\n")
        # Raw CLI output is never accepted as a report field; only fixed evidence is serialized.
        # The raw CLI text itself must fail the serialized-report safety gate.
        with self.assertRaises(SystemExit):
            module.assert_safe_serialized_report(json.dumps({"raw_config_validation":raw}))

        evidence=module.config_validation_diagnostics(raw)
        rendered=json.dumps({"config_validation":{"diagnostics":evidence}})
        module.assert_safe_serialized_report(rendered)
        self.assertEqual(evidence["diagnostic_line_count"],3)
        self.assertEqual(evidence["error_kind_counts"]["invalid_configuration"],1)
        self.assertEqual(evidence["error_kind_counts"]["signing_keys_file_issue"],1)
        self.assertEqual(evidence["error_kind_counts"]["generic_validation_error"],1)
        self.assertNotIn("signing_keys_path",rendered)
        self.assertNotIn("signing keys file",rendered)
        self.assertNotIn("synthetic-secret",rendered)
        self.assertNotIn("private.example",rendered)

        safe=module.config_validation_diagnostics(
            "Invalid configuration: unknown key in [auth] section\n"
            "expected a boolean value\n"
        )
        safe_rendered=json.dumps({"config_validation":{"diagnostics":safe}})
        module.assert_safe_serialized_report(safe_rendered)
        self.assertEqual(safe["error_kind_counts"]["unknown_config_key"],1)
        self.assertEqual(safe["error_kind_counts"]["invalid_config_value"],1)
        self.assertEqual(safe["section_hints"],["auth"])

    def test_service_name_falls_back_to_allowlisted_image_family_for_init_containers(self):
        self.assertEqual(module.service_name({}, "public.ecr.aws/supabase/postgres:15.8.1"), "db")
        self.assertEqual(module.service_name({}, "public.ecr.aws/supabase/realtime:v2"), "realtime")
        self.assertEqual(module.service_name({}, "private.registry/team/private-image:tag"), "unknown_service")
        self.assertEqual(module.service_name({"com.docker.compose.service":"realtime"},
                                             "public.ecr.aws/supabase/postgres:v2"), "realtime")

    def test_snapshot_records_only_allowlisted_image_family(self):
        class Result:
            def __init__(self,code,out=""):
                self.returncode=code; self.stdout=out; self.stderr=""
        inspected={"Config":{"Image":"public.ecr.aws/supabase/postgres:v2","Labels":{}},
                   "State":{"Status":"exited","ExitCode":0,"Health":{"Status":"unhealthy"}},
                   "RestartCount":0}
        with patch.object(module,"docker",side_effect=[
            Result(0,"1.2.3"), Result(0,"default"), Result(0,""),
            Result(0,"container-id"), Result(0,json.dumps([inspected])),
            Result(0,"Exception failed check")
        ]):
            result=module.snapshot()
        self.assertEqual(result["services"][0]["service"],"db")
        self.assertEqual(result["services"][0]["image_family"],"supabase/postgres")
        rendered=json.dumps(result)
        self.assertNotIn("public.ecr.aws",rendered)
        module.assert_safe_serialized_report(rendered)

if __name__=="__main__":
    unittest.main()
